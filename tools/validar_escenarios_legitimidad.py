"""Campo «legitimidad» de un escenario (sim/escenario_legitimidad.gd › EscenarioLegitimidad; docs/ESCENARIOS.md y docs/EPOCAS.md ›
Legitimidad): mismas reglas que GDScript, para tools/validar_escenarios.py. {"rotulo": "legitimidad", "deriva_semanal", "texto_deriva",
"fuente_deriva", "epilogo", "presiones": [{"id", "desde", "hasta", "semanal", "texto", "fuente"}]}: rótulo conocido; cifras de 0 al rango de
los indicadores (leyes.json › limites_indicadores; con la política, además, hasta max_semanal_legitimidad); semanas enteras de 1 a los días
del mandato con desde ≤ hasta; textos con las reglas del formato; hasta max_presiones_legitimidad presiones."""
import math

CLAVES = {"rotulo", "deriva_semanal", "texto_deriva", "fuente_deriva", "epilogo", "presiones"}
CLAVES_PRESION = {"id", "desde", "hasta", "semanal", "texto", "fuente"}
ROTULOS = {"legitimidad"}


def _cifra(v, tope: float) -> bool:
    return isinstance(v, (int, float)) and not isinstance(v, bool) and math.isfinite(v) and 0 <= v <= tope


def _entero(v) -> bool:
    return isinstance(v, int) and not isinstance(v, bool) or (isinstance(v, float) and math.isfinite(v) and v == int(v))


def errores(e: dict, reglas: dict, leyes: dict, texto, err: list) -> None:
    """Errores del campo «legitimidad» (`texto` es validar_escenarios._texto)."""
    if "legitimidad" not in e:
        return
    c = e["legitimidad"]
    if not isinstance(c, dict):
        err.append("«legitimidad» debe ser un objeto")
        return
    err += [f"«legitimidad»: campo desconocido «{k}»" for k in c if k not in CLAVES]
    if c.get("rotulo") not in ROTULOS:
        err.append(f"«legitimidad.rotulo» debe ser uno de: {', '.join(sorted(ROTULOS))}")
    lim = leyes["limites_indicadores"]
    tope = min(float(lim["max"]) - float(lim["min"]), float(reglas["max_semanal_legitimidad"]))
    if "deriva_semanal" in c and not _cifra(c["deriva_semanal"], tope):
        err.append(f"«legitimidad.deriva_semanal» va de 0 a {tope}")
    for k, m in (("texto_deriva", "max_texto_presion"), ("fuente_deriva", "max_fuente_evento"), ("epilogo", "max_epilogo_legitimidad")):
        msg = texto(c.get(k), reglas[m], reglas, False)
        if msg:
            err.append(f"«legitimidad.{k}» {msg}")
    ps = c.get("presiones", [])
    if not isinstance(ps, list):
        err.append("«legitimidad.presiones» debe ser una lista")
        return
    if len(ps) > reglas["max_presiones_legitimidad"]:
        err.append(f"«legitimidad.presiones» admite hasta {reglas['max_presiones_legitimidad']}")
    dias = int(leyes["hemiciclo"]["duracion_mandato_dias"])
    for n, p in enumerate(ps, 1):
        q = f"«legitimidad.presiones» n.º {n}"
        if not isinstance(p, dict):
            err.append(f"{q} debe ser un objeto")
            continue
        err += [f"{q}: campo desconocido «{k}»" for k in p if k not in CLAVES_PRESION]
        if not isinstance(p.get("id"), str) or not p["id"].strip():
            err.append(f"{q}: falta el id")
        d, h = p.get("desde"), p.get("hasta")
        if not _entero(d) or not _entero(h) or not 1 <= d <= h <= dias:
            err.append(f"{q}: «desde» y «hasta» son semanas del mandato, de 1 a {dias}")
        if not _cifra(p.get("semanal"), tope):
            err.append(f"{q}: «semanal» va de 0 a {tope}")
        for k, m, obl in (("texto", "max_texto_presion", True), ("fuente", "max_fuente_evento", False)):
            msg = texto(p.get(k), reglas[m], reglas, obl)
            if msg:
                err.append(f"{q}: «{k}» {msg}")


def autoprueba(validar, base: dict, args: tuple) -> list:
    """Casos malos y buenos del campo «legitimidad» (como tests/test_epocas_legitimidad.gd)."""
    reglas, leyes = args[0], args[5]
    dias = leyes["hemiciclo"]["duracion_mandato_dias"]
    ok = {"id": "onu", "desde": 1, "hasta": 10, "semanal": 0.2, "texto": "Condena de la ONU"}
    malos = [{"legitimidad": []}, {"legitimidad": {"rotulo": "carisma"}}, {"legitimidad": {"rotulo": "legitimidad", "extra": 1}},
             {"legitimidad": {"rotulo": "legitimidad", "deriva_semanal": -1}}, {"legitimidad": {"rotulo": "legitimidad", "deriva_semanal": reglas["max_semanal_legitimidad"] + 1}},
             {"legitimidad": {"rotulo": "legitimidad", "deriva_semanal": True}}, {"legitimidad": {"rotulo": "legitimidad", "deriva_semanal": float("nan")}},
             {"legitimidad": {"rotulo": "legitimidad", "presiones": {}}}, {"legitimidad": {"rotulo": "legitimidad", "presiones": [5]}},
             {"legitimidad": {"rotulo": "legitimidad", "presiones": [dict(ok, desde=0)]}}, {"legitimidad": {"rotulo": "legitimidad", "presiones": [dict(ok, desde=11)]}},
             {"legitimidad": {"rotulo": "legitimidad", "presiones": [dict(ok, hasta=dias + 1)]}}, {"legitimidad": {"rotulo": "legitimidad", "presiones": [dict(ok, texto="")]}},
             {"legitimidad": {"rotulo": "legitimidad", "presiones": [dict(ok, texto="ver www.x.cl")]}}, {"legitimidad": {"rotulo": "legitimidad", "presiones": [dict(ok, puntos=1)]}},
             {"legitimidad": {"rotulo": "legitimidad", "presiones": [dict(ok, semanal="1")]}},
             {"legitimidad": {"rotulo": "legitimidad", "presiones": [ok] * (reglas["max_presiones_legitimidad"] + 1)}},
             {"legitimidad": {"rotulo": "legitimidad", "epilogo": "x" * (reglas["max_epilogo_legitimidad"] + 1)}}]
    buenos = [{"legitimidad": {"rotulo": "legitimidad"}}, {"legitimidad": {"rotulo": "legitimidad", "deriva_semanal": 0.5, "texto_deriva": "Aislamiento",
              "fuente_deriva": "ONU", "epilogo": "Lo que vino después.", "presiones": [ok, dict(ok, id="b", desde=dias, hasta=dias, fuente="Memoria Chilena")]}}]
    fallos = []
    for c in malos:
        if not validar(dict(base, **c), *args):
            fallos.append(f"autoprueba de legitimidad: {str(c)[:80]} no se rechaza")
    for c in buenos:
        err = validar(dict(base, **c), *args)
        if err:
            fallos.append(f"autoprueba de legitimidad: {str(c)[:80]} se rechaza: {err}")
    return fallos
