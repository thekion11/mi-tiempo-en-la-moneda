"""Campo «medidor» de un escenario y ramas («cadena») de sus eventos (sim/escenario_medidor.gd › EscenarioMedidor y
sim/escenario_eventos.gd › EscenarioEventos; docs/ESCENARIOS.md): mismas reglas que GDScript, para tools/validar_escenarios.py (ronda 2).

medidor = {"id", "rotulo", "descripcion", "fuente", "inicial", "semanal", "desde", "hasta", "sigue": [{ind, peso}], "decisiones": [{evento,
deltas}], "tramos": [{desde, hasta, texto, efectos, economia, aviso, censura}], "carteras": [ministerio], "rebote", "votacion": {semana, umbral,
si, no}, "lectura": {cada, titulo, descripcion, normal}}: valor de 0 a 100; semanal, pesos y efectos de un tramo hasta max_semanal_medidor; deltas de una decisión hasta max_delta_medidor;
hasta max_tramos_medidor tramos; los eventos de «decisiones» son del escenario y tienen al menos tantas opciones como deltas.
Ramas: la «cadena» de una opción es {evento, semanas}, con un evento de tipo «cadena» del mismo escenario y de 1 a las semanas del mandato."""
import math

CLAVES = {"id", "rotulo", "descripcion", "fuente", "inicial", "semanal", "desde", "hasta", "sigue", "decisiones", "tramos", "carteras", "rebote", "votacion",
          "lectura"}
CLAVES_LECTURA = {"cada", "titulo", "descripcion", "normal"}
CLAVES_TRAMO = {"desde", "hasta", "texto", "efectos", "economia", "aviso", "censura"}
CLAVES_AVISO = {"titulo", "descripcion", "efectos"}
ESCALA = 100.0  # = EscenarioMedidor.ESCALA
IND = {"aprobacion", "capital", "cohesion", "fiscal", "riesgo_ejecucion", "viviendas_anio", "rival"}  # = EstadoSimulacion.IND_DEFECTO


def _num(v, lo: float, hi: float) -> bool:
    return isinstance(v, (int, float)) and not isinstance(v, bool) and math.isfinite(v) and lo <= v <= hi


def _entero(v) -> bool:
    return (isinstance(v, int) and not isinstance(v, bool)) or (isinstance(v, float) and math.isfinite(v) and v == int(v))


def techo(d: dict) -> float:
    """EscenarioEconomia.techo."""
    if "max" in d:
        return float(d["max"])
    media = float(d.get("media", d["min"]))
    dist = abs(media - float(d["min"]))
    r = float(d.get("reversion", 0.0))
    return media + (dist / r if r > 0 else dist)


def _efectos(efs, quien: str, tope: float, err: list) -> None:
    ok = isinstance(efs, list) and all(isinstance(x, dict) and len(x) == 2 and x.get("ind") in IND and _num(x.get("delta"), -tope, tope) for x in efs)
    if not ok:
        err.append(f"{quien}: los efectos van como {{ind, delta}} con un indicador del juego y un delta de -{tope:g} a {tope:g}")


def _aviso(a, quien: str, reglas: dict, leyes: dict, texto, err: list, con_efectos: bool) -> None:
    if not isinstance(a, dict) or any(k not in CLAVES_AVISO for k in a) or (not con_efectos and "efectos" in a):
        err.append(f"{quien} lleva «titulo» y «descripcion»")
        return
    for k, m in (("titulo", "max_titulo_evento"), ("descripcion", "max_texto_evento")):
        msg = texto(a.get(k), reglas[m], reglas, True)
        if msg:
            err.append(f"{quien}: «{k}» {msg}")
    lim = leyes["limites_indicadores"]
    _efectos(a.get("efectos", []), quien, min(float(lim["max"]) - float(lim["min"]), float(reglas["max_delta_evento"])), err)


def _tramo(t, quien: str, reglas: dict, leyes: dict, texto, err: list, tope: float) -> None:
    if not isinstance(t, dict):
        err.append(f"{quien} debe ser un objeto")
        return
    err += [f"{quien}: campo desconocido «{k}»" for k in t if k not in CLAVES_TRAMO]
    d, h = t.get("desde"), t.get("hasta", ESCALA + 1)
    if not _num(d, 0, ESCALA) or not _num(h, 0, ESCALA + 1) or d >= h:
        err.append(f"{quien}: «desde» y «hasta» van de 0 a {int(ESCALA) + 1}, con «desde» menor")
    msg = texto(t.get("texto"), reglas["max_texto_presion"], reglas, True)
    if msg:
        err.append(f"{quien}: «texto» {msg}")
    if "censura" in t and not isinstance(t["censura"], bool):
        err.append(f"{quien}: «censura» debe ser verdadero o falso")
    _efectos(t.get("efectos", []), quien, tope, err)
    defs = {}
    for x in leyes["economia"]["indicadores"]:
        defs.setdefault(x["id"], x)
    eco = t.get("economia", {})
    if not isinstance(eco, dict) or any(k not in defs or not _num(v, -techo(defs[k]), techo(defs[k])) for k, v in eco.items()):
        err.append(f"{quien}: «economia» es un objeto {{indicador económico: empuje semanal}}")
    if "aviso" in t:
        _aviso(t["aviso"], f"{quien} (aviso)", reglas, leyes, texto, err, False)


def ramas(e: dict, leyes: dict, err: list) -> None:
    """La «cadena» de cada opción: un evento «cadena» del escenario y de 1 a las semanas del mandato."""
    lista = e.get("eventos") if isinstance(e.get("eventos"), list) else []
    destinos = {ev.get("id") for ev in lista if isinstance(ev, dict) and ev.get("tipo") == "cadena"}
    semanas = int(leyes["hemiciclo"]["duracion_mandato_dias"]) // max(1, int(leyes["hemiciclo"]["dias_por_turno"]))
    for ev in lista:
        for op in (ev.get("opciones") if isinstance(ev, dict) and isinstance(ev.get("opciones"), list) else []):
            if not isinstance(op, dict) or "cadena" not in op:
                continue
            c = op["cadena"]
            if not isinstance(c, dict) or len(c) != 2 or c.get("evento") not in destinos or not _entero(c.get("semanas")) or not 1 <= c["semanas"] <= semanas:
                err.append(f"evento «{ev.get('id')}»: «cadena» lleva {{evento, semanas}} con un evento «cadena» del escenario y de 1 a {semanas} semanas")
                return
    pedidos = {op["cadena"]["evento"] for ev in lista if isinstance(ev, dict) for op in (ev.get("opciones") if isinstance(ev.get("opciones"), list) else [])
               if isinstance(op, dict) and isinstance(op.get("cadena"), dict)}
    err += [f"evento «{d}»: ninguna opción lo pide con «cadena», así que nunca llegaría" for d in sorted(destinos - pedidos, key=str)]


def errores(e: dict, reglas: dict, leyes: dict, ministros: list, texto, err: list) -> None:
    """Errores del campo «medidor» y de las ramas (`texto` es validar_escenarios._texto)."""
    ramas(e, leyes, err)
    if "medidor" not in e:
        return
    c = e["medidor"]
    if not isinstance(c, dict):
        err.append("«medidor» debe ser un objeto")
        return
    err += [f"«medidor»: campo desconocido «{k}»" for k in c if k not in CLAVES]
    if not isinstance(c.get("id"), str) or not c["id"].strip():
        err.append("«medidor»: falta el id")
    for k, m, obl in (("rotulo", "max_alias", True), ("descripcion", "max_texto_evento", False), ("fuente", "max_fuente_evento", False)):
        msg = texto(c.get(k), reglas[m], reglas, obl)
        if msg:
            err.append(f"«medidor.{k}» {msg}")
    lim = leyes["limites_indicadores"]
    rango = float(lim["max"]) - float(lim["min"])
    semanal, delta = min(rango, float(reglas["max_semanal_medidor"])), min(rango, float(reglas["max_delta_medidor"]))
    h = leyes["hemiciclo"]
    semanas = max(1, int(h["duracion_mandato_dias"]) // max(1, int(h["dias_por_turno"])) + 1)
    if not _num(c.get("inicial"), 0, ESCALA):
        err.append("«medidor.inicial» va de 0 a 100")
    if "semanal" in c and not _num(c["semanal"], -semanal, semanal):
        err.append(f"«medidor.semanal» va de -{semanal:g} a {semanal:g}")
    if "rebote" in c and not _num(c["rebote"], 0, ESCALA):
        err.append("«medidor.rebote» va de 0 a 100")
    d, hs = c.get("desde", 1), c.get("hasta", semanas)
    if not _entero(d) or not _entero(hs) or not 1 <= d <= hs <= semanas:
        err.append(f"«medidor»: «desde» y «hasta» son semanas del mandato, de 1 a {semanas}")
    sigue = c.get("sigue", [])
    if not isinstance(sigue, list) or any(not isinstance(s, dict) or len(s) != 2 or s.get("ind") not in IND or not _num(s.get("peso"), -semanal, semanal) for s in sigue):
        err.append(f"«medidor.sigue» lleva {{ind, peso}}: un indicador del juego y un peso de -{semanal:g} a {semanal:g}")
    ops = {ev.get("id"): len(ev["opciones"]) for ev in (e.get("eventos") if isinstance(e.get("eventos"), list) else [])
           if isinstance(ev, dict) and isinstance(ev.get("opciones"), list)}
    ds = c.get("decisiones", [])
    vistos: set = set()
    if not isinstance(ds, list) or len(ds) > len(ops):
        err.append("«medidor.decisiones» es una lista de eventos del escenario con opciones")
    else:
        for x in ds:
            i = x.get("evento") if isinstance(x, dict) else None
            if not (isinstance(x, dict) and len(x) == 2 and isinstance(i, str) and i in ops and i not in vistos and isinstance(x.get("deltas"), list)
                    and 0 < len(x["deltas"]) <= ops[i] and all(_num(v, -delta, delta) for v in x["deltas"])):
                err.append(f"«medidor.decisiones»: «{i}» debe ser un evento del escenario con opciones, sin repetir, con un delta de -{delta:g} a {delta:g} por opción")
                break
            vistos.add(i)
    slots = {m.get("ministerio", m.get("id")) for m in ministros}
    cs = c.get("carteras", [])
    if not isinstance(cs, list) or len(cs) > len(slots) or any(not isinstance(x, str) or x not in slots for x in cs):
        err.append("«medidor.carteras» es una lista de ministerios del juego")
    ts = c.get("tramos", [])
    if not isinstance(ts, list) or len(ts) > reglas["max_tramos_medidor"]:
        err.append(f"«medidor.tramos» es una lista de hasta {reglas['max_tramos_medidor']} tramos")
    else:
        for n, t in enumerate(ts, 1):
            _tramo(t, f"«medidor.tramos» n.º {n}", reglas, leyes, texto, err, semanal)
    if "votacion" in c:
        v = c["votacion"]
        if not isinstance(v, dict) or len(v) != 4 or not _entero(v.get("semana")) or not 1 <= v["semana"] <= semanas or not _num(v.get("umbral"), 0, ESCALA):
            err.append("«medidor.votacion» lleva {semana, umbral, si, no}: una semana del mandato y un umbral de 0 a 100")
        else:
            for lado in ("si", "no"):
                _aviso(v.get(lado), f"«medidor.votacion.{lado}»", reglas, leyes, texto, err, True)
    if "lectura" in c:
        x = c["lectura"]
        if not isinstance(x, dict) or any(k not in CLAVES_LECTURA for k in x) or not _entero(x.get("cada")) or not 1 <= x["cada"] <= semanas:
            err.append(f"«medidor.lectura» lleva {{cada, titulo, descripcion, normal}}: «cada» va de 1 a {semanas} semanas")
        else:
            for k, m, obl in (("titulo", "max_titulo_evento", True), ("descripcion", "max_texto_evento", True), ("normal", "max_texto_presion", False)):
                msg = texto(x.get(k), reglas[m], reglas, obl)
                if msg:
                    err.append(f"«medidor.lectura.{k}» {msg}")


def autoprueba(validar, base: dict, args: tuple) -> list:
    """Casos malos y buenos del medidor y de las ramas (como tests/test_epocas_medidor.gd)."""
    reglas = args[0]
    ev = {"id": "esc_x", "tipo": "programado", "etapa": "gobierno", "dia_objetivo": 10, "titulo": "Hecho", "descripcion": "Algo pasa.",
          "opciones": [{"texto": "Sí", "efectos": [], "cadena": {"evento": "esc_y", "semanas": 3}}, {"texto": "No", "efectos": []}]}
    rama = {"id": "esc_y", "tipo": "cadena", "etapa": "gobierno", "titulo": "Después", "descripcion": "Sigue.", "opciones": [{"texto": "Ok", "efectos": []}]}
    aviso = {"titulo": "Paros", "descripcion": "$rotulo llega a $valor."}
    ok = {"id": "pol", "rotulo": "Polarización", "inicial": 40, "semanal": 0.5, "desde": 1, "hasta": 10, "sigue": [{"ind": "cohesion", "peso": -0.5}],
          "decisiones": [{"evento": "esc_x", "deltas": [-5, 5]}], "carteras": ["min_interior"], "rebote": 20,
          "tramos": [{"desde": 60, "texto": "Paros", "efectos": [{"ind": "aprobacion", "delta": -0.5}], "economia": {"inflacion": 1}, "aviso": aviso, "censura": True}],
          "votacion": {"semana": 5, "umbral": 50, "si": dict(aviso, efectos=[{"ind": "capital", "delta": 2}]), "no": aviso},
          "lectura": {"cada": 4, "titulo": "Lectura", "descripcion": "$rotulo: $valor. $estado", "normal": "Calma."}}
    con = lambda **k: dict(base, eventos=[ev, rama], medidor=dict(ok, **k))  # noqa: E731
    malos = [dict(base, medidor=[]), con(inicial=101), con(semanal=reglas["max_semanal_medidor"] + 1), con(otra=1), con(rotulo=""),
             con(decisiones=[{"evento": "esc_z", "deltas": [1]}]), con(decisiones=[{"evento": "esc_x", "deltas": [1, 2, 3]}]),
             con(decisiones=[{"evento": "esc_x", "deltas": [reglas["max_delta_medidor"] + 1]}]), con(sigue=[{"ind": "suerte", "peso": 1}]),
             con(carteras=["min_magia"]), con(tramos=[dict(ok["tramos"][0], desde=70, hasta=60)]), con(tramos=[dict(ok["tramos"][0], economia={"pib_magico": 1})]),
             con(tramos=[dict(ok["tramos"][0], efectos=[{"ind": "capital", "delta": 9}])]), con(tramos=[dict(ok["tramos"][0], censura="si")]),
             con(tramos=[ok["tramos"][0]] * (reglas["max_tramos_medidor"] + 1)), con(votacion={"semana": 0, "umbral": 50, "si": aviso, "no": aviso}),
             con(votacion={"semana": 5, "umbral": 50, "si": aviso}), con(hasta=999), con(desde=5, hasta=2),
             con(lectura={"cada": 0, "titulo": "a", "descripcion": "b"}), con(lectura={"cada": 2, "titulo": "", "descripcion": "b"}),
             con(lectura={"cada": 2, "titulo": "a", "descripcion": "b", "otra": 1}),
             dict(base, eventos=[dict(ev, opciones=[{"texto": "a", "efectos": [], "cadena": {"evento": "esc_x", "semanas": 2}}]), rama]),
             dict(base, eventos=[ev, dict(rama, tipo="programado")]), dict(base, eventos=[ev, dict(rama, dia_objetivo=3)]),
             dict(base, eventos=[dict(ev, opciones=[{"texto": "a", "efectos": []}]), rama]),
             dict(base, eventos=[dict(ev, opciones=[{"texto": "a", "efectos": [], "cadena": {"evento": "esc_y", "semanas": 0}}]), rama])]
    fallos = []
    for c in malos:
        if not validar(c, *args):
            fallos.append(f"autoprueba del medidor: {str(c.get('medidor', c.get('eventos')))[:90]} no se rechaza")
    for c in (con(), dict(base, eventos=[ev, rama]), dict(base, eventos=[ev, rama], medidor={"id": "x", "rotulo": "X", "inicial": 0})):
        err = validar(c, *args)
        if err:
            fallos.append(f"autoprueba del medidor: un caso bueno se rechaza: {err}")
    return fallos
