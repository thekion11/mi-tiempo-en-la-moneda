#!/usr/bin/env python3
"""Genera data/juego_eventos_reales.json: eventos del juego a partir de los hitos reales VERIFICADOS (data/eventos_reales.json).
Solo se usan hechos con fuente primaria dentro de las ventanas jugables (campaña desde el 21-sep-2025 y gobierno desde el 11-mar-2026);
los resultados electorales reales y la transición dic-2025/mar-2026 no se juegan (la elección la decide el jugador).
Los hechos son reales; los efectos de juego son ilustrativos (cifras_ilustrativas). Sin nombres de políticos: se usan roles.
§R10: cada hecho con dilema en tools/dilemas_eventos_reales.json pasa a ser una decisión de implementación (título, descripción
y 3 opciones con efectos del juego, en español y en inglés); el inglés se escribe en data/i18n/en/juego_eventos_reales.json."""
import json
from datetime import date
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
INICIO_CAMPANA = date(2025, 9, 21)
FIN_CAMPANA = date(2025, 11, 15)  # la 1ª vuelta real no se juega: la decide el jugador
INICIO_MANDATO = date(2026, 3, 11)
FUENTE = {"legislativo": "fuentes.json#senado_tramitacion", "institucional": "fuentes.json#cpr_texto_bcn_2025_10_07"}
EFECTOS = {"legislativo": [{"ind": "capital", "delta": 1}], "institucional": [{"ind": "cohesion", "delta": 1}]}
IND = {"A": "aprobacion", "K": "capital", "C": "cohesion", "F": "fiscal", "R": "riesgo_ejecucion"}


def efectos(txt: str) -> list:
    """«A+1 F-2» -> [{"ind": "aprobacion", "delta": 1}, {"ind": "fiscal", "delta": -2}]."""
    return [{"ind": IND[t[0]], "delta": int(t[1:])} for t in txt.split()]


def sumar(base: list, extra: list) -> list:
    """Suma efectos por indicador (el orden: primero los de `extra`, luego los de la base que no estaban)."""
    tot: dict = {}
    for ef in extra + base:
        tot[ef["ind"]] = tot.get(ef["ind"], 0) + ef["delta"]
    return [{"ind": k, "delta": v} for k, v in tot.items() if v != 0]


def opciones(dil: dict, en: dict, base: list) -> list:
    """Opciones del juego desde el dilema; llena `en` con «opciones.N.texto» y «opciones.N.diferido.texto». Cada opción suma
    `base` (lo que daba el aviso: la ley publicada es un logro), así que el dilema solo reparte el resto y el balance no cambia."""
    res = []
    for i, o in enumerate(dil["opciones"]):
        op = {"texto": o["es"], "efectos": sumar(base, efectos(o["ef"]))}
        en[f"opciones.{i}.texto"] = o["en"]
        if "dif" in o:
            sem, ef, es_t, en_t = o["dif"]
            op["diferido"] = {"semanas": sem, "efectos": efectos(ef), "texto": es_t}
            en[f"opciones.{i}.diferido.texto"] = en_t
        if "riesgo" in o:
            op["riesgo"] = {"prob": o["riesgo"][0], "efectos": efectos(o["riesgo"][1])}
        res.append(op)
    return res


def corto(texto: str, maximo: int) -> str:
    """Corta en límite de palabra y añade puntos suspensivos (los textos legales largos se repiten en pantalla completa)."""
    if len(texto) <= maximo:
        return texto
    return texto[:maximo].rsplit(" ", 1)[0].rstrip(",;:") + "…"


def main() -> None:
    reales = json.load(open(ROOT / "data" / "eventos_reales.json", encoding="utf-8"))["eventos"]
    dilemas = json.load(open(ROOT / "tools" / "dilemas_eventos_reales.json", encoding="utf-8"))["dilemas"]
    por_id = {e["id"]: e for e in reales}
    unidos = {u for d in dilemas.values() for u in d.get("une", [])}
    res = []
    capa = {}
    for e in sorted(reales, key=lambda x: (x["fecha"], x["id"])):
        d = date.fromisoformat(e["fecha"])
        if not e.get("verificado") or e["categoria"] not in FUENTE or e["id"] in unidos:
            continue
        if INICIO_CAMPANA <= d <= FIN_CAMPANA:
            etapa, dia = "campana", (d - INICIO_CAMPANA).days + 1
        elif d >= INICIO_MANDATO:
            etapa, dia = "gobierno", (d - INICIO_MANDATO).days + 1
        else:
            continue
        texto = " ".join(e["descripcion"].split())
        titulo = texto.split(":")[0] if texto.startswith("Se publica la Ley") else corto(texto, 60)
        ev = {"id": "evt_" + e["id"], "tipo": "programado", "dia_objetivo": dia, "hora_etiqueta": "09:00", "peso_sorteo": 1.0,
              "titulo": titulo, "descripcion": corto(texto, 120), "votacion": None, "efectos_base": EFECTOS[e["categoria"]],
              "etapa": etapa, "fuente": FUENTE[e["categoria"]],
              "meta": {"fecha_real": e["fecha"], "fuentes": list(e["fuentes"]), "categoria": e["categoria"], "texto_completo": texto[:240], "cifras_ilustrativas": True}}
        dil = dilemas.get(e["id"])
        if dil:
            en = {"titulo": dil["titulo"][1], "descripcion": dil["descripcion"][1]}
            ev["titulo"], ev["descripcion"] = dil["titulo"][0], dil["descripcion"][0]
            ev["opciones"] = opciones(dil, en, EFECTOS[e["categoria"]])
            for u in dil.get("une", []):  # la misma ley con otro registro: suma su fuente
                ev["meta"]["fuentes"] += [f for f in por_id[u]["fuentes"] if f not in ev["meta"]["fuentes"]]
            capa[ev["id"]] = en
        res.append(ev)
    json.dump(res, open(ROOT / "data" / "juego_eventos_reales.json", "w", encoding="utf-8"), ensure_ascii=False, indent=1)
    ruta_en = ROOT / "data" / "i18n" / "en" / "juego_eventos_reales.json"
    previa = json.load(open(ruta_en, encoding="utf-8")).get("textos", {}) if ruta_en.exists() else {}
    textos = {r["id"]: capa.get(r["id"], previa.get(r["id"], {})) for r in res}
    json.dump({"archivo": "juego_eventos_reales.json", "lista": "", "clave": "id", "textos": textos}, open(ruta_en, "w", encoding="utf-8"), ensure_ascii=False, indent=1)
    print(len(res), "eventos reales jugables;", sum(1 for r in res if r["etapa"] == "campana"), "en campaña;", len(capa), "con decisión")


if __name__ == "__main__":
    main()
