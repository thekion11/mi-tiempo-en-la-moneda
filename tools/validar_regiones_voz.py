#!/usr/bin/env python3
"""Voces regionales (data/regiones_voz.json y data/leyes.json › regiones_voz; 14-dic-2026): cada región del catálogo con titular y relevo
de gobernador y tres alcaldes, capital, provincias y comunas, ids y nombres únicos, partidos de data/coalicion.json, temperamentos con su banco de líneas completo, alcaldes
del elenco que existen en data/elenco_ampliado.json, opciones y crisis iguales en los textos y en leyes.json, cartas de perfil que existen
y sectores que alguna región tiene, efectos válidos, ningún apellido de un gobernador regional real y textos que ve el jugador sin emojis,
con tildes y de largo razonable. Lo llama tools/validate_data.py. Uso suelto: python3 tools/validar_regiones_voz.py
"""
import json
import sys
from pathlib import Path

import validar_textos

DATA = Path(__file__).resolve().parents[1] / "data"
INDICADORES = {"aprobacion", "capital", "cohesion", "fiscal", "riesgo_ejecucion"}
SITUACIONES = ("saludo", "apoyo", "critica", "amenaza", "pide", "negociacion")
# apellidos distintivos de gobernadores regionales reales (periodo 2025-2028): los personajes son ficticios (CLAUDE.md §2)
REALES = ("Orrego", "Mundaca", "Giacaman", "Saffirio", "Cuvertino", "Flies", "Crisóstomo", "Juliá", "Álvarez-Salamanca", "Paco")


def _texto(t: str, ctx: str, lim: int = 260) -> list:
    errores = validar_textos.revisar(ctx, [{"descripcion": t}])
    if len(t) > lim:
        errores.append(f"{ctx}: {len(t)} caracteres (máx {lim})")
    return errores


def _efectos(efs: list, ctx: str) -> list:
    return [f"{ctx}: efecto inválido {ef}" for ef in efs if ef.get("ind") not in INDICADORES or not isinstance(ef.get("delta"), (int, float))]


def _opciones(ops: dict, textos: dict, ctx: str) -> list:
    errores = []
    if set(ops) != set(textos):
        errores.append(f"{ctx}: opciones distintas en leyes.json {sorted(ops)} y en los textos {sorted(textos)}")
    for k, o in ops.items():
        errores += _efectos(o["efectos"], f"{ctx}/{k}")
        if not isinstance(o.get("relacion"), (int, float)):
            errores.append(f"{ctx}/{k}: falta relacion")
        if "riesgo" in o:
            if not 0.0 < o["riesgo"]["prob"] < 1.0:
                errores.append(f"{ctx}/{k}: riesgo.prob fuera de (0, 1)")
            errores += _efectos(o["riesgo"]["efectos"], f"{ctx}/{k}/riesgo")
    for k, t in textos.items():
        errores += _texto(t, f"{ctx}/{k}", 40)
    return errores


def validar(voz: dict, leyes: dict, regiones: list, coalicion: list, elenco: dict, cartas: list, fuentes: set) -> None:
    """Lanza ValueError con todos los problemas juntos."""
    cfg = leyes["regiones_voz"]
    errores = []
    partidos = {p["id"] for p in coalicion}
    del_elenco = {p["id"]: p for p in elenco["personajes"]}
    temps = cfg["temperamentos"]
    ids, nombres = set(), set()
    for r in regiones:
        rid = r["id"]
        rg = voz["regiones"].get(rid)
        if rg is None:
            errores.append(f"región {rid}: falta en regiones_voz.json › regiones")
            continue
        if not rg.get("obras") or not rg.get("perfil") or not rg.get("lugar") or not rg.get("cargo_de"):
            errores.append(f"región {rid}: le falta lugar, cargo_de, perfil u obras")
        for o in rg.get("obras", []):
            errores += _texto(o, f"región {rid}/obras", 60)
        if len([g for g in voz["gobernadores"] if g["region"] == rid]) != 2:
            errores.append(f"región {rid}: debe tener titular y relevo de gobernador")
        if len([a for a in voz["alcaldes"] if a["region"] == rid]) != 3:
            errores.append(f"región {rid}: debe tener tres alcaldes")
        if not rg.get("capital") or int(rg.get("provincias", 0)) < 1 or int(rg.get("comunas", 0)) < int(rg.get("provincias", 0)):
            errores.append(f"región {rid}: le falta capital, provincias o comunas")
    for f in voz["gobernadores"] + voz["alcaldes"]:
        ctx = f"autoridad {f['id']}"
        nombre = del_elenco.get(f["id"], {}).get("nombre", "") if f.get("elenco") else f.get("nombre", "")
        if f["id"] in ids or nombre in nombres or not nombre:
            errores.append(f"{ctx}: id o nombre repetido o vacío")
        ids.add(f["id"])
        nombres.add(nombre)
        if f.get("elenco") and f["id"] not in del_elenco:
            errores.append(f"{ctx}: no está en elenco_ampliado.json")
        if not f.get("elenco"):
            errores += _texto(nombre, f"{ctx}/nombre", 40)
            if f.get("partido", "") not in partidos:
                errores.append(f"{ctx}: partido desconocido «{f.get('partido')}»")
            if not isinstance(f.get("retrato"), dict) or "fem" not in f["retrato"]:
                errores.append(f"{ctx}: retrato incompleto")
        if any(a in nombre.split() for a in REALES):
            errores.append(f"{ctx}: lleva el apellido de un gobernador real ({nombre})")
        if f["temperamento"] not in temps or f["temperamento"] not in voz["lineas"]:
            errores.append(f"{ctx}: temperamento desconocido «{f['temperamento']}»")
        if "comuna" in f:
            errores += _texto(f.get("obra", ""), f"{ctx}/obra", 60)
        if not f.get("elenco") and (any(not 0 <= f.get(k, -1) <= 100 for k in ("lealtad", "ambicion", "competencia"))
                                    or f.get("rasgo") not in leyes["personajes_profundidad"]["ficha"]["rasgos"]):
            errores.append(f"{ctx}: ficha incompleta (lealtad, ambición, competencia de 0 a 100 y rasgo de personajes_profundidad)")
    for t, bancos in voz["lineas"].items():
        for sit in SITUACIONES:
            if len(bancos.get(sit, [])) < 4:
                errores.append(f"líneas {t}/{sit}: menos de 4")
            for k, ln in enumerate(bancos.get(sit, [])):
                errores += _texto(ln, f"líneas {t}/{sit}[{k}]", 160)
    tx = voz["textos"]
    errores += _opciones(cfg["pedido"]["opciones"], tx["pedido"]["opciones"], "pedido")
    errores += _opciones(cfg["protesta"]["opciones"], tx["protesta_gob"]["opciones"], "protesta (gobernador)")
    errores += _opciones(cfg["protesta"]["opciones"], tx["protesta_alc"]["opciones"], "protesta (alcalde)")
    claves = {c["clave"]: c for c in tx["crisis"]}
    if set(claves) != set(cfg["crisis"]):
        errores.append(f"crisis distintas en leyes.json {sorted(cfg['crisis'])} y en los textos {sorted(claves)}")
    rids = {r["id"] for r in regiones}
    for k, c in cfg["crisis"].items():
        if k in claves:
            errores += _opciones(c["opciones"], claves[k]["opciones"], f"crisis {k}")
        errores += _efectos(c.get("inmediato", []), f"crisis {k}/inmediato")
        if not set(c["regiones"]) <= rids or any(m not in range(1, 13) for m in c["meses"]):
            errores.append(f"crisis {k}: regiones o meses inválidos")
        if not isinstance(c.get("desde", 0), int) or ("fuente" in c and c["fuente"].removeprefix("fuentes.json#") not in fuentes):
            errores.append(f"crisis {k}: «desde» no es un año o la fuente no está en fuentes.json")
    for k in ("pedido", "protesta_gob", "protesta_alc", "apoyo"):
        errores += _texto(tx[k]["titulo"].replace("{nombre}", "X" * 18).replace("{lugar}", "X" * 22), f"textos {k}/titulo", 60)
        errores += _texto(tx[k]["descripcion"], f"textos {k}/descripcion")
    for c in tx["crisis"]:
        errores += _texto(c["titulo"].replace("{lugar}", "X" * 22), f"crisis {c['clave']}/titulo", 60)
        errores += _texto(c["descripcion"], f"crisis {c['clave']}/descripcion")
    sectores = {s for rg in voz["regiones"].values() for s in rg.get("perfil", [])}
    ids_cartas = {c["id"] for c in cartas}
    for cid, pc in cfg["perfil_cartas"].items():
        if cid not in ids_cartas:
            errores.append(f"perfil_cartas: la carta {cid} no existe")
        if not set(pc["sectores"]) <= sectores or pc["signo"] not in (-1, 1):
            errores.append(f"perfil_cartas {cid}: sector desconocido o signo distinto de ±1")
    errores += _efectos(cfg["apoyo"]["efectos"], "apoyo") + _efectos(cfg["pedido"]["efectos_final"], "pedido/efectos_final")
    if cfg["gira_carta"] not in ids_cartas:
        errores.append(f"gira_carta: la carta {cfg['gira_carta']} no existe")
    if errores:
        raise ValueError("; ".join(errores[:20]) + (f" (y {len(errores) - 20} más)" if len(errores) > 20 else ""))
    print(f"[INFO] Voces regionales: {len(voz['gobernadores'])} gobernadores, {len(voz['alcaldes'])} alcaldes, {len(cfg['crisis'])} crisis")


def _cargar(n: str):
    return json.loads((DATA / n).read_text(encoding="utf-8"))


def validar_todo() -> None:
    """Carga los archivos y valida (para validate_data.py y el uso suelto)."""
    cartas = _cargar("cartas.json") + _cargar("cartas_curadas.json") + _cargar("cartas_reales.json")
    validar(_cargar("regiones_voz.json"), _cargar("leyes.json"), _cargar("regiones.json"), _cargar("coalicion.json"), _cargar("elenco_ampliado.json"), cartas,
            {f["id"] for f in _cargar("fuentes.json")})


if __name__ == "__main__":
    try:
        validar_todo()
        print("OK: voces regionales")
    except ValueError as e:
        print("ERROR:", e)
        sys.exit(1)
