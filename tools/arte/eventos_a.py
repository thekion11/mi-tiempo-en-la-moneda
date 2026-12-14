"""Fondos de eventos, primera tanda: politica, ministerio, institucion, externo, economia, cadena, naturaleza.

Lienzo 1080×1440 (3:4). El sujeto vive entre y≈150 y y≈850 (lo que se ve con claridad en el teléfono); desde y≈800
el arte se funde a océano y la mitad baja queda lisa, porque ahí va el texto del evento.
"""
import math
import random

from svg_base import (vineta, ciudad, pino, rayos, OC_HONDO, CR, CR2, CR3, OC, OC2, OR, OR2, OR3, PA, PA2, PA3, RO, arco_puntos, camino, cielo, circ, elip,
                      estrellas, f, fundido_inferior, halo, linea, mezcla, poly, rect, svg)

W, H = 1080, 1440


def _cierre(cuerpo, desde=800, hasta=990):
    return svg(W, H, cuerpo + vineta(W, H, 0.55, 0.36) + fundido_inferior(W, H, desde, hasta))


def politica():
    """Hemiciclo con escaños dorados visto desde la testera."""
    s = [cielo(W, H, OC, OC2)]
    muro = mezcla(OC, PA, 0.55)
    s.append(rect(0, 90, W, 520, muro))
    s.append(rect(0, 90, W, 10, OR2))
    for i in range(7):  # ventanales en arco del muro del fondo
        x = 60 + i * 150
        s.append(rect(x, 190, 90, 230, OC2))
        s.append(circ(x + 45, 190, 45, OC2))
        s.append(rect(x + 8, 198, 74, 222, OR, op=0.10))
        s.append(circ(x + 45, 192, 37, OR, op=0.10))
        s.append(linea(x + 45, 150, x + 45, 420, muro, 5))
        s.append(linea(x, 300, x + 90, 300, muro, 5))
    for i in range(7):
        s.append(rayos(105 + i * 150, 300, (75, 105), 520, 40, CR, 0.025))
    s.append(halo(540, 560, 430, PA, 4, 0.18))
    filas = 7
    for r in range(filas - 1, -1, -1):  # de la fila de atrás a la de adelante
        rx, ry, cy = 175 + r * 62, 72 + r * 41, 770 - r * 4
        grosor = 24 - r * 2
        tam = 1.2 - r * 0.075
        d = "M%s %s A%s %s 0 0 1 %s %s" % (f(540 - rx), f(cy), f(rx), f(ry), f(540 + rx), f(cy))
        # grada maciza: el arco cerrado hacia abajo (las de adelante tapan la parte baja)
        s.append(camino(d + " L%s 900 L%s 900 Z" % (f(540 + rx), f(540 - rx)), PA if r % 2 else mezcla(OC, PA, 0.55)))
        for i, (x, y, a) in enumerate(arco_puntos(540, cy, rx, -ry, 8, 172, 9 + r * 3)):
            color = CR if (i * 7 + r * 3) % 9 == 0 else OR
            w_s, h_s = 22 * tam, 30 * tam
            y0 = y - h_s - grosor * 0.3
            s.append(rect(x - w_s / 2, y0, w_s, h_s, color, rx=7 * tam))
            s.append(rect(x - w_s / 2, y0 + h_s * 0.62, w_s, h_s * 0.38, OR2 if color == OR else CR2, rx=4 * tam))
        s.append(camino(d, trazo=PA2, w=grosor))
        s.append(camino(d, trazo=OR3, w=2.5, op=0.65))
    # piso del hemiciclo con anillo dorado incrustado
    s.append(elip(540, 840, 200, 52, OC2))
    s.append(camino("M340 840 A200 52 0 0 0 740 840", trazo=OR, w=3, op=0.55))
    # testera en primer plano
    s.append(poly([(400, 742), (680, 742), (700, 780), (380, 780)], CR2))
    s.append(poly([(380, 780), (700, 780), (680, 900), (400, 900)], OR))
    s.append(poly([(380, 780), (700, 780), (697, 796), (383, 796)], OR3))
    s.append(rect(520, 800, 40, 100, RO))
    s.append(poly([(520, 900), (540, 884), (560, 900)], OR))
    s.append(linea(600, 742, 640, 690, PA3, 4))
    s.append(circ(642, 686, 8, CR2))
    return _cierre("".join(s))


def ministerio():
    """Escritorio de ministerio: carpetas, lámpara y un timbre sin sello (marca roja en blanco)."""
    s = [cielo(W, H, OC, OC2)]
    s.append(rect(0, 80, W, 560, mezcla(OC, PA, 0.5)))
    # estante con archivadores (izquierda)
    s.append(rect(70, 130, 380, 420, OC2))
    rnd = random.Random(7)
    for fila in range(3):
        y = 150 + fila * 135
        x = 90
        while x < 420:
            ancho = rnd.choice((26, 30, 34, 40))
            alto = rnd.uniform(90, 118)
            color = rnd.choice((PA2, PA3, CR2, OR2, PA2))
            s.append(rect(x, y + 118 - alto, ancho - 4, alto, color, rx=3))
            s.append(rect(x + 5, y + 118 - alto + 16, ancho - 14, 14, CR, op=0.35))
            x += ancho
        s.append(rect(70, y + 118, 380, 10, PA3))
    # ventana con persianas y luz de la ciudad (derecha)
    s.append(rect(560, 130, 430, 400, PA3))
    s.append(rect(576, 146, 398, 368, OC))
    for i in range(16):
        y = 152 + i * 23
        s.append(rect(576, y, 398, 12, PA2))
        s.append(rect(576, y + 12, 398, 3, OR, op=0.35))
    s.append(linea(775, 146, 775, 514, PA3, 6))
    # mesa en perspectiva
    s.append(poly([(150, 600), (930, 600), (1080, 880), (0, 880)], PA2))
    s.append(poly([(150, 600), (930, 600), (936, 612), (144, 612)], PA3))
    s.append(poly([(0, 880), (1080, 880), (1080, 905), (0, 905)], OR2))
    # luz de la lámpara
    s.append(poly([(250, 395), (330, 395), (520, 790), (40, 790)], OR, 0.10))
    s.append(elip(280, 790, 250, 60, OR, 0.14))
    s.append(elip(250, 700, 60, 14, OC2))
    s.append(linea(250, 700, 210, 520, CR3, 10))
    s.append(linea(210, 520, 290, 410, CR3, 10))
    s.append(poly([(240, 330), (340, 330), (370, 400), (210, 400)], OR))
    s.append(poly([(240, 330), (340, 330), (345, 342), (235, 342)], OR3))
    # pila de carpetas
    for i in range(6):
        dx = (-1) ** i * 10 + i * 2
        y = 760 - i * 34
        color = (CR, OR3, CR2, OR, CR, PA3)[i]
        s.append(poly([(380 + dx, y), (650 + dx, y), (680 + dx, y + 30), (350 + dx, y + 30)], color))
        s.append(rect(560 + dx, y - 8, 60, 10, OR if color != OR else OR2, rx=3))
    # hoja con la marca del timbre (círculo rojo vacío: sin escudo ni texto)
    s.append(poly([(700, 690), (930, 670), (985, 820), (735, 845)], CR))
    for k in range(4):
        s.append(linea(735 + k * 4, 712 + k * 22, 860 + k * 4, 700 + k * 22, CR3, 5, op=0.7))
    s.append(elip(890, 772, 44, 34, "none") + '<ellipse cx="890" cy="772" rx="44" ry="34" fill="none" stroke="%s" stroke-width="7" opacity="0.9"/>' % RO)
    s.append('<ellipse cx="890" cy="772" rx="30" ry="22" fill="none" stroke="%s" stroke-width="3" opacity="0.8"/>' % RO)
    # el timbre
    s.append(elip(800, 640, 70, 18, OC2, 0.8))
    s.append(rect(745, 590, 110, 46, PA3, rx=8))
    s.append(rect(745, 626, 110, 12, RO, rx=4))
    s.append(rect(785, 520, 30, 74, OR2))
    s.append(elip(800, 505, 40, 34, OR))
    s.append(elip(790, 495, 16, 12, OR3))
    s.append(linea(560, 860, 700, 830, OR, 8))
    return _cierre("".join(s), 820, 1000)


def institucion():
    """Edificio neoclásico genérico (sin escudo ni bandera) de noche, con las puertas iluminadas."""
    s = [cielo(W, H, OC, OC2), estrellas(60, 0, 0, W, 330, 11)]
    s.append(circ(170, 160, 54, CR3, 0.9) + circ(190, 150, 50, OC, 1.0))
    s.append(halo(540, 520, 520, PA, 4, 0.16))
    s.append(ciudad(-10, 1090, 560, 17, mezcla(OC, PA, 0.4), (120, 300), mezcla(OR, OC, 0.45), 0.2))  # ciudad detrás
    # alas laterales
    for x0 in (20, 850):
        s.append(rect(x0, 470, 210, 300, mezcla(CR, PA, 0.55)))
        s.append(rect(x0, 458, 210, 16, CR3))
        for k in range(3):
            for j in range(3):
                s.append(rect(x0 + 24 + k * 64, 500 + j * 86, 34, 54, OR if (k + j) % 3 else OC2, op=0.75))
    # cuerpo central oscuro tras las columnas, con puertas doradas
    s.append(rect(190, 400, 700, 310, OC2))
    for k in range(7):
        x = 230 + k * 100
        s.append(rect(x, 520, 44, 190, OR, op=0.55 if k % 2 else 0.85))
        s.append(circ(x + 22, 520, 22, OR, op=0.55 if k % 2 else 0.85))
    # frontón y entablamento
    s.append(poly([(540, 210), (150, 362), (930, 362)], CR2))
    s.append(poly([(540, 236), (200, 352), (880, 352)], mezcla(CR, PA, 0.4)))
    s.append(circ(540, 300, 26, OC2) + circ(540, 300, 18, OR, 0.8))
    s.append(rect(150, 362, 780, 18, CR))
    s.append(rect(165, 380, 750, 30, CR2))
    for k in range(38):
        s.append(rect(172 + k * 19.7, 384, 10, 10, OR2))
    # columnas
    for k in range(8):
        x = 205 + k * 96
        s.append(rect(x - 8, 410, 60, 16, CR))
        s.append(rect(x, 426, 44, 268, CR))
        s.append(rect(x + 27, 426, 17, 268, CR2))
        for j in range(3):
            s.append(linea(x + 9 + j * 9, 432, x + 9 + j * 9, 688, CR2, 2))
        s.append(rect(x - 8, 692, 60, 14, CR))
    # escalinata
    for j in range(5):
        s.append(rect(140 - j * 22, 706 + j * 22, 800 + j * 44, 22, CR2 if j % 2 else CR3))
    s.append(camino("M150 362 L540 210 L930 362", trazo=OR3, w=4, op=0.55))  # luz de contorno del frontón
    s.append(rayos(540, 1000, (-80, -100), 700, 60, OR, 0.04))
    for x, h in ((30, 330), (1050, 310), (150, 240), (930, 230)):  # árboles que enmarcan
        s.append(pino(x, 860, h, OC_HONDO))
    # faroles
    for x in (95, 985):
        s.append(linea(x, 840, x, 610, OC2, 10))
        s.append(halo(x, 600, 70, OR, 3, 0.18))
        s.append(circ(x, 600, 16, OR3))
    return _cierre("".join(s), 800, 990)


def cadena():
    """Cadena de eventos: fichas en fila que caen como dominó, unidas por eslabones dorados."""
    s = [cielo(W, H, OC, OC2)]
    for k in range(5):
        s.append('<circle cx="840" cy="230" r="%d" fill="none" stroke="%s" stroke-width="3" opacity="%s"/>' % (90 + k * 95, PA, f(0.6 - k * 0.1)))
    fichas = []
    for i in range(5):
        e = 1.0 - i * 0.14
        x, y = 190 + i * 185, 740 - i * 135
        giro = -24 + i * 8
        fichas.append((x, y, e, giro))
    # eslabones entre fichas (de atrás hacia adelante)
    eslabones = []
    for i in range(4):
        (x1, y1, e1, _), (x2, y2, e2, _) = fichas[i], fichas[i + 1]
        n = 5
        for k in range(n):
            t = 0.2 + 0.6 * (k + 0.5) / n
            x = x1 + (x2 - x1) * t
            y = y1 + (y2 - y1) * t + math.sin(t * math.pi) * 26
            e = e1 + (e2 - e1) * t
            ang = math.degrees(math.atan2(y2 - y1, x2 - x1))
            if k % 2 == 0:
                eslabones.append('<ellipse cx="%s" cy="%s" rx="%s" ry="%s" transform="rotate(%s %s %s)" fill="none" stroke="%s" stroke-width="%s"/>'
                                 % (f(x), f(y), f(28 * e), f(15 * e), f(ang), f(x), f(y), OR, f(10 * e)))
            else:
                eslabones.append('<rect x="%s" y="%s" width="%s" height="%s" rx="%s" transform="rotate(%s %s %s)" fill="%s"/>'
                                 % (f(x - 26 * e), f(y - 6 * e), f(52 * e), f(12 * e), f(6 * e), f(ang), f(x), f(y), OR2))
    for i in range(4, -1, -1):
        x, y, e, giro = fichas[i]
        s.append(_ficha(x, y, e, giro, destacada=(i == 0)))
    s.append("".join(eslabones))
    return _cierre("".join(s), 820, 1000)


def _ficha(x, y, e, giro, destacada=False):
    w, h = 190 * e, 260 * e
    fondo = OR if destacada else PA2
    cara = CR if destacada else PA3
    c = [rect(-w / 2 + 14 * e, -h / 2 + 18 * e, w, h, OC, rx=18 * e, op=0.5),
         rect(-w / 2, -h / 2, w, h, fondo, rx=18 * e),
         rect(-w / 2 + 12 * e, -h / 2 + 12 * e, w - 24 * e, h - 24 * e, cara, rx=12 * e),
         circ(0, -h / 2 + 70 * e, 34 * e, OR if not destacada else RO),
         rect(-w / 2 + 34 * e, 10 * e, w - 68 * e, 16 * e, mezcla(cara, OC, 0.25), rx=8 * e),
         rect(-w / 2 + 34 * e, 42 * e, w - 100 * e, 16 * e, mezcla(cara, OC, 0.25), rx=8 * e),
         rect(-w / 2 + 34 * e, 74 * e, w - 80 * e, 16 * e, mezcla(cara, OC, 0.25), rx=8 * e)]
    return '<g transform="translate(%s %s) rotate(%s)">%s</g>' % (f(x), f(y), f(giro), "".join(c))


PIEZAS = {
    "politica": politica,
    "ministerio": ministerio,
    "institucion": institucion,
    "cadena": cadena,
}
