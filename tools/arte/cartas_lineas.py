"""Cartas para construir líneas propias (dueño, 28-dic-2026: «que sea estilo cartas y que no se vea como un formulario»): los cinco tipos, las
opciones de cada decisión de la obra y los consejos. 640 × 512, paleta congelada, sin texto, rostros, logos ni marcas. Se ven a ~150 px: un solo sujeto grande."""
from svg_base import (CR, CR2, CR3, OC, OC2, OC_HONDO, OR, OR2, OR3, PA, PA2, PA3, RO, camino, cielo, circ, ciudad, cordillera, elip, estrellas, f, g,
                      halo, linea, mezcla, persona, poly, rect, svg, vineta)

W, H = 640, 512
ALBA = mezcla(PA2, OR, 0.22)


def _cierre(c):
    return svg(W, H, c + vineta(W, H, 0.42, 0.45))


def _dia(semilla=3, y=300, sol=(500, 120)):
    """Amanecer con la cordillera al fondo: el cielo de las cartas de obras."""
    s = cielo(W, H, PA, ALBA) + halo(sol[0], sol[1], 120, OR, 4, 0.12) + circ(sol[0], sol[1], 42, OR3)
    s += cordillera(y, 170, semilla, PA2, 6, W, H, nieve=CR) + cordillera(y + 40, 100, semilla + 4, PA, 7, W, H)
    return s


def _coche(x, y, w, h, base=CR, franja=OR, puertas=2, ventana=OC2, frente=0):
    """Un coche visto de lado; `frente` 1 o -1 le inclina la nariz a ese lado."""
    n = h * 0.42
    a, b = (n if frente < 0 else 0), (n if frente > 0 else 0)
    d = "M%s %s L%s %s Q%s %s %s %s L%s %s Q%s %s %s %s L%s %s Z" % tuple(map(f, (
        x, y + h, x + a * 0.5, y + h * 0.35, x + a * 0.7, y, x + a + 10, y, x + w - b - 10, y, x + w - b * 0.7, y, x + w - b * 0.5, y + h * 0.35, x + w, y + h)))
    s = camino(d, base) + rect(x + a * 0.2, y + h * 0.68, w - (a + b) * 0.2, h * 0.13, franja)
    x0, x1 = x + a + 12, x + w - b - 12
    paso = (x1 - x0) / (puertas * 2 + 1)
    for k in range(puertas * 2 + 1):
        if k % 2:
            s += rect(x0 + k * paso + 3, y + h * 0.18, paso - 6, h * 0.74, CR2, 3) + rect(x0 + k * paso + 7, y + h * 0.24, paso - 14, h * 0.34, ventana, 2)
        else:
            s += rect(x0 + k * paso + 2, y + h * 0.22, paso - 4, h * 0.36, ventana, 4) + poly([(x0 + k * paso + 6, y + h * 0.54), (x0 + k * paso + 16, y + h * 0.24), (x0 + k * paso + 24, y + h * 0.24), (x0 + k * paso + 14, y + h * 0.54)], PA3, 0.6)
    for sg, lado in ((-1, a), (1, b)):
        if lado:
            px = x + 6 if sg < 0 else x + w - 6
            s += poly([(px - sg * lado * 0.62, y + h * 0.14), (px - sg * lado * 0.18, y + h * 0.5), (px - sg * lado * 0.85, y + h * 0.5), (px - sg * lado * 0.95, y + h * 0.14)], ventana)
            s += circ(px - sg * 9, y + h * 0.84, h * 0.055, OR3)
    s += rect(x + 14, y + h, w - 28, h * 0.1, OC_HONDO, 3)
    for r in (0.2, 0.32, 0.68, 0.8):
        s += circ(x + w * r, y + h * 1.1, h * 0.085, OC_HONDO) + circ(x + w * r, y + h * 1.1, h * 0.035, PA3)
    return s


def _frente(cx, y, w, h, base=CR, franja=OR, vidrio=OC2):
    """Un tren de frente: caja redondeada, parabrisas grande y dos focos."""
    s = rect(cx - w / 2, y, w, h, base, w * 0.2) + rect(cx - w / 2, y + h * 0.62, w, h * 0.16, franja)
    s += rect(cx - w * 0.4, y + h * 0.13, w * 0.8, h * 0.42, vidrio, w * 0.09)
    s += poly([(cx - w * 0.3, y + h * 0.53), (cx - w * 0.12, y + h * 0.15), (cx + w * 0.02, y + h * 0.15), (cx - w * 0.16, y + h * 0.53)], PA3, 0.7)
    s += rect(cx - w * 0.18, y + h * 0.04, w * 0.36, h * 0.055, OR, 3)
    for sg in (-1, 1):
        s += circ(cx + sg * w * 0.33, y + h * 0.85, w * 0.1, OR, 0.35) + circ(cx + sg * w * 0.33, y + h * 0.85, w * 0.06, OR3)
    return s + rect(cx - w * 0.34, y + h * 0.97, w * 0.68, h * 0.07, OC_HONDO, 4)


def _arbol(x, y, r, color=PA3, op=1.0):
    return rect(x - r * 0.09, y - r, r * 0.18, r, OC_HONDO, op=op) + circ(x, y - r * 1.35, r * 0.62, color, op) + circ(x - r * 0.42, y - r * 1.1, r * 0.42, color, op) + circ(x + r * 0.42, y - r * 1.08, r * 0.45, color, op)


def _casa(x, y, w, h, color, techo, luz=None):
    s = rect(x, y - h, w, h, color) + poly([(x - w * 0.1, y - h), (x + w * 0.5, y - h * 1.6), (x + w * 1.1, y - h)], techo)
    s += rect(x + w * 0.4, y - h * 0.55, w * 0.22, h * 0.55, OC_HONDO, 2)
    return s + rect(x + w * 0.1, y - h * 0.72, w * 0.2, h * 0.27, luz or OC2, 2) + rect(x + w * 0.72, y - h * 0.72, w * 0.2, h * 0.27, luz or OC2, 2)


def _grua(x, y, h, brazo, color=OR, gancho=0.55):
    s = linea(x, y, x, y - h, color, 9, cap="butt")
    n = int(h / 26)
    for k in range(n):
        yy = y - k * h / n
        s += linea(x - 9, yy, x + 9, yy - h / n, color, 3) + linea(x + 9, yy, x - 9, yy - h / n, color, 3)
    s += linea(x - 9, y, x - 9, y - h, color, 4) + linea(x + 9, y, x + 9, y - h, color, 4)
    sg = 1 if brazo > 0 else -1
    s += linea(x - sg * abs(brazo) * 0.28, y - h, x + brazo, y - h, color, 8) + linea(x, y - h - 38, x + brazo * 0.8, y - h, color, 3) + linea(x, y - h - 38, x - sg * abs(brazo) * 0.26, y - h, color, 3) + linea(x, y - h, x, y - h - 38, color, 7)
    s += rect(x - sg * abs(brazo) * 0.28 - 14, y - h - 2, 28, 26, CR3) + rect(x + (4 if sg > 0 else -28), y - h + 4, 24, 24, CR)
    gx = x + brazo * gancho
    return s + linea(gx, y - h, gx, y - h * 0.62, CR2, 3) + rect(gx - 34, y - h * 0.62, 68, 13, CR2)


def modo_metro():
    """La calle arriba y, en corte, la estación con el tren llegando de frente."""
    s = cielo(W, 210, PA, ALBA) + circ(520, 70, 30, OR3) + cordillera(170, 90, 5, PA2, 6, W, 210, nieve=CR)
    s += ciudad(0, 640, 176, 12, OC2, (40, 118), OR, 0.3)
    for x in (70, 150, 480, 575):
        s += _arbol(x, 180, 30, PA3)
    s += rect(0, 176, W, 24, OC_HONDO) + rect(0, 176, W, 5, CR3)
    s += rect(0, 200, W, 312, mezcla(OC, OR2, 0.16))
    for x, y, r in ((40, 250, 9), (92, 330, 6), (28, 420, 10), (598, 262, 7), (560, 232, 5), (612, 360, 10), (600, 455, 7), (70, 480, 6)):
        s += circ(x, y, r, mezcla(OC, OR2, 0.34))
    s += rect(296, 160, 48, 90, OC_HONDO) + rect(288, 150, 64, 12, OR, 3) + rect(306, 122, 28, 28, RO, 5) + rect(312, 128, 16, 16, CR, 3)
    s += camino("M92 470 L92 372 Q92 232 320 232 Q548 232 548 372 L548 470 Z", CR3)
    s += camino("M112 470 L112 376 Q112 254 320 254 Q528 254 528 376 L528 470 Z", OC_HONDO)
    s += camino("M112 470 L112 376 Q112 254 320 254 Q528 254 528 376 L528 470 Z", OR, op=0.1)
    for x in (180, 460):
        s += rect(x - 30, 300, 60, 8, OR3, 4) + poly([(x - 28, 308), (x + 28, 308), (x + 52, 430), (x - 52, 430)], OR, 0.12)
    s += rect(112, 430, 108, 40, CR2) + rect(420, 430, 108, 40, CR2) + rect(112, 430, 108, 7, OR) + rect(420, 430, 108, 7, OR)
    for x in (142, 178):
        s += persona(x, 432, 0.62, OC) + persona(x + 300, 432, 0.62, OC)
    return _cierre(s + _frente(320, 282, 172, 184))


def modo_viaducto():
    """El tren pasa en altura sobre la avenida; abajo siguen los autos."""
    s = _dia(8, 300, (120, 110)) + ciudad(0, 640, 380, 21, PA, (50, 170), OR, 0.25) + rect(0, 380, W, 132, OC2)
    s += poly([(0, 512), (0, 440), (640, 400), (640, 512)], OC_HONDO)
    for k in range(6):
        s += poly([(20 + k * 112, 484 - k * 9), (76 + k * 112, 480 - k * 9), (76 + k * 112, 487 - k * 9), (20 + k * 112, 491 - k * 9)], CR3)
    for x in (86, 320, 554):
        s += poly([(x - 21, 270), (x + 21, 270), (x + 16, 452), (x - 16, 452)], CR2) + poly([(x + 4, 270), (x + 21, 270), (x + 16, 452), (x + 4, 452)], CR3) + poly([(x - 62, 262), (x + 62, 262), (x + 26, 300), (x - 26, 300)], CR2)
    s += rect(-4, 236, 648, 30, CR) + rect(-4, 258, 648, 10, CR3) + rect(-4, 226, 648, 10, PA3)
    s += _coche(-60, 116, 218, 100) + _coche(164, 116, 218, 100) + _coche(388, 116, 218, 100, frente=1)
    s += g(420, 420, rect(0, 10, 92, 24, RO, 9) + rect(20, -6, 48, 20, RO, 9) + rect(26, -1, 36, 12, PA3, 4) + circ(20, 35, 10, OC_HONDO) + circ(72, 35, 10, OC_HONDO))
    return _cierre(s)


def modo_tranvia():
    """El tranvía por una calle con árboles, a la altura de la gente."""
    s = _dia(14, 270, (330, 100)) + ciudad(0, 640, 350, 33, PA2, (70, 180), OR, 0.3) + rect(0, 346, W, 166, PA)
    for x in (40, 128, 520, 604):
        s += _arbol(x, 356, 56, mezcla(PA3, OR, 0.14))
    s += rect(0, 408, W, 104, mezcla(PA, OC, 0.6)) + rect(0, 404, W, 8, CR3)
    s += linea(0, 176, 640, 176, OC, 4) + linea(300, 176, 280, 214, OC, 5) + linea(280, 214, 306, 236, OC, 5)
    for x in (18, 622):
        s += rect(x - 5, 150, 10, 260, OC) + rect(x - 5 if x < 100 else x - 60, 166, 65, 6, OC)
    s += _coche(52, 238, 270, 144, frente=-1) + _coche(330, 238, 262, 144, frente=1) + rect(316, 250, 22, 128, PA3, 4)
    for y in (404, 440):
        s += rect(0, y, W, 6, CR2)
    for x in range(10, 640, 44):
        s += rect(x, 414, 20, 22, OC, op=0.55)
    s += persona(108, 512, 1.0, OC_HONDO) + persona(560, 512, 1.08, OC_HONDO) + persona(480, 516, 0.92, OC_HONDO)
    return _cierre(s)


def modo_tren():
    """El tren de cercanías sale de la ciudad hacia la cordillera, con sus postes."""
    s = _dia(19, 290, (110, 104)) + rect(0, 318, W, 194, mezcla(PA, OR2, 0.22))
    s += ciudad(400, 640, 322, 4, PA, (30, 90), OR, 0.3)
    for k, x in enumerate((30, 82, 128)):
        s += _arbol(x, 338 + k * 4, 44 - k * 6, PA3)
    s += poly([(250, 318), (296, 318), (560, 512), (40, 512)], CR3) + poly([(262, 318), (270, 318), (190, 512), (150, 512)], OC_HONDO) + poly([(276, 318), (284, 318), (440, 512), (400, 512)], OC_HONDO)
    for k in range(7):
        t = (k / 7) ** 1.7
        y = 326 + t * 190
        s += rect(258 - t * 190, y, 30 + t * 420, 3 + t * 12, OC2)
    # el tren, en diagonal: los coches se achican hacia el fondo
    s += poly([(330, 176), (560, 262), (560, 340), (330, 330)], CR2) + poly([(330, 266), (560, 302), (560, 312), (330, 290)], OR2)
    for k in range(6):
        x0, x1 = 346 + k * 36, 372 + k * 36
        s += poly([(x0, 206 + (x0 - 330) * 0.33), (x1, 206 + (x1 - 330) * 0.33), (x1, 256 + (x1 - 330) * 0.14), (x0, 256 + (x0 - 330) * 0.14)], OC2)
    s += _frente(290, 158, 214, 244, franja=OR)
    for x, a in ((604, 230), (40, 210)):
        s += rect(x - 6, 460 - a * 1.6, 12, a * 1.6, OC) + linea(x, 468 - a * 1.6, x + (-150 if x > 300 else 150), 468 - a * 1.6, OC, 7) + linea(x, 510 - a * 1.6, x + (-80 if x > 300 else 80), 468 - a * 1.6, OC, 5)
    return _cierre(s)


def modo_buses():
    """El corredor: un bus articulado por su pista propia y la gente en el paradero."""
    s = _dia(27, 262, (540, 96)) + ciudad(0, 640, 336, 44, PA, (60, 170), OR, 0.3) + rect(0, 334, W, 178, OC2)
    s += rect(0, 374, W, 138, mezcla(OC, RO, 0.42)) + rect(0, 370, W, 7, CR)
    for x in range(-20, 640, 110):
        s += rect(x, 474, 64, 9, CR2)
    s += rect(330, 128, 300, 16, OR) + rect(330, 144, 300, 7, OR2)
    for x in (350, 470, 604):
        s += rect(x, 150, 9, 200, CR3)
    s += rect(362, 176, 100, 150, CR, op=0.12) + rect(482, 176, 116, 150, CR, op=0.12)
    s += persona(400, 336, 0.95, OC_HONDO) + persona(530, 336, 1.0, OC_HONDO)
    b = ""
    for x, w, fr in ((38, 244, -1), (306, 236, 0)):
        b += camino("M%s 432 L%s 258 Q%s 226 %s 226 L%s 226 L%s 432 Z" % (f(x), f(x + (14 if fr else 0)), f(x + (18 if fr else 0)), f(x + (50 if fr else 12)), f(x + w), f(x + w)), CR)
        b += rect(x + (6 if fr else 0), 366, w - (6 if fr else 0), 26, OR)
        for k in range(3):
            b += rect(x + (70 if fr else 14) + k * (58 if fr else 72), 250, 48 if fr else 60, 76, OC2, 6)
        b += circ(x + w * 0.3, 434, 29, OC_HONDO) + circ(x + w * 0.3, 434, 12, CR3) + circ(x + w * 0.76, 434, 29, OC_HONDO) + circ(x + w * 0.76, 434, 12, CR3)
    b += rect(280, 238, 28, 190, PA2) + "".join(rect(283 + k * 8, 238, 3, 190, OC) for k in range(3))
    b += poly([(56, 250), (98, 250), (98, 346), (50, 346)], OC2) + circ(56, 408, 9, OR3) + rect(100, 234, 120, 12, OR, 4)
    return _cierre(s + b)


def ritmo_normal():
    """Una faena de día: una grúa, un pilar y dos personas mirando el plano."""
    s = _dia(31, 330, (150, 120)) + rect(0, 404, W, 108, mezcla(PA, OR2, 0.35))
    s += _grua(430, 410, 290, -250) + rect(100, 300, 46, 110, CR2) + rect(74, 284, 98, 22, CR) + rect(250, 330, 46, 80, CR2) + rect(224, 314, 98, 22, CR)
    s += persona(220, 512, 1.5, OC_HONDO) + persona(330, 514, 1.6, OC_HONDO) + camino("M194 400 a26 24 0 0 1 52 0 Z", OR) + camino("M303 392 a27 25 0 0 1 54 0 Z", OR)
    return _cierre(s + poly([(236, 456), (322, 440), (342, 486), (250, 500)], CR) + linea(258, 474, 318, 462, PA3, 5))


def ritmo_rapido():
    """La misma faena de noche, con focos y dos turnos: tres grúas a la vez."""
    s = cielo(W, H, OC_HONDO, OC2) + estrellas(26, 0, 0, W, 180, 9) + circ(556, 74, 26, CR2) + ciudad(0, 640, 404, 51, OC, (60, 150), OR, 0.35) + rect(0, 400, W, 112, OC_HONDO)
    s += _grua(120, 410, 230, 160, OR2) + _grua(330, 410, 320, 190) + _grua(560, 410, 250, -150, OR2)
    for x, sg in ((40, 1), (600, -1)):
        s += rect(x - 4, 250, 8, 170, CR3) + rect(x - 24, 232, 48, 24, CR, 4) + poly([(x - 20, 254), (x + 20, 254), (x + sg * 330, 470), (x + sg * 90, 470)], OR3, 0.24)
    s += rect(210, 340, 50, 70, CR2) + rect(184, 324, 102, 20, CR) + rect(410, 340, 50, 70, CR2) + rect(384, 324, 102, 20, CR)
    for x, e in ((90, 1.25), (190, 1.35), (330, 1.45), (460, 1.3), (560, 1.35)):
        s += persona(x, 514, e, OC2) + camino("M%s %s a%s %s 0 0 1 %s 0 Z" % (f(x - 18 * e), f(514 - 76 * e), f(18 * e), f(17 * e), f(36 * e)), OR)
    return _cierre(s)


def alcalde_promesa():
    """Un barrio reunido en la plaza y alguien que muestra dónde quiere la estación."""
    s = _dia(41, 280, (110, 100)) + ciudad(0, 640, 330, 61, PA, (50, 130), OR, 0.35) + rect(0, 326, W, 186, mezcla(PA, OR2, 0.28))
    s += _arbol(52, 356, 60, PA3) + _arbol(600, 356, 60, PA3) + rect(196, 110, 250, 172, CR, 10) + rect(196, 110, 250, 14, CR3, 6) + rect(312, 282, 16, 90, OC)
    s += camino("M222 246 C270 230 280 172 330 176 S400 150 424 146", "none", RO, 11) + "".join(circ(x, y, 10, OC) + circ(x, y, 5, CR) for x, y in ((224, 245), (300, 184), (424, 146))) + circ(362, 170, 22, OR, 0.5) + circ(362, 170, 12, OR)
    s += persona(500, 452, 1.7, OC_HONDO) + linea(452, 380, 378, 196, OC_HONDO, 20) + poly([(484, 360), (516, 360), (500, 440)], OR)
    for x, e in ((70, 1.5), (180, 1.35), (290, 1.5), (396, 1.3)):
        s += persona(x, 520, e, OC)
    return _cierre(s)


def combina_normal():
    """Dos andenes a distinta altura unidos por escaleras: cambiar de línea."""
    s = rect(0, 0, W, H, OC2) + rect(0, 0, W, 34, OC_HONDO)
    for x in range(20, 640, 120):
        s += rect(x, 34, 70, 9, OR3, 4) + poly([(x, 43), (x + 70, 43), (x + 104, 190), (x - 34, 190)], OR, 0.07)
    s += rect(0, 196, 330, 26, CR2) + rect(0, 196, 330, 7, OR) + rect(310, 440, 330, 72, CR2) + rect(310, 440, 330, 7, OR)
    s += _coche(-70, 82, 330, 104, franja=RO, frente=1) + _coche(400, 326, 330, 104, frente=-1)
    s += poly([(270, 206), (336, 206), (474, 440), (408, 440)], CR3)
    for k in range(10):
        s += poly([(270 + k * 13.8, 206 + k * 23.4), (336 + k * 13.8, 206 + k * 23.4), (336 + k * 13.8, 216 + k * 23.4), (270 + k * 13.8, 216 + k * 23.4)], OC)
    s += linea(262, 160, 402, 398, OR, 9) + linea(344, 160, 484, 398, OR, 9)
    s += persona(320, 268, 0.95, OC_HONDO) + persona(368, 352, 1.0, OC_HONDO) + persona(424, 444, 1.05, OC_HONDO)
    return _cierre(s + rect(0, 222, 250, 290, OC_HONDO) + circ(120, 366, 66, RO) + circ(120, 366, 40, CR) + circ(178, 420, 52, OR) + circ(178, 420, 30, CR))


def andenes_largos():
    """Un andén que se pierde al fondo: largo para crecer o corto para gastar menos."""
    s = rect(0, 0, W, H, OC2) + poly([(0, 0), (640, 0), (386, 190), (292, 190)], OC_HONDO)
    for k in range(6):
        t = 1 - (k / 6) ** 0.8
        s += rect(338 - 170 * t, 186 - 180 * t, 340 * t, 5 + 9 * t, OR3, 4, 0.9)
    s += poly([(292, 190), (386, 190), (386, 268), (292, 268)], OR, 0.35) + poly([(386, 268), (330, 268), (120, 512), (640, 512), (640, 420)], CR2)
    s += poly([(330, 268), (340, 268), (170, 512), (120, 512)], OR) + poly([(292, 268), (330, 268), (120, 512), (0, 512), (0, 470)], OC_HONDO)
    s += poly([(0, 60), (292, 204), (292, 262), (0, 440)], CR) + poly([(0, 330), (292, 240), (292, 247), (0, 368)], OR)
    for k in range(6):
        a, b = 1 - (k / 6) ** 0.72, 1 - ((k + 0.72) / 6) ** 0.72
        xa, xb = 292 * (1 - a), 292 * (1 - b)
        ya, yb = lambda t: 212 - 100 * t, lambda t: 236 + 62 * t
        s += poly([(xa, ya(a)), (xb, ya(b)), (xb, yb(b)), (xa, yb(a))], OC2)
    for x, y, e in ((392, 306, 0.5), (442, 350, 0.8), (410, 410, 1.15), (530, 470, 1.7)):
        s += persona(x, y, e, OC_HONDO)
    return _cierre(s)


def _barrio():
    """La cuadra de casas por donde quiere pasar la línea."""
    s = _dia(36, 262, (500, 92)) + rect(0, 300, W, 212, mezcla(PA, OR2, 0.25))
    return s + _casa(26, 330, 118, 88, PA3, OC2) + _casa(180, 322, 108, 82, CR3, PA) + _casa(346, 326, 112, 86, PA3, OC2) + _casa(504, 322, 112, 84, CR3, PA)


def _trazo(d, color=OR):
    return camino(d, "none", OC_HONDO, 32, 0.35) + camino(d, "none", color, 20) + camino(d, "none", CR, 5, extra='stroke-dasharray="20 16"')


def casas_ley():
    """Pagar lo justo que manda la ley: los vecinos, con carteles, frente a sus casas."""
    s = _barrio() + rect(0, 392, W, 120, PA)
    for x, y, e, c in ((90, 520, 1.55, CR), (220, 526, 1.75, OR), (352, 520, 1.6, CR), (474, 528, 1.8, RO), (584, 520, 1.5, CR)):
        s += linea(x + 24 * e, y - 40 * e, x + 24 * e, y - 128 * e, CR3, 8) + g(x + 24 * e, y - 128 * e, rect(-38, -28, 76, 54, c, 5) + rect(-26, -14, 52, 7, OC, 3) + rect(-26, 1, 36, 7, OC, 3), (x % 7) - 3)
        s += persona(x, y, e, OC_HONDO)
    return _cierre(s)


def casas_justo():
    """Una casa nueva en el mismo barrio y la llave en la mano."""
    s = _dia(36, 262, (520, 92)) + rect(0, 300, W, 212, mezcla(PA, PA3, 0.35)) + _casa(18, 322, 100, 76, PA3, OC2) + _casa(520, 322, 104, 78, PA3, OC2)
    s += _arbol(150, 372, 62, mezcla(PA3, OR, 0.14)) + _arbol(498, 372, 62, mezcla(PA3, OR, 0.14)) + _casa(206, 404, 228, 170, CR, RO, OR3)
    s += persona(120, 516, 1.5, OC_HONDO) + persona(182, 520, 1.1, OC_HONDO)
    k = circ(0, 0, 42, OR) + circ(0, 0, 20, OC2) + rect(34, -10, 128, 20, OR, 4) + rect(118, 4, 16, 32, OR, 3) + rect(144, 4, 16, 24, OR, 3)
    return _cierre(s + g(408, 452, circ(0, 0, 50, OC_HONDO, 0.4) + k, -14))


def casas_rodear():
    """La línea se desvía por la calle de al lado y las casas quedan en pie."""
    s = _barrio() + _casa(196, 432, 128, 96, CR3, PA, OR3) + _casa(350, 432, 128, 96, CR, RO, OR3)
    return _cierre(s + _trazo("M-20 360 C70 360 110 372 134 430 S230 486 330 486 S500 480 530 420 S590 356 670 356"))


def alcalde_no():
    """El tren pasa de largo y los vecinos lo miran desde la reja."""
    s = _dia(41, 250, (540, 88)) + ciudad(0, 640, 300, 61, PA, (50, 120), OR, 0.35) + rect(0, 296, W, 216, mezcla(PA, OR2, 0.25)) + rect(0, 336, W, 10, CR3)
    s += _coche(-120, 190, 330, 128) + _coche(218, 190, 330, 128, frente=1)
    for y, a, b in ((206, 566, 632), (246, 580, 640), (290, 570, 624)):
        s += linea(a, y, b, y, CR, 6)
    for x in range(8, 640, 48):
        s += rect(x, 392, 9, 120, CR3)
    s += rect(0, 408, W, 9, CR3) + rect(0, 470, W, 9, CR3)
    for x, e in ((110, 1.7), (226, 1.5), (356, 1.75), (500, 1.6)):
        s += persona(x, 526, e, OC_HONDO)
    return _cierre(s)


def alcalde_si():
    """La estación nueva en la plaza del barrio, con la gente entrando."""
    s = _dia(41, 280, (110, 100)) + ciudad(0, 640, 330, 61, PA, (50, 130), OR, 0.35) + rect(0, 326, W, 186, mezcla(PA, OR2, 0.28))
    s += _arbol(48, 366, 66, PA3) + _arbol(596, 366, 66, PA3) + rect(150, 188, 340, 30, OR, 6) + rect(150, 212, 340, 8, OR2)
    s += rect(166, 220, 308, 204, CR, op=0.16) + poly([(214, 236), (426, 236), (456, 424), (184, 424)], OC_HONDO) + rect(162, 220, 14, 204, CR2) + rect(464, 220, 14, 204, CR2)
    for k in range(6):
        s += rect(212 - k * 5, 262 + k * 28, 216 + k * 10, 9, CR3, op=0.9)
    s += rect(536, 150, 11, 280, OC) + circ(541, 138, 46, RO) + circ(541, 138, 30, CR) + circ(541, 138, 14, RO)
    for x, y, e in ((290, 400, 1.0), (356, 430, 1.15), (118, 516, 1.5), (438, 520, 1.6)):
        s += persona(x, y, e, OC_HONDO)
    return _cierre(s)


def combina_directa():
    """Un tren a cada lado del mismo andén: se cruza caminando."""
    s = rect(0, 0, W, H, OC2) + poly([(0, 0), (640, 0), (400, 176), (240, 176)], OC_HONDO)
    for k in range(5):
        t = 1 - (k / 5) ** 0.8
        s += rect(320 - 90 * t, 172 - 166 * t, 180 * t, 5 + 9 * t, OR3, 4, 0.9)
    s += poly([(256, 236), (384, 236), (600, 512), (40, 512)], CR2) + poly([(256, 236), (266, 236), (84, 512), (40, 512)], OR) + poly([(374, 236), (384, 236), (600, 512), (556, 512)], OR)
    for sg, col in ((-1, RO), (1, OR)):
        x = lambda v: 320 + sg * v
        s += poly([(x(320), 60), (x(74), 176), (x(74), 240), (x(320), 476)], CR) + poly([(x(320), 356), (x(74), 222), (x(74), 230), (x(320), 400)], col)
        for k in range(4):
            a, b = 1 - (k / 4) ** 0.72, 1 - ((k + 0.7) / 4) ** 0.72
            q = lambda t: x(74 + 246 * t)
            s += poly([(q(a), 190 - 84 * a), (q(b), 190 - 84 * b), (q(b), 214 + 96 * b), (q(a), 214 + 96 * a)], OC)
    for px, y, e in ((300, 300, 0.7), (352, 352, 1.0), (262, 416, 1.3), (398, 486, 1.75)):
        s += persona(px, y, e, OC_HONDO)
    return _cierre(s)


def combina_calle():
    """Salir de una boca, cruzar la calle y entrar por otra."""
    s = _dia(14, 236, (520, 84)) + ciudad(0, 640, 300, 33, PA2, (70, 170), OR, 0.3) + rect(0, 296, W, 216, PA) + poly([(200, 296), (440, 296), (640, 512), (0, 512)], OC2)
    for k in range(5):
        t = k / 5
        s += rect(150 - 86 * t + 0, 372 + k * 26, 340 + 172 * t, 13, CR, 2, 0.85)
    for x, col in ((92, RO), (548, OR)):
        s += rect(x - 74, 244, 148, 18, OC) + rect(x - 66, 262, 132, 116, OC_HONDO) + "".join(rect(x - 58 + k * 3, 296 + k * 20, 116 - k * 6, 7, CR3) for k in range(4))
        s += rect(x - 74, 262, 9, 122, CR3) + rect(x + 65, 262, 9, 122, CR3) + circ(x, 204, 38, col) + circ(x, 204, 23, CR)
    for x, y, e in ((206, 452, 1.2), (318, 478, 1.45), (430, 446, 1.2)):
        s += persona(x, y, e, OC_HONDO)
    return _cierre(s + camino("M150 400 Q320 300 490 400", "none", OR3, 8, 0.9, 'stroke-dasharray="16 16"'))


def _taller(noche=OC2):
    s = cielo(W, H, OC_HONDO, noche) + rect(0, 392, W, 120, PA)
    for k in range(5):
        x = 60 + k * 130
        s += poly([(x - 44, 0), (x + 44, 0), (x + 120, 392), (x - 120, 392)], OR3, 0.05) + rect(x - 36, 30, 72, 9, OR3, 4)
    return s + rect(0, 44, W, 14, PA2) + rect(0, 400, W, 9, OR2)


def _rieles(cx, ancho):
    return poly([(cx - ancho * 0.36, 392), (cx - ancho * 0.28, 392), (cx - ancho * 0.52, 512), (cx - ancho * 0.7, 512)], CR3) + poly([(cx + ancho * 0.36, 392), (cx + ancho * 0.28, 392), (cx + ancho * 0.52, 512), (cx + ancho * 0.7, 512)], CR3)


def trenes_nuevos():
    """Un tren recién salido de fábrica, brillante, con su lazo de estreno."""
    s = _taller() + _rieles(320, 280) + circ(320, 240, 220, OR, 0.1) + _frente(320, 92, 262, 308)
    s += "".join(linea(320 + a, 84 - b, 320 + a * 1.25, 56 - b, OR3, 8) for a, b in ((-140, -14), (-76, 8), (0, 16), (76, 8), (140, -14)))
    lazo = poly([(0, 0), (-60, -32), (-60, 32)], RO) + poly([(0, 0), (60, -32), (60, 32)], RO) + circ(0, 0, 16, OR)
    return _cierre(s + g(320, 306, rect(-131, -9, 262, 18, RO) + lazo))


def trenes_usados():
    """Un tren que ya rodó años en otra ciudad: opaco, parchado y con un foco apagado."""
    s = _taller(PA) + _rieles(320, 280) + _frente(320, 104, 256, 296, CR3, OR2, OC)
    for x, y, w, h, a in ((206, 214, 40, 18, 0), (392, 262, 44, 22, 6), (236, 318, 60, 14, -4), (356, 340, 36, 24, 0), (398, 148, 30, 16, 10)):
        s += g(x, y, rect(0, 0, w, h, mezcla(RO, OC, 0.35), 5), a)
    s += circ(404, 356, 28, OC_HONDO)
    s += persona(108, 516, 1.9, OC_HONDO) + g(158, 420, rect(-8, -8, 74, 15, CR3, 5) + circ(72, 0, 18, CR3) + circ(78, 0, 9, PA), -28)
    return _cierre(s)


def trenes_autonomos():
    """El tren llega sin nadie en la cabina, guiado por señales."""
    s = rect(0, 0, W, H, OC_HONDO) + circ(320, 262, 250, OC2) + circ(320, 262, 226, OC) + rect(0, 420, W, 92, PA) + _rieles(320, 260)
    s += _frente(320, 128, 246, 284, CR, PA3) + rect(232, 170, 176, 108, OC2, 18)
    for r in (22, 42, 62):
        s += camino("M%s %s A%s %s 0 0 1 %s %s" % (f(320 - r * 0.8), f(250 - r * 0.6), f(r), f(r), f(320 + r * 0.8), f(250 - r * 0.6)), "none", OR, 9)
    s += circ(320, 256, 11, OR)
    for x in (48, 592):
        s += rect(x - 9, 180, 18, 250, CR3) + rect(x - 28, 96, 56, 112, OC2, 14) + circ(x, 126, 18, PA) + circ(x, 176, 18, PA3) + circ(x, 176, 34, PA3, 0.3)
    return _cierre(s)


def _bus(cx, y, w, h, base=CR, franja=OR, vidrio=OC2):
    """Un bus de frente: vidrio hasta abajo, espejos y ruedas."""
    s = "".join(rect(cx + sg * w * 0.33 - w * 0.09, y + h * 0.9, w * 0.18, h * 0.16, OC_HONDO, 8) + linea(cx + sg * w * 0.47, y + h * 0.2, cx + sg * w * 0.62, y + h * 0.26, OC, 7) + rect(cx + sg * w * 0.62 - 12, y + h * 0.22, 24, 54, OC, 7) for sg in (-1, 1))
    s += rect(cx - w / 2, y, w, h, base, w * 0.09) + rect(cx - w * 0.44, y + h * 0.17, w * 0.88, h * 0.46, vidrio, w * 0.05) + rect(cx - w * 0.3, y + h * 0.045, w * 0.6, h * 0.085, OR, 5)
    s += poly([(cx - w * 0.34, y + h * 0.61), (cx - w * 0.14, y + h * 0.19), (cx + w * 0.02, y + h * 0.19), (cx - w * 0.18, y + h * 0.61)], PA3, 0.7) + rect(cx - w / 2, y + h * 0.68, w, h * 0.1, franja)
    return s + "".join(circ(cx + sg * w * 0.36, y + h * 0.86, w * 0.075, OR, 0.35) + circ(cx + sg * w * 0.36, y + h * 0.86, w * 0.05, OR3) for sg in (-1, 1))


def buses_nuevos():
    """Un bus recién salido de fábrica, con su lazo."""
    s = _taller() + circ(320, 240, 220, OR, 0.1) + _bus(320, 96, 280, 310)
    s += "".join(linea(320 + a, 86 - b, 320 + a * 1.25, 58 - b, OR3, 8) for a, b in ((-140, -10), (-76, 4), (0, 10), (76, 4), (140, -10)))
    return _cierre(s + g(320, 336, poly([(0, 0), (-54, -29), (-54, 29)], RO) + poly([(0, 0), (54, -29), (54, 29)], RO) + circ(0, 0, 15, OR)))


def buses_usados():
    """Un bus con años de calle en otra ciudad, en el taller."""
    s = _taller(PA) + _bus(320, 104, 272, 300, CR3, OR2, OC)
    for x, y, w, h, a in ((196, 318, 56, 16, -4), (404, 128, 40, 18, 8), (380, 372, 34, 18, 0), (188, 150, 18, 44, 0)):
        s += g(x, y, rect(0, 0, w, h, mezcla(RO, OC, 0.35), 5), a)
    return _cierre(s + circ(418, 362, 24, OC_HONDO) + persona(108, 516, 1.9, OC_HONDO) + g(158, 420, rect(-8, -8, 74, 15, CR3, 5) + circ(72, 0, 18, CR3) + circ(78, 0, 9, PA), -28))


def andenes_cortos():
    """Un andén corto: el tren cabe justo y el muro empieza al lado."""
    s = rect(0, 0, W, H, OC2) + rect(0, 0, W, 60, OC_HONDO) + rect(110, 60, 420, 330, mezcla(OC2, PA3, 0.25))
    for x in (170, 290, 410):
        s += rect(x - 6, 74, 74, 10, OR3, 4) + poly([(x - 6, 84), (x + 68, 84), (x + 110, 390), (x - 48, 390)], OR, 0.08)
    s += _coche(122, 206, 196, 128, frente=-1) + _coche(322, 206, 196, 128, frente=1) + rect(110, 384, 420, 128, CR2) + rect(110, 384, 420, 10, OR)
    for x in (0, 530):
        s += rect(x, 0, 110, H, mezcla(OC, OR2, 0.2)) + "".join(circ(x + 14 + (k * 37) % 84, 40 + k * 62, 10 + k % 3 * 3, mezcla(OC, OR2, 0.4)) for k in range(8))
    s += linea(110, 0, 110, 512, CR3, 8) + linea(530, 0, 530, 512, CR3, 8)
    for x, e in ((170, 1.4), (262, 1.5), (356, 1.45), (452, 1.5)):
        s += persona(x, 520, e, OC_HONDO)
    return _cierre(s)


def pago_caja():
    """La caja fuerte del Estado, abierta, con las monedas saliendo."""
    s = cielo(W, H, OC, PA) + rect(0, 400, W, 112, mezcla(OR2, OC, 0.45)) + rect(0, 400, W, 9, OR2) + rect(150, 76, 340, 336, PA3, 22) + rect(180, 106, 280, 276, OC_HONDO, 12)
    s += circ(320, 244, 100, CR3) + circ(320, 244, 76, PA) + "".join(g(320, 244, rect(-8, -118, 16, 54, OR, 6), k * 60) for k in range(6)) + circ(320, 244, 30, OR) + circ(320, 244, 12, OC)
    for x, n in ((96, 5), (520, 6), (580, 3)):
        for k in range(n):
            s += elip(x, 448 - k * 19, 56, 16, OR2) + elip(x, 442 - k * 19, 56, 16, OR)
    return _cierre(s)


def pago_concesion():
    """Un contrato a treinta años y la firma que lo cierra."""
    s = cielo(W, H, OC, PA) + rect(0, 380, W, 132, mezcla(OR2, OC, 0.45)) + rect(0, 380, W, 9, OR2)
    s += g(270, 262, rect(-140, -186, 280, 372, OC_HONDO, 10, 0.35), -3) + g(262, 252, rect(-140, -186, 280, 372, CR, 10) + "".join(rect(-106, -146 + k * 38, 212 if k % 3 else 150, 14, CR3, 5) for k in range(5))
        + camino("M-98 116 C-68 72 -50 146 -20 106 S40 80 62 116", "none", OC, 10) + rect(-106, 138, 212, 5, PA3), -5)
    s += g(410, 330, poly([(-13, -186), (13, -186), (13, 12), (0, 50), (-13, 12)], OC_HONDO) + rect(-13, -160, 26, 22, OR), 40)
    return _cierre(s + "".join(elip(560, 440 - k * 19, 52, 15, OR2) + elip(560, 434 - k * 19, 52, 15, OR) for k in range(3)))


PIEZAS = {fn.__name__: fn for fn in (modo_metro, modo_viaducto, modo_tranvia, modo_tren, modo_buses, ritmo_normal, ritmo_rapido, casas_ley, casas_justo,
                                    casas_rodear, alcalde_no, alcalde_si, alcalde_promesa, combina_normal, combina_directa, combina_calle, trenes_nuevos,
                                    trenes_usados, trenes_autonomos, buses_nuevos, buses_usados, andenes_largos, andenes_cortos, pago_caja, pago_concesion)}
