class_name TimbreCarta
extends Control
## El cierre de una carta ciudadana (§VC): el timbre de goma que cae sobre la hoja («Resuelto», «Comprometido», «Derivado», «No») o el
## letrero del lugar, que se da vuelta y muestra el nombre nuevo. Con «Reducir movimiento» solo se funde; sin animaciones queda quieto en su
## estado final. Solo presentación.

const TEXTO := {"resolver": "RESUELTO", "comprometer": "COMPROMETIDO", "derivar_bien": "DERIVADO", "derivar_mal": "DERIVADO", "explicar": "NO"}
const GIRO := -7.0

var texto := ""
var letrero := false
var _caja: PanelContainer
var _rotulo: Label


static func timbre(resultado: String) -> TimbreCarta:
	## El timbre de una exigencia respondida; null si ese resultado no lleva timbre.
	return _crear(Idioma.t(String(TEXTO[resultado])), false) if TEXTO.has(resultado) else null


static func cartel(nombre: String) -> TimbreCarta:
	## El letrero del lugar con el nombre que quedó.
	return _crear(nombre, true)


static func _crear(t: String, p_letrero: bool) -> TimbreCarta:
	var s := TimbreCarta.new()
	s.name = "Letrero" if p_letrero else "Timbre"  # i18n: no (id o nombre de nodo)
	s.texto = t
	s.letrero = p_letrero
	s.custom_minimum_size = Vector2(0, 84)
	s.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return s


func _ready() -> void:
	_caja = PanelContainer.new()
	_caja.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var tinta := DibujoCarta.ROJO if texto == Idioma.t("NO") else DibujoCarta.AZUL
	var sb := Tema.caja(DibujoCarta.AZUL if letrero else Color(tinta, 0.08), 6, Tema.CREMA.lightened(0.5) if letrero else tinta, 3)
	for lado in [SIDE_LEFT, SIDE_RIGHT]:
		sb.set_content_margin(lado, 16.0)
	_caja.add_theme_stylebox_override("panel", sb)
	_rotulo = Tema.etiqueta_corta(texto, 20 if letrero else 24, Color.WHITE if letrero else tinta, true)
	_caja.add_child(_rotulo)
	add_child(_caja)
	resized.connect(_centrar)
	_caja.resized.connect(_centrar)
	_centrar()
	if not letrero:
		_caja.rotation_degrees = GIRO
	if not Movimiento.activo():
		return
	if not Movimiento.intenso():
		_caja.modulate.a = 0.0
		_caja.create_tween().tween_property(_caja, "modulate:a", 1.0, 0.3)
	elif letrero:
		_girar()
	else:
		_caja.modulate.a = 0.0
		_caja.scale = Vector2.ONE * 2.2
		var tw := _caja.create_tween()
		tw.tween_interval(0.25)
		tw.tween_property(_caja, "modulate:a", 1.0, 0.06)
		tw.parallel().tween_property(_caja, "scale", Vector2.ONE * 0.94, 0.16).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
		tw.tween_callback(func() -> void: Feedback.vibrar(30))
		tw.tween_property(_caja, "scale", Vector2.ONE, 0.18).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func _girar() -> void:
	## La cara vieja («Sin nombre») gira sobre su eje y vuelve con el nombre.
	_rotulo.text = Idioma.t("SIN NOMBRE")
	var tw := _caja.create_tween()
	tw.tween_interval(0.45)
	tw.tween_property(_caja, "scale:y", 0.0, 0.16).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
	tw.tween_callback(func() -> void: _rotulo.text = texto)
	tw.tween_property(_caja, "scale:y", 1.0, 0.28).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func _centrar() -> void:
	_caja.size = _caja.get_combined_minimum_size()
	if _caja.size.x > size.x and size.x > 0.0 and _rotulo.get_theme_font_size("font_size") > 13:  # un nombre largo baja de cuerpo antes que salirse
		_rotulo.add_theme_font_size_override("font_size", _rotulo.get_theme_font_size("font_size") - 1)
		_centrar.call_deferred()
	_caja.position = (size - _caja.size) * 0.5
	_caja.pivot_offset = _caja.size * 0.5
