extends SceneTree
## §R11: spot de la franja con más piezas y público objetivo. El público cambia cuánto rinde cada tono, la semana de la campaña pesa
## (los indecisos rinden poco al principio y mucho al final), el total tiene tope, «Tu base» ordena el partido, «Regiones» deja votos
## donde vas peor; «Todo el país» es el spot de siempre; el replay con público da lo mismo; el panel ofrece los públicos.

var _fallos := 0


func _check(c: bool, msg: String) -> void:
	if not c:
		_fallos += 1
		print("FALLO SPOT: ", msg)


func _nueva(datos: Dictionary, semilla: int) -> MotorTurno:
	var resp: Array[Dictionary] = []
	for pr in datos["ideologia"]["preguntas"]:
		resp.append(pr["opciones"][1])
	return Partida.crear(datos, semilla, GeneradorPartido.construir_partido("Spo", "SPO", "metropolitana", resp, datos["ideologia"]))


func _init() -> void:
	var datos := Datos.cargar_todo()
	var s: Dictionary = datos["leyes"]["campana_activa"]["spot"]
	var m := _nueva(datos, 311)
	var c := m.mod.campana
	# 0) Datos: 6 piezas por parte, 6 públicos, cada público se puede usar con cualquier combinación.
	for parte in ["aperturas", "mensajes", "cierres"]:
		_check((s[parte] as Array).size() >= 6, "%s: al menos 6 piezas" % parte)
	_check((s["publicos"] as Array).size() >= 6, "al menos 6 públicos")
	var combinaciones := 0
	var maximo := 0.0
	for a in s["aperturas"]:
		for b in s["mensajes"]:
			for cc in s["cierres"]:
				for p in s["publicos"]:
					var f := c.multiplicador_spot(String(a["id"]), String(b["id"]), String(cc["id"]), String(p["id"]))
					combinaciones += 1 if f > 0.0 else 0
					maximo = maxf(maximo, f)
	_check(combinaciones == (s["aperturas"] as Array).size() * (s["mensajes"] as Array).size() * (s["cierres"] as Array).size() * (s["publicos"] as Array).size(), "todas las combinaciones son válidas (%d)" % combinaciones)
	_check(maximo <= float(s["mult_max"]) + 0.0001, "el rendimiento tiene tope (%s)" % maximo)
	# 1) «Todo el país» es el spot de siempre; el público cambia el rendimiento según el tono.
	_check(is_equal_approx(c.multiplicador_spot("calle", "contraste", "ataque", ""), c.coherencia("calle", "contraste", "ataque") * c.factor_momento("contraste")), "sin público rinde como antes")
	_check(c.factor_publico("calle", "contraste", "ataque", "jovenes") > c.factor_publico("calle", "contraste", "ataque", "mayores"), "el cambio rinde más con jóvenes que con mayores")
	_check(c.factor_publico("familia", "historia", "lema", "mayores") > c.factor_publico("familia", "historia", "lema", "jovenes"), "la cercanía rinde más con mayores que con jóvenes")
	_check(c.factor_publico("familia", "historia", "lema", "no_existe") == 0.0 and String(c.verificar_spot("familia", "historia", "lema", "no_existe").get("razon", "")) == "camp_opcion_invalida", "un público inexistente se rechaza")
	# 2) La semana pesa: indecisos rinden menos al principio que al final.
	_check(c.fase_semana() == "temprano", "la semana 1 es temprano")
	var ind_temprano := c.factor_publico("equipo", "propuesta", "plan", "indecisos")
	var h0 := m.estado.calcular_huella()
	var nsem := int(datos["leyes"]["hemiciclo"]["semanas_campana"])
	while m.estado.turno_actual < nsem - 1:
		m.terminar_turno()
	_check(c.fase_semana() == "final", "las últimas semanas son el final (%d)" % m.estado.turno_actual)
	var ind_final := c.factor_publico("equipo", "propuesta", "plan", "indecisos")
	_check(ind_final > ind_temprano * 1.5, "indecisos: el final rinde mucho más que el principio (%s vs %s)" % [ind_final, ind_temprano])
	_check(h0 != m.estado.calcular_huella(), "avanzó la campaña")
	# 3) «Tu base» suma cohesión; «Regiones» deja votos en las regiones donde vas peor (no en la Metropolitana).
	var coh := m.estado.ind("cohesion")
	var rb := c.grabar_spot("familia", "historia", "lema", "base")
	_check(bool(rb["ok"]) and (rb["efectos"] as Array).any(func(x: Dictionary) -> bool: return String(x["ind"]) == "cohesion" and float(x["delta"]) >= 2.0) and m.estado.ind("cohesion") > coh, "el spot para tu base ordena el partido")
	m.terminar_turno()
	var reg0: Dictionary = m.mod.campana_dec.regional().duplicate()
	var rr := c.grabar_spot("familia", "regiones", "voces", "regiones")
	_check(bool(rr["ok"]), "segundo spot, para regiones (%s)" % str(rr.get("razon", "")))
	var reg1: Dictionary = m.mod.campana_dec.regional()
	var subieron: Array = reg1.keys().filter(func(k: Variant) -> bool: return float(reg1[k]) > float(reg0.get(k, 0.0)))
	_check(subieron.size() == 3 and not subieron.has("metropolitana"), "el spot para regiones deja votos en 3 regiones fuera de Santiago (%s)" % str(subieron))
	# 4) El guardado registra el público y el replay da lo mismo.
	var g: Dictionary = JSON.parse_string(JSON.stringify(m.estado.exportar_guardado(Datos.huella(datos))))
	var spots := (g["entradas"] as Array).filter(func(x: Dictionary) -> bool: return String(x["tipo"]) == "camp" and String(x["accion"]).begins_with("spot"))
	_check(spots.size() == 2 and String(spots[0]["accion"]) == "spot:base" and String(spots[1]["accion"]) == "spot:regiones", "las entradas guardan el público")
	var re := Partida.reproducir(datos, g)
	_check(re != null and re.estado.calcular_huella() == m.estado.calcular_huella(), "el replay de spots con público da el mismo estado")
	if re != null:
		re.cerrar()
	m.cerrar()
	# 5) Panel: el armador ofrece los públicos, con 44 px o más y nombre accesible.
	var m2 := _nueva(datos, 312)
	var panel := PanelCampana.crear(m2, datos["regiones"], func(_t: String) -> void: pass)
	root.add_child(panel)
	var pubs := panel.find_children("", "Button", true, false).filter(func(b: Node) -> bool: return String(b.get_meta("parte", "")).begins_with("p:"))
	_check(pubs.size() == (s["publicos"] as Array).size(), "el panel ofrece %d públicos (%d)" % [(s["publicos"] as Array).size(), pubs.size()])
	for b in pubs:
		_check((b as Button).custom_minimum_size.y >= 44.0 and (b as Button).accessibility_name != "", "botón de público de 44 px con nombre accesible")
	panel.queue_free()
	m2.cerrar()
	print("SPOT PUBLICO: %s" % ("OK" if _fallos == 0 else "%d fallos" % _fallos))
	quit(1 if _fallos > 0 else 0)
