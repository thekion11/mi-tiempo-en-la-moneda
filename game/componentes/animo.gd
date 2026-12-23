class_name Animo
extends RefCounted
## Ánimo de un personaje según la partida: lee `motor.estado.extra["personajes"][clave]["animo"]` (lo escribe la simulación) y lo
## vuelve una de las expresiones de RostroPixel (neutral, contento, molesto, preocupado). Sin partida, sin la clave o con un valor
## desconocido, «neutral». El motor es el de la pantalla principal (/root/Main) o el que fije una prueba con `usar`. Solo lectura.

static var _motor: WeakRef = null


## Fija el motor que se consulta (pruebas y capturas); null vuelve a buscar el de /root/Main.
static func usar(m: MotorTurno) -> void:
	_motor = weakref(m) if m != null else null


## Motor de la partida en curso (null si no hay).
static func motor() -> MotorTurno:
	if _motor != null:
		var m: Variant = _motor.get_ref()
		if m is MotorTurno:
			return m
	var arbol := Engine.get_main_loop() as SceneTree
	if arbol == null or arbol.root == null:
		return null
	var main := arbol.root.get_node_or_null("Main")
	if main == null:
		return null
	var mm: Variant = main.get("motor")
	return mm if mm is MotorTurno else null


## Expresión del primer personaje de `claves` que tenga ánimo en la partida (o «neutral»).
static func de(claves: Array) -> String:
	var m := motor()
	if m == null or m.estado == null:
		return "neutral"
	var pj: Variant = m.estado.extra.get("personajes", {})
	if not pj is Dictionary:
		return "neutral"
	for k in claves:
		var clave := String(k)
		if clave == "" or not (pj as Dictionary).has(clave):
			continue
		var v: Variant = (pj as Dictionary)[clave]
		var a: Variant = (v as Dictionary).get("animo", "neutral") if v is Dictionary else v
		return RostroPixel.expresion(String(a))
	return "neutral"


## Nombre del personaje del jugador en la partida (o el de su partido; "" sin partida): la semilla de su cara, la misma en su ficha
## y en la televisión.
static func nombre_jugador() -> String:
	var m := motor()
	if m == null or m.estado == null:
		return ""
	var esc_n := EscenarioModos.nombre_jugador(m.estado.partido)  # §FD, «Jugar como»: el gobernante de la época, si su nombre es utilizable
	if esc_n != "":
		return esc_n
	var pj: Dictionary = m.mod.personaje.personaje() if m.mod != null and m.mod.personaje != null else {}
	var n := String(pj.get("nombre", ""))
	return n if n != "" else String(m.estado.partido.get("nombre", ""))
