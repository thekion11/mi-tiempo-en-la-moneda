#!/usr/bin/env python3
"""Elenco ampliado (data/elenco_ampliado.json) y sus agendas (data/leyes.json › agendas_elenco): esquema, ids únicos, nombres
sin repetir, cada agenda con un tipo existente y de su grupo, opciones con efectos válidos y textos que ve el jugador sin emojis,
sin apellidos de políticos reales, sin insultos de bando y de 260 caracteres o menos. Lo llama tools/validate_data.py.
Uso suelto: python3 tools/validar_elenco.py
"""
import json
import sys
from pathlib import Path

import validar_textos

DATA = Path(__file__).resolve().parents[1] / "data"
INDICADORES = {"aprobacion", "capital", "cohesion", "fiscal", "riesgo_ejecucion"}


def _texto(t: str, ctx: str, lim: int = 260) -> list:
    errores = validar_textos.revisar(ctx, [{"descripcion": t}])
    if len(t) > lim:
        errores.append(f"{ctx}: {len(t)} caracteres (máx {lim})")
    return errores


def _efectos(efs: list, ctx: str) -> list:
    return [f"{ctx}: efecto inválido {ef}" for ef in efs if ef.get("ind") not in INDICADORES or not isinstance(ef.get("delta"), (int, float))]


def validar(elenco: dict, leyes: dict, validar_schema=None) -> None:
    """Lanza ValueError con todos los problemas juntos."""
    if validar_schema:
        validar_schema("elenco_ampliado.json", elenco)
    cfg = leyes.get("agendas_elenco", {})
    tipos = cfg.get("tipos", {})
    errores = []
    ids, nombres = set(), set()
    for p in elenco["personajes"]:
        ctx = f"elenco {p['id']}"
        if p["id"] in ids or p["nombre"] in nombres:
            errores.append(f"{ctx}: id o nombre repetido")
        ids.add(p["id"])
        nombres.add(p["nombre"])
        for campo in ("nombre", "rol", "rasgo", "nota"):
            if campo in p:
                errores += _texto(p[campo], f"{ctx}/{campo}")
        for i, a in enumerate(p["agenda"]):
            t = tipos.get(a["tipo"])
            if t is None:
                errores.append(f"{ctx}: agenda {i} de tipo desconocido «{a['tipo']}»")
            elif p["grupo"] not in t["grupos"]:
                errores.append(f"{ctx}: la agenda «{a['tipo']}» no es de su grupo ({p['grupo']})")
            errores += _texto(a["texto"], f"{ctx}/agenda[{i}]", 80)
        for sit, lista in p["lineas"].items():
            if len(lista) < 4:
                errores.append(f"{ctx}: el banco «{sit}» tiene menos de 4 líneas")
            for k, linea in enumerate(lista):
                errores += _texto(linea, f"{ctx}/lineas/{sit}[{k}]")
    for tid, t in tipos.items():
        ctx = f"agendas_elenco/{tid}"
        if "{nombre}" not in t["titulo"]:
            errores.append(f"{ctx}: el título debe nombrar al personaje con {{nombre}}")
        errores += _texto(t["titulo"].replace("{nombre}", "X" * 22), ctx + "/titulo", 60)
        if t["situacion"] not in ("saludo", "apoyo", "critica", "amenaza", "negociacion"):
            errores.append(f"{ctx}: situación desconocida")
        if len(t["opciones"]) < 2:
            errores.append(f"{ctx}: menos de dos opciones")
        for k, o in enumerate(t["opciones"]):
            errores += _texto(o["texto"], f"{ctx}/opciones[{k}]", 80)
            errores += _efectos(o["efectos"], f"{ctx}/opciones[{k}]")
            if "riesgo" in o:
                if not 0.0 < o["riesgo"]["prob"] < 1.0:
                    errores.append(f"{ctx}/opciones[{k}]: riesgo.prob fuera de (0, 1)")
                errores += _efectos(o["riesgo"]["efectos"], f"{ctx}/opciones[{k}]/riesgo")
            if "diferido" in o:
                errores += _efectos(o["diferido"]["efectos"], f"{ctx}/opciones[{k}]/diferido")
                errores += _texto(o["diferido"].get("texto", ""), f"{ctx}/opciones[{k}]/diferido")
        for c in t["condiciones"]:
            if ("ind" in c) == ("eco" in c) or ("bajo" in c) == ("alto" in c) or c["mult"] <= 0:
                errores.append(f"{ctx}: condición mal formada {c}")
        if t["avance"] <= 0 and not (t.get("empuje") and t["avance"] == 0):
            errores.append(f"{ctx}: avance debe ser positivo (o 0 en un tipo con «empuje»)")
    usados = {a["tipo"] for p in elenco["personajes"] for a in p["agenda"]}
    for tid in set(tipos) - usados:
        errores.append(f"agendas_elenco/{tid}: ningún personaje lo usa")
    if errores:
        raise ValueError("; ".join(errores[:20]) + (f" (y {len(errores) - 20} más)" if len(errores) > 20 else ""))
    print(f"[INFO] Elenco ampliado: {len(ids)} personajes, {sum(len(p['agenda']) for p in elenco['personajes'])} agendas")


if __name__ == "__main__":
    try:
        validar(json.loads((DATA / "elenco_ampliado.json").read_text(encoding="utf-8")), json.loads((DATA / "leyes.json").read_text(encoding="utf-8")))
        print("OK: elenco ampliado")
    except (ValueError, KeyError) as exc:
        print(f"ERROR: {exc}")
        sys.exit(1)
