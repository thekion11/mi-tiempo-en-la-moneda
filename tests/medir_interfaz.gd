extends SceneTree
## Costo de la interfaz con contadores que no dependen de la carga del equipo (informe, no prueba del CI): nodos y `_draw`
## emitidos en reposo por componente, nodos con _process, tweens vivos, y el tiempo (mejor de N) de armar cada panel, de
## refrescar el día y de elegir una carta. docs/RENDIMIENTO.md › «Interfaz (22-dic-2026)».
## Uso: xvfb-run -a godot --path . --rendering-method gl_compatibility --resolution 390x844 -s tests/medir_interfaz.gd
## También corre con --headless. Con «perfil» como argumento y `godot -d` imprime además el perfil por función de GDScript.

const VUELTAS := 12

var _redib := {}  # clase -> _draw emitidos en la ventana de medición
var _contar := false


func _init() -> void:
	_correr.call_deferred()


func _cuadros(n: int) -> void:
	for i in range(n):
		await process_frame


func _clase(n: Node) -> String:
	var s: Script = n.get_script()
	return String(s.get_global_name()) if s != null and s.get_global_name() != &"" else n.get_class()


func _vigilar(n: Node) -> void:
	if n is CanvasItem:
		var c := _clase(n) if n.get_parent() == null or n.get_script() != null else "%s en %s" % [_clase(n), _clase(n.get_parent())]
		(n as CanvasItem).draw.connect(func() -> void:
			if _contar:
				_redib[c] = int(_redib.get(c, 0)) + 1)


func _reposo(nombre: String) -> void:
	## Dos segundos de juego a 60 cuadros fijos (--fixed-fps 60) o reales.
	await _cuadros(150)
	_redib = {}
	_contar = true
	await _cuadros(120)
	_contar = false
	var procesan := 0
	var nodos := 0
	for n in root.find_children("*", "", true, false):
		nodos += 1
		if n.is_processing():
			procesan += 1
	var total := 0
	for k in _redib:
		total += int(_redib[k])
	print("REPOSO | %s | nodos %d | con _process %d | tweens %d | _draw en 120 cuadros %d | %s" % [nombre, nodos, procesan, get_processed_tweens().size(), total, _redib])


func _mejor(nombre: String, f: Callable, limpiar: Callable = Callable()) -> void:
	## Tiempo de la llamada y del cuadro completo (con el diseño y los _draw que quedan en cola); con --headless no espera a la pantalla.
	var t: Array[float] = []
	var c: Array[float] = []
	var n := 0
	for i in range(VUELTAS):
		var a := int(Performance.get_monitor(Performance.OBJECT_COUNT))
		var t0 := Time.get_ticks_usec()
		f.call()
		t.append(float(Time.get_ticks_usec() - t0) / 1000.0)
		n = int(Performance.get_monitor(Performance.OBJECT_COUNT)) - a
		await _cuadros(2)
		c.append(float(Time.get_ticks_usec() - t0) / 1000.0)
		if limpiar.is_valid():
			limpiar.call()
			await _cuadros(2)
	t.sort()
	c.sort()
	print("COSTO | %s | llamada %.2f ms (mediana %.2f) | con 2 cuadros %.2f ms (mediana %.2f) | objetos nuevos %d" % [nombre, t[0], t[VUELTAS / 2], c[0], c[VUELTAS / 2], n])


func _correr() -> void:
	Movimiento.forzado = 1
	Tutorial.ruta = "user://preferencias_interfaz.json"
	Tutorial.marcar_visto()
	node_added.connect(_vigilar)
	var perfil := OS.get_cmdline_user_args().has("perfil") and EngineDebugger.is_active()
	var main: Node = load("res://game/main.tscn").instantiate()
	root.add_child(main)
	await _reposo("menú")
	var resp: Array[Dictionary] = []
	for p in main.datos["ideologia"]["preguntas"]:
		resp.append(p["opciones"][1])
	var m := Partida.crear(main.datos, 5, GeneradorPartido.construir_partido("P", "P", "metropolitana", resp, main.datos["ideologia"]))
	m.estado.etapa = "gobierno"
	m.estado.indicadores["aprobacion"] = 60.0
	for i in range(6):
		m.estado.pa_actual = 10
		for k in range(3):
			m.jugar_carta(0, "", "metropolitana")
		m.terminar_turno()
	m.ultimos_eventos = []
	main.motor = m
	main.mostrar_dia()
	await _cuadros(30)
	var dia: PantallaDia = main._pantalla
	dia._cola_eventos.clear()
	for h in dia._capa.get_children():
		if h != dia._toast:
			h.queue_free()
	await _reposo("día")
	for cual in ["congreso", "comite", "gabinete", "nacion"]:
		dia._abrir_panel(cual)
		await _reposo(cual)
	dia._abrir_panel("mapa")
	if perfil:
		EngineDebugger.profiler_enable(&"scripts", true)
	await _mejor("refrescar el día", dia._refrescar)
	await _mejor("elegir una carta", func() -> void: dia._on_carta((dia._sel + 1) % dia.motor.estado.mano.size()))
	await _mejor("elegir una región", func() -> void: dia._on_region("biobio" if dia._region != "biobio" else "metropolitana"))
	for cual in ["congreso", "comite", "gabinete", "nacion"]:
		await _mejor("armar " + cual, dia._abrir_panel.bind(cual), func() -> void:
			dia._abrir_panel("mapa")
			for h in dia._zona_panel.get_children():
				h.queue_free())
	for tab in PanelGestion.TABS:
		PanelGestion.pestana = tab[0]
		await _mejor("armar gabinete › " + String(tab[0]), dia._abrir_panel.bind("gabinete"), func() -> void:
			dia._abrir_panel("mapa")
			for h in dia._zona_panel.get_children():
				h.queue_free())
	PanelGestion.pestana = "gabinete"
	await _mejor("telón de la semana", func() -> void: TelonSemana.mostrar(dia._capa, ["Semana 6", "a"], ["Semana 7", "b"], m.estado.indicadores, m.estado.indicadores, false, func() -> void: pass), func() -> void:
		for h in dia._capa.get_children():
			if h != dia._toast:
				h.queue_free())
	await _mejor("pantalla del día completa", main.mostrar_dia)
	if perfil:
		EngineDebugger.profiler_enable(&"scripts", false)
	DirAccess.remove_absolute(ProjectSettings.globalize_path(Tutorial.ruta))
	quit()
