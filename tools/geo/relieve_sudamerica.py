#!/usr/bin/env python3
"""Genera data/geo/relieve_sudamerica.png: sombreado de relieve de Sudamérica, alineado con data/geo/sudamerica.json.

La misma fuente y el mismo sombreado que tools/geo/relieve.py (AWS Terrain Tiles, formato terrarium; derivados de SRTM y otros modelos
públicos). Sale negro o blanco con alfa, para ponerlo sobre el color de cada país, y vacío fuera de los países que el juego dibuja.
Uso: python3 tools/geo/relieve_sudamerica.py [zoom=5]
"""
import json
import math
import sys
from concurrent.futures import ThreadPoolExecutor

import numpy as np
from PIL import Image, ImageDraw
from relieve import ROOT, bajar, tile_xy

ALTO = 900  # píxeles de alto; el ancho sale de la proporción del mapa
EXAGERACION = 9.0  # a esta escala la pendiente media es menor que en el mapa de Chile


def main() -> int:
    z = int(sys.argv[1]) if len(sys.argv) > 1 else 5
    geo = json.loads((ROOT / "data/geo/sudamerica.json").read_text(encoding="utf-8"))
    pr, ancho_rel = geo["proy"], geo["ancho_rel"]
    ancho = round(ALTO * ancho_rel)
    u = (np.arange(ancho) + 0.5) / ancho * ancho_rel
    v = (np.arange(ALTO) + 0.5) / ALTO
    lon = (u[None, :] * pr["alto"] + pr["x0"]) / pr["coslat"] + 0.0 * v[:, None]
    lat = pr["y1"] - v[:, None] * pr["alto"] + 0.0 * u[None, :]
    xa, ya = tile_xy(float(lon.min()), float(lat.max()), z)
    xb, yb = tile_xy(float(lon.max()), float(lat.min()), z)
    xs, ys = range(int(xa), int(xb) + 1), range(int(ya), int(yb) + 1)
    print(f"{len(xs) * len(ys)} teselas (z={z})")
    with ThreadPoolExecutor(8) as ex:
        res = dict(ex.map(bajar, [(z, x, y) for x in xs for y in ys]))
    mosaico = np.zeros((len(ys) * 256, len(xs) * 256))
    for (x, y), rgb in res.items():
        mosaico[(y - ys[0]) * 256:(y - ys[0] + 1) * 256, (x - xs[0]) * 256:(x - xs[0] + 1) * 256] = rgb[..., 0] * 256.0 + rgb[..., 1] + rgb[..., 2] / 256.0 - 32768.0
    n = 2 ** z
    tx = (lon + 180.0) / 360.0 * n
    ty = (1.0 - np.arcsinh(np.tan(np.radians(lat))) / math.pi) / 2.0 * n
    px = np.clip((tx - xs[0]) * 256.0, 0, mosaico.shape[1] - 1.001)
    py = np.clip((ty - ys[0]) * 256.0, 0, mosaico.shape[0] - 1.001)
    x0, y0 = px.astype(int), py.astype(int)
    fx, fy = px - x0, py - y0
    el = np.maximum(mosaico[y0, x0] * (1 - fx) * (1 - fy) + mosaico[y0, x0 + 1] * fx * (1 - fy) + mosaico[y0 + 1, x0] * (1 - fx) * fy + mosaico[y0 + 1, x0 + 1] * fx * fy, 0.0)
    celda = pr["alto"] * 111_320.0 / ALTO
    dy, dx = np.gradient(el * EXAGERACION, celda, celda)  # luz desde el noroeste, a 42 grados
    pend, asp = np.arctan(np.hypot(dx, dy)), np.arctan2(-dy, dx)
    alt = math.radians(42.0)
    delta = math.sin(alt) * np.cos(pend) + math.cos(alt) * np.sin(pend) * np.cos(math.radians(315.0) - asp) - math.sin(alt)
    oscuro, luz = np.clip(-delta * 1.7, 0, 0.55), np.clip(delta * 1.3, 0, 0.36)
    nieve = np.clip((el - 3600.0) / 3200.0, 0, 0.42)
    rgba = np.zeros((ALTO, ancho, 4))
    rgba[..., 3] = oscuro
    m = luz > oscuro
    rgba[m, :3], rgba[m, 3] = 1.0, luz[m]
    m = (nieve > rgba[..., 3]) & (el > 3600)
    rgba[m, :3], rgba[m, 3] = 0.95, nieve[m]
    mascara = Image.new("L", (ancho, ALTO), 0)  # solo donde el juego dibuja un país
    lapiz = ImageDraw.Draw(mascara)
    for pais in geo["paises"].values():
        for c in pais["contornos"]:
            lapiz.polygon([(p[0] / ancho_rel * ancho, p[1] * ALTO) for p in c], fill=255)
    rgba[np.array(mascara) == 0] = 0.0
    destino = ROOT / "data/geo/relieve_sudamerica.png"
    Image.fromarray((rgba * 255).astype(np.uint8), "RGBA").save(destino, optimize=True)
    print(f"OK: {destino} ({destino.stat().st_size // 1024} KB, {ancho}x{ALTO})")
    return 0


if __name__ == "__main__":
    sys.exit(main())
