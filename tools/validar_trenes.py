#!/usr/bin/env python3
"""Valida data/trenes_efe.json (issue #113): ciudades y líneas con id único, color #RRGGBB, fuente, al menos 2 estaciones
sin repetir dentro de cada línea, y las combinaciones esperables (Estación Central en Santiago, Concepción en las líneas
del Biotren). Uso: python3 tools/validar_trenes.py   (sale con código 1 si hay problemas)."""
import json
import re
import sys
from pathlib import Path

RAIZ = Path(__file__).resolve().parents[1]


def main() -> int:
    d = json.loads((RAIZ / "data" / "trenes_efe.json").read_text(encoding="utf-8"))
    problemas = []
    for clave in ("fuente", "corte", "ciudades"):
        if clave not in d:
            problemas.append(f"falta «{clave}»")
    ids = set()
    for c in d.get("ciudades", []):
        if not c.get("lineas"):
            problemas.append(f"{c.get('id')}: sin líneas")
        for l in c.get("lineas", []):
            lid = l.get("id", "")
            if lid in ids:
                problemas.append(f"id repetido: {lid}")
            ids.add(lid)
            if not re.fullmatch(r"#[0-9A-Fa-f]{6}", l.get("color", "")):
                problemas.append(f"{lid}: color inválido")
            if not l.get("fuente"):
                problemas.append(f"{lid}: sin fuente")
            est = l.get("estaciones", [])
            if len(est) < 2:
                problemas.append(f"{lid}: menos de 2 estaciones")
            if len(set(est)) != len(est):
                problemas.append(f"{lid}: estaciones repetidas")
        for x in c.get("ascensores", {}).get("lista", []):
            if not (x.get("n") and x.get("abajo") and x.get("arriba") and isinstance(x.get("funciona"), bool)):
                problemas.append(f"ascensor incompleto: {x}")
            if x.get("n") in c["ascensores"]["cerrados"]:
                problemas.append(f"ascensor en las dos listas: {x['n']}")
        if "ascensores" in c and not c["ascensores"].get("fuente"):
            problemas.append("ascensores: sin fuente")
    por_id = {l["id"]: l for c in d.get("ciudades", []) for l in c.get("lineas", [])}
    for lid in ("nos", "rancagua", "chillan"):
        if lid in por_id and por_id[lid]["estaciones"][0] != "Estación Central":
            problemas.append(f"{lid}: debe partir en Estación Central")
    for lid in ("biotren_l1", "biotren_l2"):
        if lid in por_id and "Concepción" not in por_id[lid]["estaciones"]:
            problemas.append(f"{lid}: debe combinar en Concepción")
    for p in problemas:
        print("PROBLEMA trenes_efe:", p)
    if not problemas:
        print(f"OK: trenes_efe.json ({len(por_id)} líneas en {len(d['ciudades'])} ciudades)")
    return 1 if problemas else 0


if __name__ == "__main__":
    sys.exit(main())
