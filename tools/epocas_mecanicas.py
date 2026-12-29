"""Ramas de los hechos y mecánicas propias de época (ronda 2; docs/EPOCAS.md › «Mecánicas y ramas de época»), para tools/epocas_propias.py.

Contenido curado a mano, fuera de la huella: tools/epocas_ramas.json (opciones con más caminos para huelgas y protestas, y sus eventos en
cadena; sim/epoca_ramas.gd) y tools/epocas_mecanicas.json (un medidor por gobierno: polarización de la Unidad Popular, rotativa
ministerial, frente de guerra, garantías de 1988; sim/epoca_mecanica.gd). tools/importar_epocas.py los copia a indice.json ›
escenario.propias. Revisión: cada rama apunta a un hecho con opciones (nunca a un aviso de memoria) y sus eventos pasan el validador de
escenarios; cada mecánica nombra gobiernos que existen (uno por gobierno), fechas dentro del gobierno y decisiones de eventos que ese
gobierno trae (un hecho suyo o un evento propio de su época), y su medidor y su economía pasan el validador de escenarios."""
import json
from datetime import date
from pathlib import Path

import validar_escenarios as ve

TOOLS = Path(__file__).resolve().parent
RAMAS = TOOLS / "epocas_ramas.json"
MECANICAS = TOOLS / "epocas_mecanicas.json"
PREFIJO_RAMA = "esc_r_"  # = EpocaRamas.PREFIJO
PREFIJO_HECHO = "esc_"
PREFIJO_PROPIO = "esc_g_"  # = EpocaPropias.PREFIJO_EVENTO
CLAVES_MECANICA = {"gobiernos", "medidor", "economia"}
FECHAS = ("desde_fecha", "hasta_fecha")


def leer(ruta: Path) -> dict:
    return json.loads(ruta.read_text(encoding="utf-8"))


def gobiernos() -> dict:
    """{gob_id: (desde, hasta, {id del hecho en el escenario: opciones})} de data/epocas/*.json."""
    out = {}
    for f in sorted((ve.DATA / "epocas").glob("*.json")):
        d = leer(f)
        for g in d.get("gobiernos", []) if isinstance(d.get("gobiernos"), list) else []:
            hechos = {PREFIJO_HECHO + h["id"]: len(h.get("opciones") or []) for h in g.get("eventos", []) if isinstance(h, dict) and "id" in h}
            out[g["id"]] = (str(g["desde"]), str(g["hasta"]), hechos)
    return out


def _fecha(t) -> str:
    """AAAA-MM-DD válida, o "" si no lo es."""
    try:
        return date.fromisoformat(t).isoformat() if isinstance(t, str) and len(t) == 10 else ""
    except ValueError:
        return ""


def _stub(eid: str, n: int, tipo: str = "programado", opciones=None) -> dict:
    ev = {"id": eid, "tipo": tipo, "etapa": "gobierno", "titulo": "Hecho", "descripcion": "Algo pasa.",
          "opciones": opciones if opciones is not None else [{"texto": f"Opción {i + 1}", "efectos": []} for i in range(n)]}
    if tipo == "programado":
        ev["dia_objetivo"] = 10
    return ev


def _cadena(ops: list) -> list:
    """Opciones con la «cadena» escrita con el prefijo de las ramas (como EpocaRamas._opciones)."""
    out = []
    for op in ops if isinstance(ops, list) else []:
        o = dict(op) if isinstance(op, dict) else op
        if isinstance(o, dict) and isinstance(o.get("cadena"), dict):
            o["cadena"] = dict(o["cadena"], evento=PREFIJO_RAMA + str(o["cadena"].get("evento", "")))
        out.append(o)
    return out


def revisar_ramas(doc: dict, ctx: tuple, base: dict, gobs: dict) -> list:
    err: list = []
    if set(doc) != {"nota", "ramas"} or not isinstance(doc.get("ramas"), list):
        return ["ramas: el archivo lleva solo «nota» y «ramas» (una lista)"]
    hechos = {h: n for _, _, hs in gobs.values() for h, n in hs.items()}
    vistos: set = set()
    for x in doc["ramas"]:
        if not isinstance(x, dict) or set(x) != {"evento", "opciones", "siguientes"}:
            err.append(f"rama {str(x)[:60]}: lleva «evento», «opciones» y «siguientes»")
            continue
        quien = f"rama «{x['evento']}»"
        if hechos.get(x["evento"], 0) < 1:
            err.append(f"{quien}: no es un hecho de las épocas con opciones (un aviso de memoria nunca recibe ramas)")
        sig = []
        for s in x["siguientes"] if isinstance(x["siguientes"], list) else []:
            sid = PREFIJO_RAMA + str(s.get("id", "")) if isinstance(s, dict) else ""
            if sid in vistos:
                err.append(f"{quien}: el evento en cadena «{sid}» se repite")
            vistos.add(sid)
            if not isinstance(s, dict) or not str(s.get("fuente", "")).strip():
                err.append(f"{quien}: cada evento en cadena lleva su fuente")
                continue
            sig.append(dict(_stub(sid, 0, "cadena", _cadena(s.get("opciones"))), **{k: s[k] for k in ("titulo", "descripcion", "familia", "fuente", "historia") if k in s}))
        pedidos = {o["cadena"]["evento"] for e in [{"opciones": _cadena(x["opciones"])}] + sig for o in e["opciones"] if isinstance(o, dict) and "cadena" in o}
        err += [f"{quien}: el evento en cadena «{s['id']}» no lo pide ninguna opción" for s in sig if s["id"] not in pedidos]
        e = dict(base, eventos=[_stub(x["evento"], 0, opciones=_cadena(x["opciones"]))] + sig)
        err += [f"{quien}: {m}" for m in ve.validar(e, *ctx)]
    return err


def revisar_mecanicas(doc: dict, ctx: tuple, base: dict, gobs: dict, eventos: list) -> list:
    err: list = []
    if set(doc) != {"nota", "mecanicas"} or not isinstance(doc.get("mecanicas"), list):
        return ["mecánicas: el archivo lleva solo «nota» y «mecanicas» (una lista)"]
    usados: set = set()
    import epocas_propias as ep  # noqa: PLC0415  (ep importa este módulo: aquí, no arriba)
    ce = leer(ve.DATA / "epocas" / "indice.json").get("escenario", {}).get("eventos", {})  # una vez, fuera del recorrido
    for x in doc["mecanicas"]:
        if not isinstance(x, dict) or not set(x) <= CLAVES_MECANICA or not isinstance(x.get("gobiernos"), list) or not isinstance(x.get("medidor"), dict):
            err.append(f"mecánica {str(x)[:60]}: lleva «gobiernos» (lista), «medidor» y, si quiere, «economia»")
            continue
        m = json.loads(json.dumps(x["medidor"]))
        quien = f"mecánica «{m.get('id')}» de {', '.join(map(str, x['gobiernos']))}"
        for g in x["gobiernos"]:
            if g not in gobs or g in usados:
                err.append(f"{quien}: «{g}» no es un gobierno de las épocas o ya tiene una mecánica")
                continue
            usados.add(g)
            d, h = gobs[g][0], gobs[g][1]
            fechas = [m.get(k) for k in FECHAS if k in m] + ([m["votacion"].get("fecha")] if isinstance(m.get("votacion"), dict) else [])
            for f in fechas:
                if not _fecha(f) or not d[:len(f)] <= f[:len(d)] or not f[:len(h)] <= h:
                    err.append(f"{quien}: la fecha «{f}» no es una fecha AAAA-MM-DD dentro del gobierno {g} ({d} a {h})")
        for k in FECHAS:
            m.pop(k, None)
        if isinstance(m.get("votacion"), dict):
            m["votacion"].pop("fecha", None)
            m["votacion"]["semana"] = 1
        stubs = []
        for dx in m.get("decisiones", []) if isinstance(m.get("decisiones"), list) else []:
            eid = dx.get("evento", "") if isinstance(dx, dict) else ""
            if eid.startswith(PREFIJO_PROPIO):  # su ventana toca el gobierno; que GDScript lo coloque de verdad (tope de eventos y semana
                # libre) lo revisa tests/test_epoca_propias_fechas.gd sobre el escenario armado
                ok = any(e["evento"]["id"] == eid[len(PREFIJO_PROPIO):] and any(ep.toca(e, g, gobs[g][0], gobs[g][1], ce)
                         for g in x["gobiernos"] if g in gobs) for e in eventos)
            else:
                ok = any(gobs[g][2].get(eid, 0) >= len(dx.get("deltas") or []) for g in x["gobiernos"] if g in gobs)
            if not ok:
                err.append(f"{quien}: la decisión «{eid}» no es un evento con opciones de esos gobiernos")
            stubs.append(_stub(eid, max(1, len(dx.get("deltas") or []) if isinstance(dx, dict) else 1)))
        e = dict(base, eventos=stubs, medidor=m)
        if "economia" in x:
            e["economia"] = {"indicadores": x["economia"]}
        err += [f"{quien}: {msg}" for msg in ve.validar(e, *ctx)]
    return err


def revisar(ctx: tuple, base: dict, eventos: list) -> list:
    gobs = gobiernos()
    return revisar_ramas(leer(RAMAS), ctx, base, gobs) + revisar_mecanicas(leer(MECANICAS), ctx, base, gobs, eventos)


def autoprueba(ctx: tuple, base: dict, eventos: list) -> list:
    """Pruebas negativas: cada error inyectado debe detectarse."""
    gobs = gobiernos()
    r, mc = leer(RAMAS), leer(MECANICAS)
    r0, m0 = r["ramas"][0], mc["mecanicas"][0]
    memoria = next(h for _, _, hs in gobs.values() for h, n in hs.items() if n == 0)
    sig0 = r0["siguientes"][0]
    casos_r = {"rama a un aviso de memoria": [dict(r0, evento=memoria)], "rama a un hecho que no existe": [dict(r0, evento="esc_ev_nada")],
               "evento en cadena sin fuente": [dict(r0, siguientes=[dict(sig0, fuente="")] + r0["siguientes"][1:])],
               "cadena a un evento que no existe": [dict(r0, opciones=[dict(r0["opciones"][0], cadena={"evento": "nada", "semanas": 2})] + r0["opciones"][1:])],
               "cadena de cero semanas": [dict(r0, opciones=[dict(r0["opciones"][0], cadena=dict(r0["opciones"][0]["cadena"], semanas=0))] + r0["opciones"][1:])],
               "delta grande en una rama": [dict(r0, opciones=[{"texto": "a", "efectos": [{"ind": "capital", "delta": 20}]}] + r0["opciones"][1:])]}
    casos_m = {"gobierno que no existe": [dict(m0, gobiernos=["gob_nadie"])], "gobierno repetido": [m0, m0],
               "fecha fuera del gobierno": [dict(m0, medidor=dict(m0["medidor"], hasta_fecha="1999-01-01"))],
               "fecha mal escrita": [dict(m0, medidor=dict(m0["medidor"], desde_fecha="1971-13-40"))],
               "decisión de otro gobierno": [dict(m0, medidor=dict(m0["medidor"], decisiones=[{"evento": "esc_ev_1988_noche", "deltas": [1, 2]}]))],
               "semanal fuera de tope": [dict(m0, medidor=dict(m0["medidor"], semanal=50))],
               "inflación más allá del techo": [dict(m0, economia={"inflacion": {"max": 900}})]}
    fallos = []
    for nombre, lista in casos_r.items():
        if not revisar_ramas(dict(r, ramas=lista), ctx, base, gobs):
            fallos.append(f"autoprueba de ramas: «{nombre}» no se detecta")
    for nombre, lista in casos_m.items():
        if not revisar_mecanicas(dict(mc, mecanicas=lista), ctx, base, gobs, eventos):
            fallos.append(f"autoprueba de mecánicas: «{nombre}» no se detecta")
    return fallos
