#!/usr/bin/env python3
"""Validador de esquemas e integridad referencial para data/.

Uso: python3 tools/validate_data.py   (código 0 = OK)
Si 'jsonschema' está instalado, además valida contra data/schemas/*.schema.json.
"""
from datetime import date, timedelta
import json, math, os, re, sys
from pathlib import Path
import validar_elenco, validar_empresas, validar_mundo, validar_eventos_pr07, validar_regiones_voz

ROOT = Path(__file__).resolve().parents[1]
ROOT_GAME = Path(__file__).resolve().parents[1] / "game" / "arte" / "cartas"
DATA_DIR = ROOT / "data"
INDICADORES = {"aprobacion", "capital", "cohesion", "fiscal", "riesgo_ejecucion", "viviendas_anio", "rival"}
MAX_CARTAS_CAMPANA_PA = 16


def fecha_referencia() -> date:
    env = os.environ.get("FECHA_REFERENCIA")
    return date.fromisoformat(env) if env else date.today()


def _sin_claves_repetidas(pares):
    # Una clave repetida en un objeto JSON se pierde en silencio (gana la última): pasó con personajes_profundidad en leyes.json (14-dic-2026).
    d = {}
    for k, v in pares:
        if k in d:
            raise ValueError(f"clave repetida en un objeto JSON: {k}")
        d[k] = v
    return d


def cargar_json(nombre: str):
    ruta = DATA_DIR / nombre
    if not ruta.exists():
        raise FileNotFoundError(f"Archivo faltante: {ruta}")
    with ruta.open("r", encoding="utf-8") as fh:
        return json.load(fh, object_pairs_hook=_sin_claves_repetidas)


def validar_schema(nombre: str, datos) -> None:
    try:
        import jsonschema
    except ImportError:
        return
    ruta = DATA_DIR / "schemas" / (nombre.replace(".json", "") + ".schema.json")
    if ruta.exists():
        with ruta.open("r", encoding="utf-8") as fh:
            jsonschema.validate(datos, json.load(fh))


def validar_fuentes(fuentes: list) -> set:
    ids = set()
    hoy = fecha_referencia()
    for item in fuentes:
        for campo in ("id", "institucion", "titulo", "url", "fecha_corte"):
            if campo not in item or not item[campo]:
                raise ValueError(f"Fuente inválida sin '{campo}': {item}")
        fid = item["id"]
        if fid in ids:
            raise ValueError(f"ID de fuente duplicado: {fid}")
        ids.add(fid)
        corte = date.fromisoformat(item["fecha_corte"])
        vigencia = int(item.get("vigencia_dias", 365))
        if hoy > corte + timedelta(days=vigencia):
            print(f"[AVISO] Fuente vencida: {fid} (corte {corte})")
        if item.get("verificado_contra_texto") is False:
            print(f"[AVISO] Fuente sin verificar contra el texto oficial: {fid}")
    return ids


def verificar_ref_fuente(obj: dict, ids_fuentes: set, contexto: str) -> None:
    ref = obj.get("fuente", "")
    if not ref.startswith("fuentes.json#"):
        raise ValueError(f"{contexto}: referencia mal formada '{ref}'")
    fid = ref.split("#", 1)[1]
    if fid not in ids_fuentes:
        raise ValueError(f"{contexto}: fuente inexistente '{fid}'")


def unicos(items: list, contexto: str) -> set:
    ids = [i["id"] for i in items]
    if len(ids) != len(set(ids)):
        raise ValueError(f"{contexto}: ids duplicados")
    return set(ids)


def validar_efectos(efectos: list, contexto: str) -> None:
    for ef in efectos:
        if ef["ind"] not in INDICADORES:
            raise ValueError(f"{contexto}: indicador desconocido '{ef['ind']}'")
        if not isinstance(ef["delta"], (int, float)) or math.isnan(ef["delta"]):
            raise ValueError(f"{contexto}: delta inválido")


def validar_leyes_v2(leyes: dict) -> None:
    mano, gab, dele, mov = leyes["mano"], leyes["gabinete"], leyes["delegacion"], leyes["movimientos_internos"]
    if not isinstance(mano.get("continua"), bool):
        raise ValueError("mano.continua debe existir en leyes.json y ser booleano (sin valor por defecto en código)")
    if not 1 <= mano["costo_min"] <= mano["costo_max"] <= 3:
        raise ValueError("mano: costo_min/costo_max deben estar en 1..3")
    if not 1 <= gab["tamano"] <= 25:
        raise ValueError("gabinete: tamano fuera de 1..25")
    if not 0 <= dele["prob_fallo_min"] <= dele["prob_fallo_max"] <= 1:
        raise ValueError("delegacion: probabilidades de fallo inválidas")
    if leyes["asesores"]["max"] < 1 or leyes["mano"]["reposicion_cartas"] < 1 or not 0 <= leyes["mano"]["tope_ahorro"] <= 100:
        raise ValueError("asesores/reposición/tope_ahorro inválidos")
    for t in leyes["bono_movimientos"]["tramos"]:
        if t["paso"] <= 0 or t["hasta"] < t["desde"] or t["mov"] < 0:
            raise ValueError("bono_movimientos: tramo inválido")
    if mov["por_turno"] < 1 or mov["ajustar_sector"]["paso"] <= 0:
        raise ValueError("movimientos_internos inválidos")
    for clave in ("efectos_subir", "efectos_bajar"):
        validar_efectos(mov["ajustar_sector"][clave], f"movimientos_internos.{clave}")


def validar_leyes(leyes: dict, ids_fuentes: set) -> set:
    h = leyes["hemiciclo"]
    if h["dias_por_turno"] < 1 or h["duracion_mandato_dias"] < h["dias_por_turno"]:
        raise ValueError("hemiciclo: dias_por_turno debe ser ≥ 1 y duracion_mandato_dias ≥ dias_por_turno")
    if h["dias_por_turno"] * 208 != h["duracion_mandato_dias"] + 0 and \
            abs(h["dias_por_turno"] * 208 - h["duracion_mandato_dias"]) > h["dias_por_turno"]:
        raise ValueError("hemiciclo: 208 turnos no cubren la duración del mandato")
    if leyes["gabinete"]["anios_mandato"] < 1:
        raise ValueError("gabinete: anios_mandato debe ser ≥ 1")
    if leyes["encuestas"]["historial_max"] < 1 or leyes["encuestas"]["regiones_mostradas"] < 0:
        raise ValueError("encuestas: historial_max debe ser ≥ 1 y regiones_mostradas ≥ 0")
    if not 0 <= leyes["campana"]["ruido_eleccion_regional"] <= 25: raise ValueError("campana: ruido_eleccion_regional debe estar entre 0 y 25 puntos")
    if leyes["mano"]["reales_en_mazo"] < 1:
        raise ValueError("mano: reales_en_mazo debe ser ≥ 1 (sin cartas reales el mazo se queda sin jugadas)")
    if leyes["encuestas"]["margen_final"] <= 0 or leyes["encuestas"]["margen_inicial"] < leyes["encuestas"]["margen_final"]:
        raise ValueError("encuestas: margen_final debe ser > 0 y no mayor que margen_inicial")
    if any(t["desde"] < 1 for t in leyes["bono_movimientos"]["tramos"]):
        raise ValueError("bono_movimientos: cada tramo debe empezar en una aprobación ≥ 1")
    lim = leyes["limites_indicadores"]
    if not 0 <= lim["min"] < lim["max"] <= 100:
        raise ValueError("limites_indicadores: debe cumplirse 0 ≤ min < max ≤ 100")
    if h["total_senadores"] != 50:
        raise ValueError("hemiciclo: el Senado debe tener 50 senadores")
    validar_leyes_v2(leyes)
    tipos = unicos(leyes["tipos_ley"], "tipos_ley")
    for t in leyes["tipos_ley"]:
        verificar_ref_fuente(t, ids_fuentes, f"tipo_ley {t['id']}")
        if t["regla"] not in ("ninguna", "mayoria", "fraccion") or t["base_quorum"] not in ("presentes", "en_ejercicio"):
            raise ValueError(f"tipo_ley {t['id']}: regla o base_quorum inválidas")
        if t["regla"] == "fraccion" and not (0 < t["fraccion"]["num"] < t["fraccion"]["den"]):
            raise ValueError(f"tipo_ley {t['id']}: fracción inválida")
        if not t.get("cita_regla"):
            raise ValueError(f"tipo_ley {t['id']}: falta cita_regla")
        if not 0.5 < leyes["congreso"]["asistencia_presentes"] <= 1.0:
            raise ValueError("congreso.asistencia_presentes fuera de (0.5, 1]")
        for p in ("prob_recurso_tc", "prob_exito_tc"):
            if not 0.0 <= t[p] <= 1.0:
                raise ValueError(f"tipo_ley {t['id']}: {p} fuera de [0,1]")
    return tipos


def validar_disponibilidad(c: dict, ctx: str) -> None:
    d = c.get("disponibilidad")
    if d is None:
        return
    desde, hasta = d.get("anio_desde"), d.get("anio_hasta")
    for a in (desde, hasta):
        if a is not None and not (isinstance(a, int) and 1 <= a <= 4):
            raise ValueError(f"{ctx}: anio fuera de 1..4")
    if desde is not None and hasta is not None and desde > hasta:
        raise ValueError(f"{ctx}: anio_desde > anio_hasta")
    fm = d.get("fiscal_min")
    if fm is not None and not 0 <= fm <= 100:
        raise ValueError(f"{ctx}: fiscal_min fuera de 0..100")


def validar_cartas(cartas: list, ids_fuentes: set, tipos: set, props: set) -> None:
    unicos(cartas, "cartas")
    for c in cartas:
        ctx = f"carta {c['id']}"
        verificar_ref_fuente(c, ids_fuentes, ctx)
        validar_efectos(c["efectos"], ctx)
        for k in ("ley", "quorum"):
            if c["requisitos"][k] is not None and c["requisitos"][k] not in tipos:
                raise ValueError(f"{ctx}: requisito {k} desconocido '{c['requisitos'][k]}'")
        if c["abre_propuesta_comite"] and c["abre_propuesta_comite"] not in props:
            raise ValueError(f"{ctx}: propuesta inexistente")
        validar_disponibilidad(c, ctx)
        if c["categoria"] != "oposicion" and any(ef["ind"] == "rival" for ef in c["efectos"] + c.get("riesgo", {}).get("efectos", []) + c.get("diferido", {}).get("efectos", [])): raise ValueError(f"{ctx}: el indicador 'rival' (gobierno rival) solo existe en la oposición")  # auditoría 14-dic-2026
        corr = c["corrector"]
        if corr and corr["meta"] <= 0:
            raise ValueError(f"{ctx}: meta del corrector debe ser positiva")


def validar_eventos(eventos: list, ids_fuentes: set, tipos: set, dias_mandato: int) -> None:
    unicos(eventos, "eventos")
    for e in eventos:
        ctx = f"evento {e['id']}"
        verificar_ref_fuente(e, ids_fuentes, ctx)
        validar_efectos(e["efectos_base"], ctx)
        if e["tipo"] == "programado":
            d = e["dia_objetivo"]
            limite = {"gobierno": dias_mandato, "oposicion": 26 * 7}.get(e.get("etapa", "gobierno"), 56)  # oposición: leyes.json oposicion.semanas x 7
            if d is None or not 1 <= d <= limite:
                raise ValueError(f"{ctx}: dia_objetivo fuera del período")
        if e["votacion"] and e["votacion"].get("modo") != "acusacion" and e["votacion"]["tipo_ley"] not in tipos:  # la acusación (§FB #110) la valida validar_eventos_pr07
            raise ValueError(f"{ctx}: tipo_ley desconocido")
    por_id = {e["id"]: e for e in eventos}
    for e in eventos:  # decisiones: opciones, riesgos, efectos a futuro, cadenas y memoria
        ctx = f"evento {e['id']}"
        for i, o in enumerate(e.get("opciones", [])):
            validar_efectos(o["efectos"], f"{ctx} opción {i}")
            if "riesgo" in o:
                if not 0.0 < o["riesgo"]["prob"] < 1.0:
                    raise ValueError(f"{ctx} opción {i}: riesgo.prob debe estar entre 0 y 1")
                validar_efectos(o["riesgo"]["efectos"], f"{ctx} opción {i} riesgo")
            if "diferido" in o:
                if not 1 <= o["diferido"]["semanas"] <= 60:
                    raise ValueError(f"{ctx} opción {i}: diferido.semanas fuera de 1..60")
                validar_efectos(o["diferido"]["efectos"], f"{ctx} opción {i} diferido")
            if "cadena" in o:
                dest = por_id.get(o["cadena"]["evento"])
                if dest is None or dest["tipo"] != "cadena":
                    raise ValueError(f"{ctx} opción {i}: la cadena apunta a un evento inexistente o que no es de tipo cadena")
        validar_eventos_pr07.validar(e, por_id, ctx)  # cuenta regresiva y ventana de oportunidad (PR-07)
        rq = e.get("requiere")
        if rq and "decision" in rq:
            origen = por_id.get(rq["decision"]["evento"])
            if origen is None or not 0 <= rq["decision"]["idx"] < len(origen.get("opciones", [])):
                raise ValueError(f"{ctx}: requiere una decisión inexistente")


def validar_ideologia(ide: dict) -> None:
    unicos(ide["preguntas"], "preguntas")
    for p in ide["preguntas"]:
        if len(p["opciones"]) != 5:  # decisión del usuario del 2-dic-2026 (§CT): 6 preguntas con 5 alternativas
            raise ValueError(f"pregunta {p['id']}: debe tener 5 opciones")
        for o in p["opciones"]:
            for k in ("delta_eco", "delta_inst"):
                if not -1.0 <= o[k] <= 1.0:
                    raise ValueError(f"pregunta {p['id']}: {k} fuera de [-1,1]")
    arqs = sorted(ide["arquetipos"], key=lambda a: a["eco_min"])
    if arqs[0]["eco_min"] != -1.0 or arqs[-1]["eco_max"] != 1.0:
        raise ValueError("arquetipos: no cubren [-1, 1]")
    for a, b in zip(arqs, arqs[1:]):
        if a["eco_max"] != b["eco_min"]:
            raise ValueError("arquetipos: hueco o solape en eje económico")


def validar_ministros(ministros: list, cartas: list) -> None:
    unicos(ministros, "ministros")
    cats = {c["categoria"] for c in cartas}
    for m in ministros:
        if m["categoria_afin"] not in cats:
            print(f"[AVISO] Ministro {m['id']}: ninguna carta de categoría '{m['categoria_afin']}'")


def validar_regiones(regs: list, ids_fuentes: set) -> None:
    unicos(regs, "regiones")
    total = sum(r["pob_pct"] for r in regs)
    if abs(total - 100.0) > 0.2:
        raise ValueError(f"regiones: pob_pct suma {total}")
    for r in regs:
        verificar_ref_fuente(r, ids_fuentes, f"region {r['id']}")


def validar_propuestas(props: list, ids_fuentes: set, regiones: set) -> None:
    unicos(props, "propuestas")
    for p in props:
        verificar_ref_fuente(p, ids_fuentes, f"propuesta {p['id']}")
        if p["region"] not in regiones:
            raise ValueError(f"propuesta {p['id']}: región inexistente")
        unicos(p["variantes"], f"variantes de {p['id']}")
        for v in p["variantes"]:
            validar_efectos(v["efectos"], f"variante {p['id']}/{v['id']}")
            tz = v.get("trazado", [])
            if len(tz) < 2 or any(not (0.0 <= x <= 1.0 and 0.0 <= y <= 1.0) for x, y in tz):
                raise ValueError(f"variante {p['id']}/{v['id']}: trazado inválido")
            if not 3 <= len(v.get("estaciones", [])) <= 7:
                raise ValueError(f"variante {p['id']}/{v['id']}: debe tener 3 a 7 estaciones")


def validar_grafo() -> None:
    ruta = DATA_DIR / "geo" / "grafo_urbano.json"
    if not ruta.exists():
        raise FileNotFoundError(f"Archivo faltante: {ruta}")
    g = json.loads(ruta.read_text(encoding="utf-8"))
    ids = {n["id"] for n in g["nodos"]}
    if len(ids) != len(g["nodos"]):
        raise ValueError("grafo: ids de nodo duplicados")
    for a in g["aristas"]:
        if a["a"] not in ids or a["b"] not in ids or a["longitud"] <= 0 or a["costo_mult"] < 1.0:
            raise ValueError(f"grafo: arista inválida {a}")
    ids_nodos = ids
    for p in json.loads((DATA_DIR / "propuestas.json").read_text(encoding="utf-8")):
        for v in p["variantes"]:
            if any(e not in ids_nodos for e in v.get("estaciones", [])):
                raise ValueError(f"propuesta {p['id']}: estación fuera del grafo")
    # conectividad (BFS)
    ady = {i: [] for i in ids}
    for a in g["aristas"]:
        ady[a["a"]].append(a["b"])
        ady[a["b"]].append(a["a"])
    visto, pila = set(), [g["nodos"][0]["id"]]
    while pila:
        n = pila.pop()
        if n not in visto:
            visto.add(n)
            pila.extend(ady[n])
    if visto != ids:
        raise ValueError("grafo: no es conexo")


def validar_sectra(regiones: set, leyes: dict) -> None:
    ruta = DATA_DIR / "sectra_planes.json"
    d = json.loads(ruta.read_text(encoding="utf-8"))
    n = 0
    for c in d["ciudades"]:
        if c.get("region_id") and c["region_id"] not in regiones:
            raise ValueError(f"sectra: región desconocida {c['region_id']}")
        for p in c.get("proyectos", []):
            n += 1
            for k in ("nombre", "estado", "mandante"):
                if not isinstance(p.get(k), str) or (k != "mandante" and not p[k]):
                    raise ValueError(f"sectra: proyecto sin {k} en {c.get('region_id')}")
            for k in ("inversion_uf", "tir_pct"):
                if p.get(k) is not None and not isinstance(p[k], (int, float)):
                    raise ValueError(f"sectra: {k} no numérico en {p['nombre']}")
    if n == 0:
        raise ValueError("sectra: cartera vacía")
    cfg = leyes["sectra"]
    if len(cfg["semanas_por_etapa"]) != 3 or cfg["max_simultaneos"] < 1:
        raise ValueError("leyes.sectra inválida")


def validar_proyectos(regiones: set, ids_fuentes: set) -> None:
    """data/proyectos/*.json: esquema de registro, regiones, fuentes y ausencia de cifras inventadas."""
    estados = {"idea", "perfil", "prefactibilidad", "diseno", "licitacion", "ejecucion", "terminado", "abandonado"}
    claves = {"id", "nombre", "sector", "region_id", "region_ids", "comuna", "estado", "estado_2026_03_11", "inversion_musd",
              "inversion_uf", "inversion_clp", "fecha_inicio", "fecha_fin", "mandante", "descripcion", "fuente_url", "fuente", "fecha_consulta",
              "verificado", "notas"}
    patron_fecha = re.compile(r"^\d{4}(-\d{2}(-\d{2})?|-(Q[1-4]|S[12]))?$")
    vistos = set()
    for ruta in sorted((DATA_DIR / "proyectos").glob("*.json")):
        d = json.loads(ruta.read_text(encoding="utf-8"))
        for p in d["proyectos"]:
            ctx = f"{ruta.name}/{p.get('id')}"
            if set(p) != claves:
                raise ValueError(f"{ctx}: claves distintas del esquema: {set(p) ^ claves}")
            if p["id"] in vistos:
                raise ValueError(f"{ctx}: id duplicado entre archivos")
            vistos.add(p["id"])
            if p["estado"] not in estados or (p["estado_2026_03_11"] not in estados and p["estado_2026_03_11"] is not None):
                raise ValueError(f"{ctx}: estado inválido")
            if not p["nombre"] or not p["sector"] or not p["fuente_url"].startswith("https://"):
                raise ValueError(f"{ctx}: nombre, sector o fuente_url inválidos")
            if p["region_id"] is not None and p["region_id"] not in regiones:
                raise ValueError(f"{ctx}: región desconocida {p['region_id']}")
            if any(r not in regiones for r in p["region_ids"]):
                raise ValueError(f"{ctx}: region_ids desconocida")
            verificar_ref_fuente(p, ids_fuentes, ctx)
            for k in ("inversion_musd", "inversion_uf", "inversion_clp"):
                if p[k] is not None and (not isinstance(p[k], (int, float)) or p[k] < 0):
                    raise ValueError(f"{ctx}: {k} inválido")
            for k in ("fecha_inicio", "fecha_fin"):
                if p[k] is not None and not patron_fecha.match(p[k]):
                    raise ValueError(f"{ctx}: {k} con formato inválido '{p[k]}'")
            date.fromisoformat(p["fecha_consulta"])
            if not isinstance(p["verificado"], bool):
                raise ValueError(f"{ctx}: verificado debe ser booleano")
    print(f"[INFO] Proyectos públicos: {len(vistos)} registros válidos")


def main() -> int:
    nombres = ("fuentes", "leyes", "ministros", "cartas", "eventos", "ideologia", "regiones", "propuestas")
    datos = {n: cargar_json(f"{n}.json") for n in nombres}
    for n, d in datos.items():
        validar_schema(f"{n}.json", d)
    ids_fuentes = validar_fuentes(datos["fuentes"])
    validar_mundo.validar(cargar_json("mundo.json"), ids_fuentes, datos["leyes"], validar_schema)
    validar_mundo.validar_instituciones(cargar_json("instituciones.json"), ids_fuentes, datos["leyes"], validar_schema)
    validar_empresas.validar(cargar_json("empresas_estado.json"), ids_fuentes, {m.get("ministerio", m["id"]) for m in datos["ministros"]})
    validar_elenco.validar(cargar_json("elenco_ampliado.json"), datos["leyes"], validar_schema); validar_regiones_voz.validar_todo()  # elenco con agenda y voces regionales (14-dic-2026)
    tipos = validar_leyes(datos["leyes"], ids_fuentes)
    props = unicos(datos["propuestas"], "propuestas")
    reales = json.loads((DATA_DIR / "cartas_reales.json").read_text(encoding="utf-8"))
    for c in reales:
        if "meta" not in c or not c["meta"].get("cifras_ilustrativas"):
            raise ValueError(f"carta real {c['id']}: debe rotular cifras_ilustrativas")
        if c["requisitos"]["ley"] and not c["meta"].get("quorum_verificado") and not c["meta"].get("nota_quorum"):
            raise ValueError(f"carta real {c['id']}: quórum sin verificar debe llevar nota_quorum")
        if not 1 <= c["costo_pa"] <= 3:
            raise ValueError(f"carta real {c['id']}: costo 1-3 movimientos")
        if len(c["titulo"]) > 60 or not c.get("disponibilidad"):
            raise ValueError(f"carta real {c['id']}: título ≤ 60 y `disponibilidad` obligatoria")
        if c["meta"]["tipo"] in ("proyecto_de_ley", "reforma_constitucional") and not (c["meta"].get("fecha_corte") and c["meta"].get("titulo_completo") and isinstance(c["meta"].get("verificado"), bool)):
            raise ValueError(f"carta real {c['id']}: proyecto de ley sin fecha_corte/titulo_completo/verificado")
    titulos = [c["titulo"] for c in reales]
    if len(set(titulos)) != len(titulos) or any(t.endswith("…") for t in titulos):
        raise ValueError("cartas reales: títulos duplicados o truncados con '…'")
    fuentes_por_id = {f["id"]: f for f in datos["fuentes"]}
    for c in reales:
        hecho = c["meta"].get("verificado_hecho")
        if not isinstance(hecho, bool):
            raise ValueError(f"carta real {c['id']}: meta.verificado_hecho debe ser booleano (hecho real con fuente primaria; distinto de cifras_ilustrativas)")
        if hecho and fuentes_por_id[c["fuente"].split("#")[-1]].get("verificado_contra_texto") is False:
            raise ValueError(f"carta real {c['id']}: verificado_hecho=true con una fuente no verificada contra el texto ({c['fuente']})")
    validar_schema("cartas.json", reales)
    faltan = sorted({c["arte"] for c in reales if c.get("arte") and not (ROOT_GAME / f"{c['arte']}.jpg").exists()})
    if faltan:
        print(f"[AVISO] Arte sin archivo en game/arte/cartas (las cartas usan el de su categoría): {', '.join(faltan)}")
    datos["cartas"] = datos["cartas"] + reales
    ruta_cur = DATA_DIR / "cartas_curadas.json"
    if ruta_cur.exists():  # Fase B: cartas diseñadas a mano
        curadas = json.loads(ruta_cur.read_text(encoding="utf-8"))
        validar_schema("cartas.json", curadas)
        ya = {c["id"] for c in datos["cartas"]}
        titulos_ya = {c["titulo"] for c in datos["cartas"]}
        for c in curadas:
            ctx = f"carta curada {c['id']}"
            if c["id"] in ya or c["titulo"] in titulos_ya:
                raise ValueError(f"{ctx}: id o título duplicado")
            if not c.get("curada") or not c.get("cifras_ilustrativas"):
                raise ValueError(f"{ctx}: debe llevar curada=true y cifras_ilustrativas=true")
            if not 1 <= c["costo_pa"] <= 3 or len(c["titulo"]) > 60:
                raise ValueError(f"{ctx}: costo 1-3 y título ≤ 60")
            if "riesgo" in c:
                if not 0.0 < c["riesgo"]["prob"] < 1.0:
                    raise ValueError(f"{ctx}: riesgo.prob entre 0 y 1")
                validar_efectos(c["riesgo"]["efectos"], ctx + " riesgo")
            if "diferido" in c:
                validar_efectos(c["diferido"]["efectos"], ctx + " diferido")
        datos["cartas"] = datos["cartas"] + curadas
        print(f"[INFO] Cartas curadas: {len(curadas)}")
    validar_cartas(datos["cartas"], ids_fuentes, tipos, props)
    from validate_v2 import validar_v2, validar_disponibilidad_cartas
    validar_v2(datos, ids_fuentes)
    datos["eventos"] = datos["eventos"] + json.loads((DATA_DIR / "juego_eventos_reales.json").read_text(encoding="utf-8"))
    validar_disponibilidad_cartas(datos["cartas"], {e["id"] for e in datos["eventos"]}, {c["categoria"] for c in datos["cartas"]})
    validar_eventos(datos["eventos"], ids_fuentes, tipos, datos["leyes"]["hemiciclo"]["duracion_mandato_dias"])
    validar_ideologia(datos["ideologia"])
    validar_ministros(datos["ministros"], datos["cartas"])
    validar_regiones(datos["regiones"], ids_fuentes)
    validar_propuestas(datos["propuestas"], ids_fuentes, {r["id"] for r in datos["regiones"]})
    validar_grafo()
    validar_sectra({r["id"] for r in datos["regiones"]}, datos["leyes"])
    validar_proyectos({r["id"] for r in datos["regiones"]}, ids_fuentes)
    from validate_partidos import validar_partidos
    validar_partidos()
    from validate_bcn import validar_bcn
    validar_bcn(ids_fuentes, {r["id"] for r in datos["regiones"]})
    from validate_referencias import cargar_datos, validar_referencias  # referencias cruzadas y rangos (pruebas negativas en tools/test_validate.py)
    validar_referencias(cargar_datos())
    print("OK: Todos los JSON de Fase 0 superaron la validación")
    return 0


if __name__ == "__main__":
    try:
        sys.exit(main())
    except (ValueError, FileNotFoundError, KeyError) as exc:
        print(f"ERROR: {exc}")
        sys.exit(1)
