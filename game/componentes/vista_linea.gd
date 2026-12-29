class_name VistaLinea
extends UrbanoVista
## La vista del mapa donde se traza una línea: ocupa toda la pantalla y sabe qué le tapan los botones de arriba y la mesa de cartas de abajo.
## Lo que se mira queda siempre en lo destapado: al abrir, al elegir una carta que señala un lugar y al presentar el proyecto entero.

const PX_POR_KM := 17.0  # con menos, dos estaciones seguidas de Metro no se distinguen con el dedo
const ZOOM_ABRIR := 2.3
const ZOOM_LUGAR := 3.4  # al mostrar un solo punto
const DURA_AVISO := 3.2

var arriba := 0.0  # px que tapan los botones de la pantalla
var abajo := 0.0  # px que tapa la mesa de cartas
var _movio := false  # el jugador ya acomodó el mapa: no se lo cambia al crecer la mesa
var _aviso: Label
var _reloj: Timer
var _viaje: Tween


func _ready() -> void:
	_iniciar_vista()
	resized.connect(abrir)
	_aviso = Tema.etiqueta("", 12, Tema.TEXTO, false, 700)
	_aviso.name = "AvisoMapa"
	_aviso.add_theme_stylebox_override("normal", Tema.caja(Tema.TINTA, 12))
	_aviso.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	_aviso.offset_left = 10.0
	_aviso.offset_right = -10.0
	_aviso.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_aviso.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_aviso.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_aviso.visible = false
	add_child(_aviso)
	_reloj = Timer.new()
	_reloj.one_shot = true
	_reloj.timeout.connect(func() -> void: _aviso.visible = false)
	add_child(_reloj)
	tapar(arriba, abajo)


func tapar(px_arriba: float, px_abajo: float) -> void:
	## La pantalla pone botones arriba y cartas abajo: el acercar, los avisos y lo que se encuadra van en lo que queda libre.
	arriba = px_arriba
	abajo = px_abajo
	for h in get_children():
		if h is VBoxContainer:
			(h as VBoxContainer).offset_top = arriba + 8.0
	if _aviso != null:
		_aviso.offset_bottom = -10.0 - abajo
	abrir()


func avisar(texto: String) -> void:
	## Frase breve sobre el mapa: por qué un toque no puso nada.
	if _aviso == null:
		return
	_aviso.text = texto
	_aviso.visible = texto != ""
	_reloj.start(DURA_AVISO)


func _libre() -> Rect2:
	return Rect2(0.0, arriba, size.x, maxf(60.0, size.y - arriba - abajo))


func abrir() -> void:
	## Vista de partida: el plano es más ancho que alto y dejaba media pantalla vacía; se abre acercado hasta llenar lo libre, al centro.
	if _movio or size.y <= 0.0:
		return
	var r := UrbanoBase.area(size, MARGEN)
	var tocable := PX_POR_KM / maxf(0.1, UrbanoTrazo.metros_a_px(1000.0, size, MARGEN))
	zoom = clampf(maxf((size.y - abajo) / maxf(1.0, r.size.y), tocable), 1.0, ZOOM_ABRIR)
	pan = Vector2(size.x * 0.5, (size.y - abajo) * 0.5) - r.get_center() * zoom
	_limitar()


func encuadrar(pts: PackedVector2Array) -> void:
	## Lleva la vista a estos puntos del plano (uno solo: a ese lugar), en lo que dejan libre los botones y las cartas.
	if pts.is_empty() or size.x < 1.0:
		return
	var r := Rect2(UrbanoBase.a_px([pts[0].x, pts[0].y], size, MARGEN), Vector2.ZERO)
	for q in pts:
		r = r.expand(UrbanoBase.a_px([q.x, q.y], size, MARGEN))
	var libre := _libre().grow_individual(-34.0, -24.0, -58.0, -26.0)
	var z := clampf(minf(libre.size.x / maxf(1.0, r.size.x), libre.size.y / maxf(1.0, r.size.y)), 1.0, ZOOM_LUGAR)
	var fin := _cabe(libre.get_center() - r.get_center() * z, z)
	_movio = true
	if _viaje != null:
		_viaje.kill()
	if not Movimiento.activo():
		zoom = z
		pan = fin
		_limitar()
		return
	var de := [zoom, pan]
	_viaje = create_tween().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
	_viaje.tween_method(func(t: float) -> void:
		zoom = lerpf(de[0], z, t)
		pan = (de[1] as Vector2).lerp(fin, t)
		_limitar(), 0.0, 1.0, 0.4)


func _limitar() -> void:
	var antes := pan
	super()
	pan = _cabe(antes, zoom)


func _cabe(p: Vector2, z: float) -> Vector2:
	## Hasta dónde se puede correr: los bordes del plano llegan a lo libre, no quedan debajo de las cartas ni de los botones.
	var r := UrbanoBase.area(size, MARGEN)
	var alto := size.y - abajo
	var x := clampf(p.x, size.x - r.end.x * z, -r.position.x * z) if r.size.x * z >= size.x else (size.x - (r.position.x + r.end.x) * z) * 0.5
	var y := clampf(p.y, alto - r.end.y * z, arriba - r.position.y * z) if r.size.y * z >= alto - arriba else arriba + (alto - arriba) * 0.5 - r.get_center().y * z
	return Vector2(x, y)


func _zoom_en(factor: float, centro: Vector2) -> void:
	_movio = true
	super(factor, centro)


func _metros_px(m: float) -> float:
	return UrbanoTrazo.metros_a_px(m, size, MARGEN) * zoom


func _px(p: Vector2) -> Vector2:
	return UrbanoBase.a_px([p.x, p.y], size, MARGEN) * zoom + pan


func _pantalla(pts: PackedVector2Array) -> PackedVector2Array:
	var r := UrbanoBase.area(size, MARGEN)
	return Transform2D(Vector2(r.size.x * zoom, 0.0), Vector2(0.0, r.size.y * zoom), r.position * zoom + pan) * pts


func plano(px: Vector2) -> Vector2:
	## Punto de la pantalla → plano 0..1.
	var r := UrbanoBase.area(size, MARGEN)
	return ((a_local(px) - r.position) / r.size).clamp(Vector2.ZERO, Vector2.ONE)
