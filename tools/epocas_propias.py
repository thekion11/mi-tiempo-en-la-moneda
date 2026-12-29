#!/usr/bin/env python3
"""Cartas y eventos genéricos escritos para las épocas (docs/EPOCAS.md › «Cartas y eventos de la época»).

Contenido curado a mano, fuera de la huella: tools/epocas_cartas_propias.json (cartas con un hecho real y su fuente) y
tools/epocas_eventos_propios.json (situaciones que se repiten en un período: terremotos, epidemias, huelgas, crisis). Cada entrada lleva
«desde» y «hasta» (un año entero o una fecha AAAA-MM-DD) y, si el bando importa, «gobiernos» o «no_gobiernos»; tools/importar_epocas.py los
copia a data/epocas/indice.json › escenario.propias y Epoca.a_escenario (sim/epoca_propias.gd) los lleva al escenario de cada gobierno cuyo
período real, [desde, hasta), toca ese rango (`toca`, = EpocaPropias.ventana): las cartas en el campo «cartas» y los eventos al final de
«eventos», con id «esc_g_…», dentro de ese cruce.

Revisión: cada carta y cada evento debe pasar el validador de escenarios (tools/validar_escenarios.py: el mismo formato y las mismas
cotas que GDScript) dentro de un escenario de prueba; años enteros o fechas AAAA-MM-DD de 1541 a 2030 con desde ≤ hasta; «gobiernos» o
«no_gobiernos» (no los dos) con gobiernos que existen, sin repetir; «salvo_hechos» solo en eventos, con hechos que existen; ids únicos; dato real y fuente en
cada carta y fuente en cada evento; sin enlaces. Balance de las épocas (revisión de PR #262; las cotas del validador son de seguridad y
quedan por encima): la aprobación que suma una carta propia no pasa de los topes de abajo, porque en los mazos chicos de las épocas cada
carta vuelve decenas de veces por mandato (el bot experto llegaba a 80-87 en 1541 y 91-96 en 1831, frente a 69-80 en una partida normal);
y las cartas de obras, vivienda, transportes y descentralización dan aprobación regional (docs/DECISIONES.md §CA). Las menciones de personas no utilizables las revisa importar_epocas.py --verificar sobre
indice.json (recorre todos sus textos).

Uso:
  python3 tools/epocas_propias.py              revisa los archivos y su copia en indice.json (corre también en importar_epocas.py --verificar)
  python3 tools/epocas_propias.py --resumen    cartas y eventos que recibe un gobierno de cada año de muestra y cada gobierno de la colección
"""
import json
import sys
from datetime import date, timedelta
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
import validar_escenarios as ve  # noqa: E402
import epocas_mecanicas as em  # noqa: E402  (ramas y mecánicas de época, ronda 2: escenario.propias.ramas y .mecanicas)

TOOLS = Path(__file__).resolve().parent
CARTAS = TOOLS / "epocas_cartas_propias.json"
EVENTOS = TOOLS / "epocas_eventos_propios.json"
INDICE = ve.DATA / "epocas" / "indice.json"
ANIO_MIN, ANIO_MAX = 1541, 2030
PREFIJO_EVENTO = "esc_g_"  # = EpocaPropias.PREFIJO_EVENTO
# Topes de aprobación positiva de una carta propia (política de contenido, fuera de sim/): por costo, en efectos nacionales y regionales,
# en el diferido, y para una carta «gratis» (sin ningún costo: caja, capital, cohesión o aprobación negativos, riesgo de ejecución o rival
# positivos, sección de riesgo o ley), la suma de toda su aprobación hasta GRATIS × el tope nacional. «campana» no pasa del delta.
TOPE_NACIONAL = {1: 1.0, 2: 2.0, 3: 3.0}
TOPE_REGIONAL = {1: 1.1, 2: 2.2, 3: 3.3}
TOPE_DIFERIDO = 1.0
GRATIS = 0.5
CATEGORIAS_REGIONALES = ("obras", "vivienda", "transportes", "descentralizacion")
NACIONALES_PERMITIDAS = {"esc_c_ale_juntas_vecinos"}  # Ley 16.880 (1968): organizaciones comunitarias de todo el país
MUESTRA = (1541, 1600, 1700, 1788, 1810, 1823, 1833, 1861, 1891, 1910, 1925, 1938, 1958, 1970)


def leer(ruta: Path) -> dict:
    return json.loads(ruta.read_text(encoding="utf-8"))


def _contexto() -> tuple:
    reglas = leer(ve.DATA / "escenarios" / "reglas.json")
    coalicion = leer(ve.DATA / "coalicion.json")
    ministros = leer(ve.DATA / "ministros.json")
    regiones = {r["id"] for r in leer(ve.DATA / "regiones.json")}
    leyes = leer(ve.DATA / "leyes.json")
    return reglas, coalicion, ministros, regiones, leyes["hemiciclo"], leyes, ve.catalogo_juego()


def limite(v, fin: bool) -> str:
    """Un límite «desde»/«hasta» como AAAA-MM-DD: una fecha tal cual; un año, su 1 de enero o su 31 de diciembre (= EpocaPropias._limite)."""
    return v if isinstance(v, str) else f"{v:04d}-{'12-31' if fin else '01-01'}"


def _limite_ok(v) -> bool:
    if isinstance(v, str):
        return bool(em._fecha(v)) and ANIO_MIN <= int(v[:4]) <= ANIO_MAX
    return isinstance(v, int) and not isinstance(v, bool) and ANIO_MIN <= v <= ANIO_MAX


def _rango(x: dict, donde: str, err: list, gobs: set) -> None:
    d, h = x.get("desde"), x.get("hasta")
    if not (_limite_ok(d) and _limite_ok(h) and limite(d, False) <= limite(h, True)):
        err.append(f"{donde}: «desde» y «hasta» van como años enteros o fechas AAAA-MM-DD de {ANIO_MIN} a {ANIO_MAX}, con desde ≤ hasta")
    listas = [k for k in ("gobiernos", "no_gobiernos") if k in x]
    for k in listas:
        v = x[k]
        if not (isinstance(v, list) and v and all(isinstance(g, str) and g in gobs for g in v) and len(set(v)) == len(v)):
            err.append(f"{donde}: «{k}» es una lista de gobiernos que existen, sin repetir")
    if len(listas) > 1:
        err.append(f"{donde}: «gobiernos» o «no_gobiernos», no los dos")


def _fecha_gob(f: str, ce: dict) -> str:
    """AAAA-MM-DD de la fecha de un gobierno (AAAA-MM: el medio del mes; AAAA: el medio del año; AAAA/AAAA: el medio de los dos, con la
    división entera hacia cero de GDScript sobre los días desde 1970), como EpocaEventos._dias."""
    if "/" in f:
        e0 = date(1970, 1, 1).toordinal()
        a, b = (date.fromisoformat(_fecha_gob(x, ce)).toordinal() - e0 for x in f.split("/", 1))
        return date.fromordinal(e0 + int((a + b) / 2)).isoformat()
    p = f.split("-")
    if len(p) >= 3:
        return f
    if len(p) == 2:
        return f"{f}-{int(ce.get('dia_mitad_mes', 1)):02d}"
    return f"{f}-{int(ce.get('mes_mitad_anio', 1)):02d}-{int(ce.get('dia_mitad_anio', 1)):02d}"


_HECHOS: dict = {}


def hechos_por_gobierno() -> dict:
    """Ids de los hechos reales de cada gobierno (data/epocas/<época>.json › gobiernos[].eventos), para «salvo_hechos»."""
    if _HECHOS:
        return _HECHOS
    for f in sorted((ve.DATA / "epocas").glob("*.json")):
        for g in leer(f).get("gobiernos", []):
            if isinstance(g, dict) and "id" in g:
                _HECHOS[str(g["id"])] = {str(e.get("id")) for e in g.get("eventos", []) if isinstance(e, dict)}
    return _HECHOS


def hechos() -> set:
    """Ids de todos los hechos reales de los gobiernos, para revisar «salvo_hechos»."""
    return set().union(*hechos_por_gobierno().values())


def toca(x: dict, gid: str, desde: str, hasta: str, ce: dict, propios: set | None = None) -> bool:
    """¿La entrada vale para el gobierno `gid` de [desde, hasta)? (= EpocaPropias.ventana no vacía). Con `propios` (ids de los hechos
    reales del gobierno), un evento con «salvo_hechos» que nombra alguno no vale (R1-épocas #317, como EpocaPropias.eventos)."""
    if ("gobiernos" in x and gid not in x["gobiernos"]) or gid in x.get("no_gobiernos", []):
        return False
    if propios is not None and any(h in propios for h in x.get("salvo_hechos", [])):
        return False
    g0, g1 = _fecha_gob(desde, ce), _fecha_gob(hasta, ce)
    ultimo = max(g0, (date.fromisoformat(g1) - timedelta(days=1)).isoformat())
    return max(limite(x["desde"], False), g0) <= min(limite(x["hasta"], True), ultimo)


def evento_escenario(x: dict, dia: int = 1) -> dict:
    """El evento como lo escribe EpocaPropias.eventos (id con prefijo, tipo, etapa y día)."""
    return dict(x, id=PREFIJO_EVENTO + str(x.get("id", "")), tipo="programado", etapa="gobierno", dia_objetivo=dia)


def _costo(e: dict) -> bool:
    i, v = e.get("ind"), e.get("delta", 0)
    return (i in ("fiscal", "capital", "cohesion", "aprobacion") and v < 0) or (i in ("riesgo_ejecucion", "rival") and v > 0)


def balance(c: dict) -> list:
    """Errores de balance de una carta propia (topes de aprobación de la cabecera)."""
    err = []
    k = c.get("costo_pa")
    if k not in TOPE_NACIONAL:
        return err  # el validador ya dice que el costo no sirve
    dif = c["diferido"]["efectos"] if isinstance(c.get("diferido"), dict) else []
    secciones = (("efectos", c.get("efectos") or []), ("diferido", dif))
    positivos = []
    for sec, efs in secciones:
        for e in efs:
            if e.get("ind") != "aprobacion" or not isinstance(e.get("delta"), (int, float)) or e["delta"] <= 0:
                continue
            positivos.append(e)
            regional = e.get("alcance") == "regional"
            tope = TOPE_DIFERIDO if sec == "diferido" else (TOPE_REGIONAL if regional else TOPE_NACIONAL)[k]
            if e["delta"] > tope + 1e-9:
                err.append(f"aprobación {'regional' if regional else 'nacional'} de {e['delta']:g} en «{sec}» con costo {k} (tope {tope:g})")
            if isinstance(e.get("campana"), (int, float)) and e["campana"] > e["delta"] + 1e-9:
                err.append(f"«campana» ({e['campana']:g}) mayor que la aprobación ({e['delta']:g})")
            if sec == "efectos" and not regional and c.get("categoria") in CATEGORIAS_REGIONALES and c.get("id") not in NACIONALES_PERMITIDAS:
                err.append(f"una carta de {c.get('categoria')} da aprobación regional (§CA), no nacional")
    todos = (c.get("efectos") or []) + dif
    gratis = not any(_costo(e) for e in todos) and not isinstance(c.get("riesgo"), dict) and not (c.get("requisitos") or {}).get("ley")
    nac = sum(e["delta"] for e in positivos if e.get("alcance") != "regional")
    if gratis and nac > GRATIS * TOPE_NACIONAL[k] + 1e-9:
        err.append(f"carta sin ningún costo con {nac:g} de aprobación (tope {GRATIS * TOPE_NACIONAL[k]:g})")
    return err


def revisar(cartas: dict, eventos: dict, ctx: tuple) -> list:
    """Errores de los dos archivos curados (ver la cabecera)."""
    err: list = []
    base = leer(ve.DATA / "escenarios" / "chile_2025.json")
    gobs = set(em.gobiernos())
    for nombre, doc, clave in (("cartas", cartas, "carta"), ("eventos", eventos, "evento")):
        if not isinstance(doc.get("nota"), str) or not isinstance(doc.get(nombre), list) or set(doc) != {"nota", nombre}:
            err.append(f"{nombre}: el archivo lleva solo «nota» y «{nombre}» (una lista)")
            continue
        vistos: set = set()
        for i, x in enumerate(doc[nombre]):
            donde = f"{nombre}[{i}]"
            if not isinstance(x, dict) or not {"desde", "hasta", clave} <= set(x) <= {"desde", "hasta", clave, "fecha", "gobiernos", "no_gobiernos", "salvo_hechos"} \
                    or not isinstance(x.get(clave), dict) or not (_limite_ok(x.get("desde")) and _limite_ok(x.get("hasta"))) \
                    or ("fecha" in x and (clave != "evento" or not em._fecha(x["fecha"]) or not limite(x["desde"], False) <= x["fecha"] <= limite(x["hasta"], True))):
                err.append(f"{donde}: cada entrada lleva «desde», «hasta», «{clave}», quizá «gobiernos» o «no_gobiernos» y, si es un evento, una «fecha» AAAA-MM-DD dentro del rango y «salvo_hechos»")
                continue
            if "salvo_hechos" in x:  # R1-épocas #317: hechos reales que ya son el mismo suceso (EpocaPropias no suma el evento a su gobierno)
                sh = x["salvo_hechos"]
                if clave != "evento" or not isinstance(sh, list) or not sh or len(set(map(str, sh))) != len(sh) or not all(isinstance(h, str) and h in hechos() for h in sh):
                    err.append(f"{donde}: «salvo_hechos» es solo de eventos: una lista sin repetir de ids de hechos de data/epocas (gobiernos[].eventos)")
            _rango(x, donde, err, gobs)
            c = x[clave]
            cid = c.get("id")
            donde = f"{nombre} «{cid}»"
            if not isinstance(cid, str) or cid in vistos:
                err.append(f"{donde}: id que falta o se repite")
            vistos.add(cid)
            if clave == "carta":
                if not str(c.get("dato_real", "")).strip() or not str(c.get("fuente", "")).strip():
                    err.append(f"{donde}: cada carta lleva su hecho real («dato_real») y su fuente")
                err += [f"{donde}: {m}" for m in balance(c)]
                e = dict(base, cartas=[c])
            else:
                if not str(c.get("fuente", "")).strip():
                    err.append(f"{donde}: cada evento lleva su fuente")
                if any(k in c for k in ("tipo", "etapa", "dia_objetivo", "meta")):
                    err.append(f"{donde}: tipo, etapa y día los pone Epoca.a_escenario; sin «meta» (no es un hecho fechado)")
                e = dict(base, eventos=[evento_escenario(c)])
            err += [f"{donde}: {m}" for m in ve.validar(e, *ctx)]
    return err + em.revisar(ctx, base, eventos.get("eventos", []) if isinstance(eventos.get("eventos"), list) else [])


def copia_indice() -> dict:
    """Lo que tools/importar_epocas.py copia a data/epocas/indice.json › escenario.propias."""
    return {"nota": "Copia de tools/epocas_cartas_propias.json y tools/epocas_eventos_propios.json (contenido curado con su fuente; ver "
                    "esos archivos). Epoca.a_escenario lleva al escenario de cada gobierno las cartas («cartas») y los eventos genéricos "
                    "(«eventos», id «esc_g_…») cuyo rango de años toca el período del gobierno (sim/epoca_propias.gd); «ramas» "
                    "(tools/epocas_ramas.json, sim/epoca_ramas.gd) y «mecanicas» (tools/epocas_mecanicas.json, sim/epoca_mecanica.gd).",
            "cartas": leer(CARTAS)["cartas"], "eventos": leer(EVENTOS)["eventos"], "ramas": em.leer(em.RAMAS)["ramas"],
            "mecanicas": em.leer(em.MECANICAS)["mecanicas"]}


def errores_indice(copia: dict) -> list:
    """Errores de los archivos curados y de su copia en indice.json (para tools/importar_epocas.py --verificar)."""
    err = [f"tools/epocas_propias: {x}" for x in revisar(leer(CARTAS), leer(EVENTOS), _contexto())]
    if copia != copia_indice():
        err.append("indice.json: escenario.propias no coincide con tools/epocas_cartas_propias.json y tools/epocas_eventos_propios.json (vuelve a importar)")
    return err


def autoprueba(ctx: tuple) -> list:
    """Pruebas negativas: cada error inyectado debe detectarse."""
    cartas, eventos = leer(CARTAS), leer(EVENTOS)
    c0, e0 = cartas["cartas"][0], eventos["eventos"][0]
    casos = {
        "año fuera de rango": ({"cartas": [dict(c0, desde=1200)]}, None),
        "desde después de hasta": ({"cartas": [dict(c0, desde=1900, hasta=1800)]}, None),
        "año que no es entero": (None, {"eventos": [dict(e0, hasta="1900")]}),
        "carta sin fuente": ({"cartas": [dict(c0, carta=dict(c0["carta"], fuente=""))]}, None),
        "carta sin hecho real": ({"cartas": [dict(c0, carta={k: v for k, v in c0["carta"].items() if k != "dato_real"})]}, None),
        "carta con costo fuera de rango": ({"cartas": [dict(c0, carta=dict(c0["carta"], costo_pa=9))]}, None),
        "carta más fuerte que el catálogo": ({"cartas": [dict(c0, carta=dict(c0["carta"], efectos=[{"ind": "capital", "delta": 99}]))]}, None),
        "carta con enlace": ({"cartas": [dict(c0, carta=dict(c0["carta"], fuente="ver http://x"))]}, None),
        "id repetido": ({"cartas": [c0, c0]}, None),
        "evento sin fuente": (None, {"eventos": [dict(e0, evento=dict(e0["evento"], fuente=""))]}),
        "evento con fecha real": (None, {"eventos": [dict(e0, evento=dict(e0["evento"], meta={"fecha_real": "1650"}))]}),
        "evento con delta grande": (None, {"eventos": [dict(e0, evento=dict(e0["evento"], opciones=[{"texto": "a", "efectos": [{"ind": "capital", "delta": 20}]}]))]}),
        "entrada con clave desconocida": (None, {"eventos": [dict(e0, otra=1)]}),
        "evento con fecha fuera de su rango": (None, {"eventos": [dict(e0, fecha="2001-01-01")]}),
        "salvo_hechos con un hecho que no existe": (None, {"eventos": [dict(e0, salvo_hechos=["ev_no_existe"])]}),
        "salvo_hechos en una carta": ({"cartas": [dict(c0, salvo_hechos=["ev_1960_terremoto"])]}, None),
        "fecha que no existe": ({"cartas": [dict(c0, hasta="1810-02-30")]}, None),
        "fecha antes del rango": ({"cartas": [dict(c0, desde="1810-09-18", hasta=1809)]}, None),
        "gobierno que no existe": ({"cartas": [dict(c0, gobiernos=["gob_nadie_1700"])]}, None),
        "lista de gobiernos vacía": (None, {"eventos": [dict(e0, no_gobiernos=[])]}),
        "gobiernos y no_gobiernos juntos": ({"cartas": [dict(c0, gobiernos=["gob_valdivia_1541"], no_gobiernos=["gob_hurtado_1557"])]}, None),
        "aprobación nacional sobre el tope": ({"cartas": [dict(c0, carta=dict(c0["carta"], efectos=[{"ind": "fiscal", "delta": -1},
                                                                                                   {"ind": "aprobacion", "delta": 2.5, "alcance": "nacional", "campana": 1}]))]}, None),
        "aprobación regional sobre el tope": ({"cartas": [dict(c0, carta=dict(c0["carta"], efectos=[{"ind": "fiscal", "delta": -1},
                                                                                                   {"ind": "aprobacion", "delta": 4.4, "alcance": "regional", "campana": 1}]))]}, None),
        "aprobación en el diferido sobre el tope": ({"cartas": [dict(c0, carta=dict(c0["carta"], diferido={"semanas": 4, "texto": "Más.", "efectos": [
            {"ind": "aprobacion", "delta": 2.5, "alcance": "nacional", "campana": 1}]}))]}, None),
        "campaña mayor que la aprobación": ({"cartas": [dict(c0, carta=dict(c0["carta"], efectos=[{"ind": "capital", "delta": -1},
                                                                                                 {"ind": "aprobacion", "delta": 0.5, "alcance": "nacional", "campana": 1}]))]}, None),
        "carta gratis con aprobación llena": ({"cartas": [dict(c0, carta=dict(c0["carta"], efectos=[{"ind": "cohesion", "delta": 1},
                                                                                                   {"ind": "aprobacion", "delta": 1, "alcance": "nacional", "campana": 1}]))]}, None),
        "obra con aprobación nacional": ({"cartas": [dict(c0, carta=dict(c0["carta"], categoria="obras", efectos=[{"ind": "fiscal", "delta": -1},
                                                                                                             {"ind": "aprobacion", "delta": 0.5, "alcance": "nacional", "campana": 0.5}]))]}, None),
    }
    fallos = em.autoprueba(ctx, leer(ve.DATA / "escenarios" / "chile_2025.json"), eventos["eventos"])
    for nombre, (c, e) in casos.items():
        if not revisar(dict(cartas, **c) if c else cartas, dict(eventos, **e) if e else eventos, ctx):
            fallos.append(f"autoprueba: «{nombre}» no se detecta")
    return fallos


def _gobiernos() -> list:
    ind = leer(INDICE)
    return [(g["id"], g["desde"], g["hasta"]) for e in ind["epocas"] for g in e["gobiernos"]]


def resumen() -> None:
    cartas, eventos = leer(CARTAS)["cartas"], leer(EVENTOS)["eventos"]
    ce = leer(INDICE)["escenario"]["eventos"]
    for a in MUESTRA:
        d, h = f"{a}-01-01", f"{a + 1}-01-01"
        print(f"un gobierno de todo {a}: {sum(toca(x, '', d, h, ce) for x in cartas)} cartas y {sum(toca(x, '', d, h, ce) for x in eventos)} eventos propios")
    hp = hechos_por_gobierno()
    for gid, d, h in _gobiernos():
        print(f"{gid} ({d} a {h}): {sum(toca(x, gid, d, h, ce) for x in cartas)} cartas, {sum(toca(x, gid, d, h, ce, hp.get(gid, set())) for x in eventos)} eventos")


def main() -> int:
    if "--resumen" in sys.argv:
        resumen()
        return 0
    ctx = _contexto()
    err = revisar(leer(CARTAS), leer(EVENTOS), ctx) + autoprueba(ctx)
    ind = leer(INDICE).get("escenario", {})
    if ind.get("propias") != copia_indice():
        err.append("indice.json: escenario.propias no coincide con los archivos curados (python3 tools/importar_epocas.py)")
    for x in err:
        print("ERROR:", x)
    if not err:
        print(f"OK: {len(leer(CARTAS)['cartas'])} cartas y {len(leer(EVENTOS)['eventos'])} eventos propios de época, válidos y copiados en indice.json")
    return 1 if err else 0


if __name__ == "__main__":
    sys.exit(main())
