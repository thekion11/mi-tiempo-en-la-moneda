extends SceneTree
## Herramienta (no una prueba): captura la pantalla de una obra en curso con la maqueta de su tipo, en tres etapas, para comparar.
## Uso: xvfb-run -a godot --path . --rendering-method gl_compatibility --resolution 390x844 -s tools/captura_obra_en_curso.gd -- DIR


func _init() -> void:
	_correr.call_deferred()


func _correr() -> void:
	var dir := OS.get_cmdline_user_args()[0] if not OS.get_cmdline_user_args().is_empty() else "/tmp"
	var datos := Datos.cargar_todo()
	root.content_scale_aspect = Window.CONTENT_SCALE_ASPECT_KEEP_WIDTH
	root.content_scale_size = Vector2i(390, 844)
	for nombre in ["Línea 9 del Metro de Santiago", "Corredor de buses Gran Avenida", "Hospital regional"]:
		for dias in [120, 480, 900]:
			var obra := {"id": "obra_1_0", "nombre": nombre, "carta_id": "", "region": "metropolitana", "dias_totales": 960,
				"dias_avanzados": dias, "fase": 1 + dias * 4 / 960, "retrasos": 0, "efectos_final": []}
			var hito := PantallaHito.crear(obra, datos["leyes"]["fases_obra"], func() -> void: pass, func() -> void: pass)
			root.add_child(hito)
			for _i in range(12):
				await process_frame
			root.get_texture().get_image().save_png("%s/%s-%d.png" % [dir, FamiliaObra.normalizar(nombre).replace(" ", "_").left(12), dias])
			hito.queue_free()
			await process_frame
	quit()
