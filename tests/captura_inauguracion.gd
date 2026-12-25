extends SceneTree
## Videos y capturas de las inauguraciones con detalle (dueño, 23-dic-2026). Solo presentación: no es una prueba. Uso:
##   xvfb-run -a -s "-screen 0 2600x2000x24" godot --path . --rendering-method gl_compatibility --write-movie /tmp/x.avi --fixed-fps 30 \
##       -s tests/captura_inauguracion.gd -- DIR FAMILIA vertical|horizontal [video] [corta] [en]
## Con «video»: la ceremonia, el corte de la cinta y la cinemática (las familias de transporte). Sin «video»: tres capturas PNG de la
## ceremonia en DIR (al abrir, con «Ver a detalle» y con la cinta cortada).

var _dir := "/tmp"
var _fid := "metro_subterraneo"
var _horiz := false


func _init() -> void:
	var a := OS.get_cmdline_user_args()
	if a.size() > 0:
		_dir = a[0]
	if a.size() > 1:
		_fid = a[1]
	_horiz = a.size() > 2 and a[2] == "horizontal"
	_correr.call_deferred()


const OBRAS := {
	"metro_subterraneo": {"nombre": "Metro suroriente · Variante A", "propuesta": "prop_metro_suroriente", "variante": "A", "linea": "P1", "region": "metropolitana", "dias_totales": 2240},
	"metro_viaducto": {"nombre": "Metro norte · Variante B", "propuesta": "prop_metro_norte", "variante": "B", "linea": "P1", "region": "metropolitana", "dias_totales": 2044},
	"tren_rapido": {"nombre": "Tren a Valparaíso · Variante A", "propuesta": "prop_tren_valparaiso", "variante": "A", "linea": "P1", "region": "valparaiso", "dias_totales": 1660},
	"corredor_buses": {"nombre": "Corredor de buses Gran Avenida", "region": "metropolitana", "dias_totales": 420},
	"tranvia": {"nombre": "Tranvía oriente · Variante A", "propuesta": "prop_tranvia_oriente", "variante": "A", "linea": "P1", "region": "metropolitana", "dias_totales": 1100},
	"buses_electricos": {"nombre": "Sistema de buses eléctricos de Ovalle (41 máquinas)", "region": "coquimbo", "dias_totales": 210},
	"tren": {"nombre": "Tren Santiago - Melipilla", "region": "metropolitana", "dias_totales": 900},
	"teleferico": {"nombre": "Teleférico Bicentenario", "region": "metropolitana", "dias_totales": 500},
	"ascensor": {"nombre": "Restauración de ascensores de Valparaíso", "region": "valparaiso", "dias_totales": 300},
	"terminal_buses": {"nombre": "Terminal de buses de Chillán", "region": "nuble", "dias_totales": 400},
	"barcaza": {"nombre": "Barcaza Puerto Montt - Chaitén", "region": "loslagos", "dias_totales": 300},
	"ciclovia": {"nombre": "Ciclovía Nueva Alameda", "region": "metropolitana", "dias_totales": 200},
}


func _correr() -> void:
	root.content_scale_mode = Window.CONTENT_SCALE_MODE_CANVAS_ITEMS
	root.content_scale_aspect = Window.CONTENT_SCALE_ASPECT_KEEP
	root.content_scale_size = Vector2i(1280, 720) if _horiz else Vector2i(390, 844)
	Movimiento.forzado = 1
	var args := OS.get_cmdline_user_args()
	Idioma.aplicar("en" if args.has("en") else "es")
	var datos := Datos.cargar_todo()
	var m := AyudaV2.gobierno(datos, 20261224)
	m.estado.lineas_jugador.append({"id": "P1", "nombre": "Línea Cordillera", "nombre_propio": true, "prop": "prop_metro_suroriente", "variante": "A",
		"nombres_estaciones": ["Plaza Egaña", "Los Presidentes", "Quilín", "Las Torres", "La Florida", "Bellavista"],
		"trazado": [[0.62, 0.38], [0.64, 0.46], [0.66, 0.53], [0.65, 0.6], [0.63, 0.68], [0.6, 0.76]], "estaciones": [], "estado": "operativa"})
	var o: Dictionary = (OBRAS.get(_fid, {"nombre": "Hospital Regional de Antofagasta", "region": "antofagasta", "dias_totales": 640}) as Dictionary).duplicate()
	o["id"] = "obra_captura"
	o["retrasos"] = 3
	if not OBRAS.has(_fid):
		o["nombre"] = {"hospital": "Hospital Regional de Antofagasta", "escuela": "Liceo Bicentenario de Ovalle", "puente": "Puente Chacao",
			"agua": "Embalse Las Palmas", "gestion": "Nuevo medio de pago del transporte público"}.get(_fid, String(o["nombre"]))
	m.estado.obras_terminadas.append(o)
	print("captura_inauguracion: %s es %s" % [o["nombre"], FamiliaObra.para_mostrar(o, m)])
	var capa := Control.new()
	capa.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.add_child(capa)
	var listo := [false]
	var cer := Inauguracion.crear(m, o, 0, 1, [], func() -> void: listo[0] = true, true)
	capa.add_child(cer)
	await create_timer(1.6).timeout
	if not args.has("video"):
		DirAccess.make_dir_recursive_absolute(_dir)
		var suf := "%s_%s" % [_fid, "horizontal" if _horiz else "vertical"]
		root.get_texture().get_image().save_png("%s/ceremonia_%s_1.png" % [_dir, suf])
		var ver := cer.find_child("VerDetalle", true, false) as Button
		if ver != null:
			ver.pressed.emit()
			await create_timer(2.2).timeout
			root.get_texture().get_image().save_png("%s/ceremonia_%s_2_detalle.png" % [_dir, suf])
			await create_timer(2.2).timeout
		(cer.find_child("BotonCinta", true, false) as Button).pressed.emit()
		await create_timer(1.4).timeout
		root.get_texture().get_image().save_png("%s/ceremonia_%s_3_cortada.png" % [_dir, suf])
		quit()
		return
	(cer.find_child("BotonCinta", true, false) as Button).pressed.emit()
	var limite := 0
	while not bool(listo[0]) and limite < 30 * 20:
		await process_frame
		limite += 1
	await create_timer(0.3).timeout
	quit()
