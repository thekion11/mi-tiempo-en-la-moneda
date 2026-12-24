"""§C5-5: cifras reales de los indicadores (data/indicadores_reales.json). La llama validate_data.py."""
import json
import re

CABECERA = {"aprobacion", "capital", "cohesion", "fiscal"}


def validar(leyes: dict, ids_fuentes: set, carpeta) -> None:
    """Cada indicador que ve el jugador tiene su cifra real, con una fuente que existe; ValueError si falta algo."""
    x = json.loads((carpeta / "indicadores_reales.json").read_text(encoding="utf-8"))
    ind = x["indicadores"]
    piden = CABECERA | {i["id"] for i in leyes["economia"]["indicadores"]} | set(x["otros"])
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
