extends SceneTree
## Mapa urbano en pantalla angosta (dueño, 15-dic-2026, versión web en el teléfono: «se ve mal … va lenta la carga de ese
## apartado y se ve feo»). Comprueba a 390×844 y 360×640, sin zoom y con zoom:
## - los nombres visibles no se pisan entre sí ni con las fichas numeradas, y no tapan líneas ni estaciones de Metro;
## - las fichas numeradas de los terminales no se pisan entre sí;
## - sin zoom en el teléfono no se dibujan las estaciones intermedias (solo combinaciones); con zoom, sí;
## - la nota de las líneas en obras es una sola fila plegable (≥ 44 px) que despliega las fechas;
## - la apertura queda bajo un tope medido (headless, CPU): antes ~255 ms la primera vez (un cuadro de ~190 ms) y ~60 ms
##   las siguientes; después ~150 ms y ~50 ms. Llevar la cartografía a otro tamaño ya no cuesta ~50 ms (antes, punto a punto).

const TOPE_PRIMERA_MS := 450.0  # margen por los núcleos compartidos
const TOPE_SIGUIENTE_MS := 200.0
const TOPE_PREPARAR_MS := 12.0

var _fallos := 0


func _check(c: bool, msg: String) -> void:
	if not c:
		print("FALLO: ", msg)
		_fallos += 1


func _init() -> void:
	_correr.call_deferred()


func _abrir(dia: PantallaDia) -> Array:
	## Abre la vista urbana y espera la capa completa. Devuelve [mapa, ms].
	for h in dia._capa.get_children():
		if h != dia._toast:
			h.queue_free()
	await process_frame
	await process_frame
	var t0 := Time.get_ticks_usec()
	dia._abrir_urbano()
	var mapa: UrbanoMapa = dia._capa.find_children("*", "UrbanoMapa", true, false)[0]
	var n := 0
	while not mapa._asentado and n < 20:
		await process_frame
		n += 1
	await process_frame
	return [mapa, (Time.get_ticks_usec() - t0) / 1000.0]


func _revisar(mapa: UrbanoMapa, etiqueta: String) -> void:
	await process_frame
	mapa.queue_redraw()
	await process_frame
	await process_frame
	var et := mapa.ultimas_etiquetas
	var fi := mapa.ultimas_fichas
	var c := UrbanoBase.preparar(mapa.size, UrbanoMapa.MARGEN)
	var g := UrbanoRotulos.grilla_metro(c, mapa.size, mapa.zoom, mapa.pan)
	for i in range(et.size()):
		_check(Rect2(Vector2.ZERO, mapa.size).encloses(et[i]), "%s: el nombre %s queda dentro del mapa" % [etiqueta, et[i]])
		_check(UrbanoRotulos.libre(g, et[i], 2), "%s: el nombre %s no tapa líneas ni estaciones" % [etiqueta, et[i]])
		for j in range(i + 1, et.size()):
			_check(not et[i].intersects(et[j]), "%s: dos nombres se pisan (%s y %s)" % [etiqueta, et[i], et[j]])
		for r in fi:
			_check(not et[i].intersects(r), "%s: un nombre pisa una ficha de línea (%s y %s)" % [etiqueta, et[i], r])
	var pisadas := 0
	for i in range(fi.size()):
		for j in range(i + 1, fi.size()):
			if fi[i].intersects(fi[j]):
				pisadas += 1
	_check(pisadas == 0, "%s: %d pares de fichas de línea se pisan" % [etiqueta, pisadas])
	print("  %s: %d nombres, %d fichas, zoom %.2f, intermedias %s" % [etiqueta, et.size(), fi.size(), mapa.zoom, UrbanoBase.intermedias_visibles(mapa.size, UrbanoMapa.MARGEN, mapa.zoom)])


func _correr() -> void:
	Tutorial.ruta = "user://preferencias_urbano_legible.json"
	Tutorial.marcar_visto()
	var main: Node = load("res://game/main.tscn").instantiate()
	root.add_child(main)
	await process_frame
	var d: Dictionary = main.datos
	var resp: Array[Dictionary] = []
	for p in d["ideologia"]["preguntas"]:
		resp.append(p["opciones"][1])
	var m := Partida.crear(d, 20261215, GeneradorPartido.construir_partido("Movimiento Cívico Austral", "MCA", "metropolitana", resp, d["ideologia"]))
	m.estado.etapa = "gobierno"
	m.estado.turno_actual = 6
	m.estado.dia_actual = 36
	main.motor = m
	UrbanoBase.ocultas.clear()
	var tiempos: Array = []
	for tam in [Vector2i(390, 844), Vector2i(360, 640)]:
		root.size = tam
		root.content_scale_size = tam
		main.mostrar_dia()
		for i in range(4):
			await process_frame
		var dia: PantallaDia = main._pantalla
		var r: Array = await _abrir(dia)
		var mapa: UrbanoMapa = r[0]
		tiempos.append(r[1])
		var et := "%dx%d" % [tam.x, tam.y]
		_check(not UrbanoBase.intermedias_visibles(mapa.size, UrbanoMapa.MARGEN, 1.0), "%s: sin zoom solo se dibujan las combinaciones (ancho %s)" % [et, mapa.size])
		_check(UrbanoBase.intermedias_visibles(mapa.size, UrbanoMapa.MARGEN, 2.25), "%s: con zoom se dibujan todas las estaciones" % et)
		await _revisar(mapa, et + " sin zoom")
		for paso in [1.5, 1.5, 2.0]:
			mapa._zoom_en(paso, mapa.size * 0.5)
			await create_timer(0.3).timeout  # termina el «movimiento» y vuelven los nombres
			await _revisar(mapa, et + " zoom")
		var notas: Array = dia._capa.find_children("NotaObrasMetro", "Button", true, false)
		_check(notas.size() == 1, "%s: la nota de las líneas en obras es una fila plegable" % et)
		if notas.size() == 1:
			var b: Button = notas[0]
			var detalle: Control = b.get_parent().get_child(b.get_index() + 1)
			_check(b.size.y >= 44.0, "%s: la nota plegable mide al menos 44 px de alto (%s)" % [et, b.size.y])
			_check(not detalle.visible and b.text.contains("L7"), "%s: plegada muestra el resumen corto (%s)" % [et, b.text])
			b.pressed.emit()
			_check(detalle.visible, "%s: al tocarla despliega las fechas" % et)
			b.pressed.emit()
			_check(not detalle.visible, "%s: al tocarla otra vez se pliega" % et)
	var r2: Array = await _abrir(main._pantalla)
	tiempos.append(r2[1])
	print("  apertura (ms): primera %.1f, siguientes %s" % [tiempos[0], str(tiempos.slice(1))])
	_check(tiempos[0] <= TOPE_PRIMERA_MS, "la primera apertura tarda %.1f ms (tope %.0f)" % [tiempos[0], TOPE_PRIMERA_MS])
	for t in tiempos.slice(1):
		_check(float(t) <= TOPE_SIGUIENTE_MS, "una apertura siguiente tarda %.1f ms (tope %.0f)" % [t, TOPE_SIGUIENTE_MS])
	var t0 := Time.get_ticks_usec()
	UrbanoBase.preparar(Vector2(351.0, 377.0), UrbanoMapa.MARGEN)  # un tamaño nuevo: transformación nativa, sin recorrer las calles
	var ms := (Time.get_ticks_usec() - t0) / 1000.0
	_check(ms <= TOPE_PREPARAR_MS, "llevar la cartografía a un tamaño nuevo tarda %.1f ms (tope %.0f)" % [ms, TOPE_PREPARAR_MS])
	DirAccess.remove_absolute(ProjectSettings.globalize_path(Tutorial.ruta))
	if _fallos == 0:
		print("MAPA URBANO LEGIBLE OK")
	quit(1 if _fallos > 0 else 0)
