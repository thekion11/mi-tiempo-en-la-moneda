"""Campo «camino_ruta» de un escenario (sim/escenario_ruta.gd › EscenarioRuta; docs/ESCENARIOS.md › «Camino de la Hoja de ruta»): mismas
reglas que GDScript, para tools/validar_escenarios.py. "camino_ruta": "<id>", uno de los caminos que se excluyen de la Hoja de ruta
(leyes.json › hoja_de_ruta.caminos con tipo «camino»), no una rama abierta. Con la política, además, no va en una época, con «calendario» o id
«ep_» (la Hoja de ruta está apagada, como HojaDeRuta.historico)."""

CAMPO = "camino_ruta"  # = EscenarioRuta.CAMPO
TIPO = "camino"  # = EscenarioRuta.TIPO
PREFIJO_EPOCA = "ep_"  # = Epoca.PREFIJO (id de una época importada)


def caminos(leyes: dict) -> list:
    """Ids de los caminos que se excluyen, en el orden de los datos (EscenarioRuta.caminos)."""
    return [c for c, v in leyes.get("hoja_de_ruta", {}).get("caminos", {}).items() if v.get("tipo") == TIPO]


def errores(e: dict, leyes: dict, err: list) -> None:
    """Errores del campo «camino_ruta» (la herramienta valida siempre con la política)."""
    if CAMPO not in e:
        return
    validos = caminos(leyes)
    if not isinstance(e[CAMPO], str) or e[CAMPO] not in validos:
        err.append("«camino_ruta» va como uno de los caminos de la Hoja de ruta («" + "», «".join(validos) + "»)")
    elif "calendario" in e or (isinstance(e.get("id"), str) and e["id"].startswith(PREFIJO_EPOCA)):
        err.append("«camino_ruta» no sirve en una época (con «calendario» o id «ep_»): la Hoja de ruta está apagada")


def autoprueba(validar, base: dict, args: tuple) -> list:
    """Casos malos y buenos del campo «camino_ruta» (como tests/test_escenario_ruta.gd)."""
    leyes = args[5]
    validos = caminos(leyes)
    ramas = [c for c, v in leyes["hoja_de_ruta"]["caminos"].items() if v.get("tipo") != TIPO]
    malos = [{CAMPO: "nada"}, {CAMPO: 3}, {CAMPO: None}, {CAMPO: ["estado"]}, {CAMPO: ""}, {CAMPO: ramas[0]},
             {CAMPO: validos[0], "calendario": {"inicio_mandato": "1990-03-11"}}, {CAMPO: validos[0], "id": PREFIJO_EPOCA + "prueba"}]
    buenos = [{CAMPO: c} for c in validos]
    fallos = []
    if len(validos) != 4:
        fallos.append(f"autoprueba de camino_ruta: se esperaban 4 caminos y hay {len(validos)}")
    for c in malos:
        if not validar(dict(base, **c), *args):
            fallos.append(f"autoprueba de camino_ruta: {str(c)[:80]} no se rechaza")
    for c in buenos:
        err = validar(dict(base, **c), *args)
        if err:
            fallos.append(f"autoprueba de camino_ruta: {str(c)[:80]} se rechaza: {err}")
    return fallos
