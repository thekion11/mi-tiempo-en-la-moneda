#!/usr/bin/env python3
"""Revisión de la sátira (ronda 9, Fondo Audiovisual, punto 8).

Busca en lo que viaja con el juego (data/*.json que exporta export_presets.cfg, data/i18n/en/*.json, los literales de
game/**/*.gd y las traducciones de game/i18n/en.po) tres cosas:

1. Nombres de personas reales de la política chilena (presidentes, ministros, parlamentarios, candidatos recientes) sin
   parodiar. Los apellidos que también son palabras o apellidos muy comunes (Lagos, Frei, Jara, Ríos, Montes…) solo cuentan
   con su nombre de pila delante. Los topónimos oficiales («Avenida Salvador Allende», «Villa Frei», «Estadio Bicentenario
   Salvador Allende»…) se informan aparte como topónimos: son nombres de lugares de la fuente, no personas.
2. Dichos entre comillas o delitos y escándalos junto al alias de un ministro que guiña a una persona real
   (data/ministros.json › alias). Se informan para revisión a mano.
3. Equilibrio entre sectores: cuántos guiños (alias de ministros), cuántas pullas (rasgo con un defecto) y cuántas burlas
   (palabras de mofa en los campos de sabor, frases, muletillas, titulares y redes) recibe cada sector (izquierda, centro,
   derecha). El sector sale del eje económico del partido ficticio del ministro (data/coalicion.json).
Además cruza los nombres de los personajes ficticios con los parlamentarios reales de data/bcn/proyectos_ley.json.

Uso:
  python3 tools/revisar_satira.py              # informe completo
  python3 tools/revisar_satira.py --verificar  # sale con 1 si aparece un nombre real que no sea topónimo, o una cita o un
                                               # delito pegado al alias de un ministro que no esté en la lista revisada
Resultados de la revisión a mano: docs/REVISION_SATIRA.md.
"""
import json
import pathlib
import re
import sys

RAIZ = pathlib.Path(__file__).resolve().parent.parent

# Nombre completo -> (cargo de referencia, sector). Lista de trabajo, no exhaustiva: presidentes desde 1990 y algunos
# históricos, candidatos presidenciales 2017-2025 y figuras de gabinete y del Congreso de los últimos gobiernos.
NOMBRES = {
    # presidentes
    "Patricio Aylwin": ("expresidente", "centro"), "Eduardo Frei": ("expresidente", "centro"),
    "Ricardo Lagos": ("expresidente", "izquierda"), "Michelle Bachelet": ("expresidenta", "izquierda"),
    "Sebastián Piñera": ("expresidente", "derecha"), "Gabriel Boric": ("expresidente", "izquierda"),
    "José Antonio Kast": ("presidente", "derecha"), "Salvador Allende": ("expresidente", "izquierda"),
    "Augusto Pinochet": ("dictador", "derecha"), "Jorge Alessandri": ("expresidente", "derecha"),
    "Arturo Alessandri": ("expresidente", "derecha"), "Carlos Ibáñez": ("expresidente", "derecha"),
    "Pedro Aguirre Cerda": ("expresidente", "izquierda"),
    # candidatos 2017-2025
    "Jeannette Jara": ("candidata", "izquierda"), "Evelyn Matthei": ("candidata", "derecha"),
    "Johannes Kaiser": ("candidato", "derecha"), "Franco Parisi": ("candidato", "centro"),
    "Harold Mayne-Nicholls": ("candidato", "centro"), "Marco Enríquez-Ominami": ("candidato", "izquierda"),
    "Eduardo Artés": ("candidato", "izquierda"), "Yasna Provoste": ("candidata", "centro"),
    "Sebastián Sichel": ("candidato", "derecha"), "Carolina Tohá": ("candidata", "izquierda"),
    "Gonzalo Winter": ("candidato", "izquierda"), "Jaime Mulet": ("candidato", "izquierda"),
    "Joaquín Lavín": ("candidato", "derecha"), "Daniel Jadue": ("candidato", "izquierda"),
    "Paula Narváez": ("candidata", "izquierda"), "Ignacio Briones": ("candidato", "derecha"),
    "Mario Desbordes": ("candidato", "derecha"), "Beatriz Sánchez": ("candidata", "izquierda"),
    "Alejandro Guillier": ("candidato", "izquierda"), "Carolina Goic": ("candidata", "centro"),
    "Felipe Kast": ("senador", "derecha"),
    # gabinetes y Congreso recientes
    "Izkia Siches": ("ministra", "izquierda"), "Giorgio Jackson": ("ministro", "izquierda"),
    "Camila Vallejo": ("ministra", "izquierda"), "Mario Marcel": ("ministro", "izquierda"),
    "Antonia Urrejola": ("ministra", "izquierda"), "Alberto van Klaveren": ("ministro", "izquierda"),
    "Maya Fernández": ("ministra", "izquierda"), "Marcela Ríos": ("ministra", "izquierda"),
    "Luis Cordero": ("ministro", "izquierda"), "Carlos Montes": ("ministro", "izquierda"),
    "Nicolás Grau": ("ministro", "izquierda"), "Marco Antonio Ávila": ("ministro", "izquierda"),
    "Diego Pardow": ("ministro", "izquierda"), "Álvaro Elizalde": ("ministro", "izquierda"),
    "Ana Lya Uriarte": ("ministra", "izquierda"), "Manuel Monsalve": ("subsecretario", "izquierda"),
    "Javiera Toro": ("ministra", "izquierda"), "Esteban Valenzuela": ("ministro", "izquierda"),
    "Aisén Etcheverry": ("ministra", "izquierda"), "Nicolás Cataldo": ("ministro", "izquierda"),
    "Andrés Chadwick": ("ministro", "derecha"), "Gonzalo Blumel": ("ministro", "derecha"),
    "Rodrigo Delgado": ("ministro", "derecha"), "Felipe Larraín": ("ministro", "derecha"),
    "Cecilia Pérez": ("ministra", "derecha"), "Karla Rubilar": ("ministra", "derecha"),
    "Jaime Mañalich": ("ministro", "derecha"), "Enrique Paris": ("ministro", "derecha"),
    "Laurence Golborne": ("ministro", "derecha"), "Marcela Cubillos": ("ministra", "derecha"),
    "Andrés Allamand": ("ministro", "derecha"), "Alfredo Moreno": ("ministro", "derecha"),
    "Cristián Monckeberg": ("ministro", "derecha"), "Jaime Bellolio": ("ministro", "derecha"),
    "Gloria Hutt": ("ministra", "derecha"), "Jorge Quiroz": ("ministro", "derecha"),
    "Rodolfo Carter": ("senador", "derecha"), "Arturo Squella": ("diputado", "derecha"),
    "Iván Poduje": ("ministro", "derecha"), "Chiara Barchiesi": ("diputada", "derecha"),
    "Gloria Naveillán": ("diputada", "derecha"), "Rojo Edwards": ("senador", "derecha"),
    "Diego Schalper": ("diputado", "derecha"), "Javier Macaya": ("senador", "derecha"),
    "Juan Antonio Coloma": ("senador", "derecha"), "Iván Moreira": ("senador", "derecha"),
    "Manuel José Ossandón": ("senador", "derecha"), "Pamela Jiles": ("diputada", "izquierda"),
    "Vlado Mirosevic": ("diputado", "izquierda"), "Jaime Quintana": ("senador", "izquierda"),
    "Ricardo Lagos Weber": ("senador", "izquierda"), "Guillermo Teillier": ("diputado", "izquierda"),
    "Lautaro Carmona": ("dirigente", "izquierda"), "Karol Cariola": ("diputada", "izquierda"),
    "Gael Yeomans": ("diputada", "izquierda"), "Tomás Vodanovic": ("alcalde", "izquierda"),
    "Iraci Hassler": ("alcaldesa", "izquierda"), "Claudio Orrego": ("gobernador", "centro"),
    "Matías Walker": ("senador", "centro"), "Ximena Rincón": ("senadora", "centro"),
    "José Miguel Insulza": ("senador", "izquierda"), "Elisa Loncón": ("convencional", "izquierda"),
    "Luis Silva": ("consejero", "derecha"), "Jaime Guzmán": ("senador", "derecha"),
    "Alexis Kalergis": ("científico", "centro"), "Carolina Schmidt": ("ministra", "derecha"),
    "Begoña Yarza": ("ministra", "izquierda"), "Marcela Sabat": ("senadora", "derecha"),
    "Felipe Alessandri": ("alcalde", "derecha"), "Germán Codina": ("alcalde", "derecha"),
    "Mario Aguilera": ("alcalde", "izquierda"),
}
# Apellidos que por sí solos identifican a una persona real y no son palabras ni apellidos corrientes.
APELLIDOS = ["Bachelet", "Piñera", "Boric", "Pinochet", "Matthei", "Parisi", "Aylwin", "Jadue", "Tohá", "Siches",
             "Chadwick", "Mañalich", "Golborne", "Lavín", "Sichel", "Provoste", "Desbordes", "Ossandón", "Allamand",
             "Insulza", "Enríquez-Ominami", "Mayne-Nicholls", "Vodanovic", "Hassler", "Schalper", "Macaya", "Cariola",
             "Teillier", "Pardow", "Etcheverry", "Urrejola", "Klaveren", "Yeomans", "Mirosevic", "Squella", "Naveillán",
             "Barchiesi", "Poduje", "Bellolio", "Cubillos", "Blumel", "Rubilar", "Monckeberg", "Loncón", "Kalergis",
             "Kast", "Kaiser", "Jiles", "Guillier", "Narváez", "Monsalve"]
# Contexto que vuelve topónimo un nombre (calle, plaza, estación, villa…). Se mira el texto justo antes del nombre.
TOPONIMO = re.compile(r"(avenida|av\.|calle|plaza|parque|villa|población|estación|estadio|hospital|liceo|escuela|"
                      r"puente|pasaje|metro|campus|comuna|museo|centro cultural|gam|biblioteca|consultorio|cesfam|"
                      r"aeropuerto|ruta|camino|costanera|presidente|pdte\.?|teniente|cerro|lago|población|sector|barrio)\s*$",
                      re.IGNORECASE)
TOPONIMO_DESPUES = re.compile(r"^\s*(\(metro|\(línea|-|–)", re.IGNORECASE)
# Palabras de delito o escándalo y verbos de cita, para mirar junto a los alias de ministros.
DELITOS = re.compile(r"\b(corrup\w*|cohecho|soborn\w*|fraude\w*|malversaci\w*|lavado de activos|imputad[oa]s?|formalizad[oa]s?|"
                     r"condenad[oa]s?|desafuero|querella\w*|colusi\w*|financiamiento ilegal|boletas falsas|plagi\w*|"
                     r"acoso|abuso sexual|tráfico de influencias|delito\w*|crimen\w*|preso|cárcel)\b", re.IGNORECASE)
CITA = re.compile(r"(dijo|declaró|afirmó|aseguró|según)\s*[:,]?\s*[«\"“]", re.IGNORECASE)
# Mofa: palabras que se burlan de un sector. Cuenta por sector en los campos satíricos.
MOFA = {
    "izquierda": ["zurd", "comunach", "octubrist", "refundacional", "progre ", "progres de", "caviar", "frenteamplist",
                  "asamblea eterna", "lucas del estado", "chavist", "soviet"],
    "centro": ["tibio", "tibia", "ni chicha ni limonada", "concertacionist", "democratacristian", "camaleón",
               "bisagra", "ni lo uno ni lo otro", "centrism"],
    "derecha": ["facho", "pinochetist", "chicago boy", "neoliberal", "momio", "cuico", "orden y patria",
                "evasor", "libertari"],
}
CAMPOS_SATIRA = {"sabor", "frase", "frases", "muletillas", "titular", "titulares", "texto", "lineas", "linea",
                 "descripcion", "bio", "rasgo", "post", "publicacion"}
CLAVES_OMITIR = {"url", "fuente", "fuentes", "id", "ids", "ruta", "archivo", "imagen", "arte", "retrato", "nota", "notas",
                 "justificacion", "origen_dato", "referencia"}


def exportados() -> list:
    """data/*.json que viajan con el juego (include/exclude de export_presets.cfg) y la capa data/i18n/en."""
    cfg = (RAIZ / "export_presets.cfg").read_text(encoding="utf-8")
    excl = re.search(r'exclude_filter="([^"]*)"', cfg).group(1)
    fuera = {p.strip() for p in excl.split(",")}
    salida = []
    for f in sorted((RAIZ / "data").glob("*.json")):
        rel = f.relative_to(RAIZ).as_posix()
        if rel not in fuera:
            salida.append(f)
    salida += sorted((RAIZ / "data" / "i18n" / "en").glob("*.json"))
    return salida


def textos_json(obj, ruta=""):
    if isinstance(obj, dict):
        for k, v in obj.items():
            if k in CLAVES_OMITIR:
                continue
            yield from textos_json(v, f"{ruta}.{k}" if ruta else k)
    elif isinstance(obj, list):
        for i, v in enumerate(obj):
            yield from textos_json(v, f"{ruta}[{i}]")
    elif isinstance(obj, str) and not obj.startswith("http"):
        yield ruta, obj


LITERAL = re.compile(r'"((?:[^"\\\n]|\\.)*)"')


def todos_los_textos():
    """(archivo, ruta o línea, texto) de todo lo que viaja con el juego."""
    for f in exportados():
        try:
            d = json.loads(f.read_text(encoding="utf-8"))
        except json.JSONDecodeError:
            continue
        for ruta, t in textos_json(d):
            yield f.relative_to(RAIZ).as_posix(), ruta, t
    for f in sorted((RAIZ / "game").rglob("*.gd")):
        for n, linea in enumerate(f.read_text(encoding="utf-8").splitlines(), 1):
            codigo = linea.split("#", 1)[0] if "#" in linea and '"' not in linea.split("#", 1)[0][-1:] else linea
            for m in LITERAL.finditer(codigo):
                yield f.relative_to(RAIZ).as_posix(), f"l{n}", m.group(1)
    po = RAIZ / "game" / "i18n" / "en.po"
    for n, linea in enumerate(po.read_text(encoding="utf-8").splitlines(), 1):
        if linea.startswith("msgstr "):
            yield po.relative_to(RAIZ).as_posix(), f"l{n}", linea[8:-1]


def _patron_nombre(nombre: str) -> re.Pattern:
    return re.compile(r"(?<![\wÁÉÍÓÚÑáéíóúñ])" + re.escape(nombre) + r"(?![\wÁÉÍÓÚÑáéíóúñ])")


PATRONES = [(n, _patron_nombre(n)) for n in NOMBRES] + [(a, _patron_nombre(a)) for a in APELLIDOS]


def buscar_nombres():
    personas, toponimos = [], []
    for archivo, ruta, t in todos_los_textos():
        vistos = set()
        for nombre, pat in PATRONES:
            for m in pat.finditer(t):
                if any(m.start() >= a and m.end() <= b for a, b in vistos):
                    continue  # «Kast» dentro de «José Antonio Kast» ya contado
                vistos.add((m.start(), m.end()))
                antes, despues = t[max(0, m.start() - 24):m.start()], t[m.end():m.end() + 12]
                fila = (archivo, ruta, nombre, t[max(0, m.start() - 50):m.end() + 50])
                (toponimos if TOPONIMO.search(antes) or TOPONIMO_DESPUES.search(despues) else personas).append(fila)
    return personas, toponimos


def alias_ministros():
    d = json.loads((RAIZ / "data" / "ministros.json").read_text(encoding="utf-8"))
    return {m["alias"]: m for m in d}


def buscar_citas_y_delitos(alias: dict):
    hallazgos = []
    for archivo, ruta, t in todos_los_textos():
        for a in alias:
            if a in t and (DELITOS.search(t) or CITA.search(t)):
                hallazgos.append((archivo, ruta, a, t[:220]))
    # los propios campos de cada ministro (frase, bio, rasgo, muletillas)
    for a, m in alias.items():
        for ruta, t in textos_json({k: v for k, v in m.items() if k not in ("alias",)}):
            if DELITOS.search(t):
                hallazgos.append(("data/ministros.json", f"{m['id']}.{ruta}", a, t[:220]))
    return hallazgos


def sector_de_eco(eco: float) -> str:
    return "izquierda" if eco < -0.15 else ("derecha" if eco > 0.15 else "centro")


def equilibrio(alias: dict):
    partidos = {p["id"]: p for p in json.loads((RAIZ / "data" / "coalicion.json").read_text(encoding="utf-8"))}
    guinos = {"izquierda": 0, "centro": 0, "derecha": 0}
    for m in alias.values():
        p = partidos.get(m.get("partido", ""))
        eco = float(p["ideologia"]["eco"]) if p else float(m.get("perfil", {}).get("eco", 0.0))
        guinos[sector_de_eco(eco)] += 1
    burlas = {s: 0 for s in MOFA}
    ejemplos = {s: [] for s in MOFA}
    for archivo, ruta, t in todos_los_textos():
        if not archivo.startswith("data/") or archivo.startswith("data/i18n"):
            continue
        hoja = re.sub(r"\[\d+\]", "", ruta.rsplit(".", 1)[-1])
        if hoja not in CAMPOS_SATIRA:
            continue
        baja = t.lower()
        for s, palabras in MOFA.items():
            for p in palabras:
                if p in baja:
                    burlas[s] += 1
                    if len(ejemplos[s]) < 40:
                        ejemplos[s].append((archivo, ruta, p, t[:160]))
                    break
    return guinos, burlas, ejemplos


# Hallazgos ya revisados a mano (docs/REVISION_SATIRA.md): (archivo, nombre o alias) -> por qué no es infracción.
# Un archivo con nombre "*" cubre todos los nombres de ese archivo.
REVISADOS = {
    ("data/sectra_planes.json", "*"): "nombres de calles, ejes y regiones copiados de la fuente oficial SECTRA",
    ("data/trenes_efe.json", "*"): "nombre de estación de la fuente oficial EFE",
    ("data/cartas_reales.json", "Carlos Ibáñez"): "nombre oficial de la región de Aysén y del aeropuerto",
    ("data/cartas_reales.json", "Ossandón"): "nombre de un consultorio de La Reina (fuente pública de obras)",
    ("data/leyes.json", "Pedro Aguirre Cerda"): "comuna de la Región Metropolitana (distrito electoral)",
    ("data/eventos.json", "Desbordes"): "palabra común (desbordes de ríos), no el apellido",
    # citas o delitos junto a alias: biografías de cartera (seguridad y justicia), no imputan nada a nadie
    ("data/ministros.json", "El Profesor de Derecho Administrativo"): "bio y frase de la cartera de Seguridad (cifras de delitos)",
    ("data/ministros.json", "El Senador del Maule"): "frase de la cartera de Justicia (plazas de cárcel)",
    ("data/ministros.json", "El Senador de Los Ángeles"): "bio de la cartera de Seguridad (crimen organizado)",
    ("data/ministros.json", "El Ingeniero de la Agenda Corta"): "bio de la cartera de Seguridad (crimen organizado)",
    ("data/ministros.json", "La Fiscal Regional en Retiro"): "bio de la cartera de Justicia (cárceles)",
}


def revisado(archivo: str, nombre: str) -> bool:
    return (archivo, nombre) in REVISADOS or (archivo, "*") in REVISADOS


def cruzar_congreso() -> list:
    """Personajes ficticios (campos «nombre» de lo exportado) cuyo nombre de pila y primer apellido coinciden con los de un
    parlamentario real de data/bcn/proyectos_ley.json (autores de mociones). Ese archivo no viaja con el juego."""
    bcn = RAIZ / "data" / "bcn" / "proyectos_ley.json"
    if not bcn.exists():
        return []
    autores = set()
    patron = re.compile(r"([A-ZÁÉÍÓÚÑ][\wáéíóúñü'-]+)(?: [A-ZÁÉÍÓÚÑ][\wáéíóúñü'-]+)?, ([A-ZÁÉÍÓÚÑ][\wáéíóúñü]+)")
    for _ruta, t in textos_json(json.loads(bcn.read_text(encoding="utf-8"))):
        m = patron.fullmatch(t.strip()) if len(t) < 60 else None
        if m:
            autores.add((m.group(2), m.group(1)))
    choques = []
    for f in exportados():
        try:
            d = json.loads(f.read_text(encoding="utf-8"))
        except json.JSONDecodeError:
            continue
        pila = []

        def recorrer(o):
            if isinstance(o, dict):
                for k, v in o.items():
                    if k == "nombre" and isinstance(v, str) and 2 <= len(v.split()) <= 4:
                        pila.append(v)
                    recorrer(v)
            elif isinstance(o, list):
                for v in o:
                    recorrer(v)
        recorrer(d)
        for n in pila:
            partes = n.split()
            if any((partes[i], partes[i + 1]) in autores for i in range(len(partes) - 1)):
                choques.append((f.relative_to(RAIZ).as_posix(), n))
    return choques


# Pullas suaves en el rasgo de cada ministro («…, poco flexible», «…, choca con la prensa»): cuántas recibe cada sector.
PULLA = re.compile(r"\b(poco|poca|lento|lenta|choca|desconfía|descuida|se le escapan|a veces|impaciente|temerario|divide|"
                   r"pierde|sin brillo|no conoce|no los|no la|no lo grande|olvida|asusta|amenaza|desordena|sensible|duro|"
                   r"intransigente|viaja demasiado|cauto|enfría|no negocia|pide más|pide fondos|no de la gente)\b", re.IGNORECASE)


def pullas(alias: dict) -> dict:
    partidos = {p["id"]: p for p in json.loads((RAIZ / "data" / "coalicion.json").read_text(encoding="utf-8"))}
    cuenta = {"izquierda": 0, "centro": 0, "derecha": 0}
    for m in alias.values():
        p = partidos.get(m.get("partido", ""))
        eco = float(p["ideologia"]["eco"]) if p else float(m.get("perfil", {}).get("eco", 0.0))
        if PULLA.search(m.get("rasgo", "")):
            cuenta[sector_de_eco(eco)] += 1
    return cuenta


def main() -> int:
    verificar = "--verificar" in sys.argv
    personas, toponimos = buscar_nombres()
    alias = alias_ministros()
    citas = buscar_citas_y_delitos(alias)
    guinos, burlas, ejemplos = equilibrio(alias)
    pendientes = [p for p in personas if not revisado(p[0], p[2])]
    citas_pend = [c for c in citas if not revisado(c[0], c[2])]
    choques = cruzar_congreso()
    pull = pullas(alias)
    if not verificar or pendientes or citas_pend or choques:
        print(f"Archivos revisados: {len(exportados())} de data/ (exportados) + game/**/*.gd + game/i18n/en.po")
        print(f"\n1) Nombres reales sin parodiar: {len(personas)} ({len(pendientes)} sin revisar)")
        for a, r, n, c in personas:
            marca = "revisado" if revisado(a, n) else "REVISAR"
            print(f"   [{marca}] {a} {r}: «{n}» … {c!r}")
        print(f"\n   Personajes ficticios con nombre y apellido de un parlamentario real (data/bcn): {len(choques)}")
        for a, n in choques:
            print(f"   {a}: {n}")
        print(f"\n   Topónimos (calles, villas, estaciones con nombre de persona): {len(toponimos)}")
        for a, r, n, c in toponimos[:400]:
            print(f"   {a} {r}: «{n}» … {c!r}")
        print(f"\n2) Citas o delitos junto al alias de un ministro: {len(citas)} ({len(citas_pend)} sin revisar)")
        for a, r, n, c in citas:
            marca = "revisado" if revisado(a, n) else "REVISAR"
            print(f"   [{marca}] {a} {r}: [{n}] {c!r}")
        print("\n3) Equilibrio entre sectores")
        print(f"   Guiños (alias de ministros por sector del partido ficticio): {guinos}")
        print(f"   Pullas en el rasgo de esos ministros («…, poco flexible»): {pull}")
        print(f"   Burlas (palabras de mofa en sabor, frases, muletillas, titulares, redes): {burlas}")
        for s, ej in ejemplos.items():
            for a, r, p, t in ej:
                print(f"     [{s}] {a} {r} «{p}»: {t!r}")
    if verificar:
        ok = not pendientes and not citas_pend and not choques
        print("revisar_satira: OK" if ok else f"revisar_satira: {len(pendientes)} nombres, {len(citas_pend)} citas o delitos y {len(choques)} choques con el Congreso sin revisar")
        return 0 if ok else 1
    return 0


if __name__ == "__main__":
    sys.exit(main())
