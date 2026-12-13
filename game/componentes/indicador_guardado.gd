class_name IndicadorGuardado
extends Control
## Aviso discreto «Guardado» (§FB, docs/MEJORAS_PRUEBA_03DIC.md #243): un ícono pequeño sobre la palabra, en la esquina inferior derecha que la
## pantalla del día deja libre (PR-02: junto a «Terminar semana», sobre la barra de pestañas),
## cada vez que la semana cerrada queda guardada (Main.guardar, tras escribir el guardado completo). Aparece, se queda un momento y se va.
## No recibe toques ni lo oculta una vista opaca (meta «sin_tapa»). Solo presentación.

const NOMBRE := "IndicadorGuardado"
const VISIBLE_S := 1.6  # segundos a la vista antes de desvanecerse
const ANCHO := 64.0
const ALTO := 44.0
const SOBRE_BARRA := 70.0  # alto de la barra de pestañas de abajo: el aviso queda justo encima

var _tween: Tween


static func mostrar(padre: Node) -> IndicadorGuardado:
	## Muestra el aviso en `padre` (Main): reutiliza el que ya existe y lo deja encima de todo.
	var ind := padre.get_node_or_null(NOMBRE) as IndicadorGuardado
	if ind == null:
		ind = IndicadorGuardado.new()
		ind.name = NOMBRE
		padre.add_child(ind)
	padre.move_child(ind, padre.get_child_count() - 1)
	ind._animar()
	return ind


func _init() -> void:
	set_meta("sin_tapa", true)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	custom_minimum_size = Vector2(ANCHO, ALTO)
	size = Vector2(ANCHO, ALTO)
	var caja := PanelContainer.new()
	caja.mouse_filter = Control.MOUSE_FILTER_IGNORE
	caja.add_theme_stylebox_override("panel", Tema.caja(Color(Tema.OCEANO, 0.86), 14, Color(Tema.ORO, 0.7), 1))
	caja.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(caja)
	var h := VBoxContainer.new()
	h.mouse_filter = Control.MOUSE_FILTER_IGNORE
	h.alignment = BoxContainer.ALIGNMENT_CENTER
	h.add_theme_constant_override("separation", 2)
	caja.add_child(h)
	var icono := Control.new()  # visto dentro de un círculo, dibujado (sin emojis)
	icono.custom_minimum_size = Vector2(14, 14)
	icono.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	icono.mouse_filter = Control.MOUSE_FILTER_IGNORE
	icono.draw.connect(func() -> void:
		icono.draw_arc(Vector2(7, 7), 6.0, 0.0, TAU, 20, Tema.ORO, 1.5, true)
		icono.draw_polyline(PackedVector2Array([Vector2(4.0, 7.2), Vector2(6.3, 9.4), Vector2(10.2, 4.8)]), Tema.ORO, 1.6, true))
	h.add_child(icono)
	var et := Tema.etiqueta_corta("Guardado", 10, Tema.CREMA, false, 600)
	et.name = "Texto"
	et.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	h.add_child(et)
	visible = false


func _colocar() -> void:
	## Abajo a la derecha, sobre la barra de pestañas y la de gestos (zona segura), sin tapar el botón central.
	var r := get_parent() as Control
	var area := r.size if r != null and r.size != Vector2.ZERO else get_viewport_rect().size
	position = Vector2(area.x - ANCHO - 4.0, area.y - ALTO - SOBRE_BARRA - Tema.margen_inferior())


func _animar() -> void:
	_colocar()
	visible = true
	if _tween != null and _tween.is_valid():
		_tween.kill()
	_tween = create_tween()
	if Movimiento.activo():
		modulate.a = 0.0
		_tween.tween_property(self, "modulate:a", 1.0, 0.2)
	else:
		modulate.a = 1.0
	_tween.tween_interval(VISIBLE_S)
	if Movimiento.activo():
		_tween.tween_property(self, "modulate:a", 0.0, 0.35)
	_tween.tween_callback(func() -> void: visible = false)
