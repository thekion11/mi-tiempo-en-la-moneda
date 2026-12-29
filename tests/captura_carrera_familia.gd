extends SceneTree
## Capturas de la familia y los puntos de la Carrera en La Moneda (docs/DECISIONES.md § «La familia de tu Carrera llega a La Moneda»): la
## decisión de la Carrera con nombre, la candidatura inscrita con sus puntos, la noche con una hija chica, separado con un hijo adolescente,
## tus padres en casa, una amistad y «Tu gente», y el árbol de habilidades. Herramienta de revisión visual, no una prueba.
## Uso: xvfb-run -a -s "-screen 0 1920x1080x24" godot --path . --rendering-method gl_compatibility --resolution 390x844 \
##      -s tests/captura_carrera_familia.gd -- /tmp/capturas [390x844 | 1280x720] [en]

var _dir := "/tmp"
var _idioma := "es"


func _init() -> void:
	var a := OS.get_cmdline_user_args()
	if a.size() > 0:
		_dir = a[0]
	if a.size() > 1:
		var wh := a[1].split("x")
		DisplayServer.window_set_size(Vector2i(int(wh[0]), int(wh[1])))
		Disposicion.escritorio = int(wh[0]) > int(wh[1])
	if a.size() > 2:
		_idioma = a[2]
	DirAccess.make_dir_recursive_absolute(_dir)
	_correr.call_deferred()


func _guardar(nombre: String) -> void:
	for i in range(4):
		await process_frame
	await create_timer(1.0).timeout
	for t in root.find_children("*", "Toast", true, false):
		(t as Control).visible = false
	await process_frame
	root.get_texture().get_image().save_png("%s/%s_%s_%dx%d.png" % [_dir, nombre, _idioma, root.size.x, root.size.y])
	print("captura: ", nombre)


func _noche(dia: PantallaDia, m: MotorTurno, roles: Dictionary, extra: Dictionary, esc: String, pj: String, nombre: String, responder: int = -1, abajo: bool = false) -> void:
	var fam := {"roles": roles, "separado": false, "padres": "", "tensa": 0}
	fam.merge(extra, true)
	m.estado.partido["vida"] = {"familia": fam}
	m.estado.extra.erase("noche")
	var n := m.mod.noche
	var st := n._st()
	var sem := m.eventos.semana_abs()
	st["ult"] = sem
	n._cache = {"k": "%d:%d" % [int(st["ciclo"]), sem], "of": {"sem": sem, "esc": esc, "pj": pj}}
	var p := PanelNoche.crear(m, Callable())
	dia._capa.add_child(p)
	await process_frame
	if responder >= 0:
		(p.find_child("Opcion_%d" % responder, true, false) as Button).pressed.emit()
		await process_frame
	if abajo:
		(p.find_child("Scroll", true, false) as ScrollContainer).scroll_vertical = 100000
	await _guardar(nombre)
	p.queue_free()
	await process_frame


func _correr() -> void:
	Tutorial.ruta = "user://preferencias_captura_familia.json"
	Tutorial.marcar_visto()
	var main: Node = load("res://game/main.tscn").instantiate()
	root.add_child(main)
	await process_frame
	Idioma.aplicar(_idioma)
	var d: Dictionary = main.datos
	FlujoCarrera.nueva(main)
	await process_frame
	var p: PantallaCarrera = main._pantalla
	p._nombre.text = "Alex Soto"
	p._al_pie()
	var v := CarreraVida.crear(d["carrera_vida"], d["coalicion"], 503, {"nombre": "Alex Soto", "region": "maule", "origen": "medios", "reglas": CarreraFamilia.REGLAS})
	v.st["t"] = 30
	v.st["flags"].append_array(["familia", "familia_tensa", "cuidas_padres"])
	v.st["familia"] = {"pareja": CarreraFamilia.persona(v, "pareja"), "hijo": CarreraFamilia.persona(v, "hijo").merged({"t": 20}), "ex": {}, "padres": "contigo"}
	for ev in ["promesa_cobrada", "padres_urgencia"]:
		v.st["pendiente"] = ev
		p.vida = v
		p._redibujar()
		await _guardar("01_carrera_" + ev)
	v.st["pendiente"] = ""
	v.st["titulos"].append({"carrera": "derecho", "institucion": "universidad", "promedio": 5.6})
	v.st["cargos"].append({"cargo": "alcalde", "t": 20})
	v.st["fin"] = "presidencia"
	p._redibujar()
	await _guardar("02_candidatura_inscrita")
	var m := AyudaV2.gobierno(d, 811)
	while m.estado.turno_actual < 6:
		m.terminar_turno()
	main.motor = m
	main.mostrar_dia()
	await process_frame
	var dia: PantallaDia = main._pantalla
	for h in dia._capa.get_children():
		if h is Control and h != dia._toast:
			h.queue_free()
	await process_frame
	var pa := {"nombre": "Valeria", "fem": true}
	var ma := {"nombre": "Olga", "fem": true}
	await _noche(dia, m, {"pareja": pa, "hijo": {"nombre": "Antonia", "fem": true, "edad": 6}, "madre": ma}, {"padres": "contigo"}, "f_hijo_dibujo", "hijo", "03_hija_chica")
	await _noche(dia, m, {"pareja": pa, "hijo": {"nombre": "Antonia", "fem": true, "edad": 6}, "madre": ma}, {"padres": "contigo"}, "f_padres_casa", "madre", "04_padres_en_casa", 0, true)
	await _noche(dia, m, {"hijo": {"nombre": "Diego", "fem": false, "edad": 15}, "madre": ma, "amistad": {"nombre": "Martín", "fem": false}}, {"separado": true, "tensa": 1}, "f_separado", "hijo", "05_separado_hijo")
	await _noche(dia, m, {"madre": ma, "amistad": {"nombre": "Rocío", "fem": true}}, {}, "f_amistad_visita", "amistad", "06_amistad")
	await _noche(dia, m, {"pareja": {"nombre": "Rodrigo", "fem": false}, "hijo": {"nombre": "Simón", "fem": false, "edad": 24}}, {"tensa": 2}, "f_promesa_casa", "pareja", "07_promesa_rota", 2)
	m.mod.habilidad.fijar_externos("carrera", int(d["leyes"]["puntos_habilidad"]["tope_carrera"]))
	m.estado.etapa = "fin_mandato"
	var fondo := ColorRect.new()
	fondo.color = Tema.OCEANO
	fondo.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.add_child(fondo)
	var sec := SeccionHabilidades.crear(m, true)
	sec.set_anchors_preset(Control.PRESET_TOP_WIDE)
	fondo.add_child(sec)
	await _guardar("08_habilidades")
	quit(0)
