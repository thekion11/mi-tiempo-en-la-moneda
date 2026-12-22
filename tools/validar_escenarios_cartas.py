#!/usr/bin/env python3
"""Campo «quitar_cartas» de un escenario (sim/escenario_cartas.gd › EscenarioCartas; docs/ESCENARIOS.md y docs/EPOCAS.md, «Mazo por
época»): lista de ids de cartas del juego, sin repetir, a lo más tantas como cartas tiene el juego, que deje el piso del mazo: al menos
`mano.tamano` cartas de uso libre (no únicas y sin condición de evento, caja o meta) de las categorías de `gabinete.categorias_siempre`
(con sus alias) en cada año del mandato, y otras tantas de la oposición. Mismas reglas y mensajes que GDScript, para
tools/validar_escenarios.py (que lo importa; se separó por el límite de 450 líneas). `juego` es validar_escenarios.catalogo_juego().
"""
TIPOS_REALES = {"proyecto_publico", "proyecto_de_ley", "reforma_constitucional", "propuesta_constitucional"}  # = IndicesCartas.TIPOS_REALES
RARAS = ("evento", "fiscal_min", "meta")
OPOSICION = "oposicion"


def libre(c: dict) -> bool:
    """= EscenarioCartas.libre: carta no única (sin ley, obra, propuesta del Comité ni tipo real) y sin condiciones raras."""
    if c.get("unica") or (c.get("requisitos") or {}).get("ley") is not None or "obra" in c or c.get("abre_propuesta_comite") is not None \
            or (c.get("meta") or {}).get("tipo") in TIPOS_REALES:
        return False
    d = c.get("disponibilidad")
    return not isinstance(d, dict) or all(d.get(k) is None for k in RARAS)


def pozos(c: dict, leyes: dict) -> list:
    """= EscenarioCartas._pozos: años del mandato en que la carta circula con cualquier gabinete, o [0] si es de la oposición."""
    if not libre(c):
        return []
    cat = c.get("categoria", "")
    if cat == OPOSICION:
        return [0]
    gab = leyes["gabinete"]
    if gab["categorias_alias"].get(cat, cat) not in gab["categorias_siempre"]:
        return []
    d = c.get("disponibilidad") if isinstance(c.get("disponibilidad"), dict) else {}
    return [a for a in range(1, int(gab["anios_mandato"]) + 1)
            if (d.get("anio_desde") is None or a >= int(d["anio_desde"])) and (d.get("anio_hasta") is None or a <= int(d["anio_hasta"]))]


def faltan(cartas: list, leyes: dict, quitar: list) -> list:
    """= EscenarioCartas.faltan: [[año (0 = oposición), cartas que quedan, mínimo]] de los pozos bajo el piso."""
    minimo = int(leyes["mano"]["tamano"])
    fuera = {str(x) for x in quitar}
    cuenta: dict = {}
    for c in cartas:
        if c["id"] not in fuera:
            for p in pozos(c, leyes):
                cuenta[p] = cuenta.get(p, 0) + 1
    orden = list(range(1, int(leyes["gabinete"]["anios_mandato"]) + 1)) + [0]
    return [[p, cuenta.get(p, 0), minimo] for p in orden if cuenta.get(p, 0) < minimo]


def quitar(e: dict, leyes: dict, juego: dict, err: list) -> None:
    """«quitar_cartas»: ids de cartas del juego, sin repetir, acotada por el catálogo, y el piso del mazo."""
    if "quitar_cartas" not in e:
        return
    q = e["quitar_cartas"]
    if not isinstance(q, list):
        err.append("«quitar_cartas» debe ser una lista de ids de cartas del juego")
        return
    cartas = juego["cartas"]
    if len(q) > len(cartas):
        err.append(f"«quitar_cartas» trae {len(q)} cartas y el juego tiene {len(cartas)}")
        return
    ids = {c["id"] for c in cartas}
    vistos: set = set()
    for x in q:
        if not isinstance(x, str) or x not in ids or x in vistos:
            err.append(f"no se puede quitar la carta «{x}»: no es una carta del juego o está repetida")
            return
        vistos.add(x)
    for p, n, minimo in faltan(cartas, leyes, q):
        err.append(f"«quitar_cartas» deja {n} cartas siempre disponibles para el año {p} del mandato y la mano necesita {minimo}" if p
                   else f"«quitar_cartas» deja {n} cartas para la oposición y la mano necesita {minimo}")


def autoprueba(validar, base: dict, args: tuple) -> list:
    """Casos malos y buenos de «quitar_cartas» (como tests/test_epocas_mazo.gd)."""
    leyes, juego = args[5], args[6]
    cartas = juego["cartas"]
    ids = [c["id"] for c in cartas]
    reales = [c["id"] for c in cartas if not libre(c)]
    libres_pol = [c["id"] for c in cartas if pozos(c, leyes) and 0 not in pozos(c, leyes)]
    opo = [c["id"] for c in cartas if 0 in pozos(c, leyes)]
    malos = [{"quitar_cartas": "x"}, {"quitar_cartas": {"a": 1}}, {"quitar_cartas": ["carta_que_no_existe"]}, {"quitar_cartas": [ids[0], ids[0]]},
             {"quitar_cartas": [3]}, {"quitar_cartas": [None]}, {"quitar_cartas": ids + [ids[0]]}, {"quitar_cartas": ids},
             {"quitar_cartas": libres_pol}, {"quitar_cartas": opo}, {"quitar_cartas": libres_pol[:-int(leyes["mano"]["tamano"]) + 1]}]
    buenos = [{"quitar_cartas": []}, {"quitar_cartas": [reales[0]]}, {"quitar_cartas": reales},
              {"quitar_cartas": libres_pol[:-int(leyes["mano"]["tamano"])]}]
    fallos = []
    for c in malos:
        if not validar(dict(base, **c), *args):
            fallos.append(f"autoprueba de cartas: {str(c)[:80]} no se rechaza")
    for c in buenos:
        err = validar(dict(base, **c), *args)
        if err:
            fallos.append(f"autoprueba de cartas: {str(c)[:80]} se rechaza: {err[:2]}")
    return fallos
