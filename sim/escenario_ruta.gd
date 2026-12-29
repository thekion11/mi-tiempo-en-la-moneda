class_name EscenarioRuta
extends RefCounted
## Camino inicial de la Hoja de ruta (semana del 29-dic-2026, ítem 69: «un escenario no fija su camino de la Hoja de ruta»; docs/ESCENARIOS.md ›
## «Camino de la Hoja de ruta»). Campo opcional de la raíz de un escenario: `"camino_ruta": "<id>"`, uno de los cuatro caminos que se
## excluyen (data/leyes.json › hoja_de_ruta.caminos con tipo «camino»: estado, emprende, regiones, acuerdo; no una rama abierta).
## - En el primer gobierno de la partida (estado.ciclo 1, el del escenario) la Hoja de ruta parte con ese camino ya elegido: los otros tres
##   quedan cerrados y el jugador empieza su primer paso cuando se abre (semana_apertura), como si lo hubiera elegido. Puede cambiarlo una
##   vez, con el costo de siempre (HojaDeRuta.cambiar). Los gobiernos siguientes eligen libres, como en una partida normal.
## - Sin el campo, todo igual que antes: HojaDeRuta._nuevo recibe "" y la huella, el oro y el replay no cambian.
## - Viaja en partido.escenario: el replay y la instantánea parten igual. Sin azar. En una época (calendario propio o id «ep_») la Hoja de
##   ruta está apagada y el campo no hace nada; la política lo rechaza en una época (con «calendario» o id «ep_», como HojaDeRuta.historico)
##   para no prometer lo que no pasa.
## Seguridad (sin reglas.json): texto y un camino que existe con tipo «camino». tools/validar_escenarios_ruta.py aplica las mismas reglas.

const CAMPO := "camino_ruta"
const TIPO := "camino"
const PRIMER_CICLO := 1  # el gobierno del escenario (como EscenarioLegitimidad y EscenarioFinales)


static func forma_valida(e: Dictionary) -> bool:
	## Tipo del campo (la usa Escenario.forma_valida, que no tiene los catálogos).
	return not e.has(CAMPO) or e[CAMPO] is String


static func caminos(cfg: Dictionary) -> Array[String]:
	## Ids de los caminos que se excluyen, en el orden de los datos (hoja_de_ruta de leyes.json).
	var res: Array[String] = []
	var cam: Dictionary = cfg.get("caminos", {})
	for c in cam:
		if String((cam[c] as Dictionary).get("tipo", "")) == TIPO:
			res.append(String(c))
	return res


static func errores(e: Dictionary, datos: Dictionary, out: Array[String], politica: bool) -> void:
	## Errores del campo (ver la cabecera: seguridad siempre; con `politica`, además, que no venga en una época).
	if not e.has(CAMPO):
		return
	var validos := caminos((datos.get("leyes", {}) as Dictionary).get("hoja_de_ruta", {}))
	if not (e[CAMPO] is String) or not validos.has(String(e[CAMPO])):
		out.append("«camino_ruta» va como uno de los caminos de la Hoja de ruta («%s»)." % "», «".join(validos))
	elif politica and (e.has(EscenarioCalendario.CAMPO) or String(e.get("id", "")).begins_with(Epoca.PREFIJO)):
		out.append("«camino_ruta» no sirve en una época (con «calendario» o id «ep_»): la Hoja de ruta está apagada.")


static func inicial(m: MotorTurno, cfg: Dictionary) -> String:
	## Camino con que parte el árbol del gobierno en curso: el del escenario en el primer gobierno, si existe; si no, "" (elige el jugador).
	if m.estado.ciclo != PRIMER_CICLO:
		return ""
	var esc: Variant = m.estado.partido.get("escenario")
	if not Escenario.hay(esc) or not ((esc as Dictionary).get(CAMPO) is String):
		return ""
	var c := String((esc as Dictionary)[CAMPO])
	return c if caminos(cfg).has(c) else ""
