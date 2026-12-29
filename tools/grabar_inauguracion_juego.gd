extends SceneTree
## Graba la inauguración tal como corre en el juego (Inauguracion → corte de la cinta → InauguracionRecorrido), con el reloj del
## juego y no cuadro a cuadro: una partida de gobierno con las líneas de una escena de EscenasRecorrido ya construidas.
## Uso: xvfb-run -a godot --path . --rendering-method gl_compatibility --resolution 1080x1920 --fixed-fps 30
##      --write-movie /tmp/inauguracion.avi -s tools/grabar_inauguracion_juego.gd -- piloto

var _capa: Control
var _listo := false


func _init() -> void:
	_correr.call_deferred()


func _correr() -> void:
	var a := OS.get_cmdline_user_args()
	var cual := a[0] if a.size() > 0 else "piloto"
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
	while not _listo:
		await process_frame
	await create_timer(0.3).timeout
	quit()
