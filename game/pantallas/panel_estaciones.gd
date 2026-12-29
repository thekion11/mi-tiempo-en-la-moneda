class_name PanelEstaciones
extends ColorRect
## «Estaciones» de una línea tuya (dueño, 26-dic-2026: «Prepara las cinco», idea 2): eliges una estación en el recorrido, pruebas gratis
## cómo se vería con otro mural, comercio o acceso, y lo pones en ella o en todas las que faltan. Cada opción es una carta con su dibujo
## (CartaMano) y la estación de arriba cambia al tocarla. Solo presentación: todo lo decide EstacionesIdentidad.

const PARTES := ["m", "c", "a"]
const CORTOS := {"m": "Mural", "c": "Locales", "a": "Acceso"}
## Lo que una opción sigue dando con los años, comparado con lo que ya hay: campo, si da más, si da menos.
const LARGO := [["ingreso", "Deja caja", "Menos caja"], ["ap_semana", "Gusta más", "Gusta menos"], ["atrae", "Más viajes", "Menos viajes"]]
const VACIO := {"m": "Todavía sin mural. Los seis cuestan y gustan lo mismo: elige el que quieras.", "c": "Todavía sin comercio.", "a": "Con el ascensor que trae la obra.", "a_calle": "Con la rampa que trae la obra."}

var motor: MotorTurno
var ln := {}
var avisar := Callable()
var al_cambiar := Callable()
var _calle := false  # paradas en la vereda (tranvía y buses)
var _i := 0
var _pruebas := {}  # estación -> {parte: opción que se está probando}: no se pierde al mirar otra
var _prueba: Dictionary:
	get:
		return _pruebas.get_or_add(_i, {})
var _probando: Label
var _escena: EscenaEstacion
var _recorrido: Control
var _titulo: Label
var _sub: Label
var _parte := "m"  # la mano que se ve: mural, comercio o acceso
var _manos := {}  # parte -> fila de cartas
var _cartas := {}  # «m_mar» -> CartaMano
var _pestanas := {}
var _dice_mas: VBoxContainer
var _botones: VBoxContainer
var _caja_hoy: Label  # la caja que tienes o, si no alcanza, por qué, junto al botón


static func crear(p_motor: MotorTurno, p_ln: Dictionary, p_avisar: Callable, p_al_cambiar: Callable = Callable()) -> Control:
	var p := PanelEstaciones.new()
	p.name = "PanelEstaciones"
	p.motor = p_motor
	p.ln = p_ln
	p.avisar = p_avisar
	p.al_cambiar = p_al_cambiar
	p.color = Tema.FONDO_CLARO
	p.set_anchors_preset(Control.PRESET_FULL_RECT)
	p.mouse_filter = Control.MOUSE_FILTER_STOP
	p._armar()
	return Tapa.cubrir(p)


static func resumen(m: MotorTurno, p_ln: Dictionary) -> String:
	## «3 de 5 estaciones con identidad»; "" si ninguna.
	var n := m.mod.estaciones.de_linea(String(p_ln["id"])).filter(func(e: Dictionary) -> bool: return String(e["mural"]) + String(e["comercio"]) + String(e["acceso"]) != "").size()
	return "" if n == 0 else Idioma.t("%d de %d estaciones con identidad") % [n, (p_ln["estaciones"] as Array).size()]


func _armar() -> void:
	var col := VBoxContainer.new()
	col.set_anchors_preset(Control.PRESET_FULL_RECT)
	col.offset_left = 16.0
	col.offset_right = -16.0
	col.offset_top = Tema.margen_superior() + 8.0
	col.offset_bottom = -12.0 - Tema.margen_inferior()
	col.add_theme_constant_override("separation", 10)
	add_child(col)
	var cab := HBoxContainer.new()
	var tit := VBoxContainer.new()
	tit.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tit.add_theme_constant_override("separation", -2)
	tit.add_child(Tema.etiqueta_corta(Idioma.t("LÍNEA %s · ESTACIONES") % ln["id"], 10, Tema.GRIS_CLARO, false, 700))
	var cual := Tema.etiqueta_corta(RedCrecimiento.nombre(ln), Tema.tam_corta(17 if Tema.pantalla_baja() else 20, 1.1), Tema.TINTA, true)
	cual.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	tit.add_child(cual)
	cab.add_child(tit)
	var volver := PantallaRed.boton_borde("Volver")
	volver.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	volver.pressed.connect(queue_free)
	cab.add_child(volver)
	col.add_child(cab)
	var cuerpo: BoxContainer = HBoxContainer.new() if Disposicion.activa() else VBoxContainer.new()
	cuerpo.size_flags_vertical = Control.SIZE_EXPAND_FILL
	cuerpo.add_theme_constant_override("separation", 16 if Disposicion.activa() else 10)
	col.add_child(cuerpo)
	var vista := FilasUI.col(8)
	vista.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	vista.size_flags_stretch_ratio = 1.2
	_recorrido = Control.new()
	_recorrido.name = "Recorrido"
	_recorrido.custom_minimum_size = Vector2(0, 48)
	_recorrido.draw.connect(_dibujar_recorrido)
	for i in range(_n()):
		var b := Button.new()
		b.name = "Estacion%d" % i
		b.flat = true
		b.tooltip_text = String((ln["nombres_estaciones"] as Array)[i])
		b.accessibility_name = b.tooltip_text
		b.add_theme_stylebox_override("focus", Tema.foco())
		b.anchor_left = float(i) / float(_n())
		b.anchor_right = float(i + 1) / float(_n())
		b.anchor_bottom = 1.0
		b.pressed.connect(_ir.bind(i))
		_recorrido.add_child(b)
	vista.add_child(_recorrido)
	_titulo = Tema.etiqueta("", 16, Tema.TINTA, true)
	_sub = Tema.etiqueta("", 11, Tema.GRIS_CLARO)
	var nombre := FilasUI.col(-1)
	nombre.add_child(_titulo)
	nombre.add_child(_sub)
	vista.add_child(nombre)
	var vehiculo := String(motor.mod.metro.de_linea(String(ln["id"])).get("vehiculo", "tren"))
	_calle = vehiculo != "tren"
	_escena = EscenaEstacion.crear({}, vehiculo, RedVista.color_de(ln))
	if Disposicion.activa():
		_escena.custom_minimum_size.y = 260.0
	elif Disposicion.lienzo().y < 700.0:
		_escena.custom_minimum_size.y = 128.0
	var marco := MarginContainer.new()
	marco.add_child(_escena)
	_probando = Tema.etiqueta_corta("", Tema.tam_corta(11, 1.15), Tema.TINTA, false, 700)
	_probando.name = "Probando"
	_probando.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	_probando.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	_probando.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	var sb := Tema.caja(Tema.ORO, 6)
	sb.set_content_margin_all(4.0)
	_probando.add_theme_stylebox_override("normal", sb)
	marco.add_child(_probando)
	vista.add_child(marco)
	cuerpo.add_child(vista)
	cuerpo.add_child(_mesa())
	_ir(0)


func _mesa() -> Control:
	## La mesa oscura de abajo: las tres manos de cartas, lo que dice la elegida y los botones, que no se desplazan.
	var mesa := PanelContainer.new()
	mesa.name = "Mesa"
	mesa.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	mesa.size_flags_vertical = Control.SIZE_EXPAND_FILL if motor.estado.etapa == "gobierno" else Control.SIZE_SHRINK_BEGIN
	var sb := Tema.caja(Tema.PANEL, 16)
	sb.set_content_margin_all(10.0)
	mesa.add_theme_stylebox_override("panel", sb)
	var todo := FilasUI.col(8)
	todo.size_flags_vertical = Control.SIZE_EXPAND_FILL
	mesa.add_child(todo)
	if motor.estado.etapa != "gobierno":
		todo.add_child(Tema.etiqueta("Ya no gobiernas: tus estaciones quedan como las dejaste.", 12, Tema.TEXTO))
		return mesa
	var pes := HBoxContainer.new()
	pes.add_theme_constant_override("separation", 6)
	todo.add_child(pes)
	var dentro := FilasUI.col(8)
	dentro.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var partes: Dictionary = motor.mod.estaciones.cfg()["partes"]
	for parte: String in PARTES:
		var b := Tema.boton(String(CORTOS[parte]), Tema.OCEANO, Tema.TEXTO, 13, 44)
		b.name = "Parte_" + parte
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.pressed.connect(func() -> void:
			_parte = parte
			_refrescar())
		_pestanas[parte] = b
		pes.add_child(b)
		var ops: Dictionary = partes[parte]["opciones"]
		var mano := GridContainer.new()
		mano.name = "Mano_" + parte
		mano.columns = 3 if ops.size() > 4 else mini(ops.size(), 2)  # con menos de cinco, cartas anchas con las fichas de a dos
		mano.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		mano.add_theme_constant_override("h_separation", 6)
		mano.add_theme_constant_override("v_separation", 6)
		for id: String in ops:
			var c := CartaMano.crear("Op_%s_%s" % [parte, id], _dice(parte, id, "nombre"), _pintar.bind(parte, id), 46.0 if parte == "m" else 60.0, 1 if parte == "m" else (2 if ops.size() > 1 else 4))  # i18n: no (id o nombre de nodo)
			c.custom_minimum_size.x = 74.0
			c.tocada.connect(func() -> void:
				_parte = parte
				if String(motor.mod.estaciones.elegido(String(ln["id"]), _i).get(parte, "")) == id:
					_prueba.erase(parte)  # volver a lo puesto no es probar
				else:
					_prueba[parte] = id
				_refrescar()
				c.levantar()
				_mostrar(c))
			_cartas[parte + "_" + id] = c
			mano.add_child(c)
		_manos[parte] = mano
		dentro.add_child(mano)
	_dice_mas = FilasUI.col(5)
	dentro.add_child(_dice_mas)
	var aire := MarginContainer.new()  # el resplandor de la carta elegida y la barra no se tapan
	aire.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	aire.add_theme_constant_override("margin_right", 10)
	aire.add_theme_constant_override("margin_left", 4)
	aire.add_theme_constant_override("margin_top", 6)
	aire.add_child(dentro)
	var sc := FilasUI.scroll(aire)
	sc.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sc.size_flags_vertical = Control.SIZE_EXPAND_FILL
	todo.add_child(sc)
	_botones = FilasUI.col(6)
	todo.add_child(_botones)
	return mesa


func _mostrar(c: CartaMano) -> void:
	## En un teléfono bajo, la carta tocada y lo que dice quedan a la vista.
	await get_tree().process_frame
	var hoja := _dice_mas.get_parent().get_parent().get_parent() as ScrollContainer
	if is_inside_tree() and _dice_mas.get_child_count() > 0:
		hoja.ensure_control_visible(c)
		await get_tree().process_frame  # que la hoja ya se haya movido
		hoja.ensure_control_visible(_dice_mas.get_child(0))


func _pintar(c: Control, t: float, parte: String, id: String) -> void:
	## El dibujo de una carta.
	if parte == "m":
		EscenaEstacion.mural(c, Rect2(Vector2.ZERO, c.size), id)
		return
	CartaServicio.fondo(c, false, Color("#C9C4B8"))
	if parte == "c":
		EscenaEstacion.local(c, Vector2(c.size.x * 0.5, c.size.y - 6.0), id)
	else:
		EscenaEstacion.acceso(c, Vector2(c.size.x * 0.5, c.size.y - 8.0), _calle, t)


func _dice(parte: String, id: String, que: String) -> String:
	## Nombre o detalle de una opción, con el de la calle si es una parada.
	var op := motor.mod.estaciones.opcion(parte, id)
	return Idioma.t(String(op.get(que + "_calle", op[que]) if _calle else op[que]))


func _n() -> int:
	return (ln["estaciones"] as Array).size()


func _ir(i: int) -> void:
	_i = i
	_refrescar(true)


func _refrescar(entra: bool = false) -> void:
	var e := motor.mod.estaciones.de_estacion(String(ln["id"]), _i)
	_titulo.text = String(e["nombre"])
	_sub.text = (Idioma.t("Ya funciona.") if bool(e["abierta"]) else Idioma.t("En obras: lo que elijas estará listo el día que abra.")) \
			+ " " + Idioma.t("Tiene %d de 3: mural, locales y acceso.") % motor.mod.estaciones.elegido(String(ln["id"]), _i).size() \
			+ (" " + Idioma.t(String(e["marca_texto"])) + "." if String(e["marca_texto"]) != "" else "")
	for x in [["mural", "m"], ["comercio", "c"], ["acceso", "a"]]:
		e[x[0]] = String(_prueba.get(x[1], e[x[0]]))
	if entra:
		_escena.poner(e)
	else:
		_escena.estacion = e
		_escena.queue_redraw()
	_recorrido.queue_redraw()
	_decir_prueba()
	if _manos.is_empty():
		return
	for parte: String in PARTES:
		var puesto := String(motor.mod.estaciones.elegido(String(ln["id"]), _i).get(parte, ""))
		var mira := String(_prueba.get(parte, puesto))
		(_manos[parte] as Control).visible = parte == _parte
		var b: Button = _pestanas[parte]
		b.text = Idioma.t(String(CORTOS[parte])) + (" •" if _prueba.has(parte) else (" ✓" if puesto != "" else ""))
		var dice := [Idioma.t(String(CORTOS[parte]))]
		if parte == _parte:
			dice.append(Idioma.t("Elegida"))
		if _prueba.has(parte):
			dice.append(Idioma.t("Probando: %s") % _dice(parte, mira, "nombre"))
		elif puesto != "":
			dice.append(_dice(parte, puesto, "nombre"))
		b.accessibility_name = ". ".join(PackedStringArray(dice))
		b.modulate = Color.WHITE if parte == _parte else Color(1, 1, 1, 0.62)
		for id: String in motor.mod.estaciones.cfg()["partes"][parte]["opciones"]:
			(_cartas[parte + "_" + id] as CartaMano).poner(_fichas(parte, id, puesto == id), mira == id, puesto != id and not bool(_prever(parte, id)["puede"]))
		if parte == _parte:
			_explicar(parte, mira, puesto)


func _prever(parte: String, id: String) -> Dictionary:
	return motor.mod.estaciones.prever("%s:%d" % [ln["id"], _i], "%s:%s" % [parte, id])


func _fichas(parte: String, id: String, puesta: bool) -> Array:
	## Lo que cuesta y lo que da en esta estación, en corto.
	if puesta:
		return [[Idioma.t("Ya está"), 0]]
	var p := _prever(parte, id)
	var op := motor.mod.estaciones.opcion(parte, id)
	var f := [PanelRespuesta.falta_caja(p, motor) if String(p["razon"]) == "fiscal_insuficiente" else [Idioma.t("Caja −%s") % Tema.dec(-float(p["caja"]), 2), -1]]
	var ap := float(p["ap"]) - float(p["pierde"])
	if absf(ap) >= 0.005:
		f.append([Idioma.t("Aprob. %s") % Tema.dec_signo(ap, 2), int(signf(ap))])
	var ya := String(motor.mod.estaciones.elegido(String(ln["id"]), _i).get(parte, ""))
	var antes := {} if ya == "" else motor.mod.estaciones.opcion(parte, ya)
	for x: Array in LARGO:
		var d := float(op.get(x[0], 0.0)) - float(antes.get(x[0], 0.0))
		if absf(d) > 0.000001:
			f.append([Idioma.t(String(x[1] if d > 0.0 else x[2])), int(signf(d))])
	return f


func _explicar(parte: String, mira: String, puesto: String) -> void:
	## Lo que dice la carta que miras y los botones para ponerla.
	for caja: Control in [_dice_mas, _botones]:
		for h in caja.get_children():
			caja.remove_child(h)
			h.queue_free()
	if mira == "":
		_dice_mas.add_child(Tema.etiqueta(String(VACIO["a_calle" if parte == "a" and _calle else parte]), 13, Tema.TEXTO))
		_dice_mas.add_child(Tema.etiqueta("Probar es gratis. Cada estación trae una rampa o un ascensor desde la obra; los precios y efectos son ilustrativos.", 11, Tema.TEXTO_SUAVE))
		return
	_caja_hoy = Tema.etiqueta(Idioma.t("Tienes %s de caja.") % Tema.dec(motor.estado.ind("fiscal"), 2), 11, Tema.TEXTO_SUAVE)
	_caja_hoy.name = "CajaHoy"
	_botones.add_child(_caja_hoy)
	var fila := GridContainer.new()
	fila.columns = 2 if Tema.pantalla_baja() else 1  # en un teléfono bajo, los dos botones en una fila
	_botones.add_child(fila)
	_dice_mas.add_child(Tema.etiqueta(_dice(parte, mira, "detalle"), 13, Tema.TEXTO))
	if mira == puesto:
		_dice_mas.add_child(Tema.etiqueta("Ya está en esta estación.", 12, Tema.ORO, false, 600))
	else:
		_poner(parte, mira)
	if not motor.mod.estaciones.faltan(String(ln["id"]), parte).is_empty():
		_poner(parte, mira, true)


func _poner(parte: String, id: String, todas: bool = false) -> void:
	## Botón que lo pone de verdad, con lo que cuesta y lo que mueve.
	var lin := String(ln["id"])
	var donde := lin if todas else "%s:%d" % [lin, _i]
	var p := motor.mod.estaciones.prever(donde, "%s:%s" % [parte, id])
	var n := (p["estaciones"] as Array).size()
	if n == 0 or (todas and n == 1 and int(p["estaciones"][0]) == _i):
		return
	var costo := Tema.dec(-float(p["caja"]), 2)
	var b := Tema.boton(((Idioma.t("En las %d que faltan · %s de caja") % [n, costo]) if n > 1 else Idioma.t("En la que falta · %s de caja") % costo) if todas else (Idioma.t("Ponerlo aquí · %s de caja") % costo), Tema.OCEANO if todas else Tema.ORO, Tema.TEXTO if todas else Tema.TINTA, 13 if todas else 14, 44 if todas else 48)
	b.name = "Poner_%s_%s" % [parte, "todas" if todas else "aqui"]
	b.disabled = not bool(p["puede"])
	b.pressed.connect(func() -> void:
		var teclado := b.has_focus()
		var r := motor.mod.estaciones.decidir(donde, "%s:%s" % [parte, id])
		if bool(r["ok"]):
			Feedback.sonar("decision")
			_prueba.erase(parte)
			if al_cambiar.is_valid():
				al_cambiar.call()
		avisar.call(_hecho(parte, id, n) if bool(r["ok"]) else Razones.texto(r))
		_refrescar()
		if teclado:  # el foco no se pierde con el botón
			(_cartas[parte + "_" + id] as CartaMano)._boton.grab_focus())
	b.accessibility_name = b.text
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	if Tema.pantalla_baja():
		b.text = (Idioma.t("Las %d que faltan · %s") % [n, costo] if n > 1 else Idioma.t("La que falta · %s") % costo) if todas else Idioma.t("Aquí · %s") % costo
	var fila := _botones.get_child(1)
	fila.add_child(b)
	var nota: Array[String] = []
	if not bool(p["puede"]) and (not todas or fila.get_child_count() == 1):
		_caja_hoy.text = Idioma.t("No alcanza la caja: tienes %s.") % Tema.dec(motor.estado.ind("fiscal"), 2) if String(p["razon"]) == "fiscal_insuficiente" else Idioma.t(Razones.texto({"razon": p["razon"]}))
		_caja_hoy.add_theme_color_override("font_color", Tema.ORO)
	var barrio := ImprevistosObra.region_barrio(motor, String(ln["prop"]))
	if float(p["ap"]) >= 0.005:
		nota.append((Idioma.t("Aprobación (%s):") % Idioma.t(NombreRegion.largo(Bancadas.nombre_region(motor, barrio)))) + " " + _cuando(p, n))
	if todas and int(p["abiertas"]) > 0 and int(p["abiertas"]) < n:
		nota.append(Idioma.t("%d ya funcionan y cuestan más.") % int(p["abiertas"]) if int(p["abiertas"]) > 1 else Idioma.t("Una ya funciona y cuesta más."))
	if todas:
		if not nota.is_empty():
			_dice_mas.add_child(Tema.etiqueta(Idioma.t("En todas las que faltan:") + " " + " ".join(nota), 12, Tema.TEXTO_SUAVE))
		return
	var op := motor.mod.estaciones.opcion(parte, id)
	if float(p["pierde"]) >= 0.005:
		nota.append(Idioma.t("Gusta menos que lo que tenías: %s el día que abra.") % Tema.dec_signo(-float(p["pierde"]), 2))
	elif motor.mod.estaciones.elegido(lin, _i).has(parte) and float(p["ap"]) < 0.005:
		nota.append(Idioma.t("Reemplaza lo que ya está, así que no se celebra de nuevo."))
	if int(p["abiertas"]) > 0:
		nota.append(Idioma.t("Cuesta más porque la estación ya funciona."))
	var suya := RedMetro.region(motor, String(ln["prop"]))
	var donde_suya := "" if suya == barrio else " (%s)" % Idioma.t(NombreRegion.largo(Bancadas.nombre_region(motor, suya)))
	var menos := motor.mod.estaciones.pierde_al_anio(lin, _i, parte, id)
	var va: Array[String] = []
	if float(menos["ap"]) >= 0.01:
		va.append(Idioma.t("%s de aprobación") % Tema.dec(float(menos["ap"]), 2) + donde_suya)
	if float(menos["caja"]) >= 0.01:
		va.append(Idioma.t("%s de caja") % Tema.dec(float(menos["caja"]), 2))
	if float(menos["atrae"]) >= 0.0005:
		va.append(Idioma.t("un %s %% de sus viajes") % Tema.dec(float(menos["atrae"]) * 100.0, 1))
	if not va.is_empty():
		var completa := motor.mod.metro.funciona(lin) and motor.mod.metro.estaciones_abiertas(lin) >= _n()
		nota.append((Idioma.t("Con el cambio, la línea pierde al año cerca de: %s.") if completa else Idioma.t("Con el cambio, cuando la línea esté completa perderá al año cerca de: %s.")) % ", ".join(va))
	var anio := motor.mod.estaciones.al_anio(lin, parte, id)
	var deja: Array[String] = []
	if float(anio["ap"]) >= 0.05:
		deja.append(Idioma.t("%s de aprobación al año") % Tema.dec_signo(float(anio["ap"]), 1) + donde_suya)
	if float(op.get("ingreso", 0.0)) > 0.0:
		deja.append(Idioma.t("%s de caja al año") % (Tema.dec(float(anio["caja"]), 1) if float(anio["caja"]) >= 0.05 else Idioma.t("menos de 0,1")))
	if float(op.get("atrae", 0.0)) > 0.0:
		deja.append(Idioma.t("%s más de viajes") % Tema.pct_frac(float(op["atrae"])))
	if not deja.is_empty():
		nota.append(Idioma.t("Si toda la línea lo tiene y ya funciona: cerca de %s.") % ", ".join(deja))
	_dice_mas.add_child(Tema.etiqueta(" ".join(nota), 12, Tema.TEXTO_SUAVE))


static func _cuando(p: Dictionary, n: int) -> String:
	## Cuándo llega la aprobación: hoy, el día que abra, o una parte ahora y el resto después.
	var total := Tema.dec_signo(float(p["ap"]), 2)
	if int(p["abiertas"]) == n:
		return Idioma.t("%s ahora.") % total
	if int(p["abiertas"]) > 0 and float(p["ahora"]) >= 0.005:
		return Idioma.t("%s ahora y %s a medida que abran las demás.") % [Tema.dec_signo(float(p["ahora"]), 2), Tema.dec_signo(float(p["ap"]) - float(p["ahora"]), 2)]
	return (Idioma.t("%s en total, a medida que abran.") if n > 1 else Idioma.t("%s el día que abra.")) % total


func _hecho(parte: String, id: String, n: int) -> String:
	var que := _dice(parte, id, "nombre")
	return Idioma.t("%s: listo en %s.") % [que, String((ln["nombres_estaciones"] as Array)[_i])] if n == 1 else Idioma.t("%s: listo en %d estaciones.") % [que, n]


func _dibujar_recorrido() -> void:
	## La línea con sus estaciones: llena la que miras y gris la que está en obras; debajo, cuántas de las tres cosas tiene.
	var c := RedVista.color_de(ln)
	var w := _recorrido.size.x / float(_n())
	var y := 17.0
	_recorrido.draw_line(Vector2(w * 0.5, y), Vector2(_recorrido.size.x - w * 0.5, y), c, 6.0, true)
	var abiertas := motor.mod.metro.estaciones_abiertas(String(ln["id"])) if motor.mod.metro.funciona(String(ln["id"])) else 0
	for i in range(_n()):
		var p := Vector2(w * (float(i) + 0.5), y)
		_recorrido.draw_circle(p, 13.0 if i == _i else 9.0, c)
		_recorrido.draw_circle(p, 9.0 if i == _i else 5.0, Tema.ORO if i == _i else (Color.WHITE if i < abiertas else Tema.GRIS_CLARO))
		var x := motor.mod.estaciones.elegido(String(ln["id"]), i)
		_recorrido.draw_string(Tema.fuente_texto(700), p + Vector2(-20, 28), "%d/3" % x.size(), HORIZONTAL_ALIGNMENT_CENTER, 40, 11, Tema.TINTA if x.size() > 0 else Tema.GRIS_CLARO)


func _decir_prueba() -> void:
	## Lo que se está probando, rotulado sobre la escena, y cada estación con lo que tiene para quien usa lector.
	var prueba: Array[String] = []
	for parte: String in PARTES:
		if _prueba.has(parte):
			prueba.append(Idioma.t(String(CORTOS[parte])).to_lower())
	_probando.visible = not prueba.is_empty()
	_probando.text = Idioma.t("Probando: %s") % ", ".join(prueba)
	for i in range(_n()):
		var x := motor.mod.estaciones.elegido(String(ln["id"]), i)
		var dice: Array[String] = [String((ln["nombres_estaciones"] as Array)[i])]
		if i == _i:
			dice.append(Idioma.t("Elegida"))
		dice.append(Idioma.t("Ya funciona." if bool(motor.mod.estaciones.de_estacion(String(ln["id"]), i)["abierta"]) else "En obras").trim_suffix("."))
		for parte: String in PARTES:
			if x.has(parte):
				dice.append(_dice(parte, String(x[parte]), "nombre"))
		(_recorrido.get_child(i) as Button).accessibility_name = ". ".join(PackedStringArray(dice))
