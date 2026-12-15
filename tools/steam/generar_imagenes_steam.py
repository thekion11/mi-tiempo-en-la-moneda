#!/usr/bin/env python3
"""Imágenes de la tienda de Steam desde el arte propio del juego (docs/STEAM.md).

Fuentes, todas del repositorio: la ilustración del menú (game/arte/pantallas/menu.jpg), la portada vertical
(game/arte/marca/portada.jpg), la ilustración vectorial del fin de mandato (tools/arte/svg/fin_mandato.svg), la marca de
La Moneda del ícono (tools/arte/generar_icono.py), las letras del juego (Space Grotesk, game/fuentes/, OFL) y capturas
reales del juego en formato de escritorio hechas con Godot (tools/steam/capturas_steam.gd). Paleta de CLAUDE.md §5.

Salida (carpeta --salida, por defecto /mnt/project-files/fondo-audiovisual/steam/):
  capsula_cabecera_920x430.jpg     header capsule
  capsula_pequena_462x174.jpg      small capsule
  capsula_principal_1232x706.jpg   main capsule
  capsula_vertical_748x896.jpg     vertical capsule
  biblioteca_capsula_600x900.jpg   library capsule
  biblioteca_heroe_3840x1240.jpg   library hero (sin texto ni logo, como pide Steam)
  biblioteca_logo_1280x720.png     library logo (PNG con transparencia)
  captura_01..05_*.jpg             5 capturas 1920x1080
  iconos/ACH_*.jpg, ACH_*_gris.jpg íconos 256x256 de los 28 logros (logrado y no logrado)
  logros_steam.json / .csv         copia del mapa de logros (tools/steam/generar_logros_steam.py)
  hoja_de_contacto.jpg             todo junto, para revisar de un vistazo

Uso:
  xvfb-run -a -s "-screen 0 1920x1080x24" godot --path . --rendering-method gl_compatibility --resolution 1920x1080 \\
      -s tools/steam/capturas_steam.gd -- /tmp/steam_capturas
  python3 tools/steam/generar_imagenes_steam.py --capturas /tmp/steam_capturas [--salida carpeta]
"""
import argparse
import json
import shutil
import sys
from pathlib import Path

import cairosvg
from PIL import Image, ImageDraw, ImageEnhance, ImageFilter, ImageFont

RAIZ = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(RAIZ / "tools" / "arte"))
from generar_icono import moneda  # noqa: E402  (marca de La Moneda del ícono del juego)

OCEANO, PANEL, ORO, ROJO, CREMA = (11, 34, 54), (22, 64, 95), (242, 193, 78), (194, 59, 46), (251, 247, 236)
FUENTE = RAIZ / "game" / "fuentes" / "SpaceGrotesk.ttf"
MENU = RAIZ / "game" / "arte" / "pantallas" / "menu.jpg"
PORTADA = RAIZ / "game" / "arte" / "marca" / "portada.jpg"
SVG_FIN = RAIZ / "tools" / "arte" / "svg" / "fin_mandato.svg"
TITULO = ("Mis Años", "en La Moneda")
CAPTURAS = [  # nombre en la tienda -> captura de tools/steam/capturas_steam.gd
    ("captura_01_dia_de_gobierno", "dia"),
    ("captura_02_votacion_en_el_senado", "votacion"),
    ("captura_03_comite_nueva_linea_de_metro", "comite"),
    ("captura_04_mapa_urbano_del_metro", "urbano"),
    ("captura_05_final_del_mandato", "fin"),
]
PALABRAS_CORTAS = {"de", "del", "la", "las", "el", "los", "a", "al", "en", "un", "una", "por", "para", "y", "tus", "tu"}


def letra(tam: int) -> ImageFont.FreeTypeFont:
    f = ImageFont.truetype(str(FUENTE), tam)
    f.set_variation_by_name("Bold")
    return f


def cubrir(im: Image.Image, w: int, h: int, foco_x: float = 0.5, foco_y: float = 0.5) -> Image.Image:
    """Escala para cubrir w×h y recorta alrededor del foco (0 = izquierda/arriba, 1 = derecha/abajo)."""
    s = max(w / im.width, h / im.height)
    r = im.convert("RGB").resize((round(im.width * s), round(im.height * s)), Image.LANCZOS)
    x = round((r.width - w) * foco_x)
    y = round((r.height - h) * foco_y)
    return r.crop((x, y, x + w, y + h))


def degradado(w: int, h: int, desde: float, hasta: float, eje: str = "x", alfa_max: int = 235) -> Image.Image:
    """Capa océano que va de transparente (en `desde`) a casi opaca (en `hasta`), en fracciones del eje."""
    capa = Image.new("RGBA", (w, h), (*OCEANO, 0))
    px = capa.load()
    n = w if eje == "x" else h
    for i in range(n):
        t = (i / max(1, n - 1) - desde) / ((hasta - desde) or 1e-6)  # hasta < desde: se oscurece hacia el inicio del eje
        a = round(alfa_max * min(1.0, max(0.0, t)) ** 1.2)
        if eje == "x":
            for y in range(h):
                px[i, y] = (*OCEANO, a)
        else:
            for x in range(w):
                px[x, i] = (*OCEANO, a)
    return capa


def marca(ancho: int, alto: int, apilada: bool = False, con_marca: bool = True) -> Image.Image:
    """Logo del juego en RGBA transparente que cabe en ancho×alto: marca de La Moneda y «Mis Años / en La Moneda»
    (Space Grotesk 700, crema y oro) con un filo bajo el título en oro y rojo, y un halo oscuro para leerse sobre cualquier fondo."""
    base = 200  # se dibuja grande y se reduce al final
    f1, f2 = letra(base), letra(round(base * 0.74))
    medir = ImageDraw.Draw(Image.new("RGBA", (1, 1)))
    b1, b2 = medir.textbbox((0, 0), TITULO[0], font=f1), medir.textbbox((0, 0), TITULO[1], font=f2)
    w_txt = max(b1[2] - b1[0], b2[2] - b2[0])
    h1, h2 = b1[3] - b1[1], b2[3] - b2[1]
    sep = round(base * 0.22)
    filo = round(base * 0.07)
    h_txt = h1 + sep + h2 + sep + filo
    lado_marca = round(h_txt * 1.12) if con_marca else 0
    hueco = round(base * 0.35) if con_marca else 0
    if apilada:
        W, H = max(w_txt, lado_marca), lado_marca + hueco + h_txt
    else:
        W, H = lado_marca + hueco + w_txt, max(h_txt, lado_marca)
    pad = round(base * 0.35)
    capa = Image.new("RGBA", (W + 2 * pad, H + 2 * pad), (0, 0, 0, 0))
    d = ImageDraw.Draw(capa)
    if apilada:
        mx, my = pad + (W - lado_marca) // 2, pad
        tx, ty = pad + (W - w_txt) // 2, pad + lado_marca + hueco
    else:
        mx, my = pad, pad + (H - lado_marca) // 2
        tx, ty = pad + lado_marca + hueco, pad + (H - h_txt) // 2
    centrar = apilada
    x1 = tx + ((w_txt - (b1[2] - b1[0])) // 2 if centrar else 0)
    x2 = tx + ((w_txt - (b2[2] - b2[0])) // 2 if centrar else 0)
    d.text((x1 - b1[0], ty - b1[1]), TITULO[0], font=f1, fill=(*CREMA, 255))
    d.text((x2 - b2[0], ty + h1 + sep - b2[1]), TITULO[1], font=f2, fill=(*ORO, 255))
    fy = ty + h1 + sep + h2 + sep
    largo = round(w_txt * 0.42)
    fx = tx + ((w_txt - largo) // 2 if centrar else 0)
    d.rectangle([fx, fy, fx + round(largo * 0.62), fy + filo], fill=(*ORO, 255))
    d.rectangle([fx + round(largo * 0.62), fy, fx + largo, fy + filo], fill=(*ROJO, 255))
    if con_marca:
        m = moneda(lado_marca, 1.0, sangrado=False)
        capa.alpha_composite(m, (mx, my))
    halo = Image.new("RGBA", capa.size, (*OCEANO, 0))
    halo.putalpha(capa.getchannel("A").filter(ImageFilter.MaxFilter(9)).filter(ImageFilter.GaussianBlur(base * 0.12)).point(lambda a: min(255, int(a * 0.8))))
    halo.alpha_composite(capa)
    s = min(ancho / halo.width, alto / halo.height)
    return halo.resize((max(1, round(halo.width * s)), max(1, round(halo.height * s))), Image.LANCZOS)


def poner(fondo: Image.Image, logo: Image.Image, caja: tuple[int, int, int, int]) -> Image.Image:
    """Centra el logo en la caja (x0, y0, x1, y1) del fondo."""
    x0, y0, x1, y1 = caja
    out = fondo.convert("RGBA")
    out.alpha_composite(logo, (x0 + (x1 - x0 - logo.width) // 2, y0 + (y1 - y0 - logo.height) // 2))
    return out.convert("RGB")


def fondo_menu(w: int, h: int, desde: float, oscuro: int = 235) -> Image.Image:
    im = cubrir(Image.open(MENU), w, h, 0.0, 0.5).convert("RGBA")
    im.alpha_composite(degradado(w, h, desde, min(1.0, desde + 0.35), "x", oscuro))
    return im


def fondo_portada(w: int, h: int, alto_titulo: float) -> Image.Image:
    im = cubrir(Image.open(PORTADA), w, h, 0.5, 0.75).convert("RGBA")
    tapa = degradado(w, h, alto_titulo + 0.14, 0.0, "y", 225)  # oscuro arriba (donde va el título) y claro hacia abajo
    im.alpha_composite(tapa)
    return im


def capsulas(salida: Path) -> dict[str, Image.Image]:
    res = {}
    f = fondo_menu(920, 430, 0.42)
    res["capsula_cabecera_920x430.jpg"] = poner(f, marca(440, 320), (468, 30, 912, 400))
    f = fondo_menu(462, 174, 0.12, 240)  # chica: solo el título, lo más grande posible (Steam la muestra a veces a 231x87)
    res["capsula_pequena_462x174.jpg"] = poner(f, marca(330, 160, con_marca=False), (126, 6, 458, 168))
    f = fondo_menu(1232, 706, 0.45)
    res["capsula_principal_1232x706.jpg"] = poner(f, marca(540, 420), (660, 130, 1200, 576))
    f = fondo_portada(748, 896, 0.36)
    res["capsula_vertical_748x896.jpg"] = poner(f, marca(640, 300, apilada=True), (54, 28, 694, 330))
    f = fondo_portada(600, 900, 0.36)
    res["biblioteca_capsula_600x900.jpg"] = poner(f, marca(520, 300, apilada=True), (40, 30, 560, 332))
    png = cairosvg.svg2png(url=str(SVG_FIN), output_width=3840)
    import io
    fin = Image.open(io.BytesIO(png)).convert("RGB")
    y0 = round(fin.height * 0.17)
    res["biblioteca_heroe_3840x1240.jpg"] = fin.crop((0, y0, 3840, y0 + 1240))
    logo = Image.new("RGBA", (1280, 720), (0, 0, 0, 0))
    lg = marca(1180, 560)
    logo.alpha_composite(lg, ((1280 - lg.width) // 2, (720 - lg.height) // 2))
    res["biblioteca_logo_1280x720.png"] = logo
    for nombre, im in res.items():
        destino = salida / nombre
        if nombre.endswith(".png"):
            im.save(destino, optimize=True)
        else:
            im.save(destino, quality=92, optimize=True)
    return res


def capturas(origen: Path, salida: Path) -> dict[str, Image.Image]:
    res = {}
    for nombre, cap in CAPTURAS:
        ruta = origen / f"{cap}.png"
        if not ruta.exists():
            raise SystemExit(f"falta la captura {ruta} (corre tools/steam/capturas_steam.gd)")
        im = Image.open(ruta).convert("RGB")
        if im.size != (1920, 1080):
            im = cubrir(im, 1920, 1080)
        im.save(salida / f"{nombre}.jpg", quality=92, optimize=True)
        res[f"{nombre}.jpg"] = im
    return res


def iniciales(nombre: str) -> str:
    palabras = [p for p in nombre.replace("«", "").replace("»", "").split() if p.lower() not in PALABRAS_CORTAS]
    return "".join(p[0] for p in palabras[:2]).upper() or nombre[:2].upper()


def icono(texto: str, gris: bool) -> Image.Image:
    """Ícono 256x256 del logro: disco océano con aro de oro, iniciales del nombre y la banda tricolor de la marca abajo."""
    S = 4
    N = 256 * S
    im = Image.new("RGB", (N, N), OCEANO)
    d = ImageDraw.Draw(im)
    for i in range(N):  # degradado diagonal suave como el ícono del juego
        t = i / N
        d.line([(0, i), (N, i)], fill=tuple(round(a + (b - a) * t) for a, b in zip(PANEL, (7, 24, 42))))
    banda = [(30, 79, 156), CREMA, ROJO]
    for k, c in enumerate(banda):
        d.rectangle([0, N * (0.80 + k * 0.05), N, N * (0.85 + k * 0.05)], fill=c)
    r = N * 0.36
    cx, cy = N / 2, N * 0.42
    d.ellipse([cx - r, cy - r, cx + r, cy + r], fill=PANEL, outline=ORO, width=round(N * 0.03))
    f = letra(round(N * (0.30 if len(texto) > 1 else 0.36)))
    b = d.textbbox((0, 0), texto, font=f)
    d.text((cx - (b[2] - b[0]) / 2 - b[0], cy - (b[3] - b[1]) / 2 - b[1]), texto, font=f, fill=ORO)
    im = im.resize((256, 256), Image.LANCZOS)
    if gris:
        im = ImageEnhance.Brightness(im.convert("L").convert("RGB")).enhance(0.6)
    return im


def iconos(salida: Path) -> list[Image.Image]:
    mapa = json.loads((RAIZ / "tools" / "steam" / "logros_steam.json").read_text(encoding="utf-8"))
    carpeta = salida / "iconos"
    carpeta.mkdir(parents=True, exist_ok=True)
    muestras = []
    for lg in mapa["logros"]:
        t = iniciales(lg["es"]["nombre"])
        for gris in (False, True):
            im = icono(t, gris)
            im.save(carpeta / f"{lg['api_name']}{'_gris' if gris else ''}.jpg", quality=92)
            muestras.append(im)
    for nombre in ("logros_steam.json", "logros_steam.csv"):
        shutil.copy(RAIZ / "tools" / "steam" / nombre, salida / nombre)
    return muestras


def hoja(salida: Path, imgs: dict[str, Image.Image], icos: list[Image.Image]) -> None:
    """Hoja de contacto para revisar todo junto."""
    ancho = 1900
    filas: list[list[Image.Image]] = [[], [], [], []]
    for n, im in imgs.items():
        if n.startswith("captura"):
            filas[3].append(im)
        elif "heroe" in n or "logo" in n:
            filas[2].append(im)
        elif "vertical" in n or "biblioteca_capsula" in n:
            filas[1].append(im)
        else:
            filas[0].append(im)
    bloques = []
    for fila in filas:
        alto = 300 if fila is not filas[3] else 200
        piezas = []
        for im in fila:
            s = alto / im.height
            p = im.resize((round(im.width * s), alto), Image.LANCZOS).convert("RGBA")
            fondo = Image.new("RGBA", p.size, (60, 60, 60, 255)) if im.mode == "RGBA" else None
            if fondo is not None:
                fondo.alpha_composite(p)
                p = fondo
            piezas.append(p.convert("RGB"))
        w = sum(p.width for p in piezas) + 10 * (len(piezas) - 1)
        b = Image.new("RGB", (w, alto), (0, 0, 0))
        x = 0
        for p in piezas:
            b.paste(p, (x, 0))
            x += p.width + 10
        if b.width > ancho:
            b = b.resize((ancho, round(b.height * ancho / b.width)), Image.LANCZOS)
        bloques.append(b)
    tira = Image.new("RGB", (ancho, 70), (0, 0, 0))
    for i, ic in enumerate(icos[:54]):
        tira.paste(ic.resize((32, 32)), (4 + (i % 54) * 35, 4 if i % 2 == 0 else 36))
    bloques.append(tira)
    total = Image.new("RGB", (ancho, sum(b.height for b in bloques) + 10 * len(bloques)), (20, 20, 20))
    y = 0
    for b in bloques:
        total.paste(b, (0, y))
        y += b.height + 10
    total.save(salida / "hoja_de_contacto.jpg", quality=85)


def main() -> int:
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument("--capturas", default="/tmp/steam_capturas")
    ap.add_argument("--salida", default="/mnt/project-files/fondo-audiovisual/steam")
    a = ap.parse_args()
    salida = Path(a.salida)
    salida.mkdir(parents=True, exist_ok=True)
    imgs = capsulas(salida)
    imgs.update(capturas(Path(a.capturas), salida))
    icos = iconos(salida)
    hoja(salida, imgs, icos)
    for n, im in sorted(imgs.items()):
        print(f"{n}: {im.size[0]}x{im.size[1]} {im.mode}")
    print(f"iconos: {len(icos)} en {salida / 'iconos'}")
    return 0


if __name__ == "__main__":
    sys.exit(main())
