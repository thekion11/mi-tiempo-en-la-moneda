#!/usr/bin/env python3
"""Importa las voces cortas de los personajes (game/componentes/voces.gd) a game/audio/voces/<rol>/<categoria>_<n>.ogg.

Guion, voces de ElevenLabs y orden de las frases: tools/audio/voces_guion.json. Cada rol se genera con UNA llamada a ElevenLabs
(eleven_v4) cuyo texto son sus 5 frases separadas por [long pause] (ver --prompts); esta herramienta corta esa toma con las marcas
de tiempo por palabra que devuelve ElevenLabs, recorta el silencio, empareja el volumen y la convierte a OGG Vorbis mono de baja
tasa (22 050 Hz, calidad 0: unos 30 kb/s, 5 a 10 KB por frase). Necesita ffmpeg con libvorbis.

Usos (desde la raíz del repositorio):
  python3 tools/audio/importar_voces.py --prompts                      # texto y voz de cada rol para generarlas
  python3 tools/audio/importar_voces.py --toma toma.mp3 --rol hacienda --palabras palabras.json [--n 1]
      palabras.json: la lista «words» de creative_get_flow_run_status ([{"text", "start", "end"}, ...]) o
      una lista [["frase", inicio, fin], ...] como las de «generado» en el guion.
  python3 tools/audio/importar_voces.py --toma toma.mp3 --rol jefe_gabinete --guardadas 1   # usa «generado» del guion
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


def prompt(g: dict, rol: str) -> str:
    frases = g["roles"][rol]["frases"]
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
        print(f"  {f.relative_to(ROOT)}  {d:4.2f} s  {f.stat().st_size / 1024:5.1f} KB{aviso}")
    print(f"Total: {total / 1024:.0f} KB de {TOPE_BYTES // 1024} KB")
    return 1 if total > TOPE_BYTES or malos else 0


def main() -> int:
    a = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    a.add_argument("--prompts", action="store_true")
    a.add_argument("--revisar", action="store_true")
    a.add_argument("--toma", type=Path)
    a.add_argument("--clip", type=Path)
    a.add_argument("--rol")
    a.add_argument("--categoria")
    a.add_argument("--palabras", type=Path)
    a.add_argument("--guardadas", type=int, default=0, help="número de toma en «generado» del guion")
    a.add_argument("--n", type=int, default=1, help="número del clip (1 a 3); varias tomas dan variedad")
    o = a.parse_args()
    g = guion()
    if o.prompts:
        for rol, r in g["roles"].items():
            print(f"{rol}  (voz {r['voz']}, voice_id {r['voice_id']}, modelo {g['modelo']})\n  {prompt(g, rol)}\n")
        return 0
    if o.revisar:
        return revisar()
    if o.rol not in g["roles"]:
        print(f"Rol desconocido: {o.rol}. Roles: {', '.join(g['roles'])}")
        return 2
    if o.clip:
        if o.categoria not in g["orden"]:
            print(f"Categoría desconocida: {o.categoria}. Categorías: {', '.join(g['orden'])}")
            return 2
        convertir(o.clip, DESTINO / o.rol / f"{o.categoria}_{o.n}.ogg")
        return revisar()
    if o.toma:
        if o.palabras:
            pal = json.loads(o.palabras.read_text(encoding="utf-8"))
        else:
            pal = g.get("generado", {}).get(o.rol, {}).get(f"palabras_toma_{o.guardadas}", [])
        seg = segmentos(pal)
        if len(seg) != len(g["orden"]):
            print(f"La toma tiene {len(seg)} frases y el guion {len(g['orden'])}: revisa las marcas de tiempo")
            return 1
        for cat, (ini, fin) in zip(g["orden"], seg):
            convertir(o.toma, DESTINO / o.rol / f"{cat}_{o.n}.ogg", ini, fin)
        return revisar()
    a.print_help()
    return 2


if __name__ == "__main__":
    sys.exit(main())
