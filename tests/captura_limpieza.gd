extends SceneTree
## Capturas de la limpieza de contenido viejo (24-dic): la mano con títulos largos, el terremoto con su decisión nueva y el apagón
## con la «salida ingeniosa». Requiere ventana (xvfb) y renderer GL; el idioma sale del sistema (LANG).
## Uso: LANG=en_US.UTF-8 xvfb-run -a godot --path . --rendering-method gl_compatibility --resolution 390x844 -s tests/captura_limpieza.gd -- <carpeta>

const MANO := ["cur_economia_acuerdos_asia", "cur_hacienda_inversion_contraciclica", "des_gobernadores", "reforma_reeleccion", "ext_frontera_peru"]

var _dir: String = "/tmp"


func _init() -> void:
	var a := OS.get_cmdline_user_args()
	if a.size() > 0:
		_dir = a[0]
	_correr.call_deferred()


func _guardar(nombre: String) -> void:
	for i in range(3):
		await process_frame
	await create_timer(0.3).timeout
	root.get_texture().get_image().save_png("%s/%s.png" % [_dir, nombre])
	print("captura ", nombre)


func _correr() -> void:
	root.content_scale_size = Vector2i(390, 844)
	Movimiento.forzado = 0
	Tutorial.ruta = "user://preferencias_captura.json"
	Tutorial.marcar_visto()
	var main: Node = load("res://game/main.tscn").instantiate()
	root.add_child(main)
	await process_frame
	var d: Dictionary = main.datos
	var resp: Array[Dictionary] = []
	for p in d["ideologia"]["preguntas"]:
		resp.append(p["opciones"][1])
	var partido := GeneradorPartido.construir_partido("Movimiento Cívico Austral", "MCA", "metropolitana", resp, d["ideologia"])
	main.motor = Partida.crear(d, 20260415, partido)
	main.motor.estado.etapa = "gobierno"
	main.motor.estado.turno_actual = 1
	main.mostrar_dia()
	var dia: Node = main._pantalla
	var por_id := {}
	for c in d["cartas"]:
		por_id[String(c["id"])] = c
	var mano: Array[Dictionary] = []
	for id in MANO:
		if por_id.has(id):
			mano.append(por_id[id])
	main.motor.estado.mano = mano
	dia._refrescar()
	await process_frame
	for h in dia._capa.get_children():  # sin la burbuja del primer día encima: se ve la mano entera
		if h is Control and h != dia._toast:
			h.queue_free()
	await _guardar("mano")
	for id in ["evt_terremoto", "evt_cri_apagon"]:
		var ev: Dictionary = {}
		for e in d["eventos"]:
			if String(e["id"]) == id:
				ev = e
		var hoja := OverlaysDia.evento({"id": id, "titulo": ev["titulo"], "hora": ev["hora_etiqueta"], "descripcion": ev["descripcion"], "familia": ev.get("familia", ""),
			"efectos": [], "votacion": null, "opciones": ev.get("opciones", [])}, func() -> void: pass, main.motor.catalogo_leyes["congreso"]["nombres"], 40, func(_i: int) -> void: pass)
		dia._capa.add_child(hoja)
		await _guardar(id)
		hoja.queue_free()
	quit(0)
