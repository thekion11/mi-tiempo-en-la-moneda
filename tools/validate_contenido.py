"""Validaciones de contenido (R1-contenido, 22-dic-2026), llamadas desde tools/validate_v2.py:
- títulos de carta que se entienden solos: al menos dos palabras y, si tienen «: », al menos dos después del último (antes salían
  «Inaugurar: Mejoramiento», «Construcción» o «…: reforma»);
- una carta «Inaugurar: …» de un proyecto real solo si la obra termina durante el mandato (meta.fecha_fin desde el inicio del
  gobierno): una obra terminada antes se relicita, se amplía o se conserva (tools/generar_cartas.py);
- eventos reales sin duplicados: ninguna ley publicada dos veces ni dos eventos con el mismo título el mismo día.
Pruebas negativas: python3 tools/validate_contenido.py (también desde tools/test_validate.py)."""
import copy
import re
import sys

LEY = re.compile(r"^(?:Se publica la )?(?:Ley|Reforma)(?: N°)? ([\d.]+)")  # integración con main: títulos cortos «Ley 21.841: …» y «Reforma 21.773: …»


def titulo_valido(t: str) -> bool:
    return len(t.split()) >= 2 and len(t.split(": ")[-1].split()) >= 2


def validar_titulos(cartas: list) -> None:
    for c in cartas:
        if not titulo_valido(c["titulo"]):
            raise ValueError(f"carta {c['id']}: título «{c['titulo']}» no se entiende solo (una palabra, o una sola después de «: »)")


def validar_inauguraciones(cartas: list, inicio_mandato: str) -> None:
    for c in cartas:
        m = c.get("meta") or {}
        if c["titulo"].startswith("Inaugurar: ") and m.get("tipo") == "proyecto_publico":
            if (m.get("fecha_fin") or "") < inicio_mandato:
                raise ValueError(f"carta {c['id']}: «Inaugurar» de una obra que no termina durante el mandato (meta.fecha_fin "
                                 f"{m.get('fecha_fin')}, mandato desde {inicio_mandato}): relicitar, ampliar o conservar")


def validar_eventos_reales(eventos: list) -> None:
    leyes, vistos = {}, {}
    for e in eventos:
        m = LEY.match(e.get("titulo", ""))
        if m:
            if m.group(1) in leyes:
                raise ValueError(f"evento {e['id']}: la Ley N° {m.group(1)} ya se publica en {leyes[m.group(1)]} (evento real duplicado)")
            leyes[m.group(1)] = e["id"]
        clave = (e.get("titulo"), e.get("dia_objetivo"), e.get("etapa"))
        if clave in vistos:
            raise ValueError(f"evento {e['id']}: mismo título y día que {vistos[clave]} (evento real duplicado)")
        vistos[clave] = e["id"]


def validar(cartas: list, eventos_reales: list, leyes: dict) -> None:
    validar_titulos(cartas)
    validar_inauguraciones(cartas, leyes["calendario"]["fecha_inicio_mandato"])
    validar_eventos_reales(eventos_reales)


def negativos(cartas: list, eventos_reales: list, leyes: dict) -> int:
    """Cada dato roto a propósito debe detectarse. Devuelve la cantidad de fallos."""
    casos = []
    obra = next(c for c in cartas if (c.get("meta") or {}).get("tipo") == "proyecto_publico")
    casos.append(("título de una palabra", lambda cs, ev: cs.__setitem__(0, dict(cs[0], titulo="Mejoramiento")), "no se entiende solo"))
    casos.append(("una palabra tras «: »", lambda cs, ev: cs.__setitem__(0, dict(cs[0], titulo="Red Copiapó de Movilidad: sistema")), "no se entiende solo"))
    casos.append(("inaugurar obra vieja", lambda cs, ev: cs.append(dict(copy.deepcopy(obra), titulo="Inaugurar: Hospital de prueba",
                                                                        meta=dict(obra["meta"], fecha_fin="1999-01-01"))), "no termina durante el mandato"))
    casos.append(("ley duplicada", lambda cs, ev: ev.append(dict(next(e for e in ev if LEY.match(e["titulo"])), id="evt_dup", dia_objetivo=-1)), "duplicado"))
    fallos = 0
    for nombre, romper, esperado in casos:
        cs, ev = copy.deepcopy(cartas), copy.deepcopy(eventos_reales)
        romper(cs, ev)
        try:
            validar(cs, ev, leyes)
            print(f"FALLO: «{nombre}»: el dato roto NO fue detectado")
            fallos += 1
        except ValueError as exc:
            if esperado not in str(exc):
                print(f"FALLO: «{nombre}»: el mensaje no dice «{esperado}»: {exc}")
                fallos += 1
    print(f"validate_contenido: {len(casos)} datos rotos probados, {fallos} fallos")
    return fallos


def _cargar():
    import json
    from pathlib import Path
    d = Path(__file__).resolve().parents[1] / "data"
    lee = lambda n: json.loads((d / n).read_text(encoding="utf-8"))
    return lee("cartas.json") + lee("cartas_reales.json") + lee("cartas_curadas.json"), lee("juego_eventos_reales.json"), lee("leyes.json")


if __name__ == "__main__":
    cs, ev, ly = _cargar()
    validar(cs, ev, ly)
    sys.exit(1 if negativos(cs, ev, ly) else 0)
