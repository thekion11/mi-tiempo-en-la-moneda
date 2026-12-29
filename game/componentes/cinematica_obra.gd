class_name CinematicaObra
extends Control
## Cinemática de inauguración del transporte público (dueño, 23-dic-2026: «ver en una cinematica el proyecto a detalle, sobretodo el
## trasnporte publico»). Después de cortar la cinta, la maqueta de la obra (MaquetaObra) toma por toma: en el Metro bajas por la
## escalera mecánica, se encienden las luces del andén, entra el tren, el túnel pasa con los nombres de tus estaciones y la línea queda
## en el mapa. Tomas, cámaras y textos en data/inauguraciones.json (FamiliaObra); misma base que CinematicaLegado: avance `t` de 0 a 1,
## se salta con un toque (o Atrás, Escape o Enter) y `al_terminar` corre una sola vez.
## - Completa (~9 s) la primera vez que se inaugura la familia en la partida y siempre en las obras del Comité; las siguientes, corta
##   (~5 s: la primera toma, la del medio y la última).
## - Sobria (sin multitud ni chistes, con el remate «La obra queda en servicio.») en crisis, dictadura o familia sobria.
## - Sin animaciones no aparece; con «Reducir movimiento», tres tomas quietas con fundido. Solo presentación.

const DURACION_COMPLETA := 9.0
const DURACION_CORTA := 5.0
const DURACION_QUIETA := 6.0
const VELO := 0.12  # parte de cada toma que dura el fundido de su texto (y del velo en las tomas quietas)

var obra: Dictionary = {}
var fid: String = ""
var vals: Dictionary = {}
var completa := true
var sobria := false
var quieta := false  # «Reducir movimiento»: tomas quietas con fundido
var remate := ""
var trazado: Array = []  # puntos de la línea del jugador (para la toma del mapa)
var al_terminar: Callable
var _tramos: Array = []  # {toma, g0, g1}
var _actual := -1
var _maqueta: MaquetaObra
var _saliendo := false
var _terminado := false
var _g := 0.0
var _panel: PanelContainer
var _textos: Dictionary = {}
var _velo: ColorRect
var _cartel: PanelContainer
var _mapa: Control


static func mostrar(capa: Control, motor: MotorTurno, p_obra: Dictionary, fin: Callable, maqueta: MaquetaObra = null,
		p_completa: int = -1, p_sobria: int = -1) -> CinematicaObra:
	## La pone sobre `capa` si la familia de la obra lleva cinemática y hay animaciones; si no, llama a `fin` al tiro (y libera la
	## maqueta que le pasaron). `p_completa` y `p_sobria` en 0 o 1 los fuerzan (solo para los videos de muestra).
	var f := FamiliaObra.para_mostrar(p_obra, motor)
	if not FamiliaObra.cinematica(f) or not Movimiento.activo():
		if maqueta != null:
			maqueta.queue_free()
		fin.call()
		return null
	if maqueta == null:
		maqueta = MaquetaObra.crear(f, UrbanoBase.COLOR_PROPIA)
	if maqueta == null:
		fin.call()
		return null
	var c := CinematicaObra.new()
	c.name = "CinematicaObra"
	c.obra = p_obra
	c.fid = f
	c.vals = FamiliaObra.valores(p_obra, motor)
	c.completa = FamiliaObra.completa(p_obra, motor) if p_completa < 0 else p_completa == 1
	c.sobria = FamiliaObra.sobria(motor, f) if p_sobria < 0 else p_sobria == 1
	c.quieta = not Movimiento.intenso()
	c.remate = FamiliaObra.remate(p_obra, motor, c.sobria)
	var ln := FamiliaObra.linea_de(p_obra, motor)
	c.trazado = ln.get("trazado", []) if not ln.is_empty() else []
	c.al_terminar = fin
	c._maqueta = maqueta
	capa.add_child(c)
	return c


static func tramos_de(tomas: Array, p_completa: bool, p_quieta: bool) -> Array:
	## Las tomas que se ven y su parte de la secuencia: completas con sus propios tramos; cortas o quietas, la primera, la del medio y
	## la última en tercios iguales.
	var res: Array = []
	if tomas.is_empty():
		return res
	if p_completa and not p_quieta:
		for tm in tomas:
			res.append({"toma": tm, "g0": float(tm["desde"]), "g1": float(tm["hasta"])})
		return res
	var idx: Array[int] = [0]
	for i in [tomas.size() / 2, tomas.size() - 1]:
		if not idx.has(i):
			idx.append(i)
	for k in range(idx.size()):
		res.append({"toma": tomas[idx[k]], "g0": float(k) / float(idx.size()), "g1": float(k + 1) / float(idx.size())})
	return res


func duracion() -> float:
	if quieta:
		return DURACION_QUIETA
	return DURACION_COMPLETA if completa else DURACION_CORTA


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	set_meta("atras", salir)
	gui_input.connect(func(ev: InputEvent) -> void:
		if (ev is InputEventMouseButton or ev is InputEventScreenTouch) and ev.pressed:
			salir())
	var fondo := ColorRect.new()
	fondo.color = Tema.OCEANO
	fondo.mouse_filter = Control.MOUSE_FILTER_IGNORE
	fondo.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(fondo)
	if _maqueta.get_parent() != null:
		_maqueta.reparent(self, false)
	else:
		add_child(_maqueta)
	_maqueta.girar_solo = false
	_maqueta.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_mapa = Control.new()
	_mapa.name = "MapaLinea"
	_mapa.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_mapa.draw.connect(_dibujar_mapa)
	add_child(_mapa)
	_armar_textos()
	_velo = ColorRect.new()
	_velo.color = Tema.OCEANO
	_velo.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_velo.modulate.a = 0.0
	add_child(_velo)
	_tramos = tramos_de(FamiliaObra.familia(fid).get("tomas", []), completa, quieta)
	_ubicar.call_deferred()
	_avanzar(0.0)
	modulate.a = 0.0
	TapaOpaca.cubrir(self)  # fondo opaco: entera, la semana de abajo no se dibuja (arreglo 3 del plan de rendimiento)
	var tw := create_tween()
	tw.tween_property(self, "modulate:a", 1.0, 0.4)
	tw.parallel().tween_method(_avanzar, 0.0, 1.0, duracion())
	tw.tween_interval(1.2)
	tw.tween_callback(salir)
	Feedback.sonar("pagina" if sobria else "multitud")


func _armar_textos() -> void:
	_panel = PanelContainer.new()
	_panel.name = "PanelTexto"
	_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_panel.add_theme_stylebox_override("panel", Tema.caja(Color(Tema.OCEANO, 0.86), 0, Color(Tema.CREMA if sobria else Tema.ORO, 0.5), 0))
	add_child(_panel)
	var col := VBoxContainer.new()
	col.mouse_filter = Control.MOUSE_FILTER_IGNORE
	col.add_theme_constant_override("separation", 6)
	_panel.add_child(col)
	var acento := Tema.CREMA if sobria else Tema.ORO
	var cab := "%s · %s" % [FamiliaObra.nombre(fid).to_upper(), String(vals.get("region", "")).to_upper()]
	_textos["cabecera"] = Tema.etiqueta(cab, 11, acento, true)
	_textos["toma"] = Tema.etiqueta("", 22, Tema.TEXTO, true)
	_textos["remate"] = Tema.etiqueta(remate, 15, Tema.TEXTO_SUAVE)
	_textos["saltar"] = Tema.etiqueta(Idioma.t("Toca para seguir"), 11, Tema.TEXTO_SUAVE)
	for k in ["cabecera", "toma", "remate", "saltar"]:
		var l: Label = _textos[k]
		l.mouse_filter = Control.MOUSE_FILTER_IGNORE
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		col.add_child(l)
	(_textos["remate"] as Label).modulate.a = 0.0
	_cartel = PanelContainer.new()  # cartel de estación que pasa en el túnel
	_cartel.name = "CartelEstacion"
	_cartel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_cartel.add_theme_stylebox_override("panel", Tema.caja(Tema.CREMA, 6, UrbanoBase.COLOR_PROPIA, 4))
	var nom := Tema.etiqueta("", 16, Tema.TINTA, true)
	nom.name = "Nombre"
	nom.autowrap_mode = TextServer.AUTOWRAP_OFF
	nom.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_cartel.add_child(nom)
	_cartel.visible = false
	add_child(_cartel)


func _unhandled_input(ev: InputEvent) -> void:
	if ev.is_action_pressed("ui_cancel") or ev.is_action_pressed("ui_accept"):
		get_viewport().set_input_as_handled()
		salir()


func salir() -> void:
	## Termina (por el final o por un toque): se desvanece y llama a `al_terminar` una sola vez.
	if _saliendo:
		return
	_saliendo = true
	if not is_inside_tree():
		_terminar()
		return
	var tw := create_tween()
	tw.tween_property(self, "modulate:a", 0.0, 0.3)
	tw.tween_callback(_terminar)


func _terminar() -> void:
	if _terminado:
		return
	_terminado = true
	if al_terminar.is_valid():
		al_terminar.call()
	queue_free()


func _horizontal() -> bool:
	return size.x > size.y


func _notification(what: int) -> void:
	if what == NOTIFICATION_RESIZED and is_instance_valid(_panel):
		_ubicar()


func _ubicar() -> void:
	## Vertical: la maqueta en los dos tercios de arriba y el texto abajo. Horizontal: la maqueta entera y el texto en una franja
	## inferior, con la letra 1,5 veces más grande.
	var h := _horizontal()
	var escala := 1.5 if h else 1.0
	for par in [["cabecera", 11], ["toma", 22], ["remate", 15], ["saltar", 11]]:
		(_textos[par[0]] as Label).add_theme_font_size_override("font_size", roundi(float(par[1]) * escala))
	(_cartel.get_node("Nombre") as Label).add_theme_font_size_override("font_size", roundi(16.0 * escala))
	var margen := Disposicion.lado(20.0, 900.0) if not h else size.x * 0.06
	if h:
		_maqueta.position = Vector2.ZERO
		_maqueta.size = size
		var alto := size.y * 0.3
		_panel.position = Vector2(0.0, size.y - alto)
		_panel.size = Vector2(size.x, alto)
	else:
		var arriba := size.y * 0.66
		_maqueta.position = Vector2.ZERO
		_maqueta.size = Vector2(size.x, arriba)
		_panel.position = Vector2(0.0, arriba)
		_panel.size = Vector2(size.x, size.y - arriba)
	_panel.add_theme_stylebox_override("panel", _caja_panel(margen, 18.0 * escala))
	_mapa.position = Vector2.ZERO
	_mapa.size = _maqueta.size
	_velo.position = Vector2.ZERO
	_velo.size = size
	_mapa.queue_redraw()


func _caja_panel(margen: float, arriba: float) -> StyleBoxFlat:
	var sb := Tema.caja(Color(Tema.OCEANO, 0.9 if _horizontal() else 1.0), 0, Color(Tema.CREMA if sobria else Tema.ORO, 0.5), 0)
	sb.content_margin_left = margen
	sb.content_margin_right = margen
	sb.content_margin_top = arriba
	sb.content_margin_bottom = arriba
	sb.border_width_top = 2
	return sb


func _avanzar(g: float) -> void:
	## La secuencia: toma por toma, el avance de la maqueta, la cámara y el texto con su fundido; al final, el remate.
	_g = g
	if _tramos.is_empty():
		return
	var k := _tramos.size() - 1
	for i in range(_tramos.size()):
		if g < float(_tramos[i]["g1"]):
			k = i
			break
	var tr: Dictionary = _tramos[k]
	var toma: Dictionary = tr["toma"]
	var f := clampf((g - float(tr["g0"])) / maxf(0.001, float(tr["g1"]) - float(tr["g0"])), 0.0, 1.0)
	var fm := 0.5 if quieta else f  # tomas quietas: la cámara y la maqueta en la mitad de la toma
	var td := float(toma["desde"])
	_maqueta.poner_t(td + fm * (float(toma["hasta"]) - td))
	_maqueta.camara_toma(String(toma.get("camara", "")), fm)
	var l: Label = _textos["toma"]
	if k != _actual:
		_actual = k
		l.text = FamiliaObra.texto_toma(toma, vals)
		accessibility_name = l.text
	var ultimo := k == _tramos.size() - 1
	var entra := clampf(f / VELO, 0.0, 1.0)
	var sale := 1.0 if ultimo else clampf((1.0 - f) / VELO, 0.0, 1.0)
	l.modulate.a = minf(entra, sale)
	_velo.modulate.a = (1.0 - minf(entra, sale)) * 0.9 if quieta else 0.0
	(_textos["remate"] as Label).modulate.a = clampf((g - 0.9) / 0.06, 0.0, 1.0) if remate != "" else 0.0
	_cartel_estacion(String(toma.get("camara", "")), f)
	_mapa.queue_redraw()


func _cartel_estacion(camara: String, f: float) -> void:
	## En el túnel, el nombre de cada estación pasa por la ventana, una tras otra.
	var est: Array = vals.get("estaciones", [])
	_cartel.visible = camara == "tunel" and est.size() >= 2 and not quieta
	if not _cartel.visible:
		return
	var i := clampi(int(f * float(est.size())), 0, est.size() - 1)
	(_cartel.get_node("Nombre") as Label).text = String(est[i])
	var fi := f * float(est.size()) - float(i)
	_cartel.modulate.a = clampf(minf(fi, 1.0 - fi) * 6.0, 0.0, 1.0)
	_cartel.reset_size()
	_cartel.position = Vector2((_maqueta.size.x - _cartel.size.x) * 0.5, _maqueta.size.y * 0.16)


func _dibujar_mapa() -> void:
	## Toma final del Metro: la línea del jugador dibujada sobre la ciudad, estación por estación.
	if _actual < 0 or _actual >= _tramos.size() or trazado.size() < 2:
		return
	if String(_tramos[_actual]["toma"].get("camara", "")) != "mapa":
		return
	var tr: Dictionary = _tramos[_actual]
	var f := clampf((_g - float(tr["g0"])) / maxf(0.001, float(tr["g1"]) - float(tr["g0"])), 0.0, 1.0)
	var caja := Rect2(Vector2(trazado[0][0], trazado[0][1]), Vector2.ZERO)
	for q in trazado:
		caja = caja.expand(Vector2(float(q[0]), float(q[1])))
	var area := Rect2(_mapa.size * Vector2(0.15, 0.18), _mapa.size * Vector2(0.7, 0.64))
	var esc := minf(area.size.x / maxf(caja.size.x, 0.0001), area.size.y / maxf(caja.size.y, 0.0001))
	var org := area.position + (area.size - caja.size * esc) * 0.5
	var pts := PackedVector2Array()
	var hasta := clampi(ceili(f * 1.6 * float(trazado.size())), 2, trazado.size())
	for i in range(hasta):
		pts.append(org + (Vector2(float(trazado[i][0]), float(trazado[i][1])) - caja.position) * esc)
	_mapa.draw_polyline(pts, Color(Tema.OCEANO, 0.6), 12.0, true)
	_mapa.draw_polyline(pts, UrbanoBase.COLOR_PROPIA, 7.0, true)
	for p in [pts[0], pts[pts.size() - 1]]:
		_mapa.draw_circle(p, 8.0, Tema.CREMA)
		_mapa.draw_circle(p, 5.0, UrbanoBase.COLOR_PROPIA)
