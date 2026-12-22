#!/usr/bin/env python3
"""Cartas y eventos genéricos escritos para las épocas (docs/EPOCAS.md › «Cartas y eventos de la época»).

Contenido curado a mano, fuera de la huella: tools/epocas_cartas_propias.json (cartas con un hecho real y su fuente) y
tools/epocas_eventos_propios.json (situaciones que se repiten en un período: terremotos, epidemias, huelgas, crisis). Cada entrada lleva
«desde» y «hasta» (años); tools/importar_epocas.py los copia a data/epocas/indice.json › escenario.propias y Epoca.a_escenario
(sim/epoca_propias.gd) los lleva al escenario de cada gobierno cuyo período toca ese rango: las cartas en el campo «cartas» y los eventos
al final de «eventos», con id «esc_g_…».

Revisión: cada carta y cada evento debe pasar el validador de escenarios (tools/validar_escenarios.py: el mismo formato y las mismas
cotas que GDScript) dentro de un escenario de prueba; años enteros de 1541 a 2030 con desde ≤ hasta; ids únicos; dato real y fuente en
cada carta y fuente en cada evento; sin enlaces. Las menciones de personas no utilizables las revisa importar_epocas.py --verificar sobre
indice.json (recorre todos sus textos).

Uso:
  python3 tools/epocas_propias.py              revisa los archivos y su copia en indice.json (corre también en importar_epocas.py --verificar)
  python3 tools/epocas_propias.py --resumen    cartas y eventos que recibe un gobierno de cada año de muestra y cada gobierno de la colección
"""
import json
import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
import validar_escenarios as ve  # noqa: E402

TOOLS = Path(__file__).resolve().parent
CARTAS = TOOLS / "epocas_cartas_propias.json"
EVENTOS = TOOLS / "epocas_eventos_propios.json"
INDICE = ve.DATA / "epocas" / "indice.json"
ANIO_MIN, ANIO_MAX = 1541, 2030
PREFIJO_EVENTO = "esc_g_"  # = EpocaPropias.PREFIJO_EVENTO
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


def _rango(x: dict, donde: str, err: list) -> None:
    d, h = x.get("desde"), x.get("hasta")
    if not (isinstance(d, int) and isinstance(h, int) and not isinstance(d, bool) and not isinstance(h, bool) and ANIO_MIN <= d <= h <= ANIO_MAX):
        err.append(f"{donde}: «desde» y «hasta» van como años enteros de {ANIO_MIN} a {ANIO_MAX}, con desde ≤ hasta")


def evento_escenario(x: dict, dia: int = 1) -> dict:
    """El evento como lo escribe EpocaPropias.eventos (id con prefijo, tipo, etapa y día)."""
    return dict(x, id=PREFIJO_EVENTO + str(x.get("id", "")), tipo="programado", etapa="gobierno", dia_objetivo=dia)


def revisar(cartas: dict, eventos: dict, ctx: tuple) -> list:
    """Errores de los dos archivos curados (ver la cabecera)."""
    err: list = []
    base = leer(ve.DATA / "escenarios" / "chile_2025.json")
    for nombre, doc, clave in (("cartas", cartas, "carta"), ("eventos", eventos, "evento")):
        if not isinstance(doc.get("nota"), str) or not isinstance(doc.get(nombre), list) or set(doc) != {"nota", nombre}:
            err.append(f"{nombre}: el archivo lleva solo «nota» y «{nombre}» (una lista)")
            continue
        vistos: set = set()
        for i, x in enumerate(doc[nombre]):
            donde = f"{nombre}[{i}]"
            if not isinstance(x, dict) or set(x) != {"desde", "hasta", clave} or not isinstance(x.get(clave), dict):
                err.append(f"{donde}: cada entrada lleva «desde», «hasta» y «{clave}»")
                continue
            _rango(x, donde, err)
            c = x[clave]
            cid = c.get("id")
            donde = f"{nombre} «{cid}»"
            if not isinstance(cid, str) or cid in vistos:
                err.append(f"{donde}: id que falta o se repite")
            vistos.add(cid)
            if clave == "carta":
                if not str(c.get("dato_real", "")).strip() or not str(c.get("fuente", "")).strip():
                    err.append(f"{donde}: cada carta lleva su hecho real («dato_real») y su fuente")
                e = dict(base, cartas=[c])
            else:
                if not str(c.get("fuente", "")).strip():
                    err.append(f"{donde}: cada evento lleva su fuente")
                if any(k in c for k in ("tipo", "etapa", "dia_objetivo", "meta")):
                    err.append(f"{donde}: tipo, etapa y día los pone Epoca.a_escenario; sin «meta» (no es un hecho fechado)")
                e = dict(base, eventos=[evento_escenario(c)])
            err += [f"{donde}: {m}" for m in ve.validar(e, *ctx)]
    return err


def copia_indice() -> dict:
    """Lo que tools/importar_epocas.py copia a data/epocas/indice.json › escenario.propias."""
    return {"nota": "Copia de tools/epocas_cartas_propias.json y tools/epocas_eventos_propios.json (contenido curado con su fuente; ver "
                    "esos archivos). Epoca.a_escenario lleva al escenario de cada gobierno las cartas («cartas») y los eventos genéricos "
                    "(«eventos», id «esc_g_…») cuyo rango de años toca el período del gobierno (sim/epoca_propias.gd).",
            "cartas": leer(CARTAS)["cartas"], "eventos": leer(EVENTOS)["eventos"]}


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
    }
    fallos = []
    for nombre, (c, e) in casos.items():
        if not revisar(dict(cartas, **c) if c else cartas, dict(eventos, **e) if e else eventos, ctx):
            fallos.append(f"autoprueba: «{nombre}» no se detecta")
    return fallos


def _gobiernos() -> list:
    ind = leer(INDICE)
    return [(g["id"], int(g["desde"][:4]), int(g["hasta"][:4])) for e in ind["epocas"] for g in e["gobiernos"]]


def resumen() -> None:
    cartas, eventos = leer(CARTAS)["cartas"], leer(EVENTOS)["eventos"]
    toca = lambda x, d, h: x["desde"] <= h and x["hasta"] >= d  # noqa: E731  (= EpocaPropias._en_rango)
    for a in MUESTRA:
        print(f"un gobierno que empieza y termina en {a}: {sum(toca(x, a, a) for x in cartas)} cartas y {sum(toca(x, a, a) for x in eventos)} eventos propios")
    for gid, d, h in _gobiernos():
        print(f"{gid} ({d}-{h}): {sum(toca(x, d, h) for x in cartas)} cartas, {sum(toca(x, d, h) for x in eventos)} eventos")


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
