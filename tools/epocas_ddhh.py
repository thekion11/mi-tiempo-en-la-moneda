#!/usr/bin/env python3
"""Contenido curado de derechos humanos y hechos documentados por época (tools/epocas_contenido_ddhh.json; docs/EPOCAS.md › «Hechos
documentados», docs/DECISIONES.md §FD). Lo usa tools/importar_epocas.py: `aplicar` lo une a los paquetes al importar y `revisar` lo exige
en --verificar.

- «mejoras»: campos nuevos (título, descripción, lo que pasó, fuente, fecha, sensible) de hechos del dataset, por su id importado. Con
  «sensible» un hecho del dataset que venía como decisión pasa a aviso de memoria (sin opciones ni efectos).
- «memoria»: ids de matanzas y represiones de huelgas, tomas y alzamientos (de cualquier época) que deben llegar como aviso de memoria:
  docs/EPOCAS.md dice «nunca una masacre como decisión», y --verificar lo exige (sensible y sin opciones en el paquete).
- «eventos»: hechos nuevos de un gobierno, con su fuente. Con «sensible» son avisos de memoria: sin opciones ni efectos (EpocaEventos los
  marca `memoria`, fuera de lo que puntúa o comenta la semana). Los demás traen opciones con efectos como los del dataset.
- «fuentes»: fuentes nuevas (ids «dh_…»), que se suman al paquete de cada época que las usa.
Todo hecho sensible de los paquetes (también los 17 del dataset) queda sin opciones: nunca hubo una decisión que dé o quite puntos por una
violación de derechos humanos. Los textos se revisan contra las personas no utilizables (tools/epocas_no_utilizables.json) igual que el
resto del paquete, y los largos contra data/escenarios/reglas.json para que el juego no los corte.
"""
import copy
import json
import re

import epocas_comun as ec

CONTENIDO = ec.ROOT / "tools" / "epocas_contenido_ddhh.json"
TIPOS_FUENTE = {"primaria", "academica", "secundaria"}
CAMPOS_MEJORA = ("titulo", "descripcion", "lo_que_paso", "fuente", "fecha", "sensible")
CAMPOS_EVENTO = ("id", "fecha", "titulo", "descripcion", "categoria", "tipo", "opciones", "lo_que_paso", "fuente")


def leer() -> dict:
    return ec.leer(CONTENIDO)


def _evento_paquete(e: dict) -> dict:
    out = {k: copy.deepcopy(e[k]) for k in CAMPOS_EVENTO}
    out["cifras_ilustrativas"] = not e.get("sensible", False)  # los efectos de las opciones son ilustrativos; las cifras del texto, no
    if e.get("sensible"):
        out["sensible"] = True
    return out


def aplicar(paquetes: list, contenido: dict = None) -> list:
    """Une el contenido curado a los paquetes ya importados (en el lugar). Devuelve avisos (lo que no se pudo unir; --verificar falla)."""
    c = contenido if contenido is not None else leer()
    avisos = []
    fuentes = {f["id"]: f for f in c.get("fuentes", [])}
    por_ev = {e["id"]: (p, e) for p in paquetes for g in p["gobiernos"] for e in g["eventos"]}
    por_gob = {(p["id"], g["id"]): (p, g) for p in paquetes for g in p["gobiernos"]}

    def con_fuente(p: dict, fid: str):
        if fid in fuentes and fid not in {f["id"] for f in p["fuentes"]}:
            p["fuentes"].append(copy.deepcopy(fuentes[fid]))

    for eid, m in c.get("mejoras", {}).items():
        if eid not in por_ev:
            avisos.append(f"contenido ddhh: la mejora «{eid}» no es un hecho de los paquetes")
            continue
        p, e = por_ev[eid]
        for k in CAMPOS_MEJORA:
            if k in m:
                e[k] = m[k]
        if m.get("sensible"):
            e["cifras_ilustrativas"] = False  # aviso de memoria: sin opciones ni efectos ilustrativos (las vacía el bucle de abajo)
        con_fuente(p, e["fuente"])
    for nuevo in c.get("eventos", []):
        pg = por_gob.get((nuevo.get("epoca"), nuevo.get("gobierno")))
        if pg is None:
            avisos.append(f"contenido ddhh: «{nuevo.get('id')}» apunta a un gobierno que no existe ({nuevo.get('epoca')}/{nuevo.get('gobierno')})")
            continue
        p, g = pg
        g["eventos"].append(_evento_paquete(nuevo))
        con_fuente(p, nuevo["fuente"])
    for p in paquetes:
        for g in p["gobiernos"]:
            for e in g["eventos"]:
                if e.get("sensible"):
                    e["opciones"] = []  # aviso de memoria: ninguna opción que dé o quite puntos
    return avisos


def errores_contenido(c: dict, paquetes: list, regex: list, reglas: dict, corte: str) -> list:
    """Errores del contenido curado frente a los paquetes generados (lo que exige --verificar)."""
    err = []
    nuevas = {}
    for f in c.get("fuentes", []):
        fid = f.get("id", "")
        if not re.fullmatch(r"dh_[a-z0-9_]+", fid) or fid in nuevas:
            err.append(f"fuente «{fid}»: id sin el prefijo dh_ o repetido")
        nuevas[fid] = f
        if not f.get("institucion") or not f.get("titulo") or not str(f.get("url", "")).startswith("https://") or f.get("tipo") not in TIPOS_FUENTE:
            err.append(f"fuente «{fid}»: falta institución, título, dirección https o tipo conocido")
        if len(f"{f.get('institucion')}: {f.get('titulo')}") > int(reglas["max_fuente_evento"]):
            err.append(f"fuente «{fid}»: «institución: título» pasa de {reglas['max_fuente_evento']} caracteres")
    por_ev = {e["id"]: (p, g, e) for p in paquetes for g in p["gobiernos"] for e in g["eventos"]}
    por_gob = {(p["id"], g["id"]): (p, g) for p in paquetes for g in p["gobiernos"]}
    hechos = [(eid, m, None) for eid, m in c.get("mejoras", {}).items()] + [(n.get("id"), n, n) for n in c.get("eventos", [])]
    for eid, m, nuevo in hechos:
        if nuevo is not None and (nuevo.get("epoca"), nuevo.get("gobierno")) not in por_gob:
            err.append(f"«{eid}»: gobierno desconocido {nuevo.get('epoca')}/{nuevo.get('gobierno')}")
            continue
        if eid not in por_ev:
            err.append(f"«{eid}»: no está en data/epocas/ (vuelve a importar)")
            continue
        p, g, e = por_ev[eid]
        if nuevo is not None and g["id"] != nuevo["gobierno"]:
            err.append(f"«{eid}»: está en {g['id']} y no en {nuevo['gobierno']}")
        esperado = _evento_paquete(nuevo) if nuevo is not None else {k: m[k] for k in CAMPOS_MEJORA if k in m}
        if any(e.get(k) != v for k, v in esperado.items() if k != "opciones" or not e.get("sensible")):
            err.append(f"«{eid}»: data/epocas/ no coincide con el contenido curado (vuelve a importar)")
        if not m.get("fuente") and not (nuevo is None and e.get("fuente")):
            err.append(f"«{eid}»: sin fuente")
        if e.get("fuente") not in {f.get("id") for f in p["fuentes"]}:
            err.append(f"«{eid}»: la fuente «{e.get('fuente')}» no está en el paquete de {p['id']}")
        err += _textos(eid, m, regex, reglas)
        if nuevo is not None:
            err += _nuevo(nuevo, g, reglas, corte)
    for p in paquetes:
        for g in p["gobiernos"]:
            for e in g["eventos"]:
                if e.get("sensible") and e.get("opciones"):
                    err.append(f"«{e['id']}»: un hecho sensible no puede traer opciones (aviso de memoria, sin puntos)")
    curado = dict(c.get("mejoras", {}), **{n.get("id"): n for n in c.get("eventos", [])})
    for eid in c.get("memoria", []):
        if eid in curado and not curado[eid].get("sensible"):
            err.append(f"«{eid}»: en «memoria» pero su mejora o evento curado no dice «sensible»")
        e = por_ev[eid][2] if eid in por_ev else None
        if e is None or not e.get("sensible") or e.get("opciones") or e.get("efectos_base") or e.get("cifras_ilustrativas"):
            err.append(f"«{eid}»: una matanza va como aviso de memoria (sensible, sin opciones ni efectos), nunca como decisión")
    return err


def _textos(eid: str, m: dict, regex: list, reglas: dict) -> list:
    err = []
    largos = {"titulo": "max_titulo_evento", "descripcion": "max_texto_evento", "lo_que_paso": "max_texto_evento"}
    textos = [(k, m[k], int(reglas[r])) for k, r in largos.items() if k in m] + [("opción", o.get("texto", ""), int(reglas["max_opcion_evento"])) for o in m.get("opciones", [])]
    for k, t, maximo in textos:
        if not isinstance(t, str) or not t.strip():
            err.append(f"«{eid}»: {k} vacío")
            continue
        if len(t) > maximo:
            err.append(f"«{eid}»: {k} de {len(t)} caracteres (máximo {maximo}: el juego lo cortaría)")
        if any(x in t.lower() for x in reglas.get("prohibido_en_textos", [])):
            err.append(f"«{eid}»: {k} con una marca prohibida en los textos del juego")
        err += [f"«{eid}»: {k} nombra a una persona no utilizable («{f}», {pers})" for f, pers, _a, _b in ec.menciones(t, regex)]
    return err


def _nuevo(n: dict, g: dict, reglas: dict, corte: str) -> list:
    eid = n["id"]
    err = []
    if not re.fullmatch(r"ev_\d{4}_[a-z0-9_]+", eid):
        err.append(f"«{eid}»: id que no sigue ev_AAAA_palabras")
    f = n.get("fecha")
    if not isinstance(f, str) or not re.fullmatch(r"\d{4}(-\d{2}(-\d{2})?)?", f):
        err.append(f"«{eid}»: fecha AAAA, AAAA-MM o AAAA-MM-DD")
    elif not (g["desde"][: len(f)] <= f <= g["hasta"][: len(f)]) or f > corte:
        err.append(f"«{eid}»: fecha {f} fuera del gobierno ({g['desde']} a {g['hasta']}) o posterior al corte {corte}")
    if n.get("sensible"):
        if n.get("opciones"):
            err.append(f"«{eid}»: sensible con opciones (debe ser un aviso de memoria)")
        return err
    ops = n.get("opciones") or []
    if not 2 <= len(ops) <= int(reglas["max_opciones_evento"]):
        err.append(f"«{eid}»: una decisión trae de 2 a {reglas['max_opciones_evento']} opciones")
    for o in ops:
        efs = o.get("efectos") or []
        if not 1 <= len(efs) <= int(reglas["max_efectos_evento"]):
            err.append(f"«{eid}»: cada opción trae de 1 a {reglas['max_efectos_evento']} efectos")
    return err


def revisar(regex: list) -> list:
    """Lo que corre importar_epocas.py --verificar: el contenido contra data/epocas/ y sus pruebas negativas."""
    c = leer()
    ind = ec.leer(ec.SALIDA / "indice.json")
    paquetes = [ec.leer(ec.SALIDA / e["archivo"]) for e in ind.get("epocas", [])]
    reglas = ec.leer(ec.DATA / "escenarios" / "reglas.json")
    corte = ind.get("escenario", {}).get("eventos", {}).get("fecha_corte", "")
    err = [f"tools/epocas_contenido_ddhh.json: {x}" for x in errores_contenido(c, paquetes, regex, reglas, corte)]
    return err + autoprueba(c, paquetes, regex, reglas, corte)


def autoprueba(c: dict, paquetes: list, regex: list, reglas: dict, corte: str) -> list:
    """Pruebas negativas: cada error inyectado en el contenido (o en un paquete) debe dar al menos un error."""
    vivo = next(iter(ec.leer(ec.LISTA_NO_UTILIZABLES)["formas"]))
    sens = next(i for i, e in enumerate(c["eventos"]) if e.get("sensible"))
    dec = next(i for i, e in enumerate(c["eventos"]) if not e.get("sensible"))
    casos = {
        "evento nuevo sin fuente": lambda x, _p: x["eventos"][sens].update(fuente=""),
        "fuente que no está": lambda x, _p: x["eventos"][dec].update(fuente="dh_no_existe"),
        "fuente sin dirección": lambda x, _p: x["fuentes"][0].update(url=""),
        "persona viva en un texto": lambda x, _p: x["eventos"][sens].update(descripcion="Declara " + vivo + "."),
        "persona viva en una mejora": lambda x, _p: next(iter(x["mejoras"].values())).update(lo_que_paso="Lo dijo " + vivo + "."),
        "sensible con opciones": lambda x, _p: x["eventos"][sens].update(opciones=[{"texto": "Sumar puntos", "efectos": [{"ind": "aprobacion", "delta": 2}]}]),
        "texto que el juego cortaría": lambda x, _p: x["eventos"][dec].update(lo_que_paso="x " * 200),
        "fecha fuera del gobierno": lambda x, _p: x["eventos"][dec].update(fecha="1950-01-01"),
        "gobierno desconocido": lambda x, _p: x["eventos"][dec].update(gobierno="gob_no_existe"),
        "decisión con una sola opción": lambda x, _p: x["eventos"][dec].update(opciones=x["eventos"][dec]["opciones"][:1]),
        "paquete sin regenerar": lambda _x, p: next(e for q in p for g in q["gobiernos"] for e in g["eventos"] if e["id"] == c["eventos"][dec]["id"]).update(titulo="Viejo"),
        "hecho sensible del dataset con opciones": lambda _x, p: next(e for q in p for g in q["gobiernos"] for e in g["eventos"] if e.get("sensible")).update(
            opciones=[{"texto": "Ordenar", "efectos": []}]),
        "matanza como decisión": lambda _x, p: next(e for q in p for g in q["gobiernos"] for e in g["eventos"] if e["id"] == c["memoria"][0]).update(
            sensible=False, opciones=[{"texto": "Desalojar por la fuerza", "efectos": [{"ind": "aprobacion", "delta": -8}]}]),
        "matanza de la lista que no es un hecho": lambda x, _p: x["memoria"].append("ev_1900_no_existe"),
        "matanza mejorada sin sensible": lambda x, _p: x["mejoras"][c["memoria"][0]].pop("sensible"),
    }
    err = []
    if errores_contenido(c, paquetes, regex, reglas, corte):
        return err  # el contenido real ya falla: los errores de arriba lo dicen
    for nombre, romper in casos.items():
        x, p = copy.deepcopy(c), copy.deepcopy(paquetes)
        romper(x, p)
        if not errores_contenido(x, p, regex, reglas, corte):
            err.append(f"autoprueba ddhh: la revisión no detecta «{nombre}»")
    return err


if __name__ == "__main__":
    print(json.dumps({"mejoras": len(leer()["mejoras"]), "eventos": len(leer()["eventos"]), "fuentes": len(leer()["fuentes"])}))
