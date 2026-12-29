#!/usr/bin/env python3
"""Mapa de los 28 logros para rejugar del juego a logros de Steam (docs/STEAM.md).

Lee el catálogo de data/leyes.json › logros_carrera, los textos en español de data/desenlaces.json › logros y los
textos en inglés de data/i18n/en/desenlaces.json, llena las cifras de cada requisito ({fiscal_min} -> 70) y escribe:

  tools/steam/logros_steam.json   lista para cargar a mano o por script en Steamworks (App Admin › Stats & Achievements)
  tools/steam/logros_steam.csv    lo mismo en una tabla (una fila por logro)

El nombre de API es ACH_ + el id en mayúsculas: el mismo que usa el juego (game/componentes/logros_steam.gd), así que no
hay que mantener dos listas. Los logros «secretos» del juego van como ocultos (hidden) en Steam.

Uso:
  python3 tools/steam/generar_logros_steam.py              # escribe los dos archivos
  python3 tools/steam/generar_logros_steam.py --verificar  # sale con 1 si los archivos no coinciden con los datos
"""
import csv
import io
import json
import pathlib
import re
import sys

RAIZ = pathlib.Path(__file__).resolve().parents[2]
DESTINO = RAIZ / "tools" / "steam"
PREFIJO = "ACH_"
API_VALIDA = re.compile(r"^[A-Z0-9_]{1,128}$")


def api(id_logro: str) -> str:
    return PREFIJO + id_logro.upper()


def cifra(v, idioma: str) -> str:
    """Como RelatoDesenlace.cifra: entero con miles si no hay decimales; en español «9.000» y «0,5», en inglés «9,000» y «0.5»."""
    if isinstance(v, bool) or not isinstance(v, (int, float)):
        return str(v)
    x = float(v) + 0.0 if round(float(v), 1) != 0 else 0.0  # sin «-0», como el juego
    t = f"{x:,.1f}"  # miles también con decimal, como RelatoDesenlace.cifra («1.234,5» / «1,234.5»)
    if t.endswith(".0"):
        t = t[:-2]
    return t.translate(str.maketrans(",.", ".,")) if idioma == "es" else t


def llenar(texto: str, requisitos: dict, idioma: str) -> str:
    return re.sub(r"\{(\w+)\}", lambda m: cifra(requisitos[m.group(1)], idioma) if m.group(1) in requisitos else m.group(0), texto)


def construir() -> list[dict]:
    leyes = json.loads((RAIZ / "data" / "leyes.json").read_text(encoding="utf-8"))
    es = json.loads((RAIZ / "data" / "desenlaces.json").read_text(encoding="utf-8"))["logros"]
    en = json.loads((RAIZ / "data" / "i18n" / "en" / "desenlaces.json").read_text(encoding="utf-8"))["textos"]
    res = []
    for i, l in enumerate(leyes["logros_carrera"]["catalogo"]):
        lid = l["id"]
        req = l["requisitos"]
        res.append({
            "orden": i + 1,
            "id_juego": lid,
            "api_name": api(lid),
            "oculto": bool(l.get("secreto", False)),
            "es": {"nombre": es[lid]["nombre"], "descripcion": llenar(es[lid]["texto"], req, "es")},
            "en": {"nombre": en[f"logros.{lid}.nombre"], "descripcion": llenar(en[f"logros.{lid}.texto"], req, "en")},
        })
    return res


def problemas(logros: list[dict]) -> list[str]:
    p = []
    vistos = set()
    for lg in logros:
        if not API_VALIDA.match(lg["api_name"]):
            p.append(f"{lg['api_name']}: nombre de API no válido")
        if lg["api_name"] in vistos:
            p.append(f"{lg['api_name']}: repetido")
        vistos.add(lg["api_name"])
        for idi in ("es", "en"):
            for campo in ("nombre", "descripcion"):
                t = lg[idi][campo]
                if not t or "{" in t:
                    p.append(f"{lg['api_name']} {idi}.{campo}: vacío o con una marca sin llenar")
    return p


def a_json(logros: list[dict]) -> str:
    doc = {
        "nota": "Generado por tools/steam/generar_logros_steam.py desde data/. Cargar en Steamworks › App Admin › Stats & Achievements: "
                "un logro por fila con su API Name, Display Name y Description (español e inglés en la pestaña de idiomas), "
                "Hidden según «oculto» y los íconos de la carpeta iconos/ que genera tools/steam/generar_imagenes_steam.py. No editar a mano.",
        "prefijo_api": PREFIJO,
        "total": len(logros),
        "logros": logros,
    }
    return json.dumps(doc, ensure_ascii=False, indent=2) + "\n"


def a_csv(logros: list[dict]) -> str:
    s = io.StringIO()
    w = csv.writer(s, lineterminator="\n")
    w.writerow(["orden", "api_name", "id_juego", "oculto", "nombre_es", "descripcion_es", "nombre_en", "descripcion_en",
                "icono_logrado", "icono_no_logrado"])
    for lg in logros:
        w.writerow([lg["orden"], lg["api_name"], lg["id_juego"], 1 if lg["oculto"] else 0, lg["es"]["nombre"], lg["es"]["descripcion"],
                    lg["en"]["nombre"], lg["en"]["descripcion"], f"iconos/{lg['api_name']}.jpg", f"iconos/{lg['api_name']}_gris.jpg"])
    return s.getvalue()


def main() -> int:
    logros = construir()
    p = problemas(logros)
    if p:
        print("\n".join(p))
        return 1
    salidas = {DESTINO / "logros_steam.json": a_json(logros), DESTINO / "logros_steam.csv": a_csv(logros)}
    if "--verificar" in sys.argv:
        malos = [r.name for r, t in salidas.items() if not r.exists() or r.read_text(encoding="utf-8") != t]
        if malos:
            print("Desactualizados (corre tools/steam/generar_logros_steam.py): " + ", ".join(malos))
            return 1
        print(f"OK: {len(logros)} logros de Steam al día")
        return 0
    for r, t in salidas.items():
        r.write_text(t, encoding="utf-8")
    print(f"{len(logros)} logros -> " + ", ".join(str(r.relative_to(RAIZ)) for r in salidas))
    return 0


if __name__ == "__main__":
    sys.exit(main())
