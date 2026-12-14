"""Fondos de eventos insignia (ronda 4, 14-dic-2026): acusación constitucional, interpelación, terremoto, incendio,
cuenta pública y elección. Los usa ArtePropio.TEMAS (game/componentes/arte_propio.gd) antes del fondo de la familia.

Mismo lienzo y zonas que eventos_a.py (1080×1440; sujeto entre y≈150 y y≈850, con el foco cerca de y≈520, que es lo que
muestra la franja del formato horizontal; mitad baja lisa en océano). Cuatro capas de valor: fondo apagado (océano y
panel), plano medio (panel claro), sujeto (oro y crema) y primer plano en sombra (océano hondo) que enmarca.
"""
import math
import random

from svg_base import (CR, CR2, CR3, OC, OC2, OC_HONDO, OR, OR2, OR3, PA, PA2, PA3, RO, camino, cielo, circ, ciudad,
                      cordillera, elip, estrellas, f, fundido_inferior, g, halo, linea, mezcla, nube, persona, pino,
                      poly, rayos, rect, siluetas, svg, vineta)

W, H = 1080, 1440
MURO = mezcla(OC, PA, 0.5)


def _cierre(cuerpo, desde=820, hasta=1000, cy=0.36):
    return svg(W, H, cuerpo + vineta(W, H, 0.6, cy) + fundido_inferior(W, H, desde, hasta))


def _silla(x, y, e, color, borde=None, respaldo=1.0):
    """Silla de respaldo alto vista de frente; (x, y) = pie al centro."""
    s = [rect(x - 34 * e, y - 150 * e * respaldo, 68 * e, 110 * e * respaldo, color, rx=14 * e)]
    s.append(rect(x - 42 * e, y - 50 * e, 84 * e, 18 * e, color, rx=6 * e))
    s.append(rect(x - 36 * e, y - 34 * e, 8 * e, 34 * e, color))
    s.append(rect(x + 28 * e, y - 34 * e, 8 * e, 34 * e, color))
    if borde:
        s.append(rect(x - 34 * e, y - 150 * e * respaldo, 68 * e, 7 * e, borde, rx=4 * e))
    return "".join(s)


def acusacion():
    """El Senado como jurado: estrado curvo con sillas de respaldo alto y, al frente, una silla vacía bajo un foco
    junto al expediente atado con cinta roja y el mazo."""
    s = [cielo(W, H, OC, OC2)]
    s.append(rect(0, 60, W, 720, MURO))
    for i in range(3):  # tres ventanales altos con luz fría que cae en haces
        x = 170 + i * 320
        s.append(rect(x, 130, 100, 300, OC2) + circ(x + 50, 130, 50, OC2))
        s.append(rect(x + 8, 136, 84, 290, CR, op=0.10) + circ(x + 50, 132, 42, CR, op=0.10))
        s.append(linea(x + 50, 84, x + 50, 430, MURO, 5) + linea(x, 280, x + 100, 280, MURO, 5))
        s.append(rayos(x + 50, 250, (78, 90, 102), 620, 70, CR, 0.035))
    for x in range(40, W, 160):  # pilastras
        s.append(rect(x, 60, 26, 720, mezcla(MURO, PA, 0.5)) + rect(x, 60, 4, 720, PA2, op=0.6))
    s.append(rect(0, 60, W, 14, OR2) + rect(0, 74, W, 4, OR3, op=0.5))
    # estrado curvo: cinco sillas detrás de un mesón de madera clara
    for k, dx in enumerate((-320, -160, 0, 160, 320)):
        e = 1.15 if dx == 0 else 0.95
        s.append(_silla(540 + dx, 520 - abs(dx) * 0.08, e, OC2, OR2, 1.25 if dx == 0 else 1.0))
    s.append(camino("M120 470 Q540 420 960 470 L960 590 Q540 545 120 590 Z", PA2))
    s.append(camino("M120 470 Q540 420 960 470", trazo=OR3, w=6))
    s.append(camino("M120 590 Q540 545 960 590 L960 610 Q540 565 120 610 Z", OC2))
    for x in range(180, 920, 120):  # tableros del mesón
        s.append(rect(x, 470 - (1 - ((x - 540) / 420) ** 2) * 40 + 12, 80, 70, PA3, op=0.45, rx=4))
    s.append(g(700, 438, rect(-46, -9, 92, 18, OR, rx=8) + rect(-10, 9, 20, 26, OR2) + rect(-28, 32, 56, 10, OR2, rx=4),
               giro=-14))  # mazo
    # foco sobre la silla vacía
    s.append(rayos(540, 40, (82, 90, 98), 820, 150, OR, 0.06))
    s.append(elip(540, 820, 250, 50, OR, 0.16) + elip(540, 820, 150, 30, OR3, 0.18))
    s.append(elip(540, 822, 80, 14, OC_HONDO, 0.5))
    s.append(_silla(540, 820, 1.6, CR2, CR) + rect(486, 600, 12, 160, CR, op=0.5))
    # mesa del expediente con cinta roja
    s.append(rect(700, 690, 200, 16, PA3) + rect(712, 706, 12, 110, PA2) + rect(876, 706, 12, 110, PA2))
    for i in range(5):
        s.append(rect(718 + i * 3, 600 + i * 18, 160, 16, (CR, CR2, OR3, CR, CR2)[i], rx=3))
    s.append(rect(786, 596, 16, 94, RO) + rect(718, 638, 166, 12, RO))
    s.append(poly([(786, 600), (760, 572), (794, 584)], RO) + poly([(802, 600), (830, 574), (796, 586)], RO))
    # público de espaldas en primer plano
    s.append(siluetas(3, -30, 230, 900, 2.0, OC, 31) + siluetas(2, 900, 1110, 900, 2.0, OC, 33))
    s.append(siluetas(2, -60, 120, 990, 2.5, OC_HONDO, 37) + siluetas(2, 980, 1140, 990, 2.5, OC_HONDO, 39))
    return _cierre("".join(s), 860, 1020)


def interpelacion():
    """La Cámara interpela: el atril de los micrófonos en el centro y las bancadas en gradas con manos alzadas."""
    s = [cielo(W, H, OC, OC2)]
    s.append(rect(0, 70, W, 700, MURO))
    s.append(halo(540, 300, 150, OR, 3, 0.10))
    s.append(circ(540, 250, 92, OC2) + '<circle cx="540" cy="250" r="92" fill="none" stroke="%s" stroke-width="10"/>' % OR)
    for k in range(12):  # reloj sin números: solo marcas
        a = math.radians(k * 30)
        r0 = 70 if k % 3 else 62
        s.append(linea(540 + r0 * math.cos(a), 250 + r0 * math.sin(a), 540 + 82 * math.cos(a), 250 + 82 * math.sin(a),
                       CR2, 5 if k % 3 == 0 else 3))
    s.append(linea(540, 250, 540, 196, CR, 7) + linea(540, 250, 586, 268, OR3, 5) + circ(540, 250, 8, OR))
    rnd = random.Random(52)
    for r in range(4):  # gradas en arco con diputados y manos alzadas
        cy = 470 + r * 70
        rx = 470 + r * 30
        tono = mezcla(PA, OC, 0.15 + r * 0.12)
        s.append(camino("M%s %s Q540 %s %s %s L%s %s Q540 %s %s %s Z" % (
            f(540 - rx), f(cy + 70), f(cy - 60), f(540 + rx), f(cy + 70), f(540 + rx), f(cy + 110), f(cy - 20),
            f(540 - rx), f(cy + 110)), tono))
        n = 9 + r * 2
        for i in range(n):
            t = i / (n - 1)
            x = 540 - rx * 0.92 + t * rx * 1.84
            y = cy + 70 - (1 - (2 * t - 1) ** 2) * 65 + 4
            if abs(x - 540) < 120 and r >= 2:
                continue
            c = mezcla(OC2, PA2, 0.3 + r * 0.1)
            s.append(persona(x, y, 0.55 + r * 0.08, c))
            if rnd.random() < 0.38:  # mano alzada
                lado = rnd.choice((-1, 1))
                hx = x + lado * 18 * (0.55 + r * 0.08)
                e = 0.55 + r * 0.08
                top = y - 100 * e - 40
                s.append(camino("M%s %s L%s %s" % (f(hx), f(y - 40 * e), f(hx + lado * 8 * e), f(top)), trazo=c, w=16 * e))
                s.append(g(hx + lado * 8 * e, top - 10 * e, elip(0, 0, 11 * e, 17 * e, CR3 if r < 3 else c)
                           + rect(-12 * e, 2 * e, 7 * e, 11 * e, CR3 if r < 3 else c, rx=3 * e), giro=lado * 8))
    # atril al centro, bajo foco
    s.append(rayos(540, 60, (84, 90, 96), 760, 120, OR, 0.07))
    s.append(elip(540, 820, 200, 36, OR, 0.15))
    s.append(poly([(470, 620), (610, 620), (640, 820), (440, 820)], PA3))
    s.append(poly([(470, 620), (610, 620), (614, 640), (466, 640)], OR3))
    s.append(poly([(500, 660), (580, 660), (596, 790), (484, 790)], OR, 0.55))
    s.append(poly([(452, 596), (628, 596), (612, 624), (468, 624)], CR2))
    s.append(poly([(470, 590), (560, 586), (566, 606), (474, 610)], CR))  # hojas del discurso
    for dx, giro in ((-30, -16), (32, 14)):
        s.append(g(540 + dx, 598, linea(0, 0, 0, -84, CR3, 5) + elip(0, -94, 11, 16, PA2) + circ(0, -100, 9, OC2), giro))
    s.append(circ(574, 506, 6, RO))  # luz de micrófono abierto
    s.append(siluetas(2, -60, 160, 960, 2.4, OC_HONDO, 57) + siluetas(2, 920, 1140, 960, 2.4, OC_HONDO, 59))
    return _cierre("".join(s), 870, 1030)


def terremoto():
    """Ciudad de noche partida por una grieta, edificios inclinados, polvo y el trazo del sismógrafo en el cielo."""
    s = [cielo(W, H, OC, OC2), estrellas(40, 0, 0, W, 300, 61)]
    s.append(cordillera(560, 230, 3, mezcla(OC, PA, 0.4), picos=6, nieve=mezcla(CR, PA, 0.6)))
    # trazo del sismógrafo
    p = []
    for i in range(0, 1081, 12):
        t = i / 1080.0
        amp = 6 + 130 * math.exp(-((t - 0.5) / 0.16) ** 2)
        p.append((i, 250 + amp * math.sin(i * 0.19) * (1 if (i // 12) % 2 else -1) * 0.8))
    d = "M" + " L".join("%s %s" % (f(x), f(y)) for x, y in p)
    s.append(camino(d, trazo=OR2, w=9, op=0.45) + camino(d, trazo=OR, w=4))
    s.append(linea(0, 250, W, 250, OR3, 2, op=0.25, dash="6 10"))
    # ciudad: fondo recto, frente inclinado
    s.append(ciudad(-10, 1090, 640, 5, mezcla(OC, PA, 0.75), (90, 230), mezcla(OR, OC, 0.4), 0.25))
    edificios = ((150, 250, 300, -5), (400, 180, 380, 3), (640, 220, 260, 7), (880, 200, 320, -3))
    for x, w, h, giro in edificios:
        cuerpo = rect(-w / 2, -h, w, h, PA2) + rect(-w / 2, -h, 10, h, PA3)
        for vy in range(int(-h + 22), -30, 40):
            for vx in range(int(-w / 2 + 22), int(w / 2 - 30), 38):
                cuerpo += rect(vx, vy, 18, 22, OR if (vx * 3 + vy) % 7 == 0 else OC2, op=0.85)
        s.append(g(x, 700, cuerpo, giro))
    # suelo partido
    s.append(poly([(-20, 690), (1100, 690), (1100, 1000), (-20, 1000)], mezcla(OC, PA, 0.3)))
    grieta = [(560, 690), (520, 740), (585, 790), (500, 850), (560, 905), (470, 1000)]
    ancho = [6, 18, 26, 34, 28, 40]
    izq = [(x - w, y) for (x, y), w in zip(grieta, ancho)]
    der = [(x + w, y) for (x, y), w in zip(grieta, ancho)]
    s.append(poly(izq + der[::-1], OC_HONDO))
    s.append(camino("M" + " L".join("%s %s" % (f(x), f(y)) for x, y in der), trazo=OR2, w=4, op=0.7))
    rnd = random.Random(64)
    for _ in range(14):  # escombros
        x, y = rnd.uniform(60, 1020), rnd.uniform(700, 860)
        s.append(g(x, y, rect(-14, -9, 28, 18, rnd.choice((PA2, PA3, CR3)), rx=2), rnd.uniform(-40, 40),
                   rnd.uniform(0.6, 1.6)))
    s.append(nube(330, 700, 90, CR3, 6, 6, 0.22) + nube(760, 690, 110, CR3, 9, 6, 0.18))
    # vehículo de rescate con baliza roja
    s.append(rect(780, 760, 170, 70, CR2, rx=10) + rect(900, 772, 44, 30, OC2, rx=4) + rect(780, 790, 170, 10, OR))
    s.append(circ(815, 834, 18, OC) + circ(915, 834, 18, OC))
    s.append(halo(840, 752, 60, RO, 3, 0.16) + rect(828, 742, 24, 14, RO, rx=4))
    return _cierre("".join(s), 860, 1020)


def _llama(x, y, h, w, semilla, nucleo=False):
    """Lengua de fuego: contorno oro, interior oro claro y, si `nucleo`, centro rojo."""
    rnd = random.Random(semilla)
    def forma(esc):
        hh, ww = h * esc, w * esc
        return camino("M%s %s C%s %s %s %s %s %s C%s %s %s %s %s %s Z" % (
            f(x - ww), f(y), f(x - ww * 1.1), f(y - hh * 0.5), f(x - ww * 0.1), f(y - hh * 0.6),
            f(x + rnd.uniform(-0.2, 0.2) * ww), f(y - hh), f(x + ww * 0.3), f(y - hh * 0.55), f(x + ww * 1.2), f(y - hh * 0.4),
            f(x + ww), f(y)), OR if esc == 1 else (OR3 if esc > 0.5 else RO))
    return forma(1) + forma(0.62) + (forma(0.3) if nucleo else "")


def _columna(x0, y0, y1, r0, r1, deriva, color, semilla, op=1.0, paso=26):
    """Columna de humo continua: bolas que crecen y se corren con la altura."""
    rnd = random.Random(semilla)
    s = []
    n = int((y0 - y1) / paso)
    for i in range(n + 1):
        t = i / max(n, 1)
        y = y0 - (y0 - y1) * t
        r = r0 + (r1 - r0) * t
        cx = x0 + deriva * t * t
        for k in (-0.55, 0, 0.55):
            s.append(circ(cx + k * r + rnd.uniform(-0.12, 0.12) * r, y + rnd.uniform(-0.1, 0.1) * r, r * rnd.uniform(0.6, 0.78),
                          color, op))
    return "".join(s)


def incendio():
    """Cerros con bosque en llamas, una columna de humo enorme, un avión cisterna y casas que miran el fuego."""
    s = [cielo(W, H, OC, mezcla(OC, OR2, 0.22)), estrellas(25, 0, 0, W, 200, 71)]
    s.append(halo(560, 620, 460, OR, 4, 0.07))
    s.append(_columna(560, 600, 40, 70, 230, 260, mezcla(PA, OC, 0.35), 81))
    s.append(_columna(545, 610, 200, 50, 170, 190, mezcla(PA, OC, 0.1), 82))
    s.append(_columna(520, 620, 420, 40, 110, 60, mezcla(PA3, OR2, 0.45), 83, 0.85))  # base iluminada por el fuego
    s.append(cordillera(660, 200, 11, mezcla(OC, PA, 0.55), picos=5))
    s.append(halo(540, 690, 320, OR, 3, 0.10))
    s.append(cordillera(720, 120, 13, mezcla(OC, PA, 0.3), picos=7))
    for i in range(13):  # frente de fuego sobre la loma media
        x = 180 + i * 60
        y = 700 - 36 * math.sin(i / 12 * math.pi)
        s.append(pino(x, y + 8, 80, OC_HONDO))
        s.append(_llama(x + 8, y + 12, 90 + 80 * math.sin(i / 12 * math.pi), 30, 200 + i, nucleo=(i in (5, 6, 7))))
    rnd = random.Random(77)
    for _ in range(30):  # pavesas
        s.append(circ(rnd.uniform(200, 900), rnd.uniform(380, 680), rnd.uniform(2, 5), OR3, rnd.uniform(0.4, 0.9)))
    # avión cisterna que suelta agua sobre el borde del fuego
    avion = (poly([(-110, 0), (90, -8), (120, 0), (90, 10), (-110, 8)], CR2) + poly([(-20, 0), (30, -60), (50, -60), (30, 0)], CR3)
             + poly([(-20, 4), (30, 50), (50, 50), (30, 4)], CR3) + poly([(-110, 2), (-130, -34), (-112, -34), (-90, 0)], CR3))
    s.append(g(250, 300, avion, giro=8))
    for k in range(10):
        s.append(circ(230 + k * 6, 330 + k * 30, 10 + k * 5, CR, 0.10))
    s.append(cordillera(820, 80, 17, OC, picos=9))
    for i in range(9):  # bosque y casas en primer plano
        s.append(pino(40 + i * 125, 860 - (i % 3) * 10, 120 + (i % 2) * 40, OC_HONDO))
    for x in (230, 380, 700, 840):
        s.append(rect(x, 800, 90, 60, OC2) + poly([(x - 10, 800), (x + 45, 765), (x + 100, 800)], OC2))
        s.append(poly([(x - 10, 800), (x + 45, 765), (x + 50, 768), (x - 4, 800)], OR2, 0.7))
        s.append(rect(x + 20, 818, 18, 20, OR, op=0.8) + rect(x + 52, 818, 18, 20, OR, op=0.5))
    return _cierre("".join(s), 870, 1030, 0.42)


def cuenta_publica():
    """Cuenta pública: de espaldas, quien gobierna con la banda (genérica, roja y dorada) habla al Congreso pleno."""
    s = [cielo(W, H, OC, OC2)]
    s.append(rect(0, 50, W, 760, MURO))
    for x in range(60, W, 192):  # pilastras y paños
        s.append(rect(x, 50, 30, 760, mezcla(MURO, PA, 0.5)) + rect(x, 50, 5, 760, PA2, op=0.6))
    s.append(camino("M40 330 Q540 110 1040 330 L1040 362 Q540 142 40 362 Z", PA2))  # galería en arco
    s.append(camino("M40 330 Q540 110 1040 330", trazo=OR3, w=4, op=0.7))
    for i in range(19):
        t = i / 18
        s.append(persona(70 + t * 940, 330 - (1 - (2 * t - 1) ** 2) * 220 + 2, 0.4, mezcla(OC2, PA, 0.45)))
    s.append(halo(540, 70, 90, OR, 3, 0.16))
    s.append(linea(540, 40, 540, 66, OR2, 4) + elip(540, 76, 90, 20, OR) + elip(540, 66, 60, 10, OR3))
    for k in range(-4, 5):
        s.append(circ(540 + k * 20, 98, 5, CR))
    s.append(rayos(540, 90, (78, 84, 90, 96, 102), 900, 55, OR, 0.05))
    rnd = random.Random(88)
    for r in range(4):  # el pleno, en gradas
        y = 450 + r * 62
        n = 11 + r
        for i in range(n):
            x = 40 + i * (1000 / (n - 1)) + rnd.uniform(-10, 10)
            s.append(persona(x, y, 0.62 + r * 0.09, mezcla(PA2, OC, 0.15 + r * 0.16)))
        s.append(rect(0, y, W, 26, mezcla(PA, OC, 0.15 + r * 0.14)) + rect(0, y, W, 4, OR2, op=0.6))
    # quien habla, de espaldas, con la banda; delante la testera
    s.append(elip(540, 640, 170, 190, OR, 0.07))
    s.append(persona(540, 840, 2.6, OC_HONDO))
    s.append(camino("M450 800 C456 750 494 708 540 702 C586 708 624 750 630 800", trazo=OR3, w=5, op=0.8))
    s.append(camino("M507 620 C511 598 525 590 540 590 C555 590 569 598 573 620", trazo=OR3, w=4, op=0.75))
    s.append(poly([(594, 716), (622, 732), (494, 840), (466, 824)], RO))  # banda genérica (hombro derecho a cadera)
    s.append(poly([(596, 720), (616, 731), (611, 737), (591, 726)], OR))
    s.append(poly([(390, 790), (690, 790), (712, 880), (368, 880)], OR2) + rect(390, 782, 300, 12, OR3))
    s.append(rect(500, 812, 80, 50, OR, op=0.5, rx=6))
    return _cierre("".join(s), 880, 1040)


def eleccion():
    """Local de votación: cámaras secretas en fila, la urna transparente con su sello rojo y un voto que cae."""
    s = [cielo(W, H, OC, OC2)]
    s.append(rect(0, 70, W, 720, MURO))
    for i in range(4):  # ventanas de gimnasio con la luz del amanecer
        x = 90 + i * 250
        s.append(rect(x, 120, 160, 190, OC2) + rect(x + 8, 128, 144, 174, OR, op=0.16))
        s.append(linea(x + 80, 120, x + 80, 310, MURO, 6) + linea(x, 215, x + 160, 215, MURO, 6))
        s.append(rayos(x + 80, 230, (70, 80), 600, 50, OR, 0.03))
    s.append(poly([(-20, 640), (1100, 640), (1100, 1000), (-20, 1000)], mezcla(OC, PA, 0.35)))
    for k in range(7):  # líneas de la cancha
        s.append(linea(540 + (k - 3) * 60, 640, 540 + (k - 3) * 260, 1000, OR2, 3, op=0.25))
    # cámaras secretas en perspectiva (izquierda)
    for k in range(5):
        e = 1 - k * 0.15
        x = 250 - k * 50
        y = 760 - k * 40
        w, h = 140 * e, 230 * e
        s.append(rect(x - w, y - h, w, h, PA2 if k % 2 else PA3) + rect(x - w, y - h, w, 14 * e, OR2))
        for j in range(4):
            s.append(rect(x - w + 10 * e + j * w / 4.3, y - h + 20 * e, w / 5, h * 0.74, mezcla(PA2, CR, 0.18), rx=6 * e))
    # fila de votantes (derecha)
    s.append(siluetas(5, 780, 1040, 700, 1.05, mezcla(OC2, PA, 0.5), 94))
    # la urna
    s.append(elip(560, 820, 190, 30, OC_HONDO, 0.7))
    s.append(rect(400, 560, 320, 260, CR, op=0.14) + rect(400, 560, 320, 260, "none",
                  extra='stroke="%s" stroke-width="6" stroke-opacity="0.9"' % CR2))
    rnd = random.Random(97)
    for _ in range(22):  # votos dentro
        x, y = rnd.uniform(420, 690), rnd.uniform(700, 800)
        s.append(g(x, y, rect(-22, -12, 44, 24, rnd.choice((CR, CR2, CR3)), rx=2), rnd.uniform(-35, 35)))
    s.append(poly([(400, 560), (720, 560), (690, 530), (430, 530)], CR2))
    s.append(rect(500, 538, 120, 12, OC2, rx=5))
    s.append(rect(400, 640, 320, 22, RO, op=0.9))  # sello
    s.append(linea(404, 566, 404, 812, CR, 3, op=0.7) + linea(716, 566, 716, 812, CR3, 3, op=0.5))
    # voto que entra, sostenido por una mano
    s.append(g(560, 470, rect(-40, -55, 80, 110, CR, rx=4) + linea(-24, -20, 24, -20, CR3, 4) + linea(-24, 0, 14, 0, CR3, 4)
               + rect(-12, 16, 24, 24, "none", extra='stroke="%s" stroke-width="4"' % OR2), giro=-6))
    mano = (camino("M0 0 C10 -18 36 -24 60 -20 L150 -34 L162 30 L70 34 C50 40 26 40 10 30 Z", CR3)  # manga y mano
            + rect(110, -40, 70, 78, PA3, rx=8) + rect(104, -40, 10, 78, OR2)
            + camino("M8 -6 C-10 -10 -22 -2 -18 10 C-12 18 0 16 10 10", CR2) + elip(-6, 26, 16, 9, CR2))
    s.append(g(578, 430, mano, giro=-12))
    s.append(halo(560, 470, 130, OR, 3, 0.12))
    s.append(siluetas(2, -60, 140, 990, 2.4, OC_HONDO, 99))
    return _cierre("".join(s), 870, 1030)


PIEZAS = {
    "acusacion": acusacion,
    "interpelacion": interpelacion,
    "terremoto": terremoto,
    "incendio": incendio,
    "cuenta_publica": cuenta_publica,
    "eleccion": eleccion,
}
