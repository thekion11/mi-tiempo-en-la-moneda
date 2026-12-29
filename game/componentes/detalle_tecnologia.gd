class_name DetalleTecnologia
extends Control
## Detalle de una tecnología sobre la pantalla: qué hace, qué requiere, qué abre, cuánto tarda, cuánto cuesta y el único botón que investiga
## o cancela (cancelar pide confirmar y avisa que no devuelve lo gastado). Tocar un requisito o algo que abre pasa a su detalle. Se cierra
## con «Cerrar», tocando fuera o con Atrás. Solo llama a motor.mod.tecnologias.

signal cerrado(id: String)  # la última tecnología que se miró

var motor: MotorTurno
var tec := ""
var avisar: Callable
var al_cambio: Callable  # (id): se investigó o canceló
var _tarjeta: PanelContainer
var _scroll: ScrollContainer
var _col: VBoxContainer
var _pie: VBoxContainer
var _confirma := false
var _detras: Control  # lo que queda debajo no recibe el foco del teclado mientras esto está abierto


static func crear(p_motor: MotorTurno, id: String, p_avisar: Callable, p_al_cambio: Callable) -> DetalleTecnologia:
	var d := DetalleTecnologia.new()
	d.name = "DetalleTecnologia"
	d.motor = p_motor
	d.tec = id
	d.avisar = p_avisar
	d.al_cambio = p_al_cambio
	d.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	d.set_meta("atras", d.cerrar)  # botón Atrás de Android y Esc
	return d


func _ready() -> void:
	var velo := ColorRect.new()
	velo.color = Color(Tema.OCEANO.darkened(0.4), 0.8)
	velo.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	CerrarFuera.conectar(velo, cerrar)
	add_child(velo)
	_col = FilasUI.col(10)
	_col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_scroll = ScrollContainer.new()
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_scroll.follow_focus = true
	_scroll.add_child(_col)
	_pie = FilasUI.col(6)
	var marco := FilasUI.col(10)
	marco.add_child(_scroll)
	marco.add_child(_pie)
	_tarjeta = FilasUI.tarjeta(marco, Tema.PANEL)
	_tarjeta.name = "Tarjeta"
	add_child(_tarjeta)
	resized.connect(_medir)
	_col.minimum_size_changed.connect(_medir)
	_pie.minimum_size_changed.connect(_medir)
	_tarjeta.minimum_size_changed.connect(_medir)
	_armar()
	Movimiento.aparecer(_tarjeta)  # crece desde su centro: no toca la posición, que se ajusta al medir los textos


func desde(nodo: Control) -> void:
	## La pantalla que abrió el detalle deja de tomar el foco hasta que se cierre.
	_detras = nodo
	_detras.focus_behavior_recursive = Control.FOCUS_BEHAVIOR_DISABLED


func cerrar() -> void:
	if is_queued_for_deletion():
		return
	if is_instance_valid(_detras):
		_detras.focus_behavior_recursive = Control.FOCUS_BEHAVIOR_INHERITED
	queue_free()
	cerrado.emit(tec)


func _exit_tree() -> void:
	if is_instance_valid(_detras):
		_detras.focus_behavior_recursive = Control.FOCUS_BEHAVIOR_INHERITED


func _medir() -> void:
	## Hoja pegada abajo en el teléfono y centrada en horizontal; tan alta como su contenido, hasta donde alcance la pantalla.
	if _tarjeta == null or size.x < 10.0:
		return
	var ancho := minf(size.x - 24.0, 480.0)
	var tope := size.y - Tema.margen_superior(24.0) - 24.0 - 12.0
	var fijo := _pie.get_combined_minimum_size().y + 10.0 + 28.0
	_scroll.custom_minimum_size.y = clampf(_col.get_combined_minimum_size().y, 60.0, maxf(60.0, tope - fijo))
	var alto := _tarjeta.get_combined_minimum_size().y
	_tarjeta.size = Vector2(ancho, alto)
	_tarjeta.position = Vector2((size.x - ancho) * 0.5, (size.y - alto) * 0.5 if size.x > size.y else size.y - alto - 12.0)


func _ir(id: String) -> void:
	tec = id
	_confirma = false
	_scroll.scroll_vertical = 0
	_armar()
	Movimiento.aparecer(_col)


func _armar() -> void:
	for h in _col.get_children() + _pie.get_children():
		h.get_parent().remove_child(h)
		h.queue_free()
	var mt := motor.mod.tecnologias
	var t := mt.definicion(tec)
	var est := mt.estado_de(tec)
	var color := MarcaTecnologia.color_rama(String(t["rama"]))
	var borde := _tarjeta.get_theme_stylebox("panel") as StyleBoxFlat
	borde.border_color = color
	borde.set_border_width_all(2)
	borde.content_margin_top = 14
	borde.content_margin_bottom = 14
	var cab := HBoxContainer.new()
	cab.add_theme_constant_override("separation", 12)
	var hecho := float(mt.activos().get(tec, 0)) / maxf(1.0, float(t["semanas"]))
	var marca := MarcaTecnologia.crear(String(t["rama"]), est, hecho, 60.0)
	marca.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	cab.add_child(marca)
	var tit := FilasUI.col(1)
	tit.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var cfg: Dictionary = motor.catalogo_leyes["tecnologias"]
	tit.add_child(Tema.etiqueta(Idioma.t(String((cfg["ramas"] as Dictionary).get(String(t["rama"]), t["rama"]))).to_upper(), 10, color, true))
	tit.add_child(Tema.etiqueta(Idioma.t(String(t["nombre"])), 17, Tema.TEXTO, true))
	var e := Tema.etiqueta(NodoTecnologia.dicho(mt, t), 12, Tema.TEXTO_SUAVE)
	e.name = "EstadoTec"
	tit.add_child(e)
	cab.add_child(tit)
	_col.add_child(cab)
	if est == "activa":
		var barra := FilasUI.chip_barra(0.0, color)
		_col.add_child(barra)
		Movimiento.barra(barra, 100.0 * hecho)
	_col.add_child(Tema.etiqueta(_que_hace(t), 13, Tema.TEXTO))
	var datos := HBoxContainer.new()
	datos.add_theme_constant_override("separation", 8)
	datos.add_child(_dato(Idioma.t("Duración"), Tema.cuantos(int(t["semanas"]), "semana", "semanas")))
	datos.add_child(_dato(Idioma.t("Costo por semana"), Idioma.t("≈ US$%d M") % roundi(UnidadFiscal.a_musd(motor.catalogo_leyes, float(t["costo_fiscal_semanal"])))))
	_col.add_child(datos)
	if est == "activa":  # n.º 40: el presupuesto extra a Ciencia la acelera
		var aviso := mt.aviso_impulso(tec)
		var txt := ""
		match aviso:
			"gana":
				txt = Idioma.t("Con el presupuesto extra de Ciencia gana %s días por semana.") % Tema.dec(mt.dias_impulso(tec), 1)
			"sin_caja":
				txt = Idioma.t("La caja está casi vacía: si al empezar la semana no alcanza para su costo, queda en pausa.")
			"puede":
				txt = Idioma.t("¿Más rápido? Dale presupuesto extra a Ciencia, en Hacienda: puede avanzar hasta un %d %% más por semana.") % roundi(100.0 * mt.dias_posibles() / motor.estado.dias_por_turno)
		if txt != "":
			var ayuda := Tema.etiqueta(txt, 12, Tema.bien() if aviso == "gana" else Tema.ORO)
			ayuda.name = "ImpulsoTec"
			_col.add_child(ayuda)
	_relaciones(mt, t)
	_botones(mt, est)


func _que_hace(t: Dictionary) -> String:
	var txt := Idioma.t(String(t.get("texto", "")))
	var eco: Dictionary = t.get("reglas", {}).get("economia_semanal", {})
	if not eco.is_empty():  # §R8: efecto económico que dura mientras la tecnología esté completa
		var nombres: Array[String] = []
		for ind in motor.catalogo_leyes["economia"]["indicadores"]:
			if eco.has(String(ind["id"])):
				nombres.append(Idioma.t(String(ind["nombre"])))
		txt += " " + Idioma.t("Empuja cada semana: %s.") % ", ".join(nombres)
	return txt


func _dato(rotulo: String, valor: String) -> Control:
	var c := FilasUI.col(0)
	c.add_child(Tema.etiqueta(rotulo, 10, Tema.TEXTO_SUAVE))
	c.add_child(Tema.etiqueta(valor, 14, Tema.TEXTO, true))
	var p := FilasUI.tarjeta(c, FilasUI.HONDO)
	p.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	return p


func _relaciones(mt: MotorTecnologias, t: Dictionary) -> void:
	var piden: Array = t.get("requisitos", [])
	var nodos_hab: Array = t.get("requisitos_habilidad", [])
	if piden.is_empty() and nodos_hab.is_empty():
		_col.add_child(Tema.etiqueta("No requiere nada antes.", 12, Tema.TEXTO_SUAVE))
	else:
		_col.add_child(Tema.etiqueta(Idioma.t("Requiere").to_upper(), 10, Tema.ORO, true))
		for r in piden:
			_col.add_child(_enlace(mt, String(r)))
		for h in nodos_hab:
			var hay := motor.mod.habilidad.comprados().has(String(h))
			var nombre := Idioma.t(String(motor.catalogo_leyes.get("puntos_habilidad", {}).get("nodos", {}).get(h, {}).get("nombre", h)))
			_col.add_child(Tema.etiqueta((Idioma.t("Habilidad «%s»: la tienes.") if hay else Idioma.t("Habilidad «%s»: te falta (árbol de habilidades).")) % nombre, 12, Tema.TEXTO if hay else Tema.CREMA))
	var abre: Array[String] = []
	for o: Dictionary in motor.catalogo_leyes["tecnologias"]["catalogo"]:
		if (o.get("requisitos", []) as Array).has(tec):
			abre.append(String(o["id"]))
	if not abre.is_empty():
		_col.add_child(Tema.etiqueta(Idioma.t("Abre").to_upper(), 10, Tema.ORO, true))
		for id in abre:
			_col.add_child(_enlace(mt, id))


func _enlace(mt: MotorTecnologias, id: String) -> Button:
	## Fila con la medalla, el nombre y el estado de otra tecnología: lleva a su detalle.
	var t := mt.definicion(id)
	var est := mt.estado_de(id)
	var b := Button.new()
	b.name = "Ir_" + id
	b.set_meta("ir_tec", id)
	for s in ["normal", "hover", "pressed"]:
		b.add_theme_stylebox_override(s, Tema.caja(FilasUI.HONDO.lightened(0.08) if s == "hover" else FilasUI.HONDO, 12))
	b.add_theme_stylebox_override("focus", Tema.foco())
	var f := HBoxContainer.new()
	f.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	f.offset_left = 8.0
	f.offset_right = -12.0
	f.mouse_filter = Control.MOUSE_FILTER_IGNORE
	f.add_theme_constant_override("separation", 10)
	f.add_child(MarcaTecnologia.crear(String(t["rama"]), est, 1.0 - float(mt.semanas_restantes(id)) / maxf(1.0, float(t["semanas"])), 34.0))
	var c := FilasUI.col(0)
	c.alignment = BoxContainer.ALIGNMENT_CENTER
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	c.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	c.add_child(Tema.etiqueta(Idioma.t(String(t["nombre"])), 12, Tema.TEXTO, true))
	c.add_child(Tema.etiqueta(NodoTecnologia.linea(mt, t), 10, Tema.TEXTO_SUAVE))
	f.add_child(c)
	var va := Tema.etiqueta_corta("›", 18, Tema.TEXTO_SUAVE, true)
	va.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	f.add_child(va)
	b.add_child(f)
	b.custom_minimum_size = Vector2(Tema.TACTIL, 48.0)
	f.minimum_size_changed.connect(func() -> void: b.custom_minimum_size.y = maxf(48.0, f.get_combined_minimum_size().y + 8.0))
	b.accessibility_name = "%s. %s" % [Idioma.t(String(t["nombre"])), NodoTecnologia.dicho(mt, t)]
	b.pressed.connect(_ir.bind(id))
	return b


func _botones(mt: MotorTecnologias, est: String) -> void:
	var foco: Button = null
	if est == "disponible":
		var v := mt.verificar_inicio(tec)
		if not bool(v["ok"]):
			_pie.add_child(Tema.etiqueta(Razones.texto(v), 12, Tema.CREMA))
		var b := Tema.boton("Investigar", Tema.ORO, Tema.TINTA, 15, 48)
		b.name = "InvestigarTec"
		b.disabled = not bool(v["ok"])
		b.add_theme_color_override("font_disabled_color", Tema.CREMA)
		b.pressed.connect(func() -> void: _hacer(mt.iniciar(tec)))
		if not b.disabled:
			Movimiento.halo(b, Tema.ORO, 18)
			foco = b
		_pie.add_child(b)
	elif est == "activa":
		_pie.add_child(Tema.etiqueta("Cancelar no devuelve lo gastado y el avance se pierde.", 12, Tema.CREMA))
		var b := Tema.boton("Sí, cancelar el programa" if _confirma else "Cancelar programa", Tema.ROJO if _confirma else FilasUI.HONDO, Tema.TEXTO, 14, 48)
		b.name = "CancelarTec"
		b.pressed.connect(func() -> void:
			if _confirma:
				_hacer(mt.cancelar(tec))
				return
			_confirma = true
			_armar())
		_pie.add_child(b)
	var c := Tema.boton("Seguir investigando" if _confirma else "Cerrar", FilasUI.HONDO, Tema.TEXTO, 14, 44)
	c.name = "CerrarTec"
	c.pressed.connect(cerrar)
	_pie.add_child(c)
	if foco == null:
		foco = c
	var primero := Accesible.primero(_col)  # Tab da la vuelta dentro del detalle
	if primero == null:
		primero = foco
	c.focus_next = c.get_path_to(primero)
	primero.focus_previous = primero.get_path_to(c)
	if Disposicion.escritorio:
		foco.grab_focus()


func _hacer(r: Dictionary) -> void:
	if not bool(r.get("ok", false)):
		avisar.call(Razones.texto(r))
		_armar()
		return
	Feedback.sonar("decision")
	var id := tec
	var luego := al_cambio
	cerrar()
	luego.call(id)
