extends "res://tests/test_finales_logros.gd"
## Capturas de cada final del mandato (leyes.json › desenlaces) con su pantalla de fin, y del camino «sucesor» de «Después de La Moneda»
## (pregunta de cierre y epílogo, con tu sector gobernando y sin él). Usa las recetas de test_finales_logros.gd.
## Uso: XDG_DATA_HOME=$(mktemp -d) xvfb-run -a godot --path . --rendering-method gl_compatibility --resolution 390x844 -s tests/captura_finales_mandato.gd -- /tmp/capturas
## (en horizontal: --resolution 1280x720 y «horizontal» después de la carpeta; en inglés, «en» como tercer argumento). Herramienta de revisión visual, no una prueba.
## Ojo al mirarlas: las recetas son estados armados a mano que mueven un solo eje (el puntaje se fija para el tramo, sin leyes, con obras
## «Hospital 2» y la misma aprobación en todas las regiones), así que frases como «Ninguna ley tuya terminó su trámite» salen de la receta,
## no del final.

var _dir := "/tmp"


func _guardar(nombre: String) -> void:
	for _i in range(4):
		await process_frame
	await create_timer(Movimiento.ENFASIS + 0.6).timeout
	root.get_texture().get_image().save_png("%s/%s.png" % [_dir, nombre])
	print("captura ", nombre)


func _correr() -> void:
	var a := OS.get_cmdline_user_args()
	if a.size() > 0:
		_dir = a[0]
	Disposicion.escritorio = a.size() > 1 and a[1] == "horizontal"
	DirAccess.make_dir_recursive_absolute(_dir)
	Tutorial.marcar_visto()
	var main: Node = load("res://game/main.tscn").instantiate()  # arma el lienzo (vertical u horizontal) como en el juego
	root.add_child(main)
	await process_frame
	Idioma.aplicar(a[2] if a.size() > 2 else "es")  # sin preferencias guardadas el juego toma el idioma del sistema
	datos = Datos.cargar_todo()
	for id in Desenlaces.emergencias(AyudaV2.gobierno(datos, 3)):
		_emerg.append(String(id))
	Coleccion.prefijo = "user://captura_finales_"
	Tutorial.ruta = "user://preferencias_captura_finales.json"
	var lista: Array = datos["leyes"]["desenlaces"]["lista"]
	for i in range(lista.size()):
		var id := String(lista[i]["id"])
		var m := _receta(id)
		if not m.estado.resultado_final.has("aprobacion"):
			m.estado.resultado_final["aprobacion"] = m.estado.ind("aprobacion")  # una partida real la anota al cerrar el periodo
		var fin := m.mandato.epilogo()
		if String(fin["id"]) != id:
			print("AVISO: la receta de %s da %s" % [id, fin["id"]])
		var pf := PantallaFin.new()
		pf.motor = m
		pf.datos = datos
		root.add_child(pf)
		pf.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		for _i in range(3):
			await process_frame
		pf._actos.saltar()  # la entrada por actos (como un toque del jugador): la captura muestra la pantalla ya asentada
		for c in root.find_children("*", "CinematicaLegado", true, false):
			(c as CinematicaLegado).salir()  # la cinemática del legado sale una vez por gobierno; se salta con un toque
		await _guardar("fin_%02d_%s" % [i + 1, id])
		var destinos := pf.find_children("Destino_*", "", true, false)
		var sc := pf.find_children("*", "ScrollContainer", true, false)
		if not destinos.is_empty() and not sc.is_empty():
			(sc[0] as ScrollContainer).ensure_control_visible(destinos[0] as Control)
			await _guardar("fin_%02d_%s_b" % [i + 1, id])
		pf.queue_free()
		await process_frame
	await _sucesor()
	quit()


func _sucesor() -> void:
	## Camino «sucesor»: la pregunta del cierre y el epílogo, con aprobación alta y baja (tu sector gobierna o no).
	var c: Dictionary = datos["leyes"]["sucesion"]
	var n := 0
	for aprob in [float(c["umbral_gana"]) + 5.0, float(c["umbral_renida"]) - 5.0]:
		n += 1
		var m := AyudaV2.gobierno(datos, 7301)
		m.estado.indicadores["aprobacion"] = aprob
		m.mandato.finalizar("fin_mandato")
		var ex := m.mod.expres
		ex.iniciar()
		var cand := String(ex.candidatos()[0]["id"])
		while ex.pide_cierre() == "":
			ex.enfocar("sucesor", cand)
		var p := PantallaExpresidente.new()
		p.motor = m
		root.add_child(p)
		p.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		await _guardar("sucesor_%d_pregunta" % n)
		ex.cerrar_camino("campana")
		var pasos := 0
		while not ex.terminada() and pasos < 20:  # el resto de la etapa mirando desde fuera, hasta el epílogo
			ex.enfocar("mirar")
			pasos += 1
		p.queue_free()
		await process_frame
		var p2 := PantallaExpresidente.new()
		p2.motor = m
		root.add_child(p2)
		p2.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		await _guardar("sucesor_%d_cierre_%s" % [n, "gobierna_tu_sector" if SucesionCarrera.sector_propio(m) else "gobierna_el_otro"])
		p2.queue_free()
		await process_frame
