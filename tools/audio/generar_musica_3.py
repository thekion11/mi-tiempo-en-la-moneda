#!/usr/bin/env python3
"""Tercera tanda de música (Fondo de Fomento Audiovisual, punto 5 de 06-cambios-al-juego-para-postular.md, 15-dic-2026).

Síntesis propia y reproducible (numpy + ffmpeg con libvorbis), sin muestras ni música de terceros. PROVISORIA hasta tener
compositor. Cuatro bucles sin costura de 44 a 50 s, tono de política y noticiero, sobrios:
- musica_inicio: pantalla de inicio y configuración (re menor, i - VI - III - VII, pulso de noticiero y bronces suaves).
- musica_campana_2: variante de la campaña que rota con musica_campana (re mayor, marcha liviana con palmas y flauta).
- musica_crisis: crisis activa (sala de crisis, crisis de gabinete, crisis con cuenta regresiva, aprobación bajo el umbral):
  semicorcheas graves, reloj y timbal; urgente sin alarma.
- musica_plebiscito: campaña de un plebiscito o consulta (sol mayor con giro menor: el «Sí» y el «No» en la misma frase).
Mismo formato que generar_musica_2.py (Ogg Vorbis mono a 22 050 Hz y 16 kb/s, sonoridad media nivelada por Bucle.cerrar).
Uso: python3 tools/audio/generar_musica_3.py [nombre ...]   (sin nombres, todas; con nombres, solo esas)
"""
import subprocess
import sys
import tempfile
import wave
from pathlib import Path

import numpy as np

sys.path.insert(0, str(Path(__file__).resolve().parent))
from generar_musica import SALIDA, SR, colchon, golpe, nota, paso_bajo, pulsado, tic  # noqa: E402
from generar_musica_2 import CALIDAD, Bucle, cuerda, flauta, maraca, marimba, palmas  # noqa: E402

SOLO = set(sys.argv[1:])


def bronce(f, vol, dur):
    """Bronce suave (corno lejano): armónicos 1 a 5 con ataque lento, filtrado, y una caída breve al soltar."""
    t = np.arange(int(SR * (dur + 0.3))) / SR
    env = np.minimum(1.0, t / 0.09) * np.where(t < dur, 1.0, np.exp(-(t - dur) * 10))
    fase = 2 * np.pi * f * t * (1 + 0.002 * np.sin(2 * np.pi * 4.8 * t))
    x = sum(np.sin(k * fase) / (k ** 1.6) for k in range(1, 6))
    return vol * paso_bajo(x * env, 1600.0)


def caja(vol):
    """Redoblante apagado (escobilla): ruido de banda media con caída corta."""
    r = np.random.default_rng(23).standard_normal(int(SR * 0.16))
    r = paso_bajo(r - paso_bajo(r, 900.0), 5000.0)
    t = np.arange(len(r)) / SR
    x = r * np.exp(-t * 30)
    return vol * x / (np.max(np.abs(x)) + 1e-9)


def _bronce(f, vol, dur):
    return bronce(f, vol, dur)


def _flauta(f, vol, dur):
    return flauta(f, vol, dur)


def _marimba(f, vol, dur):
    return marimba(f, vol, max(0.5, dur))


def inicio():
    """Re menor a 84 negras: corcheas graves de cuerda apagada (el pulso del noticiero), colchón y bronces que anuncian."""
    negra = 60 / 84
    b = Bucle(4 * negra, 16)
    acordes = [[50, 53, 57], [46, 50, 53], [53, 57, 60], [48, 52, 55]]  # Dm - Bb - F - C
    for c in range(16):
        ac = acordes[c % 4]
        t0 = c * b.compas
        b.poner(colchon([nota(n + 12) for n in ac], b.compas * 0.98, 0.26, corte=850.0, ataque=0.9), t0)
        b.poner(colchon([nota(ac[0] - 12)], b.compas * 0.98, 0.3, corte=380.0), t0)
        for k in range(8):
            n = ac[0] - 12 + (7 if k in (3, 6) else 0)
            b.poner(cuerda(nota(n), 0.17 if k % 4 == 0 else 0.1, 0.4, decae=0.985, brillo=0.35), t0 + k * negra / 2)
        b.poner(golpe(0.16 if c % 4 == 0 else 0.1, f0=58.0, dur=0.6), t0)
        if c % 2 == 1:
            b.poner(pulsado(nota(ac[2] + 24), 0.05, dur=1.2), t0 + 3 * negra)
    anuncio = [(62, 1), (69, 1), (69, 2), (67, 1), (65, 1), (64, 2), (65, 1), (67, 1), (69, 4), (None, 2),
               (62, 1), (69, 1), (72, 2), (70, 1), (69, 1), (67, 4), (None, 4)]  # 6 compases
    respuesta = [(77, 2), (76, 1), (74, 1), (72, 4), (74, 2), (72, 1), (70, 1), (69, 4), (70, 2), (69, 2), (67, 2), (65, 2), (64, 2), (62, 4)]
    b.melodia([(2, anuncio)], _bronce, 0.09, negra)
    b.melodia([(9, respuesta)], _flauta, 0.075, negra)
    return b.cerrar()


def campana_2():
    """Re mayor a 100 negras: guitarra en corcheas, palmas en 2 y 4, bombo y una flauta optimista (calle, puerta a puerta)."""
    negra = 60 / 100
    b = Bucle(4 * negra, 20)
    acordes = [[50, 54, 57, 62], [45, 52, 57, 61], [47, 54, 59, 62], [43, 50, 55, 59],
               [50, 54, 57, 62], [42, 49, 54, 57], [43, 50, 55, 59], [45, 52, 57, 61]]
    figura = [0, 2, 1, 3, 2, 1, 3, 2]
    for c in range(20):
        ac = acordes[c % 8]
        t0 = c * b.compas
        b.poner(colchon([nota(n + 12) for n in ac[1:]], b.compas * 0.98, 0.2, corte=900.0, ataque=0.5), t0)
        b.poner(colchon([nota(ac[0] - 12)], b.compas * 0.98, 0.28, corte=400.0), t0)
        for k in range(8):
            b.poner(cuerda(nota(ac[figura[k]] + 12), 0.15 if k % 2 == 0 else 0.09, 0.9, decae=0.992), t0 + k * negra / 2)
        for g in (0, 2.5):
            b.poner(golpe(0.15, f0=66.0, dur=0.35), t0 + g * negra)
        for k in (1, 3):
            b.poner(palmas(0.12), t0 + k * negra)
        b.poner(maraca(0.035), t0 + 3.5 * negra)
    frase = [(74, 1), (76, 1), (78, 2), (81, 2), (78, 2), (76, 1), (74, 1), (76, 2), (73, 4),
             (71, 1), (73, 1), (74, 2), (78, 2), (76, 2), (74, 2), (73, 2), (74, 4), (None, 4)]
    frase_2 = [(81, 2), (78, 1), (76, 1), (78, 2), (74, 2), (79, 2), (78, 1), (76, 1), (74, 4),
               (76, 1), (78, 1), (79, 2), (78, 2), (76, 2), (73, 2), (74, 6), (None, 2)]
    b.melodia([(4, frase), (12, frase_2)], _flauta, 0.09, negra)
    return b.cerrar()


def crisis():
    """Mi menor a 104 negras: semicorcheas graves que empujan, reloj en corcheas, colchón con segunda menor y timbal cada 2 compases."""
    negra = 60 / 104
    b = Bucle(4 * negra, 20)
    acordes = [[52, 55, 59], [48, 52, 55], [45, 48, 52], [47, 51, 54], [52, 55, 59], [53, 57, 60], [45, 48, 52], [47, 50, 54]]
    for c in range(20):
        ac = acordes[c % 8]
        t0 = c * b.compas
        b.poner(colchon([nota(n + 12) for n in ac] + [nota(ac[0] + 13)], b.compas * 0.98, 0.24, corte=650.0, ataque=1.4), t0)
        for k in range(16):
            n = ac[0] - 12 + (12 if k % 8 == 6 else 0)
            b.poner(cuerda(nota(n), 0.13 if k % 4 == 0 else 0.07, 0.22, decae=0.98, brillo=0.3), t0 + k * negra / 4)
        for k in range(8):
            b.poner(tic(0.05 if k % 2 == 0 else 0.025), t0 + k * negra / 2)
        if c % 2 == 0:
            b.poner(golpe(0.2, f0=52.0, dur=0.8), t0)
            b.poner(golpe(0.12, f0=52.0, dur=0.5), t0 + 2.5 * negra)
    llamada = [(None, 2), (71, 2), (72, 3), (71, 1), (69, 4), (None, 4), (71, 2), (74, 3), (72, 1), (71, 4), (None, 2)]  # 7 compases
    b.melodia([(5, llamada), (13, llamada)], _bronce, 0.07, negra)
    return b.cerrar()


def plebiscito():
    """Sol mayor a 96 negras con giro a mi menor: marimba en corcheas, escobilla en 2 y 4, bombo y una melodía que pregunta y responde."""
    negra = 60 / 96
    b = Bucle(4 * negra, 20)
    acordes = [[55, 59, 62], [52, 55, 59], [48, 52, 55], [50, 54, 57], [55, 59, 62], [47, 50, 54], [48, 52, 55], [50, 54, 57, 60]]
    figura = [0, 1, 2, 1, 0, 2, 1, 2]
    for c in range(20):
        ac = acordes[c % 8]
        t0 = c * b.compas
        b.poner(colchon([nota(n) for n in ac[:3]], b.compas * 0.98, 0.22, corte=800.0, ataque=0.6), t0)
        b.poner(colchon([nota(ac[0] - 12)], b.compas * 0.98, 0.3, corte=400.0), t0)
        for k in range(8):
            b.poner(marimba(nota(ac[figura[k] % len(ac)] + 12), 0.12 if k % 2 == 0 else 0.08), t0 + k * negra / 2)
        for g in (0, 2):
            b.poner(golpe(0.15, f0=62.0, dur=0.35), t0 + g * negra)
        for k in (1, 3):
            b.poner(caja(0.09), t0 + k * negra)
    pregunta = [(74, 1), (76, 1), (79, 2), (78, 2), (74, 2), (76, 4), (71, 4), (72, 2), (74, 2), (76, 2), (72, 2), (74, 8)]  # 8 compases
    respuesta = [(79, 1), (78, 1), (76, 2), (74, 2), (71, 2), (72, 4), (76, 4), (74, 2), (72, 2), (71, 2), (69, 2), (67, 8)]
    b.melodia([(2, pregunta)], _flauta, 0.085, negra)
    b.melodia([(11, respuesta)], _bronce, 0.08, negra)
    return b.cerrar()


EXACTO = ["-fflags", "+bitexact", "-flags:a", "+bitexact", "-serial_offset", "7"]  # mismo archivo byte a byte en cada corrida


def guardar(nombre, x):
    """PCM de 16 bits a Ogg Vorbis con ffmpeg; imprime duración, peso y sonoridad media (RMS en dBFS) para nivelar."""
    with tempfile.TemporaryDirectory() as d:
        wav = Path(d) / (nombre + ".wav")
        with wave.open(str(wav), "wb") as w:
            w.setnchannels(1)
            w.setsampwidth(2)
            w.setframerate(SR)
            w.writeframes((np.clip(x, -1, 1) * 32767).astype("<i2").tobytes())
        ogg = SALIDA / (nombre + ".ogg")
        subprocess.run(["ffmpeg", "-y", "-loglevel", "error", "-i", str(wav), "-c:a", "libvorbis", *CALIDAD, *EXACTO, str(ogg)], check=True)
        rms = 20 * np.log10(np.sqrt(np.mean(x ** 2)) + 1e-12)
        print(ogg, round(len(x) / SR, 1), "s", ogg.stat().st_size // 1024, "KB", round(rms, 1), "dBFS")


PISTAS = {"musica_inicio": inicio, "musica_campana_2": campana_2, "musica_crisis": crisis, "musica_plebiscito": plebiscito}


def main():
    for nombre, f in PISTAS.items():
        if not SOLO or nombre in SOLO:
            guardar(nombre, f())


if __name__ == "__main__":
    main()
