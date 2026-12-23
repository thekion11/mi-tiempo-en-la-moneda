#!/usr/bin/env python3
"""Ficha de un escenario para la galería del devlog de itch.io (docs/ESCENARIOS.md «Galería», docs/DECISIONES.md §FD).

Imprime en Markdown una tarjeta corta del escenario: título, autor, descripción, tipo (ficción, hechos reales o época), dónde empieza,
partidos cambiados, nuevos y quitados con sus nombres, el Congreso, el gabinete sugerido, el tamaño del texto y cómo jugarlo.
Antes valida el escenario con las mismas reglas de tools/validar_escenarios.py y se niega a hacer la ficha de uno con errores.
El juego copia la misma ficha con el botón «Copiar ficha» (game/componentes/ficha_escenario.gd); tests/test_ficha_escenario.gd compara
las dos con las fichas guardadas en tests/datos/fichas/ (las de los 7 escenarios de muestra).

Uso:
  python3 tools/ficha_escenario.py archivo.json [más.json | carpeta ...]   # una ficha por escenario (una carpeta: sus escenarios)
  python3 tools/ficha_escenario.py --escribir    # regenera tests/datos/fichas/<id>.md con los escenarios de data/escenarios/
  python3 tools/ficha_escenario.py --verificar   # sale con 1 si alguna ficha guardada no es la que sale hoy
"""
import json
import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
import validar_escenarios as ve  # noqa: E402  (mismas reglas que sim/escenario.gd; no se copian)

FICHAS = ve.ROOT / "tests" / "datos" / "fichas"
ASCII_BLANCOS = "".join(chr(i) for i in range(33))  # lo que quita strip_edges de Godot (códigos 0 a 32), no str.strip()
PREFIJO_EPOCA = "ep_"  # Epoca.PREFIJO (sim/epoca.gd): ids de los gobiernos de las épocas históricas
CAMPOS = {"nombre": "nombre", "sigla": "sigla", "alias_bloque": "bloque", "color": "color", "ideologia": "ideología",
          "region_fuerte": "región fuerte", "lider_nombre": "jefe de bancada", "escanos_senado": "senadores", "escanos_camara": "diputados"}
COMO_JUGAR = ("Cómo jugarlo: Nueva partida → Escenarios → Importar. Pega el texto del escenario (o el contenido del archivo .json) "
              "y juégalo desde «Importados».")


def _godot(v):
    """Valor como lo deja JSON.parse de Godot (todo número es decimal), para medir el texto que copia el juego."""
    if isinstance(v, bool):
        return v
    if isinstance(v, int):
        return float(v)
    if isinstance(v, dict):
        return {k: _godot(x) for k, x in v.items()}
    if isinstance(v, list):
        return [_godot(x) for x in v]
    return v


def bytes_texto(e: dict) -> int:
    """Bytes del texto que comparte el juego («Copiar texto»: AlmacenEscenarios.texto = JSON.stringify con sangría de 2)."""
    return len(json.dumps(_godot(e), indent=2, ensure_ascii=False).encode("utf-8"))


def _kb(n: int) -> str:
    return f"{n / 1024:.1f}".replace(".", ",") + " KB"


MEDIDAS = ve.DATA / "escenarios" / "medidas.json"
NIVELES = {"facil": "fácil", "normal": "normal", "dificil": "difícil", "muy_dificil": "muy difícil"}


def _medidas() -> dict:
    return json.loads(MEDIDAS.read_text(encoding="utf-8")).get("escenarios", {}) if MEDIDAS.exists() else {}


def puntos_dificultad(e: dict, leyes: dict) -> int:
    """La misma cuenta que DificultadEscenario.puntos (game/componentes/dificultad_escenario.gd)."""
    p = 0
    if e.get("sin_congreso") is True:
        p -= 1
    elif e.get("inicio") == "gobierno" and isinstance(e.get("bancada_propia"), dict):
        hc = leyes["hemiciclo"]
        cam = e["congreso"] if isinstance(e.get("congreso"), dict) else {"senadores": hc["total_senadores"], "diputados": hc["total_diputados"]}
        ts, td = int(cam.get("senadores", 0)), int(cam.get("diputados", 0))
        b = e["bancada_propia"]
        s = int(b.get("senadores", 0)) * td + int(b.get("diputados", 0)) * ts
        den = 2 * ts * td
        if s * 100 < den * 15:
            p += 2
        elif s * 100 < den * 30:
            p += 1
        elif s * 100 >= den * 50:
            p -= 1
    presion = 0.0
    for ev in e.get("eventos", []) if isinstance(e.get("eventos"), list) else []:
        ops = ev.get("opciones") if isinstance(ev, dict) else None
        if not isinstance(ops, list) or not ops:
            continue
        mejor = float("-inf")
        for op in ops:
            v = 0.0
            for ef in (op.get("efectos", []) if isinstance(op, dict) and isinstance(op.get("efectos"), list) else []):
                if isinstance(ef, dict) and str(ef.get("ind", "")) in ("aprobacion", "capital", "cohesion", "fiscal"):
                    v += float(ef.get("delta", 0.0))
                elif isinstance(ef, dict) and str(ef.get("ind", "")) == "riesgo_ejecucion":
                    v -= float(ef.get("delta", 0.0))
            mejor = max(mejor, v)
        if mejor < 0.0:
            presion += mejor
    if presion <= -30.0:
        p += 2
    elif presion <= -12.0:
        p += 1
    if isinstance(e.get("legitimidad"), dict):
        p += 1
    eco = e.get("economia")
    if isinstance(eco, dict) and isinstance(eco.get("indicadores"), dict) and isinstance(eco["indicadores"].get("inflacion"), dict) \
            and float(eco["indicadores"]["inflacion"].get("media", 0.0)) > 8.0:
        p += 1
    return p


def linea_dificultad(e: dict, leyes: dict) -> str:
    m = _medidas().get(str(e.get("id", "")))
    if isinstance(m, dict) and m.get("nivel") in NIVELES:
        return (f"- Dificultad: {NIVELES[m['nivel']]} (medida con bots: aprobación final de {int(m.get('aprobacion', 0))} % "
                f"y {int(m.get('leyes_pct', 0))} % de las leyes aprobadas)")
    p = puntos_dificultad(e, leyes)
    nivel = "facil" if p <= -1 else ("normal" if p == 0 else ("dificil" if p <= 2 else "muy_dificil"))
    return f"- Dificultad estimada: {NIVELES[nivel]}"


def _aprox(sem: int) -> str:
    if sem >= 52:
        a = int(sem / 52 + 0.5)
        return "1 año" if a == 1 else f"{a} años"
    m = max(1, int(sem * 7 / 30 + 0.5))
    return "1 mes" if m == 1 else f"{m} meses"


def linea_duracion(e: dict, leyes: dict) -> str:
    h = leyes["hemiciclo"]
    gob = int(h["duracion_mandato_dias"]) // int(h["dias_por_turno"])
    camp = int(leyes.get("etapa_previa", {}).get("semanas", 0)) + int(h["semanas_campana"])
    return f"- Duración: {gob} semanas de gobierno ({_aprox(gob)}); desde la campaña, {camp} semanas antes"


def ficha(e: dict, coalicion: list, leyes: dict) -> str:
    """Texto de la ficha (el escenario ya validado). Debe ser igual a FichaEscenario.texto (game/componentes/ficha_escenario.gd)."""
    orig = {p["id"]: p for p in coalicion}
    ps = e.get("partidos", {})
    quitar = ps.get("quitar", [])
    cambiar = ps.get("cambiar", {})
    agregar = ps.get("agregar", [])
    lineas = [f"## {e['titulo']}", f"Autor: {e.get('autor') or 'sin firma'}"]
    if not ve._en_blanco(e.get("descripcion", "")):  # la regla de blancos de sim/escenario.gd (Escenario.en_blanco)
        lineas.append(e["descripcion"].strip(ASCII_BLANCOS))
    lineas.append("")
    if str(e.get("id", "")).startswith(PREFIJO_EPOCA):
        tipo = "época histórica de Chile"
    elif "ficcion" in e:
        tipo = "ficción" if e["ficcion"] else "hechos reales"
    else:
        tipo = "sin indicar"
    lineas.append(f"- Tipo: {tipo}")
    gobierno = e.get("inicio") == "gobierno"
    lineas.append("- Empieza: " + ("en el gobierno, semana 1 (se puede elegir la campaña)" if gobierno else "en la campaña (se puede elegir el gobierno)"))
    lineas.append(linea_dificultad(e, leyes))  # R2-editor: dificultad (medida o estimada) y duración, como FichaEscenario
    lineas.append(linea_duracion(e, leyes))
    nombre_p = lambda pid: next((a["nombre"] for a in agregar if a["id"] == pid), cambiar.get(pid, {}).get("nombre", orig.get(pid, {}).get("nombre", pid)))  # noqa: E731
    if e.get("jugador"):
        nom = e["jugador"].get("nombre")
        nom = nom if isinstance(nom, str) and not ve._en_blanco(nom) else "el gobernante de la época"
        lineas.append(f"- Juegas como: {nom}, en {nombre_p(e['jugador']['partido'])}")
    if e.get("rival"):
        rv = e["rival"]
        lineas.append(f"- Rival: {rv['nombre']} ({nombre_p(rv['partido'])})" if "partido" in rv else f"- Rival: {rv['nombre']}")
    if e.get("historia_siguiente"):
        lineas.append(f"- Historia real después: {e['historia_siguiente']}")
    total = len(orig) - len(quitar) + len(agregar)
    lineas.append(f"- Partidos: {total}")
    if cambiar:
        items = []
        for pid, c in cambiar.items():
            nombre = c.get("nombre", orig[pid]["nombre"])
            items.append(f"{nombre} ({', '.join(CAMPOS[k] for k in c)})")
        lineas.append(f"- Cambiados ({len(cambiar)}): " + "; ".join(items))
    if agregar:
        items = [f"{a['nombre']} ({a['sigla']}, basado en {orig[a['basado_en']]['nombre']})" for a in agregar]
        lineas.append(f"- Nuevos ({len(agregar)}): " + "; ".join(items))
    if quitar:
        if len(quitar) == len(orig):
            lineas.append(f"- Quitados: los {len(orig)} partidos del juego")
        else:
            lineas.append(f"- Quitados ({len(quitar)}): " + "; ".join(orig[q]["nombre"] for q in quitar))
    if e.get("sin_congreso") is True:  # Congreso de la época (EscenarioCamaras): sin Congreso o con cámaras propias
        lineas.append("- Sin Congreso en esta época: se gobierna por decreto")
    elif isinstance(e.get("congreso"), dict):
        lineas.append(f"- Cámaras de la época: {int(e['congreso']['senadores'])} senadores y {int(e['congreso']['diputados'])} diputados")
    fz = e.get("fuerza_regional")
    if fz:
        lineas.append(f"- Congreso: elegido por región con D'Hondt (fuerza de los partidos en {len(fz)} regiones)")
    else:
        sen = sum(int(orig[pid].get("escanos_senado", 0)) if "escanos_senado" not in cambiar.get(pid, {}) else int(cambiar[pid]["escanos_senado"])
                  for pid in orig if pid not in quitar) + sum(int(a.get("escanos_senado", 0)) for a in agregar)
        cam = sum(int(orig[pid].get("escanos_camara", 0)) if "escanos_camara" not in cambiar.get(pid, {}) else int(cambiar[pid]["escanos_camara"])
                  for pid in orig if pid not in quitar) + sum(int(a.get("escanos_camara", 0)) for a in agregar)
        lineas.append(f"- Congreso: escaños fijos, {sen} senadores y {cam} diputados entre los partidos")
    if gobierno:
        b = e.get("bancada_propia")
        lineas.append(f"- Tu bancada: {int(b['senadores'])} senadores y {int(b['diputados'])} diputados" if b
                      else "- Tu bancada: sale de la elección parlamentaria")
    g = e.get("gabinete_sugerido", {})
    lineas.append(f"- Gabinete sugerido: {len(g)} ministerios" if g else "- Gabinete sugerido: ninguno (relleno automático)")
    if e.get("ministros"):
        lineas.append(f"- Ministros con cambios: {len(e['ministros'])}")
    if e.get("eventos"):
        lineas.append(f"- Eventos propios: {len(e['eventos'])}")
    if e.get("quitar_eventos_reales"):
        lineas.append("- Sin los eventos reales de 2025-2026")
    if e.get("quitar_eventos"):
        lineas.append(f"- Eventos del juego que quita: {len(e['quitar_eventos'])}")
    if isinstance(e.get("mover_eventos"), dict) and e["mover_eventos"]:
        lineas.append(f"- Eventos del juego en fechas de la época: {len(e['mover_eventos'])}")
    if e.get("quitar_cartas"):
        lineas.append(f"- Cartas del juego que quita: {len(e['quitar_cartas'])}")
    elif isinstance(e.get("conservar_cartas"), list):  # lista blanca (las épocas antiguas): las únicas cartas del juego que entran
        lineas.append(f"- Cartas del juego que conserva: {len(e['conservar_cartas'])}")
    if isinstance(e.get("cartas"), list) and e["cartas"]:  # cartas escritas para el escenario (las épocas: tools/epocas_cartas_propias.json)
        lineas.append(f"- Cartas propias: {len(e['cartas'])}")
    if e.get("calendario"):
        lineas.append(f"- Calendario de la época: el mandato empieza el {e['calendario']['inicio_mandato']}")
    eco = e.get("economia") if isinstance(e.get("economia"), dict) else {}  # economía de la época (sim/escenario_economia.gd)
    if isinstance(eco.get("indicadores"), dict) and eco["indicadores"]:
        lineas.append(f"- Indicadores económicos de la época: {len(eco['indicadores'])}")
    if eco.get("informe") is False:
        lineas.append("- Sin informe económico trimestral")
    leg = e.get("legitimidad") if isinstance(e.get("legitimidad"), dict) else {}  # R1-dictadura (sim/escenario_legitimidad.gd)
    if leg:
        lineas.append(f"- Se mide por legitimidad, no por aprobación: {len(leg.get('presiones', []))} presiones con fecha y fuente")
    lineas.append(f"- Tamaño: {_kb(bytes_texto(e))}")
    lineas.append("")
    lineas.append(COMO_JUGAR)
    return "\n".join(lineas) + "\n"


def _contexto() -> dict:
    leyes = json.loads((ve.DATA / "leyes.json").read_text(encoding="utf-8"))
    return {
        "reglas": json.loads((ve.DATA / "escenarios" / "reglas.json").read_text(encoding="utf-8")),
        "coalicion": json.loads((ve.DATA / "coalicion.json").read_text(encoding="utf-8")),
        "ministros": json.loads((ve.DATA / "ministros.json").read_text(encoding="utf-8")),
        "regiones": {r["id"] for r in json.loads((ve.DATA / "regiones.json").read_text(encoding="utf-8"))},
        "leyes": leyes,
        "juego": ve.catalogo_juego(),
    }


def errores(e, ctx: dict) -> list:
    """Errores del escenario con las reglas de tools/validar_escenarios.py (vacía si sirve)."""
    return ve.validar(e, ctx["reglas"], ctx["coalicion"], ctx["ministros"], ctx["regiones"], ctx["leyes"]["hemiciclo"], ctx["leyes"], ctx["juego"])


def _muestras() -> list:
    return sorted(p for p in (ve.DATA / "escenarios").glob("*.json") if p.name not in ve.NO_ESCENARIOS)


def _archivos(args: list) -> list:
    out = []
    for a in args:
        p = Path(a)
        out += sorted(x for x in p.glob("*.json") if x.name not in ve.NO_ESCENARIOS) if p.is_dir() else [p]
    return out


def main() -> int:
    args = sys.argv[1:]
    if not args:
        print(__doc__)
        return 2
    ctx = _contexto()
    if args[0] in ("--escribir", "--verificar"):
        FICHAS.mkdir(parents=True, exist_ok=True)
        fallos = 0
        for f in _muestras():
            e = json.loads(f.read_text(encoding="utf-8"))
            if errores(e, ctx):
                print(f"ERROR {f.name}: tiene errores (python3 tools/validar_escenarios.py)")
                fallos += 1
                continue
            destino = FICHAS / f"{f.stem}.md"
            texto = ficha(e, ctx["coalicion"], ctx["leyes"])
            if args[0] == "--escribir":
                destino.write_text(texto, encoding="utf-8")
            elif not destino.exists() or destino.read_text(encoding="utf-8") != texto:
                print(f"ERROR {destino.relative_to(ve.ROOT)}: no es la ficha de hoy (python3 tools/ficha_escenario.py --escribir)")
                fallos += 1
        if not fallos:
            print(f"OK: {len(_muestras())} fichas " + ("escritas" if args[0] == "--escribir" else "al día"))
        return 1 if fallos else 0
    fallos = 0
    for i, f in enumerate(_archivos(args)):
        try:
            e = json.loads(f.read_text(encoding="utf-8-sig"))
        except (OSError, ValueError) as ex:
            print(f"ERROR {f}: no se pudo leer como JSON ({ex})", file=sys.stderr)
            fallos += 1
            continue
        err = errores(e, ctx)
        if err:
            for x in err:
                print(f"ERROR {f.name}: {x}", file=sys.stderr)
            print(f"{f.name}: escenario con errores, sin ficha", file=sys.stderr)
            fallos += 1
            continue
        if i:
            print()
        print(ficha(e, ctx["coalicion"], ctx["leyes"]), end="")
    return 1 if fallos else 0


if __name__ == "__main__":
    sys.exit(main())
