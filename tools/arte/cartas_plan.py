"""Ilustraciones propias de cartas del plan del dueño (ronda 4, 14-dic-2026): game/arte/cartas_id/<id>.jpg.

Las cartas `plan_*` (data/cartas_curadas.json, §BI) usaban el arte genérico de su categoría. Estas piezas siguen el estilo
plano azul y oro de las ilustraciones vectoriales de cartas (p. ej. cartas/seguridad_justicia.jpg): lienzo 640×512, se
ve a unos 90 a 200 px de ancho en la mano, así que el sujeto es grande, de silueta simple y con mucho contraste; el tercio
de abajo es más oscuro. Sin texto, logos, banderas ni personas reconocibles.
"""
import math
import random

from svg_base import (CR, CR2, CR3, OC, OC2, OR, OR2, OR3, PA, PA2, PA3, RO, camino, cielo, circ, cordillera, elip,
                      estrellas, g, halo, linea, mezcla, poly, rect, svg, vineta)

W, H = 640, 512


def _cierre(cuerpo):
    pie = ('<defs><linearGradient id="pie" x1="0" y1="0" x2="0" y2="1"><stop offset="0" stop-color="%s" stop-opacity="0"/>'
           '<stop offset="1" stop-color="%s" stop-opacity="0.75"/></linearGradient></defs>'
           '<rect x="0" y="%d" width="%d" height="%d" fill="url(#pie)"/>' % (OC, OC, H * 2 // 3, W, H // 3 + 1))
    return svg(W, H, cuerpo + vineta(W, H, 0.45, 0.42) + pie)


def _fondo(semilla, cerros=True):
    s = [cielo(W, H, OC, PA), estrellas(25, 0, 0, W, 150, semilla, rmax=2)]
    if cerros:
        s.append(cordillera(300, 120, semilla, mezcla(OC, PA, 0.55), picos=5, ancho=W, fondo=H + 20, nieve=CR3))
    return "".join(s)


def plan_refinacion_cobre():
    """Refinería: nave industrial, chimenea limpia y cátodos de cobre recién salidos."""
    s = [_fondo(3)]
    s.append(halo(450, 120, 60, OR, 3, 0.15) + circ(450, 120, 30, OR3))
    s.append(rect(60, 210, 330, 170, PA2) + poly([(60, 210), (225, 150), (390, 210)], PA3))
    for k in range(5):
        s.append(rect(84 + k * 62, 250, 36, 60, OR, op=0.75))
    s.append(rect(400, 110, 40, 270, CR2) + rect(400, 140, 40, 12, RO) + rect(400, 170, 40, 12, RO))
    for k in range(3):
        s.append(circ(430 + k * 30, 90 - k * 22, 16 + k * 6, CR, 0.18))
    s.append(rect(0, 380, W, 140, mezcla(OC, PA, 0.4)))
    for i in range(4):  # cátodos
        x, y = 300 + i * 18, 440 - i * 22
        s.append(rect(x, y - 26, 260, 26, OR2) + poly([(x, y - 26), (x + 260, y - 26), (x + 276, y - 38), (x + 16, y - 38)], OR3 if i % 2 else OR))
    return _cierre("".join(s))


def plan_litio_baterias():
    """Salar con pozas de evaporación en colores de la paleta y una batería grande en primer plano."""
    s = [_fondo(5)]
    s.append(poly([(-10, 300), (650, 280), (650, 520), (-10, 520)], mezcla(PA, CR, 0.18)))
    colores = (mezcla(PA, CR, 0.5), mezcla(OR, CR, 0.5), mezcla(PA3, CR, 0.4), OR3, mezcla(PA, CR, 0.6))
    for i in range(5):
        for j in range(2):
            x, y = 30 + i * 120 - j * 30, 310 + j * 60
            s.append(poly([(x, y), (x + 110, y - 4), (x + 100, y + 48), (x - 10, y + 52)], colores[(i + j) % 5]))
    # batería
    s.append(rect(220, 170, 200, 290, OC2, rx=18) + rect(232, 182, 176, 266, PA2, rx=12) + rect(280, 146, 80, 30, CR2, rx=6))
    for k in range(4):
        s.append(rect(246, 390 - k * 64, 148, 50, OR if k < 3 else OC2, rx=6))
    s.append(poly([(330, 196), (296, 270), (326, 270), (306, 330), (352, 248), (322, 248)], CR))
    return _cierre("".join(s))


def plan_hidrogeno_enap():
    """Hidrógeno verde: aerogeneradores, estanques esféricos y la tubería hacia la refinería."""
    s = [_fondo(7)]
    for x, h in ((90, 230), (190, 200), (540, 240)):
        s.append(linea(x, 400, x, 400 - h, CR2, 8))
        for a in (0, 120, 240):
            r = math.radians(a + 20)
            s.append(linea(x, 400 - h, x + 80 * math.cos(r), 400 - h + 80 * math.sin(r), CR, 7))
        s.append(circ(x, 400 - h, 9, OR))
    s.append(rect(0, 400, W, 120, mezcla(OC, PA, 0.45)))
    for cx, r in ((330, 90), (450, 70)):  # estanques
        s.append(linea(cx - r * 0.6, 400, cx - r * 0.6, 340, PA3, 10) + linea(cx + r * 0.6, 400, cx + r * 0.6, 340, PA3, 10))
        s.append(circ(cx, 400 - r - 30, r, CR2) + circ(cx - r * 0.3, 400 - r * 1.3 - 30, r * 0.35, CR, 0.6))
        s.append(rect(cx - r, 400 - r - 34, 2 * r, 8, OR2))
    s.append(linea(20, 450, 620, 450, OR, 14) + linea(20, 450, 620, 450, OR3, 4))
    s.append(circ(260, 450, 12, RO))
    return _cierre("".join(s))


def plan_desaladoras():
    """Desaladora solar en la costa del norte: paneles, la planta y el agua que sube por la tubería."""
    s = [_fondo(9, cerros=False)]
    s.append(halo(520, 110, 70, OR, 3, 0.18) + circ(520, 110, 38, OR))
    s.append(poly([(-10, 250), (200, 210), (420, 240), (650, 200), (650, 520), (-10, 520)], PA2))
    s.append(poly([(-10, 380), (650, 380), (650, 520), (-10, 520)], mezcla(OC, PA, 0.6)))
    for k in range(5):
        s.append(linea(20 + k * 130, 410 + k * 8, 100 + k * 130, 410 + k * 8, CR3, 3, op=0.5))
    for i in range(4):  # paneles solares
        for j in range(2):
            x, y = 330 + i * 70 + j * 20, 260 + j * 40
            s.append(poly([(x, y), (x + 58, y), (x + 48, y + 26), (x - 10, y + 26)], PA3) + linea(x + 24, y, x + 19, y + 26, CR2, 2))
    s.append(rect(70, 260, 200, 120, CR2) + rect(70, 252, 200, 12, CR3))
    for k in range(4):
        s.append(rect(90 + k * 44, 290, 28, 50, PA2))
    s.append(linea(270, 340, 620, 200, OR, 14) + linea(270, 340, 620, 200, OR3, 4))
    s.append(circ(170, 330, 14, RO))
    for k in range(4):
        s.append(circ(140 + k * 22, 430 + (k % 2) * 6, 7, CR, 0.6))
    return _cierre("".join(s))


def plan_carretera_hidrica():
    """Canal nacional de agua: un acueducto de arcos cruza el valle de sur a norte."""
    s = [_fondo(11)]
    s.append(poly([(-10, 330), (650, 300), (650, 520), (-10, 520)], mezcla(PA, OC, 0.2)))
    for k in range(8):  # arcos en perspectiva
        e = 1 - k * 0.1
        x = 40 + k * 74
        y = 420 - k * 18
        s.append(rect(x, y - 140 * e, 70 * e, 140 * e, CR2))
        s.append(rect(x + 14 * e, y - 100 * e, 42 * e, 100 * e, mezcla(PA, OC, 0.2)) + circ(x + 35 * e, y - 100 * e, 21 * e, mezcla(PA, OC, 0.2)))
    s.append(poly([(30, 270), (640, 150), (640, 170), (30, 296)], CR3))
    s.append(poly([(30, 262), (640, 144), (640, 156), (30, 274)], OR))
    s.append(poly([(30, 266), (640, 147), (640, 152), (30, 270)], OR3))
    s.append(rect(560, 140, 60, 10, RO, rx=3))  # compuerta
    return _cierre("".join(s))


def plan_exportar_agua():
    """Agua dulce del sur: glaciar azul y crema, y un buque cisterna que zarpa por el fiordo."""
    s = [_fondo(13, cerros=False)]
    s.append(cordillera(320, 200, 13, mezcla(OC, PA, 0.6), picos=4, ancho=W, fondo=520, nieve=CR2))
    s.append(poly([(200, 330), (300, 190), (360, 210), (460, 330)], CR2) + poly([(300, 190), (330, 330), (360, 210)], CR))
    for k in range(4):
        s.append(linea(240 + k * 50, 330, 270 + k * 40, 220, PA3, 3, op=0.5))
    s.append(rect(-10, 330, 660, 200, mezcla(OC, PA, 0.5)))
    for k in range(5):
        s.append(linea(40 + k * 120, 360 + k * 18, 120 + k * 120, 360 + k * 18, CR3, 3, op=0.45))
    buque = (poly([(-170, 0), (170, 0), (150, 40), (-150, 40)], CR2) + rect(110, -60, 50, 60, CR3)
             + elip(-90, -14, 44, 16, OR) + elip(0, -14, 44, 16, OR) + elip(-45, -24, 44, 16, OR3) + rect(-170, 18, 340, 6, RO))
    s.append(g(330, 420, buque, escala=1.1))
    return _cierre("".join(s))


def plan_empresa_ia():
    """Empresa estatal de tecnología: un chip grande con pistas doradas sobre la ciudad nocturna."""
    s = [_fondo(15, cerros=False)]
    rnd = random.Random(15)
    x = 0
    while x < W:
        w, h = rnd.uniform(40, 80), rnd.uniform(80, 200)
        s.append(rect(x, 420 - h, w - 4, h + 100, mezcla(OC, PA, 0.5)))
        x += w
    s.append(halo(320, 230, 190, OR, 3, 0.12))
    for k in range(-3, 4):  # pistas
        s.append(linea(320 + k * 30, 230, 320 + k * 70, 60, OR2, 4) + circ(320 + k * 70, 60, 7, OR))
        s.append(linea(320 + k * 30, 230, 320 + k * 70, 400, OR2, 4) + circ(320 + k * 70, 400, 7, OR))
    s.append(rect(220, 140, 200, 180, OC2, rx=16) + rect(236, 156, 168, 148, PA2, rx=10))
    s.append(rect(270, 190, 100, 70, OR, rx=8) + rect(286, 206, 68, 38, OR3, rx=4))
    s.append(circ(398, 170, 8, RO))
    return _cierre("".join(s))


def plan_fondo_soberano():
    """Fondo soberano: bóveda redonda abierta con lingotes y la línea que crece hacia el horizonte."""
    s = [_fondo(17)]
    s.append(rect(0, 360, W, 160, mezcla(OC, PA, 0.4)))
    s.append(circ(250, 300, 150, OC2) + circ(250, 300, 128, PA2) + circ(250, 300, 100, OC2))
    for k in range(8):
        a = math.radians(k * 45)
        s.append(rect(250 + 112 * math.cos(a) - 8, 300 + 112 * math.sin(a) - 8, 16, 16, OR2, rx=4))
    s.append(circ(250, 300, 34, OR) + circ(250, 300, 14, OC2))
    for k in range(4):
        s.append(linea(250, 300, 250 + 30 * math.cos(k * math.pi / 2), 300 + 30 * math.sin(k * math.pi / 2), OR3, 6))
    for i in range(3):  # lingotes
        for j in range(3 - i):
            x, y = 420 + j * 70 + i * 35, 440 - i * 32
            s.append(poly([(x, y), (x + 64, y), (x + 54, y - 30), (x + 10, y - 30)], OR if (i + j) % 2 else OR3))
    p = [(380, 260), (430, 240), (470, 250), (520, 200), (560, 190), (610, 130)]
    s.append(camino("M" + " L".join("%d %d" % q for q in p), trazo=OR, w=6))
    s.append(poly([(620, 112), (596, 128), (614, 140)], RO))
    return _cierre("".join(s))


PIEZAS = {
    "plan_refinacion_cobre": plan_refinacion_cobre,
    "plan_litio_baterias": plan_litio_baterias,
    "plan_hidrogeno_enap": plan_hidrogeno_enap,
    "plan_desaladoras": plan_desaladoras,
    "plan_carretera_hidrica": plan_carretera_hidrica,
    "plan_exportar_agua": plan_exportar_agua,
    "plan_empresa_ia": plan_empresa_ia,
    "plan_fondo_soberano": plan_fondo_soberano,
}
