extends SceneTree
## Estaciones con identidad (dueño, 26-dic-2026: «Prepara las cinco», idea 2): datos, precios, celebración al abrir, aporte semanal, datos
## para dibujar la inauguración, guardado y pantalla.

var _fallos := 0


func _check(c: bool, msg: String) -> void:
	if not c:
		_fallos += 1
		print("FALLO ESTACIONES: ", msg)


func _init() -> void:
	_correr.call_deferred()


func _correr() -> void:
	Idioma.aplicar("es")
	var d := Datos.cargar_todo()
	for p in d["propuestas"]:  # la prueba cuenta con las cinco estaciones que tenía cada variante antes de combinar con la red
		for x in p["variantes"]:
			x["estaciones"] = x.get("estaciones_antes", x["estaciones"])
	_poner(d)
	_abrir(d)
	_semana(d)
	_promesas(d)
	_replay(d)
	await _pantalla(d)
	print("PRUEBA DE ESTACIONES CON IDENTIDAD SUPERADA" if _fallos == 0 else "PRUEBA DE ESTACIONES CON IDENTIDAD: %d fallos" % _fallos)
	quit(0 if _fallos == 0 else 1)


func _obra(d: Dictionary) -> MotorTurno:
	var m := AyudaRed.con_lineas(d, 6, 1, 0, 1100)
	m.estado.indicadores["fiscal"] = 50.0
	m.estado.indicadores["aprobacion"] = 50.0
	return m


func _region(m: MotorTurno) -> float:
	return float(m.estado.aprobacion_regional["metropolitana"])


func _poner(d: Dictionary) -> void:
	var m := _obra(d)
	var es := m.mod.estaciones
	es.amanecer()
	_check(not m.estado.extra.has(EstacionesIdentidad.MODULO) and es.aporta("P1").is_empty(), "sin elegir nada no deja rastro")
	for parte in es.cfg()["partes"]:
		for id in es.cfg()["partes"][parte]["opciones"]:
			var o := es.opcion(parte, id)
			_check(float(o["caja"]) < 0.0 and float(o["ap"]) > 0.0 and String(o["detalle"]) != "", "%s %s tiene precio, efecto y texto" % [parte, id])
	var antes := _region(m)
	var p := es.prever("P1:1", "m:mar")
	var r := es.decidir("P1:1", "m:mar")
	_check(bool(r["ok"]) and is_equal_approx(m.estado.ind("fiscal"), 50.0 + float(p["caja"])) and is_equal_approx(_region(m), antes), "se paga al elegir y se celebra después")
	_check(es.de_estacion("P1", 1)["mural"] == "mar" and es.de_estacion("P1", 0)["mural"] == "" and es.de_linea("P1").size() == 5, "queda en esa estación")
	_check(not bool(es.decidir("P1:1", "m:mar")["ok"]), "no se cobra dos veces lo mismo")
	var todas := es.prever("P1", "m:barrio")
	_check((todas["estaciones"] as Array) == [0, 2, 3, 4] and bool(es.decidir("P1", "m:barrio")["ok"]) and es.de_estacion("P1", 1)["mural"] == "mar" and es.faltan("P1", "m").is_empty(), "«en todas» no pisa lo que ya elegiste")
	_check(is_equal_approx(float(es.prever("P1:1", "m:trenes")["ap"]), 0.0) and bool(es.prever("P1:1", "m:trenes")["puede"]), "cambiar un mural por otro se puede, pero no se celebra de nuevo")
	for malo in [["P1:9", "m:mar"], ["P1:-1", "m:mar"], ["P1:x", "m:mar"], ["P1:0:9", "m:mar"], ["P1:+1", "m:trenes"], ["P1:-0", "m:trenes"], ["P1:99999999999999999999999", "m:mar"], ["P9:1", "m:mar"], ["P1:1", "m:nada"], ["P1:1", "z:mar"], ["P1:1", "m"], ["P1", "m:mar"], ["", ""]]:
		_check(not bool(es.decidir(malo[0], malo[1])["ok"]), "%s no existe" % [malo])
	m.estado.indicadores["fiscal"] = 0.0
	_check(String(es.decidir("P1:0", "c:cafe").get("razon", "")) == "fiscal_insuficiente", "sin caja no se puede")


func _abrir(d: Dictionary) -> void:
	var m := _obra(d)
	var es := m.mod.estaciones
	es.decidir("P1", "a:completo")
	es.decidir("P1", "m:oficios")
	m.estado.obras_en_curso[0]["dias_totales"] = 700
	var subidas: Array[float] = []
	for i in range(150):
		AyudaRed.avanzar(m, 1)
		for reg in m.estado.aprobacion_regional:
			m.estado.aprobacion_regional[reg] = 50.0
		m.estado.indicadores["aprobacion"] = 50.0
		es.amanecer()
		if _region(m) > 50.05:
			subidas.append(_region(m) - 50.0)
	_check(subidas.size() == 2 and subidas[0] + subidas[1] > 1.65 and subidas[0] + subidas[1] < 1.9, "se celebra al abrir el tramo y al completar la línea (%s)" % [subidas])
	_check(es.de_linea("P1").all(func(e: Dictionary) -> bool: return bool(e["abierta"])), "todas funcionan")
	m.estado.indicadores["fiscal"] = 50.0
	m.estado.indicadores["aprobacion"] = 50.0
	for reg in m.estado.aprobacion_regional:
		m.estado.aprobacion_regional[reg] = 50.0
	var p := es.prever("P1:0", "c:biblioteca")
	es.decidir("P1:0", "c:biblioteca")
	_check(is_equal_approx(m.estado.ind("fiscal"), 50.0 - 0.48) and absf(_region(m) - 50.0 - float(p["ap"])) < 0.02 and float(p["ap"]) > 0.0, "en una estación que ya funciona cuesta más y se nota de inmediato (%.3f y %.3f)" % [_region(m) - 50.0, p["ap"]])
	_check(_region(m) - 50.0 > 3.0 * (float(m.estado.aprobacion_regional["magallanes"]) - 50.0), "se celebra en su región, no en todo Chile")
	es.decidir("P1:0", "c:quiosco")
	_check(is_zero_approx(float(es.prever("P1:0", "c:biblioteca")["ap"])), "quitar y volver a poner no se celebra dos veces")


func _semana(d: Dictionary) -> void:
	var m := AyudaRed.con_lineas(d, 6, 1, 90)
	var mt := m.mod.metro
	var antes := mt.ahora("P1")
	for que in ["a:completo", "c:cafe"]:
		m.estado.indicadores["fiscal"] = 50.0
		_check(bool(m.mod.estaciones.decidir("P1", que)["ok"]), "%s en toda la línea" % que)
	var luego := mt.ahora("P1")
	_check(float(luego["viajes"]) / float(antes["viajes"]) > 1.05 and float(luego["viajes"]) / float(antes["viajes"]) < 1.09, "atrae viajes (%d y %d)" % [antes["viajes"], luego["viajes"]])
	_check(float(luego["caja"]) > float(antes["caja"]) + 0.01, "el café deja algo de caja por semana")


func _cincuenta(m: MotorTurno) -> void:
	m.estado.indicadores["fiscal"] = 50.0
	for reg in m.estado.aprobacion_regional:
		m.estado.aprobacion_regional[reg] = 50.0
	m.estado.indicadores["aprobacion"] = 50.0


func _texto(p: Node) -> String:
	return " | ".join(p.find_children("*", "Label", true, false).map(func(l: Label) -> String: return l.text) + p.find_children("Poner_*", "Button", true, false).map(func(b: Button) -> String: return b.text))


func _mirar(m: MotorTurno, k: int, op: String) -> String:
	## Lo que dice la pantalla al probar esa opción en la primera estación de la línea `k`.
	var p := PanelEstaciones.crear(m, m.estado.lineas_jugador[k], func(_t: String) -> void: pass)
	root.add_child(p)
	(p.find_child("Op_" + op, true, false) as Button).pressed.emit()
	var t := _texto(p)
	p.free()
	return t


func _promesas(d: Dictionary) -> void:
	## Lo que promete la pantalla, con cifras escritas a mano y medidas en el motor durante un año.
	var m := AyudaRed.con_lineas(d, 6, 3, 60, 210)
	var es := m.mod.estaciones
	_check(m.mod.metro.estaciones_abiertas("P1") == 5 and m.mod.metro.estaciones_abiertas("P3") == 4, "las líneas de la prueba ya funcionan completas")
	_cincuenta(m)
	var t := _mirar(m, 0, "c_cafe")
	_check(t.contains("Ponerlo aquí · 0,56 de caja") and t.contains("En las 5 que faltan · 2,80 de caja") and t.contains("0,8 de caja al año") and t.contains("Cuesta más"), "el café en el Metro dice su precio y lo que deja (%s)" % t)
	t = _mirar(m, 2, "c_cafe")
	_check(t.contains("0,6 de caja al año"), "en el tranvía, que lleva menos gente, deja menos (%s)" % t)
	_check(_mirar(m, 0, "c_biblioteca").contains("de aprobación al año"), "la biblioteca dice lo que más hace")
	for x: Array in [["P1", "c:cafe", 0.83, 0.0, 0.05], ["P1", "c:biblioteca", 0.0, 0.78, 0.05], ["P3", "c:cafe", 0.6, 0.0, 0.05], ["P3", "a:completo", 0.0, 0.2, 0.2]]:  # con el acceso, además, suma algo por los viajes que atrae
		var res := []
		var ocupa := 0.0
		for con in [false, true]:
			var z := AyudaRed.con_lineas(d, 6, 3, 60, 210)
			_cincuenta(z)
			var anio := z.mod.estaciones.al_anio(String(x[0]), String(x[1]).get_slice(":", 0), String(x[1]).get_slice(":", 1))
			if con:
				z.mod.estaciones.decidir(x[0], x[1])
				res.append(anio)
			var caja := 0.0
			var ap := 0.0
			var otra := 0.0
			for i in range(52):
				_cincuenta(z)
				z.estado.turno_actual += 1
				z.mod.metro.amanecer()
				caja += z.estado.ind("fiscal") - 50.0
				ap += _region(z) - 50.0
				otra += float(z.estado.aprobacion_regional["magallanes"]) - 50.0
			res.append([caja, ap, otra])
			if con:
				_check(is_equal_approx(float(z.mod.metro.ahora(x[0])["ocupacion"]), ocupa), "%s en %s: no llena la hora punta" % [x[1], x[0]])
			ocupa = float(z.mod.metro.ahora(x[0])["ocupacion"])
		var dc: float = res[2][0] - res[0][0]
		var da: float = res[2][1] - res[0][1]
		_check(absf(dc - float(res[1]["caja"])) < 0.05 + float(x[4]) * 0.5 and dc > float(x[2]) * 0.85, "%s en %s: la caja del año es la prometida (%.2f y %.2f)" % [x[1], x[0], dc, res[1]["caja"]])
		_check(absf(da - float(res[1]["ap"])) < float(x[4]) and da >= float(x[3]) * 0.8, "%s en %s: la aprobación del año es la prometida (%.2f y %.2f)" % [x[1], x[0], da, res[1]["ap"]])
		_check(absf(float(res[2][2]) - float(res[0][2])) < maxf(0.05, da * 0.4), "se nota en su región, no en todo Chile")
	_cambios(d)
	es.decidir("P1:0", "m:mar")
	_check(float(es.prever("P1:0", "a:completo")["ap"]) > 0.05, "lo celebrado por el mural no le quita al acceso")
	_check(_mirar(m, 0, "m_trenes").contains("no se celebra de nuevo") and not _mirar(m, 0, "a_completo").contains("no se celebra de nuevo"), "avisa que reemplazar no se celebra otra vez")
	var o := _obra(d)
	_cincuenta(o)
	o.mod.estaciones.decidir("P1:0", "c:biblioteca")
	_check(is_equal_approx(float(o.mod.estaciones.prever("P1:0", "c:quiosco")["pierde"]), 0.096) and _mirar(o, 0, "c_quiosco").contains("Gusta menos que lo que tenías: −0,10"), "cambiar por algo que gusta menos lo dice (%s, %s)" % [o.mod.estaciones.prever("P1:0", "c:quiosco"), _mirar(o, 0, "c_quiosco")])
	o.mod.estaciones.decidir("P1:4", "c:biblioteca")  # el primer tramo abre con las primeras: lo que elegiste en la última no cuenta todavía
	o.estado.obras_en_curso[0]["dias_totales"] = 700
	while not o.mod.metro.funciona("P1"):
		AyudaRed.avanzar(o, 1)
	var n := o.mod.metro.estaciones_abiertas("P1")
	_cincuenta(o)
	var parte := o.mod.estaciones.prever("P1", "m:mar")
	_check(int(parte["abiertas"]) == n and is_equal_approx(float(parte["caja"]), -0.15 * (float(5 - n) + 1.6 * float(n))) and float(parte["ahora"]) > 0.0 and float(parte["ahora"]) < float(parte["ap"]) * 0.7,
			"con el primer tramo abierto solo cuesta más donde ya funciona (%s)" % parte)
	_check(_mirar(o, 0, "m_mar").contains("%d ya funcionan y cuestan más" % n) and _mirar(o, 0, "m_mar").contains("a medida que abran las demás"), "y la pantalla lo explica (%s)" % _mirar(o, 0, "m_mar"))
	_check(absf(float(o.mod.estaciones.pierde_al_anio("P1", 0, "c", "quiosco")["ap"]) - 0.156) < 0.01 and _mirar(o, 0, "c_quiosco").contains("cuando la línea esté completa perderá al año cerca de: 0,16 de aprobación"),
			"con el primer tramo, lo que se pierde se cuenta con la línea completa y se dice (%s)" % _mirar(o, 0, "c_quiosco"))
	for i in range(n - 1):
		_cincuenta(o)
		o.mod.estaciones.decidir("P1:%d" % i, "m:mar")
	_check(_mirar(o, 0, "m_mar").contains("Una ya funciona y cuesta más."), "una sola abierta, en singular (%s)" % _mirar(o, 0, "m_mar"))
	_check(absf(float(o.mod.estaciones.al_anio("P1", "c", "cafe")["caja"]) - 0.83) < 0.03, "el año se promete con la línea completa")
	_check(n < 5 and is_equal_approx(float(o.mod.estaciones.aporta("P1")["ap"]), 0.025 / float(n)) and is_equal_approx(float(o.mod.estaciones.aporta("P1")["atrae"]), 0.01 / float(n)), "solo aportan las estaciones abiertas (%d)" % n)
	o.estado.extra["imprevistos"] = {"o": {}, "act": {}, "h": [{"id": "vasijas", "ob": "x", "lin": "P1", "est": 1, "op": 0, "bien": true, "c": 1, "sem": 3, "s": 12, "ap": 0.3, "v": 2}]}
	_check(o.mod.estaciones.de_estacion("P1", 1)["marca"] == "vasijas" and String(o.mod.estaciones.de_estacion("P1", 1)["marca_texto"]).contains("Vitrina") and o.mod.estaciones.de_estacion("P1", 2)["marca"] == "", "la estación muestra lo que dejó su obra")
	var tren := AyudaRed.con_lineas(d, 6, 4, 60, 210)
	_cincuenta(tren)
	tren.mod.estaciones._celebrar(tren, "P4", 1.5)
	_check(float(tren.estado.aprobacion_regional["metropolitana"]) > float(tren.estado.aprobacion_regional["valparaiso"]) + 0.2 and _mirar(tren, 3, "c_biblioteca").contains("(Región Metropolitana)") and _mirar(tren, 3, "c_biblioteca").contains("(Valparaíso)"),
			"las estaciones del tren que se ven están en Santiago: ahí se celebran, y el servicio se nota en Valparaíso (%s)" % _mirar(tren, 3, "c_biblioteca"))
	o.estado.etapa = "campana"
	_check(not bool(o.mod.estaciones.decidir("P1:2", "m:mar")["ok"]), "fuera del gobierno no se decide")


func _un_anio(d: Dictionary, k: int, antes: Array, luego: String, reg: String) -> Array:
	## [caja, aprobación en `reg`, en `metropolitana`] que deja la línea `k` en un año con `antes` puesto y, si se pide, con el cambio `luego`.
	var z := AyudaRed.con_lineas(d, 6, k, 60 + 20 * k, 210)
	for x in antes + ([luego] if luego != "" else []):
		_cincuenta(z)
		z.mod.estaciones.decidir(String(x).get_slice(" ", 0), String(x).get_slice(" ", 1))
	var res := [0.0, 0.0, 0.0]
	for i in range(52):
		_cincuenta(z)
		z.estado.turno_actual += 1
		z.mod.metro.amanecer()
		res[0] += z.estado.ind("fiscal") - 50.0
		res[1] += float(z.estado.aprobacion_regional[reg]) - 50.0
		res[2] += float(z.estado.aprobacion_regional["metropolitana"]) - 50.0
	_check(z.mod.metro.estaciones_abiertas("P%d" % k) >= 4, "la línea P%d ya funciona completa" % k)
	return res


func _cambios(d: Dictionary) -> void:
	## Cambiar una estación: lo que la pantalla dice que se deja de ganar es lo que falta al año, con la línea pareja o mezclada.
	for x: Array in [[["P1 c:biblioteca"], "quiosco", "0,16 de aprobación"], [["P1:0 c:biblioteca"], "quiosco", "0,16 de aprobación"],
			[["P1:0 c:biblioteca", "P1 c:cafe"], "quiosco", "0,16 de aprobación"], [["P1 c:cafe"], "biblioteca", "0,17 de caja"]]:
		var m := AyudaRed.con_lineas(d, 6, 1, 60, 210)
		for y: String in x[0]:
			_cincuenta(m)
			m.mod.estaciones.decidir(y.get_slice(" ", 0), y.get_slice(" ", 1))
		var dice := m.mod.estaciones.pierde_al_anio("P1", 0, "c", x[1])
		var a := _un_anio(d, 1, x[0], "", "metropolitana")
		var b := _un_anio(d, 1, x[0], "P1:0 c:" + String(x[1]), "metropolitana")
		var t := _mirar(m, 0, "c_" + String(x[1]))
		_check(t.contains("la línea pierde al año cerca de: " + String(x[2])), "%s: la pantalla dice lo que se deja de ganar (%s)" % [x, t])
		_check(t.contains("0,2 % de sus viajes") == (String(x[1]) == "quiosco"), "%s: y los viajes (%s)" % [x, t])
		_check(absf(maxf(0.0, a[0] - b[0]) - float(dice["caja"])) < 0.02 and absf(maxf(0.0, a[1] - b[1]) - float(dice["ap"])) < 0.02,
				"%s: es lo que falta al año (%s, %s y %s)" % [x, a, b, dice])
	var m4 := AyudaRed.con_lineas(d, 6, 1, 60, 210)
	for i in range(4):
		_cincuenta(m4)
		m4.mod.estaciones.decidir("P1:%d" % i, "m:mar")
	_check(_mirar(m4, 0, "m_mar").contains("En la que falta · 0,24 de caja"), "una sola, en singular (%s)" % _mirar(m4, 0, "m_mar"))
	var sin := _un_anio(d, 4, [], "", "valparaiso")
	var con := _un_anio(d, 4, ["P4 c:biblioteca"], "", "valparaiso")
	_check(con[1] - sin[1] > 0.2 and con[1] - sin[1] > 2.0 * (con[2] - sin[2]), "en el tren, el servicio de cada semana se nota en Valparaíso (%s y %s)" % [sin, con])
	var tren := AyudaRed.con_lineas(d, 6, 4, 60, 210)
	_cincuenta(tren)
	tren.mod.estaciones.decidir("P4", "c:biblioteca")
	_check(_mirar(tren, 3, "c_quiosco").contains("de aprobación (Valparaíso)"), "y al cambiarla dice dónde se pierde (%s)" % _mirar(tren, 3, "c_quiosco"))


func _replay(d: Dictionary) -> void:
	var m := AyudaRed.partida_con_linea(d, func(x: MotorTurno) -> void:
		if x.estado.turno_actual % 5 == 0:
			for ln in x.estado.lineas_jugador:
				x.mod.estaciones.decidir("%s:%d" % [ln["id"], x.estado.turno_actual % 4], ["m:mar", "c:quiosco", "a:completo"][x.estado.turno_actual / 5 % 3]), 1)
	_check(not m.mod.estaciones.estado().is_empty(), "la partida real eligió estaciones")
	var g: Dictionary = JSON.parse_string(JSON.stringify(m.estado.exportar_guardado(Datos.huella(d))))
	_check(Partida.reproducir(d, g).estado.calcular_huella() == m.estado.calcular_huella(), "la partida se reproduce idéntica")
	for ent in g["entradas"]:
		if String(ent.get("modulo", "")) == EstacionesIdentidad.MODULO:
			ent["b"] = "x"
	_check(Partida.reproducir(d, g) != null, "con entradas dañadas la partida carga")


func _nombre(p: Control, op: String) -> String:
	return (p.find_child("Op_" + op, true, false) as Button).accessibility_name


func _tocar(p: Control, que: String) -> void:
	(p.find_child(que, true, false) as Button).pressed.emit()


func _en_obras(d: Dictionary) -> void:
	## Con la línea en obras: cambiar por algo que gusta menos resta en la carta, y cada estación dice si funciona o no.
	var o := _obra(d)
	_cincuenta(o)
	o.mod.estaciones.decidir("P1:0", "c:biblioteca")
	var p := PanelEstaciones.crear(o, o.estado.lineas_jugador[0], func(_t: String) -> void: pass)
	root.add_child(p)
	var x := o.mod.estaciones.prever("P1:0", "c:quiosco")
	_check(float(x["pierde"]) > 0.05 and AyudaRed.fichas(p.find_child("Op_c_quiosco", true, false).get_parent()).get(Idioma.t("Aprob. %s") % Tema.dec_signo(float(x["ap"]) - float(x["pierde"]), 2), 0) == -1, "en obras, la carta descuenta lo que se pierde")
	_check(p._sub.text.begins_with(Idioma.t("En obras: lo que elijas estará listo el día que abra.")) and (p.find_child("Estacion1", true, false) as Button).accessibility_name.contains(Idioma.t("En obras")), "en obras lo dice (%s)" % p._sub.text)
	for parte: String in PanelEstaciones.PARTES:
		for id: String in o.mod.estaciones.cfg()["partes"][parte]["opciones"]:
			_check((p.find_child("Op_%s_%s" % [parte, id], true, false).get_parent() as CartaMano).dibujo.get_bound_arguments() == [parte, id], "%s:%s se dibuja a sí misma" % [parte, id])
	p.free()
	var y := AyudaRed.con_lineas(d, 6, 3, 60, 210)
	var q := PanelEstaciones.crear(y, y.estado.lineas_jugador[0], func(_t: String) -> void: pass)
	root.add_child(q)
	_check(q._sub.text.begins_with(Idioma.t("Ya funciona.")) and (q.find_child("Estacion1", true, false) as Button).accessibility_name.contains(Idioma.t("Ya funciona.").trim_suffix(".")), "abierta lo dice (%s)" % q._sub.text)
	q.free()


func _cartas(d: Dictionary) -> void:
	## Lo que dice cada carta, lo que se prueba y lo que se pierde al cambiar, comparado con el motor.
	var m := AyudaRed.con_lineas(d, 6, 3, 60, 210)
	var es := m.mod.estaciones
	_cincuenta(m)
	es.decidir("P1:0", "c:biblioteca")
	es.decidir("P1:0", "m:barrio")
	_cincuenta(m)
	var veces := [0]
	var avisos := []
	var p := PanelEstaciones.crear(m, m.estado.lineas_jugador[0], func(t: String) -> void: avisos.append(t), func() -> void: veces[0] += 1)
	root.add_child(p)
	for est in [0, 1]:
		_tocar(p, "Estacion%d" % est)
		for parte: String in PanelEstaciones.PARTES:
			var ya := String(es.elegido("P1", est).get(parte, ""))
			for id: String in es.cfg()["partes"][parte]["opciones"]:
				var dice := _nombre(p, parte + "_" + id)
				var eti := "%d %s:%s (%s)" % [est, parte, id, dice]
				if id == ya:
					_check(dice.contains(Idioma.t("Ya está")) and not dice.contains(Idioma.t("Caja −%s") % ""), eti + ": lo puesto dice que ya está")
					continue
				var x := es.prever("P1:%d" % est, "%s:%s" % [parte, id])
				var ap := float(x["ap"]) - float(x["pierde"])
				_check(dice.contains(Idioma.t("Caja −%s") % Tema.dec(-float(x["caja"]), 2)), eti + ": su costo")
				_check(dice.contains(Idioma.t("Aprob. %s") % Tema.dec_signo(ap, 2)) if absf(ap) >= 0.005 else not dice.contains((Idioma.t("Aprob. %s") % "").strip_edges()), eti + ": su aprobación")
				var antes := {} if ya == "" else es.opcion(parte, ya)
				for y: Array in PanelEstaciones.LARGO:
					var dif := float(es.opcion(parte, id).get(y[0], 0.0)) - float(antes.get(y[0], 0.0))
					_check(dice.contains(Idioma.t(y[1])) == (dif > 0.000001) and dice.contains(Idioma.t(y[2])) == (dif < -0.000001), eti + ": lo que da cada año")
	_check(_nombre(p, "c_cafe").contains(Idioma.t("Deja caja")), "el café deja caja")
	_tocar(p, "Estacion0")
	_check(_nombre(p, "c_cafe").contains(Idioma.t("Gusta menos")), "cambiar la biblioteca por el café dice que gusta menos")
	var chapa: Label = p.find_child("Probando", true, false)
	_check(not chapa.visible, "sin probar, nada lo anuncia")
	_tocar(p, "Op_c_cafe")
	_check(chapa.visible and p._escena.estacion["comercio"] == "cafe" and es.elegido("P1", 0)["c"] == "biblioteca", "lo que se prueba se ve y se anuncia")
	_check((p.find_child("Parte_c", true, false) as Button).accessibility_name.contains(Idioma.t("Probando: %s") % p._dice("c", "cafe", "nombre")) and (p.find_child("Parte_m", true, false) as Button).accessibility_name.contains(p._dice("m", "barrio", "nombre")), "y también para quien usa lector")
	_check((p.find_child("Estacion0", true, false) as Button).accessibility_name.contains(p._dice("c", "biblioteca", "nombre")) and p._sub.text.contains(Idioma.t("Tiene %d de 3: mural, locales y acceso.") % 2), "cada estación dice lo que tiene (%s)" % p._sub.text)
	_check((p.find_child("Parte_c", true, false) as Button).text.contains("•") and (p.find_child("Parte_m", true, false) as Button).text.contains("✓"), "la mano distingue lo probado de lo puesto")
	_tocar(p, "Parte_m")
	_tocar(p, "Estacion1")
	_check(not chapa.visible and p._escena.estacion["comercio"] == "", "la prueba es de una estación")
	_tocar(p, "Estacion0")
	_check(chapa.visible and p._escena.estacion["comercio"] == "cafe", "y no se pierde al volver")
	_tocar(p, "Op_c_biblioteca")
	_check(not chapa.visible, "volver a lo puesto deja de probar")
	_check(_texto(p).contains("Ya está en esta estación.") and p.find_child("Poner_c_aqui", true, false) == null, "lo puesto no se vuelve a cobrar")
	_tocar(p, "Op_c_cafe")
	avisos.clear()
	var antes_veces: int = veces[0]
	(p.find_child("Poner_c_aqui", true, false) as Button).grab_focus()
	_tocar(p, "Poner_c_aqui")
	_check(root.gui_get_focus_owner() == p.find_child("Op_c_cafe", true, false), "con teclado, el foco queda en la carta puesta")
	_check(avisos.size() == 1 and String(avisos[0]).contains(p._dice("c", "cafe", "nombre")) and String(avisos[0]).contains(String(m.estado.lineas_jugador[0]["nombres_estaciones"][0])) and veces[0] == antes_veces + 1 and not chapa.visible, "ponerlo avisa, actualiza la lista y deja de ser prueba (%s)" % [avisos])
	m.estado.indicadores["fiscal"] = 0.1
	_tocar(p, "Op_a_completo")
	var b: Button = p.find_child("Poner_a_aqui", true, false)
	_check(b.disabled and (p.find_child("CajaHoy", true, false) as Label).text == Idioma.t("No alcanza la caja: tienes %s.") % Tema.dec(0.1, 2), "sin caja no se puede y el motivo está junto al botón, en el idioma de quien juega")
	var cara: CartaMano = p.find_child("Op_a_completo", true, false).get_parent()
	_check(cara._arte.modulate != Color.WHITE and AyudaRed.ficha_caja_mal(cara, es.prever("P1:0", "a:completo"), 0.1) == "" and _nombre(p, "a_completo").contains(Idioma.t("Hoy no se puede")), "y la carta que no alcanzas a pagar lo dice (%s)" % [AyudaRed.fichas(cara)])
	p.free()
	for x in [[0, "nombre", "detalle"], [2, "nombre_calle", "detalle_calle"]]:
		var q := PanelEstaciones.crear(m, m.estado.lineas_jugador[x[0]], func(_t: String) -> void: pass)
		root.add_child(q)
		_tocar(q, "Op_a_completo")
		_check(_nombre(q, "a_completo").begins_with(Idioma.t(es.opcion("a", "completo")[x[1]])) and _texto(q).contains(Idioma.t(es.opcion("a", "completo")[x[2]])), "la línea %d habla de su estación o su parada" % x[0])
		q.free()
	_en_obras(d)
	m.estado.etapa = "campana"
	var fuera := PanelEstaciones.crear(m, m.estado.lineas_jugador[0], func(_t: String) -> void: pass)
	root.add_child(fuera)
	_check(_texto(fuera).contains("Ya no gobiernas") and fuera.find_child("Op_c_cafe", true, false) == null and (fuera.find_child("Mesa", true, false) as Control).size_flags_vertical == Control.SIZE_SHRINK_BEGIN, "fuera del gobierno solo se miran, sin una mesa vacía")
	fuera.free()


func _pantalla(d: Dictionary) -> void:
	for idioma in ["es", "en"]:
		Idioma.aplicar(idioma)
		var m := _obra(d)
		var dicho := [""]
		var p := PanelEstaciones.crear(m, m.estado.lineas_jugador[0], func(t: String) -> void: dicho[0] = t)
		root.add_child(p)
		await process_frame
		(p.find_child("Estacion2", true, false) as Button).pressed.emit()
		(p.find_child("Op_m_mar", true, false) as Button).pressed.emit()
		await process_frame
		_check(is_equal_approx(m.estado.ind("fiscal"), 50.0) and m.mod.estaciones.elegido("P1", 2).is_empty(), "probar es gratis")
		(p.find_child("Poner_m_aqui", true, false) as Button).pressed.emit()
		await process_frame
		_check(m.mod.estaciones.de_estacion("P1", 2)["mural"] == "mar" and String(dicho[0]) != "", "ponerlo lo deja en la estación que miras")
		_check(String(dicho[0]).contains(String(m.estado.lineas_jugador[0]["nombres_estaciones"][2])), "y el aviso nombra esa estación (%s)" % dicho[0])
		(p.find_child("Poner_m_todas", true, false) as Button).pressed.emit()
		await process_frame
		_check(m.mod.estaciones.faltan("P1", "m").is_empty() and p.find_child("Poner_m_todas", true, false) == null, "y en todas las que faltan")
		(p.find_child("Parte_c", true, false) as Button).pressed.emit()
		(p.find_child("Op_c_cafe", true, false) as Button).pressed.emit()
		var carta: CartaMano = p.find_child("Op_c_cafe", true, false).get_parent()
		_check((p.find_child("Mano_c", true, false) as Control).visible and not (p.find_child("Mano_m", true, false) as Control).visible and carta.elegida, "cada parte tiene su mano y la carta tocada queda elegida")
		_check((carta._boton as Button).accessibility_name.contains(Tema.dec(-float(m.mod.estaciones.prever("P1:2", "c:cafe")["caja"]), 2)), "la carta dice lo que cuesta en esta estación (%s)" % carta._boton.accessibility_name)
		_check(PanelEstaciones.resumen(m, m.estado.lineas_jugador[0]).contains("5"), "resumen")
		p.queue_free()
		await process_frame
		_cartas(d)
		var red := PantallaRed.crear(m)
		root.add_child(red)
		await process_frame
		(red.find_child("EstacionesP1", true, false) as Button).pressed.emit()
		await process_frame
		_check(red.find_child("PanelEstaciones", true, false) != null, "se llega desde «Tus líneas» con la línea en obras")
		red.queue_free()
		await process_frame
	Idioma.aplicar("es")
	var m2 := AyudaRed.con_lineas(d, 6, 1, 60)
	var ficha := PanelLinea.crear(m2, m2.estado.lineas_jugador[0], func(_t: String) -> void: pass, func() -> void: pass)
	root.add_child(ficha)
	await process_frame
	(ficha.find_child("Identidad", true, false) as Button).pressed.emit()
	await process_frame
	_check(ficha.find_child("PanelEstaciones", true, false) != null, "y desde la ficha de una línea que ya funciona")
	ficha.queue_free()
	await process_frame
