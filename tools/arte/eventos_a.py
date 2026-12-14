"""Fondos de eventos, primera tanda: politica, ministerio, institucion, externo, economia, cadena, naturaleza.

Lienzo 1080×1440 (3:4). El sujeto vive entre y≈150 y y≈850 (lo que se ve con claridad en el teléfono); desde y≈800
el arte se funde a océano y la mitad baja queda lisa, porque ahí va el texto del evento.
"""
import math
import random

from svg_base import (CR, CR2, CR3, OC, OC2, OR, OR2, OR3, PA, PA2, PA3, RO, arco_puntos, camino, cielo, circ, elip,
                      estrellas, f, fundido_inferior, halo, linea, mezcla, poly, rect, svg)

W, H = 1080, 1440


def _cierre(cuerpo, desde=800, hasta=990):
    return svg(W, H, cuerpo + fundido_inferior(W, H, desde, hasta))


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
    # faroles
    for x in (95, 985):
        s.append(linea(x, 840, x, 610, OC2, 10))
        s.append(halo(x, 600, 70, OR, 3, 0.18))
        s.append(circ(x, 600, 16, OR3))
    return _cierre("".join(s), 800, 990)


def externo():
    """Globo terráqueo estilizado (tierras abstractas) con rutas de vuelo doradas."""
    cx, cy, r = 540, 470, 290
    s = [cielo(W, H, OC, OC2), estrellas(90, 0, 0, W, 860, 21)]
    s.append(halo(cx, cy, r + 150, PA, 4, 0.2))
    s.append('<defs><clipPath id="globo"><circle cx="%d" cy="%d" r="%d"/></clipPath></defs>' % (cx, cy, r))
    s.append(circ(cx, cy, r, PA))
    g = []
    rnd = random.Random(5)
    for (bx, by, br) in ((-150, -120, 120), (60, -170, 90), (140, 20, 130), (-90, 110, 110), (-230, 30, 70), (230, -110, 60)):
        for _ in range(6):
            g.append(circ(cx + bx + rnd.uniform(-br, br) * 0.6, cy + by + rnd.uniform(-br, br) * 0.5,
                          br * rnd.uniform(0.35, 0.62), PA3))
    for k in range(-4, 5):  # paralelos
        g.append(linea(cx - r, cy + k * 60, cx + r, cy + k * 60, OC2, 2, op=0.45))
    for k in range(1, 5):  # meridianos
        g.append('<ellipse cx="%d" cy="%d" rx="%s" ry="%d" fill="none" stroke="%s" stroke-width="2" opacity="0.45"/>'
                 % (cx, cy, f(r * k / 5), r, OC2))
    g.append(circ(cx + 130, cy + 60, r, OC, 0.38))  # lado en sombra
    s.append('<g clip-path="url(#globo)">%s</g>' % "".join(g))
    s.append('<circle cx="%d" cy="%d" r="%d" fill="none" stroke="%s" stroke-width="4" opacity="0.6"/>' % (cx, cy, r, PA3))
    # anillo de órbita (mitad de atrás ya tapada por el globo, se dibuja solo la de adelante)
    s.append(camino("M%d %d A440 96 -12 0 0 %d %d" % (cx - 430, cy + 92, cx + 430, cy - 92), trazo=OR, w=4, op=0.55))
    # rutas de vuelo
    rutas = (((-170, -40), (150, -150), -230), ((-60, 150), (210, 60), -170), ((-220, 90), (-40, -200), -200),
             ((40, 40), (250, -40), -120))
    for (a, b, alto) in rutas:
        x1, y1, x2, y2 = cx + a[0], cy + a[1], cx + b[0], cy + b[1]
        mx, my = (x1 + x2) / 2, min(y1, y2) + alto
        s.append(camino("M%s %s Q%s %s %s %s" % (f(x1), f(y1), f(mx), f(my), f(x2), f(y2)), trazo=OR, w=4,
                        extra='stroke-dasharray="14 12"'))
        for (x, y) in ((x1, y1), (x2, y2)):
            s.append(circ(x, y, 15, OR, 0.3) + circ(x, y, 8, OR))
        t = 0.55
        px = (1 - t) ** 2 * x1 + 2 * (1 - t) * t * mx + t * t * x2
        py = (1 - t) ** 2 * y1 + 2 * (1 - t) * t * my + t * t * y2
        dx = 2 * (1 - t) * (mx - x1) + 2 * t * (x2 - mx)
        dy = 2 * (1 - t) * (my - y1) + 2 * t * (y2 - my)
        ang = math.degrees(math.atan2(dy, dx))
        s.append('<g transform="translate(%s %s) rotate(%s)">%s</g>' % (f(px), f(py), f(ang), _avion()))
    s.append(camino("M%d %d A440 96 -12 0 1 %d %d" % (cx - 430, cy + 92, cx + 430, cy - 92), trazo=OR3, w=3, op=0.0))
    return _cierre("".join(s), 790, 980)


def _avion():
    """Avión crema visto desde arriba, apuntando a +x."""
    return (poly([(30, 0), (18, -6), (-26, -6), (-30, 0), (-26, 6), (18, 6)], CR) +
            poly([(8, -5), (-10, -34), (-20, -34), (-8, -5)], CR) + poly([(8, 5), (-10, 34), (-20, 34), (-8, 5)], CR) +
            poly([(-20, -5), (-30, -16), (-36, -16), (-30, -3)], CR2) + poly([(-20, 5), (-30, 16), (-36, 16), (-30, 3)], CR2))


def economia():
    """Gráfico de barras que sube y baja, línea de tendencia y lingotes de cobre."""
    s = [cielo(W, H, OC, OC2)]
    for k in range(8):
        s.append(linea(80, 230 + k * 75, 1000, 230 + k * 75, PA, 2, op=0.5))
    alturas = (170, 250, 225, 330, 300, 420, 350)
    colores = (PA2, PA3, PA2, OR2, PA3, OR, CR2)
    base = 820
    puntos = []
    for i, (h, c) in enumerate(zip(alturas, colores)):
        x = 70 + i * 88
        s.append(poly([(x + 60, base - h), (x + 78, base - h - 14), (x + 78, base - 14), (x + 60, base)], mezcla(c, OC, 0.35)))
        s.append(poly([(x, base - h), (x + 18, base - h - 14), (x + 78, base - h - 14), (x + 60, base - h)], mezcla(c, CR, 0.25)))
        s.append(rect(x, base - h, 60, h, c))
        puntos.append((x + 30, base - h - 70))
    s.append(rect(60, base, 960, 10, PA3))
    # línea de tendencia: sube en oro y el último tramo cae en rojo
    d = "M" + " L".join("%s %s" % (f(x), f(y)) for x, y in puntos[:-1])
    s.append(camino(d, trazo=OR, w=9))
    (xa, ya), (xb, yb) = puntos[-2], puntos[-1]
    s.append(linea(xa, ya, xb - 8, yb - 6, RO, 9))
    s.append(poly([(xb + 14, yb + 6), (xb - 22, yb + 4), (xb - 4, yb - 26)], RO))
    for x, y in puntos[:-1]:
        s.append(circ(x, y, 13, OC) + circ(x, y, 8, OR))
    # lingotes de cobre apilados (primer plano)
    def lingote(x, y, e=0.95):
        a, b, h = 150 * e, 110 * e, 44 * e
        return (poly([(x, y), (x + a, y), (x + a - 18 * e, y - h), (x + 18 * e, y - h)], OR2) +
                poly([(x + 18 * e, y - h), (x + a - 18 * e, y - h), (x + a - 30 * e, y - h - 22 * e), (x + 30 * e, y - h - 22 * e)], OR3) +
                poly([(x + 22 * e, y - h + 6 * e), (x + a - 22 * e, y - h + 6 * e), (x + a - 8 * e, y - 6 * e), (x + 8 * e, y - 6 * e)], OR) +
                linea(x + 40 * e, y - h - 8 * e, x + b, y - h - 8 * e, CR, 4, op=0.6))
    s.append(elip(825, 866, 260, 26, OC, 0.6))
    for i in range(3):
        s.append(lingote(610 + i * 142, 862))
    for i in range(2):
        s.append(lingote(681 + i * 142, 800))
    s.append(lingote(752, 738))
    return _cierre("".join(s), 840, 1010)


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


def _colada(p, w0, w1, color):
    """Cinta que se angosta de w0 a w1 siguiendo los puntos p."""
    izq, der = [], []
    for i, (x, y) in enumerate(p):
        xa, ya = p[max(i - 1, 0)]
        xb, yb = p[min(i + 1, len(p) - 1)]
        dx, dy = xb - xa, yb - ya
        n = math.hypot(dx, dy) or 1.0
        nx, ny = -dy / n, dx / n
        w = (w0 + (w1 - w0) * i / (len(p) - 1)) / 2
        izq.append((x + nx * w, y + ny * w))
        der.append((x - nx * w, y - ny * w))
    return poly(izq + der[::-1], color)


def naturaleza():
    """Volcán en erupción sobre la cordillera, con pueblo iluminado al pie."""
    s = [cielo(W, H, OC, OC2), estrellas(40, 0, 0, W, 300, 31)]
    # cordillera de fondo
    s.append(poly([(0, 560), (90, 430), (170, 500), (260, 380), (350, 470), (420, 420), (700, 430), (780, 340),
                   (860, 450), (960, 370), (1080, 470), (1080, 800), (0, 800)], mezcla(OC, PA, 0.35)))
    s.append(poly([(260, 380), (240, 410), (280, 412)], CR3) + poly([(780, 340), (760, 372), (800, 374)], CR3))
    # columna de ceniza: sube y se abre hacia la derecha en nubes redondas
    rnd = random.Random(3)
    for k in range(60):
        t = (k % 30) / 29
        x = 560 + t * t * 200 + rnd.uniform(-50, 50) * (0.2 + t)
        y = 400 - t * 300 + rnd.uniform(-20, 20)
        rr = 30 + t * 80 + rnd.uniform(-12, 12)
        s.append(circ(x, y, rr, (PA2, PA3, mezcla(PA, OC, 0.2))[k % 3], 0.8 - t * 0.25))
    for k in range(10):
        t = 0.3 + k / 14
        s.append(circ(560 + t * t * 200 - 40 * t, 400 - t * 300 - 20, 22 + t * 40, CR3, 0.25))
    s.append(halo(560, 410, 230, OR, 4, 0.12))
    # volcán: cara iluminada a la izquierda, sombra a la derecha
    s.append(poly([(90, 820), (490, 430), (630, 430), (1040, 820)], PA2))
    s.append(poly([(560, 430), (630, 430), (1040, 820), (640, 820)], mezcla(OC, PA, 0.4)))
    s.append(poly([(490, 430), (520, 470), (450, 560), (480, 640), (380, 740), (300, 820), (90, 820)], PA3, 0.35))
    s.append(halo(560, 430, 160, OR, 3, 0.16))
    s.append(elip(560, 432, 72, 16, OR))
    s.append(elip(560, 430, 46, 8, OR3))
    # coladas de lava: curvas suaves que bajan por la ladera
    s.append(camino("M528 440 C520 520 450 540 470 620 C488 690 400 720 380 800", trazo=OR, w=30, op=0.35))
    s.append(camino("M528 440 C520 520 450 540 470 620 C488 690 400 720 380 800", trazo=OR, w=16))
    s.append(camino("M530 446 C522 510 462 540 474 600", trazo=RO, w=6))
    s.append(camino("M598 442 C620 500 590 540 630 600 C655 640 650 680 700 720", trazo=OR, w=22, op=0.35))
    s.append(camino("M598 442 C620 500 590 540 630 600 C655 640 650 680 700 720", trazo=OR, w=11))
    for k in range(20):
        s.append(circ(560 + rnd.uniform(-110, 110), 400 - rnd.uniform(0, 120), rnd.uniform(3, 7), OR, rnd.uniform(0.5, 1)))
    # lomas y pueblo en primer plano
    s.append(camino("M0 760 C200 700 380 740 540 770 C700 800 900 720 1080 740 L1080 900 L0 900 Z", OC2))
    for k in range(9):
        x = 70 + k * 110 + (k % 2) * 20
        y = 770 + (k % 3) * 18
        s.append(rect(x, y - 40, 60, 40, PA2) + poly([(x - 8, y - 40), (x + 30, y - 70), (x + 68, y - 40)], PA3))
        s.append(rect(x + 22, y - 28, 16, 16, OR, op=0.9))
    s.append(camino("M0 830 C260 800 520 850 760 830 C900 818 1000 826 1080 820 L1080 940 L0 940 Z", OC))
    return _cierre("".join(s), 830, 1000)


PIEZAS = {
    "politica": politica,
    "ministerio": ministerio,
    "institucion": institucion,
    "externo": externo,
    "economia": economia,
    "cadena": cadena,
    "naturaleza": naturaleza,
}
