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


# --- Profundidad y luz (ronda 4, 14-dic-2026): capas de valor, rayos, viñeta y siluetas de fondo ---

def g(x, y, cuerpo, giro=0.0, escala=1.0):
    return '<g transform="translate(%s %s) rotate(%s) scale(%s)">%s</g>' % (f(x), f(y), f(giro), f(escala), cuerpo)


def cordillera(y, amp, semilla, color, picos=8, ancho=1080, fondo=1100, op=1.0, nieve=None):
    """Silueta de cerros dentados entre y-amp e y, cerrada hacia abajo. Con `nieve`, cumbres claras en los picos altos."""
    rnd = random.Random(semilla)
    xs = [ancho * i / picos for i in range(picos + 1)]
    p = [(-20, fondo), (-20, y - rnd.uniform(0.1, 0.4) * amp)]
    cumbres = []
    for i in range(picos):
        x0, x1 = xs[i], xs[i + 1]
        cima = (x0 + rnd.uniform(0.3, 0.7) * (x1 - x0), y - amp * rnd.uniform(0.55, 1.0))
        valle = (x1, y - amp * rnd.uniform(0.05, 0.35))
        p += [cima, valle]
        cumbres.append(cima)
    p += [(ancho + 20, y - amp * 0.2), (ancho + 20, fondo)]
    s = poly(p, color, op)
    if nieve:
        for cx, cy in cumbres:
            if cy < y - amp * 0.75:
                h = amp * 0.16
                s += poly([(cx, cy), (cx + h * 0.9, cy + h), (cx + h * 0.35, cy + h * 0.8), (cx, cy + h * 1.15),
                           (cx - h * 0.4, cy + h * 0.75), (cx - h * 0.85, cy + h)], nieve, op)
    return s


def ciudad(x0, x1, y, semilla, color, alto=(60, 200), ventana=None, prob=0.35, op=1.0):
    """Hilera de edificios rectos (silueta de ciudad) apoyada en y; con `ventana`, algunas ventanas encendidas."""
    rnd = random.Random(semilla)
    s = []
    x = x0
    while x < x1:
        w = rnd.uniform(40, 95)
        h = rnd.uniform(*alto)
        s.append(rect(x, y - h, w - 3, h + 2, color, op=op))
        if rnd.random() < 0.25:
            s.append(rect(x + w * 0.35, y - h - 18, 5, 18, color, op=op))
        if ventana:
            for vy in range(int(y - h + 14), int(y - 10), 22):
                for vx in range(int(x + 8), int(x + w - 14), 16):
                    if rnd.random() < prob:
                        s.append(rect(vx, vy, 7, 10, ventana, op=rnd.uniform(0.35, 0.8) * op))
        x += w
    return "".join(s)


def rayos(cx, cy, angulos, largo, ancho, color=OR, op=0.07):
    """Haces de luz planos (triángulos muy tenues) desde (cx, cy); ángulos en grados (90 = hacia abajo)."""
    s = []
    for a in angulos:
        r = math.radians(a)
        dx, dy = math.cos(r), math.sin(r)
        nx, ny = -dy, dx
        fx, fy = cx + dx * largo, cy + dy * largo
        s.append(poly([(cx, cy), (fx + nx * ancho, fy + ny * ancho), (fx - nx * ancho, fy - ny * ancho)], color, op))
    return "".join(s)


def vineta(ancho, alto, op=0.55, cy=0.38, color=OC_HONDO, ident="vineta"):
    """Bordes más oscuros (degradado radial de dos paradas): concentra la mirada en el sujeto."""
    return ('<defs><radialGradient id="%s" cx="0.5" cy="%s" r="0.75"><stop offset="0.55" stop-color="%s" stop-opacity="0"/>'
            '<stop offset="1" stop-color="%s" stop-opacity="%s"/></radialGradient></defs>'
            '<rect width="%d" height="%d" fill="url(#%s)"/>' % (ident, f(cy), color, color, f(op), ancho, alto, ident))


def nube(cx, cy, r, color, semilla, n=7, op=1.0, achatar=0.55):
    """Nube o humo de bolas solapadas, base plana."""
    rnd = random.Random(semilla)
    s = []
    for i in range(n):
        dx = (i - (n - 1) / 2) * r * 0.55 + rnd.uniform(-0.15, 0.15) * r
        rr = r * rnd.uniform(0.45, 0.8) * (1 - abs(i - (n - 1) / 2) / n)
        s.append(circ(cx + dx, cy - rr * 0.5, rr, color, op))
    s.append(rect(cx - r * n * 0.3, cy - r * 0.1, r * n * 0.6, r * achatar * 0.4, color, rx=r * 0.15, op=op))
    return "".join(s)


def pino(x, y, h, color, op=1.0):
    """Árbol de silueta triangular escalonada; (x, y) = pie del tronco."""
    w = h * 0.36
    p = [(x, y - h)]
    for k in range(1, 4):
        yy = y - h + h * 0.28 * k
        p.append((x + w * (0.45 + 0.18 * k), yy))
        p.append((x + w * (0.2 + 0.12 * k), yy - h * 0.02))
    p += [(x + w * 0.12, y - h * 0.12), (x + w * 0.08, y), (x - w * 0.08, y), (x - w * 0.12, y - h * 0.12)]
    for k in range(3, 0, -1):
        yy = y - h + h * 0.28 * k
        p.append((x - w * (0.2 + 0.12 * k), yy - h * 0.02))
        p.append((x - w * (0.45 + 0.18 * k), yy))
    return poly(p, color, op)
