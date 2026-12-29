"""Cartas de consejo al trazar una línea propia: quitar, correr o sumar una estación, y ampliar la línea. Mismo estilo que cartas_lineas.py."""
from cartas_lineas import W, H, _cierre, _dia, _arbol, _casa
from svg_base import CR, CR3, OC, OC_HONDO, OR, OR2, OR3, PA, PA2, PA3, RO, camino, circ, ciudad, linea, mezcla, persona, poly, rect


def _plano(d):
    """Un plano de la ciudad con un tramo de la línea: el fondo de las cartas de consejo."""
    s = rect(0, 0, W, H, PA) + "".join(poly([(x, 0), (x + 16, 0), (x - 74, 512), (x - 96, 512)], PA2, 0.8) for x in range(60, 800, 118))
    s += "".join(rect(0, y, W, 13, PA2, op=0.8) for y in (70, 196, 330, 452)) + _arbol(560, 470, 60, PA3) + _arbol(76, 170, 54, PA3)
    return s + camino(d, "none", OC_HONDO, 50, 0.4) + camino(d, "none", OR, 34)


def _parada(x, y, r=34, col=OC):
    return circ(x, y, r, col) + circ(x, y, r * 0.62, CR)


def con_quitar():
    """Una estación que sobra, tachada."""
    s = _plano("M-20 300 C160 280 420 280 660 230") + _parada(96, 290) + _parada(556, 248) + _parada(322, 276, 46, RO)
    return _cierre(s + "".join(linea(322 - 64, 276 - 64 * k, 322 + 64, 276 + 64 * k, RO, 22) for k in (-1, 1)))


def con_mover():
    """Una estación que se corre hacia donde vive la gente."""
    s = _plano("M-20 360 C120 350 200 200 330 180 S560 330 660 330") + _parada(70, 340) + _parada(578, 314)
    s += circ(330, 336, 40, CR3, 0.55) + circ(330, 336, 24, PA) + poly([(330, 232), (292, 286), (316, 286), (316, 306), (344, 306), (344, 286), (368, 286)], OR3) + circ(330, 180, 62, OR3, 0.35) + _parada(330, 180, 44)
    return _cierre(s + _casa(190, 116, 70, 52, CR, RO) + _casa(402, 116, 70, 52, CR, RO) + persona(270, 124, 0.9, OC_HONDO) + persona(492, 128, 0.9, OC_HONDO))


def con_combinar():
    """Dos líneas que se cruzan en una sola estación."""
    s = _plano("M-20 360 C160 350 220 256 320 256 S520 190 660 160")
    s += camino("M330 -20 C300 120 340 200 320 256 S260 420 300 540", "none", OC_HONDO, 50, 0.4) + camino("M330 -20 C300 120 340 200 320 256 S260 420 300 540", "none", RO, 34)
    return _cierre(s + circ(320, 256, 108, OR3, 0.3) + circ(320, 256, 78, OC) + circ(320, 256, 56, CR) + _parada(110, 334) + _parada(556, 188) + persona(320, 290, 0.95, OC_HONDO))


def ampliar():
    """Una línea que llega a su última estación y sigue punteada."""
    s = _dia(52, 300, (520, 100)) + rect(0, 352, W, 160, mezcla(PA, OR2, 0.25)) + ciudad(0, 640, 356, 71, PA, (40, 140), OR, 0.3)
    a, b = "M-20 470 C90 440 150 300 300 292", "M300 292 C430 286 470 190 660 150"
    s += camino(a, "none", OC_HONDO, 50, 0.4) + camino(a, "none", OR, 34) + camino(b, "none", CR, 26, 0.95, 'stroke-dasharray="4 44"')
    s += circ(118, 398, 24, OC) + circ(118, 398, 15, CR) + circ(300, 292, 50, OR, 0.3) + circ(300, 292, 34, OC) + circ(300, 292, 22, CR)
    return _cierre(s + circ(508, 196, 30, RO) + circ(508, 196, 19, CR) + rect(498, 193, 20, 6, RO) + rect(505, 186, 6, 20, RO))


PIEZAS = {fn.__name__: fn for fn in (con_quitar, con_mover, con_combinar, ampliar)}
