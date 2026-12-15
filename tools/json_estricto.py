"""Carga JSON sin aceptar claves repetidas en un objeto: json.load se queda con la última en silencio (14-dic-2026 se perdió así una
copia de personajes_profundidad en data/leyes.json)."""
import json


def sin_claves_repetidas(pares):
    claves = [k for k, _ in pares]
    repetidas = sorted({k for k in claves if claves.count(k) > 1})
    if repetidas:
        raise ValueError(f"clave repetida en un objeto JSON: {', '.join(repetidas)}")
    return dict(pares)


def cargar(ruta):
    return json.loads(ruta.read_text(encoding="utf-8"), object_pairs_hook=sin_claves_repetidas)
