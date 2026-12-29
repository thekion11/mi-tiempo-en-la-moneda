class_name MesaObra
extends PanelContainer
## La mesa bajo el mapa donde se construye una línea: un título, una frase, la mano de cartas y un solo botón. En el computador va al costado y
## encima de la mano muestra la carta del proyecto. No decide nada: la pantalla le dice qué mostrar y escucha.

const ANCHO := 440.0  # de la mesa en el computador
const PAUSA_MS := 350

signal seguir  # el botón, o jugar la carta elegida
signal elegida(id: String)
signal cambio_alto

var mano: ManoLinea
var frase: Label
var boton: Button
var vivo: VBoxContainer
var _paso: Label
var _titulo: Label
var _ancha := false
var _hace := ""
var _listo_ms := 0


static func crear(ancha: bool) -> MesaObra:
	var m := MesaObra.new()
	m.name = "Mesa"
	m._ancha = ancha
	m.mouse_filter = Control.MOUSE_FILTER_STOP
	var sb := Tema.caja_degradada(Color("#15405F"), Color("#081B2C"), 0 if ancha else 22, Color(Tema.ORO, 0.55), 0 if ancha else 1)
	sb.content_margin_left = 14.0
	sb.content_margin_right = 14.0
	sb.content_margin_top = 12.0 if not ancha else Tema.margen_superior() + 8.0
	sb.content_margin_bottom = maxf(12.0, Tema.margen_inferior())
	m.add_theme_stylebox_override("panel", sb)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 4)
	m.add_child(v)
	m._paso = Tema.etiqueta("", 11, Tema.ORO, true)
	m._titulo = Tema.etiqueta("", 20, Tema.TEXTO, true)
	v.add_child(m._paso)
	v.add_child(m._titulo)
	if ancha:
		var sc := ScrollContainer.new()  # con letra grande se desliza: el botón nunca queda fuera
		sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
		sc.size_flags_vertical = Control.SIZE_EXPAND_FILL
		m.vivo = VBoxContainer.new()
		m.vivo.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		m.vivo.size_flags_vertical = Control.SIZE_EXPAND_FILL
		m.vivo.alignment = BoxContainer.ALIGNMENT_CENTER
		sc.add_child(m.vivo)
		v.add_child(sc)
	m.frase = Tema.etiqueta("", 13, Tema.TEXTO_SUAVE)
	m.frase.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	v.add_child(m.frase)
	m.mano = ManoLinea.new()
	m.mano.name = "ManoLinea"
	m.mano.elegida.connect(m.elegida.emit)
	m.mano.jugada.connect(func(_id: String) -> void: m._pedir())
	v.add_child(m.mano)
	m.boton = Barras.boton_jugar()
	m.boton.name = "Seguir"
	m.boton.custom_minimum_size = Vector2(0, 52)
	m.boton.add_theme_font_size_override("font_size", 16)
	m.boton.pressed.connect(m._pedir)
	v.add_child(m.boton)
	return m


func poner(anclar_en: Control) -> void:
	## Se ancla: abajo en el teléfono, a la derecha en el computador.
	anclar_en.add_child(self)
	if _ancha:
		set_anchors_and_offsets_preset(Control.PRESET_RIGHT_WIDE)
		offset_left = -ANCHO
		return
	set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	grow_vertical = Control.GROW_DIRECTION_BEGIN
	minimum_size_changed.connect(_achicar, CONNECT_DEFERRED)
	resized.connect(cambio_alto.emit)
	_achicar()


func _achicar() -> void:
	offset_top = offset_bottom  # crece hacia arriba lo justo: si no, se queda con el alto de la mano anterior


func _pedir() -> void:
	## Un doble toque no pasa dos pantallas: al cambiar lo que hace el botón, descansa un momento.
	if not boton.disabled and Time.get_ticks_msec() >= _listo_ms:
		seguir.emit()


func mostrar(x: Dictionary) -> void:
	## Lo que hay en la mesa: {paso, titulo, frase, malo, cartas, sel, boton, activo, grande}. Lo que falta queda vacío.
	_paso.text = String(x.get("paso", ""))
	_paso.visible = _paso.text != ""
	_titulo.text = String(x.get("titulo", ""))
	_titulo.visible = _titulo.text != ""
	frase.text = String(x.get("frase", ""))
	frase.visible = frase.text != "" or not bool(x.get("en_mesa", false))
	frase.custom_minimum_size = Vector2(0, 40.0 * Ajustes.escala_texto())
	frase.add_theme_color_override("font_color", Tema.BAJA_TEXTO if bool(x.get("malo", false)) else Tema.TEXTO_SUAVE)
	var hace := String(x.get("paso", "")) + String(x.get("boton", ""))
	if hace != _hace:
		_hace = hace
		_listo_ms = Time.get_ticks_msec() + PAUSA_MS
	boton.text = String(x.get("boton", ""))
	boton.disabled = not bool(x.get("activo", true))
	var baja := Tema.pantalla_baja() and not _ancha
	var muchas := (x.get("cartas", []) as Array).size() > 2
	mano.escala = (0.95 if baja else (1.05 if _ancha else (1.08 if muchas else 1.34))) if bool(x.get("grande", false)) else (1.12 if _ancha else (0.84 if baja else 1.0))
	mano.filas = 2 if bool(x.get("en_mesa", false)) and (x["cartas"] as Array).size() > 3 else 1
	if mano.filas == 2:
		mano.escala = 0.74 if baja else 0.96
	mano.custom_minimum_size = Vector2(0, mano.alto())
	mano.pintar(x.get("cartas", []), String(x.get("sel", "")))
