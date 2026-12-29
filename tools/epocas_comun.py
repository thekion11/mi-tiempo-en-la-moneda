#!/usr/bin/env python3
"""Piezas comunes del importador de épocas (tools/importar_epocas.py, docs/EPOCAS.md, §FD Fase 6).

Conjuntos válidos (leídos de los datos del juego), detector de nombres de personas no utilizables y revisión de un paquete de época ya
generado (data/epocas/<id>.json). Regla de personajes reales (dueño, 22-dic-2026, §FD): solo personas fallecidas hace al menos 5 años
(corte 2026-12-22: murió el 2021-12-22 o antes) pueden aparecer con su nombre; nunca una persona viva ni una fallecida hace menos.
"""
import json
import re
import unicodedata
from datetime import date
from pathlib import Path
from urllib.parse import unquote

ROOT = Path(__file__).resolve().parents[1]
DATA = ROOT / "data"
SALIDA = DATA / "epocas"
LISTA_NO_UTILIZABLES = ROOT / "tools" / "epocas_no_utilizables.json"
NEUTROS = ROOT / "tools" / "epocas_neutros.json"
CORTE = "2021-12-22"  # 5 años antes del corte del dataset (2026-12-22): fallecidos en esta fecha o antes son utilizables
FORMATO_PAQUETE = "epoca-paquete-mis-anos-en-la-moneda"
OMITIDO = "(nombre omitido)"  # reemplazo automático de una mención que no tiene texto neutro escrito a mano
TIPOS_EVENTO = {"crisis", "reforma", "guerra", "ley", "obra", "economia", "social", "eleccion", "desastre"}
POSICIONES = {"gobierno", "oposicion", "dividido"}
PARTICULAS = {"de", "del", "la", "las", "los", "y", "van", "von", "da"}
# Segundos nombres de pila frecuentes: en «Francisco Javier Cuadra» el segundo grupo es nombre y no apellido.
NOMBRES_DE_PILA = {"José", "Antonio", "Miguel", "Javier", "Francisco", "Guillermo", "Juan", "Carlos", "María", "Luis", "Manuel",
                   "Andrés", "Pablo", "Ignacio", "Joaquín", "Pedro", "Alberto", "Eduardo", "Jorge", "Rafael", "Enrique", "Ana"}
CLAVES_SIN_TEXTO = {"id", "fuente", "fuentes", "basado_en", "categoria", "tipo", "posicion", "region_fuerte", "ind", "formato",
                    "categorias_pedidas", "categorias_rechazadas", "ministerios_pedidos", "como_llego", "precision_fecha"}


def leer(ruta: Path):
    return json.loads(ruta.read_text(encoding="utf-8"))


def conjuntos_validos() -> dict:
    """Categorías, indicadores, ministerios, regiones y patrón de sigla que acepta el juego (no se copian: se leen de data/)."""
    cartas = leer(DATA / "cartas.json")
    eventos = leer(DATA / "eventos.json") + leer(DATA / "juego_eventos_reales.json") + leer(DATA / "eventos_crisis.json")
    inds = {f["ind"] for e in eventos for f in e.get("efectos_base", [])}
    inds |= {f["ind"] for e in eventos for o in (e.get("opciones") or []) for f in (o.get("efectos") or []) if isinstance(f, dict)}
    reglas = leer(DATA / "escenarios" / "reglas.json")
    return {
        "categorias": {c["categoria"] for c in cartas if c.get("categoria")},
        "indicadores": inds,
        "ministerios": {m["id"] for m in leer(DATA / "ministros.json") if not re.search(r"_[a-z]$", m["id"])},
        "regiones": {r["id"] for r in leer(DATA / "regiones.json")},
        "patron_sigla": reglas["patron_sigla"],
        "max_sigla": int(reglas["max_sigla"]),
    }


def sin_tildes(t: str) -> str:
    return "".join(c for c in unicodedata.normalize("NFD", t) if unicodedata.category(c) != "Mn")


def partes_nombre(nombre: str) -> tuple:
    """(nombres de pila, primer apellido, segundo apellido o "") con las partículas pegadas al apellido que siguen («de Castro»)."""
    grupos, pegar = [], ""
    for tok in nombre.split():
        if tok.lower() in PARTICULAS:
            pegar = (pegar + " " + tok).strip()
            continue
        grupos.append((pegar + " " + tok).strip())
        pegar = ""
    if len(grupos) <= 1:
        return grupos, "", ""
    if len(grupos) == 2:
        return grupos[:1], grupos[1], ""
    if len(grupos) == 3 and grupos[1] in NOMBRES_DE_PILA:
        return grupos[:2], grupos[2], ""
    return grupos[:-2], grupos[-2], grupos[-1]


def patrones_de(nombre: str) -> list:
    """Formas en que un texto puede nombrar a la persona: nombre completo, nombres + primer apellido, primer nombre + primer
    apellido y los dos apellidos juntos. Los apellidos sueltos solo entran por la lista curada (son ambiguos)."""
    pila, ap1, ap2 = partes_nombre(nombre)
    formas = {nombre}
    if ap1:
        formas.add(" ".join(pila + [ap1]))
        formas.add(pila[0] + " " + ap1)
    if ap1 and ap2:
        formas.add(ap1 + " " + ap2)
    return sorted(formas)


def compilar(denegados: dict) -> list:
    """Lista de (regex, persona) a partir de tools/epocas_no_utilizables.json (formas exactas y apellidos sueltos curados)."""
    out = []
    for forma, persona in denegados.get("formas", {}).items():
        out.append((re.compile(r"(?<![\wÁÉÍÓÚÑáéíóúñü])" + re.escape(forma) + r"(?![\wÁÉÍÓÚÑáéíóúñü])"), persona))
    for patron, persona in denegados.get("apellidos_sueltos", {}).items():
        out.append((re.compile(patron), persona))
    return out


def menciones(texto: str, regex: list) -> list:
    return [(m.group(0), persona, m.start(), m.end()) for r, persona in regex for m in r.finditer(texto)]


def recorrer_textos(x, ruta: str = ""):
    """(ruta, texto) de cada texto de un paquete que se puede mostrar (sin ids ni listas de códigos)."""
    if isinstance(x, dict):
        for k, v in x.items():
            if k in CLAVES_SIN_TEXTO and (isinstance(v, str) or (isinstance(v, list) and all(isinstance(i, str) for i in v))):
                continue
            yield from recorrer_textos(v, f"{ruta}.{k}")
    elif isinstance(x, list):
        for i, v in enumerate(x):
            yield from recorrer_textos(v, f"{ruta}[{i}]")
    elif isinstance(x, str):
        yield ruta, (unquote(x).replace("_", " ") if ruta.endswith(".url") else x)


_FORMAS_SLUG: list = []


def formas_slug() -> list:
    """Nombres no utilizables y apellidos curados, en minúsculas y sin tildes, para buscarlos dentro de una dirección web
    (las direcciones escriben «rodolfo-stange» en minúsculas y con guiones, que las expresiones de texto no ven)."""
    if not _FORMAS_SLUG:
        den = leer(LISTA_NO_UTILIZABLES)
        _FORMAS_SLUG.extend(sorted({slug(f) for f in den.get("formas", {})} | apellidos_en_ids(den)))
    return _FORMAS_SLUG


def slug(t: str) -> str:
    return re.sub(r"[^a-z0-9]+", " ", sin_tildes(unquote(t)).lower()).strip()


def url_nombra(url: str) -> list:
    """Nombres no utilizables que aparecen en una dirección web (palabras enteras)."""
    s = " " + slug(url) + " "
    return [f for f in formas_slug() if f and " " + f + " " in s]


def recorrer_urls(x, ruta: str = ""):
    if isinstance(x, dict):
        for k, v in x.items():
            if k == "url" and isinstance(v, str):
                yield f"{ruta}.url", v
            else:
                yield from recorrer_urls(v, f"{ruta}.{k}")
    elif isinstance(x, list):
        for i, v in enumerate(x):
            yield from recorrer_urls(v, f"{ruta}[{i}]")


def recorrer_ids(x, ruta: str = ""):
    if isinstance(x, dict):
        for k, v in x.items():
            if k == "id" and isinstance(v, str):
                yield f"{ruta}.id", v
            yield from recorrer_ids(v, f"{ruta}.{k}")
    elif isinstance(x, list):
        for i, v in enumerate(x):
            yield from recorrer_ids(v, f"{ruta}[{i}]")


def apellidos_en_ids(denegados: dict) -> set:
    """Apellidos curados en minúsculas y sin tildes: un id como «ev_1994_stange» también nombra a la persona."""
    return {sin_tildes(p).lower() for p in denegados.get("apellidos_en_ids", [])}


def bando_gobernante(g: dict, curado: dict, importados: list):
    """Id importado del bando del gobernante (modos «Jugar como» y «Enfrentar al presidente real», sim/epoca_modos.gd): el «bando» de la
    fuente si es el id de un bando o el único cuyo id empieza con él y «_»; si no, el de tools/epocas_neutros.json › bando_gobernante (null:
    sin bando). None si no se resuelve (el importador avisa)."""
    ids = [b["id"] for b in g["bandos"]]
    v = curado[g["id"]] if g["id"] in curado else g["gobernante"].get("bando")
    if g["id"] not in curado and v not in ids:
        pref = [i for i in ids if isinstance(v, str) and i.startswith(v + "_")]
        v = pref[0] if len(pref) == 1 else None
    return importados[ids.index(v)]["id"] if v in ids else None


def revisar_bando_curado(curado: dict, gobiernos: dict) -> list:
    """Errores de tools/epocas_neutros.json › bando_gobernante contra los gobiernos generados (`gobiernos`: id -> gobierno del paquete):
    cada clave (salvo «nota») es un gobierno, y un valor que no es null es el id de uno de sus bandos (bando_gobernante no lo busca por
    prefijo; los ids de bando de esos gobiernos se importan tal cual) y resolvió el bando del gobernante. Un valor mal escrito dejaba al
    gobierno sin «Jugar como» sin aviso; así --verificar lo ve aunque no se haya vuelto a importar."""
    err = []
    for gid, v in curado.items():
        if gid == "nota":
            continue
        g = gobiernos.get(gid)
        if g is None:
            err.append(f"epocas_neutros.json › bando_gobernante: «{gid}» no es un gobierno de data/epocas/")
        elif v is not None and not isinstance(v, str):
            err.append(f"epocas_neutros.json › bando_gobernante › {gid}: el valor debe ser el id de un bando o null")
        elif v is not None and (g.get("gobernante", {}).get("bando") is None or v not in [b.get("id") for b in g.get("bandos", [])]):
            err.append(f"epocas_neutros.json › bando_gobernante › {gid}: «{v}» no es el id de un bando de ese gobierno")
        elif v is None and g.get("gobernante", {}).get("bando") is not None:
            err.append(f"epocas_neutros.json › bando_gobernante › {gid}: es null pero el gobierno trae bando")
    return err


def autoprueba_bando_curado() -> list:
    """Pruebas negativas de revisar_bando_curado (las corre importar_epocas.py --verificar)."""
    err = []
    for nombre, curado in (("bando curado que no es un bando", {"gob_x": "no_existe"}), ("bando curado de un gobierno que no existe", {"gob_y": "a"}),
                           ("bando curado que no es texto", {"gob_x": 3})):
        if not revisar_bando_curado(curado, {"gob_x": {"gobernante": {"bando": None}, "bandos": [{"id": "a"}]}}):
            err.append(f"autoprueba: la revisión no detecta «{nombre}»")
    if not revisar_bando_curado({"gob_x": "b"}, {"gob_x": {"gobernante": {"bando": "a"}, "bandos": [{"id": "a"}]}}):
        err.append("autoprueba: la revisión no detecta «bando curado mal escrito sin volver a importar»")
    if revisar_bando_curado({"nota": "x", "gob_x": "a"}, {"gob_x": {"gobernante": {"bando": "a"}, "bandos": [{"id": "a"}]}}):
        err.append("autoprueba: un bando curado que se resolvió se rechaza")
    return err


def revisar_apoyo_inicio(ai, curado, por_id: dict) -> list:
    """escenario.apoyo_inicio: {gobierno: {bando: posición al empezar}}; gobiernos y bandos que existen, posiciones válidas y la misma copia
    que tools/epocas_neutros.json (revisión del 29-dic-2026: Balmaceda 1886 traía las posiciones de 1891)."""
    err = []
    if ai != curado:
        err.append("indice.json: escenario.apoyo_inicio no coincide con tools/epocas_neutros.json (vuelve a importar)")
    if not isinstance(ai, dict):
        return err + ["indice.json: escenario.apoyo_inicio debe ser un objeto"]
    for gob, bandos in ai.items():
        if gob not in por_id:
            err.append(f"indice.json: escenario.apoyo_inicio nombra «{gob}», que no es un gobierno")
            continue
        ids = {b.get("id") for b in por_id[gob].get("bandos", [])}
        for bid, pos in (bandos.items() if isinstance(bandos, dict) else []):
            if bid not in ids:
                err.append(f"indice.json: escenario.apoyo_inicio.{gob} nombra «{bid}», que no es un bando de ese gobierno")
            elif pos not in POSICIONES:
                err.append(f"indice.json: escenario.apoyo_inicio.{gob}.{bid} debe ser una de {sorted(POSICIONES)}")
    return err


def autoprueba_apoyo_inicio() -> list:
    """Pruebas negativas de revisar_apoyo_inicio (las corre importar_epocas.py --verificar)."""
    err = []
    gob = {"gob_x": {"bandos": [{"id": "b1"}]}}
    if revisar_apoyo_inicio({"gob_x": {"b1": "dividido"}}, {"gob_x": {"b1": "dividido"}}, gob):
        err.append("autoprueba: un apoyo_inicio bueno se rechaza")
    for nombre, ai in (("gobierno que no existe", {"gob_y": {}}), ("bando de otro gobierno", {"gob_x": {"b2": "dividido"}}), ("posición desconocida", {"gob_x": {"b1": "neutro"}})):
        if not revisar_apoyo_inicio(ai, ai, gob):
            err.append(f"autoprueba: apoyo_inicio con {nombre} no se rechaza")
    if not revisar_apoyo_inicio({"gob_x": {"b1": "dividido"}}, {}, gob):
        err.append("autoprueba: apoyo_inicio distinto de tools/epocas_neutros.json no se rechaza")
    return err


NOTAS_DATASET = ("utilizable", "murió en")  # notas del dataset sobre la regla de personas: nunca llegan a un texto del juego


def sin_notas(texto):
    """El texto sin las oraciones que son notas del dataset sobre la regla de personas («Murió en 2024: utilizable desde 2029.»); None
    queda None. Se corta por oraciones («. »): una oración con una de las NOTAS_DATASET (sin distinguir mayúsculas) se quita entera."""
    if not isinstance(texto, str):
        return texto
    oraciones = re.split(r"(?<=\.)\s+", texto.strip())
    return " ".join(o for o in oraciones if not any(n in o.lower() for n in NOTAS_DATASET)).strip()


def revisar_paquete(p: dict, validos: dict, regex: list, ids_vetados: set) -> list:
    """Errores de un paquete de época generado (lo que exige --verificar)."""
    err = []
    if p.get("formato") != FORMATO_PAQUETE or p.get("version") != 1:
        err.append("formato o versión desconocidos")
    fuentes = {f.get("id") for f in p.get("fuentes", [])}
    for f in p.get("fuentes", []):
        if not f.get("institucion") or not f.get("titulo"):
            err.append(f"fuente {f.get('id')}: sin institución o título")
    for g in p.get("gobiernos", []):
        gid = g.get("id")
        if not isinstance(g.get("gobernante", {}).get("nombre"), str) or not g["gobernante"]["nombre"]:
            err.append(f"{gid}: gobernante sin nombre ni descripción")
        if not g.get("fuentes") or any(f not in fuentes for f in g.get("fuentes", [])):
            err.append(f"{gid}: fuentes del gobierno vacías o desconocidas")
        if not g.get("bandos"):
            err.append(f"{gid}: sin bandos")
        estilo = ((g.get("rival_historico") or {}).get("presidente_real") or {}).get("estilo")
        if isinstance(estilo, str) and any(n in estilo.lower() for n in NOTAS_DATASET):
            err.append(f"{gid}: el estilo del presidente real trae una nota del dataset («utilizable» o «Murió en»)")
        if g.get("gobernante", {}).get("bando") is not None and g["gobernante"]["bando"] not in [b.get("id") for b in g.get("bandos", [])]:
            err.append(f"{gid}: el bando del gobernante «{g['gobernante']['bando']}» no es un bando del gobierno")
        siglas = set()
        for b in g.get("bandos", []):
            s = b.get("sigla", "")
            if not re.fullmatch(validos["patron_sigla"].strip("^$"), s):
                err.append(f"{gid}/{b.get('id')}: sigla no válida «{s}»")
            if s in siglas:
                err.append(f"{gid}/{b.get('id')}: sigla repetida «{s}»")
            siglas.add(s)
            if b.get("posicion") not in POSICIONES:
                err.append(f"{gid}/{b.get('id')}: posición desconocida")
            if b.get("region_fuerte") is not None and b["region_fuerte"] not in validos["regiones"]:
                err.append(f"{gid}/{b.get('id')}: región desconocida «{b['region_fuerte']}»")
            for c in b.get("categorias_pedidas", []) + b.get("categorias_rechazadas", []):
                if c not in validos["categorias"]:
                    err.append(f"{gid}/{b.get('id')}: categoría desconocida «{c}»")
            for m in b.get("ministerios_pedidos", []):
                if m not in validos["ministerios"]:
                    err.append(f"{gid}/{b.get('id')}: ministerio desconocido «{m}»")
            ide = b.get("ideologia", {})
            if not all(isinstance(ide.get(e), (int, float)) and abs(ide[e]) <= 1 for e in ("eco", "inst")):
                err.append(f"{gid}/{b.get('id')}: ideología fuera de [-1, 1]")
        for e in g.get("eventos", []):
            eid = e.get("id")
            if e.get("categoria") not in validos["categorias"]:
                err.append(f"{eid}: categoría desconocida «{e.get('categoria')}»")
            if e.get("tipo") not in TIPOS_EVENTO:
                err.append(f"{eid}: tipo desconocido «{e.get('tipo')}»")
            if e.get("fuente") not in fuentes:
                err.append(f"{eid}: fuente «{e.get('fuente')}» que no está en la lista de la época")
            if not e.get("opciones") and not e.get("sensible"):  # un hecho sensible es un aviso de memoria, sin opciones
                err.append(f"{eid}: sin opciones")
            for o in e.get("opciones", []):
                for f in o.get("efectos", []):
                    if f.get("ind") not in validos["indicadores"]:
                        err.append(f"{eid}: indicador desconocido «{f.get('ind')}»")
                    if not isinstance(f.get("delta"), (int, float)) or abs(f["delta"]) > 8:
                        err.append(f"{eid}: delta fuera de −8..8")
    for ruta, texto in recorrer_textos(p):
        for forma, persona, _a, _b in menciones(texto, regex):
            err.append(f"nombre no utilizable «{forma}» ({persona}) en {ruta}")
    for ruta, url in recorrer_urls(p):
        for f in url_nombra(url):
            err.append(f"la dirección web de {ruta} nombra a una persona no utilizable («{f}»)")
    for ruta, ident in recorrer_ids(p):
        trozos = set(sin_tildes(ident).lower().split("_"))
        for ap in sorted(trozos & ids_vetados):
            err.append(f"el id «{ident}» ({ruta}) lleva el apellido de una persona no utilizable («{ap}»)")
    return err


def revisar_corte(corte, corte_dataset) -> list:
    """escenario.eventos.fecha_corte (EpocaEventos.fuera): una fecha AAAA-MM-DD al menos un año (365 días) antes del corte del dataset."""
    try:
        if not isinstance(corte, str) or not re.fullmatch(r"\d{4}-\d{2}-\d{2}", corte):
            raise ValueError
        if (date.fromisoformat(corte_dataset) - date.fromisoformat(corte)).days < 365:
            return [f"indice.json: escenario.eventos.fecha_corte {corte} debe ser al menos un año anterior a {corte_dataset}"]
    except (ValueError, TypeError):
        return [f"indice.json: escenario.eventos.fecha_corte debe ser una fecha AAAA-MM-DD (hay {corte!r})"]
    return []


_PAR_INFLACION = re.compile(r"(-?\d+(?:,\d+)?) ?% \((\d{4})[,)]")


def inflacion(ce: dict) -> dict:
    """Serie de inflación anual de un gobierno (sim/epoca_economia.gd): la del dataset (IPC-B de Wagner y Díaz, con su confiabilidad) o, si no
    trae, la que da su texto en promedio anual («26,0 % (1990); 21,8 % (1991)…», Banco Mundial vía FRED). Claves de `escenario.economia.fuentes`."""
    serie = ce.get("inflacion_anual")
    if serie:
        return {"inflacion_anual": serie, "inflacion_fuente": "ipc_wagner_diaz", "inflacion_confiabilidad": ce.get("inflacion_confiabilidad")}
    texto = ce.get("inflacion") or ""
    pares = _PAR_INFLACION.findall(texto) if "promedio anual" in texto.lower() else []
    if pares:
        return {"inflacion_anual": {a: float(v.replace(",", ".")) for v, a in pares}, "inflacion_fuente": "banco_mundial", "inflacion_confiabilidad": None}
    return {"inflacion_anual": None, "inflacion_fuente": None, "inflacion_confiabilidad": None}


def revisar_inflacion(g: dict, cfg: dict) -> list:
    """Errores de la serie de inflación de un gobierno del paquete: años de 4 cifras con un número finito y una fuente de `escenario.economia.fuentes`."""
    e = g.get("economia", {})
    s = e.get("inflacion_anual")
    if s is None:
        return []
    ok = isinstance(s, dict) and s and all(re.fullmatch(r"\d{4}", str(a)) and isinstance(v, (int, float)) and not isinstance(v, bool) and abs(v) < 1e4 for a, v in s.items())
    err = [] if ok else [f"{g.get('id')}: inflacion_anual no es {{año: número}}"]
    if e.get("inflacion_fuente") not in cfg.get("fuentes", {}):
        err.append(f"{g.get('id')}: inflacion_fuente desconocida «{e.get('inflacion_fuente')}»")
    if not isinstance(e.get("inflacion_confiabilidad"), (str, type(None))):
        err.append(f"{g.get('id')}: inflacion_confiabilidad no es texto")  # «baja», o «baja (1851-1859); media (1860-1861)»: EpocaEconomia no siembra si empieza en «baja»
    return err
