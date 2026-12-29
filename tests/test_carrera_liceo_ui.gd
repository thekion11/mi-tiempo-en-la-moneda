extends SceneTree
## §R24 «Carrera desde el liceo», interfaz (punto 7 del diseño): desde la afiliación se elige «Desde el liceo, a los 14 años» y el tipo
## de liceo; se juega con toques toda la etapa (infancia, situaciones, preguntas con su explicación, centro de estudiantes, PAES,
## graduación y anuario) hasta «Cumplir 18 años» y la Carrera de siempre; cada acción queda guardada y «Continuar» la reproduce exacta;
## «Tu historia» tiene el capítulo «Antes de los 18». Todo cabe a 390 px con zonas táctiles de 44 px, también con «Texto grande» y en
## inglés.

var _fallos := 0
var _pantallas := 0


func _check(c: bool, msg: String) -> void:
	if not c:
		print("FALLO CARRERA LICEO UI: ", msg)
		_fallos += 1


func _init() -> void:
	_correr.call_deferred()


func _cuadros(n: int) -> void:
	for i in range(n):
		await process_frame


func _cabe(raiz: Node, ctx: String) -> void:
	## Botones de al menos 44 px y nada visible que se salga de los 390 px de ancho.
	_pantallas += 1
	for n in raiz.find_children("*", "Control", true, false):
		var c := n as Control
		if not c.is_visible_in_tree() or c is ScrollContainer or c is ScrollBar:
			continue
		var r := c.get_global_rect()
		if c is Button:
			_check(r.size.y >= 44.0 - 0.5 and r.size.x >= 44.0 - 0.5, "%s: «%s» mide al menos 44 px (%s)" % [ctx, c.name, r.size])
		if c is Button or c is Label:
			_check(r.position.x >= -0.5 and r.end.x <= 390.5, "%s: «%s» cabe en 390 px (%s · %s)" % [ctx, c.name, r, (c as Label).text.left(40) if c is Label else (c as Button).text.left(40)])


func _tocar(p: Node, nombre: String) -> bool:
	var b := p.find_child(nombre, true, false) as Button
	if b == null or b.disabled:
		return false
	b.pressed.emit()
	return true


func _cita(p: PantallaCarrera, vistas: Dictionary, clave: String, ctx: String) -> void:
	## La nota al pie nombra instituciones de verdad (no queda «Fuente: » vacía).
	var l := p.find_child("Fuente", true, false) as Label
	var de := l.text.get_slice(": ", 1).split(";") if l != null else PackedStringArray([""])
	_check(not Array(de).any(func(x: String) -> bool: return x.strip_edges().length() < 5), "%s: %s sin institución: %s" % [ctx, clave, l.text if l != null else "no está"])
	vistas[clave] = true


func _correr() -> void:
	Movimiento.forzado = 0
	Tutorial.marcar_visto()
	var main: Node = load("res://game/main.tscn").instantiate()
	root.add_child(main)
	await _cuadros(2)
	for modo in [["es", false], ["es", true], ["en", false], ["en", true]]:
		Idioma.aplicar(String(modo[0]))
		Ajustes.texto_grande = bool(modo[1])
		await _jugar(main, "%s%s" % [modo[0], " grande" if modo[1] else ""])
	Ajustes.texto_grande = false
	Idioma.aplicar("es")
	await _convertida(main)
	print("test_carrera_liceo_ui: %d pantallas revisadas" % _pantallas)
	print("test_carrera_liceo_ui: ", "OK" if _fallos == 0 else "FALLO (%d)" % _fallos)
	quit(1 if _fallos > 0 else 0)


func _jugar(main: Node, ctx: String) -> void:
	FlujoCarrera.borrar(Ajustes.ranura)
	var ruta := FlujoCarrera.ruta(Ajustes.ranura)
	main.mostrar_afiliacion()
	await _cuadros(3)
	_check(_tocar(main._pantalla, "ModoCarrera"), "%s: la afiliación ofrece el modo carrera" % ctx)
	await _cuadros(3)
	var p: PantallaCarrera = main._pantalla
	_check(p.find_child("Desde_liceo", true, false) != null and p.find_child("Desde_adulto", true, false) != null, "%s: el inicio ofrece las dos puertas" % ctx)
	_tocar(p, "Desde_liceo")
	await _cuadros(2)
	_check(p.find_child("Tipo_tp", true, false) != null, "%s: con el liceo aparece el tipo de liceo" % ctx)
	_tocar(p, "Tipo_tp")
	await _cuadros(2)
	_cabe(p, ctx + " inicio")
	if Idioma.ingles():  # textos de data/carrera_liceo.json › textos: claves con puntos, traducidas por la capa de datos
		_check(Idioma.t(p._pie.text) == "Start at 14" and Idioma.t(CarreraLiceoUI.tx("cabecera")) != CarreraLiceoUI.cat()["textos"]["cabecera"], "%s: el liceo está en inglés (%s)" % [ctx, Idioma.t(p._pie.text)])
	p._nombre.text = "Javiera Contreras"
	p._pie.pressed.emit()
	await _cuadros(3)
	_check(p.vida != null and CarreraLiceo.en_liceo(p.vida) and String(p.vida.st["liceo"]["tipo"]) == "tp", "%s: «Empezar a los 14 años» crea la vida en un liceo técnico" % ctx)
	_check(FileAccess.file_exists(ruta), "%s: la vida queda guardada" % ctx)
	var vistas := {}
	var guardia := 0
	while CarreraLiceo.en_liceo(p.vida) or p.anuario:
		guardia += 1
		if guardia > 160:
			_check(false, "%s: el liceo no terminó con toques (%s)" % [ctx, CarreraLiceo.pendiente(p.vida)])
			break
		var pend := CarreraLiceo.pendiente(p.vida) if not p.anuario else "anuario"
		if not vistas.has(pend):
			vistas[pend] = true
			_cabe(p, "%s %s" % [ctx, pend])
		if pend != "" and pend != "anuario":
			_check(p._pie.disabled, "%s: con «%s» pendiente el pie no avanza" % [ctx, pend])
		match pend:
			"infancia", "evento":
				_tocar(p, "Opcion_%d" % (guardia % 3))
			"pregunta":
				if not _tocar(p, "Respuesta_%d" % (guardia % 4)):
					_tocar(p, "Saltar")
			"ceal":
				_tocar(p, "Ceal_postular")
				await _cuadros(1)
				_tocar(p, "Propuesta_goteras")
				await _cuadros(1)
				_tocar(p, "Gesto_salas")
				await _cuadros(1)
				_cabe(p, ctx + " campaña del centro de estudiantes")
				_tocar(p, "CealVotar")
			"paes":
				if not _tocar(p, "Electiva_ciencias"):
					if (p.vida.st["liceo"]["paes"]["resp"] as Dictionary).size() >= 4:
						_tocar(p, "Saltar")
					else:
						_tocar(p, "Respuesta_%d" % (guardia % 4))
			"graduacion":
				_tocar(p, "Graduacion_0")
			_:
				if not vistas.has("explicacion") and p.find_child("Explicacion", true, false) != null:
					vistas["explicacion"] = true
					_cabe(p, ctx + " explicación")
				if p.find_child("Fuente", true, false) != null and p.find_child("Explicacion", true, false) != null:
					_cita(p, vistas, "fuente", ctx)
				if not vistas.has("resultado") and p.find_child("PaesPostulacion", true, false) != null:
					vistas["resultado"] = true
					_cabe(p, ctx + " resultado de la PAES")
					_cita(p, vistas, "fuente de la PAES", ctx)
				_tocar(p, "Foco_estudiar" if guardia % 2 == 0 else "Foco_debate")
				await _cuadros(1)
				p._pie.pressed.emit()
		await _cuadros(2)
	for k in ["infancia", "evento", "pregunta", "ceal", "paes", "graduacion", "anuario", "explicacion", "fuente", "resultado", "fuente de la PAES"]:
		_check(vistas.has(k), "%s: se vio «%s»" % [ctx, k])
	_check(not CarreraLiceo.en_liceo(p.vida) and int(p.vida.st["t"]) == 0 and p.vida.edad() == 18, "%s: «Cumplir 18 años» abre la Carrera de siempre" % ctx)
	_check(p.find_child("Pestana_vida", true, false) != null and p.find_child("Hoja_estudios", true, false) != null, "%s: a los 18, la pantalla de la vida adulta" % ctx)
	_cabe(p, ctx + " 18 años")
	var g: Variant = JSON.parse_string(FileAccess.get_file_as_string(ruta))
	_check(g is Dictionary and (g["entradas"] as Array).size() == p.vida.entradas.size() and int(g["version"]) == 5, "%s: cada toque quedó guardado (versión 5)" % ctx)
	var antes := Huella.sha(p.vida.st)
	main.mostrar_menu()
	await _cuadros(2)
	_check(FlujoCarrera.continuar(main), "%s: «Continuar» abre la carrera" % ctx)
	await _cuadros(3)
	var q: PantallaCarrera = main._pantalla
	_check(q.vida != null and Huella.sha(q.vida.st) == antes, "%s: «Continuar» reproduce la vida exacta" % ctx)
	q._pestana = "historia"
	q.redibujar()
	await _cuadros(2)
	var caps: Array = q._cuerpo.get_children().filter(func(n: Node) -> bool: return n is Label).map(func(l: Label) -> String: return l.text).filter(func(t: String) -> bool: return not t.contains("·"))
	_check(caps.has(Idioma.t("Antes de los 18")), "%s: «Tu historia» tiene el capítulo «Antes de los 18» (%s)" % [ctx, caps])
	_cabe(q, ctx + " historia")
	if Idioma.ingles():
		_check(caps.has("Before 18") or caps.has("Before turning 18"), "%s: el capítulo está en inglés (%s)" % [ctx, caps])
	main.mostrar_menu()
	await _cuadros(2)
	FlujoCarrera.borrar(Ajustes.ranura)


func _convertida(main: Node) -> void:
	## «Continuar» con una carrera guardada a medias en la versión 3 (otros datos): se convierte, se guarda con la huella nueva y avisa.
	var ruta := FlujoCarrera.ruta(Ajustes.ranura)
	DirAccess.copy_absolute(ProjectSettings.globalize_path("res://tests/fixtures/carrera_v3.json"), ProjectSettings.globalize_path(ruta))
	main.mostrar_menu()
	await _cuadros(2)
	_check(FlujoCarrera.continuar(main), "«Continuar» con una carrera de la versión 3")
	await _cuadros(3)
	var q: Variant = main._pantalla
	_check(q is PantallaCarrera and q.vida != null, "la carrera de la versión 3 se abre convertida, no se descarta")
	var g: Variant = Datos.leer_json(ruta)
	_check(g is Dictionary and String(g["huella"]) == FlujoCarrera.huella(main.datos), "queda guardada con la huella nueva")
	_check(FileAccess.file_exists("user://carrera_version_anterior.json"), "la de antes queda de respaldo")
	main.mostrar_menu()
	await _cuadros(2)
	FlujoCarrera.borrar(Ajustes.ranura)

