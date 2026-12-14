"""Fondos de eventos, segunda tanda: vecino, medios, comision, oposicion, memoria, partido.

Mismo lienzo y zonas que eventos_a.py (1080×1440; sujeto entre y≈150 y y≈850; mitad baja lisa en océano).
"""
import math
import random

from svg_base import (CR, CR2, CR3, OC, OC2, OR, OR2, OR3, PA, PA2, PA3, RO, camino, cielo, circ, elip, estrellas, f,
                      fundido_inferior, halo, linea, mezcla, poly, rect, siluetas, svg)

W, H = 1080, 1440


def _cierre(cuerpo, desde=800, hasta=990):
    return svg(W, H, cuerpo + fundido_inferior(W, H, desde, hasta))


def _g(x, y, giro, cuerpo, escala=1.0):
    return '<g transform="translate(%s %s) rotate(%s) scale(%s)">%s</g>' % (f(x), f(y), f(giro), f(escala), cuerpo)


def vecino():
    """Dos lomas separadas por una línea de frontera y un apretón de manos sobre el sol."""
    s = [cielo(W, H, OC, OC2), estrellas(50, 0, 0, W, 360, 41)]
    s.append(halo(540, 470, 330, OR, 4, 0.10))
    s.append(circ(540, 470, 170, OR2, 0.55) + circ(540, 470, 140, OR, 0.35))
    # lomas
    s.append(camino("M-20 900 L-20 560 C120 470 300 470 420 560 C470 600 520 640 545 660 L545 900 Z", PA2))
    s.append(camino("M1100 900 L1100 540 C960 460 790 470 680 560 C620 610 570 645 545 660 L545 900 Z", PA))
    s.append(camino("M-20 620 C140 560 300 580 430 640 L545 700 L545 900 L-20 900 Z", mezcla(PA, OC, 0.25)))
    s.append(camino("M1100 600 C930 560 790 590 660 650 L545 700 L545 900 L1100 900 Z", mezcla(OC, PA, 0.45)))
    # frontera punteada y dos hitos
    s.append(linea(545, 662, 545, 900, OR, 6, dash="18 16"))
    for x, y in ((505, 690), (585, 690)):
        s.append(poly([(x - 14, y + 34), (x - 9, y - 20), (x, y - 32), (x + 9, y - 20), (x + 14, y + 34)], CR2))
    # apretón de manos (todo en un marco local, girado y ampliado)
    m = [rect(-440, -50, 260, 100, PA3, rx=10), rect(-205, -58, 42, 116, CR, rx=8),
         rect(185, -54, 260, 108, OR2, rx=10), rect(165, -62, 42, 124, CR, rx=8),
         rect(-175, -46, 180, 92, CR2, rx=42),
         rect(-25, -54, 200, 104, CR, rx=48)]
    for k in range(4):  # dedos de la mano derecha que envuelven a la izquierda
        y = -50 + k * 25
        m.append(rect(-150, y, 170, 24, CR, rx=12))
        m.append(linea(-138, y + 24, 0, y + 24, CR3, 2.5))
        m.append(elip(-140, y + 12, 6, 8, CR2, 0.8))
    m.append(rect(-40, -82, 130, 34, CR2, rx=17))  # pulgar izquierdo encima
    m.append(linea(70, -46, 150, -46, CR3, 3, op=0.6))
    s.append(_g(540, 390, -6, "".join(m), 1.22))
    return _cierre("".join(s), 820, 1000)


def medios():
    """Ramillete de micrófonos sin logos, cámara de televisión y focos sobre un fondo de prensa liso."""
    s = [cielo(W, H, OC, OC2)]
    for fila in range(6):  # panel de prensa con cuadros lisos
        for col in range(9):
            c = PA if (fila + col) % 2 else mezcla(OC, PA, 0.55)
            s.append(rect(col * 124 - 20, 100 + fila * 96, 120, 92, c))
    for x0, x1 in ((0, 380), (1080, 700)):  # haces de los focos
        s.append(poly([(x0, 60), (x0 + (40 if x0 == 0 else -40), 60), (x1 + 140, 720), (x1 - 40, 720)], CR, 0.07))
    s.append(halo(540, 470, 300, OR, 3, 0.10))
    # micrófonos que convergen al centro
    rnd = random.Random(9)
    colores = (OR, CR, PA3, OR3, CR2, OR2, PA2)
    for i, ang in enumerate((-54, -36, -18, 0, 18, 36, 54)):
        largo = 300 + rnd.uniform(-30, 40)
        mic = [rect(-14, 40, 28, largo, OC2, rx=12), rect(-16, 40, 32, 26, PA3, rx=6),
               rect(-34, 60, 68, 64, colores[i], rx=8), rect(-34, 60, 68, 10, mezcla(colores[i], CR, 0.4), rx=4),
               circ(0, 10, 40, CR2), circ(0, 10, 40, OC2, 0.15)]
        for k in range(-2, 3):
            mic.append(linea(-34, 10 + k * 14, 34, 10 + k * 14, PA3, 2, op=0.6))
        x = 540 + math.sin(math.radians(ang)) * 300
        y = 560 - math.cos(math.radians(ang)) * 130
        s.append(_g(x, y, -ang, "".join(mic)))
    # cámara de TV en trípode (izquierda) con piloto rojo encendido
    for dx in (-60, 0, 60):
        s.append(linea(190, 610, 190 + dx, 860, OC2, 10))
    s.append(rect(110, 470, 190, 130, PA3, rx=14))
    s.append(rect(110, 470, 190, 30, PA2, rx=10))
    s.append(rect(300, 495, 70, 80, PA2, rx=6))
    s.append(circ(372, 535, 44, OC2) + circ(372, 535, 30, OC) + circ(362, 525, 10, CR3, 0.7))
    s.append(rect(140, 430, 90, 44, OC2, rx=8))
    s.append(circ(130, 500, 11, RO))
    # cámara de fotos con destello (derecha)
    s.append(rect(810, 560, 170, 110, CR3, rx=14) + rect(840, 535, 60, 30, CR3, rx=6))
    s.append(circ(895, 615, 42, OC2) + circ(895, 615, 26, PA) + circ(885, 605, 8, CR, 0.7))
    s.append(poly([(940, 470), (952, 510), (995, 500), (960, 526), (985, 565), (946, 543), (920, 580), (926, 536),
                   (885, 528), (928, 512)], CR))
    return _cierre("".join(s), 820, 1000)


def comision():
    """Mesa redonda de una comisión vista desde arriba: sillas, carpetas, micrófonos y vasos."""
    cx, cy = 540, 470
    s = [rect(0, 0, W, H, OC2)]
    for k in range(18):  # entablado
        s.append(rect(0, k * 52, W, 50, mezcla(OC, PA, 0.35 if k % 2 else 0.5)))
    s.append(circ(cx, cy, 430, PA))
    s.append('<circle cx="%d" cy="%d" r="410" fill="none" stroke="%s" stroke-width="5" opacity="0.6"/>' % (cx, cy, OR))
    s.append(circ(cx, cy, 380, OR, 0.07))
    n = 12
    for i in range(n):  # sillas
        a = math.radians(i * 360 / n - 90)
        x, y = cx + math.cos(a) * 335, cy + math.sin(a) * 335
        silla = rect(-46, -30, 92, 70, CR if i % 3 else OR, rx=18) + rect(-50, 26, 100, 22, OR2 if i % 3 else CR2, rx=10)
        s.append(_g(x, y, math.degrees(a) + 90, silla))
    s.append(circ(cx + 12, cy + 16, 270, OC, 0.5))  # sombra
    s.append(circ(cx, cy, 270, OR2) + circ(cx, cy, 258, PA3) + circ(cx, cy, 150, OR2) + circ(cx, cy, 140, OC2))
    s.append(circ(cx, cy, 70, PA))
    s.append('<circle cx="%d" cy="%d" r="100" fill="none" stroke="%s" stroke-width="3" opacity="0.7"/>' % (cx, cy, OR))
    for i in range(n):  # puesto: carpeta, micrófono y vaso
        a = math.radians(i * 360 / n - 90)
        x, y = cx + math.cos(a) * 205, cy + math.sin(a) * 205
        hoja = (rect(-28, -20, 56, 40, CR, rx=3) + rect(-22, -12, 36, 4, CR3) + rect(-22, -2, 44, 4, CR3) +
                rect(-22, 8, 30, 4, CR3))
        if i == 4:
            hoja += rect(16, -20, 10, 40, RO)
        s.append(_g(x, y, math.degrees(a) + 90, hoja))
        xm, ym = cx + math.cos(a + 0.2) * 220, cy + math.sin(a + 0.2) * 220
        xc, yc = cx + math.cos(a + 0.2) * 180, cy + math.sin(a + 0.2) * 180
        s.append(linea(xm, ym, xc, yc, OC2, 5) + circ(xc, yc, 9, OR))
        s.append(circ(cx + math.cos(a - 0.22) * 225, cy + math.sin(a - 0.22) * 225, 12, CR, 0.55))
    return _cierre("".join(s), 830, 1010)


def oposicion():
    """Multitud anónima con pancartas en blanco frente a la ciudad, y un megáfono dorado."""
    s = [cielo(W, H, OC, OC2), estrellas(30, 0, 0, W, 260, 51)]
    rnd = random.Random(13)
    x = -10
    while x < W:  # perfil de la ciudad
        ancho = rnd.choice((60, 80, 100, 120))
        alto = rnd.uniform(160, 360)
        s.append(rect(x, 620 - alto, ancho - 6, alto + 200, mezcla(OC, PA, 0.45)))
        for j in range(int(alto // 50)):
            if rnd.random() < 0.35:
                s.append(rect(x + 12, 640 - alto + j * 50, 12, 18, OR, op=0.5))
        x += ancho
    s.append(halo(540, 520, 380, OR, 3, 0.08))
    filas = ((10, 520, 0.85, PA3, 3), (9, 610, 1.0, PA2, 5), (8, 720, 1.25, PA, 7), (6, 860, 1.6, OC2, 9))
    for n, y, e, color, sem in filas:
        rnd2 = random.Random(sem)
        for k in range(n):
            if e < 1.5 and rnd2.random() < 0.45:
                px = 60 + k * (960 / max(n - 1, 1)) + rnd2.uniform(-20, 20)
                py = y - 130 * e - rnd2.uniform(0, 30)
                giro = rnd2.uniform(-10, 10)
                tono = rnd2.choice((CR, CR2, OR3, OR, CR))
                s.append(linea(px, py, px + math.sin(math.radians(giro)) * 10, py + 140 * e, OC2, 6 * e))
                s.append(_g(px, py, giro, rect(-48 * e, -34 * e, 96 * e, 64 * e, tono, rx=4 * e)))
        s.append(siluetas(n, 40, 1040, y, e, color, sem))
    # pancarta roja y megáfono en primer plano
    s.append(linea(300, 650, 300, 800, OC2, 10))
    s.append(_g(300, 640, -6, rect(-80, -55, 160, 100, RO, rx=5)))
    meg = (poly([(0, -22), (120, -70), (120, 70), (0, 22)], OR) + rect(-50, -24, 54, 48, OR2, rx=8) +
           elip(120, 0, 16, 70, OR3) + rect(-30, 20, 22, 50, OR2, rx=6))
    s.append(_g(770, 690, -18, meg, 1.2))
    for k in range(3):
        s.append(camino("M%s %s q%s %s 0 %s" % (f(950 + k * 34), f(570 - k * 6), f(28 + k * 6), f(40 + k * 8), f(80 + k * 16)),
                        trazo=OR3, w=5, op=0.7))
    return _cierre("".join(s), 830, 1010)


def memoria():
    """Muro de la memoria en perspectiva con placas sin nombres, velas encendidas y una flor roja."""
    s = [cielo(W, H, OC, OC2), estrellas(30, 0, 0, W, 220, 61)]
    tl, bl, tr, br = (-20, 150), (-20, 800), (1100, 400), (1100, 630)
    s.append(poly([tl, tr, br, bl], PA))
    s.append(poly([tl, tr, (1100, 386), (-20, 120)], PA3))
    cols, filas = 16, 9
    for c in range(cols):
        u0, u1 = (c / cols) ** 0.8, ((c + 1) / cols) ** 0.8
        for r in range(filas):
            v0, v1 = r / filas, (r + 1) / filas
            q = []
            for (u, v) in ((u0, v0), (u1, v0), (u1, v1), (u0, v1)):
                xt = tl[0] + (tr[0] - tl[0]) * u
                yt = tl[1] + (tr[1] - tl[1]) * u
                yb = bl[1] + (br[1] - bl[1]) * u
                q.append((xt, yt + (yb - yt) * v))
            cxq = sum(p[0] for p in q) / 4  # placa con margen
            cyq = sum(p[1] for p in q) / 4
            q = [(cxq + (px - cxq) * 0.82, cyq + (py - cyq) * 0.8) for px, py in q]
            tono = mezcla(PA, CR, 0.18) if (c * 3 + r) % 7 else mezcla(PA, OR, 0.35)
            s.append(poly(q, tono))
    # suelo y velas a lo largo del muro
    s.append(poly([bl, br, (1100, 900), (-20, 900)], OC2))
    rnd = random.Random(17)
    for k in range(22):
        u = (k / 21) ** 0.85
        x = bl[0] + 40 + (br[0] - bl[0] - 40) * u
        yb = bl[1] + (br[1] - bl[1]) * u + 50 * (1 - u) + rnd.uniform(-6, 6)
        e = 1.3 - u * 0.8
        s.append(halo(x, yb - 60 * e, 70 * e, OR, 3, 0.12))
        s.append(rect(x - 11 * e, yb - 50 * e, 22 * e, 50 * e, CR if k % 3 else CR2, rx=3 * e))
        s.append(camino("M%s %s C%s %s %s %s %s %s C%s %s %s %s %s %s Z" % (
            f(x), f(yb - 88 * e), f(x + 12 * e), f(yb - 70 * e), f(x + 10 * e), f(yb - 56 * e), f(x), f(yb - 54 * e),
            f(x - 10 * e), f(yb - 56 * e), f(x - 12 * e), f(yb - 70 * e), f(x), f(yb - 88 * e)), OR))
        s.append(elip(x, yb - 64 * e, 3.5 * e, 7 * e, CR))
    # flores: crema y una roja
    for (x, y, color) in ((300, 820, CR2), (340, 832, CR), (380, 818, RO)):
        s.append(linea(x, y, x - 30, y + 70, PA3, 4))
        for k in range(6):
            a = math.radians(k * 60)
            s.append(circ(x + math.cos(a) * 11, y + math.sin(a) * 11, 10, color))
        s.append(circ(x, y, 8, mezcla(color, OC, 0.2)))
    return _cierre("".join(s), 840, 1010)


def partido():
    """Tarima de un acto partidario: estandartes sin texto, focos, atril y confeti dorado."""
    s = [cielo(W, H, OC, OC2)]
    s.append(rect(60, 130, 960, 520, mezcla(OC, PA, 0.6)))
    for i, (x, c) in enumerate(((140, PA3), (330, OR), (480, CR), (630, RO), (790, OR), (940, PA3))):
        ancho = 120 if i not in (0, 5) else 90
        s.append(rect(x - ancho / 2, 130, ancho, 6, OR2))
        s.append(poly([(x - ancho / 2, 136), (x + ancho / 2, 136), (x + ancho / 2, 560), (x, 520), (x - ancho / 2, 560)], c))
        s.append(rect(x - ancho / 2 + 12, 136, 10, 400, mezcla(c, CR, 0.3), op=0.5))
    for (x0, x1) in ((80, 420), (1000, 660), (540, 540)):  # focos
        s.append(poly([(x0 - 20, 0), (x0 + 20, 0), (x1 + 120, 760), (x1 - 120, 760)], CR, 0.08))
    s.append(halo(540, 600, 280, OR, 3, 0.10))
    # tarima y atril
    s.append(poly([(80, 650), (1000, 650), (1060, 720), (20, 720)], PA3))
    s.append(rect(20, 720, 1040, 80, PA2))
    s.append(rect(20, 720, 1040, 8, OR))
    s.append(poly([(470, 520), (610, 520), (630, 700), (450, 700)], OR))
    s.append(poly([(455, 505), (625, 505), (610, 524), (470, 524)], OR3))
    s.append(rect(520, 580, 40, 40, OR2, rx=20))
    s.append(linea(560, 505, 590, 455, CR3, 5) + circ(592, 450, 9, CR2))
    # confeti
    rnd = random.Random(23)
    for _ in range(70):
        x, y = rnd.uniform(40, 1040), rnd.uniform(140, 760)
        s.append(_g(x, y, rnd.uniform(0, 180), rect(-7, -3, 14, 6, rnd.choice((OR, OR3, CR)), rx=1)))
    # público de espaldas
    s.append(siluetas(9, 30, 1050, 830, 1.55, OC2, 4))
    s.append(siluetas(7, 0, 1080, 905, 1.9, OC, 8))
    return _cierre("".join(s), 840, 1010)


PIEZAS = {
    "vecino": vecino,
    "medios": medios,
    "comision": comision,
    "oposicion": oposicion,
    "memoria": memoria,
    "partido": partido,
}
