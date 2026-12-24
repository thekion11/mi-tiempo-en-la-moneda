class_name CarreraFila
extends Button
## Fila táctil del modo «Carrera desde cero»: ícono en su medallón, título y detalle completos (el alto crece con el texto, sin «…») y fichas con
## los efectos de elegirla. Apagada muestra un candado; elegida, el filo dorado. Un toque cuenta una sola vez: la fila de una pantalla que
## ya se rehízo no vuelve a actuar. Solo presentación.

const NOMBRE_EF := {"reputacion": "Reputación", "red": "Red", "bienestar": "Bienestar", "apoyo_partido": "Apoyo del partido", "gestion": "Gestión", "ahorros": "Ahorros", "deuda": "Deuda"}
const ICONO_EF := {"reputacion": "reputacion", "red": "red", "bienestar": "bienestar", "apoyo_partido": "partido", "gestion": "gestion", "ahorros": "dinero", "deuda": "dinero"}

var alto := 56.0
var _marco: MarginContainer


static func crear(contenido: Control, p_alto: float = 56.0, fondo: Color = FilasUI.HONDO, borde: Color = Color("#2A6290")) -> CarreraFila:
	var b := CarreraFila.new()
	b.alto = maxf(p_alto, Tema.TACTIL)
	b.custom_minimum_size = Vector2(Tema.TACTIL, b.alto)
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	Tema.colorear(b, fondo, Tema.TEXTO, 14, borde, 1)
	b.add_theme_stylebox_override("pressed", Tema.caja(fondo.lightened(0.06), 14, Tema.ORO, 2))
	b.add_theme_stylebox_override("disabled", Tema.caja(Color(FilasUI.HONDO, 0.45), 14, Color("#2A6290", 0.4), 1))
	b.add_theme_stylebox_override("focus", Tema.foco())
	b._marco = MarginContainer.new()
	b._marco.set_anchors_preset(Control.PRESET_FULL_RECT)
	b._marco.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for l in [["left", 10], ["right", 10], ["top", 7], ["bottom", 7]]:
		b._marco.add_theme_constant_override("margin_" + String(l[0]), int(l[1]))
	b._marco.add_child(contenido)
	b.add_child(b._marco)
	b._marco.minimum_size_changed.connect(b._medir)
	return b


func _ready() -> void:
	_medir()


func _medir() -> void:
	## El botón mide lo que pide su texto (con ajuste de línea depende del ancho que le dio su lista).
	var h := maxf(alto, ceilf(_marco.get_combined_minimum_size().y))
	if not is_equal_approx(custom_minimum_size.y, h):
		custom_minimum_size.y = h


func al_tocar(accion: Callable) -> void:
	pressed.connect(func() -> void:
		if vigente(self):
			accion.call())


static func vigente(b: Button) -> bool:
	## Falso si la fila está apagada o su pantalla ya se está reemplazando: un segundo toque en el mismo cuadro no decide otra vez.
	var n: Node = b
	while n != null:
		if n.is_queued_for_deletion():
			return false
		n = n.get_parent()
	return b.is_inside_tree() and not b.disabled


static func con_lineas(lineas: Array, activa: bool, accion: Callable, p_alto: float = 56.0, icono: String = "", efectos: Dictionary = {}, elegida: bool = false) -> CarreraFila:
	## `lineas`: [[texto, tamaño, color, título?], …] como FilasUI.fila_boton, pero enteras.
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 10)
	h.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if icono != "":
		h.add_child(CarreraIcono.medallon(icono, (Tema.ORO if elegida else Tema.CREMA) if activa else Tema.TEXTO_SUAVE, 34.0, elegida))
	var v := FilasUI.col(2)
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var leido: PackedStringArray = []
	for l in lineas:
		if String(l[0]) == "":
			continue
		leido.append(String(l[0]))
		v.add_child(Tema.etiqueta(String(l[0]), int(l[1]), l[2] if activa else Tema.TEXTO_SUAVE, l.size() > 3 and bool(l[3])))
	if not efectos.is_empty():
		var f := fichas(efectos)
		if f != null:
			v.add_child(f)
			leido.append(CarreraTextos.efectos(efectos))
	h.add_child(v)
	if not activa and not elegida:
		h.add_child(CarreraIcono.crear("candado", Tema.TEXTO_SUAVE, 16.0))
	var b := crear(h, p_alto, FilasUI.HONDO, Tema.ORO if elegida else Color("#2A6290"))
	if elegida:
		for e in ["normal", "hover", "pressed", "disabled"]:
			b.add_theme_stylebox_override(e, Tema.caja(Tema.PANEL.lerp(Tema.ORO, 0.1), 14, Tema.ORO, 2))
	b.disabled = not activa
	b.accessibility_name = ". ".join(leido)
	if activa:
		b.al_tocar(accion)
	return b


static func fichas(ef: Dictionary) -> HFlowContainer:
	## Una ficha por efecto («Reputación +3») con su ícono: verde si conviene, coral si no (null si no cambia nada).
	var f := HFlowContainer.new()
	f.mouse_filter = Control.MOUSE_FILTER_IGNORE
	f.add_theme_constant_override("h_separation", 5)
	f.add_theme_constant_override("v_separation", 4)
	for k in ["reputacion", "red", "apoyo_partido", "gestion", "bienestar", "ahorros", "deuda"]:
		if not ef.has(k) or is_zero_approx(float(ef[k])):
			continue
		var x := float(ef[k])
		var val := ("%s%s" % ["+" if x > 0.0 else "−", CarreraTextos.plata(absf(x))]) if k in ["ahorros", "deuda"] else Tema.dec_signo(x, 0)
		var col := Tema.bien() if (x > 0.0) != (k == "deuda") else Tema.mal()
		f.add_child(ficha("%s %s" % [Idioma.t(String(NOMBRE_EF[k])), val], col, String(ICONO_EF[k])))
	if f.get_child_count() == 0:
		f.free()
		return null
	return f


static func ficha(texto: String, color: Color, icono: String = "") -> PanelContainer:
	var p := PanelContainer.new()
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var sb := Tema.caja(Tema.OCEANO.lerp(color, 0.12), 9, Color(color, 0.45), 1)
	sb.content_margin_left = 7
	sb.content_margin_right = 7
	sb.content_margin_top = 2
	sb.content_margin_bottom = 2
	p.add_theme_stylebox_override("panel", sb)
	var h := HBoxContainer.new()
	h.mouse_filter = Control.MOUSE_FILTER_IGNORE
	h.add_theme_constant_override("separation", 4)
	if icono != "":
		h.add_child(CarreraIcono.crear(icono, color, 12.0))
	h.add_child(Tema.etiqueta_corta(texto, Tema.tam_corta(11), color.lerp(Tema.CREMA, 0.35), false, 600))
	p.add_child(h)
	return p


static func acceso(tipo: String, titulo: String, estado: String, destacado: bool) -> CarreraFila:
	## Acceso a una hoja: ícono, nombre y cómo estás en eso; destacado en oro si hoy se puede hacer algo ahí.
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 8)
	h.mouse_filter = Control.MOUSE_FILTER_IGNORE
	h.add_child(CarreraIcono.medallon(tipo, Tema.ORO if destacado else Tema.CREMA, 32.0, destacado))
	var v := FilasUI.col(0)
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.add_child(Tema.etiqueta(titulo, 13, Tema.ORO if destacado else Tema.TEXTO, true))
	v.add_child(Tema.etiqueta(estado, 10, Tema.CREMA if destacado else Tema.TEXTO_SUAVE))
	h.add_child(v)
	var b := crear(h, 58.0, Tema.PANEL.lerp(Tema.ORO, 0.1) if destacado else FilasUI.HONDO, Tema.ORO if destacado else Color("#2A6290"))
	b.accessibility_name = "%s. %s" % [titulo, estado]
	return b
