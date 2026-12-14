"""Fondos de eventos, segunda versión (ronda 4, 14-dic-2026) de las familias que se veían más planas: naturaleza,
economia, externo, vecino y comision. Reemplazan a las de eventos_a.py y eventos_b.py.

Mismo lienzo y zonas (1080×1440; sujeto entre y≈150 y y≈850 con el foco cerca de y≈520; mitad baja lisa). Cuatro capas
de valor: fondo apagado, plano medio, sujeto en oro y crema, y primer plano en sombra que enmarca.
"""
import math
import random

from svg_base import (CR, CR2, CR3, OC, OC2, OC_HONDO, OR, OR2, OR3, PA, PA2, PA3, RO, camino, cielo, circ,
                      cordillera, elip, estrellas, f, fundido_inferior, g, halo, linea, mezcla, nube, persona, pino,
                      poly, rayos, rect, svg, vineta)

W, H = 1080, 1440
MURO = mezcla(OC, PA, 0.5)


def _cierre(cuerpo, desde=820, hasta=1000, cy=0.36):
    return svg(W, H, cuerpo + vineta(W, H, 0.6, cy) + fundido_inferior(W, H, desde, hasta))


def _trazo(p):
    return "M" + " L".join("%s %s" % (f(x), f(y)) for x, y in p)


def _cinta(p, w0, w1, color, op=1.0):
    """Cinta que se ensancha de w0 a w1 siguiendo los puntos p (río o camino en perspectiva)."""
    izq, der = [], []
    for i, (x, y) in enumerate(p):
        xa, ya = p[max(i - 1, 0)]
        xb, yb = p[min(i + 1, len(p) - 1)]
        n = math.hypot(xb - xa, yb - ya) or 1.0
        nx, ny = -(yb - ya) / n, (xb - xa) / n
        w = (w0 + (w1 - w0) * i / (len(p) - 1)) / 2
        izq.append((x + nx * w, y + ny * w))
        der.append((x - nx * w, y - ny * w))
    return poly(izq + der[::-1], color, op)


def naturaleza():
    """La cordillera nevada y un valle con su río; sobre la costa avanza un frente de lluvia con un relámpago."""
    s = [cielo(W, H, OC, OC2), estrellas(50, 520, 0, W, 300, 101)]
    s.append(halo(830, 170, 90, CR3, 3, 0.12) + circ(830, 170, 46, CR2) + circ(812, 160, 40, mezcla(CR2, PA, 0.25)))
    s.append(cordillera(470, 290, 21, mezcla(OC, PA, 0.55), picos=6, nieve=mezcla(CR, PA, 0.35)))
    s.append(cordillera(560, 200, 22, mezcla(OC, PA, 0.85), picos=8, nieve=mezcla(CR, PA, 0.15)))
    # frente de lluvia a la izquierda
    for k, (cx, cy, r) in enumerate(((140, 210, 120), (330, 170, 140), (90, 300, 100), (400, 280, 110))):
        s.append(nube(cx, cy, r, mezcla(OC, PA, 0.35 + k * 0.08), 110 + k, 7))
    for i in range(46):
        x = -40 + i * 12
        s.append(linea(x, 300, x - 60, 640, CR3, 3, op=0.22))
    s.append(poly([(300, 250), (262, 360), (292, 360), (246, 480), (330, 330), (298, 330), (334, 250)], OR))
    s.append(halo(290, 360, 80, OR, 2, 0.12))
    # lomas del valle y el río que brilla con la luna
    s.append(camino("M-20 640 C200 560 420 600 560 650 C700 600 900 560 1100 620 L1100 1000 L-20 1000 Z", PA))
    eje = []
    for i in range(25):
        u = i / 24
        eje.append((575 + 70 * math.sin(u * 3.2 * math.pi) * u - 60 * u, 640 + 280 * u))
    s.append(camino("M-20 720 C160 680 330 700 470 750 C520 780 540 840 520 1000 L-20 1000 Z", mezcla(PA, OC, 0.35)))
    s.append(camino("M1100 700 C930 680 780 700 680 760 C640 790 640 860 700 1000 L1100 1000 Z", mezcla(PA, OC, 0.45)))
    s.append(_cinta(eje, 8, 120, mezcla(PA3, CR, 0.12)))
    s.append(_cinta(eje, 2, 30, OR3, 0.5))
    for i in range(8):  # álamos y casas del valle
        x = 120 + i * 120 + (40 if i > 3 else 0)
        y = 700 + (i % 3) * 18
        s.append(pino(x, y, 70 + (i % 2) * 24, mezcla(OC, PA, 0.15)))
    for x, y in ((300, 760), (760, 770), (860, 742)):
        s.append(rect(x, y, 54, 34, OC2) + poly([(x - 6, y), (x + 27, y - 22), (x + 60, y)], OC2))
        s.append(rect(x + 20, y + 10, 14, 14, OR, op=0.85))
    s.append(poly([(294, 760), (327, 738), (360, 760)], RO))  # un techo rojo, el único acento
    return _cierre("".join(s), 860, 1020)


def economia():
    """Mina de cobre a rajo abierto en terrazas, un camión minero, cátodos apilados y el precio en el cielo."""
    s = [cielo(W, H, OC, mezcla(OC, OR2, 0.18))]
    s.append(cordillera(430, 160, 31, mezcla(OC, PA, 0.5), picos=6, nieve=mezcla(CR, PA, 0.5)))
    # precio del cobre: sube en oro y el último tramo cae en rojo
    p = [(90, 300), (200, 250), (300, 270), (410, 190), (520, 215), (640, 140), (760, 160), (870, 110)]
    s.append(camino(_trazo(p), trazo=OR2, w=12, op=0.35) + camino(_trazo(p), trazo=OR, w=5))
    for x, y in p:
        s.append(circ(x, y, 9, OC) + circ(x, y, 5, OR3))
    s.append(linea(870, 110, 960, 190, RO, 6) + poly([(982, 212), (944, 200), (972, 172)], RO))
    s.append(linea(80, 330, 1000, 330, OR3, 2, op=0.2, dash="4 12"))
    # el rajo: terrazas elípticas cada vez más hondas
    s.append(poly([(-20, 470), (1100, 470), (1100, 1000), (-20, 1000)], mezcla(mezcla(PA, OR2, 0.18), OC, 0.3)))
    for k in range(7):
        rx, ry, cy = 560 - k * 66, 190 - k * 22, 640 + k * 12
        claro = mezcla(mezcla(PA, OR2, 0.28), OC, 0.15 + k * 0.1)
        s.append(elip(540, cy, rx, ry, claro))
        s.append(camino("M%s %s A%s %s 0 0 1 %s %s" % (f(540 - rx), f(cy), f(rx), f(ry), f(540 + rx), f(cy)),
                        trazo=mezcla(OR2, CR, 0.2), w=5, op=0.55))
        s.append(elip(540, cy + 9, rx - 16, ry - 8, mezcla(claro, OC, 0.18)))
    s.append(elip(540, 726, 90, 26, OC_HONDO, 0.8))
    # camión minero (oro) subiendo por el camino
    cam = (rect(-120, -70, 200, 60, OR) + rect(-120, -70, 200, 10, OR3) + poly([(80, -70), (130, -70), (130, -20), (80, -10)], OR2)
           + rect(92, -62, 28, 22, OC2) + rect(-110, -12, 220, 14, OC2)
           + circ(-74, 18, 32, OC_HONDO) + circ(-74, 18, 14, PA3) + circ(70, 18, 32, OC_HONDO) + circ(70, 18, 14, PA3))
    s.append(g(330, 640, cam, giro=-7, escala=0.85))
    # cátodos de cobre apilados en primer plano
    s.append(elip(830, 846, 200, 22, OC_HONDO, 0.7))
    for i in range(5):
        x, y = 690 + (i % 2) * 10, 830 - i * 34
        s.append(rect(x, y - 30, 250, 30, OR2) + poly([(x, y - 30), (x + 250, y - 30), (x + 270, y - 44), (x + 20, y - 44)], OR3 if i % 2 else OR))
        s.append(rect(x + 250, y - 30, 20, 30, OR2) + poly([(x + 250, y - 30), (x + 270, y - 44), (x + 270, y - 14), (x + 250, y)], mezcla(OR2, OC, 0.3)))
        s.append(linea(x + 12, y - 15, x + 238, y - 15, OR, 2, op=0.6))
    return _cierre("".join(s), 870, 1030)


def _sudamerica(cx, cy, e):
    """Contorno simplificado de Sudamérica (sin precisión cartográfica), con la franja de Chile en oro."""
    p = [(-60, -270), (0, -285), (60, -275), (110, -250), (160, -210), (220, -160), (260, -110), (250, -60), (220, -10),
         (180, 40), (150, 90), (110, 140), (80, 175), (70, 210), (40, 240), (20, 290), (0, 330), (-15, 360), (-35, 350),
         (-45, 300), (-50, 240), (-60, 160), (-70, 80), (-90, 0), (-120, -60), (-140, -110), (-120, -170), (-100, -230),
         (-80, -260)]
    costa = [(-96, -40), (-90, 0), (-70, 80), (-60, 160), (-50, 240), (-45, 300), (-35, 350), (-15, 360)]
    chile = costa + [(-8, 340), (-24, 300), (-30, 240), (-40, 160), (-50, 80), (-70, 0), (-74, -40)]
    return (poly([(cx + x * e, cy + y * e) for x, y in p], PA3)
            + poly([(cx + x * e, cy + y * e) for x, y in chile], OR))


def externo():
    """El mundo desde Chile: globo con Sudamérica y rutas que salen de la franja dorada, y un buque en el horizonte."""
    cx, cy, r = 540, 450, 300
    s = [cielo(W, H, OC, OC2), estrellas(90, 0, 0, W, 760, 21)]
    s.append(halo(cx, cy, r + 160, PA, 4, 0.2))
    s.append('<defs><clipPath id="globo"><circle cx="%d" cy="%d" r="%d"/></clipPath></defs>' % (cx, cy, r))
    s.append(circ(cx, cy, r, PA))
    gl = [_sudamerica(cx - 10, cy + 20, 0.78)]
    gl.append(poly([(cx - 57, cy - 191), (cx - 96, cy - 214), (cx - 143, cy - 245), (cx - 190, cy - 292), (cx - 166, cy - 308),
                    (cx - 119, cy - 269), (cx - 72, cy - 230)], PA3))  # Centroamérica, apenas
    gl.append(poly([(cx + 250, cy - 170), (cx + 330, cy - 190), (cx + 370, cy - 80), (cx + 330, cy + 70), (cx + 270, cy + 10),
                    (cx + 240, cy - 80)], PA3))  # África, al borde
    for k in range(-4, 5):
        gl.append(linea(cx - r, cy + k * 62, cx + r, cy + k * 62, OC2, 2, op=0.4))
    for k in range(1, 5):
        gl.append('<ellipse cx="%d" cy="%d" rx="%s" ry="%d" fill="none" stroke="%s" stroke-width="2" opacity="0.4"/>'
                  % (cx, cy, f(r * k / 5), r, OC2))
    gl.append(circ(cx + 150, cy + 70, r, OC, 0.4))  # lado en sombra
    gl.append(circ(cx - 120, cy - 120, 140, CR, 0.05))  # brillo
    s.append('<g clip-path="url(#globo)">%s</g>' % "".join(gl))
    s.append('<circle cx="%d" cy="%d" r="%d" fill="none" stroke="%s" stroke-width="5" opacity="0.7"/>' % (cx, cy, r, PA3))
    s.append(camino("M%d %d A%d %d 0 0 1 %d %d" % (cx - r, cy, r, r, cx, cy - r), trazo=CR3, w=4, op=0.35))
    origen = (cx - 58, cy + 80)
    for (tx, ty, alto) in ((cx - 210, cy - 250, -120), (cx + 280, cy - 90, -150), (cx + 420, cy - 300, -260),
                           (cx - 420, cy - 120, -160), (cx + 120, cy - 330, -200)):
        mx, my = (origen[0] + tx) / 2, min(origen[1], ty) + alto
        s.append(camino("M%s %s Q%s %s %s %s" % (f(origen[0]), f(origen[1]), f(mx), f(my), f(tx), f(ty)), trazo=OR, w=4,
                        extra='stroke-dasharray="14 12"'))
        s.append(circ(tx, ty, 16, OR, 0.3) + circ(tx, ty, 8, OR3))
    s.append(halo(origen[0], origen[1], 40, OR, 3, 0.25) + circ(origen[0], origen[1], 10, RO))
    # mar y buque portacontenedores en el horizonte
    s.append(rect(-20, 780, 1120, 240, mezcla(OC, PA, 0.4)))
    for k in range(5):
        s.append(linea(60 + k * 210, 810 + k * 14, 200 + k * 210, 810 + k * 14, CR3, 3, op=0.25))
    buque = (poly([(-260, 0), (250, 0), (220, 50), (-230, 50)], PA3) + rect(150, -70, 70, 70, CR3) + rect(162, -60, 46, 14, OC2)
             + rect(196, -110, 12, 40, CR3))
    rnd = random.Random(42)
    for col in range(9):
        for fila in range(3):
            buque += rect(-240 + col * 42, -28 - fila * 26, 38, 24, rnd.choice((PA2, PA3, OR2, CR2, OR)), rx=2)
    s.append(g(600, 800, buque, escala=1.1))
    return _cierre("".join(s), 860, 1020, 0.33)


def vecino():
    """Paso fronterizo en la cordillera: el camino de curvas sube hasta el complejo aduanero, con camiones de noche."""
    s = [cielo(W, H, OC, OC2), estrellas(70, 0, 0, W, 320, 41)]
    s.append(halo(540, 230, 160, OR, 3, 0.08) + circ(540, 230, 60, OR3, 0.85))
    s.append(cordillera(470, 300, 51, mezcla(OC, PA, 0.5), picos=5, nieve=mezcla(CR, PA, 0.3)))
    s.append(cordillera(600, 220, 52, mezcla(OC, PA, 0.85), picos=6, nieve=mezcla(CR, PA, 0.1)))
    s.append(poly([(-20, 620), (1100, 600), (1100, 1000), (-20, 1000)], mezcla(PA, OC, 0.3)))
    # camino de curvas (los caracoles) hacia el paso: cada tramo más angosto con la distancia
    curvas = [(560, 960), (840, 850), (290, 770), (780, 690), (360, 620), (700, 560), (450, 505), (620, 465), (540, 440)]
    for capa, color, k in ((0, OC2, 1.35), (1, PA3, 1.0)):
        for i, ((xa, ya), (xb, yb)) in enumerate(zip(curvas, curvas[1:])):
            w = 52 * (1 - i / len(curvas)) + 8
            s.append(linea(xa, ya, xb, yb, color, w * k))
    for i, ((xa, ya), (xb, yb)) in enumerate(zip(curvas, curvas[1:])):
        s.append(linea(xa, ya, xb, yb, OR3, max(1.5, 4 - i * 0.4), op=0.55, dash="18 20"))
    for (x, y, giro) in ((660, 655, 172), (520, 600, -9), (610, 536, 167), (560, 800, 171)):  # camiones con sus luces
        cam = rect(-46, -22, 70, 26, CR2, rx=3) + rect(24, -18, 24, 22, OR2, rx=3) + circ(-30, 6, 8, OC) + circ(30, 6, 8, OC)
        e = 0.6 + (y - 440) / 520
        s.append(g(x, y - 14 * e, cam + rayos(48, -4, (0,), 110, 18, OR3, 0.18) + circ(48, -4, 5, OR3), giro, e))
    # complejo fronterizo: un gran techo sobre las casetas, sin banderas ni escudos
    s.append(rect(400, 360, 280, 18, CR2) + poly([(380, 360), (700, 360), (660, 330), (420, 330)], CR3))
    for x in (420, 500, 580, 650):
        s.append(rect(x, 378, 14, 64, PA3))
    s.append(rect(440, 400, 60, 40, OC2) + rect(450, 408, 40, 20, OR, op=0.8) + rect(580, 400, 60, 40, OC2)
             + rect(590, 408, 40, 20, OR, op=0.8))
    s.append(rect(520, 410, 40, 6, RO) + rect(556, 404, 6, 18, CR2))  # barrera
    for i in range(6):
        s.append(pino(30 + i * 40, 900 - i * 6, 80, OC_HONDO) + pino(1050 - i * 42, 900 - i * 5, 86, OC_HONDO))
    return _cierre("".join(s), 870, 1030, 0.33)


def comision():
    """Sala de comisión: mesa en herradura con micrófonos y placas lisas, la mesa del citado al frente y una pantalla."""
    s = [cielo(W, H, OC, OC2)]
    s.append(rect(0, 60, W, 760, MURO))
    for x in range(0, W, 90):  # paneles de madera del muro
        s.append(rect(x + 4, 120, 82, 500, mezcla(MURO, PA, 0.35), rx=4))
    s.append(rect(0, 610, W, 14, OR2))
    # pantalla con barras (sin texto)
    s.append(rect(330, 150, 420, 240, OC2, rx=8) + rect(344, 164, 392, 212, PA, rx=4))
    for i, h in enumerate((80, 120, 100, 150, 130, 170)):
        s.append(rect(374 + i * 58, 350 - h, 36, h, OR if i == 5 else PA3))
    s.append(halo(540, 270, 260, PA3, 3, 0.10))
    # mesa en herradura (vista desde el lugar del citado)
    s.append(camino("M150 470 L150 640 Q540 700 930 640 L930 470 L860 470 L860 600 Q540 650 220 600 L220 470 Z", PA2))
    s.append(camino("M150 470 L150 640 Q540 700 930 640 L930 470", trazo=OR3, w=6))
    for k in range(9):
        t = k / 8
        x = 200 + t * 680
        y = 470 + (1 - (2 * t - 1) ** 2) * 120 + (1 - abs(2 * t - 1)) * 10
        if k in (0, 8):
            y = 520
        s.append(persona(x, y + 8, 0.7, mezcla(OC2, PA, 0.4)))
        s.append(rect(x - 30, y + 12, 60, 18, CR2, rx=3) + linea(x + 14, y + 12, x + 24, y - 30, CR3, 3) + circ(x + 25, y - 33, 5, OC2))
        if k == 4:
            s.append(circ(x + 25, y - 33, 6, RO))
    # mesa del citado en primer plano, con carpetas y su micrófono
    s.append(elip(540, 815, 300, 60, OR, 0.10))
    s.append(poly([(330, 770), (750, 770), (800, 860), (280, 860)], PA3) + poly([(330, 770), (750, 770), (756, 782), (324, 782)], OR3))
    s.append(poly([(400, 748), (560, 744), (570, 770), (392, 772)], CR) + poly([(410, 736), (556, 732), (562, 748), (404, 752)], CR2))
    s.append(g(640, 770, linea(0, 0, -10, -80, CR3, 5) + elip(-11, -90, 10, 15, PA2), 0))
    s.append(persona(540, 1000, 2.6, OC_HONDO))
    return _cierre("".join(s), 880, 1040)


PIEZAS = {
    "naturaleza": naturaleza,
    "economia": economia,
    "externo": externo,
    "vecino": vecino,
    "comision": comision,
}
