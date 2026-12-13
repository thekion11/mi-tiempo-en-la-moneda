#!/usr/bin/env python3
"""Agrega a data/geo/regiones_mapa.json las islas oceánicas de Chile que el mapa muestra en recuadros (§FB, mejora #124):
Rapa Nui (Isla de Pascua) y Juan Fernández (isla Robinson Crusoe), ambas de la Región de Valparaíso.
Fuente: Natural Earth 1:50m admin-0 (dominio público; data/fuentes.json › natural_earth_2026), que sí trae las dos islas
(las regiones de simplificar_regiones.py dejan fuera las islas oceánicas). Se guardan en longitud y latitud reales:
cada recuadro tiene su propia escala.
Uso: python3 tools/geo/islas.py RUTA/ne_50m_admin_0_countries.geojson"""
import json
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
ISLAS = [("rapanui", "Rapa Nui", "Rapa Nui", (-110.0, -108.5, -27.6, -26.6)), ("juanfernandez", "Juan Fernández", "J. Fernández", (-79.5, -78.5, -34.0, -33.2))]


def main() -> None:
    d = json.load(open(sys.argv[1], encoding="utf-8"))
    chile = next(f for f in d["features"] if f["properties"]["ISO_A3"] == "CHL")
    polys = chile["geometry"]["coordinates"] if chile["geometry"]["type"] == "MultiPolygon" else [chile["geometry"]["coordinates"]]
    salida = {}
    for iid, nombre, corto, (lo0, lo1, la0, la1) in ISLAS:
        for p in polys:
            a = p[0]
            cx = sum(q[0] for q in a) / len(a)
            cy = sum(q[1] for q in a) / len(a)
            if lo0 <= cx <= lo1 and la0 <= cy <= la1:
                pts = a[:-1] if a[0] == a[-1] else a
                salida[iid] = {"nombre": nombre, "corto": corto, "region": "valparaiso", "lonlat": [[round(q[0], 3), round(q[1], 3)] for q in pts]}
        if iid not in salida:
            sys.exit(f"falta la isla {nombre} en la fuente")
    ruta = ROOT / "data" / "geo" / "regiones_mapa.json"
    geo = json.loads(ruta.read_text(encoding="utf-8"))
    geo["islas"] = salida
    ruta.write_text(json.dumps(geo, separators=(",", ":")), encoding="utf-8")
    print("OK:", ", ".join(f"{v['nombre']} ({len(v['lonlat'])} puntos)" for v in salida.values()))


if __name__ == "__main__":
    main()
