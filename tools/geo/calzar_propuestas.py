#!/usr/bin/env python3
"""Hace que las variantes del Comité calcen con la red que ya existe: sin idas y vueltas en las estaciones y con combinación donde cruzan una línea.

Uso     : python3 tools/geo/calzar_propuestas.py [--escribir] [--tabla salida.json]
Entrada : data/geo/grafo_urbano.json (calles), data/geo/demanda_santiago.json (red real) y las estaciones de data/propuestas.json
Salida  : los mismos `estaciones` y `trazado` de data/propuestas.json, corregidos, y los nodos nuevos en grafo_urbano.json. Sin --escribir solo muestra qué cambiaría.

Cada estación es un nodo del grafo; si el recorrido pasa junto a una combinación donde no hay nodo, se agrega. El recorrido no pasa dos veces
por la misma esquina: si para llegar a una estación entraba y volvía por la misma calle, sale por otra o la estación se corre un poco. Después, por cada línea que el recorrido cruza o roza a menos de LEJOS metros de una estación suya sin combinar, corre
hasta ahí la estación más cercana, si está a menos de MUEVE, o agrega una.
"""
import heapq
import json
import math
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
PLANO = (26003, 21128)  # metros por unidad del plano
COMBINA = 296  # la regla del juego es 300 (lineas_libres.json › combina_m); se deja holgura por el redondeo
LEJOS = 700
MUEVE = 900
SEPARA = 600  # metros mínimos entre dos estaciones
DESVIO = 700  # metros de más que se aceptan por llegar a una combinación


def metros(a, b):
    return math.hypot((a[0] - b[0]) * PLANO[0], (a[1] - b[1]) * PLANO[1])


class Grafo:
    def __init__(self, crudo):
        self.crudo = crudo
        lugar = {n["id"]: (n["x"], n["y"]) for n in crudo["nodos"]}
        for e in crudo["aristas"]:  # la calle siempre dibujada de «a» a «b»: hasta el 29-dic-2026 la mitad venía al revés y los recorridos zigzagueaban
            if metros(e["poly"][0], lugar[e["a"]]) > metros(e["poly"][-1], lugar[e["a"]]):
                e["poly"].reverse()
        self.armar()

    def armar(self):
        self.pos = {n["id"]: (n["x"], n["y"]) for n in self.crudo["nodos"]}
        self.ady = {n: [] for n in self.pos}
        self.poly = {}
        for e in self.crudo["aristas"]:
            peso = e["longitud"] * e["costo_mult"] + 0.15 * e["expropiaciones"]  # el mismo de osm_santiago.py
            self.ady[e["a"]].append((e["b"], peso))
            self.ady[e["b"]].append((e["a"], peso))
            self.poly[(e["a"], e["b"])] = e["poly"]
            self.poly[(e["b"], e["a"])] = e["poly"][::-1]
        self._rutas = {}

    def ruta(self, a, b, sin=frozenset()):
        """El camino más barato de a a b sin pasar por las esquinas `sin`; None si no hay."""
        clave = (a, b, sin)
        if clave not in self._rutas:
            dist, prev, cola = {a: 0.0}, {}, [(0.0, a)]
            while cola:
                d, u = heapq.heappop(cola)
                if u == b:
                    break
                if d > dist.get(u, 1e18):
                    continue
                for v, w in self.ady[u]:
                    if d + w < dist.get(v, 1e18) and (v == b or v not in sin):
                        dist[v], prev[v] = d + w, u
                        heapq.heappush(cola, (d + w, v))
            r = [b] if b in dist else None
            while r and r[-1] != a:
                r.append(prev[r[-1]])
            self._rutas[clave] = r and r[::-1]
        return self._rutas[clave]

    def partir(self, est, q):
        """Agrega un nodo en el lugar del recorrido más cercano a `q`, partiendo su calle en dos. False si ya hay uno ahí."""
        r = self.nodos(est)
        mejor = None
        for u, w in zip(r, r[1:]):
            pl = self.poly[(u, w)]
            for i, (a, b) in enumerate(zip(pl, pl[1:])):
                ax, ay, bx, by = a[0] * PLANO[0], a[1] * PLANO[1], b[0] * PLANO[0], b[1] * PLANO[1]
                n = (bx - ax) ** 2 + (by - ay) ** 2
                k = 0.0 if n == 0 else max(0.0, min(1.0, ((q[0] * PLANO[0] - ax) * (bx - ax) + (q[1] * PLANO[1] - ay) * (by - ay)) / n))
                x = [round(a[0] + (b[0] - a[0]) * k, 5), round(a[1] + (b[1] - a[1]) * k, 5)]
                if mejor is None or metros(x, q) < mejor[0]:
                    mejor = (metros(x, q), u, w, i, x)
        d, u, w, i, x = mejor
        if d > COMBINA or min(metros(self.pos[u], x), metros(self.pos[w], x)) < 100:
            return False
        j = next(j for j, e in enumerate(self.crudo["aristas"]) if {e["a"], e["b"]} == {u, w} and self.poly[(u, w)] in (e["poly"], e["poly"][::-1]))
        e = self.crudo["aristas"][j]
        pl = self.poly[(e["a"], e["b"])]
        if e["a"] != u:
            i = len(pl) - 2 - i
        lados = [[q for q in pl[:i + 1] if q != x] + [x], [x] + [q for q in pl[i + 1:] if q != x]]
        largos = [sum(metros(a, b) for a, b in zip(t, t[1:])) for t in lados]
        nuevo = f"n{len(self.crudo['nodos'])}"
        parte = largos[0] / sum(largos)
        exp = round(e["expropiaciones"] * parte)
        km = round(e["longitud"] * parte, 3)
        self.crudo["nodos"].append({"id": nuevo, "x": x[0], "y": x[1]})
        self.crudo["aristas"][j] = {**e, "b": nuevo, "longitud": km, "expropiaciones": exp, "poly": lados[0]}
        self.crudo["aristas"].insert(j + 1, {**e, "a": nuevo, "longitud": round(e["longitud"] - km, 3), "expropiaciones": e["expropiaciones"] - exp, "poly": lados[1]})
        self.armar()
        return True

    def nodos(self, est):
        """Las esquinas del recorrido que une esas estaciones sin pasar dos veces por la misma; None si no se puede."""
        r = [est[0]]
        for a, b in zip(est, est[1:]):
            t = self.ruta(a, b, frozenset(r[:-1]) | (frozenset(est) - {a, b}))
            if t is None:
                return None
            r += t[1:]
        return r

    def trazado(self, est):
        t = []
        r = self.nodos(est) or []
        for u, w in zip(r, r[1:]):
            t += self.poly[(u, w)] if not t else self.poly[(u, w)][1:]
        return t

    def largo(self, est):
        """Metros del recorrido, o infinito si no se puede."""
        t = self.trazado(est)
        return math.inf if not t else sum(metros(a, b) for a, b in zip(t, t[1:]))


def con_vueltas(g, est):
    """Lo que mide hoy, entrando y saliendo de cada estación por donde sea, y las estaciones donde vuelve sobre sus pasos."""
    r, malas = 0.0, []
    for i, (a, b) in enumerate(zip(est, est[1:])):
        n = g.ruta(a, b)
        r += sum(metros(p, q) for u, w in zip(n, n[1:]) for p, q in zip(g.poly[(u, w)], g.poly[(u, w)][1:]))
        if i > 0 and g.ruta(est[i - 1], a)[-2] == n[1]:
            malas.append(i)
    return r, malas


def sin_vueltas(g, est):
    """Corre lo menos posible las estaciones donde el recorrido entra y vuelve por la misma calle, hasta una por donde se siga de largo."""
    est = list(est)
    for i in con_vueltas(g, est)[1]:  # primero cada una con sus dos vecinas
        est = correr(g, est, i, max(0, i - 1), i + 2)
    for i in range(1, len(est) - 1):  # y si entre todas aún se pisan, otra vuelta con la línea completa
        if g.largo(est) == math.inf:
            est = correr(g, est, i, 0, len(est))
    return est


def correr(g, est, i, a, b):
    """La estación i en el nodo que menos la aleja y menos alarga el tramo de la estación a a la b."""
    orig = g.pos[est[i]]
    total = con_vueltas(g, est[a:b])[0]
    mejor = (math.inf, est)
    for n, p in g.pos.items():
        if metros(p, orig) <= MUEVE and n not in est[:i] + est[i + 1:]:
            x = est[:i] + [n] + est[i + 1:]
            nota = metros(p, orig) + max(0.0, g.largo(x[a:b]) - total)
            if nota < mejor[0]:
                mejor = (nota, x)
    return mejor[1]


def combina(g, est, red):
    """{línea: metros} de las líneas con que combina."""
    r = {}
    for n in est:
        for e in red:
            d = metros(g.pos[n], e["p"])
            if d <= 300:
                for x in e["l"]:
                    r[x] = min(d, r.get(x, 1e9))
    return r


def roces(g, est, red):
    """Estaciones de otras líneas a menos de LEJOS del recorrido y con las que no combina, la que más líneas suma primero."""
    ya = combina(g, est, red)
    t = [(x * PLANO[0], y * PLANO[1]) for x, y in g.trazado(est)]
    r = []
    for e in red:
        faltan = [x for x in e["l"] if x not in ya]
        if not faltan:
            continue
        q = (e["p"][0] * PLANO[0], e["p"][1] * PLANO[1])
        d = min(tramo(q, a, b) for a, b in zip(t, t[1:]))
        if d <= LEJOS:
            r.append((-len(faltan), d, e["n"], e, faltan))
    return sorted(r, key=lambda x: x[:3])


def tramo(q, a, b):
    dx, dy = b[0] - a[0], b[1] - a[1]
    n = dx * dx + dy * dy
    k = 0.0 if n == 0 else max(0.0, min(1.0, ((q[0] - a[0]) * dx + (q[1] - a[1]) * dy) / n))
    return math.hypot(q[0] - a[0] - k * dx, q[1] - a[1] - k * dy)


def calzar(g, est, red):
    """(estaciones corregidas, [(qué, estación ajena, líneas)…])"""
    est = sin_vueltas(g, est)
    hechos, sin_salida = [], set()
    while True:
        pend = [r for r in roces(g, est, red) if r[2] not in sin_salida]
        if not pend:
            return est, hechos
        _, _, nombre, e, faltan = pend[0]
        base = g.largo(est)
        antes = set(combina(g, est, red))
        mejor = None
        for n, p in g.pos.items():
            if metros(p, e["p"]) > COMBINA or n in est:
                continue
            for i in range(len(est)):
                pruebas = []
                if 0 < i < len(est) - 1 and metros(g.pos[est[i]], p) <= MUEVE:
                    pruebas.append(("corre", est[:i] + [n] + est[i + 1:]))
                if i > 0:
                    pruebas.append(("agrega", est[:i] + [n] + est[i:]))
                for que, x in pruebas:
                    if any(metros(g.pos[a], g.pos[b]) < SEPARA for a, b in zip(x, x[1:])):
                        continue
                    if not antes | set(faltan) <= set(combina(g, x, red)):
                        continue
                    mas = g.largo(x) - base
                    if mas > DESVIO:
                        continue
                    nota = mas + metros(p, e["p"]) + (0 if que == "corre" else 250)
                    if mejor is None or nota < mejor[0]:
                        mejor = (nota, que, x)
        if mejor is None:
            if not g.partir(est, e["p"]):
                sin_salida.add(nombre)
            continue
        est = mejor[2]
        hechos.append((mejor[1], nombre, faltan))


def main():
    g = Grafo(json.loads((ROOT / "data/geo/grafo_urbano.json").read_text(encoding="utf-8")))
    red = json.loads((ROOT / "data/geo/demanda_santiago.json").read_text(encoding="utf-8"))["red"]["estaciones"]
    props = json.loads((ROOT / "data/propuestas.json").read_text(encoding="utf-8"))
    tabla = []
    for p in props:
        for v in p["variantes"]:
            antes = v["estaciones"]
            est, hechos = calzar(g, antes, red)
            quedan = [(r[2], r[4], round(r[1])) for r in roces(g, est, red)]
            tabla.append({"prop": p["id"], "variante": v["id"], "antes": antes, "despues": est, "km": [round(con_vueltas(g, antes)[0] / 1000, 1), round(g.largo(est) / 1000, 1)],
                          "combina": [sorted(combina(g, antes, red)), sorted(combina(g, est, red))], "hechos": hechos, "quedan": quedan})
            f = tabla[-1]
            print(f"{p['id']}/{v['id']}: {f['km'][0]} -> {f['km'][1]} km, {len(antes)} -> {len(est)} estaciones, {','.join(f['combina'][0])} -> {','.join(f['combina'][1])}")
            for h in hechos:
                print("    ", h[0], "hasta", h[1], h[2])
            for q in quedan:
                print("     sin combinar con", q[1], "cerca de", q[0], f"({q[2]} m)")
            v["estaciones"], v["trazado"] = est, g.trazado(est)
    if "--escribir" in sys.argv:
        (ROOT / "data/geo/grafo_urbano.json").write_text(json.dumps(g.crudo, ensure_ascii=False, separators=(",", ":")), encoding="utf-8")
        (ROOT / "data/propuestas.json").write_text(json.dumps(props, ensure_ascii=False, indent=1), encoding="utf-8")
    if "--tabla" in sys.argv:
        Path(sys.argv[sys.argv.index("--tabla") + 1]).write_text(json.dumps(tabla, ensure_ascii=False, indent=1), encoding="utf-8")


if __name__ == "__main__":
    main()
