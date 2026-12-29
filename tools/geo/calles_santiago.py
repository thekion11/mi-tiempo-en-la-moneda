#!/usr/bin/env python3
"""Red de calles de Gran Santiago por donde van las líneas que traza el jugador (sim/red_calles.gd).

Entrada : data/geo/urbano_real.json (OpenStreetMap, ya en el repositorio): las mismas calles que se dibujan en el mapa, sin las más chicas.
Salida  : data/geo/calles_santiago.json: {pos: «x1 y1 x2 y2 …» en 1/10000 del plano, tramos: «a b clase …»}, en texto porque así
          cargar el juego y calcular su huella no se hace más lento.
Método  : las calles dibujadas están simplificadas y no comparten cruces: se cortan donde se cruzan o donde una llega a menos de UNE_M de otra,
          se juntan los extremos a menos de JUNTA_M y queda solo la parte conectada más grande.
          Además marca los cerros: donde elevacion_santiago.bin da más de PENDIENTE de cuesta y no hay calle a LEJOS_M; por ahí nada va en la superficie.
Uso     : python3 tools/geo/calles_santiago.py
"""
import collections
import json
import math
import struct
from pathlib import Path

GEO = Path(__file__).resolve().parents[2] / "data" / "geo"
W, H = 26003.0, 21128.0
CELDA, UNE_M, JUNTA_M, CLASE_MAX = 250.0, 30.0, 22.0, 3
PENDIENTE = 0.12
FINAS, LEJOS_M = 4, 100.0


def celdas(a, b):
    x0, x1 = sorted((a[0], b[0]))
    y0, y1 = sorted((a[1], b[1]))
    for i in range(int((x0 - UNE_M) // CELDA), int((x1 + UNE_M) // CELDA) + 1):
        for j in range(int((y0 - UNE_M) // CELDA), int((y1 + UNE_M) // CELDA) + 1):
            yield i, j


def proyecta(p, a, b):
    dx, dy = b[0] - a[0], b[1] - a[1]
    largo = dx * dx + dy * dy
    t = 0.0 if largo == 0 else max(0.0, min(1.0, ((p[0] - a[0]) * dx + (p[1] - a[1]) * dy) / largo))
    return t, math.hypot(p[0] - a[0] - t * dx, p[1] - a[1] - t * dy)


def cruce(a, b, c, d):
    r, s = (b[0] - a[0], b[1] - a[1]), (d[0] - c[0], d[1] - c[1])
    den = r[0] * s[1] - r[1] * s[0]
    if abs(den) < 1e-9:
        return None
    q = (c[0] - a[0], c[1] - a[1])
    t, u = (q[0] * s[1] - q[1] * s[0]) / den, (q[0] * r[1] - q[1] * r[0]) / den
    return (t, u) if 0 <= t <= 1 and 0 <= u <= 1 else None


def cerros():
    """Celdas finas (FINAS por lado de cada celda de elevación) en ladera y a más de LEJOS_M de toda calle dibujada, también las chicas."""
    b = (GEO / "elevacion_santiago.bin").read_bytes()
    w, h = struct.unpack(">HH", b[:4])
    g = struct.unpack(f">{w * h}H", b[4:])
    ladera = set()
    for y in range(h):
        for x in range(w):
            dx = (g[y * w + min(w - 1, x + 1)] - g[y * w + max(0, x - 1)]) / (2 * W / w)
            dy = (g[min(h - 1, y + 1) * w + x] - g[max(0, y - 1) * w + x]) / (2 * H / h)
            if math.hypot(dx, dy) >= PENDIENTE:
                ladera |= {(x * FINAS + i, y * FINAS + j) for i in range(FINAS) for j in range(FINAS)}
    w, h = w * FINAS, h * FINAS
    tx, ty = W / w, H / h
    for c in json.loads((GEO / "urbano_real.json").read_text(encoding="utf-8"))["calles"]:
        p = [(q[0] * W, q[1] * H) for q in c["p"]]
        for a, z in zip(p, p[1:]):
            for i in range(int((min(a[0], z[0]) - LEJOS_M) // tx), int((max(a[0], z[0]) + LEJOS_M) // tx) + 1):
                for j in range(int((min(a[1], z[1]) - LEJOS_M) // ty), int((max(a[1], z[1]) + LEJOS_M) // ty) + 1):
                    if (i, j) in ladera and proyecta(((i + 0.5) * tx, (j + 0.5) * ty), a, z)[1] <= LEJOS_M:
                        ladera.discard((i, j))
    series = []  # filas seguidas de celdas: primera celda y cuántas
    for n in sorted(j * w + i for i, j in ladera):
        if series and series[-1][0] + series[-1][1] == n and n % w:
            series[-1][1] += 1
        else:
            series.append([n, 1])
    return {"columnas": w, "filas": h, "series": " ".join(f"{a} {n}" for a, n in series)}


def alturas():
    """Metros sobre el mar en una malla de la mitad de fina que la elevación (~400 m): para saber dónde una línea sube más de lo que su tipo puede."""
    b = (GEO / "elevacion_santiago.bin").read_bytes()
    w, h = struct.unpack(">HH", b[:4])
    g = struct.unpack(f">{w * h}H", b[4:])
    m = [round(sum(g[(y + j) * w + x + i] for i in (0, 1) for j in (0, 1)) / 4) for y in range(0, h - 1, 2) for x in range(0, w - 1, 2)]
    return {"columnas": w // 2, "filas": h // 2, "m": " ".join(map(str, m))}


def main():
    segs = []
    for c in json.loads((GEO / "urbano_real.json").read_text(encoding="utf-8"))["calles"]:
        if c["c"] <= CLASE_MAX:
            p = [(q[0] * W, q[1] * H) for q in c["p"]]
            segs += [(a, b, c["c"]) for a, b in zip(p, p[1:]) if a != b]
    malla = collections.defaultdict(list)
    for i, (a, b, _) in enumerate(segs):
        for k in celdas(a, b):
            malla[k].append(i)
    cortes = [[0.0, 1.0] for _ in segs]
    vistos = set()
    for lista in malla.values():
        for x, i in enumerate(lista):
            for j in lista[x + 1:]:
                if (i, j) in vistos:
                    continue
                vistos.add((i, j))
                a, b, _ = segs[i]
                c, d, _ = segs[j]
                z = cruce(a, b, c, d)
                if z:
                    cortes[i].append(z[0])
                    cortes[j].append(z[1])
                for p in (c, d):
                    t, m = proyecta(p, a, b)
                    if m <= UNE_M:
                        cortes[i].append(t)
                for p in (a, b):
                    t, m = proyecta(p, c, d)
                    if m <= UNE_M:
                        cortes[j].append(t)
    nodos, cerca = [], collections.defaultdict(list)

    def nodo(p):
        ci, cj = int(p[0] // JUNTA_M), int(p[1] // JUNTA_M)
        mejor, dm = -1, JUNTA_M
        for i in range(ci - 1, ci + 2):
            for j in range(cj - 1, cj + 2):
                for n in cerca[(i, j)]:
                    m = math.hypot(nodos[n][0] - p[0], nodos[n][1] - p[1])
                    if m < dm:
                        mejor, dm = n, m
        if mejor < 0:
            mejor = len(nodos)
            nodos.append(p)
            cerca[(ci, cj)].append(mejor)
        return mejor

    aristas = {}
    for (a, b, cl), ts in zip(segs, cortes):
        ns = [nodo((a[0] + (b[0] - a[0]) * t, a[1] + (b[1] - a[1]) * t)) for t in sorted(ts)]
        for u, v in zip(ns, ns[1:]):
            if u != v:
                k = (min(u, v), max(u, v))
                aristas[k] = min(cl, aristas.get(k, 9))
    ady = collections.defaultdict(list)
    for u, v in aristas:
        ady[u].append(v)
        ady[v].append(u)
    grande, hecho = [], set()
    for n in range(len(nodos)):
        if n in hecho:
            continue
        pila, comp = [n], []
        hecho.add(n)
        while pila:
            u = pila.pop()
            comp.append(u)
            for v in ady[u]:
                if v not in hecho:
                    hecho.add(v)
                    pila.append(v)
        if len(comp) > len(grande):
            grande = comp
    orden = {n: i for i, n in enumerate(sorted(grande))}
    pos, tramos = [], []
    for n in sorted(grande):
        pos += [round(nodos[n][0] / W * 10000), round(nodos[n][1] / H * 10000)]
    for (u, v), cl in sorted(aristas.items()):
        if u in orden and v in orden:
            tramos += [orden[u], orden[v], cl]
    d = {"nota": "Generado por tools/geo/calles_santiago.py desde urbano_real.json (© colaboradores de OpenStreetMap, ODbL). pos: x, y de cada cruce en 1/10000 del plano; tramos: cruce, cruce, clase de calle (0 autopista a 3 calle mayor). cerros: celdas en ladera sin calle cerca, según la elevación (AWS Terrain Tiles); series: primera celda y cuántas seguidas. alturas: metros sobre el mar en una malla de unos 400 m.", "fuente": "fuentes.json#osm_odbl", "pos": " ".join(map(str, pos)), "tramos": " ".join(map(str, tramos)), "cerros": cerros(), "alturas": alturas()}
    (GEO / "calles_santiago.json").write_text(json.dumps(d, ensure_ascii=False, separators=(",", ":")) + "\n", encoding="utf-8")
    print(f"{len(nodos)} cruces, {len(grande)} conectados, {len(tramos) // 3} tramos, {(GEO / 'calles_santiago.json').stat().st_size // 1024} KB")


main()
