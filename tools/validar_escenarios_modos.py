#!/usr/bin/env python3
"""Modos de época de un escenario (sim/escenario_modos.gd › EscenarioModos; docs/ESCENARIOS.md «Modos», docs/EPOCAS.md): «jugador»
({partido, nombre?}), «rival» ({nombre, partido?, estilo?, cargo?}) e «historia_siguiente» (texto). Mismas reglas que GDScript, para
tools/validar_escenarios.py (que lo importa; aquí no se importa validar_escenarios para no hacer un ciclo: recibe su revisión de textos).
También guarda dias_etapa, que validar_escenarios.py usa para los eventos propios (se movió aquí por el límite de 450 líneas).
"""
import json

CAMPOS = (("jugador", ("partido", "nombre", "cargo", "resena"), True), ("rival", ("nombre", "partido", "estilo", "cargo"), False))


def dias_etapa(leyes: dict, etapa) -> int:
    """Tope de «dia_objetivo» por etapa (EscenarioEventos.dias_etapa): previa, campaña con segunda vuelta, gobierno u oposición (el mandato)."""
    h = leyes["hemiciclo"]
    if etapa == "previa":
        return leyes.get("etapa_previa", {}).get("semanas", 0) * h["dias_por_turno"]
    if etapa == "campana":
        return (h["semanas_campana"] + h.get("semanas_balotaje", 0)) * h["dias_por_turno"]
    return h["duracion_mandato_dias"]


def errores(e: dict, final: dict, reglas: dict, texto, err: list) -> None:
    """Errores de «jugador», «rival» e «historia_siguiente» con los partidos finales del escenario (`final`: id -> partido). `texto` es
    validar_escenarios._texto (motivo o "")."""
    for campo, claves, partido_obligatorio in CAMPOS:
        if campo not in e:
            continue
        c = e[campo]
        if not isinstance(c, dict):
            err.append(f"«{campo}» debe ser un objeto")
            continue
        err += [f"«{campo}»: campo desconocido «{k}»" for k in c if k not in claves]
        if (partido_obligatorio or "partido" in c) and not (isinstance(c.get("partido"), str) and c["partido"] in final):
            err.append(f"«{campo}.partido» debe ser un partido del escenario")
        m = texto(c.get("nombre"), reglas["max_alias"], reglas, campo == "rival" or c.get("nombre") is not None)  # si está, no en blanco (None = no está)
        if m:
            err.append(f"«{campo}.nombre» {m}")
        if campo == "jugador":  # figuras de las épocas (EpocaFiguras): quién era y una reseña
            for k, tope in (("cargo", "max_cargo_jugador"), ("resena", "max_resena_jugador")):
                m = texto(c.get(k), reglas[tope], reglas, c.get(k) is not None)
                if m:
                    err.append(f"«jugador.{k}» {m}")
        if campo == "rival":
            m = texto(c.get("estilo"), reglas["max_texto_evento"], reglas, False)
            if m:
                err.append(f"«rival.estilo» {m}")
            m = texto(c.get("cargo"), reglas["max_cargo_jugador"], reglas, c.get("cargo") is not None)
            if m:
                err.append(f"«rival.cargo» {m}")
    if "historia_siguiente" in e:
        m = texto(e["historia_siguiente"], reglas["max_historia_siguiente"], reglas)
        if m:
            err.append(f"«historia_siguiente» {m}")


def autoprueba(validar, base: dict, argumentos: tuple) -> list:
    """Pruebas negativas y positivas de los modos (las mismas de tests/test_epocas_modos.gd): `validar(e, *argumentos)` es
    validar_escenarios.validar y `base`, un escenario válido."""
    pid = base.get("partidos", {}).get("agregar", [{}])[0].get("id") if base.get("partidos", {}).get("agregar") else "frente_tradicion"
    malos = [{"jugador": "x"}, {"jugador": {}}, {"jugador": {"partido": "no_existe"}}, {"jugador": {"partido": 3}}, {"jugador": {"partido": pid, "edad": 70}},
             {"jugador": {"partido": pid, "nombre": "x" * 61}}, {"jugador": {"partido": pid, "nombre": "<b>Rey</b>"}}, {"jugador": {"partido": pid, "nombre": 5}},
             {"rival": []}, {"rival": {}}, {"rival": {"nombre": ""}}, {"rival": {"nombre": "Ana", "partido": "no_existe"}}, {"rival": {"nombre": "Ana", "partido": None}},
             {"rival": {"nombre": "Ana", "estilo": "x" * 321}}, {"rival": {"nombre": "Ana", "voto": 40}}, {"rival": {"nombre": "Ana", "cargo": ""}}, {"rival": {"nombre": "Ana", "cargo": "x" * 81}}, {"rival": {"nombre": "http://x"}},
             {"jugador": {"partido": pid, "nombre": "   "}}, {"jugador": {"partido": pid, "nombre": "\u3000"}}, {"jugador": {"partido": pid, "nombre": "\u00a0 "}},
             {"rival": {"nombre": "\u3000\u00a0"}}, {"historia_siguiente": "\u2003"},
             {"jugador": {"partido": pid, "cargo": "x" * 81}}, {"jugador": {"partido": pid, "cargo": "  "}}, {"jugador": {"partido": pid, "cargo": 3}},
             {"jugador": {"partido": pid, "resena": "x" * 321}}, {"jugador": {"partido": pid, "resena": "ver <b>"}}, {"jugador": {"partido": pid, "resena": ""}},
             {"historia_siguiente": ""}, {"historia_siguiente": 3}, {"historia_siguiente": "x" * 321}, {"historia_siguiente": "ver [aquí]"}]
    buenos = [{"jugador": {"partido": pid}}, {"jugador": {"partido": pid, "nombre": "Patricio Aylwin Azócar"}}, {"rival": {"nombre": "Ana Pérez"}},
              {"rival": {"nombre": "Ana Pérez", "partido": pid, "estilo": "Gobierno de acuerdos."}},
              {"rival": {"nombre": "Ana Pérez", "partido": pid, "cargo": "Independiente, apoyada por dos partidos"}}, {"historia_siguiente": "Después vino otro gobierno."},
              {"jugador": {"partido": pid}, "rival": {"nombre": "Ana Pérez", "partido": pid}, "historia_siguiente": "Siguió la historia."},
              {"jugador": {"partido": pid, "nombre": "Ana Pérez", "cargo": "Senadora", "resena": "Fue senadora por Santiago."}}]
    fallos = []
    for c in malos:
        if not validar(dict(json.loads(json.dumps(base)), **c), *argumentos):
            fallos.append(f"autoprueba de modos: {str(c)[:80]} no se rechaza")
    for c in buenos:
        err = validar(dict(json.loads(json.dumps(base)), **c), *argumentos)
        if err:
            fallos.append(f"autoprueba de modos: {str(c)[:80]} se rechaza: {err}")
    return fallos
