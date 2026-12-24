class_name ActosFin
extends Control
## Puesta en escena de la pantalla de fin, por actos: la ilustración se acerca despacio, el título cae con peso, el puntaje cuenta y se
## sella, y lo que está más abajo (cifras, logros, gráfico, línea de tiempo) se anima la primera vez que se ve al desplazar la lista.
## Ganar trae luz y confeti; perder apaga la imagen y deja caer ceniza. Un toque en cualquier parte termina el acto en curso y los
## botones responden desde el primer cuadro (la capa no recibe toques). Solo presentación: el texto final siempre está en su nodo.
## Sin animaciones todo queda en su estado final; con «Reducir movimiento» solo hay fundidos y cifras que cuentan.

const ACERCADO := 1.06  # escala final de la ilustración, también sin animaciones
const APAGADO := Color(0.66, 0.7, 0.78)  # tinte de la ilustración en una derrota o una caída
const GIRO_SELLO := -5.0
const FINALES_MALOS := ["crisis", "derrota_electoral"]

var tono: String = "fin_media"  # ImagenFinal.categoria: fin_alta, fin_media, fin_baja, crisis o derrota_electoral
var _sello: PanelContainer
var _onda: float = 1.0  # 0..1 del golpe del sello; en 1 no se dibuja
var _luz: float = 0.0
var _imagen: Control
var _confeti: Particulas
var _tweens: Array[Tween] = []
var _pendientes: Array = []  # [nodo, Callable]: lo que se anima al entrar a la vista
var _lista: ScrollContainer
var _contenido: Control
var _saltando: bool = false


static func crear(p_tono: String, fondo: Control) -> ActosFin:
	var a := ActosFin.new()
	a.tono = p_tono
	a.name = "ActosFin"
	a.mouse_filter = Control.MOUSE_FILTER_IGNORE
	a.set_anchors_preset(Control.PRESET_FULL_RECT)
	a._imagen = fondo.get_node_or_null("Ilustracion") as Control
	return a


func mala() -> bool:
	return tono in FINALES_MALOS


func _ready() -> void:
	set_process_input(Movimiento.activo())
	if _imagen == null:
		return
	acercar(_imagen, 7.0)
	if not mala():
		return
	var fin := _imagen.modulate * APAGADO
	if Movimiento.activo():  # se apaga a la vista: la tw muere con la imagen
		_imagen.create_tween().tween_property(_imagen, "modulate", fin, 1.6).set_delay(0.2).set_trans(Tween.TRANS_SINE)
	else:
		_imagen.modulate = fin


static func acercar(imagen: Control, dur: float) -> void:
	## Acercamiento lento de una ilustración de fondo (TextureRect fuera de contenedores) hasta ACERCADO; una sola vez, sin bucle.
	var centrar := func() -> void: imagen.pivot_offset = Vector2(imagen.size.x * 0.5, imagen.size.y * 0.55)
	imagen.resized.connect(centrar)
	centrar.call()
	imagen.scale = Vector2.ONE * ACERCADO
	if not Movimiento.intenso():
		return
	imagen.scale = Vector2.ONE
	imagen.create_tween().tween_property(imagen, "scale", Vector2.ONE * ACERCADO, dur).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)


# --- Acto 1: el título ---

func titulo(l: Label) -> void:
	## Al ganar cae desde grande y golpea; al perder se asienta despacio, sin golpe.
	if not Movimiento.activo():
		return
	l.modulate.a = 0.0
	var tw := _tween(l)
	if not Movimiento.intenso():
		tw.tween_property(l, "modulate:a", 1.0, 0.3)
		return
	var escala := func(e: float) -> void:
		l.pivot_offset = Vector2(0.0, l.size.y * 0.6)  # crece hacia la derecha: el borde izquierdo no se corta
		l.scale = Vector2.ONE * e
	if mala():
		tw.tween_property(l, "modulate:a", 1.0, 0.7).set_trans(Tween.TRANS_SINE)
		tw.parallel().tween_method(escala, 1.1, 1.0, 0.8).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
		return
	tw.tween_interval(0.12)
	tw.tween_property(l, "modulate:a", 1.0, 0.1)
	tw.parallel().tween_method(escala, 1.7, 0.95, 0.2).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tw.tween_callback(_golpe_titulo)
	tw.tween_method(escala, 0.95, 1.0, 0.24).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func _golpe_titulo() -> void:
	if _saltando:
		return
	Feedback.vibrar(35)
	if _imagen != null:  # tiembla la ilustración, nunca los botones ni el texto
		var y := _imagen.position.y
		var tw := _tween(_imagen)
		for d in [6.0, -3.0, 1.5, 0.0]:
			tw.tween_property(_imagen, "position:y", y + d, 0.05)
	if tono != "fin_baja":
		var luz := _tween(self)
		luz.tween_method(_poner_luz, 0.0, 1.0, 0.25).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
		luz.tween_method(_poner_luz, 1.0, 0.0, 1.7).set_trans(Tween.TRANS_SINE)


func _poner_luz(v: float) -> void:
	_luz = v
	queue_redraw()


# --- Acto 2: el sello del puntaje ---

func sellar(puntaje: int, arriba_de: float, borde_derecho: float) -> void:
	## Sello con el puntaje sobre la ilustración, a la derecha y por encima de `arriba_de` (px). `borde_derecho` es un ancla (0 a 1).
	## En una derrota electoral no hay puntaje que sellar (vale 0).
	if tono == "derrota_electoral":
		return
	var color := Tema.mal() if tono == "crisis" else Tema.ORO
	_sello = PanelContainer.new()
	_sello.name = "SelloPuntaje"
	_sello.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_sello.add_theme_stylebox_override("panel", Tema.caja(Color(Tema.OCEANO, 0.86), 12, color, 3))
	var v := FilasUI.col(0)
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var cifra := Tema.etiqueta_corta(Tema.miles(puntaje), 28, color, true)
	var rotulo := Tema.etiqueta_corta(Idioma.t("puntaje del legado"), 10, Tema.TEXTO, false, 600)
	for l: Label in [cifra, rotulo]:
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		v.add_child(l)
	_sello.add_child(v)
	_sello.rotation_degrees = GIRO_SELLO
	add_child(_sello)
	_sello.custom_minimum_size.x = maxf(104.0, _sello.get_combined_minimum_size().x)  # el ancho no baila mientras cuenta
	var ubicar := func() -> void:
		_sello.size = _sello.get_combined_minimum_size()
		_sello.position = Vector2(size.x * borde_derecho - _sello.size.x - 20.0, arriba_de - _sello.size.y - 16.0)
		_sello.pivot_offset = _sello.size * 0.5
	resized.connect(ubicar)
	_sello.resized.connect(ubicar)
	ubicar.call()
	if not Movimiento.activo():
		return
	contar(cifra, puntaje, 0.42, 0.3)
	_sello.modulate.a = 0.0
	var tw := _tween(_sello)
	tw.tween_interval(0.25)
	tw.tween_property(_sello, "modulate:a", 1.0, 0.12)
	if not Movimiento.intenso():
		return
	_sello.scale = Vector2.ONE * 1.25
	_sello.rotation_degrees = 0.0
	tw.tween_interval(0.38)  # la cifra ya llegó: cae el timbre
	tw.tween_property(_sello, "scale", Vector2.ONE * 0.92, 0.12).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tw.parallel().tween_property(_sello, "rotation_degrees", GIRO_SELLO, 0.12).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tw.tween_callback(_golpe_sello)
	tw.tween_property(_sello, "scale", Vector2.ONE, 0.22).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func _golpe_sello() -> void:
	if _saltando:
		return
	Feedback.sonar("ley_rechazada" if tono == "crisis" else "mazo")
	Feedback.vibrar(50)
	_tween(self).tween_method(func(t: float) -> void:
		_onda = t
		queue_redraw(), 0.0, 1.0, 0.55).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)


func celebrar() -> void:
	## Confeti si el mandato terminó bien (más, si terminó muy bien); ceniza si terminó mal. Un final con baja aprobación queda sobrio.
	if tono == "fin_baja" or not Movimiento.intenso():
		return
	_confeti = Particulas.new()
	_confeti.modo = "confeti"
	_confeti.estilo = "ceniza" if mala() else "eleccion"
	_confeti.cantidad = 16 if mala() else (46 if tono == "fin_alta" else 24)
	_confeti.duracion = 3.5 if mala() else (2.2 if tono == "fin_alta" else 0.8)
	add_child(_confeti)


# --- Acto 3: los bloques y lo que está más abajo ---

func escalonar(cont: Node, demora: float, paso: float, maximo: int, menos: Control = null) -> void:
	## Los primeros `maximo` hijos entran de a uno con un fundido y un leve crecimiento; el resto ya está puesto. `menos` se salta.
	if not Movimiento.activo():
		return
	var i := 0
	for h in cont.get_children():
		if i >= maximo:
			return
		if h is Control and (h as Control).visible and h != menos:
			entrar(h, demora + paso * float(i), 0.96)
			i += 1


func entrar(c: Control, demora: float, desde: float, dur: float = 0.26) -> void:
	## Un bloque se funde y pasa de la escala `desde` a 1 (no toca su posición: sirve dentro de contenedores).
	if not Movimiento.activo():
		return
	var alfa := float(c.get_meta("_alfa", c.modulate.a))  # hay textos que descansan a media tinta
	c.set_meta("_alfa", alfa)
	c.modulate.a = 0.0
	var tw := _tween(c).set_parallel(true).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tw.tween_property(c, "modulate:a", alfa, dur).set_delay(demora)
	if Movimiento.intenso():
		tw.tween_method(func(e: float) -> void:
			c.pivot_offset = c.size * 0.5
			c.scale = Vector2.ONE * e, desde, 1.0, dur).set_delay(demora)


func contar(l: Label, hasta: int, dur: float = 0.6, demora: float = 0.0) -> void:
	## Como Movimiento.contar, pero un toque la termina.
	if not Movimiento.activo() or Movimiento.lector() or hasta == 0:
		l.text = Tema.miles(hasta)
		return
	l.text = Tema.miles(0)
	_tween(l).tween_method(func(x: float) -> void: l.text = Tema.miles(roundi(x)), 0.0, float(hasta), dur).set_delay(demora).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)


func al_ver(nodo: Control, animar: Callable) -> void:
	## `animar` corre una vez, cuando `nodo` entra a la vista de la lista. Hasta entonces el nodo está en su estado final.
	if Movimiento.activo():
		_pendientes.append([nodo, animar])


func vigilar(sc: ScrollContainer, contenido: Control) -> void:
	if _pendientes.is_empty():
		return
	_lista = sc
	_contenido = contenido
	sc.get_v_scroll_bar().value_changed.connect(func(_v: float) -> void: _revisar())
	var tw := _tween(self)  # la primera revisión espera a que la lista tenga sus medidas y entren los botones
	tw.tween_interval(0.35)
	tw.tween_callback(_revisar)


func _revisar() -> void:
	## Se mide contra el desplazamiento nuevo: la lista se reacomoda recién al final del cuadro.
	var hasta := _lista.get_v_scroll_bar().value + _lista.size.y - 28.0
	var quedan: Array = []
	var ahora: Array = []
	for p in _pendientes:
		var n: Variant = p[0]
		if not is_instance_valid(n):
			continue
		(ahora if (n as Control).global_position.y - _contenido.global_position.y < hasta else quedan).append(p)
	_pendientes = quedan
	for p in ahora:
		(p[1] as Callable).call()


func tarjeta_de_tiempo(t: Control) -> void:
	## Un hecho de la línea de tiempo: un trazo dorado une las tarjetas y baja hasta el punto de cada una cuando se ve.
	t.set_meta("trazo", 1.0)
	t.draw.connect(func() -> void:
		var k := float(t.get_meta("trazo"))
		t.draw_rect(Rect2(4.0, -8.0, 2.0, (t.size.y + 8.0) * k), Color(Tema.ORO, 0.55))
		t.draw_circle(Vector2(5.0, 17.0), 3.5 * clampf(k * 2.0, 0.0, 1.0), Tema.ORO))
	al_ver(t, func() -> void:
		entrar(t, 0.0, 1.0, 0.3)
		if Movimiento.intenso():
			_tween(t).tween_method(func(k: float) -> void:
				t.set_meta("trazo", k)
				t.queue_redraw(), 0.0, 1.0, 0.45).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT))


func logros(seccion: Control) -> void:
	## Las fichas de logros entran de a una; las nuevas caen como un timbre.
	var chips := seccion.find_children("Logro*", "PanelContainer", true, false)
	if chips.is_empty():
		return
	al_ver(seccion, func() -> void:
		for i in range(chips.size()):
			if is_instance_valid(chips[i]):
				entrar(chips[i], 0.05 * float(mini(i, 10)), 1.35, 0.24))


# --- Saltar ---

func _input(ev: InputEvent) -> void:
	## Un toque termina lo que se esté animando. No consume el evento: el botón que se tocó responde igual.
	if (ev is InputEventMouseButton or ev is InputEventScreenTouch) and ev.is_pressed():
		saltar()


func saltar() -> void:
	_saltando = true
	var corriendo := _tweens
	_tweens = []  # lo que empiece al terminar estos (el acto siguiente) queda anotado: otro toque también lo termina
	for tw in corriendo:
		if tw.is_valid():
			tw.custom_step(60.0)
			tw.kill()
	_saltando = false
	if is_instance_valid(_confeti):
		_confeti.duracion = 0.0  # deja de emitir; lo que ya cae termina de caer


func _tween(n: Node) -> Tween:
	## Tween que muere con su nodo y que `saltar` puede terminar.
	_tweens = _tweens.filter(func(t: Tween) -> bool: return t.is_valid())
	var tw := n.create_tween()
	_tweens.append(tw)
	return tw


func _draw() -> void:
	if _luz > 0.0:  # rayos que se abren desde la ilustración y se apagan
		var c := Vector2(size.x * 0.5, _imagen.size.y * 0.42 if _imagen != null else size.y * 0.2)
		var largo := size.x * 0.75
		for i in range(9):
			var a := PI + PI * (float(i) + 0.5) / 9.0 + 0.12 * (1.0 - _luz)
			var pts := PackedVector2Array([c, c + Vector2.from_angle(a - 0.07) * largo, c + Vector2.from_angle(a + 0.07) * largo])
			draw_polygon(pts, PackedColorArray([Color(Tema.ORO, 0.34 * _luz), Color(Tema.ORO, 0.0), Color(Tema.ORO, 0.0)]))
	if _onda < 1.0 and _sello != null:
		var sb := Tema.caja(Color.TRANSPARENT, 16, Color(Tema.mal() if mala() else Tema.ORO, (1.0 - _onda) * 0.8), 3)
		draw_set_transform(_sello.position + _sello.size * 0.5, deg_to_rad(GIRO_SELLO))
		var r := Rect2(-_sello.size * 0.5, _sello.size).grow(4.0 + 26.0 * _onda)
		draw_style_box(sb, r)
		draw_set_transform(Vector2.ZERO)
