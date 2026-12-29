class_name Noticiero
extends Control
## Noticiero de la semana (pedido del usuario del 1-dic-2026: «noticias con animación profesional»; docs/DECISIONES.md §CM): antes de los
## eventos de la semana entra una cortina de «última hora» —barrido diagonal, sello EN VIVO, titulares en un tercio inferior que entran uno a
## uno y una cinta que corre con los avisos menores—. Dura un par de segundos, se salta al tocarla y después siguen los eventos de siempre.
## Solo presentación (nunca toca sim/). Sin animaciones, o sin titulares, no aparece: `al_terminar` corre al instante.

const MAX_TITULARES := 3
const ENTRADA := 0.7  # barrido y sello
const POR_TITULAR := 1.15  # lo que cada titular queda en pantalla
const CANAL := "NOTICIERO NACIONAL"  # canal ficticio

var titulares: Array[String] = []
var cinta: Array[String] = []
var al_terminar: Callable
var _barrido := 0.0  # 0 a 1: avance de las franjas diagonales
var _saliendo := false
var _tercio: Control
var _titular: Label
var _cuenta: Label
var _tw: Tween


static func titulares_de(eventos: Array) -> Array[String]:
	## Titulares de la semana: los eventos de pantalla completa, en su orden (hasta MAX_TITULARES). Sin los avisos de memoria (EscenarioEventos):
	## un hecho sensible de una época no entra a la cortina de «última hora» ni a la cinta; se lee en su propia hoja.
	var res: Array[String] = []
	for ev in eventos:
		if bool(ev.get("memoria", false)):
			continue
		if not bool(ev.get("menor", false)) and String(ev.get("titulo", "")) != "" and res.size() < MAX_TITULARES:
			res.append(Idioma.t(String(ev["titulo"])))
	return res


static func cinta_de(eventos: Array) -> Array[String]:
	## Cinta inferior: los avisos menores de la semana y, si sobran titulares, los que no cupieron arriba.
	var res: Array[String] = []
	var mayores := 0
	for ev in eventos:
		var t := String(ev.get("titulo", ""))
		if t == "" or bool(ev.get("memoria", false)):
			continue
		if bool(ev.get("menor", false)):
			res.append(Idioma.t(t))  # sim/ los arma en español (el aviso de la encuesta del plebiscito: FrasesSim)
		else:
			mayores += 1
			if mayores > MAX_TITULARES:
				res.append(Idioma.t(t))
	return res


static func mostrar(capa: Control, eventos: Array, fin: Callable) -> void:
	var tit := titulares_de(eventos)
	if not Movimiento.activo() or tit.is_empty():
		fin.call()
		return
	var n := Noticiero.new()
	n.titulares = tit
	n.cinta = cinta_de(eventos)
	n.al_terminar = fin
	capa.add_child(n)


func _ready() -> void:
	name = tr("Noticiero")
	set_meta("atras", _salir)  # botón Atrás de Android: se salta como al tocarlo
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	gui_input.connect(func(ev: InputEvent) -> void:
		if ev is InputEventMouseButton and ev.pressed:
			_salir())
	Feedback.sonar("evento")
	var lado := Disposicion.lado(20.0, 760.0)
	# Sello central: EN VIVO, ÚLTIMA HORA y el canal.
	var sello := VBoxContainer.new()
	sello.set_anchors_preset(Control.PRESET_FULL_RECT)
	sello.offset_left = lado
	sello.offset_right = -lado
	sello.offset_top = maxf(Tema.margen_superior() + 60.0, Tema.alto_util() * 0.24)
	sello.add_theme_constant_override("separation", 6)
	sello.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(sello)
	var vivo := HBoxContainer.new()
	vivo.add_theme_constant_override("separation", 6)
	var punto := Panel.new()
	punto.custom_minimum_size = Vector2(10, 10)
	punto.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	punto.add_theme_stylebox_override("panel", Tema.caja(Tema.ROJO, 5))
	punto.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vivo.add_child(punto)
	vivo.add_child(Tema.etiqueta_corta("EN VIVO", 11, Tema.TEXTO, true))
	sello.add_child(vivo)
	var hora := Tema.etiqueta_corta("ÚLTIMA HORA", 38, Tema.TEXTO, true)
	sello.add_child(hora)
	var raya := ColorRect.new()
	raya.color = Tema.ORO
	raya.custom_minimum_size = Vector2(0, 4)
	raya.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	raya.mouse_filter = Control.MOUSE_FILTER_IGNORE
	sello.add_child(raya)
	sello.add_child(Tema.etiqueta_corta(CANAL, 12, Tema.ORO, true))
	# Tercio inferior: franja roja con filo dorado y el titular.
	_tercio = PanelContainer.new()
	_tercio.set_anchors_preset(Control.PRESET_FULL_RECT)
	_tercio.anchor_top = 0.56
	_tercio.anchor_bottom = 0.56
	_tercio.offset_left = lado
	_tercio.offset_right = -lado
	_tercio.grow_vertical = Control.GROW_DIRECTION_END
	var est := Tema.caja(Tema.ROJO, 6)
	est.border_color = Tema.ORO
	est.border_width_left = 6
	est.content_margin_left = 16.0
	est.content_margin_right = 14.0
	est.content_margin_top = 10.0
	est.content_margin_bottom = 12.0
	_tercio.add_theme_stylebox_override("panel", est)
	_tercio.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var tv := VBoxContainer.new()
	tv.add_theme_constant_override("separation", 2)
	_cuenta = Tema.etiqueta_corta("", 10, Tema.CREMA, false, 600)
	tv.add_child(_cuenta)
	_titular = Tema.etiqueta("", 19, Tema.TEXTO, true)
	tv.add_child(_titular)
	_tercio.add_child(tv)
	add_child(_tercio)
	# Cinta que corre abajo.
	var texto_cinta := "   ·   ".join(cinta if not cinta.is_empty() else titulares)
	var banda := Panel.new()
	banda.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	banda.offset_top = -(34.0 + Tema.margen_inferior())
	banda.offset_bottom = -Tema.margen_inferior()
	banda.clip_contents = true
	banda.add_theme_stylebox_override("panel", Tema.caja(Tema.ORO, 0))
	banda.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(banda)
	var corre := Tema.etiqueta_corta(texto_cinta, 12, Tema.TINTA, false, 600)
	corre.position = Vector2(maxf(float(Tema.ANCHO), Disposicion.lienzo().x), 8)  # parte del borde derecho también en la banda ancha de escritorio
	banda.add_child(corre)
	# Coreografía.
	modulate.a = 0.0
	sello.modulate.a = 0.0
	sello.position.x = lado - 24.0
	raya.custom_minimum_size.x = 0.0
	_tercio.modulate.a = 0.0
	banda.modulate.a = 0.0
	_tw = create_tween().set_speed_scale(Ajustes.ritmo())
	_tw.set_parallel(true)
	_tw.tween_property(self, "modulate:a", 1.0, 0.14)
	_tw.tween_method(func(x: float) -> void:
		_barrido = x
		queue_redraw(), 0.0, 1.0, ENTRADA).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	_tw.tween_property(sello, "modulate:a", 1.0, 0.22).set_delay(0.16)
	_tw.tween_property(sello, "position:x", lado, 0.34).set_delay(0.16).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_tw.tween_property(raya, "custom_minimum_size:x", 120.0, 0.4).set_delay(0.3).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	_tw.tween_property(banda, "modulate:a", 1.0, 0.2).set_delay(0.3)
	var total := ENTRADA + POR_TITULAR * float(titulares.size())
	create_tween().set_speed_scale(Ajustes.ritmo()).tween_property(corre, "position:x", -corre.get_combined_minimum_size().x * 0.6, total + 0.6).set_delay(0.3)  # tween aparte: no retrasa los titulares
	var pulso := create_tween().set_loops()  # el punto de EN VIVO late
	pulso.tween_property(punto, "modulate:a", 0.25, 0.45)
	pulso.tween_property(punto, "modulate:a", 1.0, 0.45)
	_tw.set_parallel(false)
	_tw.tween_interval(0.02)
	for i in range(titulares.size()):
		_tw.tween_callback(_poner_titular.bind(i))
		_tw.tween_interval(POR_TITULAR)
	_tw.tween_callback(_salir)


func _poner_titular(i: int) -> void:
	_cuenta.text = tr("TITULAR %d DE %d") % [i + 1, titulares.size()] if titulares.size() > 1 else tr("TITULAR DE LA SEMANA")
	_titular.text = titulares[i]
	_tercio.modulate.a = 0.0
	_tercio.position.x = -40.0
	var tw := create_tween().set_parallel(true).set_speed_scale(Ajustes.ritmo())
	tw.tween_property(_tercio, "modulate:a", 1.0, 0.16)
	tw.tween_property(_tercio, "position:x", Disposicion.lado(20.0, 760.0), 0.3).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	if Movimiento.intenso():
		Feedback.vibrar(18)


func _draw() -> void:
	## Fondo: océano casi opaco y dos franjas diagonales (roja y dorada) que cruzan la pantalla al entrar.
	var w := size.x
	var h := size.y
	draw_rect(Rect2(0, 0, w, h), Color(Tema.OCEANO, 0.94))
	var inclinacion := h * 0.22
	var x := lerpf(-w * 0.7 - inclinacion, w * 0.72, _barrido)  # al terminar, las franjas descansan a la derecha como fondo del sello
	var apaga := 1.0 - 0.45 * _barrido
	for franja in [[-w * 0.07, w * 0.04, Color(Tema.ORO, apaga)], [0.0, w * 0.6, Color(Tema.ROJO, apaga)]]:
		var x0: float = x + float(franja[0])
		var ancho: float = franja[1]
		draw_colored_polygon(PackedVector2Array([Vector2(x0 + inclinacion, 0), Vector2(x0 + inclinacion + ancho, 0), Vector2(x0 + ancho, h), Vector2(x0, h)]), franja[2])
	draw_rect(Rect2(0, 0, w, 3), Tema.ROJO)


func _salir() -> void:
	if _saliendo:
		return
	_saliendo = true
	if _tw != null:
		_tw.kill()
	var tw := create_tween().set_speed_scale(Ajustes.ritmo())
	tw.tween_property(self, "modulate:a", 0.0, 0.18)
	tw.tween_callback(func() -> void:
		var fin := al_terminar
		queue_free()
		if fin.is_valid():
			fin.call())
