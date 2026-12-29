#!/usr/bin/env python3
"""Pruebas negativas del validador de referencias: con los datos reales no hay errores, y cada dato roto a propósito debe ser detectado con un mensaje claro.
Uso: python3 tools/test_validate.py   (se ejecuta en el CI)
"""
import copy
import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
from validate_referencias import cargar_datos, validar_referencias  # noqa: E402


def con_decision(d):
    return next(e for e in d["eventos"] if e.get("opciones"))


def rotos():
    """(nombre, función que rompe una copia de los datos, fragmento esperado en el mensaje)"""
    def f(nombre, esperado):
        def deco(fn):
            casos.append((nombre, fn, esperado))
            return fn
        return deco
    casos = []

    @f("fuente de carta inexistente", "no existe en fuentes.json")
    def _(d): d["cartas"][0]["fuente"] = "fuentes.json#no_existe"

    @f("propuesta del comité inexistente", "abre_propuesta_comite")
    def _(d): d["cartas"][0]["abre_propuesta_comite"] = "prop_fantasma"

    @f("disponibilidad por evento inexistente", "disponibilidad.evento")
    def _(d): d["cartas"][0]["disponibilidad"] = {"evento": "evt_fantasma"}

    @f("disponibilidad por meta inexistente", "disponibilidad.meta")
    def _(d): d["cartas"][0]["disponibilidad"] = {"meta": "meta_fantasma"}

    @f("región de carta inexistente", "región")
    def _(d): d["cartas"][0]["meta"] = {"region_id": "atlantida"}

    @f("probabilidad de riesgo fuera de rango", "riesgo.prob")
    def _(d): d["cartas"][0]["riesgo"] = {"prob": 1.5, "efectos": []}

    @f("categoría de carta desconocida", "categoría")
    def _(d): d["cartas"][0]["categoria"] = "astrologia"

    @f("evento que requiere una decisión inexistente", "requiere una decisión")
    def _(d): d["eventos"][0]["requiere"] = {"decision": {"evento": "evt_fantasma", "idx": 0}}

    @f("evento que requiere un rasgo inexistente", "rasgo inexistente")
    def _(d): d["eventos"][0]["requiere"] = {"rasgo": "rasgo_fantasma"}
    @f("cadena a un evento inexistente", "cadena a un evento inexistente")
    def _(d): con_decision(d)["opciones"][0]["cadena"] = {"evento": "evt_fantasma", "semanas": 3}

    @f("peso de sorteo negativo", "peso_sorteo negativo")
    def _(d): d["eventos"][0]["peso_sorteo"] = -1

    @f("probabilidad de opción fuera de rango", "probabilidad fuera de (0,1)")
    def _(d): con_decision(d)["opciones"][0]["riesgo"] = {"prob": 0, "efectos": []}


    @f("costo de carta negativo", "valor negativo")
    def _(d): d["cartas"][0]["costo_pa"] = -1

    @f("probabilidad de ministro fuera de rango", "riesgo_escandalo")
    def _(d): d["ministros"][0]["riesgo_escandalo"] = 1.7

    @f("ventana de disponibilidad invertida", "ventana con inicio mayor que fin")
    def _(d): d["cartas"][0]["disponibilidad"] = {"anio_desde": 4, "anio_hasta": 2}

    @f("efecto con delta absurdo", "delta absurdo")
    def _(d): d["cartas"][0]["efectos"] = [{"ind": "fiscal", "delta": 5000}]

    @f("valor no finito", "no finito")
    def _(d): d["cartas"][0]["efectos"] = [{"ind": "fiscal", "delta": float("inf")}]

    @f("bala de plata con evento inexistente", "evento inexistente")
    def _(d): d["leyes"]["balas_plata"]["catalogo"][5]["requiere"][0]["ids"] = ["evt_fantasma"]

    @f("bala de plata con tipo de ley vedado desconocido", "tipo de ley vedado desconocido")
    def _(d): d["leyes"]["balas_plata"]["catalogo"][2]["tipos_vedados"] = ["ley_fantasma"]

    @f("bala de plata sin alternativa", "alternativa")
    def _(d): d["leyes"]["balas_plata"]["catalogo"][0]["requiere"][0]["alternativa"] = ""

    @f("bala de plata con riesgo imposible", "probabilidades de riesgo")
    def _(d): d["leyes"]["balas_plata"]["catalogo"][1]["riesgo"]["max"] = 1.0

    @f("presupuesto con pesos de autonomía que no suman 1", "deben sumar 1")
    def _(d): d["leyes"]["presupuesto_ministerial"]["autonomia"]["peso_lealtad"] = 0.9

    @f("presupuesto con un nivel más caro que el tope anual", "nunca se podría asignar")
    def _(d): d["leyes"]["presupuesto_ministerial"]["niveles"]["grande"]["fiscal"] = 500.0

    @f("presupuesto con incidente de peso cero", "peso no positivo")
    def _(d): d["leyes"]["presupuesto_ministerial"]["desvio"]["eventos"][0]["peso"] = 0

    @f("presupuesto con incidente que usa un indicador inventado", "indicador desconocido")
    def _(d): d["leyes"]["presupuesto_ministerial"]["desvio"]["eventos"][1]["efectos"] = [{"ind": "fama", "delta": -1}]

    @f("población regional no positiva", "población no positiva")
    def _(d): d["regiones"][0]["poblacion_miles"] = 0

    @f("población regional que no calza con su porcentaje", "no calza")
    def _(d): d["regiones"][5]["poblacion_miles"] += 90

    @f("pregunta del liceo sin fuente", "sin fuente")
    def _(d): next(q for q in d["carrera_liceo"]["preguntas"] if q["area"] == "historia").pop("fuente")

    @f("pregunta de ciencias con fuente inventada", "sin fuente")
    def _(d): next(q for q in d["carrera_liceo"]["preguntas"] if q["id"] == "cie_placas").update({"fuente": "fuentes.json#nada"})

    @f("PAES sin fuentes", "la PAES cita")
    def _(d): d["carrera_liceo"]["paes"]["fuentes"] = []

    @f("evento programado fuera del mandato", "fuera del mandato")
    def _(d): next(e for e in d["eventos"] if e.get("dia_objetivo") is not None).update({"dia_objetivo": 99999})

    @f("diferido sin semanas", "diferido.semanas")
    def _(d): con_decision(d)["opciones"][0]["diferido"] = {"semanas": 0, "efectos": []}

    @f("ronda de escena fuera de rango", "escena")
    def _(d): d["eventos"][0]["escena"] = {"nombre": "x", "ronda": 5, "rondas": 3}

    @f("id de evento repetido", "ids repetidos")
    def _(d): d["eventos"].append(copy.deepcopy(d["eventos"][0]))

    @f("meta que requiere una meta inexistente", "meta inexistente")
    def _(d): d["metas"][0]["requiere"] = "meta_fantasma"

    @f("ministerio con menos de 4 candidatos", "debe tener al menos 4 candidatos")
    def _(d): d["ministros"].pop()

    @f("riesgo de escándalo fuera de rango", "riesgo_escandalo")
    def _(d): d["ministros"][0]["riesgo_escandalo"] = 1.5

    @f("partido que pide un ministerio inexistente", "ministerio inexistente")
    def _(d): d["coalicion"][0]["ministerios_pedidos"] = ["min_fantasma"]

    @f("escaños negativos", "escaños negativos")
    def _(d): d["coalicion"][0]["escanos_senado"] = -3

    return casos


def fuzz_tipos() -> int:
    """Muta cada dato de leyes.json (borrar, nulo, número por texto, texto por número...) y exige que validate_tipos lo detecte con su ruta.
    Cada mutación se compara solo dentro de su sección (la clave de primer nivel): el esqueleto va por rutas y lo demás no cambia. Comparar el archivo
    entero en cada una tomaba 10 a 15 minutos en el CI y crecía con el cuadrado de leyes.json (25-dic-2026)."""
    import json
    import re
    from validate_tipos import comparar, esqueleto, ESQUELETO
    guardado = json.loads(ESQUELETO.read_text(encoding="utf-8"))
    leyes = cargar_datos()["leyes"]
    rutas = []

    def hojas(o, ruta=""):
        if isinstance(o, dict):
            for k, v in o.items():
                rutas.append((o, k, f"{ruta}/{k}"))
                hojas(v, f"{ruta}/{k}")
    hojas(leyes)
    guardado_por_seccion: dict = {}
    for r, t in guardado.items():
        guardado_por_seccion.setdefault(re.split(r"[/\[]", r[1:], maxsplit=1)[0], {})[r] = t
    fallos = 0
    pruebas = 0
    for padre, k, ruta in rutas:
        orig = padre[k]
        seccion = ruta.split("/")[1]
        for nombre, nuevo in (("borrado", None), ("nulo", None), ("texto", "x"), ("número", 7), ("lista", [])):
            if nombre == "borrado":
                del padre[k]
            else:
                if esqueleto(orig).get("/") == esqueleto(nuevo).get("/"):
                    continue  # mismo tipo: no es un cambio de estructura
                padre[k] = nuevo
            pruebas += 1
            faltan, cambian, _ = comparar(esqueleto({c: v for c, v in leyes.items() if c == seccion}), guardado_por_seccion.get(seccion, {}))
            if not any(m.startswith(ruta + ":") for m in faltan + cambian):
                print(f"FALLO: mutación «{nombre}» en {ruta} no detectada")
                fallos += 1
            padre[k] = orig
    print(f"test_validate (tipos): {pruebas} mutaciones de leyes.json, {fallos} no detectadas")
    return fallos


def rangos_leyes() -> int:
    """Valores de leyes.json que el barrido de «Búsqueda infinita de fallas» mostró que cuelgan o dividen por cero: el validador debe rechazarlos."""
    from validate_data import validar_leyes  # noqa: E402
    import json
    leyes = json.loads((Path(__file__).resolve().parents[1] / "data" / "leyes.json").read_text(encoding="utf-8"))
    fuentes = {x["id"] for x in json.loads((Path(__file__).resolve().parents[1] / "data" / "fuentes.json").read_text(encoding="utf-8"))}
    casos = [("campana.ruido_eleccion_regional = -1", lambda l: l["campana"].__setitem__("ruido_eleccion_regional", -1), "ruido_eleccion_regional"),
             ("campana.ruido_eleccion_regional = 99", lambda l: l["campana"].__setitem__("ruido_eleccion_regional", 99), "ruido_eleccion_regional"),
             ("mano.reales_en_mazo = 0", lambda l: l["mano"].__setitem__("reales_en_mazo", 0), "reales_en_mazo"),
             ("encuestas.margen_final = 0", lambda l: l["encuestas"].__setitem__("margen_final", 0), "margen_final"),
             ("bono tramo desde = 0", lambda l: l["bono_movimientos"]["tramos"][0].__setitem__("desde", 0), "bono_movimientos"),
             ("encuestas.historial_max = -1", lambda l: l["encuestas"].__setitem__("historial_max", -1), "historial_max"),
             ("encuestas.historial_max = 0", lambda l: l["encuestas"].__setitem__("historial_max", 0), "historial_max"),
             ("gabinete.anios_mandato = 0", lambda l: l["gabinete"].__setitem__("anios_mandato", 0), "anios_mandato"),
             ("hemiciclo.dias_por_turno = 0", lambda l: l["hemiciclo"].update({"dias_por_turno": 0, "duracion_mandato_dias": 0}), "dias_por_turno"),
             ("hemiciclo.duracion_mandato_dias = -1", lambda l: l["hemiciclo"].__setitem__("duracion_mandato_dias", -1), "duracion_mandato_dias"),
             ("limites_indicadores min >= max", lambda l: l["limites_indicadores"].update({"min": 10, "max": 5}), "limites_indicadores"),
             ("limites_indicadores max > 100", lambda l: l["limites_indicadores"].__setitem__("max", 1000), "limites_indicadores")]
    fallos = 0
    validar_leyes(json.loads(json.dumps(leyes)), fuentes)  # los datos reales pasan
    for nombre, romper, esperado in casos:
        d = json.loads(json.dumps(leyes))
        romper(d)
        try:
            validar_leyes(d, fuentes)
        except (ValueError, KeyError) as exc:
            if esperado not in str(exc):
                print(f"FALLO: «{nombre}»: se detectó con otro mensaje: {exc}")
                fallos += 1
            continue
        print(f"FALLO: «{nombre}»: el valor roto NO fue detectado")
        fallos += 1
    print(f"test_validate (rangos de leyes.json): {len(casos)} valores peligrosos probados, {fallos} fallos")
    return fallos


def version_divergente() -> int:
    """El chequeo de versión debe detectar que las tres copias divergen."""
    from check_version import problemas  # noqa: E402
    ok = {"project": "1.0", "preset": "1.0", "datos": "1.0", "codigo": 2, "win_archivo": "1.0.0.0", "win_producto": "1.0.0.0"}
    fallos = 0
    if problemas(ok):
        print("FALLO: una versión coherente se rechazó")
        fallos += 1
    for nombre, cambio in (("preset distinto", {"preset": "0.1.0"}), ("version.json distinto", {"datos": "0.9"}), ("código 0", {"codigo": 0}), ("sin versión", {"project": None}), ("Windows distinto", {"win_archivo": "0.8.0.0", "win_producto": "1.0.0.0"})):
        if not problemas({**ok, **cambio}):
            print(f"FALLO: «{nombre}» no se detectó")
            fallos += 1
    print(f"test_validate (versión): 5 divergencias probadas, {fallos} fallos")
    return fallos


def empresas_rotas() -> int:
    """Catálogo de empresas del Estado (V3-03): id repetido, clave faltante y fuente inexistente deben detectarse."""
    import json
    from validar_empresas import validar
    raiz = Path(__file__).resolve().parent.parent / "data"
    cat = json.loads((raiz / "empresas_estado.json").read_text(encoding="utf-8"))
    fuentes = {f["id"] for f in json.loads((raiz / "fuentes.json").read_text(encoding="utf-8"))}
    mins = {e["ministerio_relacionado"] for e in cat["empresas"]}
    validar(copy.deepcopy(cat), fuentes, mins)
    casos = (("id repetido", lambda c: c["empresas"].append(copy.deepcopy(c["empresas"][0])), "duplicado"),
             ("clave faltante", lambda c: c["empresas"][0].pop("control"), "falta la clave"),
             ("fuente inexistente", lambda c: c["empresas"][0].update({"fuente": "no_existe"}), "no existe en fuentes.json"))
    fallos = 0
    for nombre, romper, esperado in casos:
        c = copy.deepcopy(cat)
        romper(c)
        try:
            validar(c, fuentes, mins)
        except (ValueError, KeyError) as exc:
            if esperado not in str(exc):
                print(f"FALLO: empresas «{nombre}»: mensaje inesperado: {exc}")
                fallos += 1
            continue
        print(f"FALLO: empresas «{nombre}» no se detectó")
        fallos += 1
    print(f"test_validate (empresas del Estado): {len(casos)} datos rotos probados, {fallos} fallos")
    return fallos


def indices_rotos() -> int:
    """Índices sociales (docs/INDICES_SOCIALES.md): datos rotos de leyes.json › indices_sociales que validar_indices debe rechazar."""
    import json
    import validar_indicadores_reales as vir
    carpeta = Path(__file__).resolve().parents[1] / "data"
    leyes = json.loads((carpeta / "leyes.json").read_text(encoding="utf-8"))
    casos = [("inicial que no es la cifra oficial", lambda c: c["indices"][0].update({"inicial": 18.0}), "cifra oficial"),
             ("sigue a un indicador inexistente", lambda c: c["indices"][1]["sigue"].update({"fantasma": 1.0}), "no es indicador"),
             ("carta que mueve un índice inexistente", lambda c: c["cartas"]["social"].update({"fantasma": 1.0}), "inexistentes"),
             ("indicador fuera del panel", lambda c: c["panel"][-1]["ids"].pop(), "panel"),
             ("ajuste fuera de rango", lambda c: c["indices"][2].update({"ajuste": 1.5}), "fuera de rango"),
             ("unidad distinta a la de la ficha", lambda c: c["indices"][3].update({"unidad": "casas"}), "ficha")]
    fallos = 0
    for nombre, romper, esperado in casos:
        d = copy.deepcopy(leyes)
        romper(d["indices_sociales"])
        try:
            vir.validar_indices(d, carpeta)
        except ValueError as exc:
            if esperado.lower() not in str(exc).lower():
                print(f"FALLO: índices «{nombre}»: el mensaje no dice «{esperado}»: {exc}")
                fallos += 1
            continue
        print(f"FALLO: índices «{nombre}» no se detectó")
        fallos += 1
    print(f"test_validate (índices sociales): {len(casos)} datos rotos probados, {fallos} fallos")
    return fallos


def main() -> int:
    base = cargar_datos()
    validar_referencias(copy.deepcopy(base))  # con los datos reales no debe fallar
    fallos = 0
    for nombre, romper, esperado in rotos():
        d = copy.deepcopy(base)
        romper(d)
        try:
            validar_referencias(d)
        except (ValueError, KeyError) as exc:
            if esperado.lower() not in str(exc).lower():
                print(f"FALLO: «{nombre}»: se detectó, pero el mensaje no dice «{esperado}»: {exc}")
                fallos += 1
            continue
        print(f"FALLO: «{nombre}»: el dato roto NO fue detectado")
        fallos += 1
    print(f"test_validate: {len(rotos())} datos rotos probados, {fallos} fallos")
    fallos += fuzz_tipos()
    fallos += rangos_leyes()
    fallos += version_divergente()
    fallos += empresas_rotas()
    fallos += indices_rotos()
    import validate_contenido
    fallos += validate_contenido.negativos(*validate_contenido._cargar())
    return 1 if fallos else 0


if __name__ == "__main__":
    sys.exit(main())
