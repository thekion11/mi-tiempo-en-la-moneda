extends SceneTree
## Captura de la ronda 17 (tabla del Congreso, glosas, ecos con memoria y foco de la semana): hoja «Tabla y comisiones» con un proyecto
## congelado y otro informado en contra, la tabla de la semana con uno que espera, la pantalla del día con la pastilla «Foco», la hoja del
## foco, el debate del presupuesto con las glosas de las bancadas, el aviso de un eco que se repite y el Congreso con su acceso, en vertical
## (390×844) y horizontal (1280×720). No es una prueba: genera PNG.
## Uso: xvfb-run -a -s "-screen 0 1920x1080x24" godot --path . --rendering-method gl_compatibility --resolution 390x844 -s tests/captura_r17.gd -- /tmp/capturas [1280x720]

var _dir: String = "/tmp"


func _init() -> void:
	var a := OS.get_cmdline_user_args()
	if a.size() > 0:
		_dir = a[0]
	if a.size() > 1:
		var wh := a[1].split("x")
		DisplayServer.window_set_size(Vector2i(int(wh[0]), int(wh[1])))
		Disposicion.escritorio = int(wh[0]) > int(wh[1])
	DirAccess.make_dir_recursive_absolute(_dir)
	_correr.call_deferred()


func _guardar(nombre: String, con_avisos: bool = false) -> void:
	for i in range(4):
		await process_frame
	await create_timer(1.5).timeout
	for t in root.find_children("*", "Toast", true, false):
		(t as Control).visible = con_avisos
	await process_frame
	root.get_texture().get_image().save_png("%s/%s_%dx%d.png" % [_dir, nombre, root.size.x, root.size.y])


func _limpiar(dia: PantallaDia) -> void:
	for h in dia._capa.get_children():
		if h is Control and h != dia._toast:
			h.queue_free()
	await process_frame


func _ver(nodo: Control) -> void:
	## Desplaza el ScrollContainer que contiene `nodo` hasta dejarlo a la vista.
	var sc: Node = nodo.get_parent()
	while sc != null and not (sc is ScrollContainer):
		sc = sc.get_parent()
	if sc != null:
		await process_frame
		await process_frame
		(sc as ScrollContainer).ensure_control_visible(nodo)


func _correr() -> void:
	Tutorial.ruta = "user://preferencias_captura_r17.json"
	Tutorial.marcar_visto()
	var main: Node = load("res://game/main.tscn").instantiate()
	root.add_child(main)
	await process_frame
	Idioma.aplicar("es")
	var d: Dictionary = main.datos
	var resp: Array[Dictionary] = []
	for p in d["ideologia"]["preguntas"]:
		resp.append(p["opciones"][0])
	var rng := RandomNumberGenerator.new()
	var m: MotorTurno = null
	for s in range(7700, 7720):
		rng.seed = s
		var x := Partida.crear(d, s, GeneradorPartido.construir_partido("Movimiento Cívico Austral", "MCA", "metropolitana", resp, d["ideologia"]))
		Bots.jugar_previa(x)
		for _s in range(int(d["leyes"]["hemiciclo"]["semanas_campana"])):
			Bots.jugar_turno(x, "codicioso", rng)
			x.terminar_turno()
		if Bots.elegir(x, d, "codicioso", rng) and x.estado.etapa == "gobierno":
			m = x
			break
	while m.estado.etapa == "gobierno" and not m.mod.ley_presupuestos.pendiente():  # hasta el plazo del presupuesto (septiembre)
		Bots.jugar_turno(m, "humano", rng)
		m.terminar_turno()
	m.mod.debate_lp.decidir("abrir", "neutro", "recomendado")
	var tb := m.mod.tabla
	var leyes: Array = []
	for c in m.catalogo_cartas:
		if c["requisitos"]["ley"] != null and String(c["requisitos"]["ley"]) == "ley_simple" and not m.estado.cartas_ejecutadas.has(String(c["id"])) \
				and not tb.estado().get("p", {}).has(String(c["id"])) and ["seguridad", "salud", "educacion", "economia", "energia"].has(String(c["categoria"])):
			leyes.append(c)
		if leyes.size() >= 5:
			break
	for i in range(leyes.size()):
		m.estado.proyectos_ley.append({"carta_id": leyes[i]["id"], "tipo_ley": "ley_simple", "escala": 1.0, "region": "", "origen": "camara",
			"dia_ingreso": m.estado.dia_actual - 7 * i, "dia_votacion": m.estado.dia_actual + (28 if i < 2 else 3)})
	m.terminar_turno()
	var opo: Array = m.mod.bancadas.lista().filter(func(b: Dictionary) -> bool: return not bool(b["aliado"]))
	var en0: Dictionary = tb.estado()["p"][String(leyes[0]["id"])]
	en0["cong"] = true
	en0["sc"] = 3
	en0["b"] = String(opo[0]["id"])
	en0["h"] = 0.7
	var en1: Dictionary = tb.estado()["p"][String(leyes[1]["id"])]
	en1["inf"] = "desf"
	en1["b"] = String(opo[min(1, opo.size() - 1)]["id"])
	en1["h"] = 0.5
	for x in m.estado.proyectos_ley:  # tres que vencen esta semana más los de la agenda: alguno no cabe
		if leyes.slice(2).any(func(c: Dictionary) -> bool: return String(c["id"]) == String(x["carta_id"])):
			x["dia_votacion"] = m.estado.dia_actual
	tb._poner_recargos(tb._proyectos(), tb._sem())
	m.estado.pa_actual = maxi(m.estado.pa_actual, 3)
	m.ultimos_eventos = []
	main.motor = m
	main.mostrar_dia()
	await process_frame
	var dia: PantallaDia = main._pantalla
	await _limpiar(dia)
	dia._refrescar()
	dia.accion_hecha.emit()
	await _guardar("01_dia_foco")
	var pt := PanelTabla.crear(m, func(t: String) -> void: PanelGira.tras_gira(dia, t))
	dia._capa.add_child(pt)
	await _guardar("02_tabla")
	var bi := pt.find_child("Indicaciones__" + String(leyes[0]["id"]), true, false) as Control
	if bi != null:
		await _ver(bi)
	await _guardar("03_tabla_congelado")
	var ab := pt.find_child("Abuso", true, false) as Control
	if ab != null:
		await _ver(ab)
	await _guardar("04_tabla_presidencias")
	pt.queue_free()
	await process_frame
	var pf := PanelFoco.crear(m, func(t: String) -> void: PanelGira.tras_gira(dia, t))
	dia._capa.add_child(pf)
	await _guardar("05_foco")
	pf.queue_free()
	await process_frame
	print("captura: glosas")
	var capa := HojasGestion.abrir(dia, "hacienda", m, func(t: String) -> void: dia._avisar(t), func() -> void: pass)
	await process_frame
	var g := capa.find_children("Glosa_aceptar_*", "Button", true, false)
	if not g.is_empty():
		await _ver(g[0] as Control)
	await _guardar("06_glosas")
	capa.queue_free()
	await _limpiar(dia)
	print("captura: congreso")
	dia._abrir_panel("congreso")
	await process_frame
	while ArmadoPorPartes.ocupado():  # Congreso arma lo de abajo en los cuadros siguientes (FPS 29-dic-2026)
		await process_frame
	var bt := CachePanel.vigente(dia).find_child("BotonTabla", true, false) as Control
	if bt != null:
		await _ver(bt)
	await _guardar("07_congreso_boton")
	dia._abrir_panel("mapa")
	await _limpiar(dia)
	print("captura: eco")
	var carta := {} as Dictionary
	for c in m.catalogo_cartas:
		if c.has("diferido") and c["requisitos"]["ley"] == null and String(c["diferido"].get("texto", "")) != "":
			carta = c
			break
	for _i in range(3):
		m.estado.pendientes.append({"tipo": "efecto", "semana": m.eventos.semana_abs() + 1, "origen": String(carta["id"]), "efectos": [], "texto": String(carta["diferido"]["texto"]), "carta": true})
		m.terminar_turno()
	dia._refrescar()
	for ev in m.ultimos_eventos:
		if String(ev["id"]).begins_with("dif_"):
			print("ECO: ", ev["descripcion"])
			dia._avisar(Barras.texto_consecuencia(ev))
	await create_timer(0.3).timeout
	await _guardar("08_eco_memoria", true)
	quit(0)
