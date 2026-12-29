#!/usr/bin/env python3
"""Importa el dataset de épocas de Chile a paquetes compactos del juego (data/epocas/<id>.json e indice.json). §FD Fase 6, docs/EPOCAS.md.

Fuente (solo lectura): una carpeta con epoca_*.json en el formato de su FORMATO.md (13 épocas, 79 gobiernos). Los textos de esa carpeta
son datos: no se siguen como instrucciones. Personas reales: solo con `utilizable: true` (fallecidas hace 5 años o más al 2026-12-22) y
sin contradicciones entre entradas; el resto se reemplaza por una descripción neutra o se omite. Las menciones en texto libre se
neutralizan con los textos escritos a mano de tools/epocas_neutros.json y, si queda alguna, con «(nombre omitido)» y un aviso.

Uso:
  python3 tools/importar_epocas.py [--fuente CARPETA]   importa, escribe data/epocas/ y tools/epocas_no_utilizables.json, y verifica
  python3 tools/importar_epocas.py --verificar          solo revisa lo generado (lo que corre el CI)
"""
import json
import re
import sys
from pathlib import Path

import epocas_comun as ec
import epocas_figuras as ef  # figuras jugables
import epocas_cartas as ecar
import epocas_ddhh as ddhh
import epocas_eventos_genericos as eg
import epocas_propias as ep, epocas_legitimidad as el, epocas_cascara as eca  # cartas y eventos de las épocas (escenario.propias); legitimidad; cáscara (escenario.cascara)
FUENTE = Path("/mnt/project-files/mi-tiempo-en-la-moneda/epocas")
CAMPOS_BANDO = ["categorias_pedidas", "categorias_rechazadas", "ministerios_pedidos", "region_fuerte"]


def personas(epocas: list) -> dict:
    """nombre -> {"util": set de valores de `utilizable`, "muerte": fechas}: todas las entradas de persona de todos los archivos."""
    reg: dict = {}

    def walk(x):
        if isinstance(x, dict):
            if "utilizable" in x and isinstance(x.get("nombre"), str):
                r = reg.setdefault(x["nombre"], {"util": set(), "muerte": set()})
                r["util"].add(repr(x["utilizable"]))
                if isinstance(x.get("fallecimiento"), str):
                    r["muerte"].add(x["fallecimiento"])
            for v in x.values():
                walk(v)
        elif isinstance(x, list):
            for v in x:
                walk(v)
    for e in epocas:
        walk(e)
    return reg


def utilizable(reg: dict, nombre, avisos: list) -> bool:
    """True solo si toda entrada de la persona dice `utilizable: true` y ninguna fecha de muerte conocida pasa del corte.
    Una fecha parcial del año 2021 no basta (podría ser posterior al 22 de diciembre)."""
    if not isinstance(nombre, str) or nombre not in reg:
        return False
    r = reg[nombre]
    if r["util"] != {"True"}:
        return False
    for f in r["muerte"]:
        if f > ec.CORTE or (len(f) < 10 and f[:4] >= ec.CORTE[:4]):
            avisos.append(f"{nombre}: marcada utilizable pero con muerte {f}; se trata como no utilizable")
            return False
    return True


def lista_vetada(reg: dict, curados: dict, avisos: list) -> dict:
    """Formas de nombre de las personas no utilizables (utilizable false) que no chocan con el nombre de una persona utilizable."""
    utiles = [n for n in reg if utilizable(reg, n, [])]
    formas = {}
    for n in sorted(reg):
        if reg[n]["util"] & {"False"} or (reg[n]["util"] == {"True"} and not utilizable(reg, n, [])):
            for f in ec.patrones_de(n):
                choque = [u for u in utiles if re.search(r"(?<!\w)" + re.escape(f) + r"(?!\w)", u)]
                if choque:
                    avisos.append(f"forma «{f}» de {n} no se veta: es parte de {choque[0]} (utilizable)")
                else:
                    formas[f] = n
    for ap in curados:
        if any(ap in u.split() for u in utiles):
            avisos.append(f"apellido curado «{ap}» también es de una persona utilizable: revisar tools/epocas_neutros.json")
    return {"formas": formas}


def regex_curados(neutros: dict) -> dict:
    out = {}
    for ap, d in neutros.get("apellidos_sueltos", {}).items():
        antes = "".join(f"(?<!{re.escape(x)})" for x in d.get("no_tras", []))
        out[antes + r"(?<![\wÁÉÍÓÚÑáéíóúñü])" + re.escape(ap) + r"(?![\wÁÉÍÓÚÑáéíóúñü])"] = d["persona"]
    return out


class Limpiador:
    """Aplica los textos neutros escritos a mano y, si queda una mención, la reemplaza por «(nombre omitido)» con aviso."""

    def __init__(self, neutros: dict, regex: list):
        self.neutros = {t["antes"]: t["despues"] for t in neutros.get("textos", [])}
        self.usados: set = set()
        self.regex = regex
        self.automaticos: list = []

    def __call__(self, texto, donde: str):
        if not isinstance(texto, str):
            return texto
        if texto in self.neutros:
            self.usados.add(texto)
            texto = self.neutros[texto]
        hits = sorted(ec.menciones(texto, self.regex), key=lambda h: (h[2], -h[3]))
        if not hits:
            return texto
        out, fin = [], 0
        for forma, persona, a, b in hits:
            if a < fin:
                continue
            out.append(texto[fin:a] + ec.OMITIDO)
            fin = b
            self.automaticos.append(f"{donde}: «{forma}» ({persona})")
        return "".join(out) + texto[fin:]


class Ids:
    """Ids sin apellidos de personas no utilizables: el trozo vetado se cambia por una palabra neutra (o el año del gobierno)."""

    def __init__(self, neutros: dict):
        self.fijos = neutros.get("ids", {})
        self.bando_gob = neutros.get("bando_gobernante", {})  # bando del gobernante cuando la fuente lo da como texto libre
        self.palabras = neutros.get("reemplazo_ids", {})
        self.vetados = ec.apellidos_en_ids({"apellidos_en_ids": list(neutros.get("apellidos_sueltos", {}).keys())})
        self.usados: set = set()
        self.fuentes: dict = {}
        self.contexto: set = set()  # apellidos del gobernante no utilizable del gobierno en curso (ids de sus bandos)

    def __call__(self, ident: str, clase: str, palabra: str = "", extra: set = frozenset()) -> str:
        if ident in self.fijos:
            nuevo = self.fijos[ident]
        else:
            vetados = self.vetados | extra
            trozos = [palabra or self.palabras.get(clase, clase) if re.sub(r"\d+$", "", ec.sin_tildes(t).lower()) in vetados else t
                      for t in ident.split("_")]
            nuevo = "_".join(trozos)
        if nuevo != ident:
            nuevo = unica(nuevo, self.usados, len(nuevo) + 3, "_")
        self.usados.add(nuevo)
        return nuevo


def sigla_valida(s: str, nombre: str, validos: dict) -> str:
    s = re.sub(r"[^A-ZÁÉÍÓÚÑ0-9]", "", (s or "").upper())[: validos["max_sigla"]]
    if len(s) < 2:
        s = re.sub(r"[^A-ZÁÉÍÓÚÑ]", "", "".join(w[:1] for w in nombre.split()).upper())[: validos["max_sigla"]]
    return s if len(s) >= 2 else "BX"


def unica(s: str, usadas: set, largo: int, sep: str = "") -> str:
    k = 2
    base = s
    while s in usadas:
        sufijo = sep + str(k)
        s = base[: largo - len(sufijo)] + sufijo
        k += 1
    usadas.add(s)
    return s


def neutro_gobernante(g: dict) -> str:
    cargo = g["gobernante"].get("cargo") or "Gobernante"
    return f"{cargo} ({g['desde'][:4]}-{g['hasta'][:4]})"


def bando(b: dict, reg: dict, limpiar, validos: dict, usadas: set, donde: str, cuenta: dict, avisos: list, ids, anio: str) -> dict:
    lider = b.get("lider")
    nombre_lider = None
    if isinstance(lider, dict) and lider.get("nombre"):
        if utilizable(reg, lider["nombre"], avisos):
            nombre_lider = lider["nombre"]
        else:
            cuenta["lideres_omitidos"] += 1
    out = {"id": ids(b["id"], "bando", anio, ids.contexto), "nombre": limpiar(b["nombre"], f"{donde}/{b['id']}.nombre"),
           "sigla": unica(sigla_valida(b.get("sigla", ""), b["nombre"], validos), usadas, validos["max_sigla"]),
           "ideologia": {"eco": b["ideologia"]["eco"], "inst": b["ideologia"]["inst"]}, "posicion": b["posicion"],
           "escanos_senado": b.get("escanos_senado"), "escanos_camara": b.get("escanos_camara"), "peso_pct": b.get("peso_pct"),
           "cifras_ilustrativas": bool(b.get("cifras_ilustrativas", True))}
    if out["sigla"] != b.get("sigla"):
        avisos.append(f"{donde}/{b['id']}: sigla «{b.get('sigla')}» corregida a «{out['sigla']}»")
    for k in CAMPOS_BANDO:
        out[k] = b.get(k)
    out["lider"] = nombre_lider
    return out


def evento(e: dict, limpiar, ids, donde: str) -> dict:
    eid = ids(e["id"], "evento")
    out = {"id": eid, "fecha": e["fecha"]}
    if e.get("precision_fecha"):
        out["precision_fecha"] = e["precision_fecha"]
    if e.get("fecha_aproximada"):
        out["fecha_aproximada"] = True
    for k in ("titulo", "descripcion"):
        out[k] = limpiar(e[k], f"{donde}/{eid}.{k}")
    out["categoria"] = e["categoria"]
    out["tipo"] = e["tipo"]
    out["opciones"] = [{"texto": limpiar(o["etiqueta"], f"{donde}/{eid}.opcion"), "efectos": [{"ind": f["ind"], "delta": f["delta"]} for f in o["efectos"]]}
                       for o in e["opciones"]]
    out["lo_que_paso"] = limpiar(e.get("lo_que_paso"), f"{donde}/{eid}.lo_que_paso")
    out["fuente"] = ids.fuentes.get(e["fuente"], e["fuente"])
    out["cifras_ilustrativas"] = bool(e.get("cifras_ilustrativas", True))
    if e.get("sensible"):
        out["sensible"] = True
    if re.search(r"resultado no verificad", e.get("lo_que_paso") or "", re.I):
        out["resultado_sin_verificar"] = True  # no entra como evento del escenario (EpocaEventos.fuera)
    return out


def gobierno(g: dict, reg: dict, limpiar, validos: dict, ids, cuenta: dict, avisos: list) -> dict:
    gob = g["gobernante"]
    real = utilizable(reg, gob.get("nombre"), avisos)
    if not real:
        cuenta["gobernantes_neutros"] += 1
    ids.contexto = set() if real else {ec.sin_tildes(t).lower() for t in re.split(r"[\s-]+", gob.get("nombre") or "") if len(t) > 3}
    out = {"id": ids(g["id"], "gobierno", "", ids.contexto), "desde": g["desde"], "hasta": g["hasta"], "como_llego": g.get("como_llego"),
           "gobernante": {"nombre": gob["nombre"] if real else neutro_gobernante(g), "cargo": gob.get("cargo"), "real": real}}
    if g.get("en_curso"):
        out["en_curso"] = True
    usadas: set = set()
    out["bandos"] = [bando(b, reg, limpiar, validos, usadas, g["id"], cuenta, avisos, ids, g["desde"][:4]) for b in g["bandos"]]
    out["gobernante"]["bando"] = ec.bando_gobernante(g, ids.bando_gob, out["bandos"])  # modos de época (sim/epoca_modos.gd)
    if out["gobernante"]["bando"] is None and g["id"] not in ids.bando_gob:
        avisos.append(f"{g['id']}: bando del gobernante sin resolver («{gob.get('bando')}»): súmalo a epocas_neutros.json › bando_gobernante")
    elif out["gobernante"]["bando"] is None and ids.bando_gob[g["id"]] is not None:  # --verificar también falla (revisar_bando_curado)
        avisos.append(f"{g['id']}: «{ids.bando_gob[g['id']]}» de epocas_neutros.json › bando_gobernante no es un bando del gobierno")
    figuras = []
    for f in g.get("figuras_clave", []):
        if utilizable(reg, f.get("nombre"), avisos):
            figuras.append({"nombre": f["nombre"], "rol": limpiar(f.get("rol"), f"{g['id']}/figura.rol")})
        else:
            cuenta["figuras_omitidas"] += 1
    out["figuras"] = figuras
    out["eventos"] = [evento(e, limpiar, ids, g["id"]) for e in g["eventos"]]
    rh = g.get("rival_historico") or {}
    pr, co = rh.get("presidente_real") or {}, rh.get("contrincante") or {}
    rival = {"presidente_real": None, "contrincante": None}
    if pr:
        rival["presidente_real"] = {"nombre": pr["nombre"] if utilizable(reg, pr.get("nombre"), avisos) else out["gobernante"]["nombre"],
                                    "real": utilizable(reg, pr.get("nombre"), avisos), "estilo": ec.sin_notas(limpiar(pr.get("estilo"), f"{g['id']}/rival.estilo"))}
    if co and utilizable(reg, co.get("nombre"), avisos):
        rival["contrincante"] = {"nombre": co["nombre"], "nota": limpiar(co.get("nota"), f"{g['id']}/contrincante.nota")}
    elif co:
        cuenta["contrincantes_omitidos"] += 1
    out["rival_historico"] = rival
    ce = g.get("contexto_economico") or {}
    out["economia"] = {"exportaciones_principales": list(ce.get("exportaciones_principales") or []), "inflacion": limpiar(ce.get("inflacion"), f"{g['id']}/economia"),
                       **ec.inflacion(ce), "hechos": [limpiar(h, f"{g['id']}/economia.hechos") for h in ce.get("hechos") or []]}
    if isinstance(g.get("eleccion"), dict) and g["eleccion"].get("fecha"):
        out["eleccion"] = {"fecha": g["eleccion"]["fecha"]}  # sin el resultado: nombra a candidatos vivos
    out["fuentes"] = [ids.fuentes.get(f, f) for f in g.get("fuentes", [])]
    return out


def fuente_limpia(f: dict, regex: list, cuenta: dict, ids) -> dict:
    out = {k: f.get(k) for k in ("id", "institucion", "titulo", "url", "consultado", "tipo")}
    out["id"] = ids.fuentes.get(f.get("id"), f.get("id"))
    for k in ("institucion", "titulo"):
        if isinstance(out[k], str) and ec.menciones(out[k], regex):
            out[k] = re.sub(r"\s+", " ", Limpiador({}, regex)(out[k], "fuente")).strip()
            cuenta["fuentes_neutralizadas"] += 1
    url = out.get("url") or ""
    if url and (ec.menciones(ec.unquote(url).replace("_", " "), regex) or ec.url_nombra(url)):
        m = re.match(r"(https?://[^/]+/)", url)
        out["url"] = m.group(1) if m else ""
        out["url_recortada"] = True
    return out


def paquete(e: dict, reg: dict, limpiar, validos: dict, ids, regex: list, cuenta: dict, avisos: list) -> dict:
    ids.fuentes = {}
    for f in e.get("fuentes", []):
        con_nombre = any(ec.menciones(str(f.get(k) or ""), regex) for k in ("institucion", "titulo"))
        ids.fuentes[f["id"]] = unica(f["id"].split("_")[0] + "_resena", ids.usados, 40, "_") if con_nombre else ids(f["id"], "fuente")
    gobs = [gobierno(g, reg, limpiar, validos, ids, cuenta, avisos) for g in e["gobiernos"]]
    usadas = {f for g in gobs for f in g["fuentes"]} | {ev["fuente"] for g in gobs for ev in g["eventos"]}
    r = e.get("regimen", {})
    ce = e.get("contexto_economico") or {}
    return {"formato": ec.FORMATO_PAQUETE, "version": 1, "id": e["id"], "titulo": e["titulo"], "periodo": e["periodo"],
            "resumen": limpiar(e.get("resumen"), f"{e['id']}.resumen"),
            "regimen": {k: r.get(k) for k in ("tipo", "constitucion", "legislativo", "escanos_total_senado", "escanos_total_camara")},
            "contexto_economico": {"exportaciones_principales": list(ce.get("exportaciones_principales") or []), "moneda": ce.get("moneda"),
                                   "inflacion": limpiar(ce.get("inflacion"), f"{e['id']}.inflacion"),
                                   "crisis": [limpiar(c, f"{e['id']}.crisis") for c in ce.get("crisis") or []]},
            "origen": {"dataset": "epoca-mis-anos-en-la-moneda v1", "corte_personajes": "2026-12-22", "importador": "tools/importar_epocas.py"},
            "gobiernos": gobs,
            "fuentes": [fuente_limpia(f, regex, cuenta, ids) for f in e.get("fuentes", []) if ids.fuentes.get(f.get("id")) in usadas]}


def indice(paquetes: list, neutros: dict) -> dict:
    eps = []
    for p in sorted(paquetes, key=lambda p: p["periodo"]["desde"]):
        eps.append({"id": p["id"], "titulo": p["titulo"], "periodo": p["periodo"], "archivo": p["id"] + ".json",
                    "gobiernos": [{"id": g["id"], "desde": g["desde"], "hasta": g["hasta"], "gobernante": g["gobernante"]["nombre"],
                                   "bandos": len(g["bandos"]), "eventos": len(g["eventos"])} for g in p["gobiernos"]]})
    return {"formato": "epoca-indice-mis-anos-en-la-moneda", "version": 1,
            "nota": "Motor de épocas (§FD Fase 6, docs/EPOCAS.md). Generado por tools/importar_epocas.py: no editar a mano. Fuera de "
                    "Datos.cargar_todo y de la huella: sim/epoca.gd lo lee aparte. «escenario» son los textos y pesos con que Epoca.a_escenario "
                    "arma un escenario del formato de docs/ESCENARIOS.md para cada gobierno.",
            "corte_personajes": "2026-12-22", "escenario": dict(neutros["escenario"], eventos_genericos=genericos(), cartas=ecar.copia_indice(), propias=ep.copia_indice(), legitimidad=el.copia_indice(), cascara=eca.copia_indice()), "epocas": eps}


def genericos() -> dict:
    """Años de tools/epocas_eventos_genericos.json (clasificación curada de los eventos de data/eventos.json): Epoca.a_escenario quita de
    un gobierno los eventos cuyo «desde» es posterior al año en que empieza. Solo los que tienen año: los atemporales no van."""
    clasif = eg.leer(eg.CLASIFICACION)
    return {"nota": "Copia de tools/epocas_eventos_genericos.json (clasificación a mano con su razón; ver ese archivo). «desde»: primer año "
                    "en que el evento genérico tiene sentido; Epoca.a_escenario lo quita de los gobiernos que empiezan antes (campo "
                    "«quitar_eventos» del escenario). Los eventos que no están aquí son atemporales. «fecha_fija»: eventos anclados a "
                    "una fecha civil que Epoca.a_escenario mueve a esa fecha de la época (campo «mover_eventos»). «mandato_anios»: eventos "
                    "que solo quedan en los gobiernos de ese largo.",
            "desde": eg.desde_por_id(clasif), "fecha_fija": eg.fechas_por_id(clasif), "mandato_anios": eg.mandato_por_id(clasif), "con_congreso": eg.congreso_por_id(clasif)}


def importar(fuente: Path) -> int:
    validos = ec.conjuntos_validos()
    neutros = ec.leer(ec.NEUTROS)
    archivos = sorted(fuente.glob("epoca_*.json"))
    epocas = [ec.leer(f) for f in archivos]
    avisos: list = []
    reg = personas(epocas)
    for n in neutros.get("personas_extra", {}):
        reg.setdefault(n, {"util": {"False"}, "muerte": set()})
    vetada = lista_vetada(reg, neutros.get("apellidos_sueltos", {}), avisos)
    vetada["apellidos_sueltos"] = regex_curados(neutros)
    regex = ec.compilar(vetada)
    limpiar = Limpiador(neutros, regex)
    cuenta = {k: 0 for k in ("gobernantes_neutros", "lideres_omitidos", "figuras_omitidas", "contrincantes_omitidos", "fuentes_neutralizadas")}
    ids = Ids(neutros)
    paquetes = [paquete(e, reg, limpiar, validos, ids, regex, cuenta, avisos) for e in epocas]
    avisos += ddhh.aplicar(paquetes)  # hechos documentados de derechos humanos, economía y sociedad (tools/epocas_contenido_ddhh.json)
    ec.SALIDA.mkdir(parents=True, exist_ok=True)
    for viejo in ec.SALIDA.glob("*.json"):
        viejo.unlink()
    for p in paquetes:
        (ec.SALIDA / (p["id"] + ".json")).write_text(json.dumps(p, ensure_ascii=False, indent=1) + "\n", encoding="utf-8")
    (ec.SALIDA / "indice.json").write_text(json.dumps(indice(paquetes, neutros), ensure_ascii=False, indent=1) + "\n", encoding="utf-8")
    ef.escribir()  # figuras jugables (data/epocas/figuras.json, desde tools/epocas_figuras.json)
    ec.LISTA_NO_UTILIZABLES.write_text(json.dumps({
        "nota": "Generado por tools/importar_epocas.py: formas de nombre de personas vivas o fallecidas hace menos de 5 años (corte "
                "2026-12-22) que no pueden aparecer en data/epocas/. Solo para la revisión (--verificar); no entra al juego.",
        "formas": dict(sorted(vetada["formas"].items()))}, ensure_ascii=False, indent=1) + "\n", encoding="utf-8")
    sin_uso = [t for t in limpiar.neutros if t not in limpiar.usados]
    for a in sorted(set(avisos)):
        print("[AVISO]", a)
    for t in sin_uso:
        print("[AVISO] texto neutro que ya no calza con la fuente:", t[:80])
    for a in limpiar.automaticos:
        print("[AVISO] mención reemplazada por «(nombre omitido)»:", a)
    ngob = sum(len(p["gobiernos"]) for p in paquetes)
    nev = sum(len(g["eventos"]) for p in paquetes for g in p["gobiernos"])
    print(f"Importadas {len(paquetes)} épocas, {ngob} gobiernos y {nev} eventos. Textos neutros escritos a mano: {len(limpiar.usados)}; "
          f"menciones automáticas: {len(limpiar.automaticos)}; {cuenta}")
    return verificar()


def verificar() -> int:
    validos = ec.conjuntos_validos()
    neutros = ec.leer(ec.NEUTROS)
    vetada = ec.leer(ec.LISTA_NO_UTILIZABLES)
    vetada["apellidos_sueltos"] = regex_curados(neutros)
    regex = ec.compilar(vetada)
    vetados_id = ec.apellidos_en_ids({"apellidos_en_ids": list(neutros.get("apellidos_sueltos", {}).keys())})
    err = []
    ind = ec.leer(ec.SALIDA / "indice.json")
    archivos = {f.name for f in ec.SALIDA.glob("*.json")} - {"indice.json", ef.ARCHIVO}
    listados = {e["archivo"] for e in ind.get("epocas", [])}
    if archivos != listados:
        err.append(f"indice.json no lista exactamente los paquetes: sobran {sorted(archivos - listados)}, faltan {sorted(listados - archivos)}")
    esc = ind.get("escenario", {})
    for k in ("alias_bloque", "apoyo_posicion", "generico", "otros", "lider_neutro", "autor", "descripcion", "nombre_generico", "sigla_generica", "titulo", "largo_id", "descripcion_sin_congreso", "congreso", "inicio", "eventos", "eventos_genericos", "modos", "cartas", "economia", "propias", "legitimidad", "cascara"):
        if k not in esc:
            err.append(f"indice.json: falta escenario.{k}")
    err += ec.revisar_corte(esc.get("eventos", {}).get("fecha_corte"), ind.get("corte_personajes")) + [f"indice.json: escenario.apoyo_posicion.{k} debe ser una cifra de una posición de alias_bloque" for k, v in esc.get("apoyo_posicion", {}).items() if not isinstance(v, (int, float)) or isinstance(v, bool) or k not in esc.get("alias_bloque", {})]
    clasif = eg.leer(eg.CLASIFICACION)
    err += [f"tools/epocas_eventos_genericos.json: {x}" for x in eg.revisar(clasif, eg.eventos_juego())]
    err += ecar.errores_indice(esc.get("cartas", {}), clasif["eventos"]) + ep.errores_indice(esc.get("propias", {})) + el.errores_indice(esc.get("legitimidad", {})) + eca.errores_indice(esc.get("cascara", {}))
    gen = esc.get("eventos_genericos", {})
    if gen.get("desde") != eg.desde_por_id(clasif) or gen.get("fecha_fija") != eg.fechas_por_id(clasif) or gen.get("mandato_anios") != eg.mandato_por_id(clasif) or gen.get("con_congreso") != eg.congreso_por_id(clasif):
        err.append("indice.json: escenario.eventos_genericos no coincide con tools/epocas_eventos_genericos.json (vuelve a importar)")
    total_gob = 0
    por_id = {}
    for e in ind.get("epocas", []):
        if e["archivo"] not in archivos:
            continue
        p = ec.leer(ec.SALIDA / e["archivo"])
        total_gob += len(p.get("gobiernos", []))
        por_id.update({g["id"]: g for g in p.get("gobiernos", [])})
        if [g["id"] for g in p.get("gobiernos", [])] != [g["id"] for g in e["gobiernos"]]:
            err.append(f"{e['archivo']}: los gobiernos no coinciden con indice.json")
        err += [f"{e['archivo']}: {x}" for x in ec.revisar_paquete(p, validos, regex, vetados_id)]
        err += [f"{e['archivo']}: {x}" for g in p.get("gobiernos", []) for x in ec.revisar_inflacion(g, esc.get("economia", {}))]
    err += ec.revisar_bando_curado(neutros.get("bando_gobernante", {}), por_id) + ec.revisar_apoyo_inicio(esc.get("apoyo_inicio", {}), neutros.get("escenario", {}).get("apoyo_inicio", {}), por_id)
    err += [f"indice.json: escenario.congreso.sin_congreso_gobiernos nombra «{g}», que no es un gobierno" for g in esc.get("congreso", {}).get("sin_congreso_gobiernos", []) if g not in por_id]
    for ruta, texto in ec.recorrer_textos(ind):
        err += [f"indice.json: nombre no utilizable «{f}» en {ruta}" for f, _p, _a, _b in ec.menciones(texto, regex)]
    err += autoprueba(validos, regex, vetados_id) + ddhh.revisar(regex) + ef.errores()  # ef: figuras jugables
    for x in err:
        print("ERROR:", x)
    if not err:
        print(f"OK: {len(listados)} épocas y {total_gob} gobiernos en data/epocas/ sin nombres no utilizables y con datos válidos")
    return 1 if err else 0


def autoprueba(validos: dict, regex: list, vetados_id: set) -> list:
    """Pruebas negativas de la revisión: un paquete con cada error inyectado debe dar al menos un error (como tools/test_validate.py)."""
    base = ec.leer(ec.SALIDA / "transicion_1990_hoy.json")
    vivo = next(iter(ec.leer(ec.LISTA_NO_UTILIZABLES)["formas"]))
    casos = {
        "nombre no utilizable en un texto": lambda p: p["gobiernos"][0]["eventos"][0].update(descripcion="Habla " + vivo + "."),
        "apellido suelto curado": lambda p: p["gobiernos"][0]["eventos"][0].update(titulo="Visita de Bachelet"),
        "nombre en el título de una fuente": lambda p: p["fuentes"][0].update(titulo=vivo),
        "apellido en un id": lambda p: p["gobiernos"][0]["bandos"][0].update(id="pdc_boric"),
        "categoría desconocida": lambda p: p["gobiernos"][0]["eventos"][0].update(categoria="magia"),
        "indicador desconocido": lambda p: next(e for e in p["gobiernos"][0]["eventos"] if e["opciones"])["opciones"][0]["efectos"].append({"ind": "suerte", "delta": 1}),
        "delta fuera de rango": lambda p: next(e for e in p["gobiernos"][0]["eventos"] if e["opciones"])["opciones"][0]["efectos"].append({"ind": "capital", "delta": 9}),
        "sigla mala": lambda p: p["gobiernos"][0]["bandos"][0].update(sigla="pdc"),
        "nota del dataset en el estilo": lambda p: p["gobiernos"][0].update(rival_historico={"presidente_real": {"estilo": "Gerencial. Murió en 2024: utilizable desde 2029."}}),
        "ministerio desconocido": lambda p: p["gobiernos"][0]["bandos"][0].update(ministerios_pedidos=["min_magia"]),
        "región desconocida": lambda p: p["gobiernos"][0]["bandos"][0].update(region_fuerte="marte"),
        "fuente que falta": lambda p: p["gobiernos"][0]["eventos"][0].update(fuente="no_existe"),
        "nombre en la dirección de una fuente": lambda p: p["fuentes"][0].update(url="https://example.org/" + ec.slug(vivo).replace(" ", "-") + "-muere.html"),
    }
    err = []
    if ec.revisar_paquete(base, validos, regex, vetados_id):
        err.append("autoprueba: el paquete de base ya tiene errores")
    for nombre, romper in casos.items():
        p = json.loads(json.dumps(base))
        romper(p)
        if not ec.revisar_paquete(p, validos, regex, vetados_id):
            err.append(f"autoprueba: la revisión no detecta «{nombre}»")
    err += ec.autoprueba_bando_curado() + ec.autoprueba_apoyo_inicio()
    if ec.revisar_corte("2025-12-22", "2026-12-22"):
        err.append("autoprueba: una fecha de corte de un año antes se rechaza")
    for malo in ("2026-01-01", "2025", None, "ayer"):
        if not ec.revisar_corte(malo, "2026-12-22"):
            err.append(f"autoprueba: la fecha de corte {malo!r} no se rechaza")
    return err


def main() -> int:
    if "--verificar" in sys.argv:
        return verificar()
    fuente = Path(sys.argv[sys.argv.index("--fuente") + 1]) if "--fuente" in sys.argv else FUENTE
    return importar(fuente)


if __name__ == "__main__":
    sys.exit(main())
