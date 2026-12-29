class_name MesaLinea
extends VBoxContainer
## La mesa de juego de una línea tuya (dueño, 28-dic-2026: «Rehacer la pantalla»): la línea dibujada y viva, lo que comenta su gente y tres
## cartas (cada cuánto pasa, abrir de noche, comprar vehículos). Probar una carta cambia el dibujo; nada pasa hasta jugarla. Las cuentas las
## hace RedMetro; los números completos quedan detrás de un toque.

var motor: MotorTurno
var ln: Dictionary
var avisar: Callable
var al_cambiar: Callable

var _id := ""
var _i := 0  # frecuencia que se está probando
var _noche := false
var _ve_noche := false  # el dibujo muestra la hora de la carta que tocaste: de noche solo tras tocar esa carta
var _foco := "servicio"  # la carta que se jugaría: servicio o trenes
var _escena: EscenaLinea
var _cartas := {}
var _efectos: HFlowContainer
var _pista: Label
var _aplicar: Button
var _numeros: VBoxContainer
var _baja: ScrollContainer
var _globo: Control
var _voz: Label
var _de: Label
var _cifras: Array[Label] = []
var _cara: Control


static func crear(p_motor: MotorTurno, p_ln: Dictionary, p_avisar: Callable, p_al_cambiar: Callable) -> MesaLinea:
	var m := MesaLinea.new()
	m.name = "MesaLinea"
	m.motor = p_motor
	m.ln = p_ln
	m.avisar = p_avisar
	m.al_cambiar = p_al_cambiar
	m._id = String(p_ln["id"])
	m.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	m.size_flags_vertical = Control.SIZE_EXPAND_FILL
	m.add_theme_constant_override("separation", 10)
	m._armar()
	m._volver_a_hoy()
	return m


func _metro() -> RedMetro:
	return motor.mod.metro


func _gobierna() -> bool:
	return motor.estado.etapa == "gobierno"


func _minutos() -> Array:
	return _metro().de_linea(_id)["minutos"]


func _vehiculo() -> String:
	return String(_metro().de_linea(_id).get("vehiculo", "tren"))


# ---------------------------------------------------------------- armado
func _armar() -> void:
	var der := FilasUI.col(10)  # lo que se desplaza: la línea dibujada queda siempre a la vista, para ver el cambio al probar una carta
	der.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var aire := MarginContainer.new()  # la barra de desplazamiento no tapa el borde de las cartas
	aire.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	aire.add_theme_constant_override("margin_right", 10)
	aire.add_child(der)
	_baja = FilasUI.scroll(aire)
	var cartas_primero := Tema.pantalla_baja() and not Disposicion.activa()  # en un teléfono bajo, lo primero son las cartas
	var fija := FilasUI.col(6)  # el botón de jugar no se desplaza
	if Disposicion.activa():  # escritorio: a la izquierda la línea y su gente; a la derecha las cartas
		var h := HBoxContainer.new()
		h.size_flags_vertical = Control.SIZE_EXPAND_FILL
		h.add_theme_constant_override("separation", 18)
		var izq := FilasUI.col(10)
		izq.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		izq.size_flags_stretch_ratio = 1.35
		var dcha := FilasUI.col(10)
		dcha.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		dcha.add_child(fija)
		dcha.add_child(_baja)
		h.add_child(izq)
		h.add_child(dcha)
		add_child(h)
		_armar_linea(izq)
		_armar_voz(izq)
	else:
		_armar_linea(self)
		add_child(_baja)
		add_child(fija)
		if not cartas_primero:
			_armar_voz(der)
	if _gobierna():
		_armar_cartas(fija if Disposicion.activa() else der, fija)
	else:
		der.add_child(Tema.etiqueta("Ya no gobiernas: la línea sigue con lo que dejaste.", 12, Tema.GRIS_CLARO))
	if cartas_primero:
		_armar_voz(der)
	var ver := PantallaRed.boton_borde("Ver los números")
	ver.name = "VerNumeros"
	_numeros = FilasUI.col(12)
	_numeros.name = "Numeros"
	_numeros.visible = false
	ver.pressed.connect(func() -> void:
		_numeros.visible = not _numeros.visible
		ver.text = "Guardar los números" if _numeros.visible else "Ver los números")
	der.add_child(PanelLinea.boton_estaciones(motor, ln, avisar, func() -> void: al_cambiar.call(); _volver_a_hoy()))
	der.add_child(ver)
	der.add_child(_numeros)
	der.add_child(Tema.etiqueta("Cifras ilustrativas del juego: no hay datos oficiales de líneas que no existen. Los viajes de noche y las horas de punta son promedios.", 10, Tema.GRIS_CLARO))


func _armar_linea(padre: Control) -> void:
	var marco := PanelContainer.new()
	marco.add_theme_stylebox_override("panel", _sin_margen(Tema.caja(Tema.PANEL, 6, Tema.TINTA, 2), 2.0))
	_escena = EscenaLinea.crear(_vehiculo(), motor.mod.imprevistos.por_donde(motor, ln)[0] == "subterranea", RedVista.color_de(ln))
	_escena.tocada.connect(func(i: int) -> void:
		_escena.elegir(i)
		_hablar()
		if not Disposicion.activa():
			_baja.ensure_control_visible(_globo))
	marco.add_child(_escena.en_franja())
	var arriba := MarginContainer.new()
	arriba.mouse_filter = Control.MOUSE_FILTER_IGNORE
	arriba.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	for lado in ["left", "top", "right"]:
		arriba.add_theme_constant_override("margin_" + lado, 8)
	var f := HFlowContainer.new()
	f.mouse_filter = Control.MOUSE_FILTER_IGNORE
	f.add_theme_constant_override("h_separation", 6)
	for _k in range(2):
		var p := PanelContainer.new()
		p.mouse_filter = Control.MOUSE_FILTER_IGNORE
		p.add_theme_stylebox_override("panel", _sin_margen(Tema.caja(Tema.OCEANO, 10, Tema.PANEL, 1), 7.0, 3.0))
		var l := Tema.etiqueta_corta("", 12, Tema.TEXTO, true)
		p.add_child(l)
		_cifras.append(l)
		f.add_child(p)
	arriba.add_child(f)
	marco.add_child(arriba)
	padre.add_child(marco)


func _armar_voz(padre: Control) -> void:
	_globo = PanelContainer.new()  # quien espera en la estación elegida
	_globo.name = "Voz"
	_globo.add_theme_stylebox_override("panel", _sin_margen(Tema.caja(Color.WHITE, 14, Tema.BORDE_CLARO, 1), 10.0, 8.0))
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 10)
	_cara = Control.new()
	_cara.custom_minimum_size = Vector2(34, 44)
	_cara.draw.connect(func() -> void:
		EscenaLinea.persona(_cara, Vector2(17, 46), Huella.fnv32(String(_escena.estaciones[_escena.elegida]["n"])), 2.1))
	h.add_child(_cara)
	var v := FilasUI.col(1)
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_voz = Tema.etiqueta("", 13, Tema.TINTA, true)
	_de = Tema.etiqueta("", 11, Tema.GRIS_CLARO)
	v.add_child(_voz)
	v.add_child(_de)
	h.add_child(v)
	_globo.add_child(h)
	padre.add_child(_globo)


static func _sin_margen(sb: StyleBoxFlat, x: float, y: float = -1.0) -> StyleBoxFlat:
	sb.content_margin_left = x
	sb.content_margin_right = x
	sb.content_margin_top = x if y < 0.0 else y
	sb.content_margin_bottom = x if y < 0.0 else y
	return sb


func _armar_cartas(padre: Control, fija: Control) -> void:
	var tono := RedVista.color_de(ln)
	var fila := HBoxContainer.new()
	fila.name = "Cartas"
	fila.add_theme_constant_override("separation", 8)
	var f := CartaServicio.crear("Frecuencia", "", func(c: Control, t: float) -> void: CartaServicio.dibujar_frecuencia(c, t, tono, _vehiculo(), _separa(_i)), true)  # i18n: no (id o nombre de nodo)
	f.tocada.connect(func() -> void: _pasar((_i + 1) % _minutos().size()))  # tocar la carta la prueba: un paso más seguido
	f.paso.connect(func(d: int) -> void: _pasar(clampi(_i + d, 0, _minutos().size() - 1)))
	var n := CartaServicio.crear("Noche", "", func(c: Control, t: float) -> void: CartaServicio.dibujar_noche(c, t, _noche, tono))
	n.tocada.connect(func() -> void:
		_noche = not _noche
		_ve_noche = _noche
		_mirar("servicio"))
	var p := CartaServicio.crear("Compra", "", func(c: Control, t: float) -> void: CartaServicio.dibujar_compra(c, t, tono, _vehiculo(), not (_metro().estado(_id)["ped"] as Array).is_empty()))  # i18n: no (id o nombre de nodo)
	p.tocada.connect(func() -> void:  # comprar es otra jugada: la línea vuelve a verse como va hoy
		_i = int(_metro().estado(_id)["i"])
		_noche = bool(_metro().estado(_id)["n"])
		_ve_noche = false
		_mirar("trenes"))
	_cartas = {"f": f, "n": n, "t": p}
	for c: CartaServicio in _cartas.values():
		fila.add_child(c)
	padre.add_child(fila)
	_efectos = HFlowContainer.new()
	_efectos.name = "Efectos"
	_efectos.add_theme_constant_override("h_separation", 6)
	_efectos.add_theme_constant_override("v_separation", 5)
	padre.add_child(_efectos)
	_pista = Tema.etiqueta("", 12, Tema.TINTA)
	_pista.add_theme_font_size_override("font_size", Tema.tam_corta(12))
	_pista.name = "Pista"
	padre.add_child(_pista)
	_aplicar = Tema.boton("", Tema.ORO, Tema.TINTA, 15, 50)
	_aplicar.name = "Aplicar"
	_aplicar.pressed.connect(_jugar)
	fija.add_child(_aplicar)


# ---------------------------------------------------------------- estado que se prueba
func _volver_a_hoy() -> void:
	var s := _metro().estado(_id)
	_i = int(s["i"])
	_noche = bool(s["n"])
	_ve_noche = false
	_foco = "servicio"
	_pintar()
	for h in _numeros.get_children():
		_numeros.remove_child(h)
		h.queue_free()
	PanelLinea.numeros(_numeros, motor, ln)


func _mirar(foco: String) -> void:
	_foco = foco
	_pintar()
	if not Disposicion.activa() and is_inside_tree():
		_mostrar_efectos()


func _mostrar_efectos() -> void:
	## Lo que movería la carta queda a la vista, aunque el teléfono sea bajo.
	await get_tree().process_frame  # primero se acomodan las etiquetas nuevas
	if is_instance_valid(_efectos) and _efectos.is_visible_in_tree():
		_baja.ensure_control_visible(_efectos)


func _pasar(i: int) -> void:
	_i = i
	_ve_noche = false
	_mirar("servicio")


func _separa(i: int) -> float:
	return EscenaLinea.separacion(float(_minutos()[i]), _vehiculo())


func _prueba() -> Dictionary:
	## La línea con lo que se está probando.
	return _metro().calcular(_id, _i, _noche, motor.eventos.semana_abs() - int(_metro().estado(_id)["ab"]))


func _pintar() -> void:
	var c := _prueba()
	var s := _metro().estado(_id)
	_escena.poner(_estaciones(c), _separa(_i), _ve_noche)
	_cifras[0].text = Idioma.t("%s viajes al día") % Tema.miles(int(c["viajes"]))
	_cifras[1].text = Idioma.t("Hora punta: %s") % ("%s · %s" % [Idioma.t(String(PanelLinea.NIVELES[c["clave"]])).to_lower(), Tema.pct_frac(float(c["ocupacion"]))])
	_hablar()
	if _cartas.is_empty():
		return
	var hacen := _metro().trenes_para(_id, _i)
	var falta := hacen > int(s["f"])
	(_cartas["f"] as CartaServicio).poner(_mayus(PanelLinea.minutos(float(_minutos()[_i]))), "En hora punta", PanelLinea.vehiculos(motor, ln, hacen), _i != int(s["i"]) and _foco == "servicio", falta)
	(_cartas["f"] as CartaServicio).topes(_i > 0, _i < _minutos().size() - 1)
	(_cartas["n"] as CartaServicio).poner("De noche, abierta" if _noche else "De noche, cerrada", "Toca para cerrarla" if _noche else "Toca para abrirla", "", _noche != bool(s["n"]) and _foco == "servicio")
	_pintar_compra(s)
	_pintar_jugada(c, s, hacen)


static func _mayus(t: String) -> String:
	return t.substr(0, 1).to_upper() + t.substr(1)


func _estaciones(c: Dictionary) -> Array:
	var res: Array = PanelLinea.cargas(motor, ln, c).map(func(x: Dictionary) -> Dictionary: return x.merged({"abierta": true}))
	for i in range(res.size(), (ln["estaciones"] as Array).size()):
		res.append({"n": RedCrecimiento.estacion(String(ln["nombres_estaciones"][i])), "v": 0, "oc": 0.0, "clave": "vacia", "abierta": false})
	return res


func _hablar() -> void:
	## La estación elegida: qué dice su gente y cuánta sube.
	var e: Dictionary = _escena.estaciones[_escena.elegida]
	if not bool(e["abierta"]):
		_voz.text = "Todavía no abre, pero ya pasé a mirar."
		_de.text = Idioma.t("%s · en obras") % String(e["n"])
	else:
		_voz.text = VozAnden.frase(String(e["clave"]), String(e["n"]), _ve_noche)
		_de.text = Idioma.t("%s · suben %s al día · %s") % [e["n"], Tema.miles(int(e["v"])), Idioma.t(String(PanelLinea.NIVELES[e["clave"]])).to_lower()]
	var marca := String(PanelLinea.marcas(motor, ln).get(String(e["n"]), ""))
	if marca != "":  # lo que quedó de su obra
		_de.text += "\n" + marca + "."
	_cara.queue_redraw()


func _pintar_compra(s: Dictionary) -> void:
	var l := _metro().lote(_id)
	var ped: Array = s["ped"]
	var c: CartaServicio = _cartas["t"]
	if not ped.is_empty():
		c.poner(_mas(int(ped[0][1])), Idioma.t("Llegan en %s") % Tema.cuantos(maxi(1, int(ped[0][0]) - motor.eventos.semana_abs()), "semana", "semanas"), "", _foco == "trenes")
	elif int(l["n"]) <= 0:
		c.poner("Flota completa", "Ya tiene todos los que le sirven", "", _foco == "trenes")
	else:
		c.poner(_mas(int(l["n"])), Idioma.t("Llegan en %s") % Tema.cuantos(int(l["semanas"]), "semana", "semanas"), Idioma.t("%s de caja") % Tema.dec(float(l["fiscal"])), _foco == "trenes", motor.estado.ind("fiscal") < float(l["fiscal"]))


func _mas(n: int) -> String:
	return "+" + PanelLinea.vehiculos(motor, ln, n)


# ---------------------------------------------------------------- la jugada
func _pintar_jugada(c: Dictionary, s: Dictionary, hacen: int) -> void:
	for h in _efectos.get_children():
		_efectos.remove_child(h)
		h.queue_free()
	_pista.text = ""
	_aplicar.disabled = true
	if _foco == "trenes":
		_jugada_compra(s)
	else:
		_jugada_servicio(c, s, hacen)
	_efectos.visible = _efectos.get_child_count() > 0
	_pista.visible = _pista.text != ""
	# lo que explica la jugada va pegado al botón, siempre a la vista; la invitación a probar, bajo las cartas
	var sitio := _aplicar.get_parent() if _foco == "trenes" or _efectos.visible else _efectos.get_parent()
	if _pista.get_parent() != sitio:
		_pista.reparent(sitio, false)
		sitio.move_child(_pista, (_aplicar if sitio == _aplicar.get_parent() else _efectos).get_index() + (0 if sitio == _aplicar.get_parent() else 1))


func _jugada_servicio(c: Dictionary, s: Dictionary, hacen: int) -> void:
	var otra_f := _i != int(s["i"])
	var otra_n := _noche != bool(s["n"])
	var espera := _metro().espera(_id)
	_aplicar.text = _verbo(otra_f, otra_n)
	if not otra_f and not otra_n:
		_pista.text = Idioma.t("Toca una carta para probarla y mira cómo cambia la línea. Nada pasa hasta que la juegues.") + " " + PanelLinea.efecto(motor, c)
		return
	_comparar(_metro().ahora(_id), c)
	if hacen > int(s["f"]):
		var ped: Array = s["ped"]
		if ped.is_empty():
			_pista.text = Idioma.t("Tienes %s y hacen falta %s. Compra más con la tercera carta.") % [PanelLinea.vehiculos(motor, ln, int(s["f"])), Tema.miles(hacen)]
		else:
			_pista.text = Idioma.t("Hacen falta %s. Ya vienen %s: llegan en %s.") % [PanelLinea.vehiculos(motor, ln, hacen), Tema.miles(int(ped[0][1])), Tema.cuantos(maxi(1, int(ped[0][0]) - motor.eventos.semana_abs()), "semana", "semanas")]
	if espera > 0:
		_pista.text += (" " if _pista.text != "" else "") + Idioma.t("Cambiaste algo hace poco: podrás volver a hacerlo en %s.") % Tema.cuantos(espera, "semana", "semanas")
	_aplicar.disabled = _pista.text != ""


func _verbo(otra_f: bool, otra_n: bool) -> String:
	var cada := PanelLinea.minutos(float(_minutos()[_i]))
	if otra_f and otra_n:
		return _mayus(Idioma.t("%s y abrir de noche" if _noche else "%s y cerrar de noche") % cada)
	if otra_f:
		return Idioma.t("Que pase %s") % cada
	if otra_n:
		return Idioma.t("Que abra de noche" if _noche else "Que cierre de noche")
	return Idioma.t("Así va hoy")


func _comparar(antes: Dictionary, c: Dictionary) -> void:
	var dv := int(c["viajes"]) - int(antes["viajes"])
	if dv != 0:
		_chip(Idioma.t("%s viajes al día") % (("+" if dv > 0 else "−") + Tema.miles(absi(dv))), 1 if dv > 0 else -1)
	if absf(float(c["ocupacion"]) - float(antes["ocupacion"])) >= 0.005:
		_chip(Idioma.t("Ocupación: %s a %s") % [Tema.pct_frac(float(antes["ocupacion"])), Tema.pct_frac(float(c["ocupacion"]))], 0)
	var da := PanelLinea.aprueba(motor, c) - PanelLinea.aprueba(motor, antes)
	var cambia := absf(da) >= 0.005
	_chip(Idioma.t("Aprobación regional: cerca de %s por semana") % Tema.dec_signo(da, 2) if cambia else Idioma.t("Aprobación: igual"), int(signf(da)) if cambia else 0)
	var dc := (float(c["caja"]) - float(antes["caja"])) * float(_metro().cfg()["reglas"]["semanas_anio"])
	cambia = absf(dc) >= 0.05
	_chip(Idioma.t("Caja: %s al año") % Tema.dec_signo(dc, 1) if cambia else Idioma.t("Caja: casi igual"), int(signf(dc)) if cambia else 0)


func _jugada_compra(s: Dictionary) -> void:
	var l := _metro().lote(_id)
	var n := int(l["n"])
	_aplicar.text = Idioma.t("Comprar %s") % PanelLinea.vehiculos(motor, ln, n)
	if not (s["ped"] as Array).is_empty():
		_aplicar.text = Idioma.t("Ya vienen en camino")
		_pista.text = Razones.texto({"razon": "metro_pedido_en_camino"})
		return
	if n <= 0:
		_aplicar.text = Idioma.t("Flota completa")
		_pista.text = Razones.texto({"razon": "metro_flota_completa"}) if int(s["i"]) < _minutos().size() - 1 else Idioma.t("Ya pasa lo más seguido que puede.")
		return
	_chip(Idioma.t("Caja: −%s") % Tema.dec(float(l["fiscal"])), -1)
	var res := _metro().reserva(_id)
	_chip(Idioma.t("Reserva: %d a %d") % [res, res + n], 1)
	var k := _alcanza(int(s["f"]) + n)
	var ya := _alcanza(int(s["f"]))
	if k > ya:  # solo se promete lo que hoy no se puede
		_chip(Idioma.t("Podrá pasar %s") % PanelLinea.minutos(float(_minutos()[k])), 1)
	if ya > int(s["i"]):  # antes de gastar: con los que tiene ya puede pasar más seguido
		_pista.text = Idioma.t("Ya puedes pasar %s con los que tienes.") % PanelLinea.minutos(float(_minutos()[ya]))
	elif k > ya:
		pass
	elif k == _minutos().size() - 1:
		_pista.text = "Servirán cuando abra el resto de la línea." if float(s["p"]) < 1.0 else "Con más de reserva, un día difícil te pilla con qué responder."
	else:
		_pista.text = "Con este pedido todavía no alcanza para pasar más seguido: hará falta otro."
	if motor.estado.ind("fiscal") < float(l["fiscal"]):
		_pista.text = Idioma.t("No alcanza la caja: tienes %s.") % Tema.dec(motor.estado.ind("fiscal"))
		return
	_aplicar.disabled = _metro().ahora(_id).is_empty()


func _alcanza(flota: int) -> int:
	## La frecuencia más seguida que se puede con esa cantidad de vehículos.
	var k := _minutos().size() - 1
	while k > 0 and _metro().trenes_para(_id, k) > flota:
		k -= 1
	return k


func _chip(texto: String, signo: int) -> void:
	var p := PanelContainer.new()
	var fondo := Tema.CREMA.lerp(Tema.OCEANO, 0.1) if signo == 0 else (Tema.bien() if signo > 0 else Tema.mal()).lerp(Tema.CREMA, 0.68)
	p.add_theme_stylebox_override("panel", _sin_margen(Tema.caja(fondo, 9), 9.0, 3.0))
	var l := Tema.etiqueta_corta(texto, Tema.tam_corta(12, 1.08), Tema.TINTA, false, 600)
	l.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	p.add_child(l)
	_efectos.add_child(p)


func _jugar() -> void:
	var accion := _foco
	var jugada := "t" if accion == "trenes" else ("f" if _i != int(_metro().estado(_id)["i"]) else "n")
	var r := _metro().decidir(accion, _id, "1" if accion == "trenes" else str(_i * 2 + (1 if _noche else 0)))
	avisar.call(PanelLinea.hecho(motor, ln, accion) if bool(r["ok"]) else Razones.texto(r))
	if not bool(r["ok"]):
		return
	Feedback.sonar("decision")
	var carta: CartaServicio = _cartas[jugada]
	al_cambiar.call()
	_volver_a_hoy()
	if Movimiento.intenso():
		carta.pivot_offset = carta.size * 0.5
		var tw := carta.create_tween().set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		tw.tween_property(carta, "scale", Vector2.ONE * 1.06, 0.1)
		tw.tween_property(carta, "scale", Vector2.ONE, 0.22)
