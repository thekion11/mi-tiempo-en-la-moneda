class_name UrbanoMapa
extends UrbanoVista
## Mapa urbano de Gran Santiago con cartografía real de OpenStreetMap (tema claro): calles atenuadas, río, parques, Metro,
## propuesta punteada y obras con porcentaje. Se acerca con pellizco, rueda, doble toque o botones y se arrastra con el dedo;
## un toque sobre una línea de Metro la oculta.

signal cambio_linea

var datos: Dictionary = {}
var propuesta: Array = []  # trazado de la propuesta abierta/aprobada (plano 0..1)
var marcadores: Array = []  # [{"pct": int, "color": Color}]
var mostrar_metro: bool = true
var modo_esquema: bool = false:  # vista esquemática del Metro (plano de líneas) en vez del mapa de calles
	set(v):
		modo_esquema = v
		_estacion = {}
		queue_redraw()
var trazo: float = 1.0:
	set(v):
		trazo = v
		queue_redraw()
var _estacion: Dictionary = {}  # estación tocada (burbuja con nombre y líneas)
var ultimas_etiquetas: Array[Rect2] = []  # cajas de los nombres y de las fichas del último dibujo (las pruebas revisan que
var ultimas_fichas: Array[Rect2] = []  # no se pisen entre sí ni con las líneas: tests/test_mapa_urbano_legible.gd)


func _init() -> void:
	clip_contents = true


func _ready() -> void:
	_iniciar_vista()


func _vista_toque(pos: Vector2) -> void:
	if not mostrar_metro:
		return
	var local := (pos - pan) / zoom
	if modo_esquema:
		var est_e := UrbanoEsquema.estacion_en(local, size, MARGEN, UrbanoBase.propias, 12.0 / zoom)
		if not est_e.is_empty():  # tocar una estación del esquema muestra su nombre y sus líneas
			_estacion = est_e if _estacion.is_empty() or _estacion["n"] != est_e["n"] else {}
			queue_redraw()
			return
		_estacion = {}
		var ide := UrbanoEsquema.linea_en(local, size, MARGEN, UrbanoBase.propias, 16.0 / zoom)
		if ide != "":
			UrbanoBase.alternar_linea(ide)
			queue_redraw()
			cambio_linea.emit()
		return
	var est := UrbanoBase.estacion_en(local, size, MARGEN, 12.0 / zoom) if zoom >= 1.8 else {}  # sin zoom las estaciones quedan a ~13 px y taparían toda la línea
	if not est.is_empty():  # un toque sobre una estación muestra su nombre y sus líneas
		_estacion = est if _estacion.is_empty() or _estacion["n"] != est["n"] else {}
		queue_redraw()
		return
	if not _estacion.is_empty():
		_estacion = {}
		queue_redraw()
	var id := UrbanoBase.linea_en(local, size, MARGEN, 16.0 / zoom)
	if id != "":
		UrbanoBase.alternar_linea(id)
		queue_redraw()
		cambio_linea.emit()


func cargar(_p_datos: Dictionary = {}) -> void:
	datos = UrbanoBase.datos()
	trazo = 0.0
	if Movimiento.activo():  # las líneas se dibujan de punta a punta; sin animaciones aparecen enteras
		create_tween().tween_property(self, "trazo", 1.0, 1.0).set_trans(Tween.TRANS_SINE)
	else:
		trazo = 1.0


func _draw() -> void:
	draw_style_box(Tema.caja(Color("#EFEADF"), 16, Tema.BORDE_CLARO, 1), Rect2(Vector2.ZERO, size))
	if datos.is_empty():
		return
	if modo_esquema and mostrar_metro:
		draw_style_box(Tema.caja(Color("#FBF7EC"), 16, Tema.BORDE_CLARO, 1), Rect2(Vector2.ZERO, size))
		UrbanoEsquema.dibujar(self, size, MARGEN, zoom, pan, UrbanoBase.propias, not _en_movimiento)
		if not _estacion.is_empty():
			_dibujar_burbuja()
		draw_string(Tema.fuente_texto(400), Vector2(10, size.y - 8), tr("Esquema: posiciones relativas, no a escala"), HORIZONTAL_ALIGNMENT_LEFT, size.x - 20, 10, Tema.GRIS_CLARO)  # mínimo 10 pt
		return
	var esc := (1.0 + 0.35 * (zoom - 1.0)) / zoom  # el grosor crece menos que el mapa: las líneas no se vuelven brochazos
	_dibujar_base(mostrar_metro, esc, 1.0 if mostrar_metro else 0.0, 16)  # textura en reposo, en vivo al moverse (UrbanoVista)
	if propuesta.size() >= 2:
		var pp := PackedVector2Array()
		for q in propuesta:
			pp.append(UrbanoBase.a_px(q, size, MARGEN))
		pp = UrbanoTrazo.redondear(pp, UrbanoTrazo.metros_a_px(300.0, size, MARGEN), 5)
		var hasta := maxi(2, int(ceil(float(pp.size()) * trazo)))
		var vis := pp.slice(0, hasta)
		UrbanoTrazo.trazo(self, vis, Color.WHITE, 6.6 * esc)
		UrbanoTrazo.discontinua(self, vis, Tema.TINTA, 4.2 * esc, 10.0 * esc, 7.0 * esc)  # tinta oscura: no se confunde con ninguna línea
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	var controles: Array[Rect2] = [Rect2(4, 4, 52, 100), _caja_atribucion()]  # botones «+» y «−», y la atribución
	if propuesta.size() >= 2:
		controles.append(Rect2(10, size.y - 56, 96, 24))  # recuadro «Propuesta», sobre la atribución
	var reservados: Array[Rect2] = controles.duplicate()
	if mostrar_metro:
		ultimas_fichas = UrbanoRotulos.fichas(self, size, MARGEN, zoom, pan, controles)
		reservados.append_array(ultimas_fichas)
	var mk: Array = datos["marcadores"]
	for i in range(mini(mk.size(), marcadores.size())):
		var c := UrbanoBase.a_px(marcadores[i].get("p", mk[i]), size, MARGEN) * zoom + pan
		reservados.append(Rect2(c - Vector2(18, 18), Vector2(36, 36)))
	if not _en_movimiento:  # al arrastrar o acercar los nombres se omiten (menos detalle, más fluidez) y vuelven al soltar
		ultimas_etiquetas = UrbanoRotulos.etiquetas(self, size, MARGEN, zoom, pan, reservados)
	for i in range(mini(mk.size(), marcadores.size())):
		var c2 := UrbanoBase.a_px(marcadores[i].get("p", mk[i]), size, MARGEN) * zoom + pan  # la obra de una línea propia, sobre su recorrido
		var m: Dictionary = marcadores[i]
		draw_circle(c2, 15.0, Color(1, 1, 1, 0.92))
		draw_circle(c2, 13.0, m["color"])
		draw_string(Tema.fuente_titulo(), c2 + Vector2(-13, 4.5), "%d%%" % int(m["pct"]), HORIZONTAL_ALIGNMENT_CENTER, 26.0, 11, Tema.TEXTO)
	if not _estacion.is_empty():
		_dibujar_burbuja()
	if propuesta.size() >= 2:
		var leyenda := Rect2(10, size.y - 56, 96, 24)
		draw_style_box(Tema.caja(Color("#FBF7EC"), 8, Tema.BORDE_CLARO, 1), leyenda)
		draw_dashed_line(leyenda.position + Vector2(8, 12), leyenda.position + Vector2(28, 12), Tema.TINTA, 4.0, 6.0)
		draw_string(Tema.fuente_texto(500), leyenda.position + Vector2(33, 16), tr("Propuesta"), HORIZONTAL_ALIGNMENT_LEFT, -1, 10, Tema.TINTA)
	var atr := _caja_atribucion()  # sobre una franja clara: no se mezcla con las líneas ni las fichas de abajo
	draw_style_box(Tema.caja(Color(0.98, 0.97, 0.93, 0.88), 6), atr)
	draw_string(Tema.fuente_texto(400), Vector2(atr.position.x + 5.0, atr.end.y - 5.0), tr("© colaboradores de OpenStreetMap (ODbL)"), HORIZONTAL_ALIGNMENT_LEFT, -1, 10, Tema.GRIS_CLARO)  # mínimo 10 pt


func _caja_atribucion() -> Rect2:
	var ancho := Tema.fuente_texto(400).get_string_size(tr("© colaboradores de OpenStreetMap (ODbL)"), HORIZONTAL_ALIGNMENT_LEFT, -1, 10).x + 10.0
	return Rect2(8.0, size.y - 24.0, ancho, 18.0)  # abajo a la izquierda: abajo a la derecha tapaba la ficha de la L8


func _dibujar_burbuja() -> void:
	## Burbuja con el nombre de la estación y una pastilla de color por línea que la sirve.
	var p: Vector2 = Vector2(_estacion["p"]) * zoom + pan
	var f := Tema.fuente_titulo()
	var nombre := String(_estacion["n"])
	var ancho := maxf(f.get_string_size(nombre, HORIZONTAL_ALIGNMENT_LEFT, -1, 12).x + 20.0, 34.0 + 26.0 * float(_estacion["l"].size()))
	var caja := Rect2(clampf(p.x - ancho * 0.5, 4.0, size.x - ancho - 4.0), p.y - 56.0, ancho, 44.0)
	if caja.position.y < 4.0:
		caja.position.y = p.y + 14.0
	draw_circle(p, 9.0, Color(1, 1, 1, 0.95))
	draw_circle(p, 6.5, Tema.TINTA)
	draw_style_box(Tema.caja(Color("#FBF7EC"), 10, Tema.TINTA, 2), caja)
	draw_string(f, caja.position + Vector2(10, 17), tr(nombre), HORIZONTAL_ALIGNMENT_LEFT, ancho - 16.0, 12, Tema.TINTA)
	var x := caja.position.x + 10.0
	for lid in _estacion["l"]:
		var col := UrbanoBase.color_linea(String(lid))
		draw_circle(Vector2(x + 9.0, caja.position.y + 31.0), 9.0, col)
		draw_string(f, Vector2(x + 1.0, caja.position.y + 35.0), tr(UrbanoBase.nombre_corto(String(lid))), HORIZONTAL_ALIGNMENT_CENTER, 16.0, 10, UrbanoBase.tinta_sobre(String(lid)))
		x += 24.0
