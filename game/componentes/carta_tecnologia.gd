class_name CartaTecnologia
extends Control
## Carta permanente de una tecnología (dueño, 7-dic-2026, «si autorizo»): fondo panel con trama técnica tenue, borde celeste
## (Tema.CELESTE) de 2 px con un brillo que late lento (fijo si Movimiento está apagado), ícono pequeño y nombre de la rama en
## la esquina. En recarga se ve apagada con «vuelve en N sem». `n` > 1 la muestra como pila «×N».

signal tocada(id: String)

const ANCHO := 104.0
const ALTO := 170.0
const RADIO := 10.0

var id := ""
var _t := 0.0
var _recargando := false


static func crear(motor: MotorTurno, p_id: String, n: int = 1, elegida: bool = false) -> CartaTecnologia:
	var c := CartaTecnologia.new()
	ProcesoVisible.atar(c)  # #228: en la pila oculta no late
	c.id = p_id
	c.name = "CartaTec_" + p_id
	c.mouse_filter = Control.MOUSE_FILTER_STOP
	c.custom_minimum_size = Vector2(Tema.TACTIL, Tema.TACTIL)
	var mt := motor.mod.tecnologias
	var t := mt.definicion(p_id)
	var rama := String((motor.catalogo_leyes["tecnologias"]["ramas"] as Dictionary).get(String(t.get("rama", "")), ""))
	var falta := mt.recarga_restante(p_id)
	c._recargando = falta > 0
	var col := VBoxContainer.new()
	col.set_anchors_preset(Control.PRESET_FULL_RECT)
	col.offset_left = 7
	col.offset_right = -6
	col.offset_top = 6
	col.offset_bottom = -6
	col.mouse_filter = Control.MOUSE_FILTER_IGNORE
	col.add_theme_constant_override("separation", 2)
	var esq := Tema.etiqueta("   " + rama.to_upper(), 10, Tema.CELESTE, false, 600)  # deja sitio al ícono dibujado
	esq.clip_text = true
	esq.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	col.add_child(esq)
	var nom := Tema.etiqueta(String(t.get("nombre", p_id)), 11 if n == 1 else 10, Tema.TEXTO, false, 600)
	nom.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	nom.size_flags_vertical = Control.SIZE_EXPAND_FILL
	col.add_child(nom)
	var pie := Idioma.t("vuelve en %d sem") % falta if c._recargando else Idioma.t("%d mov") % mt.costo_carta()
	if n > 1:
		pie = "×%d" % n
	var lp := Tema.etiqueta(pie, 10 if c._recargando else 12, Tema.CELESTE if not c._recargando else Tema.TEXTO_SUAVE, true)
	lp.name = "Pie"
	col.add_child(lp)
	c.add_child(col)
	if c._recargando and n == 1:
		c.modulate = Color(1, 1, 1, 0.55)
	if elegida:
		c.scale = Vector2(1.04, 1.04)
	return c


func _gui_input(ev: InputEvent) -> void:
	if ev is InputEventMouseButton and ev.button_index == MOUSE_BUTTON_LEFT and not ev.pressed:
		accept_event()
		tocada.emit(id)


func _process(delta: float) -> void:
	if not Movimiento.activo():
		return
	_t = fmod(_t + delta, RanuraTecnologia.PERIODO_BRILLO)
	if Movimiento.toca_redibujar(self, delta, 15.0):
		queue_redraw()


func brillo() -> float:
	## Opacidad del halo: late entre 0,15 y 0,55 en un periodo de ~3 s; fija con el movimiento apagado o en recarga.
	if _recargando:
		return 0.0
	if not Movimiento.activo():
		return 0.35
	return 0.35 + 0.2 * sin(_t / RanuraTecnologia.PERIODO_BRILLO * TAU)


func _draw() -> void:
	var r := Rect2(Vector2.ZERO, size)
	var sb := StyleBoxFlat.new()
	sb.bg_color = Tema.PANEL
	sb.set_corner_radius_all(int(RADIO))
	sb.border_color = Tema.CELESTE
	sb.set_border_width_all(2)
	var b := brillo()
	if b > 0.0:
		sb.shadow_color = Color(Tema.CELESTE, b)
		sb.shadow_size = 6
	draw_style_box(sb, r)
	var trama := Color(Tema.CELESTE, 0.08)  # trama técnica tenue: cuadrícula de puntos y una pista de circuito
	var y := 10.0
	while y < size.y - 6.0:
		var x := 8.0
		while x < size.x - 6.0:
			draw_rect(Rect2(x, y, 1.0, 1.0), trama)
			x += 9.0
		y += 9.0
	draw_polyline(PackedVector2Array([Vector2(8, size.y - 22), Vector2(size.x * 0.45, size.y - 22), Vector2(size.x * 0.55, size.y - 30), Vector2(size.x - 8, size.y - 30)]), trama, 1.0)
	var ic := Vector2(13, 14)  # ícono: engranaje simple (círculo con dientes)
	draw_arc(ic, 4.5, 0.0, TAU, 16, Tema.CELESTE, 1.5)
	for i in range(6):
		var a := float(i) * TAU / 6.0
		draw_line(ic + Vector2.from_angle(a) * 4.5, ic + Vector2.from_angle(a) * 7.0, Tema.CELESTE, 1.5)
