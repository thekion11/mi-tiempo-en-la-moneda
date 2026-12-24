#!/usr/bin/env python3
"""Mazo de eventos de campaña (data/campana_mazo.json, §R13 23-dic-2026): 60+ eventos con id único, título y descripción con
textos limpios (validar_textos), 2 a 4 opciones con efectos válidos y acotados, huella acotada, apuestas con probabilidad entre 0 y 1
y huella en contra negativa, rasgos y vías de entrada que existen en data/leyes.json, vuelta 0, 1 o 2, y {region} solo en los
eventos con región. Lo llama tools/validate_data.py. Uso suelto: python3 tools/validar_campana_mazo.py
"""
import json
import sys
from pathlib import Path

import validar_textos

DATA = Path(__file__).resolve().parents[1] / "data"
INDICADORES = {"aprobacion", "capital", "cohesion", "fiscal"}
TOPE_EFECTO = 5.0
TOPE_HUELLA = 2.0
MINIMO = 60


def validar(mazo: dict, leyes: dict) -> None:
    errores = []
    rasgos = set(leyes["personaje"]["rasgos"])
    vias = {"propio", "independiente", "existente"}
    for k in ("semana_desde", "prob_semana", "max_campana", "eventos"):
        if k not in mazo:
            errores.append(f"falta {k}")
    if not 0.0 < float(mazo.get("prob_semana", 0)) <= 1.0:
        errores.append("prob_semana fuera de (0, 1]")
    evs = mazo.get("eventos", [])
    if len(evs) < MINIMO:
        errores.append(f"el mazo tiene {len(evs)} eventos (mínimo {MINIMO})")
    ids = [e["id"] for e in evs]
    if len(ids) != len(set(ids)):
        errores.append("ids repetidos")
    for e in evs:
        ctx = e["id"]
        limpio = {k: e[k].replace("{region}", "Valparaíso").replace("{rival}", "Ana Pérez") for k in ("titulo", "descripcion")}
        errores += validar_textos.revisar("campana_mazo", {"id": ctx, **limpio})
        if "{region}" in e["descripcion"] and not e.get("region"):
            errores.append(f"{ctx}: usa {{region}} sin región")
        if e.get("ronda", 0) not in (0, 1, 2):
            errores.append(f"{ctx}: ronda inválida")
        req = e.get("requiere", {})
        if "rasgo" in req and req["rasgo"] not in rasgos:
            errores.append(f"{ctx}: rasgo desconocido {req['rasgo']}")
        if "afiliacion" in req and req["afiliacion"] not in vias:
            errores.append(f"{ctx}: vía de entrada desconocida {req['afiliacion']}")
        ops = e.get("opciones", [])
        if not 2 <= len(ops) <= 4:
            errores.append(f"{ctx}: {len(ops)} opciones (2 a 4)")
        for i, o in enumerate(ops):
            oc = f"{ctx}/{i}"
            errores += validar_textos.revisar("campana_mazo", {"id": oc, "texto": o["texto"]})
            for ef in o.get("efectos", []):
                if ef.get("ind") not in INDICADORES or abs(float(ef.get("delta", 99))) > TOPE_EFECTO:
                    errores.append(f"{oc}: efecto inválido {ef}")
            for k in ("huella", "huella_region", "huella_mal"):
                if abs(float(o.get(k, 0.0))) > TOPE_HUELLA:
                    errores.append(f"{oc}: {k} pasa de ±{TOPE_HUELLA}")
            if "riesgo" in o and (not 0.0 < float(o["riesgo"]) < 1.0 or float(o.get("huella_mal", 0.0)) >= 0.0):
                errores.append(f"{oc}: apuesta con riesgo fuera de (0, 1) o sin huella en contra negativa")
            if "rasgo" in o and o["rasgo"] not in rasgos:
                errores.append(f"{oc}: rasgo desconocido {o['rasgo']}")
            if o.get("huella_region") and not e.get("region"):
                errores.append(f"{oc}: huella_region en un evento sin región")
    sin_evento = rasgos - {e.get("requiere", {}).get("rasgo") for e in evs}
    if sin_evento:
        errores.append(f"rasgos sin evento propio: {sorted(sin_evento)}")
    if errores:
        raise ValueError("; ".join(errores[:20]) + (f" (y {len(errores) - 20} más)" if len(errores) > 20 else ""))
    print(f"[INFO] Mazo de campaña: {len(evs)} eventos ({sum(1 for e in evs if e.get('region'))} con región)")


def validar_todo() -> None:
    validar(json.loads((DATA / "campana_mazo.json").read_text(encoding="utf-8")), json.loads((DATA / "leyes.json").read_text(encoding="utf-8")))


if __name__ == "__main__":
    try:
        validar_todo()
        print("OK: mazo de campaña")
    except ValueError as e:
        print("ERROR:", e)
        sys.exit(1)
