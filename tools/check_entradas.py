#!/usr/bin/env python3
"""Cada tipo de entrada que el motor registra (`registrar_entrada("tipo", ...)`) debe estar en la tabla ENTRADAS de sim/validar_guardado.gd; si no, un guardado
con ese tipo se descartaría como inválido. También falla si la tabla tiene tipos que el motor ya no registra."""
import glob
import re
import sys
from pathlib import Path

RAIZ = Path(__file__).resolve().parents[1]
tipos = set()
for f in glob.glob(str(RAIZ / "sim" / "*.gd")):
    tipos |= set(re.findall(r'registrar_entrada\("(\w+)"', Path(f).read_text(encoding="utf-8")))
tabla = set(re.findall(r'"(\w+)": \{', (RAIZ / "sim" / "validar_guardado.gd").read_text(encoding="utf-8")))
falta, sobra = sorted(tipos - tabla), sorted(tabla - tipos)
# Partida.reproducir debe saber reproducir cada tipo (p. ej. «inscribir» de la etapa previa, versión 12): si no, el replay lo ignora.
reproducidos = set(re.findall(r'^\t\t\t"(\w+)":$', (RAIZ / "sim" / "partida.gd").read_text(encoding="utf-8"), re.M))
sin_replay = sorted(tipos - reproducidos)
if sin_replay:
    print("ERROR: tipos de entrada que Partida.reproducir no reproduce:", sin_replay)
    sys.exit(1)
if falta or sobra:
    print("ERROR: tipos de entrada sin validar:", falta, "· en la tabla pero ya no se registran:", sobra)
    sys.exit(1)
# Modo «Carrera desde cero» (§R15): guardado propio (sim/carrera_guardado.gd) con los tipos que anotan sim/carrera_*.gd.
tipos_v = set()
for f in glob.glob(str(RAIZ / "sim" / "carrera_*.gd")):
    tipos_v |= set(re.findall(r'anotar\("(\w+)"', Path(f).read_text(encoding="utf-8")))
texto_v = (RAIZ / "sim" / "carrera_guardado.gd").read_text(encoding="utf-8")
tabla_v = set(re.findall(r'"(\w+)": \{', texto_v))
repro_v = set(re.findall(r'^\t\t\t"(\w+)":$', texto_v, re.M))
if tipos_v != tabla_v or tipos_v - repro_v:
    print("ERROR: carrera: tipos anotados", sorted(tipos_v), "· tabla", sorted(tabla_v), "· sin replay", sorted(tipos_v - repro_v))
    sys.exit(1)
print("OK: los %d tipos de entrada del guardado están en la tabla de validación (y los %d de la carrera)" % (len(tipos), len(tipos_v)))
