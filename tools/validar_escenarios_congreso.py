#!/usr/bin/env python3
"""Congreso de la época de un escenario (sim/escenario_camaras.gd › EscenarioCamaras; docs/ESCENARIOS.md, docs/EPOCAS.md): «congreso»
({senadores, diputados}: el tamaño de cada cámara) y «sin_congreso» (true: se gobierna por decreto). Mismas reglas que GDScript, para
tools/validar_escenarios.py (que lo importa; aquí no se importa validar_escenarios para no hacer un ciclo). Seguridad: enteros de 1 al
tamaño de hoy de cada cámara (hemiciclo de data/leyes.json); los dos campos no van juntos. Con «congreso», los escaños de los partidos y
la bancada propia se miden contra esas cámaras (hemiciclo()).
"""
import json

CLAVES = (("senadores", "total_senadores"), ("diputados", "total_diputados"))


def _entero(v) -> bool:
    return isinstance(v, int) and not isinstance(v, bool) or (isinstance(v, float) and v == v and v not in (float("inf"), float("-inf")) and v == int(v))


def errores(e: dict, hc: dict, err: list) -> None:
    """Errores de «congreso» y «sin_congreso» (los de EscenarioCamaras.errores)."""
    if "sin_congreso" in e and not isinstance(e["sin_congreso"], bool):
        err.append("«sin_congreso» debe ser verdadero o falso")
    if "congreso" not in e:
        return
    c = e["congreso"]
    if e.get("sin_congreso") is True:
        err.append("«congreso» y «sin_congreso» no van juntos")
    if not isinstance(c, dict):
        err.append("«congreso» lleva «senadores» y «diputados»")
        return
    err += [f"«congreso»: campo desconocido «{k}»" for k in c if k not in dict(CLAVES)]
    for k, total in CLAVES:
        if not _entero(c.get(k)) or not 1 <= int(c[k]) <= hc[total]:
            err.append(f"«congreso.{k}» va de 1 a {hc[total]}")


def hemiciclo(e: dict, hc: dict) -> dict:
    """El hemiciclo con las cámaras del escenario (EscenarioCamaras.datos_con); el de hoy si no trae un «congreso» válido."""
    err: list = []
    errores(e, hc, err)
    if err or not isinstance(e.get("congreso"), dict):
        return hc
    return dict(hc, **{total: int(e["congreso"][k]) for k, total in CLAVES})


def autoprueba(validar, base: dict, args: tuple) -> list:
    """Casos malos (deben dar error) y buenos (no deben) de los dos campos (como tests/test_epocas_congreso.gd)."""
    hc = args[4]
    malos = [{"congreso": "20/72"}, {"congreso": {}}, {"congreso": {"senadores": 20}}, {"congreso": {"senadores": 0, "diputados": 72}},
             {"congreso": {"senadores": 20, "diputados": hc["total_diputados"] + 1}}, {"congreso": {"senadores": 2.5, "diputados": 72}},
             {"congreso": {"senadores": True, "diputados": 72}}, {"congreso": {"senadores": 20, "diputados": 72, "jueces": 5}},
             {"sin_congreso": "si"}, {"sin_congreso": 1}, {"sin_congreso": True, "congreso": {"senadores": 20, "diputados": 72}},
             {"congreso": {"senadores": 1, "diputados": 1}}]  # el último: los partidos del juego no caben en cámaras de 1
    buenos = [{"sin_congreso": True}, {"sin_congreso": False}, {"congreso": {"senadores": hc["total_senadores"], "diputados": hc["total_diputados"]}}]
    fallos = []
    for c in malos:
        if not validar(dict(json.loads(json.dumps(base)), **c), *args):
            fallos.append(f"autoprueba del Congreso de la época: {c} no se rechaza")
    for c in buenos:
        err = validar(dict(json.loads(json.dumps(base)), **c), *args)
        if err:
            fallos.append(f"autoprueba del Congreso de la época: {c} se rechaza: {err}")
    return fallos
