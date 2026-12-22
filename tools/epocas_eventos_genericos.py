#!/usr/bin/env python3
"""Eventos genéricos de hoy en las épocas (docs/EPOCAS.md, «Eventos genéricos de hoy»; §FD).

tools/epocas_eventos_genericos.json clasifica, a mano, cada evento de data/eventos.json con «desde» (primer año en que el hecho tiene
sentido; null = atemporal) y una razón. tools/importar_epocas.py copia los años a data/epocas/indice.json › escenario.eventos_genericos y
Epoca.a_escenario quita de la partida de un gobierno los eventos cuyo «desde» es posterior al año en que empieza (campo «quitar_eventos»
del escenario, que viaja en el guardado). Este módulo revisa la clasificación: que cubra exactamente los eventos del juego, que los años
estén en el rango del motor de épocas y que una cadena se quite entera o se quede entera.

Cadenas (grupos que se quitan o se quedan juntos): una opción con «cadena» (seguimiento N semanas después), un «plazo» (la crisis que
sigue si no se resuelve), un «requiere» con la decisión de otro evento y las escenas de varias rondas (mismo «escena.nombre»).

Uso:
  python3 tools/epocas_eventos_genericos.py              revisa la clasificación y su copia en data/epocas/indice.json (lo que corre el CI)
  python3 tools/epocas_eventos_genericos.py --volcar     id | tipo | etapa | título | descripción | opciones, para clasificar leyendo
  python3 tools/epocas_eventos_genericos.py --resumen    cuántos eventos quedan en un gobierno de cada año de referencia
"""
import json
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
CLASIFICACION = ROOT / "tools" / "epocas_eventos_genericos.json"
EVENTOS = ROOT / "data" / "eventos.json"
INDICE = ROOT / "data" / "epocas" / "indice.json"
ANIO_MIN = 1541  # primer gobierno del motor de épocas (Pedro de Valdivia)
ANIO_MAX = 2026  # calendario del juego (data/leyes.json › calendario.fecha_inicio_mandato)
REFERENCIAS = (1541, 1833, 1891, 1938, 1970, 1990, 2010, 2022, 2026)


def leer(ruta: Path):
    return json.loads(ruta.read_text(encoding="utf-8"))


def eventos_juego() -> list:
    return leer(EVENTOS)


def enlaces(ev: dict) -> list:
    """Ids de otros eventos con los que `ev` forma cadena (seguimiento, plazo o decisión requerida)."""
    out = [op["cadena"]["evento"] for op in ev.get("opciones", []) if isinstance(op.get("cadena"), dict)]
    if isinstance(ev.get("plazo"), dict) and "evento" in ev["plazo"]:
        out.append(ev["plazo"]["evento"])
    req = ev.get("requiere")
    if isinstance(req, dict) and isinstance(req.get("decision"), dict):
        out.append(req["decision"]["evento"])
    return out


def grupos(eventos: list) -> list:
    """Componentes de las cadenas (unión de enlaces y escenas de varias rondas), cada una como lista de ids en el orden del catálogo."""
    padre = {e["id"]: e["id"] for e in eventos}

    def raiz(x):
        while padre[x] != x:
            padre[x] = padre[padre[x]]
            x = padre[x]
        return x

    def unir(a, b):
        if a in padre and b in padre:
            padre[raiz(a)] = raiz(b)
    escenas: dict = {}
    for e in eventos:
        for otro in enlaces(e):
            unir(e["id"], otro)
        if isinstance(e.get("escena"), dict):
            escenas.setdefault(e["escena"].get("nombre"), []).append(e["id"])
    for ids in escenas.values():
        for x in ids[1:]:
            unir(ids[0], x)
    comp: dict = {}
    for e in eventos:
        comp.setdefault(raiz(e["id"]), []).append(e["id"])
    return [c for c in comp.values() if len(c) > 1]


def revisar(clasif: dict, eventos: list) -> list:
    """Errores de la clasificación frente al catálogo (vacía si está bien)."""
    err = []
    tabla = clasif.get("eventos")
    if not isinstance(tabla, dict):
        return ["la clasificación no trae «eventos»"]
    ids = [e["id"] for e in eventos]
    err += [f"falta clasificar «{i}»" for i in ids if i not in tabla]
    err += [f"«{i}» no es un evento de data/eventos.json" for i in tabla if i not in ids]
    for i, c in tabla.items():
        d = c.get("desde") if isinstance(c, dict) else "?"
        if d is not None and (not isinstance(d, int) or isinstance(d, bool) or not ANIO_MIN <= d <= ANIO_MAX):
            err.append(f"«{i}»: «desde» debe ser un año de {ANIO_MIN} a {ANIO_MAX} o null (hay {d!r})")
        if not isinstance(c, dict) or not isinstance(c.get("razon"), str) or not c["razon"].strip() or set(c) != {"desde", "razon"}:
            err.append(f"«{i}»: lleva solo «desde» y una «razon» de una línea")
        elif "\n" in c["razon"]:
            err.append(f"«{i}»: la razón va en una línea")
    if err:
        return err
    for g in grupos(eventos):
        valores = {json.dumps(tabla[i]["desde"]) for i in g}
        if len(valores) > 1:
            pares = ", ".join("%s=%s" % (i, tabla[i]["desde"]) for i in g)
            err.append(f"cadena con años distintos (se quitaría a medias): {pares}")
    return err


def desde_por_id(clasif: dict) -> dict:
    """{id: año} de los eventos con «desde» (los atemporales no van): lo que se copia a indice.json."""
    return {i: c["desde"] for i, c in clasif["eventos"].items() if c["desde"] is not None}


def quitados(desde: dict, anio: int) -> list:
    """Ids que se quitan en un gobierno que empieza en `anio` (misma regla que Epoca.a_escenario)."""
    return [i for i, d in desde.items() if d > anio]


def autoprueba(clasif: dict, eventos: list) -> list:
    """Pruebas negativas: una cadena partida, un año fuera de rango, un evento sin clasificar y uno que sobra deben dar error."""
    fallos = []
    g = grupos(eventos)
    if not g:
        return ["autoprueba: no se encontraron cadenas en data/eventos.json"]
    casos = {
        "cadena partida": lambda t: t[g[0][0]].update(desde=(t[g[0][0]]["desde"] or ANIO_MIN) + 1),
        "año fuera de rango": lambda t: t[eventos[0]["id"]].update(desde=1200),
        "año que no es entero": lambda t: t[eventos[0]["id"]].update(desde="1990"),
        "sin razón": lambda t: t[eventos[0]["id"]].update(razon=""),
        "evento sin clasificar": lambda t: t.pop(eventos[0]["id"]),
        "evento que sobra": lambda t: t.update(evt_no_existe={"desde": None, "razon": "x"}),
    }
    for nombre, romper in casos.items():
        c = json.loads(json.dumps(clasif))
        romper(c["eventos"])
        if not revisar(c, eventos):
            fallos.append(f"autoprueba: no se detecta «{nombre}»")
    return fallos


def verificar() -> int:
    clasif = leer(CLASIFICACION)
    eventos = eventos_juego()
    err = revisar(clasif, eventos) + autoprueba(clasif, eventos)
    ind = leer(INDICE) if INDICE.exists() else {}
    copia = ind.get("escenario", {}).get("eventos_genericos", {}).get("desde")
    if not err and copia != desde_por_id(clasif):
        err.append("data/epocas/indice.json › escenario.eventos_genericos no coincide con la clasificación: corre tools/importar_epocas.py")
    for x in err:
        print("ERROR:", x)
    if not err:
        d = desde_por_id(clasif)
        print(f"OK: {len(eventos)} eventos genéricos clasificados ({len(eventos) - len(d)} atemporales), {len(grupos(eventos))} cadenas enteras, "
              f"copia en indice.json al día")
    return 1 if err else 0


def volcar() -> int:
    for e in eventos_juego():
        ops = " / ".join(o.get("texto", "") for o in e.get("opciones", []))
        print(f"{e['id']} | {e['tipo']} | {e['etapa']} | {e['titulo']} | {e['descripcion']} | {ops}")
    return 0


def resumen() -> int:
    clasif = leer(CLASIFICACION)
    d = desde_por_id(clasif)
    total = len(clasif["eventos"])
    print(f"{total} eventos; atemporales: {total - len(d)}")
    for a in REFERENCIAS:
        q = quitados(d, a)
        print(f"gobierno de {a}: se quitan {len(q)}, quedan {total - len(q)}")
    return 0


if __name__ == "__main__":
    if "--volcar" in sys.argv:
        sys.exit(volcar())
    if "--resumen" in sys.argv:
        sys.exit(resumen())
    sys.exit(verificar())
