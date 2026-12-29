"""Campo «apoyo_inicial» de un escenario (sim/escenario_apoyo.gd › EscenarioApoyo; semana del 29-dic-2026, ítem 64): mismas reglas que
GDScript, para tools/validar_escenarios.py. Sale de ese archivo para que quede bajo el tope de 450 líneas."""


def errores(a, final: dict, leyes: dict, err: list) -> None:
    """«apoyo_inicial» (sim/escenario_apoyo.gd › EscenarioApoyo): {id de partido del escenario: puntos}, con la satisfacción inicial
    (leyes.json › coalicion.satisfaccion_inicial) más los puntos entre 0 y 100."""
    if a is None:
        return
    if not isinstance(a, dict):
        err.append("«apoyo_inicial» debe ser un objeto")
        return
    s0 = float(leyes["coalicion"]["satisfaccion_inicial"])
    for pid, v in a.items():
        if pid not in final:
            err.append(f"«apoyo_inicial»: «{pid}» no es un partido del escenario")
        elif not (isinstance(v, (int, float)) and not isinstance(v, bool)) or not 0 <= s0 + v <= 100:
            err.append(f"«apoyo_inicial» de «{pid}» va de {-round(s0)} a {round(100 - s0)}")


def autoprueba(validar, base: dict, args: tuple) -> list:
    """Casos malos y buenos de «apoyo_inicial» (como tests/test_epocas_apoyo.gd)."""
    pid = base["partidos"]["agregar"][0]["id"] if base.get("partidos", {}).get("agregar") else next(p["id"] for p in args[1] if p["id"] not in base.get("partidos", {}).get("quitar", []))
    malos = [{"apoyo_inicial": []}, {"apoyo_inicial": {"nadie": 5}}, {"apoyo_inicial": {pid: "5"}}, {"apoyo_inicial": {pid: True}},
             {"apoyo_inicial": {pid: float("nan")}}, {"apoyo_inicial": {pid: 1000}}, {"apoyo_inicial": {pid: -1000}}]
    fallos = [f"autoprueba de apoyo_inicial: {str(c)[:80]} no se rechaza" for c in malos if not validar(dict(base, **c), *args)]
    for c in ({"apoyo_inicial": {}}, {"apoyo_inicial": {pid: 8}}, {"apoyo_inicial": {pid: -8.5}}):
        err = validar(dict(base, **c), *args)
        if err:
            fallos.append(f"autoprueba de apoyo_inicial: {str(c)[:80]} se rechaza: {err}")
    return fallos
