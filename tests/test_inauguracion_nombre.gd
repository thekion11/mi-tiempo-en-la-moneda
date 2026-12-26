extends SceneTree
## La inauguración usa el nombre que quedó (cartas ciudadanas «nombres», docs/DECISIONES.md › «Inauguraciones con detalle»): si tú o
## los vecinos le pusieron nombre a un lugar, la primera obra de su familia que se termina en esa región después lo lleva en el título
## de la ceremonia; la siguiente obra igual, otra región, otra familia o una obra terminada antes de nombrarlo, no.

var _fallos := 0


func _check(c: bool, msg: String) -> void:
	if not c:
		print("FALLO: ", msg)
		_fallos += 1


func _init() -> void:
	_correr.call_deferred()


func _terminar(m: MotorTurno, id: String, nombre: String, region: String) -> Dictionary:
	var o := {"id": id, "nombre": nombre, "region": region, "dias_totales": 70, "retrasos": 0}
	m.estado.obras_terminadas.append(o)
	m.estado.registrar_accion("obra_terminada", {"obra": id, "nombre": nombre, "retrasos": 0}, true)
	return o


func _correr() -> void:
	Idioma.aplicar("es")
	var d := Datos.cargar_todo()
	var m := AyudaV2.gobierno(d, 20261224)
	for i in 3:
		if m.mod.ciudadanos.activo():
			break
		m.terminar_turno()
	_check(m.mod.ciudadanos.activo(), "las cartas ciudadanas están activas en gobierno")
	var ficha := m.mod.ciudadanos.ficha("nombres", "hospital_angol")
	_check((ficha.get("familias", []) as Array).has("hospital"), "el hospital de Angol es de la familia hospital")
	var antes := _terminar(m, "o_antes", "Hospital de Angol", "araucania")
	var sem := m.eventos.semana_abs() + 1
	m.estado.turno_actual += 1  # el nombre se pone una semana después de esa obra
	(m.estado.extra[VozCiudadana.MODULO]["nom"] as Array).append({"id": "hospital_angol", "k": 0, "nombre": "", "sem": sem})
	var otra_region := _terminar(m, "o_otra", "Hospital de Temuco", "biobio")
	var otra_familia := _terminar(m, "o_escuela", "Liceo de Angol", "araucania")
	var la_obra := _terminar(m, "o_hosp", "Hospital de Angol", "araucania")
	var segunda := _terminar(m, "o_hosp2", "Hospital de Traiguén", "araucania")
	_check(FamiliaObra.de(la_obra, m) == "hospital" and FamiliaObra.de(otra_familia, m) != "hospital", "las obras de prueba caen en su familia")
	var esperado := TextosCiudadanos.nombre_puesto(m, "hospital_angol", 0, "")
	_check(esperado != "", "la opción elegida tiene nombre")
	_check(TextosCiudadanos.nombre_de_obra(m, la_obra) == esperado, "la primera obra de la familia en la región lleva el nombre (%s)" % TextosCiudadanos.nombre_de_obra(m, la_obra))
	_check(TextosCiudadanos.nombre_de_obra(m, segunda) == "", "la segunda obra igual no lo repite")
	_check(TextosCiudadanos.nombre_de_obra(m, antes) == "", "una obra terminada antes de nombrar el lugar no lo lleva")
	_check(TextosCiudadanos.nombre_de_obra(m, otra_region) == "" and TextosCiudadanos.nombre_de_obra(m, otra_familia) == "", "otra región u otra familia, sin nombre")
	# El nombre que escribe el jugador también sirve, y la ceremonia lo pone en el título.
	(m.estado.extra[VozCiudadana.MODULO]["nom"] as Array).append({"id": "plaza_puerto", "k": -1, "nombre": "Plaza Rayuela", "sem": sem})
	var plaza := _terminar(m, "o_plaza", "Parque urbano de Valparaíso", "valparaiso")
	_check(FamiliaObra.de(plaza, m) == "parque" and TextosCiudadanos.nombre_de_obra(m, plaza) == "Plaza Rayuela", "el nombre escrito por el jugador sirve igual")
	var c := Inauguracion.crear(m, la_obra)
	root.add_child(c)
	await process_frame
	var tit := c.find_child("TituloInauguracion", true, false) as Label
	_check(tit != null and tit.text == "«%s»" % esperado, "el título de la ceremonia es el nombre que quedó (%s)" % (tit.text if tit != null else "sin título"))
	c.queue_free()
	var c2 := Inauguracion.crear(m, segunda)
	root.add_child(c2)
	await process_frame
	var tit2 := c2.find_child("TituloInauguracion", true, false) as Label
	_check(tit2 != null and tit2.text == "Hospital de Traiguén", "sin nombre, el título es el de la obra")
	c2.queue_free()
	await process_frame
	m.cerrar()
	print("PRUEBA DEL NOMBRE EN LA INAUGURACIÓN ", "SUPERADA" if _fallos == 0 else "CON FALLOS")
	quit(1 if _fallos > 0 else 0)
