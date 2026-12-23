"""Legitimidad de los regímenes sin elecciones (R1-dictadura, 22-dic-2026; docs/EPOCAS.md › Legitimidad): lee la fuente curada
tools/epocas_legitimidad.json, la revisa y arma la copia que tools/importar_epocas.py pone en data/epocas/indice.json ›
escenario.legitimidad (con cada fuente ya escrita como «institución: título»). Epoca.a_escenario la usa por regimen.tipo del paquete
(sim/epoca_legitimidad.gd) y el escenario lleva el campo «legitimidad» (sim/escenario_legitimidad.gd, tools/validar_escenarios_legitimidad.py).
Regla del dueño: la represión no da ni quita puntos; cada presión es un hecho político documentado con fecha y fuente."""
import json
import math
from datetime import date
from pathlib import Path

ARCHIVO = Path(__file__).resolve().parent / "epocas_legitimidad.json"
CLAVES = {"rotulo", "deriva_semanal", "texto_deriva", "fuente_deriva", "epilogo", "presiones"}
CLAVES_PRESION = {"id", "desde", "hasta", "semanal", "texto", "fuente"}
ROTULOS = {"legitimidad"}  # EscenarioLegitimidad.ROTULOS


def leer() -> dict:
    return json.loads(ARCHIVO.read_text(encoding="utf-8"))


def _fecha(f) -> bool:
    try:
        return isinstance(f, str) and len(f) == 10 and date.fromisoformat(f).isoformat() == f
    except ValueError:
        return False


def _num(v) -> bool:
    return isinstance(v, (int, float)) and not isinstance(v, bool) and math.isfinite(v) and v >= 0


def _fuente(fuentes: dict, fid: str) -> str:
    f = fuentes[fid]
    return f"{f['institucion']}: {f['titulo']}"


def revisar(d: dict) -> list:
    """Errores de la fuente curada: claves, fechas que existen, desde ≤ hasta, cifras ≥ 0, ids únicos, textos y fuentes con url."""
    err = []
    fuentes = d.get("fuentes", {})
    for fid, f in fuentes.items():
        if not all(isinstance(f.get(k), str) and f.get(k) for k in ("institucion", "titulo", "url", "consultado")) or not f["url"].startswith("https://"):
            err.append(f"fuente «{fid}»: lleva institucion, titulo, url https y consultado")
    for tipo, c in d.get("por_regimen", {}).items():
        quien = f"por_regimen.{tipo}"
        err += [f"{quien}: campo desconocido «{k}»" for k in c if k not in CLAVES]
        if c.get("rotulo") not in ROTULOS:
            err.append(f"{quien}: rotulo debe ser uno de {sorted(ROTULOS)}")
        if not _num(c.get("deriva_semanal")):
            err.append(f"{quien}: deriva_semanal debe ser un número mayor o igual a 0")
        for k in ("texto_deriva", "epilogo"):
            if not isinstance(c.get(k), str) or not c[k].strip():
                err.append(f"{quien}: falta {k}")
        if c.get("fuente_deriva") not in fuentes:
            err.append(f"{quien}: fuente_deriva desconocida")
        ids = set()
        for p in c.get("presiones", []):
            q = f"{quien}.presiones.{p.get('id')}"
            err += [f"{q}: campo desconocido «{k}»" for k in p if k not in CLAVES_PRESION]
            if not isinstance(p.get("id"), str) or not p["id"] or p["id"] in ids:
                err.append(f"{q}: id vacío o repetido")
            ids.add(p.get("id"))
            if not _fecha(p.get("desde")) or not _fecha(p.get("hasta")) or p["desde"] > p["hasta"]:
                err.append(f"{q}: desde y hasta van como AAAA-MM-DD y desde no es posterior a hasta")
            if not _num(p.get("semanal")):
                err.append(f"{q}: semanal debe ser un número mayor o igual a 0")
            if not isinstance(p.get("texto"), str) or not p["texto"].strip():
                err.append(f"{q}: falta texto")
            if p.get("fuente") not in fuentes:
                err.append(f"{q}: fuente desconocida «{p.get('fuente')}»")
    return err


def copia_indice() -> dict:
    """Lo que va en indice.json › escenario.legitimidad: por régimen, con las fuentes escritas como texto."""
    d = leer()
    fuentes = d["fuentes"]
    por = {}
    for tipo, c in d["por_regimen"].items():
        por[tipo] = {"rotulo": c["rotulo"], "deriva_semanal": c["deriva_semanal"], "texto_deriva": c["texto_deriva"],
                     "fuente_deriva": _fuente(fuentes, c["fuente_deriva"]), "epilogo": c["epilogo"],
                     "presiones": [dict(p, fuente=_fuente(fuentes, p["fuente"])) for p in c["presiones"]]}
    return {"nota": "Copia de tools/epocas_legitimidad.json (ver su nota): legitimidad en vez de aprobación por tipo de régimen "
                    "(sim/epoca_legitimidad.gd). Generado por tools/importar_epocas.py.", "por_regimen": por}


def errores_indice(leg: dict) -> list:
    """Errores de indice.json › escenario.legitimidad: la fuente curada revisada y la copia al día."""
    err = [f"tools/epocas_legitimidad.json: {x}" for x in revisar(leer())]
    if not err and leg != copia_indice():
        err.append("indice.json: escenario.legitimidad no coincide con tools/epocas_legitimidad.json (vuelve a importar)")
    return err
