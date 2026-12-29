"""Cáscara de época, duración real y finales históricos de un escenario (R2-epocas_cascara, 23-dic-2026): mismas reglas que GDScript
(sim/escenario_cascara.gd › EscenarioCascara, sim/escenario_finales.gd › EscenarioFinales y «calendario.fin_mandato» de
sim/escenario_calendario.gd), para tools/validar_escenarios.py.
- «cascara»: {"ministerios": [{id, cartera, corto}] (cartera y corto juntos u omitidos: el nombre de hoy), "absorbe": {cargo ausente: cargo presente}, "regiones_fuera", "ocultar", "quitar_elenco"}.
- «finales»: [{id, semana, si: [{ind, bajo}], titulo, texto, evitado, fuente, termina?}], semanas contra el mandato del escenario.
- «calendario.fin_mandato»: fecha que existe, posterior al inicio y a lo más max_dias_mandato días después."""
import copy
import json
import math
from datetime import date
from pathlib import Path

DATA = Path(__file__).resolve().parent.parent / "data"
CLAVES = {"ministerios", "absorbe", "regiones_fuera", "ocultar", "quitar_elenco"}
CLAVES_MIN = {"id", "cartera", "corto"}
OCULTABLES = {"continente", "mundo", "empresas", "ciencia", "comite", "instituciones", "nombramientos", "fees", "redes", "obras_voz"}
OBLIGATORIOS = ("min_interior", "min_hacienda")
CLAVES_FINAL = {"id", "semana", "si", "titulo", "texto", "evitado", "fuente", "termina", "al_elegir", "al_amanecer"}


def _fecha(f) -> bool:
    try:
        return isinstance(f, str) and len(f) == 10 and date.fromisoformat(f).isoformat() == f
    except ValueError:
        return False


def _num(v) -> bool:
    return isinstance(v, (int, float)) and not isinstance(v, bool) and math.isfinite(v)


def dias_mandato(e: dict, leyes: dict) -> int:
    """EscenarioCalendario.dias_mandato: semanas enteras (hacia arriba) entre inicio_mandato y fin_mandato, o el mandato del juego."""
    h = leyes["hemiciclo"]
    c = e.get("calendario") if isinstance(e, dict) else None
    if not isinstance(c, dict) or not _fecha(c.get("fin_mandato")) or not _fecha(c.get("inicio_mandato")):
        return h["duracion_mandato_dias"]
    dpt = max(1, h["dias_por_turno"])
    n = max(1, (date.fromisoformat(c["fin_mandato"]) - date.fromisoformat(c["inicio_mandato"])).days)
    return -(-n // dpt) * dpt


def leyes_con(e, leyes: dict) -> dict:
    """Las leyes con el mandato del escenario (para medir días y semanas como Escenario.errores con EscenarioCalendario.datos_con)."""
    dm = dias_mandato(e, leyes)
    if dm == leyes["hemiciclo"]["duracion_mandato_dias"]:
        return leyes
    out = dict(leyes, hemiciclo=dict(leyes["hemiciclo"], duracion_mandato_dias=dm))
    return out


def _fin_mandato(e: dict, reglas: dict, err: list) -> None:
    c = e.get("calendario")
    if not isinstance(c, dict) or "fin_mandato" not in c:
        return
    fin, ini = c["fin_mandato"], c.get("inicio_mandato")
    if not _fecha(fin) or not _fecha(ini) or fin <= ini:
        err.append("«calendario.fin_mandato» va como AAAA-MM-DD: una fecha que exista y posterior al inicio del mandato")
    elif (date.fromisoformat(fin) - date.fromisoformat(ini)).days > reglas["max_dias_mandato"]:
        err.append(f"«calendario.fin_mandato»: el mandato dura a lo más {reglas['max_dias_mandato']} días")


def _lista(v, validos: set, quien: str, err: list) -> list:
    if not isinstance(v, list):
        err.append(f"«cascara.{quien}» debe ser una lista")
        return []
    ids = []
    for x in v:
        if not isinstance(x, str) or x not in validos or x in ids:
            err.append(f"«cascara.{quien}»: «{x}» no existe o está repetido")
        else:
            ids.append(x)
    return ids


def _cascara(e: dict, reglas: dict, ministros: list, regiones: set, texto, err: list) -> None:
    c = e.get("cascara")
    if "cascara" not in e:
        return
    if not isinstance(c, dict):
        err.append("«cascara» debe ser un objeto")
        return
    err += [f"«cascara»: campo desconocido «{k}»" for k in c if k not in CLAVES]
    slots = list(dict.fromkeys(m["ministerio"] for m in ministros))
    presentes = set()
    if "ministerios" in c:
        ms = c["ministerios"]
        if not isinstance(ms, list) or not ms:
            err.append("«cascara.ministerios» debe ser una lista con al menos un cargo")
            ms = []
        for i, m in enumerate(ms, 1):
            q = f"«cascara.ministerios» n.º {i}"
            if not isinstance(m, dict):
                err.append(f"{q} debe ser un objeto")
                continue
            err += [f"{q}: campo desconocido «{k}»" for k in m if k not in CLAVES_MIN]
            if m.get("id") not in slots or m.get("id") in presentes:
                err.append(f"{q}: el cargo «{m.get('id')}» no existe o está repetido")
            presentes.add(m.get("id"))
            if ("cartera" in m) != ("corto" in m):
                err.append(f"{q}: «cartera» y «corto» van juntos (sin los dos, el nombre de hoy)")
            for k, lim in (("cartera", "max_cartera"), ("corto", "max_corto_cartera")):
                msg = texto(m.get(k), reglas[lim], reglas) if k in m else ""
                if msg:
                    err.append(f"{q}: «{k}» {msg}")
        err += [f"«cascara.ministerios» debe incluir «{s}»" for s in OBLIGATORIOS if s not in presentes]
    else:
        presentes = set(slots)
    ab = c.get("absorbe", {})
    if not isinstance(ab, dict):
        err.append("«cascara.absorbe» debe ser un objeto")
    else:
        for s in slots:
            if s in presentes and s in ab:
                err.append(f"«cascara.absorbe»: «{s}» existe en la época y no se absorbe")
            elif s not in presentes and ab.get(s) not in presentes:
                err.append(f"«cascara.absorbe»: el cargo ausente «{s}» necesita un cargo de la época que lleve sus cartas")
        err += [f"«cascara.absorbe»: cargo desconocido «{k}»" for k in ab if k not in slots]
    if "regiones_fuera" in c and len(_lista(c["regiones_fuera"], regiones, "regiones_fuera", err)) >= len(regiones):
        err.append("«cascara.regiones_fuera» debe dejar al menos una región")
    if "ocultar" in c:
        _lista(c["ocultar"], OCULTABLES, "ocultar", err)
    if "quitar_elenco" in c:
        pids = {p["id"] for p in json.loads((DATA / "elenco_ampliado.json").read_text(encoding="utf-8"))["personajes"]}
        _lista(c["quitar_elenco"], pids, "quitar_elenco", err)
    for s in (e.get("gabinete_sugerido") or {}) if isinstance(e.get("gabinete_sugerido"), dict) else {}:
        if s not in presentes:
            err.append(f"«gabinete_sugerido»: el cargo «{s}» no existe en la época del escenario")


def _finales(e: dict, reglas: dict, leyes: dict, texto, err: list) -> None:
    if "finales" not in e:
        return
    fs = e["finales"]
    if not isinstance(fs, list):
        err.append("«finales» debe ser una lista")
        return
    if len(fs) > reglas["max_finales"]:
        err.append(f"«finales» admite hasta {reglas['max_finales']}")
    h = leyes["hemiciclo"]
    semanas = h["duracion_mandato_dias"] // max(1, h["dias_por_turno"])
    lim, inds = leyes["limites_indicadores"], leyes["indicadores_iniciales"]
    ids = set()
    for i, f in enumerate(fs, 1):
        q = f"«finales» n.º {i}"
        if not isinstance(f, dict):
            err.append(f"{q} debe ser un objeto")
            continue
        err += [f"{q}: campo desconocido «{k}»" for k in f if k not in CLAVES_FINAL]
        fid = f.get("id")
        if not isinstance(fid, str) or not fid.strip() or fid in ids:
            err.append(f"{q}: falta el id o está repetido")
        ids.add(fid if isinstance(fid, str) else "")
        s = f.get("semana")
        if not (_num(s) and s == int(s)) or not 1 <= s <= semanas:
            err.append(f"{q}: «semana» va de 1 a {semanas}")
        si = f.get("si")
        _al_elegir(e, f, q, err)
        if not isinstance(si, list) or (not si and "al_elegir" not in f):
            err.append(f"{q}: «si» lleva al menos una condición")
        elif any(not isinstance(x, dict) or len(x) != 2 or x.get("ind") not in inds or not _num(x.get("bajo")) or not lim["min"] < x["bajo"] <= lim["max"] for x in si):
            err.append(f"{q}: cada condición es {{ind, bajo}} con un indicador del juego y un umbral entre {lim['min']} y {lim['max']}")
        err += [f"{q}: «{k}» es true o false" for k in ("termina", "al_amanecer") if k in f and not isinstance(f[k], bool)]
        for k, m in (("titulo", "max_titulo_evento"), ("texto", "max_texto_final"), ("evitado", "max_texto_final"), ("fuente", "max_fuente_evento")):
            msg = texto(f.get(k), reglas[m], reglas)
            if msg:
                err.append(f"{q}: «{k}» {msg}")


def _al_elegir(e: dict, f: dict, q: str, err: list) -> None:
    """«al_elegir» (repaso 2, D-G2/E12): lista no vacía de {evento, opcion} con un evento del escenario que trae esa opción (EscenarioFinales._al_elegir)."""
    if "al_elegir" not in f:
        return
    ops = {ev.get("id"): len(ev["opciones"]) for ev in (e.get("eventos") if isinstance(e.get("eventos"), list) else [])
           if isinstance(ev, dict) and isinstance(ev.get("opciones"), list)}
    lista = f["al_elegir"]
    ok = isinstance(lista, list) and bool(lista) and all(
        isinstance(x, dict) and len(x) == 2 and x.get("evento") in ops and _num(x.get("opcion")) and x["opcion"] == int(x["opcion"])
        and 0 <= x["opcion"] < ops[x["evento"]] for x in lista)
    if not ok:
        err.append(f"{q}: «al_elegir» es una lista de {{evento, opcion}} con un evento del escenario que trae esa opción")


def errores(e: dict, reglas: dict, leyes: dict, ministros: list, regiones: set, texto, err: list) -> None:
    """Errores de «cascara», «finales» y «calendario.fin_mandato» (`leyes`: las del escenario, con leyes_con)."""
    _fin_mandato(e, reglas, err)
    _cascara(e, reglas, ministros, regiones, texto, err)
    _finales(e, reglas, leyes, texto, err)


def autoprueba(validar, base: dict, args: tuple) -> list:
    """Pruebas negativas y positivas (las mismas que tests/test_epocas_cascara.gd hace en GDScript)."""
    leyes = args[5]
    ini = "1891-08-31"
    buena_c = {"ministerios": [{"id": "min_interior", "cartera": "Ministerio del Interior", "corto": "Interior"},
                               {"id": "min_hacienda", "cartera": "Ministerio de Hacienda", "corto": "Hacienda"}],
               "regiones_fuera": ["aysen"], "ocultar": ["mundo", "redes"], "quitar_elenco": ["fiscal_alarcon"]}
    slots = list(dict.fromkeys(m["ministerio"] for m in args[2]))
    buena_c["absorbe"] = {s: "min_interior" for s in slots if s not in OBLIGATORIOS}
    final = {"id": "golpe", "semana": 10, "si": [{"ind": "aprobacion", "bajo": 45}], "titulo": "Golpe", "texto": "Texto.", "evitado": "Evitado.", "fuente": "Fuente"}
    buenos = [{"cascara": buena_c}, {"calendario": {"inicio_mandato": ini, "fin_mandato": "1896-09-18"}},
              {"calendario": {"inicio_mandato": ini, "fin_mandato": "1896-09-18"}, "finales": [dict(final, semana=260)]}, {"finales": [final]}]
    sin_abs = copy.deepcopy(buena_c)
    sin_abs["absorbe"].pop("min_educacion")
    hoy_c = copy.deepcopy(buena_c)
    hoy_c["ministerios"][1] = {"id": "min_hacienda"}  # sin cartera ni corto: el nombre de hoy
    medio = copy.deepcopy(buena_c)
    medio["ministerios"][1].pop("corto")
    buenos.append({"cascara": hoy_c})
    sin_int = copy.deepcopy(buena_c)
    sin_int["ministerios"] = sin_int["ministerios"][1:]
    malos = [{"cascara": []}, {"cascara": {"otra": 1}}, {"cascara": medio}, {"cascara": sin_abs}, {"cascara": sin_int}, {"cascara": {"regiones_fuera": ["marte"]}},
             {"cascara": {"ocultar": ["congreso"]}}, {"cascara": {"quitar_elenco": ["nadie"]}}, {"cascara": {"absorbe": {"min_interior": "min_hacienda"}}},
             {"calendario": {"inicio_mandato": ini, "fin_mandato": "1891-08-31"}}, {"calendario": {"inicio_mandato": ini, "fin_mandato": "1891-02-30"}},
             {"calendario": {"inicio_mandato": ini, "fin_mandato": "1991-08-31"}}, {"finales": {}}, {"finales": [dict(final, semana=500)]},
             {"finales": [dict(final, si=[{"ind": "nada", "bajo": 4}])]}, {"finales": [dict(final, si=[])]}, {"finales": [final, final]},
             {"finales": [dict(final, extra=1)]}, {"finales": [dict(final, si=[{"ind": "aprobacion", "bajo": float("nan")}])]}]
    fallos = []
    for i, c in enumerate(buenos + malos):
        err = validar(dict(copy.deepcopy(base), **c), *args)
        if bool(err) != (i >= len(buenos)):
            fallos.append(f"autoprueba de la cáscara: {str(c)[:90]} {'no se rechaza' if err == [] else 'se rechaza: ' + str(err)}")
    if leyes_con({"calendario": {"inicio_mandato": ini, "fin_mandato": "1896-09-18"}}, leyes)["hemiciclo"]["duracion_mandato_dias"] != 1848:
        fallos.append("autoprueba de la cáscara: fin_mandato 1891-08-31 a 1896-09-18 no da 264 semanas (1.848 días)")
    return fallos
