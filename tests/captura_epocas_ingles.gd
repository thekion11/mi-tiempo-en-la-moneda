extends SceneTree
## Capturas de las épocas en inglés (23-dic-2026, revisión de la capa data/i18n/en/epocas_*.json): un aviso de memoria de 1973-1990
## (Caravana de la Muerte), una carta propia del régimen militar (ficha ampliada), el final histórico del plebiscito de 1988 (pantalla
## final) y el gabinete de 1891 con los nombres de cartera de la época. Herramienta de revisión visual, no una prueba.
## xvfb-run -a godot --path . --rendering-method gl_compatibility --resolution 390x844 -s tests/captura_epocas_ingles.gd -- /tmp/capturas

var _dir := "/tmp"
var _main: Node


func _init() -> void:
	var a := OS.get_cmdline_user_args()
	if a.size() > 0:
		_dir = a[0]
	_correr.call_deferred()


func _guardar(nombre: String) -> void:
	for i in range(4):
		await process_frame
	await create_timer(Movimiento.ENFASIS + 0.4).timeout
	root.get_texture().get_image().save_png("%s/en_%s.png" % [_dir, nombre])
	print("captura en_", nombre)


func _partido(datos: Dictionary, esc: Dictionary) -> Dictionary:
	var respuestas: Array[Dictionary] = []
	for p in datos["ideologia"]["preguntas"]:
		respuestas.append(p["opciones"][1])
	var partido := GeneradorPartido.construir_partido("Partido Prueba", "PRU", "metropolitana", respuestas, datos["ideologia"])
	partido["escenario"] = esc
	return partido


func _motor(datos: Dictionary, epoca: String, gob: String) -> MotorTurno:
	var esc := Epoca.a_escenario(datos, Epoca.cargar(epoca), gob)
	return Partida.crear(datos, 7, _partido(datos, esc))


func _hoja(c: Control) -> Control:
	## Pone un componente suelto a pantalla completa sobre el fondo del juego.
	var fondo := ColorRect.new()
	fondo.color = Tema.OCEANO
	fondo.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.add_child(fondo)
	var m := MarginContainer.new()
	m.set_anchors_preset(Control.PRESET_FULL_RECT)
	for lado in ["left", "right", "top", "bottom"]:
		m.add_theme_constant_override("margin_" + lado, 12)
	m.add_child(c)
	fondo.add_child(m)
	return fondo


func _correr() -> void:
	Movimiento.forzado = 0
	Tutorial.ruta = "user://preferencias_captura_epocas_ingles.json"
	Tutorial.marcar_visto()
	Idioma.aplicar("en")
	root.content_scale_size = Vector2i(390, 844)
	_main = load("res://game/main.tscn").instantiate()
	root.add_child(_main)
	await process_frame
	Idioma.aplicar("en")  # Main aplica el idioma de Ajustes al arrancar
	var datos: Dictionary = _main.datos
	_main.visible = false
	var m := _motor(datos, "regimen_militar", "gob_junta_1973")
	for ev in m.catalogo_eventos:
		if String(ev["id"]).ends_with("1973_caravana"):
			var f := _hoja(HojaMemoria.crear(ev, func() -> void: pass))
			await _guardar("1_memoria_caravana_1973")
			f.queue_free()
	var r := _motor(datos, "regimen_militar", "gob_reformas_1975")  # las cartas propias del régimen se reparten por gobierno
	var elegida: Dictionary = {}
	for c in r.catalogo_cartas:
		if String(c["id"]).begins_with(EscenarioCartasPropias.PREFIJO + "rm_") and (elegida.is_empty() or String(c["id"]).ends_with("rm_afp")):
			elegida = c
	var fc := _hoja(FichaAmpliada.crear(elegida, int(elegida.get("costo_pa", 1)), r.catalogo_leyes))
	await _guardar("2_carta_regimen_militar")
	fc.queue_free()
	_main.visible = true
	var p := _motor(datos, "plebiscito_1988", "gob_plebiscito_1988")
	p.mandato.finalizar("crisis")
	p.estado.resultado_final["final_historico"] = "plebiscito_1988"
	_main.motor = p
	_main.mostrar_fin()
	await _guardar("3_final_plebiscito_1988")
	_main.motor = _motor(datos, "republica_parlamentaria", "gob_jorge_montt_1891")
	_main.mostrar_gabinete()
	await _guardar("4_gabinete_1891")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(Tutorial.ruta))
	quit(0)
