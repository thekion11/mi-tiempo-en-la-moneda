class_name PanelRespuesta
extends Control
## Hoja para responder algo que pasa en una de tus líneas (PanelDiaRed, PanelImprevisto): qué pasó, cómo está y tres salidas en cartas con su dibujo y lo que
## mueven; tocas una para ver qué pasaría y la juegas; después, cómo salió. Quien hereda dice de dónde sale cada dato. Solo presentación.

var motor: MotorTurno
var al_cambio := Callable()
var _col: VBoxContainer
var _dia := {}
var _res := {}
var _mano: Array[CartaMano] = []
var _sel := -1
var _detalle: Label
var _jugar: Button


func _preparar(p_nombre: String, p_motor: MotorTurno, p_al_cambio: Callable) -> void:
	name = p_nombre
	motor = p_motor
	al_cambio = p_al_cambio
	set_meta("atras", _salir)  # botón Atrás de Android: si ya respondiste, avisa igual que «Seguir»


# ---------------------------------------------------------------- lo que dice cada pantalla
func _abierto() -> Dictionary:
	## Lo que espera respuesta: {id, lin, linea, datos: {titulo, texto, opciones}}; {} si no hay.
	return {}


func _antetitulo() -> String:
	return ""


func _ayuda_antetitulo() -> String:
	return RedCrecimiento.nombre(_dia["linea"])


func _marcas() -> Dictionary:
	## Lo que reemplaza a cada marca {…} de los textos.
	return {}


func _escena() -> Control:
	return null


func _estado_hoy() -> String:
	return ""


func _prever(_k: int) -> Dictionary:
	return {}


func _nota(_p: Dictionary) -> String:
	## Qué cuesta, qué necesita y qué riesgo tiene una salida, en palabras.
	return ""


func _fichas(_p: Dictionary) -> Array:
	## Lo mismo en corto, para la carta: [[texto, 1 bueno · -1 malo · 0 neutro]].
	return []


static func caja_corta(p: Dictionary) -> String:
	## El costo como se lee: con dos decimales si es muy chico o si no alcanza (si no, «cuesta 0,3» y «tienes 0,3» se contradicen).
	return Tema.dec(-float(p["caja"]), 2 if -float(p["caja"]) < 0.05 or String(p["razon"]) == "fiscal_insuficiente" else 1)


static func falta_caja(p: Dictionary, m: MotorTurno) -> Array:
	## La ficha de una carta que hoy no alcanzas a pagar: cuánto te falta.
	return [Idioma.t("Falta caja: %s") % Tema.dec(maxf(0.01, ceilf((-float(p["caja"]) - m.estado.ind("fiscal")) * 100.0) / 100.0), 2), -1]


func _ficha_caja(p: Dictionary) -> Array:
	## [] si no cuesta nada; si no alcanza, cuánto te falta.
	if float(p["caja"]) > -0.005:
		return []
	if String(p["razon"]) == "fiscal_insuficiente":
		return [falta_caja(p, motor)]
	return [[Idioma.t("Caja −%s") % caja_corta(p), -1]]


func _dibujo(_k: int) -> Callable:
	return Callable()


func _si_no_respondes() -> String:
	return ""


func _responder(_k: int) -> Dictionary:
	return {}


func _como_salio() -> Array:
	## [en palabras, color]: bien, mal, o «tuvo un costo» cuando salió como esperabas pero la gente lo pagó.
	if not bool(_res["bien"]):
		return [Idioma.t("Salió mal"), Tema.mal()]
	return [Idioma.t("Tuvo un costo"), Tema.ORO] if float(_res["ap"]) < 0.0 else [Idioma.t("Salió bien"), Tema.bien()]


func _lo_que_movio() -> Array[String]:
	var ef: Array[String] = []
	if absf(float(_res["ap"])) >= 0.05:
		ef.append(Idioma.t("Aprobación en su región: %s.") % Tema.dec_signo(float(_res["ap"]), 1))
	if absf(float(_res["caja"])) >= 0.05:
		ef.append(Idioma.t("Caja: %s.") % Tema.dec_signo(float(_res["caja"]), 1))
	return ef


func _consejo() -> String:
	return ""


# ---------------------------------------------------------------- la hoja
func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	var velo := ColorRect.new()
	velo.color = Color(0.02, 0.07, 0.12, 0.86)
	velo.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(velo)
	_col = FilasUI.col(10)
	_col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_col.size_flags_vertical = Control.SIZE_EXPAND_FILL
	var tarjeta := FilasUI.tarjeta(FilasUI.scroll(_col))
	tarjeta.name = "Tarjeta"
	HojaCentrada.ubicar(tarjeta)
	add_child(tarjeta)
	HojaCentrada.ajustar_alto(tarjeta, _col)
	_dia = _abierto()
	if _dia.is_empty():
		queue_free()
		return
	_dia["marcas"] = _marcas()
	_armar()


func _salir() -> void:
	if not _res.is_empty() and al_cambio.is_valid():
		al_cambio.call("%s: %s." % [Idioma.t(String(_dia["datos"]["titulo"])), _como_salio()[0].to_lower()])
	queue_free()


func _t(texto: String) -> String:
	return Idioma.t(texto).format(_dia["marcas"])


func _texto(padre: Control, texto: String, tam: int, color: Color, peso: int = 400) -> void:
	padre.add_child(Tema.etiqueta(texto, tam, color, false, peso))


func _armar() -> void:
	for h in _col.get_children():
		_col.remove_child(h)
		h.queue_free()
	var t := FilasUI.col(0)
	var cual := Tema.etiqueta(_antetitulo(), 10, Tema.ORO, true)
	cual.tooltip_text = _ayuda_antetitulo()
	cual.mouse_filter = Control.MOUSE_FILTER_PASS
	t.add_child(cual)
	t.add_child(Tema.etiqueta(Idioma.t(String(_dia["datos"]["titulo"])), 19, Tema.TEXTO, true))
	_col.add_child(t)
	_col.add_child(_escena())
	if not _res.is_empty():
		_final()
		return
	_texto(_col, _t(String(_dia["datos"]["texto"])), 14, Tema.TEXTO)
	_texto(_col, _estado_hoy(), 12, Tema.ORO, 600)
	var fila := HBoxContainer.new()
	fila.name = "Mano"
	fila.add_theme_constant_override("separation", 7)
	var ops: Array = _dia["datos"]["opciones"]
	_mano = []
	for k in range(ops.size()):
		var carta := CartaMano.crear("Opcion%d" % k, _t(String(ops[k]["texto"])), _dibujo(k))  # i18n: no (id o nombre de nodo)
		carta.tocada.connect(_elegir.bind(k))
		_mano.append(carta)
		fila.add_child(carta)
	var aire := MarginContainer.new()  # que no se corte el brillo de la carta elegida
	for lado in ["left", "right"]:
		aire.add_theme_constant_override("margin_" + lado, 6)
	aire.add_child(fila)
	_col.add_child(aire)
	_detalle = Tema.etiqueta("", 13, Tema.TEXTO)
	_detalle.name = "Detalle"
	_col.add_child(_detalle)
	_jugar = Tema.boton("Jugar esta carta", Tema.ORO, Tema.TINTA, 15, 50)
	_jugar.name = "Jugar"
	_jugar.pressed.connect(func() -> void:
		if _sel >= 0 and not _jugar.disabled:
			_decidir(_sel)
		if not _res.is_empty():
			_armar())
	var pie := HBoxContainer.new()
	pie.add_theme_constant_override("separation", 8)
	var luego := Tema.boton("Después", Tema.OCEANO, Tema.TEXTO, 13, 50)
	luego.accessibility_name = Idioma.t("Decidir después")
	luego.name = "Despues"
	luego.pressed.connect(queue_free)
	pie.add_child(luego)
	_jugar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	pie.add_child(_jugar)
	_col.add_child(pie)
	_elegir(-1)


func _elegir(k: int) -> void:
	## Levanta una carta y dice qué pasaría; -1: todavía ninguna.
	_sel = k
	for i in range(_mano.size()):
		var p := _prever(i)
		_mano[i].poner(_fichas(p), i == k, not bool(p["puede"]))
	_jugar.disabled = k < 0 or not bool(_prever(k)["puede"])
	_detalle.text = Idioma.t("Toca una carta para ver qué pasaría.") + " " + _si_no_respondes() if k < 0 else _nota(_prever(k))
	if k >= 0:
		_mano[k].levantar()
		await get_tree().process_frame
		if is_instance_valid(_jugar) and _jugar.is_inside_tree():
			(_col.get_parent() as ScrollContainer).ensure_control_visible(_jugar)


func _decidir(k: int) -> void:
	if not _res.is_empty():
		return
	var r := _responder(k)
	if not bool(r["ok"]):
		if al_cambio.is_valid():
			al_cambio.call(Razones.texto(r))
		queue_free()
		return
	_res = r
	Feedback.sonar("decision")


func _final() -> void:
	_col.add_child(Tema.etiqueta(String(_como_salio()[0]), 15, _como_salio()[1], true))
	_texto(_col, _t(String(_res["texto"])), 16, Tema.TEXTO)
	var ef := _lo_que_movio()
	if not ef.is_empty():
		_texto(_col, " ".join(ef), 12, Tema.ORO, 600)
	_texto(_col, _consejo(), 12, Tema.TEXTO)
	var b := Tema.boton("Seguir", Tema.ORO, Tema.TINTA, 14, 48)
	b.name = "Cerrar"
	b.pressed.connect(_salir)
	_col.add_child(b)
	b.grab_focus()
