extends SceneTree
## Capturas de la quina de la Corte Suprema (§IN), en vertical (390×844) y en horizontal (1280×720). Solo presentación: no es una prueba.
## Uso: xvfb-run -a -s "-screen 0 1400x1800x24" godot --path . --rendering-method gl_compatibility --resolution 780x1688 \
##          -s tests/captura_quina.gd -- /tmp/quina vertical|horizontal

var _dir := "/tmp"
var _modo := "vertical"


func _init() -> void:
	var a := OS.get_cmdline_user_args()
	if a.size() > 0:
		_dir = a[0]
	if a.size() > 1:
		_modo = a[1]
	_correr.call_deferred()


func _motor() -> MotorTurno:
	## Un gobierno jugado por el bot hasta la vacante de la Suprema (semana 30), con antecedentes revisados y, en horizontal, un rechazo.
	var datos := Datos.cargar_todo()
	var resp: Array[Dictionary] = []
	for p in datos["ideologia"]["preguntas"]:
		resp.append(p["opciones"][1])
	var m: MotorTurno = null
	var rng := RandomNumberGenerator.new()
	for sd in range(7300, 7320):
		rng.seed = sd
		m = Partida.crear(datos, sd, GeneradorPartido.construir_partido("Renovación Ciudadana", "RC", "metropolitana", resp, datos["ideologia"]))
		for _i in range(8):
			Bots.jugar_turno(m, "codicioso", rng)
			m.terminar_turno()
		if Bots.elegir(m, datos, "codicioso", rng) and m.estado.etapa == "gobierno":
			break
	var w := int(Jefaturas.cargo(m, "ministro_suprema")["semanas"][0])
	while m.estado.etapa == "gobierno" and LunaDeMiel.semana(m.estado) < w:
		Bots.jugar_turno(m, "codicioso", rng)
		m.terminar_turno()
	var nom := m.mod.nom
	m.mod.trucos.aplicar("movimientos", 6.0)
	var v := nom.vacante("ministro_suprema")
	var q := nom.quina(v)
	nom.gestion("ministro_suprema", String(q[1]["id"]), "audiencia_previa")
	if _modo == "horizontal":
		var a := String(q[0]["id"])
		nom.proponer("ministro_suprema", a)
		nom.gestion("ministro_suprema", a, "defender_en_comision")
	return m


func _correr() -> void:
	var horiz := _modo == "horizontal"
	root.content_scale_mode = Window.CONTENT_SCALE_MODE_CANVAS_ITEMS
	root.content_scale_aspect = Window.CONTENT_SCALE_ASPECT_KEEP
	root.content_scale_size = Vector2i(1280, 720) if horiz else Vector2i(390, 844)
	Ajustes.reducir = true  # los votos ya encendidos en la captura
	var m := _motor()
	var fondo := ColorRect.new()
	fondo.color = Tema.OCEANO
	fondo.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.add_child(fondo)
	var margen := MarginContainer.new()
	margen.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for k in ["left", "right", "top", "bottom"]:
		margen.add_theme_constant_override("margin_" + k, 12)
	fondo.add_child(margen)
	var nada := func(_t: String = "") -> void: pass
	if horiz:
		var h := HBoxContainer.new()
		h.add_theme_constant_override("separation", 16)
		margen.add_child(h)
		var izq := FilasUI.scroll(PanelQuina.crear(m, nada, func() -> void: pass))
		izq.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		izq.size_flags_stretch_ratio = 1.6
		h.add_child(izq)
		var der := FilasUI.scroll(PanelSillasTC.crear(m, nada, func() -> void: pass))
		der.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		h.add_child(der)
	else:
		margen.add_child(FilasUI.scroll(PanelQuina.crear(m, nada, func() -> void: pass)))
	for _i in 12:
		await process_frame
	DirAccess.make_dir_recursive_absolute(_dir)
	var ruta := "%s/quina_%s.png" % [_dir, _modo]
	root.get_texture().get_image().save_png(ruta)
	print("captura_quina: ", ruta)
	quit()
