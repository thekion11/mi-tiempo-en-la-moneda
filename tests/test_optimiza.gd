extends SceneTree
## Optimizaciones de la interfaz (docs/RENDIMIENTO.md, «Interfaz»): cada atajo termina en el mismo estado final que antes.
## Etiquetas con ancho provisional, contornos latientes del mapa como malla y texturas de retratos compartidas.

var _fallos := 0


func _check(c: bool, msg: String) -> void:
	if not c:
		print("FALLO: ", msg)
		_fallos += 1


func _init() -> void:
	_correr.call_deferred()


func _correr() -> void:
	await _etiquetas()
	await _dialogo()
	await _mapa()
	await _retratos()
	print("RESULTADO: ", "TODO OK" if _fallos == 0 else "%d fallos" % _fallos)
	quit(1 if _fallos > 0 else 0)


func _suelta(texto: String) -> Label:
	## La etiqueta de antes: mismos estilos y ajuste de línea, sin ancho provisional.
	var l := Tema.etiqueta_corta(texto)
	l.add_theme_font_size_override("font_size", roundi(12.0 * Ajustes.escala_texto()))
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	return l


func _etiquetas() -> void:
	var texto := "Una frase bastante larga para que la etiqueta tenga que partirse en varias líneas en el teléfono."
	var alto := {}
	for hacer: Callable in [_suelta, func(t: String) -> Label: return Tema.etiqueta(t)]:
		var clave := "nueva" if alto.has("antes") else "antes"
		var medidas: Array = []
		var col := VBoxContainer.new()  # en un contenedor
		col.size = Vector2(200, 10)
		var a: Label = hacer.call(texto)
		col.add_child(a)
		root.add_child(col)
		var marco := Control.new()  # sin contenedor: anclas puestas antes de entrar, desplazamientos propios y tal cual
		marco.size = Vector2(240, 300)
		var b: Label = hacer.call(texto)
		b.set_anchors_preset(Control.PRESET_FULL_RECT)
		var c: Label = hacer.call(texto)
		c.offset_left = 10.0
		c.offset_right = 150.0
		var d: Label = hacer.call(texto)
		for l: Label in [b, c, d]:
			marco.add_child(l)
		root.add_child(marco)
		await process_frame
		await process_frame
		for l: Label in [a, b, c, d]:
			medidas.append([l.get_rect(), l.get_line_count(), l.get_combined_minimum_size()])
		alto[clave] = medidas
		col.queue_free()
		marco.queue_free()
	for i in range(4):
		_check(alto["antes"][i] == alto["nueva"][i], "etiqueta %d: %s y debía ser %s" % [i, alto["nueva"][i], alto["antes"][i]])


func _dialogo() -> void:
	## La burbuja se mide en el momento de entrar: sus etiquetas van sin ancho provisional y el alto no cambia por eso (160: §R13 puso «Saltar», de 44 px, dentro).
	var capa := Control.new()
	capa.size = Vector2(390, 844)
	root.add_child(capa)
	var d := DialogoPersonaje.abrir(capa, [Elenco.linea("asistente", "Semana 6: tienes 5 movimientos.")])
	await process_frame
	await process_frame
	_check(is_equal_approx(d._burbuja.size.y, 160.0) or Ajustes.escala_texto() != 1.0, "la burbuja mide lo de siempre (%.1f)" % d._burbuja.size.y)
	capa.queue_free()
	await process_frame


func _mapa() -> void:
	var m := MapaChile.new()
	m.size = Vector2(390, 420)
	root.add_child(m)
	m.cargar_geo(Datos.leer_json("res://data/geo/regiones_mapa.json"))
	await process_frame
	var v := {}
	for id in m._banda_y.keys():
		v[id] = 50.0
	m.actualizar(v, {}, {})
	await process_frame
	await process_frame
	_check(m._trazos.is_empty(), "sin tendencia no se crea ningún trazo")
	var ids: Array = v.keys()
	var w := v.duplicate()
	w[ids[0]] = 56.0
	w[ids[1]] = 44.0
	m.actualizar(w, {}, {})
	await process_frame
	await process_frame
	for signo: int in [1, -1]:
		var segs := PackedVector2Array()
		for id in m._tendencia:
			if int(m._tendencia[id]) == signo:
				for pts in m._contornos(id):
					if pts.size() >= 9:
						segs.append_array(m._segmentos(pts))
		_check(not segs.is_empty() and m._trazos.has(signo), "debe haber un trazo para el signo %d" % signo)
		if not m._trazos.has(signo):
			continue
		var t: TrazoTendencia = m._trazos[signo]
		var arr := t.mesh.surface_get_arrays(0)
		var vert: PackedVector2Array = arr[Mesh.ARRAY_VERTEX]
		var idx: PackedInt32Array = arr[Mesh.ARRAY_INDEX]
		_check(vert.size() == segs.size() * 2 and idx.size() == segs.size() * 3, "un cuadrilátero por segmento (signo %d)" % signo)
		_check(vert[0].is_equal_approx(segs[0]) and vert[vert.size() - 1].is_equal_approx(segs[segs.size() - 1]), "la malla sigue el contorno")
		_check(t.visible and t.transform.is_equal_approx(m._cam()), "el trazo sigue a la cámara del mapa")
		var col := Tema.bien() if signo > 0 else Tema.mal()
		_check(is_equal_approx(t.self_modulate.r, col.r) and is_equal_approx(t.self_modulate.g, col.g), "color según sube o baja")
	m._tendencia = {}
	m._vivo.queue_redraw()
	await process_frame
	await process_frame
	for signo: int in m._trazos:
		_check(not (m._trazos[signo] as TrazoTendencia).visible, "sin tendencia el trazo desaparece")
	m.queue_free()
	await process_frame


func _retrato(emocion: String, encuadre: String) -> PersonajePixel:
	var p := PersonajePixel.new()
	p.nombre = "Persona de prueba"
	p.encuadre = encuadre
	p.emocion(emocion)
	root.add_child(p)
	return p


func _retratos() -> void:
	var a := _retrato("neutral", "busto")
	var b := _retrato("neutral", "busto")
	var c := _retrato("molesto", "busto")
	var d := _retrato("neutral", "cara")
	await process_frame
	await process_frame
	_check(a._tex != null and a._tex == b._tex, "dos retratos iguales comparten textura")
	_check(a._tex != c._tex and a._tex != d._tex, "otro gesto u otro recorte es otra textura")
	for p: PersonajePixel in [a, c, d]:
		var rc: Rect2i = PersonajePixel.ENCUADRES[p.encuadre]
		var img := p._tex.get_image()
		var cel: Array = p.cuadricula()
		var colores := p.colores()
		var malos := 0
		for y in range(rc.size.y):
			for x in range(rc.size.x):
				if img.get_pixel(x, y).to_rgba32() != colores[cel[rc.position.y + y][rc.position.x + x]].to_rgba32():
					malos += 1
		_check(malos == 0, "la textura es la cuadrícula (%s, %d celdas distintas)" % [p.encuadre, malos])
	var antes := a._tex
	a.emocion("contento")
	await process_frame
	await process_frame
	_check(a._tex != antes and b._tex == antes, "cambiar el gesto de uno no toca al otro")
	for p: PersonajePixel in [a, b, c, d]:
		p.queue_free()
	await process_frame
