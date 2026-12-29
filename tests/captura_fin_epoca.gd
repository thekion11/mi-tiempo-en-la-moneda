extends SceneTree
## Capturas de la pantalla final de dos gobiernos de época (repaso 2 del 28-dic-2026, G-G3; tests/test_fin_epoca.gd): Hurtado de
## Mendoza al cerrar en 1561 y el golpe de 1973 con Allende, y en cada una «Jugar el gobierno siguiente» a la vista y con su hoja abierta
## (_siguiente, _siguiente_hoja). Herramienta de revisión visual, no una prueba.
## Uso: XDG_DATA_HOME=$(mktemp -d) xvfb-run -a godot --path . --rendering-method gl_compatibility --resolution 390x844 -s tests/captura_fin_epoca.gd -- /tmp/capturas
## (en horizontal: --resolution 1280x720 y «horizontal» después de la carpeta; en inglés, «en» al final: las capturas llevan «_en»).

var _dir := "/tmp"
var _sufijo := "390"
var _ingles := false


func _init() -> void:
	var a := OS.get_cmdline_user_args()
	if a.size() > 0:
		_dir = a[0]
	Disposicion.escritorio = a.size() > 1 and a[1] == "horizontal"
	_sufijo = "1280" if Disposicion.escritorio else "390"
	_ingles = a.has("en")
	if _ingles:
		_sufijo += "_en"
	_correr.call_deferred()


func _guardar(nombre: String) -> void:
	for i in range(4):
		await process_frame
	await create_timer(Movimiento.ENFASIS + 1.2 + CinematicaLegado.DURACION_COMPLETA + 1.0).timeout  # revisor: esperar la cinemática del legado (9,5 s)
	root.get_texture().get_image().save_png("%s/%s_%s.png" % [_dir, nombre, _sufijo])
	print("captura ", nombre)


func _foto(nombre: String) -> void:
	for i in range(8):
		await process_frame
	await create_timer(Movimiento.ENFASIS + 0.5).timeout
	root.get_texture().get_image().save_png("%s/%s_%s.png" % [_dir, nombre, _sufijo])
	print("captura ", nombre)


func _motor(datos: Dictionary, gob: String) -> MotorTurno:
	var respuestas: Array[Dictionary] = []
	for p in datos["ideologia"]["preguntas"]:
		respuestas.append(p["opciones"][1])
	var partido := GeneradorPartido.construir_partido("Partido Prueba", "PRU", "metropolitana", respuestas, datos["ideologia"])
	partido["escenario"] = Epoca.a_escenario(datos, Epoca.epoca_de(gob), gob)
	var m := Partida.crear(datos, 13, partido)
	m.elegir_gabinete(m.estado.gabinete.duplicate())
	return m


func _mostrar(datos: Dictionary, m: MotorTurno, nombre: String) -> void:
	var fin := PantallaFin.new()
	fin.motor = m
	fin.datos = datos
	root.add_child(fin)
	fin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	await _guardar(nombre)
	var js := fin.find_child("JugarSiguiente", true, false) as Button  # «Jugar el gobierno siguiente» (semana del 29-dic, ítem 10)
	if js != null:
		var sc: Node = js.get_parent()
		while sc != null and not (sc is ScrollContainer):
			sc = sc.get_parent()
		if sc != null:
			(sc as ScrollContainer).ensure_control_visible(js)
		await _foto(nombre + "_siguiente")
		js.pressed.emit()
		await _foto(nombre + "_siguiente_hoja")
	fin.queue_free()
	await process_frame


func _correr() -> void:
	var main: Node = load("res://game/main.tscn").instantiate()  # arma el lienzo (vertical u horizontal) como en el juego
	root.add_child(main)
	await process_frame
	Idioma.aplicar("en" if _ingles else "es")  # Main aplica el idioma de Ajustes (o el del sistema) al arrancar
	var datos: Dictionary = main.datos
	var h := _motor(datos, "gob_hurtado_1557")
	var rng := RandomNumberGenerator.new()
	rng.seed = 13
	while h.estado.etapa in MotorTurno.ETAPAS_JUEGO:
		Bots.jugar_turno(h, "experto", rng)
		h.terminar_turno()
	await _mostrar(datos, h, "fin_epoca_1561")
	var a := _motor(datos, "gob_allende_1970")
	var f: Dictionary = EscenarioFinales.de(a.estado.partido["escenario"])[0]
	a.estado.turno_actual = EscenarioFinales.semana_de(a, f)
	for s in f["si"]:
		a.estado.indicadores[String(s["ind"])] = float(s["bajo"]) - 10.0
	a.mandato.evaluar_crisis()
	await _mostrar(datos, a, "fin_epoca_golpe_1973")
	quit(0)
