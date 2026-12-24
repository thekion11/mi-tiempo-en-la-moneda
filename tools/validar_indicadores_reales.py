"""§C5-5: cifras reales de los indicadores (data/indicadores_reales.json). La llama validate_data.py.
Índices sociales (docs/INDICES_SOCIALES.md): también la sección leyes.json › indices_sociales (validar_indices)."""
import json
import re

CABECERA = {"aprobacion", "capital", "cohesion", "fiscal"}
NUM = ("inicial", "min", "max", "ajuste", "desgaste")


def validar(leyes: dict, ids_fuentes: set, carpeta) -> None:
    """Cada indicador que ve el jugador tiene su cifra real, con una fuente que existe; ValueError si falta algo."""
    x = json.loads((carpeta / "indicadores_reales.json").read_text(encoding="utf-8"))
    ind = x["indicadores"]
    piden = CABECERA | {i["id"] for i in leyes["economia"]["indicadores"]} | set(x["otros"]) | {i["id"] for i in leyes.get("indices_sociales", {}).get("indices", [])}
    if set(ind) != piden:
        raise ValueError(f"indicadores_reales: sobran o faltan {sorted(set(ind) ^ piden)}")
    for k, v in ind.items():
        if not v["mide"].strip() or not re.search(r"\d", v["dato"]):
            raise ValueError(f"indicadores_reales {k}: lleva qué mide y una cifra")
        if k in x["otros"] and not v.get("nombre"):
            raise ValueError(f"indicadores_reales {k}: lleva nombre")
    for k, ref in [(k, v["fuente"]) for k, v in ind.items()] + list(x["glosario"].items()):
        if not ref.startswith("fuentes.json#") or ref.split("#", 1)[1] not in ids_fuentes:
            raise ValueError(f"indicadores_reales {k}: fuente inexistente «{ref}»")
    validar_indices(leyes, carpeta)


AREAS = {"social", "cultural", "economico"}


def _cifra(ind: dict, carpeta) -> None:
    """El valor inicial del índice es la cifra oficial que cita su texto real (en la escala del índice), y su ficha trae lo que pide el
    contrato con el informe del legado: nombre, unidad, mejor («alto» o «bajo») y area (social, cultural o economico)."""
    x = json.loads((carpeta / "indicadores_reales.json").read_text(encoding="utf-8"))["indicadores"][ind["id"]]
    if x.get("nombre") != ind["nombre"] or x.get("unidad") != ind["unidad"] or x.get("area") not in AREAS \
            or x.get("mejor") != ("alto" if ind["bueno_si_sube"] else "bajo"):
        raise ValueError(f"indices_sociales {ind['id']}: la ficha de indicadores_reales no trae nombre, unidad, mejor y area como el índice")
    cifras = {float(c.replace(".", "").replace(",", ".")) for c in re.findall(r"\d[\d.]*(?:,\d+)?", x["dato"])}
    v = float(ind["inicial"])
    if not any(abs(c - v) < 1e-9 or abs(c / 1000.0 - v) < 1e-6 for c in cifras):
        raise ValueError(f"indices_sociales {ind['id']}: el inicial {v} no es la cifra oficial de su texto real ({sorted(cifras)})")


def validar_indices(leyes: dict, carpeta) -> None:
    """Forma de leyes.json › indices_sociales: ids únicos, límites, referencias a indicadores, categorías, eventos y el panel completo."""
    cfg = leyes.get("indices_sociales")
    if cfg is None:
        return
    eco = {i["id"]: i for i in leyes["economia"]["indicadores"]}
    ids = [i["id"] for i in cfg["indices"]]
    if len(set(ids)) != len(ids) or set(ids) & (set(eco) | CABECERA):
        raise ValueError("indices_sociales: ids repetidos o que chocan con otro indicador")
    nucleo = set(cfg["nucleo"])
    if nucleo != CABECERA or any(not n["nombre"] or not isinstance(n["ref"], (int, float)) for n in cfg["nucleo"].values()):
        raise ValueError("indices_sociales.nucleo: los cuatro indicadores de arriba, con nombre y valor de referencia")
    for i in cfg["indices"]:
        if any(not isinstance(i[k], (int, float)) for k in NUM) or not (i["min"] <= i["inicial"] <= i["max"]):
            raise ValueError(f"indices_sociales {i['id']}: números o límites inválidos")
        if not (0 < i["ajuste"] <= 1 and 0 <= i["desgaste"] < 1 and isinstance(i["rezago"], int) and i["rezago"] >= 0):
            raise ValueError(f"indices_sociales {i['id']}: ajuste, desgaste o rezago fuera de rango")
        for x in i["sigue"]:
            if x not in eco and x not in nucleo:
                raise ValueError(f"indices_sociales {i['id']}: sigue a «{x}», que no es indicador")
        _cifra(i, carpeta)
    for grupo in ("cartas", "familias_evento", "eventos"):
        for clave, deltas in cfg[grupo].items():
            if set(deltas) - set(ids):
                raise ValueError(f"indices_sociales {grupo}.{clave}: índices inexistentes {sorted(set(deltas) - set(ids))}")
    eventos = set(leyes["economia"]["eventos"])
    if set(cfg["eventos"]) - eventos:
        raise ValueError(f"indices_sociales.eventos: no están en economia.eventos {sorted(set(cfg['eventos']) - eventos)}")
    en_panel = [x for s in cfg["panel"] for x in s["ids"]]
    todos = CABECERA | set(eco) | set(ids)
    if len(en_panel) != len(set(en_panel)) or set(en_panel) != todos:
        raise ValueError(f"indices_sociales.panel: cada indicador va una vez; sobran o faltan {sorted(set(en_panel) ^ todos)}")
