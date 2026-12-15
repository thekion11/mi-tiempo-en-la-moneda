"""Fondos de pantalla: cambio de mando, fin del mandato y derrota.

Tamaños según cómo los dibuja el juego (Tema.fondo_hero, 390×844):
- cambio_mando: la imagen cubre el 70 % de arriba (390×591, ≈0,66) -> 1080×1640. El juego pinta encima una banda
  diagonal con la piocha, así que el fondo no lleva banda.
- fin_mandato y derrota: cubren el 34 % de arriba (390×287, ≈1,36) -> 1440×1060. Lo que se ve con claridad es el
  60 % superior; abajo se funde a océano.
"""
import random

from svg_base import (cordillera, ciudad, rayos, vineta, CR, CR2, CR3, OC, OC2, OR, OR2, OR3, PA, PA2, PA3, RO, camino, cielo, circ, elip, estrellas, f,
                      fundido_inferior, halo, linea, mezcla, poly, rect, siluetas, svg)


def _g(x, y, giro, cuerpo, escala=1.0):
    return '<g transform="translate(%s %s) rotate(%s) scale(%s)">%s</g>' % (f(x), f(y), f(giro), f(escala), cuerpo)


def cambio_mando():
    """Salón de honor en perspectiva: columnas, arañas doradas, alfombra roja hacia el estrado y el ventanal."""
    W, H = 1080, 1640
    vx = 540  # punto de fuga (horizontal)
    s = [cielo(W, H, OC, OC2)]
    # muro del fondo con ventanal en arco iluminado
    s.append(rect(300, 260, 480, 420, mezcla(OC, PA, 0.6)))
    s.append(halo(vx, 430, 300, OR, 4, 0.12))
    s.append(rect(450, 300, 180, 260, OR, op=0.85) + circ(540, 300, 90, OR, 0.85))
    s.append(rect(462, 312, 156, 248, OR3, op=0.6) + circ(540, 302, 78, OR3, 0.6))
    for x in (500, 540, 580):
        s.append(linea(x, 222, x, 560, mezcla(OC, PA, 0.6), 5))
    for y in (360, 440, 500):
        s.append(linea(450, y, 630, y, mezcla(OC, PA, 0.6), 5))
    # techo y piso en perspectiva
    s.append(poly([(0, 0), (W, 0), (780, 260), (300, 260)], mezcla(OC, PA, 0.3)))
    for k in range(9):
        x = -200 + k * 185
        s.append(linea(x, 0, vx + (x - vx) * 0.44, 260, PA, 3, op=0.6))
    s.append(poly([(300, 680), (780, 680), (W + 300, H), (-300, H)], mezcla(OC, PA, 0.45)))
    for k in range(10):  # baldosas
        t = (k / 10) ** 1.8
        y = 680 + (H - 680) * t
        xl = 300 + (-300 - 300) * t
        s.append(linea(xl, y, W - xl, y, PA, 3, op=0.5))
    # estrado
    s.append(rect(400, 640, 280, 40, PA3) + rect(400, 640, 280, 6, OR))
    s.append(rect(440, 580, 60, 60, OR2, rx=8) + rect(580, 580, 60, 60, OR2, rx=8))
    # alfombra roja
    s.append(poly([(505, 680), (575, 680), (700, H), (380, H)], RO))
    s.append(poly([(505, 680), (515, 680), (412, H), (380, H)], OR, 0.8) + poly([(565, 680), (575, 680), (700, H), (668, H)], OR, 0.8))
    # columnas a ambos lados (de atrás hacia adelante)
    for k in range(5, -1, -1):
        t = 1 - k / 6
        for lado in (-1, 1):
            xe = vx + lado * (260 + 560 * t ** 1.4)
            ancho = 40 + 120 * t ** 1.4
            borde = abs(xe - vx) - 240  # distancia al borde del muro del fondo (x=300 / x=780)
            alto_top = 260 - borde * 260 / 300 - 20
            alto_bot = 680 + borde * 960 / 600
            x0 = xe - ancho / 2
            s.append(rect(x0, alto_top, ancho, alto_bot - alto_top, CR2 if lado < 0 else CR3))
            s.append(rect(x0 + (ancho * 0.6 if lado < 0 else 0), alto_top, ancho * 0.4, alto_bot - alto_top, mezcla(CR, PA, 0.5)))
            s.append(rect(x0 - ancho * 0.12, alto_top, ancho * 1.24, ancho * 0.25, CR))
            s.append(rect(x0 - ancho * 0.12, alto_bot - ancho * 0.25, ancho * 1.24, ancho * 0.25, CR))
    # arañas de luz
    for (x, y, e) in ((540, 140, 1.0), (300, 110, 0.7), (780, 110, 0.7)):
        s.append(linea(x, 0, x, y - 30 * e, OR2, 3))
        s.append(halo(x, y + 20 * e, 120 * e, OR, 3, 0.14))
        s.append(elip(x, y + 20 * e, 70 * e, 16 * e, OR2))
        s.append(poly([(x - 40 * e, y), (x + 40 * e, y), (x + 20 * e, y + 50 * e), (x - 20 * e, y + 50 * e)], OR))
        for j in range(-3, 4):
            s.append(circ(x + j * 22 * e, y + 22 * e, 6 * e, OR3))
    # público en las graderías laterales
    s.append(siluetas(6, 40, 330, 1060, 1.3, PA, 2))
    s.append(siluetas(6, 750, 1040, 1060, 1.3, PA, 6))
    s.append(siluetas(5, -20, 300, 1230, 1.7, OC2, 12))
    s.append(siluetas(5, 780, 1100, 1230, 1.7, OC2, 14))
    return svg(W, H, "".join(s) + vineta(W, H, 0.5, 0.3) + fundido_inferior(W, H, 1120, 1380))


def fin_mandato():
    """Atardecer: sol dorado que se pone tras un palacio genérico, con aves y la plaza en sombra."""
    W, H = 1440, 1060
    s = [cielo(W, H, OC, PA)]
    for k, (y, op) in enumerate(((330, 0.10), (420, 0.16), (500, 0.24))):  # franjas de cielo cálido
        s.append(rect(0, y, W, 560 - y, OR, op=op))
    s.append(halo(720, 420, 460, OR, 4, 0.12))
    s.append(circ(720, 420, 230, OR) + circ(720, 420, 185, OR3, 0.5))
    s.append(estrellas(40, 0, 0, W, 240, 71))
    s.append(cordillera(470, 170, 91, mezcla(OC, PA, 0.75), picos=9, ancho=W))  # cordillera al contraluz
    s.append(ciudad(-10, 330, 560, 92, mezcla(OC, PA, 0.6), (80, 220), OR, 0.3) + ciudad(1110, 1450, 560, 93, mezcla(OC, PA, 0.6), (80, 220), OR, 0.3))
    # palacio en contraluz (sin escudo ni bandera)
    base = 640
    s.append(rect(180, 440, 1080, base - 440, mezcla(OC, PA, 0.55)))
    s.append(rect(520, 380, 400, base - 380, mezcla(OC, PA, 0.4)))
    s.append(poly([(500, 384), (720, 300), (940, 384)], mezcla(OC, PA, 0.4)))
    s.append(rect(160, 430, 1120, 16, PA))
    for k in range(18):  # ventanas encendidas
        x = 210 + k * 58
        if 520 < x < 900:
            continue
        s.append(rect(x, 480, 24, 44, OR, op=0.7) + rect(x, 560, 24, 44, OR, op=0.45 if k % 2 else 0.7))
    for k in range(6):  # columnas del cuerpo central
        x = 555 + k * 64
        s.append(rect(x, 400, 26, base - 400, mezcla(OC, PA, 0.75)))
    s.append(rect(680, 540, 80, 100, OR, op=0.85) + circ(720, 540, 40, OR, 0.85))
    s.append(camino("M500 384 L720 300 L940 384", trazo=OR3, w=5, op=0.8) + linea(180, 440, 1260, 440, OR3, 4, op=0.55))  # contorno
    s.append(rayos(720, 420, (200, 225, 315, 340), 900, 60, OR, 0.05))
    # aves
    rnd = random.Random(5)
    for _ in range(9):
        x, y, e = rnd.uniform(860, 1300), rnd.uniform(160, 340), rnd.uniform(0.6, 1.2)
        s.append(camino("M%s %s q%s %s %s %s q%s %s %s %s" % (f(x), f(y), f(10 * e), f(-12 * e), f(22 * e), f(0),
                                                            f(10 * e), f(-12 * e), f(22 * e), f(0)), trazo=OC, w=4))
    # plaza
    s.append(rect(0, base, W, H - base, OC2))
    s.append(poly([(660, base), (780, base), (1100, H), (340, H)], mezcla(OC2, OR, 0.12)))
    for x in (130, 1310):
        s.append(linea(x, base + 120, x, base - 60, OC, 10) + circ(x, base - 70, 14, OR3) + halo(x, base - 70, 60, OR, 2, 0.2))
    s.append(siluetas(8, 80, 1360, base + 190, 1.1, OC, 9))
    return svg(W, H, "".join(s) + vineta(W, H, 0.5, 0.4) + fundido_inferior(W, H, 700, 900))


def derrota():
    """Escenario vacío tras la derrota: atril solo bajo un foco, micrófono caído, papeles al aire y lluvia."""
    W, H = 1440, 1060
    s = [cielo(W, H, OC, OC2)]
    s.append(rect(0, 120, W, 520, mezcla(OC, PA, 0.4)))
    for k in range(12):  # telón de fondo
        x = k * 124
        s.append(rect(x, 120, 60, 520, mezcla(OC, PA, 0.55)))
    s.append(poly([(660, 0), (780, 0), (1000, 760), (440, 760)], CR, 0.10))
    s.append(elip(720, 700, 300, 50, CR, 0.10))
    # tarima
    s.append(poly([(120, 640), (1320, 640), (1400, 720), (40, 720)], PA2))
    s.append(rect(40, 720, 1360, 70, PA))
    # atril
    s.append(poly([(650, 470), (790, 470), (810, 690), (630, 690)], PA3))
    s.append(poly([(635, 455), (805, 455), (790, 474), (650, 474)], CR2))
    s.append(linea(650, 476, 630, 690, CR3, 4, op=0.6) + linea(790, 476, 810, 690, CR3, 4, op=0.6))  # luz del foco en los cantos
    s.append(rect(700, 540, 40, 40, mezcla(PA, OC, 0.3), rx=20))
    # micrófono doblado hacia abajo
    s.append(camino("M770 456 C790 420 830 410 840 450", trazo=CR3, w=6))
    s.append(circ(842, 462, 12, CR2))
    # papeles en blanco: unos en el piso, otros volando
    rnd = random.Random(19)
    for _ in range(9):
        x, y = rnd.uniform(250, 1200), rnd.uniform(650, 710)
        s.append(_g(x, y, rnd.uniform(-30, 30), rect(-34, -10, 68, 20, CR2, rx=2)))
    for _ in range(7):
        x, y = rnd.uniform(200, 1250), rnd.uniform(220, 520)
        hoja = rect(-34, -44, 68, 88, CR, rx=3) + rect(-24, -30, 40, 5, CR3) + rect(-24, -18, 48, 5, CR3)
        s.append(_g(x, y, rnd.uniform(-45, 45), hoja, rnd.uniform(0.6, 1.0)))
    # escarapela roja caída
    s.append(circ(560, 690, 18, RO) + poly([(552, 700), (540, 735), (556, 728), (566, 700)], RO))
    # lluvia
    for _ in range(140):
        x, y = rnd.uniform(0, W), rnd.uniform(0, 700)
        s.append(linea(x, y, x - 10, y + 40, CR, 2, op=rnd.uniform(0.12, 0.3)))
    return svg(W, H, "".join(s) + vineta(W, H, 0.6, 0.45) + fundido_inferior(W, H, 720, 920))


PIEZAS = {
    "cambio_mando": cambio_mando,
    "fin_mandato": fin_mandato,
    "derrota": derrota,
}
