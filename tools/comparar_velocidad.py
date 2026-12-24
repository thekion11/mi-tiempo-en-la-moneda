#!/usr/bin/env python3
"""Compara la velocidad de un cambio con la de main en la misma máquina y en la misma corrida.

El tiempo absoluto depende de la máquina que toque en GitHub (el mismo código dio entre 1,44 y 2,60 ms por semana en ocho máquinas el 24-dic-2026), así que no
sirve para aprobar o rechazar un cambio. Aquí las dos versiones reproducen sus 12 partidas de siempre (tests/medir_velocidad.gd), en
procesos alternados (main, cambio, cambio, main…), y se compara la mediana de cada partida. Falla solo si el cambio es más lento que main por
sobre MARGEN. La meta del dueño (2,0 ms por semana y 450 ms para rehacer una partida) se informa y no bloquea.

Uso: python3 tools/comparar_velocidad.py <carpeta_de_main> <carpeta_del_cambio> [--margen 0.04] [--godot godot]
"""
import argparse
import json
import os
import statistics
import subprocess
import sys
import tempfile
from pathlib import Path

MARGEN = 0.04  # cuánto más lento que main se acepta; de dónde sale: docs/DECISIONES.md §VM
RONDAS = 6  # procesos por versión; si el cambio sale sobre el margen se miden otras tantas y se decide con todas
META_SEMANA_MS = 2.0  # dueño, 15-dic-2026
META_REHACER_MS = 450.0  # dueño, 23-dic-2026
GUION = "tests/medir_velocidad.gd"
LIMITE_S = 300


def correr(godot, arbol, *args):
    """Corre el medidor en `arbol` y devuelve su salida; corta con el registro a la vista si algo falla."""
    with tempfile.TemporaryDirectory() as datos:
        r = subprocess.run([godot, "--headless", "--path", str(arbol), "-s", GUION, "--", *args], capture_output=True, text=True,
                           timeout=LIMITE_S, env={**os.environ, "XDG_DATA_HOME": datos})
    if r.returncode != 0 or "SCRIPT ERROR" in r.stdout + r.stderr:
        sys.exit(f"No se pudo medir {arbol}:\n{r.stdout}\n{r.stderr}")
    return r.stdout


def medir(godot, arbol, partidas):
    """[ms de rehacer cada partida] y [semanas de cada una] en un proceso."""
    salida = correr(godot, arbol, "medir", str(partidas))
    if "ruta nativa: sí" not in salida:
        sys.exit(f"{arbol} no cargó la extensión nativa: la comparación no sería justa")
    linea = next(x for x in salida.splitlines() if x.startswith("VELOCIDAD "))
    datos = json.loads(linea.split(" ", 1)[1])
    return [d[1] for d in datos], [d[0] for d in datos]


def resumen(muestras, semanas):
    """Media de ms por semana y la partida que más tarda en rehacerse, con la mediana de cada partida entre procesos."""
    por_partida = [statistics.median(col) for col in zip(*muestras)]
    return {"semana": statistics.mean(t / s for t, s in zip(por_partida, semanas)), "rehacer": max(por_partida)}


def veredicto(base, cambio, margen):
    """Medidas en que el cambio es más lento que main por sobre el margen."""
    return [k for k in ("semana", "rehacer") if cambio[k] > base[k] * (1.0 + margen)]


def main():
    ap = argparse.ArgumentParser(description=__doc__.splitlines()[0])
    ap.add_argument("base")
    ap.add_argument("cambio")
    ap.add_argument("--margen", type=float, default=MARGEN)
    ap.add_argument("--rondas", type=int, default=RONDAS)
    ap.add_argument("--godot", default="godot")
    a = ap.parse_args()
    arboles = {"main": Path(a.base), "cambio": Path(a.cambio)}
    with tempfile.TemporaryDirectory() as tmp:
        partidas = {k: Path(tmp) / k for k in arboles}
        for k, arbol in arboles.items():
            partidas[k].mkdir()
            print(k, correr(a.godot, arbol, "preparar", str(partidas[k])).strip().splitlines()[-1], flush=True)
        muestras, semanas = {"main": [], "cambio": []}, {}
        for tanda in (1, 2):
            for r in range(a.rondas):
                for k in ("main", "cambio") if r % 2 == 0 else ("cambio", "main"):
                    ms, semanas[k] = medir(a.godot, arboles[k], partidas[k])
                    muestras[k].append(ms)
            res = {k: resumen(muestras[k], semanas[k]) for k in arboles}
            mal = veredicto(res["main"], res["cambio"], a.margen)
            if not mal:
                break
            if tanda == 1:
                print(f"El cambio sale sobre el margen: se miden otras {a.rondas} rondas antes de decidir.", flush=True)
    filas = [("ms por semana", "semana", META_SEMANA_MS, 2), ("ms en rehacer la partida más lenta", "rehacer", META_REHACER_MS, 0)]
    tabla = ["| Medida | main | este cambio | diferencia | meta (no bloquea) |", "|---|---|---|---|---|"]
    for nombre, k, meta, dec in filas:
        b, c = res["main"][k], res["cambio"][k]
        tabla.append(f"| {nombre} | {b:.{dec}f} | {c:.{dec}f} | {(c / b - 1.0) * 100.0:+.1f} % | {meta:.{dec}f}: {'cumple' if c < meta else 'no cumple en esta máquina'} |")
    fin = f"Margen: {a.margen * 100:.0f} %, con {len(muestras['main'])} mediciones por versión. " + ("FALLO: este cambio deja el juego más lento que main." if mal else "OK: no es más lento que main por sobre el ruido.")
    texto = "\n".join(["### Velocidad frente a main, en la misma máquina", "", *tabla, "", fin])
    print(texto)
    if os.environ.get("GITHUB_STEP_SUMMARY"):
        with open(os.environ["GITHUB_STEP_SUMMARY"], "a", encoding="utf-8") as f:
            f.write(texto + "\n")
    return 1 if mal else 0


if __name__ == "__main__":
    sys.exit(main())
