"""Pruebas negativas de los eventos de escenario y del calendario de las épocas (como tests/test_epocas_eventos.gd), para
tools/validar_escenarios.py (separadas por el tope de 450 líneas de tools/check_limits.py; ronda 2)."""
import json

from validar_escenarios_modos import dias_etapa


def autoprueba(validar, data_dir, reglas: dict, coalicion: list, ministros: list, regiones: set, leyes: dict, juego: dict) -> list:
    """Pruebas negativas de los eventos de escenario (como tests/test_epocas_eventos.gd): cada caso debe dar al menos un error."""
    base = json.loads((data_dir / "escenarios" / "chile_2025.json").read_text(encoding="utf-8"))
    ev = {"id": "esc_x", "tipo": "programado", "etapa": "gobierno", "dia_objetivo": 10, "titulo": "Hecho", "descripcion": "Algo pasa.",
          "opciones": [{"texto": "Sí", "efectos": [{"ind": "capital", "delta": 2}]}], "historia": "Pasó.", "meta": {"fecha_real": "1990-01-01"}}
    opc = lambda efs: {"opciones": [{"texto": "a", "efectos": efs}]}  # noqa: E731
    sin_ops = {k: v for k, v in ev.items() if k != "opciones"}
    casos = [{}, {"id": "evt_x"}, {"id": "esc_"}, {"tipo": "aleatorio_semilla"}, {"etapa": "colonia"}, {"dia_objetivo": 0}, {"dia_objetivo": 99999},
             {"dia_objetivo": 2.5}, {"titulo": 3}, {"titulo": "<b>x</b>"}, {"historia": "x" * 400}, {"opciones": []}, opc([{"ind": "suerte", "delta": 1}]),
             opc([{"ind": "capital", "delta": 9}]), opc([{"ind": "capital", "delta": 1, "region": "maule"}]), {"votacion": {"tipo_ley": "simple"}},
             {"plazo": {"semanas": 2}}, {"meta": {"fecha_real": "ayer"}}, {"hora_etiqueta": "25h"}, {"familia": "magia"},
             # tipos que antes rompían el validador (TypeError: unhashable) y un delta NaN que antes pasaba
             {"etapa": ["gobierno"]}, {"familia": ["politica"]}, opc([{"ind": ["capital"], "delta": 1}]), opc([{"ind": "capital", "delta": float("nan")}]),
             opc([{"ind": "capital", "delta": float("inf")}]),
             # efectos base con opciones (no se aplicarían), aviso de memoria con opciones o efectos, «memoria» que no es booleano
             {"efectos_base": [{"ind": "capital", "delta": 1}]}, {"memoria": True}, {"memoria": "si"},
             # día fuera de su etapa: la campaña (con segunda vuelta) y la previa son más cortas que el mandato
             {"etapa": "campana", "dia_objetivo": dias_etapa(leyes, "campana") + 1}, {"etapa": "previa", "dia_objetivo": dias_etapa(leyes, "previa") + 1}]
    buenos = [dict(sin_ops, memoria=True, efectos_base=[]), dict(ev, efectos_base=[]), dict(ev, etapa="campana", dia_objetivo=dias_etapa(leyes, "campana"))]
    fallos = []
    for i, c in enumerate(casos):
        e = json.loads(json.dumps(base))
        e["eventos"] = [dict(ev, **c)]
        err = validar(e, reglas, coalicion, ministros, regiones, leyes["hemiciclo"], leyes, juego)
        if (i == 0) == bool(err):  # el primero es el evento bien formado: no debe dar errores
            fallos.append(f"autoprueba de eventos: {c} {'no se rechaza' if i else 'se rechaza: ' + str(err)}")
    # calendario (épocas, bloque 3): malos y buenos (quitar_eventos y mover_eventos: validar_escenarios_catalogo.autoprueba)
    un_id = sorted(juego["ids"])[0]
    malos_raiz = [{"calendario": "1990-03-11"}, {"calendario": {}},
                  {"calendario": {"inicio_mandato": "1990-02-30"}},
                  {"calendario": {"inicio_mandato": "1990-3-11"}}, {"calendario": {"inicio_mandato": "1500-03-11"}},
                  {"calendario": {"inicio_mandato": "2030-03-11"}}, {"calendario": {"inicio_mandato": "1990-03-11", "fin": "1994-03-11"}},
                  {"calendario": {"inicio_mandato": 1990}}, {"calendario": {"inicio_mandato": "1000-03-11"}}]
    for c in malos_raiz:
        e = dict(json.loads(json.dumps(base)), **c)
        if not validar(e, reglas, coalicion, ministros, regiones, leyes["hemiciclo"], leyes, juego):
            fallos.append(f"autoprueba de épocas: {str(c)[:80]} no se rechaza")
    for c in ({"quitar_eventos": [un_id]}, {"calendario": {"inicio_mandato": "1541-06-11"}}, {"calendario": {"inicio_mandato": leyes["calendario"]["fecha_inicio_mandato"]}}):
        e = dict(json.loads(json.dumps(base)), **c)
        err = validar(e, reglas, coalicion, ministros, regiones, leyes["hemiciclo"], leyes, juego)
        if err:
            fallos.append(f"autoprueba de épocas: {c} se rechaza: {err}")
    for b in buenos:  # aviso de memoria sin opciones, efectos base vacíos con opciones y el último día de la campaña: pasan
        e = json.loads(json.dumps(base))
        e["eventos"] = [b]
        err = validar(e, reglas, coalicion, ministros, regiones, leyes["hemiciclo"], leyes, juego)
        if err:
            fallos.append(f"autoprueba de eventos: {b} se rechaza: {err}")
    return fallos
