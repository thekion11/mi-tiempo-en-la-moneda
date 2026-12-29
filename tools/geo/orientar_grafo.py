#!/usr/bin/env python3
"""Deja cada calle de data/geo/grafo_urbano.json dibujada de su nodo «a» a su nodo «b», y agrega un nodo junto a las estaciones de Metro que se
piden por nombre, para que las variantes del Comité puedan parar ahí. Se puede repetir: lo que ya está bien no cambia.

Uso: python3 tools/geo/orientar_grafo.py [«Ñuble» …]
Hasta el 29-dic-2026 casi la mitad de las calles venía al revés (osm_santiago.py ya no lo hace) y los recorridos zigzagueaban.
"""
import json
import math
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
PLANO = (26003, 21128)  # metros por unidad del plano
COMBINA = 296  # la regla del juego es 300 (lineas_libres.json › combina_m); se deja holgura por el redondeo


def metros(a, b):
    return math.hypot((a[0] - b[0]) * PLANO[0], (a[1] - b[1]) * PLANO[1])


def cerca(q, a, b):
    """El punto del tramo a-b más cercano a q."""
    dx, dy = (b[0] - a[0]) * PLANO[0], (b[1] - a[1]) * PLANO[1]
    n = dx * dx + dy * dy
    k = 0.0 if n == 0 else max(0.0, min(1.0, ((q[0] - a[0]) * PLANO[0] * dx + (q[1] - a[1]) * PLANO[1] * dy) / n))
    return [round(a[0] + (b[0] - a[0]) * k, 5), round(a[1] + (b[1] - a[1]) * k, 5)]


def partir(grafo, q):
    """Parte en dos la calle que pasa más cerca de q. False si ninguna pasa a menos de COMBINA."""
    d, j, i, x = min((metros(cerca(q, a, b), q), j, i, cerca(q, a, b)) for j, e in enumerate(grafo["aristas"]) for i, (a, b) in enumerate(zip(e["poly"], e["poly"][1:])))
    if d > COMBINA:
        return False
    e = grafo["aristas"][j]
    lados = [[p for p in e["poly"][:i + 1] if p != x] + [x], [x] + [p for p in e["poly"][i + 1:] if p != x]]
    largos = [sum(metros(a, b) for a, b in zip(t, t[1:])) for t in lados]
    parte = largos[0] / sum(largos)
    nuevo, km, exp = f"n{len(grafo['nodos'])}", round(e["longitud"] * parte, 3), round(e["expropiaciones"] * parte)
    grafo["nodos"].append({"id": nuevo, "x": x[0], "y": x[1]})
    grafo["aristas"][j] = {**e, "b": nuevo, "longitud": km, "expropiaciones": exp, "poly": lados[0]}
    grafo["aristas"].insert(j + 1, {**e, "a": nuevo, "longitud": round(e["longitud"] - km, 3), "expropiaciones": e["expropiaciones"] - exp, "poly": lados[1]})
    return True


def main():
    ruta = ROOT / "data/geo/grafo_urbano.json"
    grafo = json.loads(ruta.read_text(encoding="utf-8"))
    lugar = {n["id"]: (n["x"], n["y"]) for n in grafo["nodos"]}
    vueltas = 0
    for e in grafo["aristas"]:
        if metros(e["poly"][0], lugar[e["a"]]) > metros(e["poly"][-1], lugar[e["a"]]):
            e["poly"].reverse()
            vueltas += 1
    print("calles que estaban al revés:", vueltas)
    red = json.loads((ROOT / "data/geo/demanda_santiago.json").read_text(encoding="utf-8"))["red"]["estaciones"]
    for nombre in sys.argv[1:]:
        q = next(e["p"] for e in red if e["n"] == nombre)
        if min(metros(q, (n["x"], n["y"])) for n in grafo["nodos"]) <= COMBINA:
            print(nombre, "ya tiene un nodo cerca")
        else:
            print(nombre, "nodo agregado" if partir(grafo, q) else "sin calle cerca")
    ruta.write_text(json.dumps(grafo, ensure_ascii=False, separators=(",", ":")), encoding="utf-8")


if __name__ == "__main__":
    main()
