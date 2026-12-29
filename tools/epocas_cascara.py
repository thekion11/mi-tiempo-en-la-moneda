"""Cáscara de época (R2-epocas_cascara, 23-dic-2026; docs/EPOCAS.md › Cáscara de época): lee la fuente curada tools/epocas_cascara.json,
la revisa contra los datos del juego (ministerios de data/ministros.json, regiones de data/regiones.json, personajes de
data/elenco_ampliado.json, indicadores de data/leyes.json) y arma la copia que tools/importar_epocas.py pone en data/epocas/indice.json ›
escenario.cascara, con cada fuente ya escrita como «institución: título». Epoca.a_escenario la usa (sim/epoca_cascara.gd) para los campos
autocontenidos «cascara», «calendario.fin_mandato» y «finales» del escenario.
  python3 tools/epocas_cascara.py             revisa la fuente curada y su copia en indice.json (CI)
  python3 tools/epocas_cascara.py --resumen   ministerios, regiones fuera y sistemas ocultos para un gobierno de cada año de referencia"""
import json
import sys
from datetime import date
from pathlib import Path

import epocas_designados as edes  # senadores designados y vitalicios 1990-2006 (congreso.institucionales)

RAIZ_REPO = Path(__file__).resolve().parent.parent
ARCHIVO = Path(__file__).resolve().parent / "epocas_cascara.json"
INDICE = RAIZ_REPO / "data" / "epocas" / "indice.json"
SISTEMAS = {"continente", "mundo", "empresas", "ciencia", "comite", "instituciones", "nombramientos", "fees", "redes", "obras_voz"}  # EscenarioCascara.OCULTABLES
CLAVES_FINAL = {"id", "fecha", "fin_constitucional", "si", "titulo", "texto", "evitado", "fuente", "termina", "al_elegir", "al_amanecer"}
OBLIGATORIOS = ("min_interior", "min_hacienda")  # EscenarioCascara.OBLIGATORIOS: los usan la sala de crisis y la ejecución del presupuesto


def leer() -> dict:
    return json.loads(ARCHIVO.read_text(encoding="utf-8"))


def _datos(nombre: str):
    return json.loads((RAIZ_REPO / "data" / f"{nombre}.json").read_text(encoding="utf-8"))


def _fecha(f) -> bool:
    try:
        return isinstance(f, str) and len(f) == 10 and date.fromisoformat(f).isoformat() == f
    except ValueError:
        return False


def _anio(v) -> bool:
    return isinstance(v, int) and not isinstance(v, bool) and 1000 <= v <= 2100


def _tramos_ok(c: dict) -> bool:
    if "tramos" in c:
        t = c["tramos"]
        return isinstance(t, list) and t != [] and all(isinstance(x, list) and len(x) == 2 and _anio(x[0]) and (x[1] is None or (_anio(x[1]) and x[1] >= x[0])) for x in t)
    return _anio(c.get("desde"))


def en_tramo(c: dict, anio: int) -> bool:
    """¿Existe en `anio`? Con «tramos», dentro de alguno ([desde, hasta], hasta null = sigue); si no, desde ≤ año."""
    if "tramos" in c:
        return any(a <= anio and (b is None or anio <= b) for a, b in c["tramos"])
    return int(c["desde"]) <= anio


def revisar(d: dict) -> list:
    """Errores de la fuente curada: fuentes con url, ministerios del juego con nombres en orden y cadena «si_falta» que termina en uno que
    siempre existe, regiones y personajes que existen, años válidos, Congreso y finales con fechas que existen e indicadores del juego."""
    err = []
    fuentes = d.get("fuentes", {})
    for fid, f in fuentes.items():
        if not all(isinstance(f.get(k), str) and f.get(k) for k in ("institucion", "titulo", "url", "consultado")) or not f["url"].startswith("https://"):
            err.append(f"fuente «{fid}»: lleva institucion, titulo, url https y consultado")
    slots = {m["ministerio"] for m in _datos("ministros")}
    mins = d.get("ministerios", {})
    if set(mins) != slots:
        err.append(f"ministerios: deben ser los {len(slots)} del juego (faltan {sorted(slots - set(mins))}, sobran {sorted(set(mins) - slots)})")
    for s in OBLIGATORIOS:
        if s in mins and (not mins[s]["nombres"] or mins[s]["nombres"][0]["desde"] > 1541 or any(not n["cartera"] for n in mins[s]["nombres"])):
            err.append(f"ministerios.{s}: debe existir siempre (desde 1541 y con nombre en cada tramo)")
    for s, c in mins.items():
        ns = c.get("nombres", [])
        if [n.get("desde") for n in ns] != sorted(n.get("desde") for n in ns if _anio(n.get("desde"))) or not ns:
            err.append(f"ministerios.{s}: «nombres» con «desde» en orden creciente")
        for n in ns:
            if not isinstance(n.get("cartera"), str) or not isinstance(n.get("corto"), str) or (n["cartera"] == "") != (n["corto"] == "") or n.get("fuente") not in fuentes:
                err.append(f"ministerios.{s} ({n.get('desde')}): cartera y corto (vacíos juntos = no existe) y fuente conocida")
            if len(n.get("cartera", "")) > 60 or len(n.get("corto", "")) > 20:
                err.append(f"ministerios.{s} ({n.get('desde')}): cartera hasta 60 caracteres y corto hasta 20")
        sf = c.get("si_falta", [])
        if not isinstance(sf, list) or any(x not in slots or x == s for x in sf) or (s not in OBLIGATORIOS and not any(x in OBLIGATORIOS for x in sf)):
            err.append(f"ministerios.{s}: «si_falta» con ministerios del juego y al menos uno de {OBLIGATORIOS}")
    regiones = {r["id"] for r in _datos("regiones")}
    if set(d.get("regiones", {})) != regiones:
        err.append("regiones: deben ser las 16 del juego")
    for rid, c in d.get("regiones", {}).items():
        if not _tramos_ok(c) or not c.get("razon"):
            err.append(f"regiones.{rid}: tramos de años y razón")
    for k, c in d.get("sistemas", {}).items():
        if k not in SISTEMAS or not _tramos_ok(c) or not c.get("razon"):
            err.append(f"sistemas.{k}: clave de {sorted(SISTEMAS)}, año y razón")
    personajes = {p["id"]: p for p in _datos("elenco_ampliado")["personajes"]}
    grupos = {p["grupo"] for p in personajes.values()}
    for pid, c in d.get("elenco", {}).items():
        if pid not in personajes or not _tramos_ok(c) or not c.get("razon"):
            err.append(f"elenco.{pid}: personaje del elenco, año y razón")
    for g, c in d.get("elenco_grupos", {}).items():
        if g not in grupos or not _tramos_ok(c):
            err.append(f"elenco_grupos.{g}: grupo del elenco y año")
    sin_fecha = [p for p, x in personajes.items() if p not in d.get("elenco", {}) and x["grupo"] not in d.get("elenco_grupos", {})]
    if sin_fecha:
        err.append(f"elenco: personajes sin año: {sin_fecha}")
    if any(g not in grupos for g in d.get("elenco_sin_congreso", [])):
        err.append("elenco_sin_congreso: grupos del elenco")
    if not isinstance(d.get("duracion", {}).get("min_semanas"), int) or d["duracion"]["min_semanas"] < 1:
        err.append("duracion.min_semanas: entero desde 1")
    for gid, c in d.get("congreso", {}).get("gobiernos", {}).items():
        if not all(isinstance(c.get(k), int) and c[k] >= 1 for k in ("senadores", "diputados")) or c.get("fuente") not in fuentes:
            err.append(f"congreso.{gid}: senadores y diputados enteros y fuente conocida")
    err += edes.revisar(d.get("congreso", {}).get("institucionales", {}), fuentes)
    indicadores = set(_datos("leyes")["indicadores_iniciales"])
    for gid, fs in d.get("finales", {}).items():
        for f in fs:
            q = f"finales.{gid}.{f.get('id')}"
            err += [f"{q}: campo desconocido «{k}»" for k in f if k not in CLAVES_FINAL]
            if not _fecha(f.get("fecha")) or ("fin_constitucional" in f and (not _fecha(f["fin_constitucional"]) or f["fin_constitucional"] < f["fecha"])):
                err.append(f"{q}: fecha (y fin_constitucional, no anterior) como AAAA-MM-DD")
            if not isinstance(f.get("si"), list) or (not f["si"] and "al_elegir" not in f) \
                    or any(s.get("ind") not in indicadores or not isinstance(s.get("bajo"), (int, float)) or not 0 < s["bajo"] < 100 for s in f["si"]):
                err.append(f"{q}: «si» con indicadores del juego y «bajo» entre 0 y 100 (vacío solo con «al_elegir»)")
            ae = f.get("al_elegir", [])
            if "al_elegir" in f and (not isinstance(ae, list) or not ae or any(not isinstance(x, dict) or set(x) != {"evento", "opcion"} or not isinstance(x["evento"], str)
                                                                               or not x["evento"].startswith("esc_") or not isinstance(x["opcion"], int) or isinstance(x["opcion"], bool)
                                                                               or x["opcion"] < 0 for x in ae)):
                err.append(f"{q}: «al_elegir» es una lista de {{evento: \"esc_…\", opcion: n}} (repaso 2, D-G2: elegir renunciar termina el gobierno)")
            err += [f"{q}: «{k}» es true o false" for k in ("termina", "al_amanecer") if k in f and not isinstance(f[k], bool)]
            if any(not isinstance(f.get(k), str) or not f[k].strip() for k in ("titulo", "texto", "evitado")) or f.get("fuente") not in fuentes:
                err.append(f"{q}: titulo, texto, evitado y fuente conocida")
    return err


def _fuente(fuentes: dict, fid: str) -> str:
    f = fuentes[fid]
    return f"{f['institucion']}: {f['titulo']}"


def copia_indice() -> dict:
    """Lo que va en indice.json › escenario.cascara: la fuente curada sin notas ni razones, con las fuentes escritas como texto."""
    d = leer()
    fu = d["fuentes"]
    mins = {s: {"si_falta": c["si_falta"], "nombres": [{"desde": n["desde"], "cartera": n["cartera"], "corto": n["corto"]} for n in c["nombres"]]}
            for s, c in d["ministerios"].items()}
    anios = lambda c: {"tramos": c["tramos"]} if "tramos" in c else {"desde": c["desde"]}  # noqa: E731
    finales = {g: [dict({k: v for k, v in f.items() if k != "fuente"}, fuente=_fuente(fu, f["fuente"])) for f in fs] for g, fs in d["finales"].items()}
    congreso = {g: {"senadores": c["senadores"], "diputados": c["diputados"]} for g, c in d["congreso"]["gobiernos"].items()}
    return {"nota": "Copia de tools/epocas_cascara.json (ver su nota): ministerios, territorio, sistemas, elenco, duración, Congreso y finales "
                    "históricos por época (sim/epoca_cascara.gd). Generado por tools/importar_epocas.py.",
            "ministerios": mins, "regiones": {r: anios(c) for r, c in d["regiones"].items()}, "sistemas": {k: anios(c) for k, c in d["sistemas"].items()},
            "elenco": {p: anios(c) for p, c in d["elenco"].items()}, "elenco_grupos": {g: anios(c) for g, c in d["elenco_grupos"].items()},
            "elenco_sin_congreso": d["elenco_sin_congreso"], "min_semanas": d["duracion"]["min_semanas"], "congreso": congreso, "finales": finales,
            "institucionales": edes.copia(d["congreso"]["institucionales"])}


def errores_indice(c: dict) -> list:
    """Errores de indice.json › escenario.cascara: la fuente curada revisada y la copia al día."""
    err = [f"tools/epocas_cascara.json: {x}" for x in revisar(leer())]
    if not err and c != copia_indice():
        err.append("indice.json: escenario.cascara no coincide con tools/epocas_cascara.json (vuelve a importar)")
    return err


def resumen() -> None:
    d = leer()
    for anio in (1541, 1810, 1831, 1861, 1891, 1924, 1938, 1958, 1970, 1973, 1990, 2010, 2026):
        existe = []
        for s, c in d["ministerios"].items():
            ns = [n for n in c["nombres"] if n["desde"] <= anio]
            if ns and ns[-1]["cartera"]:
                existe.append(ns[-1]["corto"])
        fuera = [r for r, c in d["regiones"].items() if not en_tramo(c, anio)]
        ocultos = [k for k, c in d["sistemas"].items() if not en_tramo(c, anio)]
        print(f"{anio}: {len(existe)} ministerios ({', '.join(existe)}); regiones fuera: {fuera}; ocultos: {ocultos}")


def main() -> int:
    if "--resumen" in sys.argv:
        resumen()
        return 0
    err = revisar(leer())
    if INDICE.exists():
        err += errores_indice(json.loads(INDICE.read_text(encoding="utf-8")).get("escenario", {}).get("cascara", {}))
    for e in err:
        print("[ERROR]", e)
    print("cascara de época:", "OK" if not err else f"{len(err)} errores")
    return 1 if err else 0


if __name__ == "__main__":
    sys.exit(main())
