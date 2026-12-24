#!/usr/bin/env python3
"""Cuarta tanda de música (§R11, revisión del 22-dic-2026: «audio y música: más variedad»).

Síntesis propia y reproducible (numpy + ffmpeg con libvorbis), sin muestras ni música de terceros. PROVISORIA hasta tener
compositor. Tres variantes que se suman a la rotación de su etapa (game/componentes/musica.gd › VARIANTES), para que una
partida larga no repita siempre las mismas dos o tres pistas:
- musica_gobierno_4: la menor a 88 negras, «despacho de noche»: marimba en corcheas, cuerda grave, colchón y un bronce que responde.
- musica_campana_3: mi mayor a 112 negras, «caravana»: guitarra rasgueada en corcheas, bombo, palmas, maraca y flauta en terceras.
- musica_oposicion_3: sol menor a 76 negras, «bancada»: cuerda pulsada en negras, reloj suave y una flauta que pregunta.
Mismo formato que generar_musica_2.py y generar_musica_3.py (Ogg Vorbis mono a 22 050 Hz, sonoridad media nivelada por
Bucle.cerrar, codificación bit a bit reproducible).
Uso: python3 tools/audio/generar_musica_4.py [nombre ...]   (sin nombres, todas; con nombres, solo esas)
"""
import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
from generar_musica import colchon, golpe, nota, pulsado, tic  # noqa: E402
from generar_musica_2 import Bucle, cuerda, flauta, maraca, marimba, palmas  # noqa: E402
from generar_musica_3 import bronce, caja, guardar  # noqa: E402

SOLO = set(sys.argv[1:])


def _flauta(f, vol, dur):
    return flauta(f, vol, dur)


def _bronce(f, vol, dur):
    return bronce(f, vol, dur)


def gobierno_4():
    """La menor a 88 negras: marimba en corcheas, cuerda grave en blancas, colchón tenue y un bronce que responde a la marimba."""
    negra = 60 / 88
    b = Bucle(4 * negra, 20)
    acordes = [[57, 60, 64], [53, 57, 60], [48, 52, 55], [55, 59, 62], [57, 60, 64], [50, 53, 57], [52, 56, 59], [52, 56, 59, 62]]  # Am F C G Am Dm E E7
    figura = [0, 2, 1, 2, 0, 2, 1, 2]
    for c in range(20):
        ac = acordes[c % 8]
        t0 = c * b.compas
        b.poner(colchon([nota(n) for n in ac[:3]], b.compas * 0.98, 0.2, corte=700.0, ataque=1.0), t0)
        for k in range(8):
            b.poner(marimba(nota(ac[figura[k] % len(ac)] + 12), 0.11 if k % 2 == 0 else 0.07), t0 + k * negra / 2)
        for k in (0, 2):
            b.poner(cuerda(nota(ac[0] - 12), 0.16, 1.2, decae=0.99, brillo=0.3), t0 + k * negra)
        b.poner(golpe(0.1, f0=55.0, dur=0.5), t0)
        b.poner(tic(0.025), t0 + 3.5 * negra)
    respuesta = [(None, 4), (76, 2), (74, 2), (72, 4), (71, 4), (69, 6), (None, 2), (72, 2), (74, 2), (76, 4), (79, 2), (76, 2), (75, 8)]  # 10 compases
    b.melodia([(5, respuesta)], _bronce, 0.075, negra)
    return b.cerrar()


def campana_3():
    """Mi mayor a 112 negras: guitarra rasgueada en corcheas, bombo en 1 y 3, palmas en 2 y 4, maraca y flauta en terceras."""
    negra = 60 / 112
    b = Bucle(4 * negra, 24)
    acordes = [[52, 56, 59, 64], [45, 52, 57, 61], [47, 54, 59, 63], [52, 56, 59, 64],
               [49, 56, 61, 64], [45, 52, 57, 61], [47, 54, 59, 63], [47, 51, 54, 57]]  # E A B E C#m A B B7
    for c in range(24):
        ac = acordes[c % 8]
        t0 = c * b.compas
        b.poner(colchon([nota(ac[0] - 12)], b.compas * 0.98, 0.26, corte=420.0), t0)
        for k in range(8):
            for j, n in enumerate(ac[1:]):  # rasgueo: las cuerdas entran con un desfase mínimo
                b.poner(cuerda(nota(n + 12), (0.08 if k % 2 == 0 else 0.05), 0.45, decae=0.988), t0 + k * negra / 2 + j * 0.008)
        for g in (0, 2):
            b.poner(golpe(0.16, f0=64.0, dur=0.32), t0 + g * negra)
        for k in (1, 3):
            b.poner(palmas(0.11), t0 + k * negra)
        for k in range(4):
            b.poner(maraca(0.03), t0 + (k + 0.5) * negra)
    tema = [(80, 2), (83, 2), (81, 2), (80, 2), (78, 4), (76, 4), (78, 2), (80, 2), (81, 2), (83, 2), (80, 8),
            (85, 2), (83, 2), (81, 2), (80, 2), (78, 4), (81, 4), (80, 2), (78, 2), (76, 4), (None, 4)]  # 12 compases
    tercera = [(n - 4 if n is not None else None, d) for n, d in tema]  # la segunda flauta, una tercera abajo
    b.melodia([(4, tema)], _flauta, 0.085, negra / 2 * 2)
    b.melodia([(4, tercera)], _flauta, 0.05, negra / 2 * 2)
    return b.cerrar()


def oposicion_3():
    """Sol menor a 76 negras: cuerda pulsada en negras, reloj suave, escobilla y una flauta que pregunta sin resolver."""
    negra = 60 / 76
    b = Bucle(4 * negra, 16)
    acordes = [[55, 58, 62], [51, 55, 58], [53, 57, 60], [50, 54, 57]]  # Gm Eb F D
    for c in range(16):
        ac = acordes[c % 4]
        t0 = c * b.compas
        b.poner(colchon([nota(n + 12) for n in ac], b.compas * 0.98, 0.22, corte=750.0, ataque=1.2), t0)
        b.poner(colchon([nota(ac[0] - 12)], b.compas * 0.98, 0.26, corte=360.0), t0)
        for k in range(4):
            b.poner(cuerda(nota(ac[k % 3]), 0.13 if k == 0 else 0.09, 0.8, decae=0.99, brillo=0.4), t0 + k * negra)
        for k in range(8):
            b.poner(tic(0.03 if k % 2 == 0 else 0.015), t0 + k * negra / 2)
        b.poner(caja(0.06), t0 + 3 * negra)
        if c % 4 == 3:
            b.poner(pulsado(nota(ac[2] + 24), 0.05, dur=1.4), t0 + 2 * negra)
    pregunta = [(74, 2), (75, 2), (77, 4), (74, 4), (70, 4), (72, 2), (74, 2), (75, 4), (72, 8), (None, 4)]  # 8 compases
    b.melodia([(4, pregunta)], _flauta, 0.08, negra)
    return b.cerrar()


PISTAS = {"musica_gobierno_4": gobierno_4, "musica_campana_3": campana_3, "musica_oposicion_3": oposicion_3}


def main():
    for nombre, f in PISTAS.items():
        if not SOLO or nombre in SOLO:
            guardar(nombre, f())


if __name__ == "__main__":
    main()
