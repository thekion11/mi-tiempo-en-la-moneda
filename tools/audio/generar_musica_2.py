#!/usr/bin/env python3
"""Segunda tanda de música ambiente (pedido del dueño del 13-dic-2026: «más música»). Síntesis propia, sin muestras.

Seis bucles sin costura de 43 a 52 s (el doble de largos que los primeros; lo justo para pesar menos de 600 KB entre todos), con el mismo formato que los de generar_musica.py (Ogg Vorbis mono a 22 050 Hz,
la cola del final se suma al principio): dos variantes de gobierno, la etapa previa, Fiestas Patrias (aire de cueca
en 6/8), crisis fiscal y una variante de oposición. Reusa los timbres de generar_musica.py (colchón, punteo, golpe)
y suma cuerda pulsada (Karplus-Strong), marimba, flauta suave, palmas y maraca. No toca las seis pistas anteriores.
Uso: python3 tools/audio/generar_musica_2.py [nombre ...]   (sin nombres, todas; con nombres, solo esas)
"""
import subprocess
import sys
import tempfile
import wave
from pathlib import Path

import numpy as np

sys.path.insert(0, str(Path(__file__).resolve().parent))
from generar_musica import SALIDA, SR, colchon, golpe, nota, paso_bajo, pulsado  # noqa: E402

CALIDAD = ["-b:a", "16k", "-maxrate", "16k"]  # libvorbis administrado: unos 2 KB por segundo, lo mínimo que admite en mono
SOLO = set(sys.argv[1:])
_CACHE = {}


def cuerda(f, vol, dur=1.6, decae=0.996, brillo=0.6):
    """Cuerda pulsada (guitarra o arpa) por Karplus-Strong, afinada exacta con un remuestreo final."""
    n_lazo = max(2, int(round(SR / f)))
    clave = (n_lazo, round(dur, 2), decae, brillo)
    if clave not in _CACHE:
        n = int(SR * dur * 1.1) + n_lazo
        rng = np.random.default_rng(n_lazo)
        y = np.zeros(n)
        ruido = rng.uniform(-1, 1, n_lazo)
        y[:n_lazo] = brillo * ruido + (1 - brillo) * np.convolve(ruido, np.ones(4) / 4, "same")
        for ini in range(n_lazo, n, n_lazo):
            prev = y[ini - n_lazo:ini]
            corrido = np.concatenate(([y[ini - n_lazo - 1] if ini - n_lazo - 1 >= 0 else 0.0], prev[:-1]))
            bloque = decae * 0.5 * (prev + corrido)
            fin = min(n, ini + n_lazo)
            y[ini:fin] = bloque[: fin - ini]
        _CACHE[clave] = y
    y = _CACHE[clave]
    m = int(SR * dur)
    idx = np.arange(m) * (f / (SR / n_lazo))
    x = np.interp(idx, np.arange(len(y)), y)
    t = np.arange(m) / SR
    return vol * x * np.minimum(1.0, (dur - t) / 0.08)


def rasgueo(notas, vol, dur=1.2, abajo=True, sep=0.012):
    """Rasgueo de guitarra: las cuerdas del acorde una tras otra, hacia abajo o hacia arriba."""
    orden = notas if abajo else list(reversed(notas))
    x = np.zeros(int(SR * (dur + sep * len(notas))))
    for k, n in enumerate(orden):
        c = cuerda(nota(n), vol / len(notas) * 1.6, dur, decae=0.993)
        i = int(SR * sep * k)
        x[i:i + len(c)] += c
    return x


def marimba(f, vol, dur=0.7):
    """Lámina de madera: fundamental con caída rápida y el parcial cuarto (×3,93) aún más breve."""
    t = np.arange(int(SR * dur)) / SR
    ataque = np.minimum(1.0, t / 0.002)
    return vol * ataque * (np.exp(-t * 7) * np.sin(2 * np.pi * f * t) + 0.35 * np.exp(-t * 28) * np.sin(2 * np.pi * f * 3.93 * t))


def flauta(f, vol, dur):
    """Voz cantable y suave: senoidal con un poco de segundo armónico, vibrato lento y ataque de soplo."""
    t = np.arange(int(SR * (dur + 0.25))) / SR
    vib = 1 + 0.004 * np.sin(2 * np.pi * 5.0 * t) * np.minimum(1.0, t / 0.4)
    fase = 2 * np.pi * f * np.cumsum(vib) / SR
    env = np.minimum(1.0, t / 0.07) * np.where(t < dur, 1.0, np.exp(-(t - dur) * 14))
    return vol * env * (np.sin(fase) + 0.18 * np.sin(2 * fase))


def _ruido(dur, semilla):
    return np.random.default_rng(semilla).standard_normal(int(SR * dur))


PALMAS = None
MARACA = None


def palmas(vol):
    """Palmas: tres ráfagas de ruido muy juntas y una cola corta, en la banda media."""
    global PALMAS
    if PALMAS is None:
        r = _ruido(0.18, 11)
        r = paso_bajo(r - paso_bajo(r, 700.0), 3200.0)
        t = np.arange(len(r)) / SR
        env = np.zeros_like(t)
        for d in (0.0, 0.009, 0.019):
            env += np.where(t >= d, np.exp(-(t - d) * 160), 0.0)
        env += 0.5 * np.where(t >= 0.019, np.exp(-(t - 0.019) * 28), 0.0)
        PALMAS = r * env / (np.max(np.abs(r * env)) + 1e-9)
    return vol * PALMAS


def maraca(vol):
    """Maraca o shaker: ruido agudo con caída muy rápida."""
    global MARACA
    if MARACA is None:
        r = _ruido(0.09, 17)
        r = r - paso_bajo(r, 3800.0)
        t = np.arange(len(r)) / SR
        MARACA = r * np.minimum(1.0, t / 0.01) * np.exp(-t * 45)
        MARACA /= np.max(np.abs(MARACA)) + 1e-9
    return vol * MARACA


class Bucle:
    """Lienzo de un bucle: compases de largo fijo y una cola que, al cerrar, se suma al principio (sin costura)."""

    def __init__(self, compas, compases):
        self.compas = compas
        self.largo = int(SR * compas * compases)
        self.buf = np.zeros(self.largo + int(SR * 3.0))

    def poner(self, x, seg):
        i = int(seg * SR)
        fin = min(len(self.buf), i + len(x))
        self.buf[i:fin] += x[: fin - i]

    def melodia(self, frases, voz, vol, unidad):
        """frases: (compás de inicio, [(nota MIDI o None, duración en unidades), ...])."""
        for inicio, notas in frases:
            seg = inicio * self.compas
            for n, d in notas:
                if n is not None:
                    self.poner(voz(nota(n), vol, d * unidad), seg)
                seg += d * unidad

    def cerrar(self):
        cola = len(self.buf) - self.largo
        self.buf[:cola] += self.buf[self.largo:]
        x = self.buf[: self.largo]
        x = x * (0.125 / (np.sqrt(np.mean(x ** 2)) + 1e-9))  # misma sonoridad media que las primeras pistas
        return 0.85 * np.tanh(x / 0.85)  # los golpes y palmas que pasen de 0,85 se redondean en vez de recortarse


def _flauta(f, vol, dur):
    return flauta(f, vol, dur)


def _marimba(f, vol, dur):
    return marimba(f, vol, max(0.5, dur))


def _punteo(f, vol, dur):
    return pulsado(f, vol, max(0.6, dur + 0.3))


def gobierno_2():
    """Mi bemol mayor a 80 negras: arpegio de guitarra en corcheas, colchón suave y una flauta en la segunda mitad."""
    negra = 60 / 80
    b = Bucle(4 * negra, 16)
    acordes = [[51, 55, 58, 63], [50, 53, 58, 62], [48, 55, 60, 63], [44, 51, 56, 60],
               [51, 55, 58, 63], [43, 50, 55, 58], [44, 51, 56, 60], [46, 53, 58, 62]]
    figura = [0, 1, 2, 3, 2, 1, 2, 1]
    for c in range(16):
        ac = acordes[c % 8]
        b.poner(colchon([nota(n + 12) for n in ac[1:]], b.compas * 0.98, 0.32, corte=900.0, ataque=1.2), c * b.compas)
        b.poner(colchon([nota(ac[0] - 12)], b.compas * 0.98, 0.3, corte=380.0), c * b.compas)
        for k in range(8):
            b.poner(cuerda(nota(ac[figura[k]] + 12), 0.17 if k % 2 == 0 else 0.12, 1.4), c * b.compas + k * negra / 2)
        if c % 2 == 0:
            b.poner(golpe(0.12, f0=60.0), c * b.compas)
    frase_a = [(None, 2), (70, 1), (72, 1), (74, 3), (70, 1), (72, 2), (70, 2), (68, 4)]  # 4 compases cada frase
    frase_b = [(None, 2), (75, 1), (74, 1), (74, 3), (70, 1), (72, 2), (68, 2), (70, 4)]
    b.melodia([(8, frase_a), (12, frase_b)], _flauta, 0.1, negra)
    return b.cerrar()


def gobierno_3():
    """La mayor a 84 negras: marimba en corcheas con melodía, maraca a contratiempo y bombo suave en 1 y 3."""
    negra = 60 / 84
    b = Bucle(4 * negra, 16)
    acordes = [[57, 61, 64], [54, 57, 61], [50, 54, 57], [52, 56, 59], [57, 61, 64], [49, 52, 56], [50, 54, 57], [52, 56, 59]]
    figura = [0, 2, 1, 2, 0, 2, 1, 2]
    for c in range(16):
        ac = acordes[c % 8]
        t0 = c * b.compas
        b.poner(colchon([nota(n) for n in ac], b.compas * 0.98, 0.22, corte=800.0, ataque=0.5), t0)
        b.poner(colchon([nota(ac[0] - 12)], b.compas * 0.98, 0.3, corte=400.0), t0)
        for k in range(8):
            b.poner(marimba(nota(ac[figura[k]] + 12), 0.15 if k % 2 == 0 else 0.1), t0 + k * negra / 2)
            b.poner(maraca(0.05 if k % 2 else 0.025), t0 + k * negra / 2)
        for g in (0, 2):
            b.poner(golpe(0.14, f0=65.0, dur=0.35), t0 + g * negra)
    frase = [(76, 1), (78, 1), (76, 1), (73, 1), (69, 2), (73, 2), (78, 1), (76, 1), (73, 1), (69, 1), (66, 4),
             (74, 1), (73, 1), (71, 1), (69, 1), (68, 2), (64, 2), (69, 2), (66, 2), (64, 4)]
    frase_2 = [(73, 2), (76, 2), (81, 2), (80, 1), (78, 1), (78, 2), (74, 2), (71, 4), (69, 2), (73, 2), (76, 2),
               (80, 2), (78, 1), (76, 1), (74, 2), (71, 2), (68, 2)]
    b.melodia([(0, frase), (8, frase_2)], _marimba, 0.16, negra)
    return b.cerrar()


def previa():
    """Sol lidio a 120 negras: pizzicatos cortos, celesta que pregunta con saltos y maraca liviana (curiosidad)."""
    negra = 60 / 120
    b = Bucle(4 * negra, 24)
    acordes = [[55, 59, 62, 66], [55, 57, 61, 64], [52, 55, 59, 62], [48, 52, 55, 59]]
    for c in range(24):
        ac = acordes[c % 4]
        t0 = c * b.compas
        b.poner(colchon([nota(n) for n in ac], b.compas * 0.96, 0.16, corte=1100.0, ataque=0.3), t0)
        for k, (i, v) in enumerate([(0, 0.2), (2, 0.12), (1, 0.14), (3, 0.12), (0, 0.16), (2, 0.12), (3, 0.14), (1, 0.12)]):
            if c % 4 == 3 and k == 7:
                continue  # respiro al final de cada vuelta
            b.poner(pulsado(nota(ac[i]), v, dur=0.22, brillo=3.0), t0 + k * negra / 2)
        b.poner(cuerda(nota(ac[0] - 12), 0.25, 1.0), t0)
        b.poner(cuerda(nota(ac[0] - 12), 0.15, 0.8), t0 + 2.5 * negra)
        for k in (1, 3):
            b.poner(maraca(0.04), t0 + k * negra)
    pregunta = [(None, 4), (79, 1), (81, 1), (85, 2), (83, 2), (79, 2), (None, 4)]  # 4 compases cada una
    respuesta = [(None, 4), (88, 1), (85, 1), (81, 2), (83, 2), (79, 2), (None, 4)]
    cierre = [(None, 4), (76, 1), (78, 1), (81, 1), (85, 1), (83, 4), (None, 4)]
    b.melodia([(4, pregunta), (8, respuesta), (16, pregunta), (20, cierre)], _punteo, 0.12, negra)
    return b.cerrar()


def fiestas():
    """Aire de cueca en re mayor, 6/8 con hemiola: rasgueo de guitarra, palmas, bombo legüero y arpa en terceras."""
    corchea = 60 / 112 / 3
    b = Bucle(6 * corchea, 40)
    D, G, A7 = [50, 57, 62, 66], [43, 55, 59, 62], [45, 57, 61, 67]
    frases = [[D, D, A7, A7, A7, A7, D, D], [G, G, D, D, A7, A7, D, D]]
    for c in range(40):
        ac = frases[(c // 8) % 2][c % 8]
        t0 = c * b.compas
        hemiola = c % 2 == 1  # compases pares en 6/8 (1 y 4), impares en 3/4 (1, 3 y 5)
        acentos = (0, 2, 4) if hemiola else (0, 3)
        for k in range(6):
            fuerte = k in acentos
            b.poner(rasgueo(ac, 0.22 if fuerte else 0.1, dur=0.5 if fuerte else 0.3, abajo=fuerte or k % 2 == 0), t0 + k * corchea)
        for k in acentos:
            b.poner(palmas(0.22 if k == 0 else 0.16), t0 + k * corchea)
        b.poner(golpe(0.3, f0=75.0, dur=0.3), t0)
        b.poner(golpe(0.18, f0=90.0, dur=0.2), t0 + (4 if hemiola else 3) * corchea)
        b.poner(maraca(0.04), t0 + 5 * corchea)
    canto_a = [(78, 1), (76, 1), (74, 1), (78, 3), (81, 3), (78, 3), (76, 2), (79, 1), (76, 3), (73, 1), (76, 1), (79, 1),
               (81, 3), (79, 1), (78, 1), (76, 1), (73, 3), (76, 3), (73, 3), (74, 1), (76, 1), (78, 1), (74, 3), (None, 6)]
    canto_b = [(79, 1), (81, 1), (83, 1), (79, 3), (83, 3), (79, 3), (78, 2), (81, 1), (78, 3), (74, 1), (76, 1), (78, 1),
               (81, 3), (79, 2), (76, 1), (73, 3), (76, 1), (79, 1), (76, 1), (73, 3), (74, 3), (78, 3), (74, 6)]
    for f in range(5):
        canto = canto_a if f % 2 == 0 else canto_b
        tercera = [(_tercera_abajo(n), d) for n, d in canto]  # segunda voz en terceras, a lo cueca
        b.melodia([(f * 8, canto)], _punteo, 0.12, corchea)
        b.melodia([(f * 8, tercera)], _punteo, 0.07, corchea)
    return b.cerrar()


def _tercera_abajo(n):
    """Tercera diatónica de re mayor bajo la nota (la segunda voz de la cueca)."""
    if n is None:
        return None
    escala = [1, 2, 4, 6, 7, 9, 11]
    k = escala.index(n % 12)
    baja = escala[(k - 2) % 7]
    return n - ((n % 12 - baja) % 12)


def crisis_fiscal():
    """Do menor a 88 negras: corcheas graves que empujan, colchón oscuro y una figura que baja; inquieta sin alarma."""
    negra = 60 / 88
    b = Bucle(4 * negra, 16)
    acordes = [[48, 51, 55], [44, 48, 51], [41, 44, 48], [43, 47, 50], [48, 51, 55], [46, 51, 55], [44, 48, 51], [43, 46, 50]]
    for c in range(16):
        ac = acordes[c % 8]
        t0 = c * b.compas
        b.poner(colchon([nota(n + 12) for n in ac], b.compas * 0.98, 0.3, corte=700.0, ataque=1.0), t0)
        for k in range(8):
            n = ac[0] - 12 + (12 if k in (3, 7) else 0)
            b.poner(cuerda(nota(n), 0.2 if k % 4 == 0 else 0.12, 0.5, decae=0.99, brillo=0.3), t0 + k * negra / 2)
        b.poner(golpe(0.18, f0=55.0, dur=0.6), t0)
        if c % 2 == 1:
            for k, i in enumerate([2, 1, 0]):
                b.poner(pulsado(nota(ac[i] + 24), 0.07, dur=0.8), t0 + (2 + k * 0.5) * negra)
    linea = [(None, 4), (72, 3), (68, 1), (68, 2), (65, 2), (67, 4), (None, 4), (70, 3), (67, 1), (68, 2), (63, 2), (62, 4)]
    b.melodia([(8, linea)], _flauta, 0.08, negra)
    return b.cerrar()


def oposicion_2():
    """Mi menor a 96 negras: guitarra apagada en corcheas, bombo sincopado, maraca en 2 y 4 y flauta que reclama."""
    negra = 60 / 96
    b = Bucle(4 * negra, 20)
    acordes = [[52, 55, 59], [48, 52, 55, 59], [45, 48, 52], [47, 51, 54], [52, 55, 59], [48, 52, 55], [50, 54, 57], [47, 50, 54]]
    for c in range(20):
        ac = acordes[c % 8]
        t0 = c * b.compas
        b.poner(colchon([nota(n + 12) for n in ac[:3]], b.compas * 0.98, 0.26, corte=850.0, ataque=0.6), t0)
        b.poner(colchon([nota(ac[0] - 12)], b.compas * 0.98, 0.3, corte=400.0), t0)
        for k in range(8):
            n = ac[[0, 1, 2, 1, 0, 2, 1, 2][k] % len(ac)] + 12
            b.poner(cuerda(nota(n), 0.15 if k in (0, 3, 6) else 0.08, 0.35, decae=0.985), t0 + k * negra / 2)
        for g in (0, 1.5, 2.5):
            b.poner(golpe(0.16, f0=62.0, dur=0.35), t0 + g * negra)
        for k in (1, 3):
            b.poner(maraca(0.06), t0 + k * negra)
    reclamo = [(71, 2), (72, 1), (71, 1), (67, 4), (69, 2), (71, 2), (75, 4), (71, 2), (69, 1), (67, 1), (67, 4),
               (66, 4), (None, 4)]
    replica = [(76, 2), (74, 1), (71, 1), (72, 4), (72, 2), (76, 2), (75, 4), (71, 4), (72, 2), (71, 2), (69, 4), (66, 4)]
    b.melodia([(4, reclamo), (12, replica)], _flauta, 0.09, negra)
    return b.cerrar()


def guardar(nombre, x):
    if SOLO and nombre not in SOLO:
        return
    with tempfile.TemporaryDirectory() as d:
        wav = Path(d) / (nombre + ".wav")
        with wave.open(str(wav), "wb") as w:
            w.setnchannels(1)
            w.setsampwidth(2)
            w.setframerate(SR)
            w.writeframes((np.clip(x, -1, 1) * 32767).astype("<i2").tobytes())
        ogg = SALIDA / (nombre + ".ogg")
        subprocess.run(["ffmpeg", "-y", "-loglevel", "error", "-i", str(wav), "-c:a", "libvorbis", *CALIDAD, str(ogg)], check=True)
        print(ogg, round(len(x) / SR, 1), "s", ogg.stat().st_size // 1024, "KB")


PISTAS = {"musica_gobierno_2": gobierno_2, "musica_gobierno_3": gobierno_3, "musica_previa": previa,
          "musica_fiestas": fiestas, "musica_crisis_fiscal": crisis_fiscal, "musica_oposicion_2": oposicion_2}


def main():
    for nombre, f in PISTAS.items():
        if not SOLO or nombre in SOLO:
            guardar(nombre, f())


if __name__ == "__main__":
    main()
