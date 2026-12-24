class_name EcoBoton
extends Panel
## Confirmación breve de un toque completado (24-dic-2026): un filo dorado que se abre 6 px alrededor del botón y se apaga en un
## tercio de segundo. Se dibuja aparte, sobre la vista que lo contiene: si la acción rehace el panel y el botón se libera, el eco
## termina igual en el lugar donde se tocó; si la acción cambió de pantalla, no aparece. No recibe toques ni entra al diseño.

const DUR := 0.32
const ABRE := 6.0

static var _vivo: EcoBoton  # uno a la vez: tocar rápido «+» no los acumula
static var _filos: Dictionary = {}  # radio -> StyleBoxFlat


static func al_pulsar(b: BaseButton) -> void:
	## Se engancha una vez por botón (Movimiento.presion). Al bajar el dedo recuerda sus contenedores; al completar el toque decide.
	b.button_down.connect(func() -> void:
		if Movimiento.activo():
			b.set_meta("_eco", _anfitriones(b)))
	b.pressed.connect(func() -> void:
		if b.has_meta("_eco"):
			var quienes: Array = b.get_meta("_eco")
			b.remove_meta("_eco")
			_tras_accion.call_deferred(quienes, radio_de(b)))


static func _anfitriones(b: Control) -> Array:
	## [rectángulo, ancestros del más cercano al más lejano].
	var r: Array = [b.get_global_rect()]
	var p := b.get_parent()
	while p is Control:
		r.append([weakref(p), p.has_meta("atras")])
		p = p.get_parent()
	return r


static func radio_de(b: BaseButton) -> int:
	var sb := b.get_theme_stylebox("normal") if b is Button else null
	if sb is StyleBoxFlat:
		return (sb as StyleBoxFlat).corner_radius_top_left
	return int((sb as StyleBoxTexture).texture_margin_left) if sb is StyleBoxTexture else 14


static func _tras_accion(quienes: Array, radio: int) -> void:
	var p := _donde(quienes)
	var r: Rect2 = quienes[0]  # el de antes de hundirse
	if p != null and p.is_visible_in_tree() and p.get_viewport_rect().encloses(r):
		poner(p, r, radio)


static func _donde(quienes: Array) -> Control:
	## La vista más cercana que sigue en pie, o null si la acción cerró una hoja o cambió de pantalla: ahí ya no hay nada que confirmar.
	for par: Array in quienes.slice(1):
		var p := (par[0] as WeakRef).get_ref() as Control
		if p == null or not p.is_inside_tree() or not TransicionVista.vivo(p):
			if bool(par[1]):  # era una hoja (atiende el botón Atrás)
				return null
			continue
		if p is Container or p is BaseButton:  # los contenedores se rehacen contando a sus hijos: el eco va en una vista sin orden propio
			continue
		return null if p.get_parent() is Window else p
	return null


static func poner(anfitrion: Control, r: Rect2, radio: int) -> EcoBoton:
	if not Movimiento.activo():
		return null
	if is_instance_valid(_vivo):
		_vivo.queue_free()
	var e := EcoBoton.new()
	e.name = "EcoBoton"
	e.mouse_filter = Control.MOUSE_FILTER_IGNORE
	e.top_level = true
	if not _filos.has(radio):
		var s := StyleBoxFlat.new()
		s.draw_center = false
		s.border_color = Tema.ORO
		s.set_border_width_all(2)
		s.set_corner_radius_all(radio + 2)
		_filos[radio] = s
	e.add_theme_stylebox_override("panel", _filos[radio])
	anfitrion.add_child(e)
	e.global_position = r.position
	e.size = r.size
	e.modulate.a = 0.9
	_vivo = e
	var tw := e.create_tween().set_parallel(true).set_ease(Tween.EASE_OUT)
	tw.tween_property(e, "modulate:a", 0.0, DUR).set_trans(Tween.TRANS_SINE)
	if Movimiento.intenso():  # «Reducir movimiento»: solo se apaga, no se abre
		tw.tween_property(e, "global_position", r.position - Vector2(ABRE, ABRE), DUR).set_trans(Tween.TRANS_CUBIC)
		tw.tween_property(e, "size", r.size + Vector2(ABRE, ABRE) * 2.0, DUR).set_trans(Tween.TRANS_CUBIC)
	tw.chain().tween_callback(e.queue_free)
	return e
