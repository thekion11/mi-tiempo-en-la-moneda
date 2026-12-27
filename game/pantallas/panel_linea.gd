class_name PanelLinea
extends RefCounted
## Ficha de una línea tuya que ya lleva pasajeros (dueño, 26-dic-2026: «Prepara las cinco», idea 1): cuánta gente la usa, cómo se llena cada
## estación y lo que decides: cada cuánto pasa, si abre de noche y cuántos trenes hay. Antes de aplicar muestra qué cambiaría. Las cifras
## salen de RedMetro (sim/red_metro.gd) y la pantalla dice que son ilustrativas.

const COLORES := {"vacia": Tema.GRIS_CLARO, "comoda": Color("#2E8B5E"), "llena": Color("#B07A00"), "apretada": Color("#C4571D"), "saturada": Tema.ROJO}  # sobre blanco, contraste ≥ 3 en barras; el texto va en tinta
const COLORES_DALTONICO := {"vacia": Tema.GRIS_CLARO, "comoda": Color("#0072B2"), "llena": Color("#B07A00"), "apretada": Color("#9A5200"), "saturada": Color("#5C2E00")}
const NIVELES := {"vacia": "Casi vacía", "comoda": "Viaje cómodo", "llena": "Llena", "apretada": "Apretada", "saturada": "Saturada"}
const VEHICULOS := {"tren": ["tren", "trenes"], "tranvia": ["tranvía", "tranvías"], "bus": ["bus", "buses"]}


static func color(clave: String) -> Color:
	return (COLORES_DALTONICO if Ajustes.daltonico else COLORES).get(clave, Tema.GRIS_CLARO)


static func vehiculos(motor: MotorTurno, ln: Dictionary, n: int) -> String:
	## «15 trenes», «1 bus».
	var v: Array = VEHICULOS[String(motor.mod.metro.de_linea(String(ln["id"])).get("vehiculo", "tren"))]
	return "%s %s" % [Tema.miles(n), Idioma.t(String(v[0] if n == 1 else v[1]))]


static func minutos(x: float) -> String:
	## «cada 6 min», «cada 45 s».
	return Idioma.t("cada %d s") % roundi(x * 60.0) if x < 1.0 else Idioma.t("cada %s min") % Tema.num(x)


static func resumen(motor: MotorTurno, ln: Dictionary) -> String:
	## Una frase con los pasajeros de la línea: «96.000 viajes al día · 69 % de ocupación»; "" si no funciona.
	var c := motor.mod.metro.ahora(String(ln["id"]))
	return "" if c.is_empty() else Idioma.t("%s viajes al día · %s de ocupación") % [Tema.miles(int(c["viajes"])), Tema.pct_frac(float(c["ocupacion"]))]


static func estado_corto(motor: MotorTurno) -> String:
	## Para el Despacho: la línea más llena.
	var peor := {}
	for ln in motor.estado.lineas_jugador:
		var c := motor.mod.metro.ahora(String(ln["id"]))
		if not c.is_empty() and (peor.is_empty() or float(c["ocupacion"]) > float(peor["ocupacion"])):
			peor = c
			peor["n"] = RedCrecimiento.nombre(ln)
	if peor.is_empty():
		return Idioma.t("Tus líneas todavía están en obras.")
	return Idioma.t("%s: %s de ocupación en hora punta.") % [peor["n"], Tema.pct_frac(float(peor["ocupacion"]))]


static func crear(motor: MotorTurno, ln: Dictionary, avisar: Callable, al_cambiar: Callable) -> Control:
	var id := String(ln["id"])
	var capa := ColorRect.new()
	capa.name = "PanelLinea"
	capa.color = Tema.FONDO_CLARO
	capa.set_anchors_preset(Control.PRESET_FULL_RECT)
	capa.mouse_filter = Control.MOUSE_FILTER_STOP
	var col := VBoxContainer.new()
	col.set_anchors_preset(Control.PRESET_FULL_RECT)
	col.offset_left = 16.0
	col.offset_right = -16.0
	col.offset_top = Tema.margen_superior() + 8.0
	col.offset_bottom = -12.0 - Tema.margen_inferior()
	col.add_theme_constant_override("separation", 10)
	capa.add_child(col)
	var cab := HBoxContainer.new()
	cab.add_theme_constant_override("separation", 10)
	var tit := VBoxContainer.new()
	tit.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tit.add_theme_constant_override("separation", -2)
	tit.add_child(Tema.etiqueta_corta(Idioma.t("LÍNEA %s · PASAJEROS") % id, 10, Tema.GRIS_CLARO, false, 700))
	tit.add_child(Tema.etiqueta(RedCrecimiento.nombre(ln), 20, Tema.TINTA, true))
	cab.add_child(tit)
	var volver := PantallaRed.boton_borde("Volver")
	volver.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	volver.pressed.connect(capa.queue_free)
	cab.add_child(volver)
	col.add_child(cab)
	var cuerpo := VBoxContainer.new()
	cuerpo.name = "Cuerpo"
	cuerpo.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	cuerpo.add_theme_constant_override("separation", 12)
	var aire := MarginContainer.new()  # la barra de desplazamiento no tapa el borde de las tarjetas
	aire.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	aire.add_theme_constant_override("margin_right", 12)
	aire.add_child(cuerpo)
	col.add_child(FilasUI.scroll(aire))
	_llenar(cuerpo, motor, ln, avisar, al_cambiar)
	return Tapa.cubrir(capa)


static func _tarjeta(padre: Control, titulo: String) -> VBoxContainer:
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", Tema.caja(Color.WHITE, 16, Tema.BORDE_CLARO, 1))
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 8)
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	v.add_child(Tema.etiqueta(titulo, 14, Tema.TINTA, true))
	p.add_child(v)
	padre.add_child(p)
	return v


static func _llenar(cuerpo: VBoxContainer, motor: MotorTurno, ln: Dictionary, avisar: Callable, al_cambiar: Callable) -> void:
	for h in cuerpo.get_children():
		cuerpo.remove_child(h)
		h.queue_free()
	var id := String(ln["id"])
	var mt := motor.mod.metro
	var hoy := mt.ahora(id)
	var padre: Control = cuerpo
	var der: Control = cuerpo
	if Disposicion.activa():  # escritorio: a la izquierda cómo va; a la derecha lo que decides
		var h := HBoxContainer.new()
		h.add_theme_constant_override("separation", 16)
		padre = FilasUI.col(12)
		der = FilasUI.col(12)
		for x: Control in [padre, der]:
			x.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			x.size_flags_stretch_ratio = 1.0
			h.add_child(x)
		cuerpo.add_child(h)
	_como_va(padre, motor, ln, hoy)
	_por_estacion(padre, motor, ln, avisar, func() -> void:
		al_cambiar.call()
		_llenar(cuerpo, motor, ln, avisar, al_cambiar))
	_decisiones(der, motor, ln, hoy, func(accion: String, valor: String) -> void:
		var r := mt.decidir(accion, id, valor)
		avisar.call(_hecho(motor, ln, accion) if bool(r["ok"]) else Razones.texto(r))
		if bool(r["ok"]):
			al_cambiar.call()
			_llenar(cuerpo, motor, ln, avisar, al_cambiar))
	cuerpo.add_child(Tema.etiqueta("Cifras ilustrativas del juego: no hay datos oficiales de líneas que no existen. Los viajes de noche y las horas de punta son promedios.", 10, Tema.GRIS_CLARO))


static func _como_va(padre: Control, motor: MotorTurno, ln: Dictionary, hoy: Dictionary) -> void:
	var v := _tarjeta(padre, "Cómo va hoy")
	var s := motor.mod.metro.estado(String(ln["id"]))
	var fila := HFlowContainer.new()
	fila.add_theme_constant_override("h_separation", 20)
	for par in [[Tema.miles(int(hoy["viajes"])), "viajes al día"], [Tema.pct_frac(float(hoy["ocupacion"])), "de ocupación en hora punta"], [vehiculos(motor, ln, motor.mod.metro.corriendo(String(ln["id"]), int(s["i"]), float(s["p"]))), Idioma.t("en servicio · %d de reserva") % motor.mod.metro.reserva(String(ln["id"]))]]:
		var c := FilasUI.col(-2)
		c.add_child(Tema.etiqueta_corta(String(par[0]), 19, Tema.TINTA, true))
		c.add_child(Tema.etiqueta_corta(String(par[1]), 11, Tema.GRIS_CLARO))
		fila.add_child(c)
	v.add_child(fila)
	v.add_child(_barra(float(hoy["ocupacion"]), String(hoy["clave"])))
	var dias := motor.mod.dias_red.historia(String(ln["id"]))
	v.add_child(Tema.etiqueta(Idioma.t(String(NIVELES[hoy["clave"]])) + "." + (" " + _efecto(motor, hoy) if motor.estado.etapa == "gobierno" else ""), 12, Tema.TINTA, false, 600))
	var obra := motor.mod.imprevistos.de_linea(String(ln["id"]))
	if int(obra["semanas"]) > 0:
		v.add_child(Tema.etiqueta(Idioma.t("Su obra estuvo detenida %s por imprevistos.") % Tema.cuantos(int(obra["semanas"]), "semana", "semanas"), 11, Tema.GRIS_CLARO))
	if int(dias["total"]) > 0:
		v.add_child(Tema.etiqueta(Idioma.t("Días difíciles: %d. Salieron bien: %d.") % [int(dias["total"]), int(dias["bien"])], 11, Tema.GRIS_CLARO))
	if motor.mod.metro.en_taller(String(ln["id"])) > 0:
		v.add_child(Tema.etiqueta(Idioma.t("En revisión después de un día difícil: %s, por %s.") % [vehiculos(motor, ln, motor.mod.metro.en_taller(String(ln["id"]))), Tema.cuantos(int(s["t"][0]) - motor.eventos.semana_abs(), "semana", "semanas")], 11, Tema.GRIS_CLARO))
	for x in s["ped"]:
		if motor.estado.etapa != "gobierno":
			v.add_child(Tema.etiqueta(Idioma.t("Quedaron en camino: %s. Llegan si vuelves a gobernar.") % vehiculos(motor, ln, int(x[1])), 11, Tema.GRIS_CLARO))
			continue
		v.add_child(Tema.etiqueta(Idioma.t("Vienen en camino: %s, en %s.") % [vehiculos(motor, ln, int(x[1])), Tema.cuantos(maxi(1, int(x[0]) - motor.eventos.semana_abs()), "semana", "semanas")], 11, Tema.GRIS_CLARO))


static func _efecto(motor: MotorTurno, c: Dictionary) -> String:
	## Lo que la línea mueve: aprobación de su región por semana y caja al año.
	return Idioma.t("Aprobación en su región: cerca de %s por semana. Caja: %s al año.") % [Tema.dec_signo(float(c["aprobacion"]) * (motor.fx.rendimiento() if float(c["aprobacion"]) > 0.0 else 1.0), 2), Tema.dec_signo(float(c["caja"]) * 52.0, 1)]


static func _barra(x: float, clave: String) -> Control:
	var b := ProgressBar.new()
	b.show_percentage = false
	b.max_value = 1.5
	b.step = 0.001
	b.value = x
	b.custom_minimum_size = Vector2(0, 10)
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	b.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.add_theme_stylebox_override("background", Tema.caja(Color("#E7E1D3"), 5))
	b.add_theme_stylebox_override("fill", Tema.caja(color(clave), 5))
	return b


static func cargas(motor: MotorTurno, ln: Dictionary) -> Array[Dictionary]:
	## Cada estación abierta: {n: nombre, v: suben al día, oc: qué tan llena, clave}. La más concurrida va como la línea; las demás, en proporción.
	var id := String(ln["id"])
	var hoy := motor.mod.metro.ahora(id)
	var res: Array[Dictionary] = []
	if hoy.is_empty():
		return res
	var vs := motor.mod.metro.por_estacion(id, int(hoy["viajes"]))
	var tope: int = maxi(1, vs.max()) if not vs.is_empty() else 1
	for i in range(vs.size()):
		var oc := float(hoy["ocupacion"]) * float(vs[i]) / float(tope)
		res.append({"n": RedCrecimiento.estacion(String(ln["nombres_estaciones"][i])), "v": vs[i], "oc": oc, "clave": motor.mod.metro.nivel(oc)})
	return res


static func _capa(n: Node) -> Node:
	while n.get_parent() != null and String(n.name) != "PanelLinea":
		n = n.get_parent()
	return n


static func _por_estacion(padre: Control, motor: MotorTurno, ln: Dictionary, avisar: Callable, al_cambiar: Callable) -> void:
	var v := _tarjeta(padre, "Estación por estación")
	var ident := PantallaRed.boton_borde("Mural, comercio y acceso")
	ident.name = "Identidad"
	ident.pressed.connect(func() -> void: _capa(ident).add_child(PanelEstaciones.crear(motor, ln, avisar, al_cambiar)))
	v.add_child(ident)
	var marcas := {}  # lo que cada estación conservó de los imprevistos de su obra
	for x in motor.mod.imprevistos.de_linea(String(ln["id"]))["marcas"]:
		marcas[String((ln["nombres_estaciones"] as Array)[int(x["est"])])] = Idioma.t(String(x["texto"]))
	for c in cargas(motor, ln):
		var g := FilasUI.col(2)
		var f := HBoxContainer.new()
		var n := Tema.etiqueta(String(c["n"]), 12, Tema.TINTA, false, 600)
		n.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		f.add_child(n)
		f.add_child(Tema.etiqueta_corta(Idioma.t("%s suben · %s") % [Tema.miles(int(c["v"])), Idioma.t(String(NIVELES[c["clave"]])).to_lower()], 11, Tema.GRIS_CLARO))
		g.add_child(f)
		g.add_child(_barra(float(c["oc"]), String(c["clave"])))
		if marcas.has(String(c["n"])):
			g.add_child(Tema.etiqueta(String(marcas[String(c["n"])]) + ".", 11, Tema.TINTA, false, 600))
		v.add_child(g)
	var hoy := motor.mod.metro.ahora(String(ln["id"]))
	var fuera := motor.mod.metro.fuera_de_santiago(String(ln["id"]), int(hoy.get("viajes", 0)))
	if fuera > 0:
		v.add_child(Tema.etiqueta(Idioma.t("En el resto del recorrido, hasta Valparaíso, suben %s.") % Tema.miles(fuera), 11, Tema.GRIS_CLARO))
	var faltan := (ln["estaciones"] as Array).size() - motor.mod.metro.estaciones_abiertas(String(ln["id"]))
	if faltan > 0:
		v.add_child(Tema.etiqueta(Idioma.t("Funciona el primer tramo: faltan %s por abrir.") % Tema.cuantos(faltan, "estación", "estaciones"), 11, Tema.GRIS_CLARO))


static func _decisiones(padre: Control, motor: MotorTurno, ln: Dictionary, hoy: Dictionary, hacer: Callable) -> void:
	var id := String(ln["id"])
	var mt := motor.mod.metro
	var s := mt.estado(id)
	var mins: Array = mt.de_linea(String(ln["id"]))["minutos"]
	var sem := motor.eventos.semana_abs() - int(s["ab"])
	var gob := motor.estado.etapa == "gobierno"
	var v := _tarjeta(padre, "Cada cuánto pasa en hora punta")
	if not gob:
		v.add_child(Tema.etiqueta("Ya no gobiernas: la línea sigue con lo que dejaste.", 12, Tema.GRIS_CLARO))
		return
	var elegido := {"i": int(s["i"]), "n": bool(s["n"])}
	var espera := mt.espera(id)
	var fila := HFlowContainer.new()
	fila.name = "Frecuencias"
	fila.add_theme_constant_override("h_separation", 6)
	fila.add_theme_constant_override("v_separation", 6)
	v.add_child(fila)
	var noche := PantallaRed.boton_borde("")
	noche.name = "Noche"
	v.add_child(noche)
	var previa := Tema.etiqueta("", 12, Tema.TINTA)
	previa.name = "Previa"
	previa.custom_minimum_size = Vector2(0, 66)
	v.add_child(previa)
	var aplicar := Tema.boton("Aplicar el cambio", Tema.ORO, Tema.TINTA, 14, 48)
	aplicar.name = "Aplicar"
	v.add_child(aplicar)
	var pintar := func() -> void:
		var i := int(elegido["i"])
		for k in range(fila.get_child_count()):
			var b: Button = fila.get_child(k)
			for e in ["normal", "hover", "pressed"]:
				b.add_theme_stylebox_override(e, Tema.caja(Tema.TINTA if k == i else Color.WHITE, 12, Tema.TINTA, 2))
			for e in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
				b.add_theme_color_override(e, Tema.TEXTO if k == i else Tema.TINTA)
		noche.text = Idioma.t("Horario nocturno: sí") if bool(elegido["n"]) else Idioma.t("Horario nocturno: no")
		var hacen := mt.trenes_para(id, i)
		var c := mt.calcular(id, i, bool(elegido["n"]), sem)
		var igual: bool = i == int(s["i"]) and bool(elegido["n"]) == bool(s["n"])
		if hacen > int(s["f"]):
			previa.text = Idioma.t("Para pasar %s hacen falta %s y tienes %d. Pídelos en «Más capacidad».") % [minutos(float(mins[i])), vehiculos(motor, ln, hacen), int(s["f"])]
		else:
			previa.text = (Idioma.t("Hoy pasa %s.") % minutos(float(mins[i])) if igual else Idioma.t("Con este cambio: %s viajes al día y %s de ocupación en hora punta.") % [Tema.miles(int(c["viajes"])), Tema.pct_frac(float(c["ocupacion"]))]) + " " + _efecto(motor, c)
		if espera > 0:
			previa.text += "\n" + Idioma.t("Cambiaste algo hace poco: podrás volver a hacerlo en %s.") % Tema.cuantos(espera, "semana", "semanas")
		aplicar.disabled = igual or espera > 0 or hacen > int(s["f"])
	for k in range(mins.size()):
		var b := Tema.boton(minutos(float(mins[k])), Color.WHITE, Tema.TINTA, 12, 44)
		b.pressed.connect(func() -> void:
			elegido["i"] = k
			pintar.call())
		fila.add_child(b)
	noche.pressed.connect(func() -> void:
		elegido["n"] = not bool(elegido["n"])
		pintar.call())
	aplicar.pressed.connect(func() -> void: hacer.call("servicio", str(int(elegido["i"]) * 2 + (1 if bool(elegido["n"]) else 0))))
	pintar.call()
	var t := _tarjeta(padre, "Más capacidad")
	var l := mt.lote(id)
	if int(l["n"]) <= 0:
		t.add_child(Tema.etiqueta("Ya tiene todos los que le sirven, incluso para la frecuencia más seguida.", 12, Tema.TINTA))
		return
	t.add_child(Tema.etiqueta(Idioma.t("Un pedido suma %s, cuesta %s de caja y demora %s en llegar.") % [vehiculos(motor, ln, int(l["n"])), Tema.dec(float(l["fiscal"])), Tema.cuantos(int(l["semanas"]), "semana", "semanas")], 12, Tema.TINTA))
	var pedir := Tema.boton(Idioma.t("Pedir %s") % vehiculos(motor, ln, int(l["n"])), Tema.TINTA, Tema.TEXTO, 14, 48)
	pedir.name = "Pedir"
	var no := "" if not hoy.is_empty() else Razones.texto({"razon": "metro_no_funciona"})
	if not (s["ped"] as Array).is_empty():
		no = Razones.texto({"razon": "metro_pedido_en_camino"})
	elif motor.estado.ind("fiscal") < float(l["fiscal"]):
		no = Idioma.t("No alcanza la caja: tienes %s.") % Tema.dec(motor.estado.ind("fiscal"))
	pedir.disabled = no != ""
	if no != "":
		t.add_child(Tema.etiqueta(no, 11, Tema.GRIS_CLARO))
	pedir.pressed.connect(func() -> void: hacer.call("trenes", "1"))
	t.add_child(pedir)


static func _hecho(motor: MotorTurno, ln: Dictionary, accion: String) -> String:
	var s := motor.mod.metro.estado(String(ln["id"]))
	if accion == "trenes":
		return Idioma.t("Pedido hecho: %s para %s.") % [vehiculos(motor, ln, int(s["ped"][-1][1])), RedCrecimiento.nombre(ln)]
	return Idioma.t("Listo: %s pasa %s%s.") % [RedCrecimiento.nombre(ln), minutos(float(motor.mod.metro.de_linea(String(ln["id"]))["minutos"][int(s["i"])])), Idioma.t(", también de noche") if bool(s["n"]) else ""]
