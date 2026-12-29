#!/usr/bin/env python3
"""Elecciones presidenciales de 1932 a 1970 (tools/epocas_elecciones.json; docs/EPOCAS.md › «Modos»). Lo usa tools/importar_epocas.py:
`aplicar` pone `eleccion` en los gobiernos que nombra el archivo (el dataset solo la trae en la transición) y `revisar` lo exige en
--verificar. Con `eleccion.fecha`, sim/epoca_modos.gd ofrece «Enfrentar al presidente real» en ese gobierno; con `eleccion.congreso_pleno`
la hoja de inicio dice que en la historia real decidió el Congreso Pleno; con `eleccion.candidatura`, el rival lleva esa candidatura entre
paréntesis en vez del nombre de su bando (1958: Alessandri, independiente).

Cada fecha y resultado trae sus fuentes: ids de la lista de fuentes de la época o de «fuentes» de este archivo (que se suman al paquete).
Reglas que revisa: fechas ISO completas; la elección antes del inicio del gobierno y el Congreso Pleno entre ambos; fuentes conocidas; el
paquete igual a lo curado. Los nombres se revisan contra las personas no utilizables con el resto del paquete (importar_epocas.verificar).
"""
import copy
import re

import epocas_comun as ec

CONTENIDO = ec.ROOT / "tools" / "epocas_elecciones.json"
FECHA = re.compile(r"^\d{4}-\d{2}-\d{2}$")


def leer() -> dict:
    return ec.leer(CONTENIDO)


def _bloque(x: dict) -> dict:
    out = {"fecha": x["fecha"], "resultado": x["resultado"], "fuentes": list(x["fuentes"])}
    if "candidatura" in x:  # cómo se presentó el ganador, si no fue como militante de su bando (EpocaModos.info › enfrentar.partido_nombre)
        out["candidatura"] = x["candidatura"]
    if isinstance(x.get("congreso_pleno"), dict):
        out["congreso_pleno"] = _bloque(x["congreso_pleno"])
    return out


def esperado(c: dict, gid: str) -> dict:
    return _bloque(c["elecciones"][gid])


def _con_eleccion(g: dict, el: dict) -> None:
    """`eleccion` en su lugar del paquete (después de «economia», antes de «fuentes»), como la pone importar_epocas.gobierno."""
    resto = {k: g.pop(k) for k in list(g.keys()) if k in ("eleccion", "fuentes")}
    g["eleccion"] = el
    g["fuentes"] = resto.get("fuentes", [])


def _ids_fuente(x: dict) -> list:
    return list(x["fuentes"]) + (_ids_fuente(x["congreso_pleno"]) if isinstance(x.get("congreso_pleno"), dict) else [])


def aplicar(paquetes: list, contenido: dict = None) -> list:
    """Une las elecciones curadas a los paquetes ya importados (en el lugar). Devuelve avisos (--verificar falla con ellos)."""
    c = contenido if contenido is not None else leer()
    avisos = []
    nuevas = {f["id"]: f for f in c.get("fuentes", [])}
    por_gob = {g["id"]: (p, g) for p in paquetes for g in p["gobiernos"]}
    for gid in c.get("elecciones", {}):
        if gid not in por_gob:
            avisos.append(f"elecciones: «{gid}» no es un gobierno de los paquetes")
            continue
        p, g = por_gob[gid]
        el = esperado(c, gid)
        _con_eleccion(g, el)
        for fid in _ids_fuente(el):
            if fid in nuevas and fid not in {f["id"] for f in p["fuentes"]}:
                p["fuentes"].append(copy.deepcopy(nuevas[fid]))
            if fid not in g["fuentes"]:
                g["fuentes"].append(fid)
    return avisos


def revisar(paquetes: list = None, contenido: dict = None) -> list:
    """Errores de las elecciones curadas en los paquetes generados (lo que corre --verificar; sin `paquetes`, los de data/epocas/)."""
    c = contenido if contenido is not None else leer()
    if paquetes is None:
        paquetes = [ec.leer(f) for f in sorted(ec.SALIDA.glob("*.json")) if "gobiernos" in ec.leer(f)]
    err = []
    por_gob = {g["id"]: (p, g) for p in paquetes for g in p["gobiernos"]}
    for gid, x in c.get("elecciones", {}).items():
        if gid not in por_gob:
            err.append(f"tools/epocas_elecciones.json: «{gid}» no es un gobierno de los paquetes")
            continue
        p, g = por_gob[gid]
        el = esperado(c, gid)
        if g.get("eleccion") != el:
            err.append(f"{gid}: la elección del paquete no coincide con tools/epocas_elecciones.json (vuelve a importar)")
        fuentes = {f["id"] for f in p["fuentes"]}
        for fid in _ids_fuente(el):
            if fid not in fuentes or fid not in g.get("fuentes", []):
                err.append(f"{gid}: fuente «{fid}» de la elección que no está en la época o en el gobierno")
        cp = el.get("congreso_pleno") or {}
        fechas = [el["fecha"]] + ([cp["fecha"]] if cp else [])
        if "candidatura" in el and not (isinstance(el["candidatura"], str) and el["candidatura"].strip()):
            err.append(f"{gid}: «candidatura» debe ser un texto")
        if not all(FECHA.match(f) for f in fechas) or not el["resultado"] or (cp and not cp["resultado"]):
            err.append(f"{gid}: elección sin fecha completa o sin resultado")
        elif not (fechas == sorted(fechas) and fechas[-1] < g["desde"]):
            err.append(f"{gid}: la elección (y el Congreso Pleno) debe ir antes del inicio del gobierno ({g['desde']})")
    return err
