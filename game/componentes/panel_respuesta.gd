class_name PanelRespuesta
extends Control
## Hoja para responder algo que pasa en una de tus líneas (PanelDiaRed, PanelImprevisto): qué pasó, cómo está y tres salidas, cada una con lo
## que cuesta y su riesgo; después, cómo salió. Quien hereda dice de dónde sale cada dato. Solo presentación.

var motor: MotorTurno
var al_cambio := Callable()
var _col: VBoxContainer
var _dia := {}
var _res := {}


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
	t.add_child(Tema.etiqueta(_antetitulo(), 10, Tema.ORO, true))
	t.add_child(Tema.etiqueta(Idioma.t(String(_dia["datos"]["titulo"])), 19, Tema.TEXTO, true))
	_col.add_child(t)
	_col.add_child(_escena())
	_texto(_col, RedCrecimiento.nombre(_dia["linea"]), 12, Tema.TEXTO_SUAVE, 600)
	if not _res.is_empty():
		_final()
		return
	_texto(_col, _t(String(_dia["datos"]["texto"])), 14, Tema.TEXTO)
	_texto(_col, _estado_hoy(), 12, Tema.ORO, 600)
	var ops: Array = _dia["datos"]["opciones"]
	for k in range(ops.size()):
		var p := _prever(k)
		var op := {"texto": _t(String(ops[k]["texto"])), "nota": _nota(p)}
		if float(p["prob_mal"]) > 0.0:
			op["riesgo"] = {}
		var carta := CartaOpcion.crear(op, k)
		if bool(p["puede"]):
			carta.elegida.connect(_decidir.bind(k))  # al instante del toque: si cierras mientras se resalta, la decisión queda
			carta.pressed.connect(_armar)
		else:
			carta.modulate = Color(0.78, 0.78, 0.78)
			(carta.find_child("Opcion%d" % k, true, false) as Button).disabled = true
		_col.add_child(carta)
	_texto(_col, _si_no_respondes(), 12, Tema.TEXTO)
	var luego := Tema.boton("Decidir después", Tema.OCEANO, Tema.TEXTO, 13, 44)
	luego.name = "Despues"
	luego.pressed.connect(queue_free)
	_col.add_child(luego)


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
