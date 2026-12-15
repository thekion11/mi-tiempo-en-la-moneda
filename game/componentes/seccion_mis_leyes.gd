class_name SeccionMisLeyes
extends RefCounted
## §FB, pestaña Congreso: presidencias ficticias de cada cámara (#100), «Mis leyes» con su número ficticio (#113) y los proyectos que
## cayeron con su razón y la espera para volver a presentarlos (#96 y #112, Art. 68 CPR). Solo lectura: los datos salen de RegistroLeyes.


static func presidencias(motor: MotorTurno) -> Control:
	## «Presidencia de la Cámara: … · Presidencia del Senado: …», rotuladas como nombres ficticios; null si no hay nombres en los datos.
	var p := RegistroLeyes.presidentes(motor)
	if String(p["camara"]) == "" and String(p["senado"]) == "":
		return null
	var nombres: Dictionary = motor.catalogo_leyes["congreso"]["nombres"]
	return FilasUI.nota(Idioma.t("Presidencia de la %s: %s\nPresidencia del %s: %s\n(nombres ficticios)") % [Idioma.t(String(nombres["camara"])), String(p["camara"]), Idioma.t(String(nombres["senado"])), String(p["senado"])])


static func crear(motor: MotorTurno) -> Control:
	## Dos listas plegables: las leyes aprobadas y los proyectos que cayeron. null si no hay ninguna de las dos.
	var leyes := RegistroLeyes.aprobadas(motor)
	var caidas := RegistroLeyes.caidas(motor)
	if leyes.is_empty() and caidas.is_empty():
		return null
	var col := FilasUI.col(8)
	if not leyes.is_empty():
		var filas: Array[String] = []
		for l in leyes:
			filas.append(Idioma.t("%s · %s · semana %d") % [String(l["rotulo"]), String(l["titulo"]), int(l["turno"])])
		col.add_child(_plegable(Idioma.t("Mis leyes (%d)") % leyes.size(), filas, Idioma.t("Números de ley ficticios, en el orden en que se aprobaron. Mantén presionada una ley para ver su carta."), "MisLeyes",
				leyes.map(func(l: Dictionary) -> String: return String(l["carta_id"])), motor))
	if not caidas.is_empty():
		var filas2: Array[String] = []
		for c in caidas:
			var t := Idioma.t("%s · semana %d · %s") % [String(c["titulo"]), int(c["turno"]), String(c["texto"])]
			if int(c["semanas_espera"]) > 0:
				t += ". " + RegistroLeyes.aviso_espera(motor, String(c["carta_id"])) + "."
			filas2.append(t)
		col.add_child(_plegable(Idioma.t("Proyectos que cayeron (%d)") % caidas.size(), filas2, Idioma.t("La razón de cada caída. Un proyecto desechado en la cámara de origen no puede renovarse sino después de un año (Art. 68 de la Constitución)."), "ProyectosCaidos",
				caidas.map(func(c: Dictionary) -> String: return String(c["carta_id"])), motor))
	return col


static func _plegable(titulo: String, filas: Array[String], nota: String, nombre: String, ids: Array = [], motor: MotorTurno = null) -> Control:
	## `ids`: la carta de cada fila (#24: mantener el dedo sobre la fila muestra su ficha ampliada).
	var caja := FilasUI.col(6)
	caja.name = nombre
	var lista := FilasUI.col(6)
	lista.visible = false
	var b := Tema.boton_secundario("%s  ›" % titulo, Tema.CREMA, Tema.TACTIL)
	b.name = "Boton" + nombre
	b.alignment = HORIZONTAL_ALIGNMENT_LEFT
	b.pressed.connect(func() -> void:
		if lista.get_child_count() == 0:  # se arma al abrirla la primera vez
			lista.add_child(FilasUI.nota(nota))
			for k in range(filas.size()):
				var l := Tema.etiqueta(filas[k], 12, Tema.TEXTO)
				if motor != null and k < ids.size() and motor._cartas_por_id.has(String(ids[k])):
					PulsacionLarga.enganchar(l, motor._cartas_por_id[String(ids[k])], motor)
				lista.add_child(l)
		lista.visible = not lista.visible
		b.text = (Idioma.t("%s  ·  ocultar") if lista.visible else "%s  ›") % titulo)
	caja.add_child(b)
	caja.add_child(lista)
	return caja
