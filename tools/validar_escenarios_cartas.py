#!/usr/bin/env python3
"""Mazo de un escenario (sim/escenario_cartas.gd › EscenarioCartas; docs/ESCENARIOS.md y docs/EPOCAS.md, «Mazo por época»): uno de dos
campos, nunca los dos. «quitar_cartas»: ids de cartas del juego que no entran en la partida. «conservar_cartas»: ids de las únicas cartas
del juego que entran (lista blanca; Epoca.a_escenario escribe la más corta de las dos). Cada lista: ids de cartas del juego, sin repetir,
a lo más tantas como cartas tiene el juego. Lo que queda debe dejar el piso del mazo: al menos `mano.tamano` cartas de uso libre (no únicas
y sin condición de evento, caja o meta) de las categorías de `gabinete.categorias_siempre` (con sus alias), que no sean de gasto
(costo fiscal bajo `mano.sin_caja.costo_minimo`: sin caja se pueden saltar), en cada año del mandato, y otras tantas de la oposición que
circulen el año 1. Mismas reglas y mensajes que GDScript, para tools/validar_escenarios.py (que lo importa; se separó por el límite de
450 líneas). `juego` es validar_escenarios.catalogo_juego().
"""
import validar_escenarios_cartas_propias as propias  # «cartas»: cartas propias del escenario (cuentan para el piso)

TIPOS_REALES = {"proyecto_publico", "proyecto_de_ley", "reforma_constitucional", "propuesta_constitucional"}  # = IndicesCartas.TIPOS_REALES
RARAS = ("evento", "fiscal_min", "meta")
OPOSICION = "oposicion"
CAMPO = "quitar_cartas"
CONSERVAR = "conservar_cartas"


def libre(c: dict) -> bool:
    """= EscenarioCartas.libre: carta no única (sin ley, obra, propuesta del Comité ni tipo real) y sin condiciones raras."""
    if c.get("unica") or (c.get("requisitos") or {}).get("ley") is not None or "obra" in c or c.get("abre_propuesta_comite") is not None \
            or (c.get("meta") or {}).get("tipo") in TIPOS_REALES:
        return False
    d = c.get("disponibilidad")
    return not isinstance(d, dict) or all(d.get(k) is None for k in RARAS)


def costo_fiscal(c: dict) -> float:
    """= MotorLegal.costo_fiscal de los efectos de la carta: la suma de sus deltas negativos de «fiscal»."""
    return sum(-float(ef["delta"]) for ef in c.get("efectos", []) if ef["ind"] == "fiscal" and float(ef["delta"]) < 0.0)


def gasto(c: dict, leyes: dict) -> bool:
    """= EscenarioCartas._gasto: ¿la puede saltar el robo sin caja (MotorMazo._omitir_caja: costo fiscal no menor que costo_minimo)?"""
    sc = leyes["mano"].get("sin_caja")
    return bool(sc) and not costo_fiscal(c) < float(sc["costo_minimo"])


def _en_anio(d: dict, a: int) -> bool:
    return (d.get("anio_desde") is None or a >= int(d["anio_desde"])) and (d.get("anio_hasta") is None or a <= int(d["anio_hasta"]))


def pozos(c: dict, leyes: dict) -> list:
    """= EscenarioCartas._pozos: años del mandato en que la carta circula con cualquier gabinete y no es de gasto, o [0] si es de la
    oposición y circula el año 1."""
    if not libre(c):
        return []
    cat = c.get("categoria", "")
    d = c.get("disponibilidad") if isinstance(c.get("disponibilidad"), dict) else {}
    if cat == OPOSICION:
        return [0] if _en_anio(d, 1) else []
    gab = leyes["gabinete"]
    if gab["categorias_alias"].get(cat, cat) not in gab["categorias_siempre"] or gasto(c, leyes):
        return []
    return [a for a in range(1, int(gab["anios_mandato"]) + 1) if _en_anio(d, a)]


def faltan(cartas: list, leyes: dict, quitar, extra=()) -> list:
    """= EscenarioCartas.faltan: [[año (0 = oposición), cartas que quedan, mínimo]] de los pozos bajo el piso; `extra`, los pozos de las
    cartas propias del escenario (validar_escenarios_cartas_propias.pozos)."""
    minimo = int(leyes["mano"]["tamano"])
    fuera = {str(x) for x in quitar}
    cuenta: dict = {}
    for c in cartas:
        if c["id"] not in fuera:
            for p in pozos(c, leyes):
                cuenta[p] = cuenta.get(p, 0) + 1
    for ps in extra:
        for p in ps:
            cuenta[p] = cuenta.get(p, 0) + 1
    orden = list(range(1, int(leyes["gabinete"]["anios_mandato"]) + 1)) + [0]
    return [[p, cuenta.get(p, 0), minimo] for p in orden if cuenta.get(p, 0) < minimo]


def quitadas(e: dict, cartas: list) -> list:
    """= EscenarioCartas.quitadas: ids de las cartas que el escenario deja fuera, en el orden del catálogo."""
    if CONSERVAR in e:
        dentro = {str(x) for x in e[CONSERVAR]}
        return [c["id"] for c in cartas if c["id"] not in dentro]
    fuera = {str(x) for x in e.get(CAMPO, [])}
    return [c["id"] for c in cartas if c["id"] in fuera]


def quitar(e: dict, leyes: dict, juego: dict, err: list, reglas: dict = None, texto=None) -> None:
    """«quitar_cartas» o «conservar_cartas»: uno solo, ids de cartas del juego, sin repetir, acotada por el catálogo, y el piso del mazo.
    Con `reglas` y `texto` (validar_escenarios._texto), antes las cartas propias («cartas»), que si son válidas cuentan para el piso."""
    extra = propias.pozos(e, leyes, pozos) if reglas is not None and propias.errores(e, reglas, leyes, juego, texto, err) else []
    if CAMPO not in e and CONSERVAR not in e:
        return
    if CAMPO in e and CONSERVAR in e:
        err.append("«quitar_cartas» y «conservar_cartas» no pueden ir juntos: usa uno solo")
        return
    campo = CAMPO if CAMPO in e else CONSERVAR
    verbo = "quitar" if campo == CAMPO else "conservar"
    q = e[campo]
    if not isinstance(q, list):
        err.append(f"«{campo}» debe ser una lista de ids de cartas del juego")
        return
    cartas = juego["cartas"]
    if len(q) > len(cartas):
        err.append(f"«{campo}» trae {len(q)} cartas y el juego tiene {len(cartas)}")
        return
    ids = {c["id"] for c in cartas}
    vistos: set = set()
    for x in q:
        if not isinstance(x, str) or x not in ids or x in vistos:
            err.append(f"no se puede {verbo} la carta «{x}»: no es una carta del juego o está repetida")
            return
        vistos.add(x)
    for p, n, minimo in faltan(cartas, leyes, quitadas(e, cartas), extra):
        err.append(f"«{campo}» deja {n} cartas siempre disponibles para el año {p} del mandato y la mano necesita {minimo}" if p
                   else f"«{campo}» deja {n} cartas para la oposición y la mano necesita {minimo}")


def autoprueba(validar, base: dict, args: tuple) -> list:
    """Casos malos y buenos de «quitar_cartas» y «conservar_cartas» (como tests/test_epocas_mazo.gd)."""
    leyes, juego = args[5], args[6]
    cartas = juego["cartas"]
    tamano = int(leyes["mano"]["tamano"])
    ids = [c["id"] for c in cartas]
    reales = [c["id"] for c in cartas if not libre(c)]
    libres_pol = [c["id"] for c in cartas if pozos(c, leyes) and 0 not in pozos(c, leyes)]
    opo = [c["id"] for c in cartas if 0 in pozos(c, leyes)]
    gastos = [c["id"] for c in cartas if libre(c) and c.get("categoria") != OPOSICION and gasto(c, leyes)]
    malos = [{CAMPO: "x"}, {CAMPO: {"a": 1}}, {CAMPO: ["carta_que_no_existe"]}, {CAMPO: [ids[0], ids[0]]},
             {CAMPO: [3]}, {CAMPO: [None]}, {CAMPO: ids + [ids[0]]}, {CAMPO: ids},
             {CAMPO: libres_pol}, {CAMPO: opo}, {CAMPO: libres_pol[:-tamano + 1]},
             {CONSERVAR: "x"}, {CONSERVAR: ["carta_que_no_existe"]}, {CONSERVAR: [opo[0], opo[0]]}, {CONSERVAR: []},
             {CONSERVAR: opo}, {CONSERVAR: libres_pol}, {CONSERVAR: ids + [ids[0]]}, {CONSERVAR: libres_pol + opo[:tamano - 1]},
             {CONSERVAR: libres_pol[:tamano - 1] + gastos + opo},  # las de gasto no cuentan para el piso
             {CAMPO: [], CONSERVAR: ids}]
    opo_propia = dict(propias.carta_ejemplo(), id="esc_c_opo", categoria=OPOSICION)  # una carta propia de la oposición llena su pozo
    malos.append({CONSERVAR: libres_pol + opo[:tamano - 1], "cartas": [dict(opo_propia, requisitos={"ley": "ley_simple", "quorum": "ley_simple"})]})
    buenos = [{CAMPO: []}, {CAMPO: [reales[0]]}, {CAMPO: reales}, {CAMPO: libres_pol[:-tamano]},
              {CONSERVAR: ids}, {CONSERVAR: libres_pol + opo}, {CONSERVAR: libres_pol[-tamano:] + opo[:tamano]},
              {CONSERVAR: libres_pol + opo[:tamano - 1], "cartas": [opo_propia]}]
    fallos = []
    for c in malos:
        if not validar(dict(base, **c), *args):
            fallos.append(f"autoprueba de cartas: {str(c)[:80]} no se rechaza")
    for c in buenos:
        err = validar(dict(base, **c), *args)
        if err:
            fallos.append(f"autoprueba de cartas: {str(c)[:80]} se rechaza: {err[:2]}")
    if sorted(quitadas({CONSERVAR: ids[3:]}, cartas)) != sorted(ids[:3]) or quitadas({CAMPO: ids[:3]}, cartas) != ids[:3]:
        fallos.append("autoprueba de cartas: quitadas no da el complemento de conservar_cartas")
    return fallos + propias.autoprueba(validar, base, args)
