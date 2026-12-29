"""Senadores designados y vitalicios de la Constitución de 1980 (1990-2006; docs/EPOCAS.md › Senadores designados): revisa
tools/epocas_cascara.json › congreso.institucionales y arma su copia para data/epocas/indice.json › escenario.cascara.institucionales
(la lee sim/epoca_designados.gd). Lo importa tools/epocas_cascara.py; no se corre solo.
Reglas: tramos con fechas AAAA-MM-DD (desde < hasta), tipo «designados» o «vitalicios», senadores enteros y fuente conocida (los designados
con su origen, que suma lo mismo); por gobierno, bloques conocidos que se sacan de bandos que existen y tienen esos escaños, y que suman
los senadores no electos del primer día del gobierno (en_fecha)."""
import json
from datetime import date
from pathlib import Path

EPOCAS = Path(__file__).resolve().parent.parent / "data" / "epocas"
TIPOS = ("designados", "vitalicios")
POSICIONES = ("gobierno", "oposicion", "dividido")  # las de tools/epocas_comun.py
MAX_BLOQUE = 40  # data/escenarios/reglas.json › max_nombre: el bloque de un partido del escenario


def _fecha(f) -> bool:
    try:
        return isinstance(f, str) and len(f) == 10 and date.fromisoformat(f).isoformat() == f
    except ValueError:
        return False


def _entero(v) -> bool:
    return isinstance(v, int) and not isinstance(v, bool)


def en_fecha(inst: dict, fecha: str) -> dict:
    """{designados, vitalicios, total} en ejercicio el día `fecha` (desde ≤ fecha < hasta); EpocaDesignados.en_fecha."""
    out = {t: sum(int(x["senadores"]) for x in inst.get("tramos", []) if x["tipo"] == t and x["desde"] <= fecha < x["hasta"]) for t in TIPOS}
    out["total"] = out["designados"] + out["vitalicios"]
    return out


def _gobiernos() -> dict:
    out = {}
    for f in sorted(EPOCAS.glob("*.json")):
        d = json.loads(f.read_text(encoding="utf-8"))
        for g in d.get("gobiernos", []) if isinstance(d, dict) else []:
            out[g["id"]] = g
    return out


def revisar(inst: dict, fuentes: dict) -> list:
    """Errores de congreso.institucionales."""
    err = []
    for t in inst.get("tramos", []):
        q = f"congreso.institucionales.tramos.{t.get('id')}"
        if t.get("tipo") not in TIPOS or not _fecha(t.get("desde")) or not _fecha(t.get("hasta")) or t["desde"] >= t["hasta"] \
                or not _entero(t.get("senadores")) or t["senadores"] < 1 or t.get("fuente") not in fuentes:
            err.append(f"{q}: tipo {TIPOS}, desde < hasta (AAAA-MM-DD), senadores desde 1 y fuente conocida")
        elif t["tipo"] == "designados" and (not isinstance(t.get("origen"), dict) or sum(t["origen"].values()) != t["senadores"]):
            err.append(f"{q}: los designados llevan su «origen», que suma los senadores")
    bloques = inst.get("bloques", {})
    if any(not isinstance(b.get("nombre"), str) or not b["nombre"] or not isinstance(b.get("sigla"), str) or not b["sigla"] for b in bloques.values()):
        err.append("congreso.institucionales.bloques: nombre y sigla")
    aprox = inst.get("bloque_aproximado", {})
    if not isinstance(aprox, dict) or set(aprox) != set(POSICIONES) or any(not isinstance(v, str) or not v or len(v) > MAX_BLOQUE for v in aprox.values()):
        err.append(f"congreso.institucionales.bloque_aproximado: un texto de 1 a {MAX_BLOQUE} caracteres por posición {POSICIONES}")
    gobs = _gobiernos()
    for gid, lista in inst.get("gobiernos", {}).items():
        q = f"congreso.institucionales.gobiernos.{gid}"
        if gid not in gobs:
            err.append(f"{q}: no es un gobierno de data/epocas")
            continue
        bandos = {b["id"]: b for b in gobs[gid].get("bandos", [])}
        n = 0
        for x in lista:
            if x.get("bloque") not in bloques or x.get("fuente") not in fuentes or not isinstance(x.get("de"), dict) or not x["de"] \
                    or not isinstance(x.get("aproximado", False), bool):
                err.append(f"{q}: bloque conocido, fuente conocida, «de» con los bandos de donde salen y «aproximado» verdadero o falso")
                continue
            for bid, k in x["de"].items():
                if bid not in bandos or not _entero(k) or k < 1 or k > int(bandos[bid].get("escanos_senado") or 0):
                    err.append(f"{q}: «{bid}» debe ser un bando del gobierno con al menos {k} senadores")
                n += k if _entero(k) else 0
        if n != en_fecha(inst, gobs[gid]["desde"])["total"]:
            err.append(f"{q}: suman {n} y el {gobs[gid]['desde']} había {en_fecha(inst, gobs[gid]['desde'])['total']} senadores no electos")
    sin = [g for g, x in gobs.items() if en_fecha(inst, x["desde"])["total"] > 0 and g not in inst.get("gobiernos", {})]
    if sin:
        err.append(f"congreso.institucionales.gobiernos: faltan {sin}, que empiezan con senadores no electos")
    return err


def copia(inst: dict) -> dict:
    """Lo que va en indice.json › escenario.cascara.institucionales: tramos, bloques y gobiernos sin notas ni fuentes. La marca
    «aproximado» de un bloque pasa (revisión del 29-dic-2026): el juego la muestra en el bloque del partido (bloque_aproximado)."""
    return {"tramos": [{k: t[k] for k in ("tipo", "desde", "hasta", "senadores")} for t in inst["tramos"]], "bloques": inst["bloques"],
            "bloque_aproximado": inst["bloque_aproximado"],
            "gobiernos": {g: [dict({"bloque": x["bloque"], "de": x["de"]}, **({"aproximado": True} if x.get("aproximado") else {})) for x in lista]
                          for g, lista in inst["gobiernos"].items()}}
