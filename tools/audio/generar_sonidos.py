#!/usr/bin/env python3
"""Genera los efectos de sonido de game/audio/*.wav (síntesis propia: senoidales con envolvente y ruido filtrado; sin muestras de terceros).
Uso: python3 tools/audio/generar_sonidos.py [nombre ...]   (sin nombres, todos; con nombres, solo esos)"""
import math
import sys
import random
import struct
import wave
from pathlib import Path

SR = 22050
SALIDA = Path(__file__).resolve().parents[2] / "game" / "audio"


def tono(f, dur, vol=0.4, decay=6.0, arm=None):
    out = []
    for i in range(int(SR * dur)):
        t = i / SR
        env = math.exp(-decay * t) * min(1.0, i / (SR * 0.004))
        v = math.sin(2 * math.pi * f * t) + (0.4 * math.sin(2 * math.pi * f * arm * t) if arm else 0.0)
        out.append(vol * env * v)
    return out


def mezcla(*seqs):
    r = [0.0] * max(len(s) for s in seqs)
    for s in seqs:
        for i, x in enumerate(s):
            r[i] += x
    return r


def secuencia(partes):
    out = []
    for s, pausa in partes:
        out += s + [0.0] * int(SR * pausa)
    return out


def ruido(dur, vol=0.3, decay=20.0, lp=0.3):
    random.seed(7)
    y, out = 0.0, []
    for i in range(int(SR * dur)):
        y += (random.uniform(-1, 1) - y) * lp
        out.append(vol * y * math.exp(-decay * i / SR))
    return out


def metal(f, dur, vol=0.35, ataque=0.03, caida=2.5):
    """Bronce sintetizado (fanfarria): armónicos 1 a 6 con ataque breve y caída lenta, y un vibrato leve."""
    out = []
    for i in range(int(SR * dur)):
        t = i / SR
        env = min(1.0, t / ataque) * math.exp(-caida * t)
        ff = f * (1 + 0.004 * math.sin(2 * math.pi * 5.5 * t))
        v = sum(math.sin(2 * math.pi * ff * k * t) / (k ** 1.3) for k in range(1, 7))
        out.append(vol * env * v)
    return out


def multitud(dur, vol=0.5):
    """Multitud lejana (ítem 69): muchas «voces» de ruido filtrado con su propio vaivén, una oleada que crece y cae, y aplausos sueltos."""
    rng = random.Random(11)
    n = int(SR * dur)
    out = [0.0] * n
    for _ in range(14):
        lp, fase, vel = rng.uniform(0.04, 0.12), rng.uniform(0, 6.28), rng.uniform(1.5, 4.0)
        y = 0.0
        for i in range(n):
            y += (rng.uniform(-1, 1) - y) * lp
            out[i] += y * (0.6 + 0.4 * math.sin(2 * math.pi * vel * i / SR + fase))
    for _ in range(40):  # aplausos: chasquidos cortos y agudos
        i0 = int(rng.uniform(0.15, 0.8) * n)
        for k in range(int(SR * 0.012)):
            if i0 + k < n:
                out[i0 + k] += rng.uniform(-1, 1) * 0.9 * math.exp(-k / (SR * 0.003))
    for i in range(n):
        t = i / n
        out[i] *= vol * min(1.0, t / 0.25) * min(1.0, (1 - t) / 0.35)
    return out


def barrido(f0, f1, dur, vol=0.3, decay=8.0):
    """Barrido de frecuencia (f0 a f1) con envolvente suave: el «whoosh» de un panel que se abre."""
    out, fase = [], 0.0
    for i in range(int(SR * dur)):
        t = i / SR
        f = f0 + (f1 - f0) * (t / dur)
        fase += 2 * math.pi * f / SR
        env = math.sin(math.pi * min(1.0, t / dur)) * math.exp(-decay * t * 0.2)
        out.append(vol * env * math.sin(fase))
    return out


def soplo(dur, vol=0.3, lp_ini=0.05, lp_fin=0.5, semilla=3):
    """Ruido que se aclara (filtro que se abre) con forma de campana: aire, papel o carta que pasa."""
    rng = random.Random(semilla)
    y, out, n = 0.0, [], int(SR * dur)
    for i in range(n):
        lp = lp_ini + (lp_fin - lp_ini) * i / n
        y += (rng.uniform(-1, 1) - y) * lp
        out.append(vol * y * math.sin(math.pi * i / n))
    return out


def guardar(nombre, datos):
    if SOLO and nombre not in SOLO:
        return
    m = max(0.001, max(abs(x) for x in datos))
    with wave.open(str(SALIDA / f"{nombre}.wav"), "w") as w:
        w.setnchannels(1)
        w.setsampwidth(2)
        w.setframerate(SR)
        w.writeframes(b"".join(struct.pack("<h", int(max(-1, min(1, x / m * 0.8)) * 32000)) for x in datos))


SOLO = set(sys.argv[1:])


def main() -> None:
    SALIDA.mkdir(parents=True, exist_ok=True)
    guardar("toque", tono(660, 0.07, decay=40))
    guardar("jugar", mezcla(ruido(0.22, 0.5, decay=14, lp=0.15), tono(220, 0.22, 0.25, decay=12, arm=2)))
    guardar("exito", secuencia([(tono(523, 0.12, decay=10), 0.0), (tono(659, 0.12, decay=10), 0.0), (tono(784, 0.3, decay=7), 0.0)]))
    guardar("alerta", secuencia([(tono(330, 0.14, 0.5, decay=9), 0.02), (tono(247, 0.28, 0.5, decay=6), 0.0)]))
    guardar("evento", mezcla(tono(880, 0.5, 0.4, decay=5, arm=2.0), tono(1320, 0.5, 0.15, decay=6)))
    guardar("decision", secuencia([(tono(440, 0.09, decay=14), 0.0), (tono(587, 0.14, decay=10), 0.0)]))
    guardar("turno", secuencia([(tono(392, 0.1, decay=9), 0.0), (tono(494, 0.1, decay=9), 0.0), (tono(392, 0.2, decay=6), 0.0)]))
    guardar("error", tono(180, 0.18, 0.5, decay=14, arm=1.5))
    # Ítems 206 y 207 de MEJORAS_PRUEBA_03DIC: pluma de la firma (roce de ruido agudo en tres trazos) y mazo de la votación (dos golpes graves)
    guardar("pluma", secuencia([(ruido(0.16, 0.4, decay=8, lp=0.7), 0.04), (ruido(0.12, 0.35, decay=10, lp=0.7), 0.03), (ruido(0.22, 0.4, decay=6, lp=0.7), 0.0)]))
    guardar("mazo", secuencia([(mezcla(tono(110, 0.18, 0.6, decay=22, arm=2.7), ruido(0.05, 0.5, decay=60, lp=0.2)), 0.12), (mezcla(tono(110, 0.3, 0.7, decay=16, arm=2.7), ruido(0.06, 0.6, decay=50, lp=0.2)), 0.0)]))

    # Ítem 50: ley aprobada (campana brillante que sube a la octava) y ley rechazada (caída menor con zumbido grave), distintos de exito y error
    guardar("ley_aprobada", secuencia([(tono(523, 0.1, decay=12, arm=2.0), 0.0), (tono(659, 0.1, decay=12, arm=2.0), 0.0), (tono(784, 0.1, decay=12, arm=2.0), 0.0),
                                       (mezcla(tono(1047, 0.6, 0.4, decay=4.5, arm=2.76), tono(523, 0.6, 0.25, decay=4), tono(659, 0.6, 0.18, decay=4)), 0.0)]))
    guardar("ley_rechazada", secuencia([(tono(392, 0.16, 0.45, decay=8, arm=1.5), 0.02), (tono(311, 0.16, 0.45, decay=8, arm=1.5), 0.02),
                                        (mezcla(tono(233, 0.5, 0.5, decay=5, arm=1.5), tono(117, 0.5, 0.3, decay=5, arm=3.0)), 0.0)]))
    # Ítem 54: fanfarria corta del cambio de mando (sol - do - mi - sol en bronce, acorde final sostenido)
    guardar("fanfarria", secuencia([(metal(392, 0.16, caida=6), 0.0), (metal(523, 0.16, caida=6), 0.0), (metal(659, 0.16, caida=6), 0.0),
                                    (mezcla(metal(784, 1.1, 0.4, caida=2.2), metal(523, 1.1, 0.3, caida=2.2), metal(392, 1.1, 0.25, caida=2.2)), 0.0)]))
    # Ítem 69: multitud lejana en las giras a terreno y las visitas de Estado
    guardar("multitud", multitud(1.8))
    # Fondo Audiovisual, punto 5 (15-dic-2026): inicio de una crisis (aviso de «última hora»: dos tonos que bajan sobre un golpe grave y un
    # roce de ruido que crece) y logro (campanillas que suben a la doble octava, más agudas y breves que exito y ley_aprobada).
    guardar("crisis", mezcla(secuencia([(tono(740, 0.16, 0.45, decay=7, arm=2.0), 0.03), (tono(554, 0.16, 0.45, decay=7, arm=2.0), 0.03),
                                        (tono(415, 0.45, 0.45, decay=4.5, arm=2.0), 0.0)]),
                             tono(73, 0.9, 0.55, decay=4, arm=2.0), ruido(0.9, 0.18, decay=3, lp=0.08)))
    guardar("logro", mezcla(secuencia([(tono(784, 0.08, 0.35, decay=14, arm=2.76), 0.0), (tono(988, 0.08, 0.35, decay=14, arm=2.76), 0.0),
                                       (tono(1175, 0.08, 0.35, decay=14, arm=2.76), 0.0), (tono(1568, 0.55, 0.4, decay=5, arm=2.76), 0.0)]),
                            secuencia([(tono(392, 0.24, 0.0), 0.0), (tono(784, 0.55, 0.22, decay=4), 0.0)])))

    # §R11 (22-dic-2026): sonidos de acciones frecuentes que no tenían uno propio.
    # panel: abrir un panel (un soplo breve y un barrido suave hacia arriba); carta: robar o repartir (golpe de papel corto).
    guardar("panel", mezcla(soplo(0.16, 0.35, 0.04, 0.35, 5), barrido(300, 520, 0.16, 0.12)))
    guardar("carta", mezcla(soplo(0.09, 0.5, 0.3, 0.8, 9), tono(1800, 0.03, 0.1, decay=80)))
    # encuesta: dos tics que suben (una barra del gráfico que crece) sobre un roce de papel.
    guardar("encuesta", mezcla(secuencia([(tono(1046, 0.06, 0.3, decay=30), 0.05), (tono(1318, 0.12, 0.3, decay=20), 0.0)]), soplo(0.22, 0.12, 0.2, 0.6, 13)))
    # pagina: pasar la página del diario (dos roces de papel, el segundo más largo).
    guardar("pagina", secuencia([(soplo(0.08, 0.35, 0.3, 0.9, 17), 0.02), (soplo(0.22, 0.45, 0.15, 0.7, 19), 0.0)]))
    # camara: obturador de prensa (dos clics y un roce): spots y entrevistas.
    guardar("camara", secuencia([(mezcla(ruido(0.025, 0.6, decay=150, lp=0.9), tono(2400, 0.02, 0.2, decay=120)), 0.05),
                                 (mezcla(ruido(0.03, 0.5, decay=120, lp=0.8), tono(1800, 0.03, 0.15, decay=100)), 0.0)]))
    # urna: el voto que cae en la urna (roce de papel y un golpe de madera hueco).
    guardar("urna", secuencia([(soplo(0.14, 0.3, 0.2, 0.7, 23), 0.0), (mezcla(tono(180, 0.25, 0.5, decay=18, arm=2.3), ruido(0.04, 0.4, decay=70, lp=0.25)), 0.0)]))
    # monedas: presupuesto y caja (tres tintineos metálicos desparejos).
    guardar("monedas", secuencia([(tono(2637, 0.1, 0.3, decay=25, arm=1.5), 0.03), (tono(3136, 0.08, 0.25, decay=30, arm=1.5), 0.02),
                                  (tono(2794, 0.16, 0.3, decay=18, arm=1.5), 0.0)]))

    # Ítem 50 del plan de la semana del 29-dic: sonidos propios de las inauguraciones.
    # campanilla: la campana de la escuela («Tocar la campana»): tres golpes de campana de mano (parciales inarmónicos de campana).
    def campana(f, dur, vol):
        return mezcla(tono(f, dur, vol, decay=3.5), tono(f * 2.76, dur, vol * 0.45, decay=6), tono(f * 5.4, dur, vol * 0.25, decay=10),
                      tono(f * 8.93, dur, vol * 0.12, decay=16))
    guardar("campanilla", secuencia([(campana(1320, 0.32, 0.4), 0.0), (campana(1320, 0.32, 0.4), 0.0), (campana(1320, 1.1, 0.45), 0.0)]))
    # tren: un tren que llega al andén: zumbido del motor eléctrico que baja al frenar, el golpe de las ruedas en las juntas (ta-tan) que
    # se espacia, y un aviso de dos tonos (genérico, no el de ninguna red real) al abrir las puertas.
    n = int(SR * 2.6)
    motor = [0.22 * math.sin(2 * math.pi * (520 - 180 * i / n) * (i / SR)) * min(1.0, i / (SR * 0.3)) * (1 - i / n) for i in range(n)]
    juntas, t = [], 0.0
    for paso in (0.20, 0.22, 0.26, 0.30, 0.36, 0.44):
        juntas += [(mezcla(ruido(0.05, 0.5, decay=70, lp=0.35), tono(95, 0.06, 0.4, decay=60)), 0.07),
                   (mezcla(ruido(0.05, 0.45, decay=70, lp=0.35), tono(90, 0.06, 0.35, decay=60)), paso)]
    rodar = secuencia(juntas)
    aviso = secuencia([(tono(0, 0.0), 2.6), (tono(659, 0.28, 0.35, decay=3, arm=2.0), 0.02), (tono(523, 0.5, 0.35, decay=2.5, arm=2.0), 0.0)])
    guardar("tren", mezcla(motor, rodar, ruido(2.6, 0.12, decay=0.6, lp=0.05), aviso))
    # bus: un bus que llega al paradero: motor que baja de vueltas (fundamental grave con armónicos de unos 160 a 575 Hz y un latido de
    # pistones, para que se oiga en el parlante de un teléfono), el soplo del freno de aire y dos toques cortos de bocina.
    m = int(SR * 1.5)
    rugido = []
    for i in range(m):
        t, u = i / SR, i / m
        f0 = 115 - 35 * u
        lat = 0.65 + 0.35 * math.sin(2 * math.pi * (14 - 5 * u) * t)  # latido de los pistones
        v = sum(math.sin(2 * math.pi * f0 * k * t) / k ** 0.8 for k in (1, 2, 3, 4, 5))
        rugido.append(0.22 * v * lat * min(1.0, i / (SR * 0.15)) * (1 - 0.5 * u))
    freno = secuencia([(tono(0, 0.0), 1.3), (soplo(0.5, 0.5, 0.5, 0.95, 29), 0.0)])
    bocina = secuencia([(tono(0, 0.0), 1.85), (mezcla(tono(392, 0.13, 0.35, decay=4, arm=1.26), tono(494, 0.13, 0.25, decay=4)), 0.06),
                        (mezcla(tono(392, 0.2, 0.35, decay=4, arm=1.26), tono(494, 0.2, 0.25, decay=4)), 0.0)])
    guardar("bus", mezcla(rugido, ruido(1.5, 0.18, decay=0.9, lp=0.25), freno, bocina))


if __name__ == "__main__":
    main()
