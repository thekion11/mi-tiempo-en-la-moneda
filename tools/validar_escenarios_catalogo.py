#!/usr/bin/env python3
"""Campos de un escenario que cambian el catálogo de eventos del juego (sim/escenario_eventos.gd › EscenarioEventos; docs/ESCENARIOS.md y
docs/EPOCAS.md): «quitar_eventos» (lista de ids del juego, sin repetir, a lo más tantos como eventos tiene el juego) y «mover_eventos»
({id de un evento programado del juego que no se quita: día de 1 al largo de su etapa}; un evento al azar de gobierno también: su día es el
primero en que puede salir, repaso conjunto 2, R1). Mismas reglas que GDScript, para
tools/validar_escenarios.py (que lo importa; se separó por el límite de 450 líneas). `juego` es validar_escenarios.catalogo_juego().
"""
from validar_escenarios_modos import dias_etapa


def quitar(e: dict, juego: dict, err: list) -> None:
    """«quitar_eventos»: lista de ids de eventos del juego, sin repetir; su largo queda acotado por el catálogo (la Colonia quita 269)."""
    if "quitar_eventos" not in e:
        return
    q = e["quitar_eventos"]
    if not isinstance(q, list):
        err.append("«quitar_eventos» debe ser una lista de ids de eventos del juego")
        return
    if len(q) > len(juego["ids"]):
        err.append(f"«quitar_eventos» trae {len(q)} eventos y el juego tiene {len(juego['ids'])}")
        return
    vistos: set = set()
    for x in q:
        if not isinstance(x, str) or x not in juego["ids"] or x in vistos:
            err.append(f"no se puede quitar el evento «{x}»: no es un evento del juego o está repetido")
            return
        vistos.add(x)


def mover(e: dict, leyes: dict, juego: dict, err: list) -> None:
    """«mover_eventos»: {id: día} con eventos programados del juego que no se quitan y días dentro de la etapa de cada uno."""
    if "mover_eventos" not in e:
        return
    m = e["mover_eventos"]
    if not isinstance(m, dict):
        err.append("«mover_eventos» debe ser un objeto {id de un evento del juego: día}")
        return
    if len(m) > len(juego["ids"]):
        err.append(f"«mover_eventos» trae {len(m)} eventos y el juego tiene {len(juego['ids'])}")
        return
    q = e.get("quitar_eventos")
    quitados = {x for x in q if isinstance(x, str)} if isinstance(q, list) else set()
    for k, d in m.items():
        tipo, etapa = juego["tipos"].get(k, (None, None))
        if not (tipo == "programado" or (tipo == "aleatorio_semilla" and etapa == "gobierno")) or k in quitados:
            err.append(f"no se puede mover el evento «{k}»: no es un evento programado o al azar de gobierno del juego, o se quita")
            return
        dur = dias_etapa(leyes, etapa)
        entero = isinstance(d, int) and not isinstance(d, bool) or (isinstance(d, float) and d.is_integer())
        if not entero or not 1 <= d <= dur:
            err.append(f"«mover_eventos»: el día del evento «{k}» va de 1 a {dur}")
            return


def autoprueba(validar, base: dict, args: tuple) -> list:
    """Casos malos y buenos de «quitar_eventos» y «mover_eventos» (como tests/test_epocas_calendario.gd y tests/test_epocas_fechas.gd)."""
    leyes, juego = args[5], args[6]
    ids = sorted(juego["ids"])
    prog = sorted(i for i, (t, et) in juego["tipos"].items() if t == "programado" and et == "gobierno")
    alea = next(i for i, (t, _et) in sorted(juego["tipos"].items()) if t == "cadena")
    azar = next(i for i, (t, et) in sorted(juego["tipos"].items()) if t == "aleatorio_semilla" and et == "gobierno")
    dur = dias_etapa(leyes, "gobierno")
    malos = [{"quitar_eventos": "x"}, {"quitar_eventos": ["evt_no_existe"]}, {"quitar_eventos": [ids[0], ids[0]]}, {"quitar_eventos": [3]},
             {"quitar_eventos": ids + [ids[0]]}, {"mover_eventos": []}, {"mover_eventos": {"evt_no_existe": 10}}, {"mover_eventos": {alea: 10}},
             {"mover_eventos": {"esc_x": 10}}, {"mover_eventos": {prog[0]: 0}}, {"mover_eventos": {prog[0]: dur + 1}}, {"mover_eventos": {prog[0]: 2.5}},
             {"mover_eventos": {prog[0]: "10"}}, {"mover_eventos": {prog[0]: True}}, {"mover_eventos": {prog[0]: 10}, "quitar_eventos": [prog[0]]}]
    buenos = [{"quitar_eventos": [ids[0]]}, {"quitar_eventos": ids}, {"mover_eventos": {prog[0]: 1, prog[1]: dur}}, {"mover_eventos": {prog[0]: 10.0}}, {"mover_eventos": {azar: 60}}]
    fallos = []
    for c in malos:
        if not validar(dict(base, **c), *args):
            fallos.append(f"autoprueba de catálogo: {str(c)[:80]} no se rechaza")
    for c in buenos:
        err = validar(dict(base, **c), *args)
        if err:
            fallos.append(f"autoprueba de catálogo: {str(c)[:80]} se rechaza: {err}")
    return fallos
