#!/usr/bin/env python3
"""Textos de data/ que ve el jugador (cartas, eventos, opciones, ministros, metas, asesores, partidos): sin emojis (CLAUDE.md §5), sin espacios dobles ni puntos suspensivos
de tres puntos, con tildes en las palabras más comunes y con una longitud que cabe en la ficha de 390 px (límites por tipo de texto).
Uso: python3 tools/validar_textos.py [--listar]    (sale con error si hay problemas; el CI lo ejecuta)
"""
import json
import re
import sys
from pathlib import Path

DATA = Path(__file__).resolve().parents[1] / "data"
EMOJI = re.compile("[\U0001F300-\U0001FAFF☀-➿\U0001F000-\U0001F2FF️‍]")
# límites en caracteres: la ficha de 390 px muestra ~34 caracteres por línea a 12 pt; las descripciones largas se parten en líneas
LIMITES = {"titulo": 60, "descripcion": 260, "texto": 80, "rasgo": 80, "alias": 40, "nombre": 70, "descripcion_larga": 600, "dato_real": 170}
# formas sin tilde que casi siempre son errores en textos de este juego (palabra completa, en minúsculas)
SIN_TILDE = {"accion": "acción", "politica": "política", "economia": "economía", "region": "región", "educacion": "educación", "eleccion": "elección", "camara": "cámara",
             "pais": "país", "gobierno ": None, "proyecto de ley ": None, "aprobacion": "aprobación", "reforma tributaria ": None, "seguridad ": None, "salud ": None,
             "decision": "decisión", "votacion": "votación", "comision": "comisión", "inversion": "inversión", "constitucion": "constitución", "coalicion": "coalición",
             "informacion": "información", "situacion": "situación", "tambien": "también", "mas": None, "ademas": "además", "unico": "único", 
             "ultimo": "último", "ultima": "última", "dia": None, "dias": "días", "anio": "año", "años": None, "habitos": "hábitos", "energia": "energía", "tecnologia": "tecnología"}
# apellidos de políticos reales: no pueden aparecer en textos que ve el jugador (CLAUDE.md §2: alias satíricos); «Los Lagos» y los nombres oficiales de obras no cuentan
REALES = re.compile(r"\b(Kast|Boric|Matthei|Kaiser|Parisi|Bachelet|Piñera|Jadue|Sichel|Tohá|Mayne-Nicholls|Enríquez-Ominami|Artés|Pinochet|Aylwin)\b")
# insultos y etiquetas de bando: la sátira es del juego (alias), no un lenguaje que tome partido por o contra un sector (CLAUDE.md §2)
SESGO = re.compile(r"\b(corrupt[oa]s?|ladr[oó]n(es)?|fascistas?|comunistas?|facha[s]?|zurd[oa]s?|terroristas?|golpistas?|traidor(es)?|mentiros[oa]s?|inept[oa]s?)\b", re.I)
PALABRAS = {k: v for k, v in SIN_TILDE.items() if v}
CAMPOS = ("titulo", "descripcion", "texto", "rasgo", "alias", "nombre", "descripcion_larga", "dato_real")


def textos(obj, ruta=""):
    if isinstance(obj, dict):
        for k, v in obj.items():
            if isinstance(v, str) and k in CAMPOS:
                yield f"{ruta}/{k}", k, v
            elif isinstance(v, (dict, list)):
                yield from textos(v, f"{ruta}/{k}")
    elif isinstance(obj, list):
        for i, v in enumerate(obj):
            yield from textos(v, f"{ruta}[{i}]")


def revisar(nombre: str, datos) -> list:
    errores = []
    for i, d in enumerate(datos if isinstance(datos, list) else [datos]):
        ident = d.get("id", i) if isinstance(d, dict) else i
        for ruta, campo, t in textos(d):
            ctx = f"{nombre} {ident}{ruta}"
            if EMOJI.search(t):
                errores.append(f"{ctx}: contiene un emoji")
            if "  " in t or t != t.strip():
                errores.append(f"{ctx}: espacios dobles o sobrantes")
            if "..." in t:
                errores.append(f"{ctx}: usa «...» en vez de «…»")
            if REALES.search(t):
                errores.append(f"{ctx}: nombra a un político real ({REALES.search(t).group(0)}); usar alias satírico")
            if SESGO.search(t):
                errores.append(f"{ctx}: lenguaje de bando o insulto ({SESGO.search(t).group(0)}); usar un texto neutro")
            lim = LIMITES.get(campo, 260)
            if len(t) > lim:
                errores.append(f"{ctx}: {len(t)} caracteres (máx {lim})")
            for pal in re.findall(r"[a-záéíóúñü]+", t.lower()):
                if pal in PALABRAS:
                    errores.append(f"{ctx}: «{pal}» sin tilde (¿{PALABRAS[pal]}?)")
    return errores


# Claves de los bancos de líneas que no son frases de un personaje: notas para quien edita y prefijos de ids
# (voces_escritas.json › generador › muletillas_quien: «coalicion:», «partido:»).
NO_SON_FRASES = {"nota", "muletillas_nota", "muletillas_quien"}


def revisar_lineas(obj, ruta="lineas_personajes.json") -> list:
    """Bancos de líneas de los personajes: cada frase (cualquier texto del archivo salvo la nota) con las mismas reglas que los demás textos."""
    if isinstance(obj, dict):
        return [e for k, v in obj.items() if k not in NO_SON_FRASES for e in revisar_lineas(v, f"{ruta}/{k}")]
    if isinstance(obj, list):
        return [e for i, v in enumerate(obj) for e in revisar_lineas(v, f"{ruta}[{i}]")]
    return revisar("lineas", {"id": ruta, "descripcion": obj}) if isinstance(obj, str) else []


def sin_marcas(obj):
    """Copia sin las marcas {campo} que el juego llena (data/desenlaces.json): sus nombres no son palabras del texto."""
    if isinstance(obj, dict):
        return {k: sin_marcas(v) for k, v in obj.items()}
    if isinstance(obj, list):
        return [sin_marcas(v) for v in obj]
    return re.sub(r"\{[a-z_]+\}", "0", obj) if isinstance(obj, str) else obj


def main() -> int:
    errores = []
    for arch in ("cartas.json", "cartas_curadas.json", "eventos.json", "juego_eventos_reales.json", "eventos_crisis.json", "ministros.json", "metas.json", "asesores.json", "coalicion.json"):
        errores += revisar(arch, json.loads((DATA / arch).read_text(encoding="utf-8")))
    errores += revisar_lineas(json.loads((DATA / "lineas_personajes.json").read_text(encoding="utf-8")))
    errores += revisar_lineas(sin_marcas(json.loads((DATA / "desenlaces.json").read_text(encoding="utf-8"))), "desenlaces.json")  # finales y logros para rejugar (14-dic-2026)
    errores += revisar_lineas(json.loads((DATA / "prensa.json").read_text(encoding="utf-8")), "prensa.json")  # titulares y encuestas (14-dic-2026)
    errores += revisar_lineas(sin_marcas(json.loads((DATA / "voces_escritas.json").read_text(encoding="utf-8"))), "voces_escritas.json")  # voz escrita de cada personaje (15-dic-2026)
    razones = (Path(__file__).resolve().parents[1] / "game" / "componentes" / "razones.gd").read_text(encoding="utf-8")
    razones += (Path(__file__).resolve().parents[1] / "game" / "componentes" / "textos_linea.gd").read_text(encoding="utf-8").split("const RAZONES", 1)[1].split("}", 1)[0]  # las de trazar una línea
    for clave, texto in re.findall(r'"([a-z_]+)":\s*"([^"]*)"', razones):
        if len(texto) > 140:
            errores.append(f"razones.gd {clave}: {len(texto)} caracteres (máx 140)")
        if EMOJI.search(texto):
            errores.append(f"razones.gd {clave}: contiene un emoji")
    for e in errores[:40]:
        print("ERROR:", e)
    if len(errores) > 40:
        print(f"... y {len(errores) - 40} más")
    if not errores:
        print("OK: textos de data/ sin emojis, con tildes y de largo razonable")
    return 1 if errores else 0


if __name__ == "__main__":
    sys.exit(main())
