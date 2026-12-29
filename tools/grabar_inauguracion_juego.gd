extends SceneTree
## Graba la inauguración tal como corre en el juego (Inauguracion → corte de la cinta → InauguracionRecorrido), con el reloj del
## juego y no cuadro a cuadro: una partida de gobierno con las líneas de una escena de EscenasRecorrido ya construidas.
## Uso: xvfb-run -a godot --path . --rendering-method gl_compatibility --resolution 2160x3840 --fixed-fps 60
##      -s tools/grabar_inauguracion_juego.gd -- piloto /tmp/cuadros   (un PNG por cuadro del juego, a la resolución de la ventana;
##      --write-movie graba al tamaño base del proyecto, 390×844)

var _capa: Control
var _listo := false
var _dir := ""
var _cuadro := 0


func _init() -> void:
	_correr.call_deferred()


func _correr() -> void:
	var a := OS.get_cmdline_user_args()
	var cual := a[0] if a.size() > 0 else "piloto"
	_dir = a[1] if a.size() > 1 and not a[1] in ["vertical", "horizontal"] else ""
	if _dir != "":
		DirAccess.make_dir_recursive_absolute(_dir)
		process_frame.connect(_guardar)
	root.content_scale_mode = Window.CONTENT_SCALE_MODE_CANVAS_ITEMS  # como el juego (project.godot): con -s no se aplica solo
	root.content_scale_aspect = Window.CONTENT_SCALE_ASPECT_KEEP_WIDTH
	root.content_scale_size = Vector2i(432, 768) if a.has("vertical") or not a.has("horizontal") else Vector2i(1280, 720)
	var e := EscenasRecorrido.armar(cual)
	var d := Datos.cargar_todo()
	var m := AyudaV2.gobierno(d, 20261229)
	var n := 0
	for pv in e["previas"]:
		n += 1
		var l: Dictionary = pv["linea"]
		m.estado.lineas_jugador.append({"id": "P%d" % n, "nombre": l["nombre"], "prop": "", "variante": "", "trazado": l["trazado"],
				"estaciones": l["estaciones"], "nombres_estaciones": l["nombres_estaciones"], "estado": "operativa", "color": RecorridoTrazado.color_de(n - 1).to_html(false)})
	var ln: Dictionary = e["linea"]
	n += 1
	var esc: Dictionary = EscenasRecorrido.ESCENAS[cual]
	m.estado.lineas_jugador.append({"id": "P%d" % n, "nombre": ln["nombre"], "prop": esc["prop"], "variante": esc["var"], "trazado": ln["trazado"],
			"estaciones": ln["estaciones"], "nombres_estaciones": ln["nombres_estaciones"], "estado": "operativa", "color": e["color"].to_html(false)})
	var obra := {"id": "obra_grabada", "nombre": String(ln["nombre"]), "propuesta": esc["prop"], "variante": esc["var"], "linea": "P%d" % n,
			"region": "metropolitana", "dias_totales": 1500, "retrasos": 2}
	Movimiento.forzado = 1
	_capa = Control.new()
	_capa.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.add_child(_capa)
	var ceremonia := Inauguracion.crear(m, obra, 0, 1, [], func() -> void: _listo = true, true)
	_capa.add_child(ceremonia)
	await create_timer(1.5).timeout
	ceremonia.cortar()  # como si el jugador tocara «Dar el primer viaje»
	var fijo := false
	while not _listo:
		await process_frame
		var r := _capa.get_node_or_null("InauguracionRecorrido") as InauguracionRecorrido
		if r != null and r.mapa != null and not fijo:  # suavizado fijo, como en un teléfono que sostiene 45 cuadros por segundo: grabando
			r.mapa.alta_calidad()  # cuadro a cuadro esta máquina va lenta y el vigía lo apagaría
			fijo = true
	await create_timer(0.3).timeout
	quit()


func _guardar() -> void:
	## Cada cuadro del juego, tal como sale (con --fixed-fps el reloj avanza lo mismo por cuadro aunque la máquina vaya lenta).
	root.get_texture().get_image().save_png("%s/%05d.png" % [_dir, _cuadro])
	_cuadro += 1
