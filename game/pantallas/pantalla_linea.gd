class_name PantallaLinea
extends ColorRect
## Construcción libre de líneas de transporte (dueño, 27-dic-2026: «hay un sistema de construcion libre con sus analisis»): se elige el tipo,
## se ponen las estaciones tocando el mapa y se ve el análisis antes de aprobar. Sin tope de líneas. Tema claro, como el mapa urbano.
## Teléfono: el mapa manda y el análisis se abre encima; escritorio ancho: mapa a la izquierda y análisis a la derecha.

signal cerrada
signal aprobada(r: Dictionary)

static var _borradores: Dictionary = {}  # trazados a medias de esta partida, por línea que se amplía ("" = nueva); `de`: su motor

const CORTOS := {"metro": "Metro", "viaducto": "Viaducto", "tranvia": "Tranvía", "tren": "Tren", "buses": "Buses"}

var motor: MotorTurno
var l: LineasLibres
var mapa: EditorLinea
var modo := "metro"
var ritmo := "normal"
var linea := ""  # la que se amplía; "" = nueva
var estudio: Dictionary = {}
var veredicto: Dictionary = {}  # LineasLibres.verificar del plan en pantalla
var nombre := ""
var nombres: Dictionary = {}  # posición de la estación -> nombre que le puso el jugador (así no se corre al intercalar o quitar otra)
var _se_fue: Dictionary = {}  # lugar anterior -> lugar nuevo de las estaciones con nombre que se arrastraron
var _chips := {}
var _bot := {}
var _tira: HBoxContainer
var _panel: VBoxContainer  # columna del análisis en escritorio
var _hoja: Control  # hoja del análisis en el teléfono
var _aviso := ""
var _abierta := false  # ya se mostró un trazado: al cambiar de línea hay que guardarlo


static func crear(p_motor: MotorTurno, p_linea: String = "") -> PantallaLinea:
	## Pantalla lista para agregar encima de todo; `p_linea`: la línea propia que se va a ampliar.
	var p := PantallaLinea.new()
	p.motor = p_motor
	p.l = p_motor.mod.lineas
	p.linea = p_linea
	Tapa.cubrir(p)
	return p


func _init() -> void:
	color = Tema.FONDO_CLARO
	set_anchors_preset(Control.PRESET_FULL_RECT)


func _ready() -> void:
	set_meta("atras", func() -> void:
		if _hoja != null: _cerrar_hoja()
		else: _salir())
	UrbanoBase.propias = motor.estado.lineas_jugador
	UrbanoBase.fecha_iso = Barras.fecha_iso(motor.catalogo_leyes, motor.estado.etapa, motor.estado.turno_actual, motor.estado.dia_actual, motor.estado.ciclo, motor.estado.dias_carrera, bool(motor.estado.partido.get("semana_partido", false)))
	UrbanoBase.aperturas = LineasReales.aperturas(motor)
	UrbanoBase.ocultas.clear()  # aquí se ven siempre todas: lo que no se ve no se puede esquivar
	var col := VBoxContainer.new()
	col.set_anchors_preset(Control.PRESET_FULL_RECT)
	col.offset_left = 16
	col.offset_right = -16
	col.offset_top = Tema.margen_superior() + 8.0
	col.offset_bottom = -maxf(12.0, Tema.margen_inferior())
	col.add_theme_constant_override("separation", 8)
	add_child(col)
	col.add_child(_cabecera())
	var izq := col
	if Disposicion.activa():
		var cuerpo := HBoxContainer.new()
		cuerpo.add_theme_constant_override("separation", 16)
		cuerpo.size_flags_vertical = Control.SIZE_EXPAND_FILL
		izq = VBoxContainer.new()
		izq.add_theme_constant_override("separation", 8)
		izq.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		cuerpo.add_child(izq)
		_panel = VBoxContainer.new()
		_panel.custom_minimum_size = Vector2(430, 0)
		_panel.add_theme_constant_override("separation", 10)
		cuerpo.add_child(_panel)
		col.add_child(cuerpo)
	var opciones := _que_construir()
	if opciones != null:
		izq.add_child(opciones)
	izq.add_child(_tipos())
	mapa = EditorLinea.new(l)
	mapa.custom_minimum_size = Vector2(0, 240)
	mapa.size_flags_vertical = Control.SIZE_EXPAND_FILL
	izq.add_child(mapa)
	mapa.cambiado.connect(_analizar)
	mapa.movida.connect(func(antes: Vector2, ahora: Vector2) -> void:
		if nombres.has(antes):
			nombres[ahora] = nombres[antes]
			_se_fue[antes] = ahora  # el lugar anterior lo conserva, por si se deshace
		_se_fue.erase(ahora))
	mapa.elegida.connect(func(_i: int) -> void: _pintar_botones())
	izq.add_child(_herramientas())
	_tira = HBoxContainer.new()
	_tira.add_theme_constant_override("separation", 10)
	if not Disposicion.activa():
		var p := PanelContainer.new()
		p.add_theme_stylebox_override("panel", Tema.caja(Color.WHITE, 16, Tema.BORDE_CLARO, 1))
		p.custom_minimum_size = Vector2(0, 132)
		p.add_child(_tira)
		col.add_child(p)
	_elegir_linea(linea)


# ---------------------------------------------------------------- piezas
func _cabecera() -> Control:
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 8)
	var v := VBoxContainer.new()
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	v.add_theme_constant_override("separation", -2)
	var n := l.propias().size()
	var sub := tr("Sin tope de líneas") if n == 0 else tr("Llevas %s · %d en obras") % [Tema.cuantos(n, "línea", "líneas"), l.en_obras()]
	v.add_child(Tema.etiqueta_corta("Traza tu línea", 24, Tema.TINTA, true))
	v.add_child(Tema.etiqueta_corta(sub, 12, Tema.GRIS_CLARO, false, 600))
	h.add_child(v)
	var salir := _boton("Salir", 13)
	salir.custom_minimum_size = Vector2(64, 44)
	salir.pressed.connect(_salir)
	h.add_child(salir)
	return h


static func _boton(texto: String, tam: int = 12) -> Button:
	var b := Tema.boton(texto, Color.WHITE, Tema.TINTA, tam, 44)
	for e in ["normal", "hover", "pressed"]:
		b.add_theme_stylebox_override(e, Tema.caja(Color.WHITE, 12, Color("#C9C2B0"), 1))
	b.add_theme_stylebox_override("disabled", Tema.caja(Color("#ECE7DB"), 12, Tema.BORDE_CLARO, 1))
	b.add_theme_color_override("font_disabled_color", Color("#7A8390"))
	b.focus_mode = Control.FOCUS_NONE
	return b


static func _marcar(b: Button, sel: bool, fondo: Color = Tema.TINTA) -> void:
	for e in ["normal", "hover", "pressed"]:
		b.add_theme_stylebox_override(e, Tema.caja(fondo if sel else Color.WHITE, 12, fondo if sel else Color("#C9C2B0"), 2 if sel else 1))
	for e in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
		b.add_theme_color_override(e, (Tema.TEXTO if fondo.get_luminance() < 0.42 else Tema.TINTA) if sel else Tema.TINTA)


func _fila_deslizable(fila: HBoxContainer) -> ScrollContainer:
	var sc := ScrollContainer.new()
	sc.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_SHOW_NEVER
	sc.custom_minimum_size = Vector2(0, 44)
	sc.add_child(fila)
	fila.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	return sc


func _que_construir() -> Control:
	## Línea nueva o ampliar una propia ya abierta; null si no hay ninguna que ampliar.
	var amplia := l.ampliables()
	if amplia.is_empty():
		linea = ""
		return null
	var fila := HBoxContainer.new()
	fila.add_theme_constant_override("separation", 6)
	for id in [""] + amplia.map(func(x: Dictionary) -> String: return String(x["id"])):
		var b := _boton(tr("Línea nueva") if id == "" else tr("Ampliar %s") % id)
		b.custom_minimum_size = Vector2(96, 44)
		b.pressed.connect(_elegir_linea.bind(id))
		_chips["l:" + id] = b
		fila.add_child(b)
	return _fila_deslizable(fila)


func _tipos() -> Control:
	var fila := HBoxContainer.new()
	fila.add_theme_constant_override("separation", 5)
	for id in l.cfg()["modos"]:
		var b := _boton(tr(String(CORTOS[id])))
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.pressed.connect(func() -> void:
			modo = id
			_analizar())
		_chips["m:" + String(id)] = b
		fila.add_child(b)
	return _fila_deslizable(fila)


func _herramientas() -> Control:
	var fila := HBoxContainer.new()
	fila.add_theme_constant_override("separation", 6)
	for x in [["deshacer", "Deshacer", mapa.deshacer], ["quitar", "Quitar", mapa.quitar], ["borrar", "Borrar todo", mapa.borrar], ["zonas", "Ver zonas", _alternar_zonas]]:
		var b := _boton(tr(String(x[1])))
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.pressed.connect(x[2])
		_bot[x[0]] = b
		fila.add_child(b)
	return _fila_deslizable(fila)


func _alternar_zonas() -> void:
	mapa.ver_zonas = not mapa.ver_zonas
	mapa.queue_redraw()
	_pintar_botones()


func _guardar_borrador() -> void:
	## Salir o cambiar de línea no pierde el trazado: queda para cuando se vuelva a abrir (en esta partida y sin cerrar el juego).
	if _borradores.get("de") != motor.get_instance_id():
		_borradores = {"de": motor.get_instance_id()}
	if mapa.est.is_empty():
		_borradores.erase("l:" + linea)
	else:
		_borradores["l:" + linea] = {"est": mapa.est.duplicate(), "punta": mapa.punta, "modo": modo, "ritmo": ritmo, "nombre": nombre, "nombres": nombres.duplicate(), "se_fue": _se_fue.duplicate()}


func _retomar() -> void:
	var b: Dictionary = _borradores.get("l:" + linea, {}) if _borradores.get("de") == motor.get_instance_id() else {}
	if b.is_empty() or (linea != "" and b["punta"] != Vector2.INF and not mapa.puntas.has(b["punta"])):
		return
	modo = b["modo"]
	ritmo = b["ritmo"]
	nombre = b["nombre"]
	nombres = (b["nombres"] as Dictionary).duplicate()
	_se_fue = (b["se_fue"] as Dictionary).duplicate()
	mapa.restaurar(b["est"], b["punta"])
	mapa.avisar(tr("Aquí sigue el trazado que dejaste a medias."))


func _elegir_linea(id: String) -> void:
	if _abierta:
		_guardar_borrador()
	_abierta = true
	linea = id
	nombre = ""
	nombres = {}
	_se_fue = {}
	var puntas := PackedVector2Array()
	if id != "":
		var ln := l.linea(id)
		modo = l.modo_de(ln)
		var est := AnalisisLinea.puntos_de(ln["estaciones"])
		puntas = PackedVector2Array([est[0], est[est.size() - 1]])
	mapa.vaciar(puntas)
	_retomar()


# ---------------------------------------------------------------- análisis
func plan() -> Dictionary:
	## El plan en pantalla, como lo pide LineasLibres.
	return {"modo": modo, "ritmo": ritmo, "est": mapa.est.duplicate(), "linea": linea, "desde": "ini" if not mapa.puntas.is_empty() and mapa.punta == mapa.puntas[0] else "fin"}


func color_actual() -> Color:
	return ColoresLinea.de(linea if linea != "" else "P%d" % (motor.estado.lineas_jugador.size() + 1))


func _analizar() -> void:
	veredicto = l.verificar(plan())
	estudio = veredicto.get("estudio", {})
	if estudio.is_empty():
		estudio = l.estudiar(plan())  # no se puede aprobar, pero el análisis igual orienta
	_aviso = "" if bool(veredicto["ok"]) else (tr("Toca el mapa para poner la primera estación.") if mapa.est.is_empty() else _por_que_no())
	mapa.color = color_actual()
	mapa.elevada = bool(l.cfg()["modos"][modo]["elevada"])
	mapa.recorrido = estudio.get("pts", PackedVector2Array())
	mapa.combina = {}
	for c in estudio.get("combinaciones", []):
		mapa.combina[int(c["i"])] = String(c["n"])
	mapa.queue_redraw()
	_pintar_botones()
	_pintar_tira()
	if _panel != null:
		_llenar(_panel)
	if _hoja != null:
		_llenar(_hoja.get_meta("col"))


func _por_que_no() -> String:
	## Por qué no se puede aprobar, con la cifra o la línea que lo explica.
	match String(veredicto["razon"]):
		"linea_corta":
			return tr("Muy corta para este tipo: una línea nueva tiene al menos %d km.") % int(veredicto["km"])
		"linea_cerro":
			return tr("Cruza %s m de cerro por arriba: rodéalo o cambia a Metro, que pasa por debajo.") % Tema.miles(roundi(float(veredicto["m"]) / 100.0) * 100)
		"linea_repetida":
			return tr("Es casi el mismo recorrido de %s: llévala por otra zona o amplía la que ya existe.") % TextosLinea.nombre_de(String(veredicto["linea"]))
		"linea_sin_capital":
			return tr("Aprobarla pide %d de capital político y no te alcanza: júntalo o baja las expropiaciones.") % int(veredicto["costo"])
	return Razones.texto(veredicto)


func _pintar_botones() -> void:
	for k in _chips:
		var sel: bool = k == "m:" + modo or k == "l:" + linea
		_marcar(_chips[k], sel, color_actual() if String(k).begins_with("m:") else Tema.TINTA)
		if String(k).begins_with("m:"):
			(_chips[k] as Button).disabled = linea != "" and not sel  # una ampliación sigue con el tipo de su línea
	_bot["deshacer"].disabled = not mapa.puede_deshacer()
	_bot["quitar"].disabled = mapa.est.is_empty()
	_bot["quitar"].text = tr("Quitar %d") % (mapa.seleccion + 1) if mapa.seleccion >= 0 else tr("Quitar")
	_bot["borrar"].disabled = mapa.est.is_empty()
	_marcar(_bot["zonas"], mapa.ver_zonas, Color("#8A5A12"))


func _resumen() -> String:
	return tr("%s km · %s · US$ %s M · %s") % [Tema.dec(float(estudio["km"]), 1), Tema.cuantos(mapa.est.size(), "estación", "estaciones"), Tema.miles(roundi(float(estudio["costo"]))), TextosLinea.plazo(float(TextosLinea.obra(motor, estudio)["anios"]))]


func _pintar_tira() -> void:
	## Teléfono: resumen bajo el mapa, con la recomendación en una frase y la entrada al análisis.
	if Disposicion.activa():
		return
	_vaciar(_tira)
	var v := VBoxContainer.new()
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	v.add_theme_constant_override("separation", 4)
	if estudio.is_empty():
		v.add_child(Tema.etiqueta("Aún sin línea" if linea == "" else "Aún sin ampliación", 14, Tema.TINTA, true))
		v.add_child(Tema.etiqueta(_guia(), 12, Tema.GRIS_CLARO))
		_tira.add_child(v)
		return
	_tira.add_child(AnalisisLineaUI.medalla(float(estudio["nota"])))
	v.add_child(Tema.etiqueta_corta(_resumen(), 12, Tema.TINTA, false, 700))
	var traba := String(veredicto.get("razon", "")).begins_with("linea_") and String(veredicto["razon"]) != "linea_sin_movimientos"  # del trazado o del capital: se arregla aquí mismo
	var frase := Tema.etiqueta(_aviso if traba else TextosLinea.observacion(estudio["obs"][0], estudio), 12, Color("#9C2F24") if traba else Tema.TINTA)
	frase.max_lines_visible = 3
	v.add_child(frase)
	var b := Tema.boton("Ver el análisis y aprobar", Tema.TINTA, Tema.TEXTO, 13, 44)
	b.name = "VerAnalisis"
	b.pressed.connect(_abrir_hoja)
	v.add_child(b)
	_tira.add_child(v)


func _guia() -> String:
	if mapa.est.size() == 1 and linea == "":
		return tr("Toca donde va la siguiente estación. El recorrido va por las calles mayores y, donde no las hay, corta derecho.")
	if linea != "":
		return tr("Toca donde sigue la línea: se une a su punta más cercana, marcada en el mapa.")
	return tr("Toca el mapa para poner estaciones. Las zonas más rojas tienen mucha gente sin Metro cerca.")


func _abrir_hoja() -> void:
	_cerrar_hoja()
	_hoja = ColorRect.new()
	_hoja.name = "HojaAnalisis"
	(_hoja as ColorRect).color = Tema.FONDO_CLARO
	_hoja.set_anchors_preset(Control.PRESET_FULL_RECT)
	var col := VBoxContainer.new()
	col.set_anchors_preset(Control.PRESET_FULL_RECT)
	col.offset_left = 16
	col.offset_right = -16
	col.offset_top = Tema.margen_superior() + 8.0
	col.offset_bottom = -maxf(12.0, Tema.margen_inferior())
	col.add_theme_constant_override("separation", 8)
	_hoja.add_child(col)
	_hoja.set_meta("col", col)
	add_child(_hoja)
	_llenar(col)


func _cerrar_hoja() -> void:
	if _hoja != null:
		_hoja.queue_free()
		_hoja = null


func _llenar(col: VBoxContainer) -> void:
	## Análisis completo, ritmo, nombres y el botón de aprobar.
	var antes := col.find_child("ScrollAnalisis", true, false) as ScrollContainer
	var bajado := antes.scroll_vertical if antes != null else 0
	_vaciar(col)
	var cab := HBoxContainer.new()
	var t := Tema.etiqueta_corta("Análisis de la línea" if linea == "" else "Análisis de la ampliación", 20, Tema.TINTA, true)
	t.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	cab.add_child(t)
	if _hoja != null:
		var volver := _boton("Volver al mapa", 13)
		volver.name = "VolverMapa"
		volver.custom_minimum_size = Vector2(118, 44)
		volver.pressed.connect(_cerrar_hoja)
		cab.add_child(volver)
	col.add_child(cab)
	if estudio.is_empty():
		col.add_child(Tema.etiqueta(_guia(), 14, Tema.TINTA))
		col.add_child(Tema.etiqueta("Con dos estaciones ya verás aquí el costo, el plazo, la gente que atiende y una recomendación.", 12, Tema.GRIS_CLARO))
		return
	var dentro := AnalisisLineaUI.crear(motor, estudio, color_actual())
	dentro.add_child(NombrarLinea.ritmos(self))
	dentro.add_child(NombrarLinea.crear(self))
	var sc := FilasUI.scroll(dentro)
	sc.name = "ScrollAnalisis"
	col.add_child(sc)
	if bajado > 0:  # al cambiar el ritmo se queda donde estaba leyendo
		sc.get_v_scroll_bar().changed.connect(func() -> void: sc.scroll_vertical = bajado, CONNECT_ONE_SHOT)
	if _aviso != "":
		col.add_child(Tema.etiqueta(_aviso, 12, Color("#9C2F24"), false, 700))
	var ok := Barras.boton_jugar()
	ok.name = "AprobarLinea"
	ok.text = tr("Aprobar · cuesta %s") % AvisoTextos.movs(int(l.cfg()["costo_mov"]))
	ok.add_theme_font_size_override("font_size", 15)
	ok.disabled = not bool(veredicto["ok"])
	ok.pressed.connect(_aprobar)
	col.add_child(ok)


static func _vaciar(caja: Container) -> void:
	for h in caja.get_children():
		caja.remove_child(h)  # fuera del árbol ya: si no, el reemplazo no puede tomar su nombre
		h.queue_free()


# ---------------------------------------------------------------- aprobar y salir
func nombre_propio(lugar: Vector2) -> String:
	## El nombre que escribió el jugador para la estación de ese lugar. Si la que lo tenía se arrastró y sigue en el trazado, se fue con ella.
	var q := lugar
	while _se_fue.has(q):
		q = _se_fue[q]
		if mapa.est.has(q):
			return ""
	return String(nombres.get(lugar, "")).strip_edges()


func nombrar(lugar: Vector2, texto: String) -> void:
	## Guarda el nombre que escribe el jugador.
	nombres[lugar] = texto
	_se_fue.erase(lugar)


func nombres_finales() -> Dictionary:
	## Los nombres que escribió el jugador; los vacíos, con la sugerencia que ve en gris.
	var sug := NombrarLinea.sugeridos(self)
	var fin: Array = []
	for i in range(mapa.est.size()):
		var propio := nombre_propio(mapa.est[i])
		fin.append(propio if propio != "" else sug[i])
	return {"linea": nombre, "estaciones": fin}


func _aprobar() -> void:
	var r := l.aprobar(plan(), nombres_finales())
	if not bool(r["ok"]):
		_analizar()
		return
	_borradores.erase("l:" + linea)
	aprobada.emit(r)
	cerrada.emit()
	queue_free()


func _salir() -> void:
	_guardar_borrador()
	cerrada.emit()
	queue_free()
