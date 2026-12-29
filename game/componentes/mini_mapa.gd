class_name MiniMapa
extends Control
## Mini-mapa de Chile completo mientras el mapa está acercado (lista de pruebas del 3-dic, #120; Mario, 29-dic-2026: «esas 68
## tambien agregalas»): un marco dorado dice qué parte del país se ve; tocar o arrastrar sobre él lleva la vista ahí.
## Debajo va «Ver todo». Los dos se corren a la derecha de los botones redondos del mapa (`MapaChile.zonas_rotulos`), que antes
## quedaban tapados. Se dibuja solo cuando cambia la vista, con las mallas que el mapa ya tiene.

const ANCHO := 48.0
const ALTO := 116.0
const ALTO_MIN := 72.0  # en un mapa muy bajo no hay sitio: queda solo «Ver todo»
const ESTIRAR := 1.7  # Chile es tan angosto que a esta escala no se reconocería
const BOTON := Vector2(96.0, 44.0)
const BORDE := 8.0
const MARCO_MIN := 6.0

var mapa: MapaChile
var ver_todo: Button
var _arrastra := false


static func crear(p_mapa: MapaChile) -> MiniMapa:
	var m := MiniMapa.new()
	m.name = "MiniMapa"
	m.mapa = p_mapa
	m.tooltip_text = "Toca aquí para ir a otra parte de Chile"
	m.accessibility_name = m.tr("Chile completo: toca para ir a otra parte del mapa")
	m.ver_todo = Tema.boton_secundario("Ver todo", Tema.CREMA, BOTON.y)
	m.ver_todo.custom_minimum_size.y = BOTON.y
	Ajustes.fijar_ancho(m.ver_todo, BOTON.x)
	p_mapa.add_child(m)
	p_mapa.add_child(m.ver_todo)
	return m


func acomodar() -> void:
	## Abajo a la izquierda, sin tapar los botones redondos que haya en ese borde.
	var x := BORDE
	var pie := mapa.size.y - BOTON.y - BORDE
	var alto := minf(ALTO, pie - 2.0 * BORDE)
	for z in mapa.zonas_rotulos:
		if z.position.x < ANCHO and z.end.y > pie - alto and z.end.x < mapa.size.x * 0.5:
			x = maxf(x, z.end.x + 4.0)
	ver_todo.position = Vector2(x, pie)
	ver_todo.visible = mapa._zoom.acercado()
	visible = ver_todo.visible and alto >= ALTO_MIN
	size = Vector2(ANCHO, alto)
	position = Vector2(x, pie - alto - 4.0)
	queue_redraw()


static func zonas(m: MapaChile) -> Array[Rect2]:
	## Lo que tapa el mapa: los botones redondos y, acercado, el mini-mapa y «Ver todo». Ningún nombre queda debajo.
	var z := m.zonas_rotulos.duplicate()
	if m._mini != null:
		for c: Control in [m._mini, m._ver_todo]:
			if c.visible:
				z.append(Rect2(c.position, c.size))
	return z


func _escala() -> Vector2:
	## Píxeles por unidad del mapa normalizado (alto 1), con aire arriba y abajo.
	var h := size.y - 10.0
	return Vector2(minf(h * ESTIRAR, (size.x - 8.0) / maxf(mapa._ancho_rel, 0.001)), h)


func _origen() -> Vector2:
	return Vector2((size.x - mapa._ancho_rel * _escala().x) * 0.5, 5.0)


func marco() -> Rect2:
	## La parte del país que se ve ahora en el mapa grande, en píxeles del mini-mapa.
	var inv := mapa._zoom.vista().affine_inverse()
	var a := _normal(inv * Vector2.ZERO)
	var b := _normal(inv * mapa.size)
	var r := Rect2(_origen() + a * _escala(), (b - a) * _escala())
	var desde := r.position.clamp(Vector2.ONE, size - Vector2.ONE * (MARCO_MIN + 1.0))  # mirando el océano, el marco queda pegado al borde: nunca desaparece
	return Rect2(desde, (r.end.clamp(desde + Vector2.ONE * MARCO_MIN, (size - Vector2.ONE).max(desde + Vector2.ONE * MARCO_MIN))) - desde)


func _normal(p: Vector2) -> Vector2:
	## Punto del mapa grande (sin zoom) a coordenadas normalizadas: lo inverso de MapaChile._transformar.
	var h := maxf(1.0, mapa.size.y - 16.0)
	return (p - mapa._transformar(Vector2.ZERO)) / Vector2(h * mapa.estirar_x, h)


func _draw() -> void:
	draw_style_box(Tema.caja(Color(0.04, 0.13, 0.21, 0.88), 8, Color("#2B5D86"), 1), Rect2(Vector2.ZERO, size))
	draw_set_transform_matrix(Transform2D(0.0, _escala(), 0.0, _origen()))
	for id: String in mapa._mallas:
		var c := Tema.ORO if id == mapa.seleccion else MapaDecor.color_en_juego(mapa, id)
		draw_mesh(mapa._mallas[id], null, Transform2D.IDENTITY, c)
	draw_set_transform_matrix(Transform2D.IDENTITY)
	var r := marco()
	draw_rect(r, Color(Tema.CREMA, 0.16))
	draw_rect(r, Tema.CREMA, false, 2.0)


func ir(punto: Vector2) -> void:
	## Centra el mapa grande en ese punto del mini-mapa, con el mismo acercamiento.
	var n := (punto - _origen()) / _escala()
	var z := mapa._zoom
	z.pan = mapa.size * 0.5 - mapa._transformar(n) * z.zoom
	z.limitar(mapa.size)
	mapa._al_cambiar_vista()


func _gui_input(ev: InputEvent) -> void:
	var b := ev as InputEventMouseButton
	if b != null and b.button_index == MOUSE_BUTTON_LEFT:
		_arrastra = b.pressed
		mapa._zoom.moviendo = b.pressed  # mientras se arrastra, el mapa mueve su caché; al soltar se repinta nítido
		if b.pressed:
			if mapa._zoom._tween != null:  # una animación en curso («Ver todo», riel) pisaría el toque
				mapa._zoom._tween.kill()
			ir(b.position)
		else:
			mapa._al_cambiar_vista()
		accept_event()
	elif ev is InputEventMouseMotion and _arrastra and (ev as InputEventMouseMotion).button_mask & MOUSE_BUTTON_MASK_LEFT:
		ir((ev as InputEventMouseMotion).position)
		accept_event()


func _notification(que: int) -> void:
	if que == NOTIFICATION_ACCESSIBILITY_UPDATE:
		AccessibilityServer.update_set_role(get_accessibility_element(), AccessibilityServer.ROLE_IMAGE)
	if que == NOTIFICATION_VISIBILITY_CHANGED and _arrastra and not is_visible_in_tree():  # se abrió un panel a mitad del arrastre
		_arrastra = false
		mapa._zoom.moviendo = false


static func al_dia(m: MapaChile) -> void:
	## La región elegida, la capa o la aprobación cambiaron sin mover la vista.
	if m._mini != null and m._mini.visible:
		m._mini.queue_redraw()
