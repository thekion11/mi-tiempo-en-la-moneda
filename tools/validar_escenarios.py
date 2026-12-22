#!/usr/bin/env python3
"""Valida los escenarios de data/escenarios/ (editor de escenarios, docs/ESCENARIOS.md, §FD).

Mismas reglas que sim/escenario.gd (formato, campos conocidos, ids existentes, sigla y color, ideología entre -1 y 1, sumas de escaños,
cantidad de partidos, siglas y nombres únicos, ministros y partidos que existen, fuerza por región), para los escenarios que trae el juego y los que el autor
elija para la galería. La prueba de Godot tests/test_escenario.gd revisa lo mismo con el código del juego.
Uso: python3 tools/validar_escenarios.py [archivo.json ...]   (sin argumentos: todos los de data/escenarios/)
"""
import json
import re
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
DATA = ROOT / "data"
RAIZ = {"formato", "version", "id", "titulo", "autor", "descripcion", "ficcion", "partidos", "ministros", "fuerza_regional", "inicio", "bancada_propia", "gabinete_sugerido"}
NO_ESCENARIOS = {"reglas.json", "logros.json"}  # archivos de data/escenarios/ que no son escenarios (Escenario.NO_ESCENARIOS)
INICIOS = {"campana", "gobierno"}
CAMPOS = {"nombre", "sigla", "alias_bloque", "color", "ideologia", "region_fuerte", "lider_nombre", "escanos_senado", "escanos_camara"}
TEXTOS = {"nombre", "alias_bloque", "lider_nombre"}
SIN_MILITANCIA = "independiente"


def _num(v) -> bool:
    return isinstance(v, (int, float)) and not isinstance(v, bool)


def _entero(v) -> bool:
    return _num(v) and float(v).is_integer()


def _invisible(c: str, reglas: dict) -> bool:
    u = ord(c)
    return u < 32 or any(a <= u <= b for a, b in reglas.get("caracteres_invisibles", []))


def _texto(t, maximo: int, reglas: dict, obligatorio: bool = True) -> str:
    if t is None and not obligatorio:
        return ""
    if not isinstance(t, str):
        return "debe ser texto"
    if not t.strip():
        return "no puede quedar vacío" if obligatorio else ""
    if len(t) > maximo:
        return f"tiene más de {maximo} caracteres"
    for p in reglas["prohibido_en_textos"]:
        if p in t.lower():
            return f"no puede llevar «{p}»"
    if any(_invisible(c, reglas) for c in t):
        return "tiene un carácter no permitido"
    return ""


def _campos(c: dict, quien: str, reglas: dict, regiones: set, hc: dict, extra: set, err: list) -> None:
    for k, v in c.items():
        if k not in CAMPOS and k not in extra:
            err.append(f"{quien}: campo desconocido «{k}»")
        elif k in TEXTOS:
            m = _texto(v, reglas["max_alias" if k == "lider_nombre" else "max_nombre"], reglas)
            if m:
                err.append(f"{quien}: «{k}» {m}")
        elif k == "sigla" and not (isinstance(v, str) and re.fullmatch(reglas["patron_sigla"].strip("^$"), v)):
            err.append(f"{quien}: sigla no válida")
        elif k == "color" and not (isinstance(v, str) and re.fullmatch(reglas["patron_color"].strip("^$"), v)):
            err.append(f"{quien}: color no válido")
        elif k == "region_fuerte" and (not isinstance(v, str) or v not in regiones):
            err.append(f"{quien}: región desconocida «{v}»")
        elif k == "ideologia":
            if not isinstance(v, dict) or any(e not in ("eco", "inst") or not _num(x) or abs(x) > 1 for e, x in v.items()):
                err.append(f"{quien}: ideología fuera de [-1, 1] o con ejes desconocidos")
        elif k in ("escanos_senado", "escanos_camara"):
            tope = hc["total_senadores" if k == "escanos_senado" else "total_diputados"]
            if not _entero(v) or not 0 <= v <= tope:
                err.append(f"{quien}: «{k}» va de 0 a {tope}")


def _inicio(e: dict, final: dict, ministros: list, hc: dict, err: list, coalicion_base: list = ()) -> None:
    """Campos de la Fase 4 (sim/inicio_escenario.gd): inicio, bancada_propia y gabinete_sugerido."""
    if "inicio" in e and e["inicio"] not in INICIOS:
        err.append("«inicio» va como «campana» o «gobierno»")
    b = e.get("bancada_propia")
    if b is not None:
        if e.get("inicio") != "gobierno":
            err.append("«bancada_propia» solo sirve si el escenario empieza en el gobierno")
        err += [f"«bancada_propia»: campo desconocido «{k}»" for k in b if k not in ("senadores", "diputados")]
        for k, clave, total in (("senadores", "escanos_senado", hc["total_senadores"]), ("diputados", "escanos_camara", hc["total_diputados"])):
            v = b.get(k)
            if not _entero(v) or not 0 <= v <= total:
                err.append(f"«bancada_propia.{k}» va de 0 a {total}")
            elif v + (sum(int(p.get(clave, 0)) for p in coalicion_base) if e.get("fuerza_regional") else sum(int(p.get(clave, 0)) for p in final.values())) > total:
                err.append(f"tu bancada ({v} {k}) y los partidos pasan de {total}")
    por_id = {m["id"]: m for m in ministros}
    for slot, mid in e.get("gabinete_sugerido", {}).items():
        if not isinstance(mid, str) or mid not in por_id or por_id[mid].get("ministerio", mid) != slot:
            err.append(f"gabinete sugerido: «{mid}» no es un candidato a «{slot}»")


def validar(e, reglas: dict, coalicion: list, ministros: list, regiones: set, hc: dict) -> list:
    err: list = []
    if not isinstance(e, dict):
        return ["no es un objeto JSON"]
    if len(json.dumps(e, ensure_ascii=False)) > reglas["max_bytes"]:
        err.append("pesa demasiado")
    if e.get("formato") != reglas["formato"] or not _entero(e.get("version")) or e.get("version") != reglas["version"]:
        err.append("formato o versión desconocidos")
    err += [f"campo desconocido «{k}»" for k in e if k not in RAIZ]
    if not isinstance(e.get("id"), str) or not re.fullmatch(reglas["patron_id"].strip("^$"), e["id"]):
        err.append("id no válido")
    for campo, tope, oblig in (("titulo", "max_titulo", True), ("autor", "max_autor", False), ("descripcion", "max_descripcion", False)):
        m = _texto(e.get(campo), reglas[tope], reglas, oblig)
        if m:
            err.append(f"«{campo}» {m}")
    if "ficcion" in e and not isinstance(e["ficcion"], bool):
        err.append("«ficcion» debe ser verdadero o falso")
    if not isinstance(e.get("inicio", ""), str) or not isinstance(e.get("bancada_propia", {}), dict) or not isinstance(e.get("gabinete_sugerido", {}), dict):
        err.append("«inicio», «bancada_propia» o «gabinete_sugerido» con otra forma")
    ps = e.get("partidos", {})
    if not isinstance(ps, dict) or not isinstance(ps.get("quitar", []), list) or not isinstance(ps.get("cambiar", {}), dict) or not isinstance(ps.get("agregar", []), list) or not isinstance(e.get("ministros", {}), dict):
        err.append("«partidos» o «ministros» con otra forma")
    elif any(k not in ("quitar", "cambiar", "agregar") for k in ps):
        err.append("«partidos» con una sección desconocida")
    if err:
        return err
    orig = {p["id"]: p for p in coalicion}
    quitar = ps.get("quitar", [])
    if any(not isinstance(q, str) for q in quitar):
        return ["«quitar» debe ser una lista de ids"]
    if len(set(quitar)) != len(quitar) or any(q not in orig for q in quitar):
        err.append("«quitar» con ids desconocidos o repetidos")
    final = {}
    for pid, p in orig.items():
        if pid in quitar:
            continue
        q = dict(p)
        cambio = ps.get("cambiar", {}).get(pid, {})
        if not isinstance(cambio, dict):
            err.append(f"partido «{pid}»: debe ser un objeto")
            continue
        _campos(cambio, f"partido «{pid}»", reglas, regiones, hc, set(), err)
        q.update({k: v for k, v in cambio.items() if k not in ("ideologia", "lider_nombre")})
        final[pid] = q
    err += [f"no se puede cambiar «{k}»" for k in ps.get("cambiar", {}) if k not in orig or k in quitar]
    for a in ps.get("agregar", []):
        if not isinstance(a, dict):
            err.append("cada partido agregado debe ser un objeto")
            continue
        pid = a.get("id", "")
        if not isinstance(pid, str) or not re.fullmatch(reglas["patron_id"].strip("^$"), pid) or pid in orig or pid in final or pid == SIN_MILITANCIA:
            err.append(f"partido agregado con id no válido «{pid}»")
        if not isinstance(a.get("basado_en"), str) or a.get("basado_en") not in orig:
            err.append(f"«{pid}» debe basarse en un partido existente")
        if not isinstance(a.get("nombre"), str) or not isinstance(a.get("sigla"), str):
            err.append(f"«{pid}» necesita nombre y sigla")
        _campos(a, f"partido «{pid}»", reglas, regiones, hc, {"id", "basado_en"}, err)
        base = orig.get(a.get("basado_en")) if isinstance(a.get("basado_en"), str) else None
        q = dict(base or {}, escanos_senado=0, escanos_camara=0)
        q.update(a)
        final[str(pid)] = q
    if not reglas["min_partidos"] <= len(final) <= reglas["max_partidos"]:
        err.append(f"tiene {len(final)} partidos (de {reglas['min_partidos']} a {reglas['max_partidos']})")
    for clave, nombre in (("sigla", "sigla"), ("nombre", "nombre")):
        vistos = [str(p.get(clave, "")).lower() for p in final.values()]
        err += [f"{nombre} repetida: «{v}»" for v in sorted({v for v in vistos if vistos.count(v) > 1})]
    fz = e.get("fuerza_regional")
    if fz is not None:
        if not isinstance(fz, dict):
            err.append("«fuerza_regional» debe ser un objeto")
        else:
            for reg, fila in fz.items():
                if reg not in regiones or not isinstance(fila, dict):
                    err.append(f"«fuerza_regional»: región desconocida «{reg}»")
                    continue
                for pid, v in fila.items():
                    if pid not in final:
                        err.append(f"«fuerza_regional» en «{reg}»: «{pid}» no está en el escenario")
                    elif not _num(v) or not 0 <= v <= 100:
                        err.append(f"«fuerza_regional» en «{reg}»: la fuerza de «{pid}» va de 0 a 100")
                if sum(v for v in fila.values() if _num(v)) <= 0:
                    err.append(f"«fuerza_regional» en «{reg}»: algún partido debe tener fuerza")
    for clave, total in (("escanos_senado", hc["total_senadores"]), ("escanos_camara", hc["total_diputados"])):
        if fz:  # con fuerza por región los escaños se recalculan y suman lo mismo que los partidos del juego
            break
        suma = sum(int(p.get(clave, 0)) for p in final.values())
        if suma > total:
            err.append(f"«{clave}» suma {suma} y el máximo es {total}")
    _inicio(e, final, ministros, hc, err, coalicion)
    ids_min = {m["id"] for m in ministros}
    for mid, c in e.get("ministros", {}).items():
        if mid not in ids_min or not isinstance(c, dict):
            err.append(f"ministro desconocido «{mid}»")
            continue
        err += [f"ministro «{mid}»: campo desconocido «{k}»" for k in c if k not in ("alias", "partido")]
        if "partido" in c and (not isinstance(c["partido"], str) or (c["partido"] not in final and c["partido"] != SIN_MILITANCIA)):
            err.append(f"ministro «{mid}»: partido «{c['partido']}» no está en el escenario")
        if "alias" in c and _texto(c["alias"], reglas["max_alias"], reglas):
            err.append(f"ministro «{mid}»: alias no válido")
    return err


def main() -> int:
    reglas = json.loads((DATA / "escenarios" / "reglas.json").read_text(encoding="utf-8"))
    coalicion = json.loads((DATA / "coalicion.json").read_text(encoding="utf-8"))
    ministros = json.loads((DATA / "ministros.json").read_text(encoding="utf-8"))
    regiones = {r["id"] for r in json.loads((DATA / "regiones.json").read_text(encoding="utf-8"))}
    hc = json.loads((DATA / "leyes.json").read_text(encoding="utf-8"))["hemiciclo"]
    archivos = [Path(a) for a in sys.argv[1:]] or sorted(p for p in (DATA / "escenarios").glob("*.json") if p.name not in NO_ESCENARIOS)
    fallos = 0
    for f in archivos:
        e = json.loads(f.read_text(encoding="utf-8"))
        err = validar(e, reglas, coalicion, ministros, regiones, hc)
        if not sys.argv[1:] and isinstance(e, dict) and e.get("id") != f.stem:
            err.append("el id no coincide con el nombre del archivo")
        for x in err:
            print(f"ERROR {f.name}: {x}")
        fallos += len(err)
    if not fallos:
        print(f"OK: {len(archivos)} escenarios válidos")
    return 1 if fallos else 0


if __name__ == "__main__":
    sys.exit(main())
