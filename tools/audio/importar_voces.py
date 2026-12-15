#!/usr/bin/env python3
"""Importa las voces cortas de los personajes (game/componentes/voces.gd) a game/audio/voces/<rol o id>/<categoria>_<n>.ogg.

Guion, voces de ElevenLabs y orden de las frases: tools/audio/voces_guion.json («roles»: los 9 del Elenco; «personajes»: figuras
del elenco ampliado por su id). Cada personaje se genera con UNA llamada a ElevenLabs (eleven_v4) cuyo texto son sus 5 frases
separadas por [long pause] (ver --prompts); esta herramienta corta esa toma con las marcas de tiempo por palabra que devuelve
ElevenLabs o, si no las tienes (descargaste el MP3 de la página del flujo), por los silencios largos (--auto), recorta el
silencio, empareja el volumen y la convierte a OGG Vorbis mono de baja tasa (22 050 Hz, calidad 0: unos 30 kb/s, 5 a 10 KB por
frase). Necesita ffmpeg con libvorbis.

Usos (desde la raíz del repositorio):
  python3 tools/audio/importar_voces.py --prompts                      # texto y voz de cada rol para generarlas
  python3 tools/audio/importar_voces.py --toma toma.mp3 --rol hacienda --palabras palabras.json [--n 1]
      palabras.json: la lista «words» de creative_get_flow_run_status ([{"text", "start", "end"}, ...]) o
      una lista [["frase", inicio, fin], ...] como las de «generado» en el guion.
  python3 tools/audio/importar_voces.py --toma toma.mp3 --rol jefe_gabinete --guardadas 1   # usa «generado» del guion
  python3 tools/audio/importar_voces.py --toma toma.mp3 --rol baeza --auto [--n 2]   # corta por los silencios largos
  python3 tools/audio/importar_voces.py --carpeta descargas/          # tomas <rol o id>_<n>.mp3 (p. ej. hacienda_1.mp3, se cortan) o frases sueltas <rol o id>__<categoria>.mp3
  python3 tools/audio/importar_voces.py --clip frase.mp3 --rol vocera --categoria contento [--n 2]
  python3 tools/audio/importar_voces.py --revisar                      # duración y tamaño de lo importado (tope 3 MB)
"""
import argparse
import json
import subprocess
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
GUION = ROOT / "tools" / "audio" / "voces_guion.json"
DESTINO = ROOT / "game" / "audio" / "voces"
TOPE_BYTES = 3 * 1024 * 1024
FILTRO = ("silenceremove=start_periods=1:start_threshold=-45dB:start_silence=0.05,areverse,"
          "silenceremove=start_periods=1:start_threshold=-45dB:start_silence=0.08,areverse,"
          "loudnorm=I=-18:TP=-2:LRA=11,afade=t=in:d=0.02")


def guion() -> dict:
    return json.loads(GUION.read_text(encoding="utf-8"))


def personajes(g: dict) -> dict:
    """Roles del Elenco y figuras del elenco ampliado con voz: {clave: {voz, voice_id, frases, ...}}."""
    return {**g["roles"], **g.get("personajes", {})}


def prompt(g: dict, rol: str) -> str:
    frases = personajes(g)[rol]["frases"]
    return " [long pause] ".join(f"{g['etiquetas'][c]} {frases[c]}" for c in g["orden"])


def convertir(entrada: Path, salida: Path, inicio: float = -1.0, fin: float = -1.0) -> None:
    salida.parent.mkdir(parents=True, exist_ok=True)
    cmd = ["ffmpeg", "-hide_banner", "-loglevel", "error", "-y"]
    if inicio >= 0.0:
        cmd += ["-ss", f"{max(0.0, inicio - 0.06):.3f}", "-to", f"{fin + 0.15:.3f}"]
    cmd += ["-i", str(entrada), "-af", FILTRO, "-ac", "1", "-ar", "22050", "-c:a", "libvorbis", "-q:a", "0", str(salida)]
    subprocess.run(cmd, check=True)


def segmentos(palabras: list) -> list:
    """[(inicio, fin)] de cada frase: las palabras entre dos etiquetas [..] de ElevenLabs."""
    if palabras and isinstance(palabras[0], list):
        return [(float(p[1]), float(p[2])) for p in palabras]
    out, actual = [], None
    for w in palabras:
        t = str(w.get("text", "")).strip()
        if t.startswith("[") or t.endswith("]"):
            if actual:
                out.append(actual)
            actual = None
            continue
        actual = (actual[0], float(w["end"])) if actual else (float(w["start"]), float(w["end"]))
    if actual:
        out.append(actual)
    return out


def silencios(f: Path, umbral_db: float, minimo: float) -> list:
    """[(inicio, fin)] de los silencios de al menos `minimo` s bajo `umbral_db` (ffmpeg silencedetect)."""
    r = subprocess.run(["ffmpeg", "-hide_banner", "-nostats", "-i", str(f), "-af",
                        f"silencedetect=noise={umbral_db}dB:d={minimo}", "-f", "null", "-"],
                       capture_output=True, text=True, check=True)
    out, ini = [], None
    for linea in r.stderr.splitlines():
        if "silence_start:" in linea:
            ini = float(linea.split("silence_start:")[1].split()[0])
        elif "silence_end:" in linea and ini is not None:
            out.append((max(0.0, ini), float(linea.split("silence_end:")[1].split()[0])))
            ini = None
    return out


def segmentos_auto(f: Path, n: int) -> list:
    """Corta la toma en `n` frases por los silencios largos ([long pause]); prueba umbrales hasta que salen exactamente `n`."""
    total = duracion(f)
    for minimo in (0.9, 0.7, 0.5, 1.2, 0.4):
        for umbral in (-40, -35, -45, -30, -50):
            cortes = [s for s in silencios(f, umbral, minimo) if 0.05 < s[0] and s[1] < total - 0.05]
            if len(cortes) != n - 1:
                continue
            bordes = [0.0] + [x for s in cortes for x in s] + [total]
            return [(bordes[2 * i], bordes[2 * i + 1]) for i in range(n)]
    return []


def importar_toma(g: dict, toma: Path, rol: str, n: int, pal: list, auto: bool) -> int:
    seg = segmentos_auto(toma, len(g["orden"])) if auto else segmentos(pal)
    if len(seg) != len(g["orden"]):
        print(f"{toma}: salen {len(seg)} frases y el guion tiene {len(g['orden'])}: revisa la toma o las marcas de tiempo")
        return 1
    for cat, (ini, fin) in zip(g["orden"], seg):
        convertir(toma, DESTINO / rol / f"{cat}_{n}.ogg", ini, fin)
    print(f"{toma.name} -> {rol} toma {n}")
    return 0


def duracion(f: Path) -> float:
    r = subprocess.run(["ffprobe", "-v", "error", "-show_entries", "format=duration", "-of", "csv=p=0", str(f)],
                       capture_output=True, text=True, check=True)
    return float(r.stdout.strip() or 0.0)


def revisar() -> int:
    total, malos = 0, 0
    for f in sorted(DESTINO.rglob("*.ogg")):
        d = duracion(f)
        total += f.stat().st_size
        aviso = "" if 0.3 <= d <= 3.5 else "  <- fuera de 0,3 a 3,5 s"
        malos += 1 if aviso else 0
        print(f"  {f.relative_to(DESTINO.parent)}  {d:4.2f} s  {f.stat().st_size / 1024:5.1f} KB{aviso}")
    print(f"Total: {total / 1024:.0f} KB de {TOPE_BYTES // 1024} KB")
    return 1 if total > TOPE_BYTES or malos else 0


def main() -> int:
    global DESTINO
    a = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    a.add_argument("--prompts", action="store_true")
    a.add_argument("--revisar", action="store_true")
    a.add_argument("--toma", type=Path)
    a.add_argument("--carpeta", type=Path, help="carpeta con <rol o id>_<n>.mp3 descargados; se cortan con --auto")
    a.add_argument("--clip", type=Path)
    a.add_argument("--rol", help="rol del Elenco o id de un personaje con voz (voces_guion.json)")
    a.add_argument("--categoria")
    a.add_argument("--palabras", type=Path)
    a.add_argument("--auto", action="store_true", help="cortar la toma por los silencios largos (sin marcas de tiempo)")
    a.add_argument("--guardadas", type=int, default=0, help="número de toma en «generado» del guion")
    a.add_argument("--n", type=int, default=1, help="número del clip (1 a 3); varias tomas dan variedad")
    a.add_argument("--destino", type=Path, help="otra carpeta de salida (pruebas)")
    o = a.parse_args()
    g = guion()
    todos = personajes(g)
    if o.destino:
        DESTINO = o.destino
    if o.prompts:
        for rol, r in todos.items():
            print(f"{rol}  (voz {r['voz']}, voice_id {r['voice_id']}, modelo {g['modelo']})\n  {prompt(g, rol)}\n")
        return 0
    if o.revisar:
        return revisar()
    if o.carpeta:
        malos = 0
        for f in sorted(o.carpeta.iterdir()):
            if "__" in f.stem and f.suffix.lower() in (".mp3", ".wav", ".ogg", ".m4a"):  # una frase por archivo: <rol o id>__<categoria>.mp3
                clave, _, cat = f.stem.partition("__")
                if clave in todos and cat in g["orden"]:
                    convertir(f, DESTINO / clave / f"{cat}_1.ogg")
                    continue
            base, _, num = f.stem.rpartition("_")
            if f.suffix.lower() not in (".mp3", ".wav", ".ogg", ".m4a") or base not in todos or not num.isdigit():
                print(f"(se salta {f.name}: el nombre debe ser <rol o id>_<n>, p. ej. hacienda_1.mp3)")
                continue
            malos += importar_toma(g, f, base, int(num), [], True)
        return 1 if malos else revisar()
    if o.rol not in todos:
        print(f"Rol desconocido: {o.rol}. Roles y personajes: {', '.join(todos)}")
        return 2
    if o.clip:
        if o.categoria not in g["orden"]:
            print(f"Categoría desconocida: {o.categoria}. Categorías: {', '.join(g['orden'])}")
            return 2
        convertir(o.clip, DESTINO / o.rol / f"{o.categoria}_{o.n}.ogg")
        return revisar()
    if o.toma:
        pal = []
        if o.palabras:
            pal = json.loads(o.palabras.read_text(encoding="utf-8"))
        elif not o.auto:
            pal = g.get("generado", {}).get(o.rol, {}).get(f"palabras_toma_{o.guardadas}", [])
        return importar_toma(g, o.toma, o.rol, o.n, pal, o.auto) or revisar()
    a.print_help()
    return 2


if __name__ == "__main__":
    sys.exit(main())
