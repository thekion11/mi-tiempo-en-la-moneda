class_name DibujoLinea
extends RefCounted
## Lo que EditorLinea dibuja sobre el mapa: zonas con gente sin Metro, el recorrido con sus estaciones, por dónde repite otra línea, las
## estaciones donde podría combinar y el globo que acompaña al dedo. Solo presentación.

static var _calor: ImageTexture
static var _calor_de := 0  # con qué red se pintó


static func _textura_calor(l: LineasLibres) -> ImageTexture:
	## Mapa de calor de la gente y los destinos sin Metro cerca, con las líneas de hoy y las del jugador.
	var red := l.mapa().red(l.propias())
	if _calor != null and _calor_de == int(red["clave"]):
		return _calor
	var geo := l.mapa().geo
	var c := l.cfg()["reglas"] as Dictionary
	var cubre: PackedFloat32Array = red["cubre"]
	var col := int(geo["columnas"])
	var valores := PackedFloat32Array()
	for k in range(cubre.size()):
		valores.append((float(geo["hab"][k]) * float(c["viajes_hab"]) + float(geo["dest"][k]) * float(c["viajes_dest"])) * (1.0 - minf(1.0, cubre[k])))
	var orden := valores.duplicate()
	orden.sort()
	var tope := maxf(1.0, orden[int(orden.size() * 0.97)])
	var img := Image.create(col, int(geo["filas"]), false, Image.FORMAT_RGBA8)
	for k in range(valores.size()):
		var f := clampf(valores[k] / tope, 0.0, 1.0)
		img.set_pixel(k % col, k / col, Color(Tema.ORO.lerp(Tema.ROJO, f), 0.62 * f))
	_calor = ImageTexture.create_from_image(img)
	_calor_de = int(red["clave"])
	return _calor


static func pintar(m: EditorLinea) -> void:
	m.draw_rect(Rect2(Vector2.ZERO, m.size), Color("#EFEADF"))
	var esc := (1.0 + 0.35 * (m.zoom - 1.0)) / m.zoom
	m._dibujar_base(false, esc, 0.8, 0)
	if m.ver_zonas:  # el color de las zonas y la gente van bajo las líneas
		m.draw_texture_rect(_textura_calor(m.lineas), UrbanoBase.area(m.size, m.MARGEN), false)
	MarcaReto.pintar(m)
	GenteLinea.pintar(m)
	UrbanoBase.dibujar_metro(m, m.size, m.MARGEN, esc, m.zoom)
	m.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	var ocupado: Array[Rect2] = [Rect2(0, 0, m.size.x, m.arriba), Rect2(4, m.arriba, 52, 100), Rect2(m.size.x - 56, m.arriba, 56, 200)]
	var propio := m._pantalla(m._completo())
	for q in propio:
		ocupado.append(Rect2(q - Vector2(13, 13), Vector2(26, 26)))
	var fichas := UrbanoRotulos.fichas(m, m.size, m.MARGEN, m.zoom, m.pan, ocupado)
	MarcaReto.nombres(m)
	_linea(m, propio)
	_combinables(m)
	if not m._en_movimiento and m._arrastre < 0:
		ocupado.append_array(fichas)
		ocupado.append(Rect2(4, m.size.y - m.abajo - 24, 240, 20))
		UrbanoRotulos.etiquetas(m, m.size, m.MARGEN, m.zoom, m.pan, ocupado)
	m.draw_string(Tema.fuente_texto(400), Vector2(10, m.size.y - m.abajo - 8), m.tr("© colaboradores de OpenStreetMap (ODbL)"), HORIZONTAL_ALIGNMENT_LEFT, m.size.x - 20, 10, Tema.GRIS_CLARO)
	GenteLinea.leyenda(m)
	if m._arrastre >= 0 and m._movido:
		_globo(m, m._px(m.est[m._arrastre]))


static func _combinables(m: EditorLinea) -> void:
	## Un «+» en cada estación existente por la que la línea pasa sin parar: tocarla la suma a la línea.
	for p in m.pierde:
		var c := m._px(p["p"])
		m.draw_circle(c, 11.0, Color(1, 1, 1, 0.92))
		m.draw_arc(c, 11.0, 0.0, TAU, 28, m.color, 2.5, true)
		m.draw_line(c - Vector2(5, 0), c + Vector2(5, 0), Tema.TINTA, 2.5)
		m.draw_line(c - Vector2(0, 5), c + Vector2(0, 5), Tema.TINTA, 2.5)
	if not m.resalte.is_empty():
		var c := m._px(m.resalte["p"])
		for k in range(3):
			m.draw_arc(c, 17.0 + k * 6.0, 0.0, TAU, 36, Color(Tema.ORO, 0.95 - k * 0.3), 4.0, true)
		if bool(m.resalte.get("quita", false)):
			m.draw_line(c - Vector2(8, 8), c + Vector2(8, 8), Tema.ROJO, 4.0)
			m.draw_line(c - Vector2(8, -8), c + Vector2(8, -8), Tema.ROJO, 4.0)


static func _globo(m: EditorLinea, c: Vector2) -> void:
	## Sobre el dedo, no debajo: dónde queda la estación y cómo va la nota.
	m.draw_arc(c, 22.0, 0.0, TAU, 36, Tema.TINTA, 2.0, true)
	if m.globo == "":
		return
	var f := Tema.fuente_texto(700)
	var lineas := m.globo.split("\n")
	var ancho := 0.0
	for x in lineas:
		ancho = maxf(ancho, f.get_string_size(x, HORIZONTAL_ALIGNMENT_LEFT, -1, 13).x)
	var r := Rect2(c + Vector2(-ancho * 0.5 - 12.0, -78.0 - lineas.size() * 18.0), Vector2(ancho + 24.0, lineas.size() * 18.0 + 14.0))
	r.position = r.position.clamp(Vector2(6.0, 6.0), Vector2(maxf(6.0, m.size.x - r.size.x - 6.0), m.size.y))
	if r.position.y < m.arriba and c.y < r.end.y + 40.0:
		r.position.y = c.y + 62.0
	m.draw_style_box(CajasCompartidas.caja(Tema.OCEANO, 12, Tema.ORO, 2), r)
	for k in range(lineas.size()):
		m.draw_string(f, r.position + Vector2(12.0, 20.0 + k * 18.0), lineas[k], HORIZONTAL_ALIGNMENT_LEFT, -1, 13, Tema.ORO if k > 0 else Tema.TEXTO)


static func _linea(m: EditorLinea, propio: PackedVector2Array) -> void:
	if propio.is_empty():
		if m.punta == Vector2.INF:
			for q in m._pantalla(m.puntas):  # al ampliar: las dos puntas desde donde se puede seguir
				m.draw_circle(q, 14.0, Color(m.color, 0.35))
				m.draw_circle(q, 7.0, m.color)
		return
	var hay := m.recorrido.size() >= 2
	var pts := m._pantalla(m.recorrido) if hay else propio
	if pts.size() >= 2:
		UrbanoTrazo.trazo(m, pts, Color.WHITE, 11.0)
		if hay:
			UrbanoTrazo.trazo(m, pts, m.color, 7.0)
			if m.elevada:  # en viaducto: una vía clara al centro
				UrbanoTrazo.trazo(m, pts, Color(1, 1, 1, 0.75), 1.6)
		else:
			UrbanoTrazo.discontinua(m, pts, m.color, 5.0, 8.0, 6.0)
	for t in m.trechos:  # por donde repite otra línea
		if t.size() > 1:
			UrbanoTrazo.discontinua(m, m._pantalla(t), Tema.ROJO, 3.0, 5.0, 5.0)
	var f := Tema.fuente_titulo()
	var primera := 0 if m.punta == Vector2.INF else 1
	var hueco := INF  # px entre estaciones seguidas: muy juntas, el punto se achica y se numeran solo algunas
	for i in range(1, propio.size()):
		hueco = minf(hueco, propio[i].distance_to(propio[i - 1]))
	var chico := hueco < 21.0
	var numerado := Vector2.INF
	for i in range(propio.size()):
		var c := propio[i]
		var n := i - primera
		var sel := n >= 0 and n == m.seleccion
		var con_numero := n >= 0 and (sel or i == propio.size() - 1 or numerado == Vector2.INF or not chico or c.distance_to(numerado) >= 26.0)
		if con_numero and not sel and chico and i < propio.size() - 1 and c.distance_to(propio[propio.size() - 1]) < 22.0:
			con_numero = false  # deja lugar al número de la última
		var r := 12.0 if sel or n == m._arrastre and n >= 0 else (9.5 if con_numero else 5.5)
		m.draw_circle(c, r + 2.0, Tema.TINTA if m.combina.has(i) else Color.WHITE)  # borde oscuro: combina con otra línea
		m.draw_circle(c, r, Tema.ORO if sel else m.color)
		m.draw_circle(c, r - (3.0 if con_numero else 2.5), Color.WHITE)
		if con_numero:
			numerado = c
			m.draw_string(f, c + Vector2(-9, 3.8), str(n + 1), HORIZONTAL_ALIGNMENT_CENTER, 18.0, 10, Tema.TINTA)
