"""Campo «economia» de un escenario (sim/escenario_economia.gd › EscenarioEconomia; docs/ESCENARIOS.md y docs/EPOCAS.md): mismas reglas que
GDScript, para tools/validar_escenarios.py. {"indicadores": {id: {"inicial"?, "media"?}}, "informe": bool, "contexto": texto}: ids de
data/leyes.json › economia › indicadores, números finitos dentro de su [min, max] (sin «max», el techo de seguridad de techo()), contexto de hasta
max_contexto_economia caracteres con las reglas de texto del formato."""
import math

CLAVES = {"indicadores", "informe", "contexto"}
CLAVES_IND = {"inicial", "media", "max"}  # «max»: techo propio de la época, hasta techo_libre


def _num(v) -> bool:
    return isinstance(v, (int, float)) and not isinstance(v, bool) and math.isfinite(v)


def techo(d: dict) -> float:
    """EscenarioEconomia.techo: «max» o, sin él, media + (media - min) / reversión (con reversión nula, media + esa distancia)."""
    if "max" in d:
        return float(d["max"])
    media = float(d.get("media", d["min"]))
    dist = abs(media - float(d["min"]))
    r = float(d.get("reversion", 0.0))
    return media + (dist / r if r > 0 else dist)


def errores(e: dict, reglas: dict, leyes: dict, texto, err: list) -> None:
    """Errores del campo «economia» (`texto` es validar_escenarios._texto)."""
    if "economia" not in e:
        return
    c = e["economia"]
    if not isinstance(c, dict):
        err.append("«economia» debe ser un objeto")
        return
    err += [f"«economia»: campo desconocido «{k}»" for k in c if k not in CLAVES]
    if "informe" in c and not isinstance(c["informe"], bool):
        err.append("«economia.informe» debe ser verdadero o falso")
    if "contexto" in c:
        m = texto(c["contexto"], reglas["max_contexto_economia"], reglas, False)
        if m:
            err.append(f"«economia.contexto» {m}")
    if "indicadores" not in c:
        return
    inds = c["indicadores"]
    if not isinstance(inds, dict):
        err.append("«economia.indicadores» debe ser un objeto")
        return
    defs = {}
    for d in leyes["economia"]["indicadores"]:
        defs.setdefault(d["id"], d)
    for i, x in inds.items():
        if i not in defs:
            err.append(f"«economia.indicadores»: indicador desconocido «{i}»")
            continue
        lo, hi = float(defs[i]["min"]), techo(defs[i])
        libre = techo({k: v for k, v in defs[i].items() if k != "max"})
        if isinstance(x, dict) and "max" in x:
            hi = x["max"] if _num(x["max"]) and lo <= x["max"] <= max(hi, libre) else -math.inf
        if not isinstance(x, dict) or not x or any(k not in CLAVES_IND or not _num(v) or not lo <= v <= hi for k, v in x.items()):
            err.append(f"«economia.indicadores.{i}» lleva «inicial», «media» o «max», números de {lo} a {max(hi, libre)}")


def autoprueba(validar, base: dict, args: tuple) -> list:
    """Casos malos y buenos del campo «economia» (como tests/test_epocas_economia.gd)."""
    leyes, reglas = args[5], args[0]
    ind = next(d for d in leyes["economia"]["indicadores"] if d["id"] == "inflacion")
    sm = next(d for d in leyes["economia"]["indicadores"] if "max" not in d)
    sin_max = sm["id"]
    malos = [{"economia": []}, {"economia": {"tasa": 1}}, {"economia": {"informe": "no"}}, {"economia": {"contexto": 3}},
             {"economia": {"contexto": "x" * (reglas["max_contexto_economia"] + 1)}}, {"economia": {"contexto": "ver www.x.cl"}},
             {"economia": {"indicadores": []}}, {"economia": {"indicadores": {"suerte": {"inicial": 1}}}},
             {"economia": {"indicadores": {"inflacion": {}}}}, {"economia": {"indicadores": {"inflacion": 5}}},
             {"economia": {"indicadores": {"inflacion": {"inicial": ind["max"] + 1}}}}, {"economia": {"indicadores": {"inflacion": {"media": ind["min"] - 1}}}},
             {"economia": {"indicadores": {"inflacion": {"inicial": "5"}}}}, {"economia": {"indicadores": {"inflacion": {"inicial": True}}}},
             {"economia": {"indicadores": {"inflacion": {"inicial": float("nan")}}}}, {"economia": {"indicadores": {"inflacion": {"tope": 5}}}},
             {"economia": {"indicadores": {sin_max: {"inicial": 1e300}}}}, {"economia": {"indicadores": {sin_max: {"media": techo(sm) + 1}}}}]
    buenos = [{"economia": {}}, {"economia": {"informe": False, "contexto": "Inflación de 1938: 2,22 %."}},
              {"economia": {"indicadores": {"inflacion": {"inicial": ind["max"], "media": ind["min"]}, sin_max: {"inicial": techo(sm)}}}}]
    fallos = []
    for c in malos:
        if not validar(dict(base, **c), *args):
            fallos.append(f"autoprueba de economía: {str(c)[:80]} no se rechaza")
    for c in buenos:
        err = validar(dict(base, **c), *args)
        if err:
            fallos.append(f"autoprueba de economía: {str(c)[:80]} se rechaza: {err}")
    return fallos
