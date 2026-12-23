extends SceneTree
## Personajes de pixel art y diálogo con ellos (PersonajePixel, DialogoPersonaje, Elenco): mismo nombre, mismo personaje;
## nombres distintos casi siempre se ven distintos; todos los roles y emociones se dibujan; el diálogo avanza con toques
## (completa la línea y luego pasa), muestra las opciones tras la última línea, la opción corre su acción y se emite
## `cerrado`; las tarjetas miden al menos Tema.TACTIL; «Saltar» va a las opciones o cierra; Atrás cierra.

var _fallos := 0


func _check(c: bool, msg: String) -> void:
	if not c:
		print("FALLO: ", msg)
		_fallos += 1


func _init() -> void:
	_correr.call_deferred()


func _pixel(nombre: String, rol: String = "") -> PersonajePixel:
	var p := PersonajePixel.new()
	p.nombre = nombre
	p.rol = rol
	return p


func _probar_pixel() -> void:
	var a := _pixel("Macarena Lillo", "hacienda")
	var b := _pixel("Macarena Lillo", "hacienda")
	_check(a.cuadricula() == b.cuadricula(), "mismo nombre y rol dan la misma cuadrícula")
	_check(a.colores() == b.colores(), "mismo nombre da los mismos colores")
	_check(a.cuadricula().size() == PersonajePixel.FILAS and (a.cuadricula()[0] as Array).size() == PersonajePixel.COLUMNAS,
		"la cuadrícula mide %d × %d" % [PersonajePixel.FILAS, PersonajePixel.COLUMNAS])
	var nombres := ["Ana Rojas", "Pedro Soto", "Lucía Paz", "Tomás Vera", "Inés Mella", "Raúl Cid", "Sofía Ugarte", "Martín Leal",
		"Carla Ríos", "Diego Lagos", "Elena Toro", "Felipe Aros"]
	var distintas := {}
	var peinados := {}
	for n in nombres:
		var p := _pixel(n)
		distintas[str(p.cuadricula()) + str(p.colores())] = true
		peinados[p.peinado_actual()] = true
		p.free()
	_check(distintas.size() >= nombres.size() - 2, "nombres distintos casi siempre se ven distintos (%d de %d)" % [distintas.size(), nombres.size()])
	_check(peinados.size() >= 3, "la semilla reparte varios peinados (%d)" % peinados.size())
	for k in range(PersonajePixel.PEINADOS.size()):
		var p := _pixel("Prueba")
		p.peinado = k
		_check(p.peinado_actual() == PersonajePixel.PEINADOS[k], "peinado forzado %s" % PersonajePixel.PEINADOS[k])
		p.free()
	var sin_rol := a.cuadricula()
	a.rol = ""
	_check(a.cuadricula() != sin_rol, "el rol agrega un accesorio a la cuadrícula")
	var con_cara := a.cuadricula()
	a.emocion("feliz")
	_check(a.emocion_actual() == "contento" and a.cuadricula() != con_cara, "«feliz» es la expresión contento y cambia la cara")
	a.emocion("preocupado")
	_check(a.cuadricula() != con_cara, "la emoción preocupada cambia la cara")
	a.emocion("molesto")
	_check(a.emocion_actual() == "molesto" and a.cuadricula() != con_cara, "la emoción molesta cambia la cara")
	a.emocion("rara")
	_check(a.emocion_actual() == "neutral", "una emoción desconocida vuelve a neutral")
	var cerrada := a.cuadricula()
	a.hablando = true
	a.hablando = false
	_check(a.cuadricula() == cerrada, "al dejar de hablar la boca queda cerrada")
	a.free()
	b.free()
	var capa := Control.new()
	capa.size = Vector2(390, 844)
	root.add_child(capa)
	for rol in PersonajePixel.ROLES + ["desconocido"]:
		var p := _pixel("Rol " + rol, rol)
		capa.add_child(p)
		_check(p.custom_minimum_size == Vector2(PersonajePixel.COLUMNAS * 5, PersonajePixel.FILAS * 5), "%s mide 160 × 180 con escala 5" % rol)
		p.escala = 3
		_check(p.custom_minimum_size.x == PersonajePixel.COLUMNAS * 3, "%s cambia de escala" % rol)
	await process_frame
	await process_frame
	capa.queue_free()
	for rol in Elenco.roles():
		var f := Elenco.de(rol)
		_check(not String(f["nombre"]).is_empty() and not String(f["cargo"]).is_empty(), "el elenco tiene nombre y cargo para %s" % rol)
		_check(String(f["rol"]) in PersonajePixel.ROLES, "el rol de %s tiene accesorio" % rol)
	var real := Elenco.con_nombre("hacienda", "Pat Fuentes")
	_check(real["nombre"] == "Pat Fuentes" and real["cargo"] == "Ministerio de Hacienda", "con_nombre usa el nombre real y un cargo sin género")
	_check(Elenco.con_nombre("hacienda", "  ") == Elenco.de("hacienda"), "con_nombre sin nombre devuelve la ficha por omisión")
	_check(Elenco.de("nada")["rol"] == "ministro", "un rol desconocido da un asesor genérico")


func _lineas() -> Array:
	return [Elenco.linea("asistente", "Hola. Esta semana tienes tres pendientes."),
		Elenco.linea("hacienda", "La caja fiscal está justa: cuidado con los gastos nuevos."),
		Elenco.linea("asistente", "¿Qué hacemos primero?")]


func _tocar_pantalla(d: Control) -> void:
	var ev := InputEventMouseButton.new()
	ev.button_index = MOUSE_BUTTON_LEFT
	ev.pressed = false
	ev.position = Vector2(20, 300)
	d._gui_input(ev)


func _pasar(d: DialogoPersonaje) -> void:
	if d.escribiendo():
		d.tocar()  # completa la línea
	d.tocar()  # pasa a la siguiente


func _probar_dialogo(capa: Control, animado: bool) -> void:
	Movimiento.forzado = 1 if animado else 0
	var corrio := [0]
	var cerro := [0]
	var ops := [{"texto": "Revisar el presupuesto", "detalle": "Hacienda te resume la caja.", "accion": func() -> void: corrio[0] += 1},
		{"texto": "Hablar con la prensa", "accion": func() -> void: corrio[0] += 10},
		{"texto": "Más tarde"}]
	var d := DialogoPersonaje.abrir(capa, _lineas(), ops)
	d.cerrado.connect(func() -> void: cerro[0] += 1)
	await process_frame
	_check(d.linea_actual() == 0, "empieza en la primera línea")
	_check(d.personaje().nombre == Elenco.de("asistente")["nombre"], "habla la asistente")
	if animado:
		_check(d.escribiendo(), "con animaciones la línea se escribe letra a letra")
		_check(d.personaje().hablando, "el personaje mueve la boca mientras se escribe")
		_tocar_pantalla(d)
		_check(not d.escribiendo() and d.linea_actual() == 0, "el primer toque completa la línea sin pasar")
		_check(not d.personaje().hablando, "con la línea completa la boca se detiene")
	else:
		_check(not d.escribiendo(), "sin animaciones la línea sale entera")
	_tocar_pantalla(d)
	_check(d.linea_actual() == 1, "el toque siguiente pasa a la segunda línea")
	_check(d.personaje().rol == "hacienda", "la segunda línea la dice Hacienda")
	var lado_a := (d.get_node("Personaje0") as Control).visible
	var lado_b := (d.get_node("Personaje1") as Control).visible
	_check(lado_a and lado_b, "dos hablantes quedan a ambos lados")
	_pasar(d)
	_check(d.linea_actual() == 2, "llega a la última línea")
	_pasar(d)
	_check(d.con_opciones(), "tras la última línea aparecen las opciones")
	await process_frame
	await process_frame
	var botones := d.find_children("Opcion*", "Button", true, false)
	_check(botones.size() == 3, "hay una tarjeta por opción (%d)" % botones.size())
	for b in botones:
		var t := (b as Button).size
		_check(t.y >= Tema.TACTIL - 0.5 and t.x >= Tema.TACTIL - 0.5, "la tarjeta %s mide al menos %d px (%s)" % [b.name, int(Tema.TACTIL), t])
	var sc := d.get_node("Opciones") as Control
	_check(sc.get_global_rect().end.y <= (d.get_node("Burbuja") as Control).get_global_rect().position.y + 0.5, "las opciones quedan sobre la burbuja")
	_check(sc.get_global_rect().position.y >= 0.0, "las opciones caben en la pantalla")
	d.tocar()
	_check(d.con_opciones() and cerro[0] == 0, "tocar la pantalla con opciones no cierra")
	(botones[0] as Button).pressed.emit()
	_check(corrio[0] == 1, "la opción corre su acción")
	_check(cerro[0] == 1, "elegir una opción cierra y emite «cerrado»")
	await process_frame
	_check(not is_instance_valid(d), "el diálogo se libera al cerrar")


func _probar_saltar(capa: Control) -> void:
	Movimiento.forzado = 1
	var cerro := [0]
	var d := DialogoPersonaje.abrir(capa, _lineas())
	d.cerrado.connect(func() -> void: cerro[0] += 1)
	(d.find_child("Saltar", true, false) as Button).pressed.emit()
	_check(cerro[0] == 1, "«Saltar» sin opciones cierra")
	var corrio := [0]
	var d2 := DialogoPersonaje.abrir(capa, _lineas(), [{"texto": "Bien", "accion": func() -> void: corrio[0] += 1}])
	d2.saltar()
	_check(d2.con_opciones() and d2.linea_actual() == 2 and not d2.escribiendo(), "«Saltar» con opciones va a la última línea y a las opciones")
	_check((d2.find_child("Saltar", true, false) as Button).text == "Cerrar", "con opciones a la vista «Saltar» pasa a «Cerrar»")
	d2.saltar()
	_check(corrio[0] == 0 and d2.is_queued_for_deletion(), "«Cerrar» cierra sin elegir")
	var d3 := DialogoPersonaje.abrir(capa, _lineas())
	var cerro3 := [0]
	d3.cerrado.connect(func() -> void: cerro3[0] += 1)
	(d3.get_meta("atras") as Callable).call()
	(d3.get_meta("atras") as Callable).call()
	_check(cerro3[0] == 1, "Atrás cierra una sola vez")
	var d4 := DialogoPersonaje.abrir(capa, [])
	_check(d4.is_queued_for_deletion(), "sin líneas ni opciones se cierra solo")
	var d5 := DialogoPersonaje.abrir(capa, [], [{"texto": "Única"}])
	_check(d5.con_opciones(), "sin líneas y con opciones muestra las opciones")
	d5.elegir(0)
	_check(d5.is_queued_for_deletion(), "una opción sin acción igual cierra")
	Ajustes.reducir = true
	var d6 := DialogoPersonaje.abrir(capa, _lineas())
	_check(not d6.escribiendo(), "con «Reducir movimiento» el texto sale entero")
	d6.cerrar()
	Ajustes.reducir = false
	await process_frame


func _probar_tamanos() -> void:
	for tam in [Vector2(390, 844), Vector2(360, 640), Vector2(1280, 720)]:
		var capa := Control.new()
		capa.size = tam
		root.add_child(capa)
		var d := DialogoPersonaje.abrir(capa, _lineas(), [{"texto": "A"}, {"texto": "B"}, {"texto": "C"}, {"texto": "D"}, {"texto": "E", "detalle": "Quinta"}])
		d.saltar()
		await process_frame
		await process_frame
		var r := Rect2(Vector2.ZERO, tam)
		for n in ["Burbuja", "Personaje0", "Saltar", "Opciones"]:
			var c := d.find_child(n, true, false) as Control
			var g := c.get_global_rect()
			_check(r.grow(1.0).encloses(g), "%s cabe en %s (%s)" % [n, tam, g])
		var burbuja := (d.get_node("Burbuja") as Control).get_global_rect()
		var pers := (d.get_node("Personaje0") as Control).get_global_rect()
		_check(burbuja.end.y <= pers.position.y + 1.0, "la burbuja queda sobre el personaje en %s" % tam)
		_check(burbuja.size.x <= DialogoPersonaje.ANCHO_MAX + 0.5, "la burbuja no pasa de su ancho máximo en %s" % tam)
		var sb := (d.find_child("Saltar", true, false) as Control).get_global_rect()
		_check(burbuja.encloses(sb), "§R13: «Saltar» va dentro de la burbuja en %s" % tam)
		_check((d.find_child("Saltar", true, false) as Control).size.y >= Tema.TACTIL - 0.5, "«Saltar» mide al menos %d px (%s; la burbuja entra con una escala breve)" % [int(Tema.TACTIL), sb])
		var sc := d.get_node("Opciones") as ScrollContainer
		_check(sc.get_global_rect().end.y <= sb.position.y + 0.5, "las opciones no tapan «Saltar» en %s" % tam)
		d.cerrar()
		capa.queue_free()
		await process_frame


func _correr() -> void:
	await _probar_pixel()
	var capa := Control.new()
	capa.size = Vector2(390, 844)
	root.add_child(capa)
	await _probar_dialogo(capa, false)
	await _probar_dialogo(capa, true)
	await _probar_saltar(capa)
	await _probar_tamanos()
	Movimiento.forzado = -1
	capa.queue_free()
	if _fallos == 0:
		print("PERSONAJES OK")
	quit(1 if _fallos > 0 else 0)
