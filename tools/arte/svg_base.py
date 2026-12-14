"""Piezas comunes de las ilustraciones vectoriales hechas por Claude (paleta, mezclas y primitivas SVG).

Paleta congelada (CLAUDE.md §5): océano, panel, oro, rojo (un solo acento), crema; celeste solo para tecnología.
Los tonos intermedios son siempre mezclas de dos colores de la paleta (`mezcla`), nunca colores nuevos.
"""
import math
import random

OC = "#0B2236"  # océano: fondo
PA = "#16405F"  # panel: planos secundarios
OR = "#F2C14E"  # oro: acento principal
RO = "#C23B2E"  # rojo: un solo detalle
CR = "#FBF7EC"  # crema: luces y siluetas
CE = "#5BC0EB"  # celeste: solo tecnología


def _rgb(h):
    h = h.lstrip("#")
    return tuple(int(h[i:i + 2], 16) for i in (0, 2, 4))


def mezcla(a, b, t):
    """Color entre `a` (t=0) y `b` (t=1), ambos de la paleta."""
    ra, rb = _rgb(a), _rgb(b)
    return "#%02X%02X%02X" % tuple(round(x + (y - x) * t) for x, y in zip(ra, rb))


# Tonos derivados (todos mezclas de la paleta)
OC_HONDO = mezcla(OC, "#000000", 0.25)  # solo para sombras bajo el océano (mezcla con negro = océano más oscuro)
OC2 = mezcla(OC, PA, 0.45)
PA2 = mezcla(PA, CR, 0.12)
PA3 = mezcla(PA, CR, 0.25)
OR2 = mezcla(OR, OC, 0.28)  # oro en sombra
OR3 = mezcla(OR, CR, 0.45)  # oro claro
CR2 = mezcla(CR, PA, 0.22)  # crema en sombra
CR3 = mezcla(CR, PA, 0.45)


def f(x):
    """Número corto para el SVG."""
    return ("%.1f" % x).rstrip("0").rstrip(".")


def pts(lista):
    return " ".join("%s,%s" % (f(x), f(y)) for x, y in lista)


def rect(x, y, w, h, color, rx=0, op=1.0, extra=""):
    o = "" if op >= 1 else ' opacity="%s"' % f(op)
    r = "" if rx == 0 else ' rx="%s"' % f(rx)
    return '<rect x="%s" y="%s" width="%s" height="%s"%s fill="%s"%s %s/>' % (f(x), f(y), f(w), f(h), r, color, o, extra)


def poly(lista, color, op=1.0):
    o = "" if op >= 1 else ' opacity="%s"' % f(op)
    return '<polygon points="%s" fill="%s"%s/>' % (pts(lista), color, o)


def circ(cx, cy, r, color, op=1.0):
    o = "" if op >= 1 else ' opacity="%s"' % f(op)
    return '<circle cx="%s" cy="%s" r="%s" fill="%s"%s/>' % (f(cx), f(cy), f(r), color, o)


def elip(cx, cy, rx, ry, color, op=1.0):
    o = "" if op >= 1 else ' opacity="%s"' % f(op)
    return '<ellipse cx="%s" cy="%s" rx="%s" ry="%s" fill="%s"%s/>' % (f(cx), f(cy), f(rx), f(ry), color, o)


def linea(x1, y1, x2, y2, color, w=2, op=1.0, dash="", cap="round"):
    o = "" if op >= 1 else ' opacity="%s"' % f(op)
    d = "" if dash == "" else ' stroke-dasharray="%s"' % dash
    return '<line x1="%s" y1="%s" x2="%s" y2="%s" stroke="%s" stroke-width="%s" stroke-linecap="%s"%s%s/>' % (
        f(x1), f(y1), f(x2), f(y2), color, f(w), cap, o, d)


def camino(d, color="none", trazo="", w=0, op=1.0, extra=""):
    o = "" if op >= 1 else ' opacity="%s"' % f(op)
    t = "" if trazo == "" else ' stroke="%s" stroke-width="%s" stroke-linecap="round" stroke-linejoin="round"' % (trazo, f(w))
    return '<path d="%s" fill="%s"%s%s %s/>' % (d, color, t, o, extra)


def halo(cx, cy, r, color=PA, pasos=4, op=0.22):
    """Resplandor plano por anillos concéntricos (sin degradado)."""
    return "".join(circ(cx, cy, r * (1 - i / (pasos + 1)), color, op) for i in range(pasos))


def estrellas(n, x0, y0, x1, y1, semilla, color=CR, rmax=2.6):
    rnd = random.Random(semilla)
    s = []
    for _ in range(n):
        s.append(circ(rnd.uniform(x0, x1), rnd.uniform(y0, y1), rnd.uniform(0.8, rmax), color, rnd.uniform(0.25, 0.75)))
    return "".join(s)


def estrella5(cx, cy, r, color, giro=-90.0):
    p = []
    for k in range(10):
        a = math.radians(giro + 36 * k)
        rr = r if k % 2 == 0 else r * 0.42
        p.append((cx + rr * math.cos(a), cy + rr * math.sin(a)))
    return poly(p, color)


def cielo(ancho, alto, tope=OC, medio=OC2):
    """Cielo de dos tonos: un degradado lineal simple (dos paradas), como el de las cartas."""
    return (
        '<defs><linearGradient id="cielo" x1="0" y1="0" x2="0" y2="1">'
        '<stop offset="0" stop-color="%s"/><stop offset="1" stop-color="%s"/></linearGradient></defs>'
        '<rect width="%d" height="%d" fill="url(#cielo)"/>' % (tope, medio, ancho, alto)
    )


def fundido_inferior(ancho, alto, desde, hasta, color=OC):
    """Mitad baja casi lisa: el arte se funde a océano entre `desde` y `hasta` y queda liso abajo (ahí va el texto)."""
    return (
        '<defs><linearGradient id="fundido" x1="0" y1="0" x2="0" y2="1">'
        '<stop offset="0" stop-color="%s" stop-opacity="0"/><stop offset="1" stop-color="%s" stop-opacity="1"/>'
        '</linearGradient></defs>'
        '<rect x="0" y="%s" width="%d" height="%s" fill="url(#fundido)"/>'
        '<rect x="0" y="%s" width="%d" height="%s" fill="%s"/>' % (
            color, color, f(desde), ancho, f(hasta - desde), f(hasta), ancho, f(alto - hasta + 1), color)
    )


def svg(ancho, alto, cuerpo):
    return ('<svg xmlns="http://www.w3.org/2000/svg" width="%d" height="%d" viewBox="0 0 %d %d">%s</svg>' %
            (ancho, alto, ancho, alto, cuerpo))


def siluetas(n, x0, x1, y_base, escala, color, semilla, op=1.0, altura_var=0.12):
    """Fila de personas anónimas de espaldas (cabeza + hombros), sin rostro."""
    rnd = random.Random(semilla)
    s = []
    paso = (x1 - x0) / max(n - 1, 1)
    for i in range(n):
        x = x0 + i * paso + rnd.uniform(-paso * 0.25, paso * 0.25)
        e = escala * rnd.uniform(1 - altura_var, 1 + altura_var)
        y = y_base + rnd.uniform(-6, 6) * escala
        s.append(persona(x, y, e, color, op))
    return "".join(s)


def persona(x, y, e, color, op=1.0):
    """Busto de espaldas: hombros redondeados y cabeza. (x, y) = centro de la base de los hombros."""
    hombro = camino("M%s %s C%s %s %s %s %s %s L%s %s C%s %s %s %s %s %s Z" % (
        f(x - 34 * e), f(y), f(x - 34 * e), f(y - 40 * e), f(x - 22 * e), f(y - 52 * e), f(x), f(y - 54 * e),
        f(x), f(y - 54 * e), f(x + 22 * e), f(y - 52 * e), f(x + 34 * e), f(y - 40 * e), f(x + 34 * e), f(y)), color, op=op)
    cabeza = elip(x, y - 72 * e, 15 * e, 18 * e, color, op)
    cuello = rect(x - 7 * e, y - 62 * e, 14 * e, 12 * e, color, op=op)
    return hombro + cuello + cabeza


def arco_puntos(cx, cy, rx, ry, a0, a1, n):
    """Puntos sobre una elipse entre los ángulos a0 y a1 (grados; y crece hacia abajo)."""
    p = []
    for i in range(n):
        a = math.radians(a0 + (a1 - a0) * i / max(n - 1, 1))
        p.append((cx + rx * math.cos(a), cy + ry * math.sin(a), a))
    return p
