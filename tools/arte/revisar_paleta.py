#!/usr/bin/env python3
"""Revisa que los colores dominantes de las ilustraciones sean de la paleta congelada (CLAUDE.md §5).

Para cada imagen: reduce a 8 colores, y cada color con al menos 3 % del área debe quedar cerca (distancia RGB ≤ 40)
de algún tramo entre dos colores de la paleta (las mezclas valen), y no puede ser verde ni morado.
Revisa además el peso (eventos y pantallas < 250 KB; cartas_id < 120 KB). Uso: python3 tools/arte/revisar_paleta.py [archivos...]
"""
import colorsys
import itertools
import sys
from pathlib import Path

from PIL import Image

RAIZ = Path(__file__).resolve().parents[2]
PALETA = ["#0B2236", "#16405F", "#F2C14E", "#C23B2E", "#FBF7EC", "#5BC0EB", "#07182A"]  # + el océano hondo de Tema
LIMITE_KB = 250
LIMITE_CARTAS_KB = 120  # cartas_id/ (las ilustraciones propias de una carta)
UMBRAL = 40.0


def _rgb(h):
    return tuple(int(h[i:i + 2], 16) for i in (1, 3, 5))


def _dist_tramo(p, a, b):
    ab = [y - x for x, y in zip(a, b)]
    ap = [y - x for x, y in zip(a, p)]
    n = sum(v * v for v in ab) or 1.0
    t = max(0.0, min(1.0, sum(x * y for x, y in zip(ap, ab)) / n))
    q = [x + v * t for x, v in zip(a, ab)]
    return sum((x - y) ** 2 for x, y in zip(p, q)) ** 0.5


def revisar(ruta):
    cols = [_rgb(h) for h in PALETA]
    tramos = list(itertools.combinations(cols, 2))
    im = Image.open(ruta).convert("RGB")
    chica = im.resize((160, max(1, round(160 * im.height / im.width))))
    q = chica.quantize(colors=8, method=Image.Quantize.MEDIANCUT)
    pal = q.getpalette()
    total = chica.width * chica.height
    problemas, filas = [], []
    for cuenta, idx in sorted(q.getcolors(), reverse=True):
        parte = cuenta / total
        c = tuple(pal[idx * 3:idx * 3 + 3])
        d = min(_dist_tramo(c, a, b) for a, b in tramos)
        h, s, v = colorsys.rgb_to_hsv(*(x / 255 for x in c))
        tono = h * 360
        verde = 75 <= tono <= 165 and s > 0.25 and v > 0.2
        morado = 255 <= tono <= 320 and s > 0.25 and v > 0.2
        filas.append("#%02X%02X%02X %4.1f%% d=%4.1f" % (*c, parte * 100, d))
        if parte >= 0.03 and (d > UMBRAL or verde or morado):
            problemas.append("#%02X%02X%02X (%.1f %%, distancia %.1f%s)" % (
                *c, parte * 100, d, ", verde" if verde else ", morado" if morado else ""))
    kb = Path(ruta).stat().st_size / 1024
    limite = LIMITE_CARTAS_KB if Path(ruta).parent.name.startswith("cartas") else LIMITE_KB
    if kb >= limite:
        problemas.append("pesa %.0f KB (máx %d)" % (kb, limite))
    return problemas, filas, kb, im.size


def main(args):
    rutas = [Path(a) for a in args] or sorted((RAIZ / "game/arte/eventos").glob("*.jpg")) + sorted(
        (RAIZ / "game/arte/pantallas").glob("*.jpg")) + sorted((RAIZ / "game/arte/cartas_id").glob("*.jpg"))
    fallos = 0
    for r in rutas:
        problemas, filas, kb, tam = revisar(r)
        estado = "OK" if not problemas else "REVISAR: " + "; ".join(problemas)
        print("%-40s %dx%d %5.0f KB  %s" % (r.relative_to(RAIZ) if r.is_absolute() else r, tam[0], tam[1], kb, estado))
        print("    " + " | ".join(filas[:5]))
        fallos += bool(problemas)
    print("paleta: %d imágenes, %d para revisar" % (len(rutas), fallos))
    return 1 if fallos else 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
