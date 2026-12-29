#!/usr/bin/env python3
"""Congreso de la época de un escenario (sim/escenario_camaras.gd › EscenarioCamaras; docs/ESCENARIOS.md, docs/EPOCAS.md): «congreso»
({senadores, diputados}: el tamaño de cada cámara) y «sin_congreso» (true: se gobierna por decreto). Mismas reglas que GDScript, para
tools/validar_escenarios.py (que lo importa; aquí no se importa validar_escenarios para no hacer un ciclo). Seguridad: enteros de 1 al
tamaño de hoy de cada cámara (hemiciclo de data/leyes.json); los dos campos no van juntos. Con «congreso», los escaños de los partidos y
la bancada propia se miden contra esas cámaras (hemiciclo()).
"""
import json

CLAVES = (("senadores", "total_senadores"), ("diputados", "total_diputados"))
INST = "institucionales"  # senadores no electos (designados y vitalicios 1990-2006; EscenarioCamaras.INST)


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
    err += [f"«congreso»: campo desconocido «{k}»" for k in c if k not in dict(CLAVES) and k != INST]
    for k, total in CLAVES:
        if not _entero(c.get(k)) or not 1 <= int(c[k]) <= hc[total]:
            err.append(f"«congreso.{k}» va de 1 a {hc[total]}")
    if INST in c:
        i, tope = c[INST], int(c["senadores"]) - 1 if _entero(c.get("senadores")) else 0
        ps = i.get("partidos") if isinstance(i, dict) else None
        if not isinstance(i, dict) or set(i) != {"senadores", "partidos"} or not _entero(i["senadores"]) or not 1 <= int(i["senadores"]) <= tope \
                or not isinstance(ps, list) or not ps or any(not isinstance(x, str) or ps.count(x) != 1 for x in ps):
            err.append("«congreso.institucionales» lleva «senadores» (menos que el Senado) y «partidos» (ids distintos)")


def hemiciclo(e: dict, hc: dict) -> dict:
    """El hemiciclo con las cámaras del escenario (EscenarioCamaras.datos_con); el de hoy si no trae un «congreso» válido."""
    err: list = []
    errores(e, hc, err)
    if err or not isinstance(e.get("congreso"), dict):
        return hc
    return dict(hc, **{total: int(e["congreso"][k]) for k, total in CLAVES})


def partidos(total_partidos: int, total_hoy: int, total_epoca: int) -> int:
    """EscenarioCamaras.partidos: la misma fracción de la cámara que hoy, hacia abajo."""
    return total_partidos * total_epoca // max(1, total_hoy)


def suma_partidos(e: dict, final: dict, coalicion_base, clave: str, hc_hoy: dict, hc: dict) -> int:
    """Escaños de los partidos que se suman a la bancada propia (InicioEscenario._errores_bancada): con «fuerza_regional» los del juego
    (data/coalicion.json) llevados al Congreso del escenario como EscenarioCamaras.totales_partidos; sin ella, los de los partidos finales."""
    if not e.get("fuerza_regional"):
        return sum(int(p.get(clave, 0)) for p in final.values())
    total = "total_senadores" if clave == "escanos_senado" else "total_diputados"
    suma = sum(int(p.get(clave, 0)) for p in coalicion_base)
    return partidos(suma, hc_hoy[total], hc[total]) if hc is not hc_hoy else suma


def autoprueba(validar, base: dict, args: tuple) -> list:
    """Casos malos (deben dar error) y buenos (no deben) de los dos campos (como tests/test_epocas_congreso.gd)."""
    hc = args[4]
    malos = [{"congreso": "20/72"}, {"congreso": {}}, {"congreso": {"senadores": 20}}, {"congreso": {"senadores": 0, "diputados": 72}},
             {"congreso": {"senadores": 20, "diputados": hc["total_diputados"] + 1}}, {"congreso": {"senadores": 2.5, "diputados": 72}},
             {"congreso": {"senadores": True, "diputados": 72}}, {"congreso": {"senadores": 20, "diputados": 72, "jueces": 5}},
             {"sin_congreso": "si"}, {"sin_congreso": 1}, {"sin_congreso": True, "congreso": {"senadores": 20, "diputados": 72}},
             {"congreso": {"senadores": 1, "diputados": 1}},  # los partidos del juego no caben en cámaras de 1
             {"congreso": {"senadores": 20, "diputados": 72, "institucionales": {"senadores": 20, "partidos": ["x"]}}},
             {"congreso": {"senadores": 20, "diputados": 72, "institucionales": {"senadores": 3, "partidos": []}}},
             {"congreso": {"senadores": 20, "diputados": 72, "institucionales": {"senadores": 3, "partidos": ["x", "x"]}}},
             {"congreso": {"senadores": 20, "diputados": 72, "institucionales": {"senadores": 3}}}]
    buenos = [{"sin_congreso": True}, {"sin_congreso": False}, {"congreso": {"senadores": hc["total_senadores"], "diputados": hc["total_diputados"]}}]
    buenos.append({"congreso": {"senadores": hc["total_senadores"], "diputados": hc["total_diputados"], "institucionales": {"senadores": 9, "partidos": ["x"]}}})
    # paridad con GDScript (revisión del 22-dic-2026): con fuerza por región y un Congreso de 20/72, los partidos reparten 17/69 (44×20/50 y
    # 149×72/155, hacia abajo), así que una bancada de 3/3 cabe; antes se sumaban los 44/149 de hoy y se rechazaba lo que el juego acepta.
    fz = {"inicio": "gobierno", "congreso": {"senadores": 20, "diputados": 72}, "bancada_propia": {"senadores": 3, "diputados": 3},
          "fuerza_regional": {"metropolitana": {p["id"]: 10 for p in args[1][:2]}}}
    buenos.append(fz)
    malos.append(dict(fz, bancada_propia={"senadores": 4, "diputados": 3}))  # 17 + 4 = 21 de 20
    fallos = []
    for c in malos:
        if not validar(dict(json.loads(json.dumps(base)), **c), *args):
            fallos.append(f"autoprueba del Congreso de la época: {c} no se rechaza")
    for c in buenos:
        err = validar(dict(json.loads(json.dumps(base)), **c), *args)
        if err:
            fallos.append(f"autoprueba del Congreso de la época: {c} se rechaza: {err}")
    return fallos
