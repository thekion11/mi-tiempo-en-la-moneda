extends SceneTree
## Capturas de «Lo que ganan, para tu bolsillo» y de las inversiones con su retorno (no es prueba). Uso: xvfb-run godot … -- <carpeta> <ancho> <alto> [en]


func _init() -> void:
	_correr.call_deferred()


func _foto(ruta: String) -> void:
	for _i in range(12):
		await process_frame
	root.get_texture().get_image().save_png(ruta)


func _correr() -> void:
	var a := OS.get_cmdline_user_args()
	Movimiento.forzado = 0
	root.content_scale_size = Vector2i(int(a[1]), int(a[2]))
	root.size = Vector2i(int(a[1]), int(a[2]))
	var datos := Datos.cargar_todo()
	if a.size() > 3:
		Idioma.aplicar(a[3])
	var resp: Array[Dictionary] = []
	for p0 in datos["ideologia"]["preguntas"]:
		resp.append(p0["opciones"][1])
	var m := Partida.crear(datos, 811, GeneradorPartido.construir_partido("Movimiento Cívico Austral", "MCA", "metropolitana", resp, datos["ideologia"]))
	m.estado.etapa = "gobierno"
	var suf := "%s_%s%s.png" % [a[1], a[2], "_en" if a.size() > 3 else ""]
	var p := PantallaEmpresas.crear(m)
	root.add_child(p)
	await _foto(a[0].path_join("1_sin_" + suf))
	p.free()
	for id in ["codelco", "bancoestado", "enap", "efe"]:
		m.estado.extra.get_or_add("empresas", {})[id] = m.mod.empresas.estado_de(id).merged({"cap": 0.7}, true)
	m.estado.indicadores["capital"] = 60.0
	m.mod.empresas.actuar("rebaja", "mesa")
	p = PantallaEmpresas.crear(m)
	root.add_child(p)
	await _foto(a[0].path_join("2_rige_" + suf))
	p.free()
	for id in ["codelco", "polla"]:
		var f := FichaEmpresa.crear(m, m.mod.empresas.buscar(id))
		root.add_child(f)
		for _i in range(4):
			await process_frame
		(f.find_children("*", "ScrollContainer", true, false)[0] as ScrollContainer).scroll_vertical = 760
		await _foto(a[0].path_join("3_%s_%s" % [id, suf]))
		f.free()
	quit()
