#!/usr/bin/env python3
"""Genera las ilustraciones vectoriales de Claude: escribe los SVG en tools/arte/svg/ y los JPG en game/arte/.

Uso:  python3 tools/arte/generar_svg.py            (todas)
      python3 tools/arte/generar_svg.py politica   (solo las que se nombran)
      python3 tools/arte/generar_svg.py --solo-svg (no rasteriza)
Rasteriza con cairosvg (pip install cairosvg) y guarda JPG con Pillow. Ver tools/arte/svg/README.md.
"""
import io
import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
import eventos_a  # noqa: E402
import eventos_b  # noqa: E402
import eventos_c  # noqa: E402
import eventos_d  # noqa: E402
import cartas_lineas  # noqa: E402
import consejos_lineas  # noqa: E402
import cartas_plan  # noqa: E402
import pantallas  # noqa: E402

RAIZ = Path(__file__).resolve().parents[2]
SVG_DIR = RAIZ / "tools/arte/svg"
LIMITE_KB = {"cartas_id": 120, "lineas": 120}  # cartas < 120 KB; eventos y pantallas < 250 KB (docs/GUIA_ARTE_GEMINI.md §2.7)

# nombre -> (función que devuelve el SVG, carpeta de destino en game/arte/)
PIEZAS = {}
for modulo, carpeta in ((eventos_a, "eventos"), (eventos_b, "eventos"), (eventos_c, "eventos"), (eventos_d, "eventos"), (pantallas, "pantallas"), (cartas_plan, "cartas_id"), (cartas_lineas, "lineas"), (consejos_lineas, "lineas")):
    for nombre, fn in modulo.PIEZAS.items():
        PIEZAS[nombre] = (fn, carpeta)


def franja_titulo(im, tope=0.2, y0=110, y1=760, rampa=90):
    """Baja las luces más fuertes donde el juego pone el título y la bajada del evento (filas ~190-690 del lienzo
    de 1080×1440, ver docs) para que el texto crema conserve contraste ≥ 4,5:1 sobre el velo de Tema.fondo_hero.
    Solo comprime la luminancia por encima de `tope`; los tonos oscuros y medios no cambian."""
    import numpy as np
    from PIL import Image
    a = np.asarray(im, dtype=np.float32) / 255.0
    lin = np.where(a <= 0.04045, a / 12.92, ((a + 0.055) / 1.055) ** 2.4)
    lum = lin @ np.array([0.2126, 0.7152, 0.0722], dtype=np.float32)
    nueva = np.where(lum > tope, tope + (lum - tope) * 0.2, lum)
    factor = np.where(lum > 1e-4, nueva / np.maximum(lum, 1e-4), 1.0)
    ys = np.arange(a.shape[0], dtype=np.float32)
    peso = np.clip(np.minimum((ys - y0) / rampa + 1, (y1 - ys) / rampa + 1), 0, 1)[:, None]
    factor = 1 + (factor - 1) * peso
    lin2 = lin * factor[..., None]
    srgb = np.where(lin2 <= 0.0031308, lin2 * 12.92, 1.055 * np.power(lin2, 1 / 2.4) - 0.055)
    return Image.fromarray(np.clip(srgb * 255 + 0.5, 0, 255).astype(np.uint8))


def rasterizar(svg_texto, destino, titulo=False, limite_kb=250):
    import cairosvg
    from PIL import Image
    png = cairosvg.svg2png(bytestring=svg_texto.encode("utf-8"))
    im = Image.open(io.BytesIO(png)).convert("RGB")
    if titulo:
        im = franja_titulo(im)
    for calidad in (85, 80, 75, 70):
        buf = io.BytesIO()
        im.save(buf, "JPEG", quality=calidad, optimize=True, progressive=True, subsampling="4:2:0")
        if buf.tell() < limite_kb * 1024:
            break
    destino.write_bytes(buf.getvalue())
    return im.size, buf.tell(), calidad


def main(args):
    solo_svg = "--solo-svg" in args
    pedidas = [a for a in args if not a.startswith("--")] or list(PIEZAS)
    SVG_DIR.mkdir(parents=True, exist_ok=True)
    for nombre in pedidas:
        fn, carpeta = PIEZAS[nombre]
        texto = fn()
        (SVG_DIR / ("%s.svg" % nombre)).write_text(texto, encoding="utf-8")
        if solo_svg:
            print("svg", nombre)
            continue
        destino = RAIZ / "game/arte" / carpeta / ("%s.jpg" % nombre)
        destino.parent.mkdir(parents=True, exist_ok=True)
        tam, peso, calidad = rasterizar(texto, destino, titulo=(carpeta == "eventos"), limite_kb=LIMITE_KB.get(carpeta, 250))
        print("%-14s %s %dx%d %d KB (calidad %d)" % (nombre, destino.relative_to(RAIZ), tam[0], tam[1], peso // 1024, calidad))
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
