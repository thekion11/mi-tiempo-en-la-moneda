extends SceneTree
## Motor de las líneas propias (dueño, 28-dic-2026: que «se aplique bien segun la linea y segun las lineas existentees»): curvas según el tipo, cuestas,
## cruces sin combinar, por qué baja la nota, consejos que la suben y decisiones que se pagan después. Y que todo eso se reproduzca del guardado.

const Cap := preload("res://tests/captura_lineas_libres.gd")
const CASOS := [
	["metro", [[.30, .36], [.345, .375], [.39, .39], [.43, .405], [.47, .41], [.51, .415]]],
	["viaducto", [[.60, .93], [.60, .88], [.60, .83], [.60, .78], [.60, .73], [.60, .68]]],
	["tranvia", [[.60, .30], [.63, .28], [.62, .25], [.66, .24], [.64, .215], [.69, .21]]],
	["tren", [[.44, .99], [.44, .90], [.44, .80], [.44, .70], [.44, .60], [.4314, .3784]]],
	["buses", [[.12, .62], [.15, .60], [.18, .585], [.21, .57], [.24, .56], [.27, .55], [.30, .54]]],
	["metro", [[.25, .25], [.30, .30], [.35, .35], [.40, .40], [.45, .45], [.50, .50], [.55, .55], [.60, .60]]],
	["metro", [[.30, .60], [.35, .55], [.33, .50], [.40, .52], [.38, .46], [.45, .48]]],
]
var _fallos := 0
var _datos: Dictionary
var _partido: Dictionary


func _check(c: bool, m: String) -> void:
	if not c:
		_fallos += 1
		print("FALLO MOTOR LINEAS: ", m)


func _init() -> void:
	_datos = Datos.cargar_todo()
	var resp: Array[Dictionary] = []
	for p in _datos["ideologia"]["preguntas"]:
		resp.append(p["opciones"][1])
	_partido = GeneradorPartido.construir_partido("P", "P", "metropolitana", resp, _datos["ideologia"])
	_curvas()
	_conexiones()
	_nota_y_consejos()
	_decisiones()
	_despues()
	_reproduce()
	_crecimiento()
	if _fallos == 0:
		print("MOTOR LINEAS OK")
	quit(0 if _fallos == 0 else 1)


func _motor() -> MotorTurno:
	var m := Partida.crear(_datos, 7, _partido)
	m.estado.etapa = "gobierno"
	_llenar(m)
	return m


func _llenar(m: MotorTurno) -> void:
	m.estado.pa_actual = 10
	m.estado.indicadores["fiscal"] = 95.0
	m.estado.indicadores["capital"] = 90.0


static func _plan(caso: Array) -> Dictionary:
	return {"modo": caso[0], "est": Cap.puntos(caso[1])}


func _curvas() -> void:
	## El recorrido pasa por cada estación, no tiene quiebres bruscos y cada tipo dobla distinto.
	var m := _motor()  # el módulo solo tiene una referencia débil: hay que sostener el motor
	var l := m.mod.lineas
	var mapa := l.mapa()
	for caso in CASOS:
		var a := l.estudiar(_plan(caso))
		var pts: PackedVector2Array = a["pts"]
		for q in a["est"]:
			var cerca := INF
			for i in range(pts.size() - 1):
				cerca = minf(cerca, Geometry2D.get_closest_point_to_segment(q * mapa.esc, pts[i] * mapa.esc, pts[i + 1] * mapa.esc).distance_to(q * mapa.esc))
			_check(cerca < 1.0, "%s: el recorrido pasa por sus estaciones (a %.0f m)" % [caso[0], cerca])
		var peor := 0.0
		for i in range(1, pts.size() - 1):
			peor = maxf(peor, absf(((pts[i] - pts[i - 1]) * mapa.esc).angle_to((pts[i + 1] - pts[i]) * mapa.esc)))
		_check(rad_to_deg(peor) < 75.0, "%s: sin quiebres bruscos (%.0f°)" % [caso[0], rad_to_deg(peor)])
		var kms := 0.0
		for k in a["km_tramos"]:
			kms += k
		_check(absf(kms - float(a["km"])) < 0.02, "%s: los tramos suman el largo" % caso[0])
		_check(float(a["minutos"]) > 0.0 and float(a["kmh"]) > 8.0 and float(a["kmh"]) < 100.0, "%s: velocidad creíble (%.0f km/h)" % [caso[0], a["kmh"]])
	var zigzag := {"est": Cap.puntos(CASOS[6][1])}
	var tranvia := l.estudiar(zigzag.merged({"modo": "tranvia"}))
	var tren := l.estudiar(zigzag.merged({"modo": "tren"}))
	_check((tren["cerradas"] as Array).size() > (tranvia["cerradas"] as Array).size(), "el mismo zigzag tiene más curvas muy cerradas para un tren que para un tranvía")
	_check(float(tren["cap_hora"]) != float(tranvia["cap_hora"]), "cada tipo tiene su cupo")


func _conexiones() -> void:
	## Cruzar una línea sin parar en ella se avisa con la estación donde convendría, y ponerla combina.
	var m := _motor()  # el módulo solo tiene una referencia débil: hay que sostener el motor
	var l := m.mod.lineas
	var plan := _plan(CASOS[5])
	var a := l.estudiar(plan)
	_check((a["pierde"] as Array).size() >= 3, "cruzar varias líneas, pasar junto a San Alberto Hurtado sin combinar se avisa")
	for p in a["pierde"]:
		_check(float(p["m"]) <= float(l.cfg()["reglas"]["lejos_combinacion_m"]) and not (a["lineas"] as Array).has((p["l"] as Array)[0]), "lo que se pierde está cerca y aún no combina")
	var v := l.verificar(plan)
	var mj := MejorasLinea.new(l, plan, v)
	while mj.seguir():
		pass
	var une := mj.mejores().filter(func(c: Dictionary) -> bool: return String(c["clave"]) == "combinar")
	_check(une.size() == 1, "se propone combinar")
	if une.size() == 1:
		var b := l.estudiar(une[0]["plan"])
		_check((b["lineas"] as Array).size() > (a["lineas"] as Array).size() and float(b["cruda"]) > float(a["cruda"]), "y al hacerlo combina con más líneas y sube la nota")


func _nota_y_consejos() -> void:
	var m := _motor()
	var l := m.mod.lineas
	for caso in CASOS:
		var plan := _plan(caso)
		var v := l.verificar(plan)
		var a: Dictionary = v["estudio"]
		var baja := 0.0
		for x in a["partes"]:
			_check(float(x["baja"]) > 0.0, "%s: solo se listan las partes que restan" % caso[0])
			baja += float(x["baja"])
		_check(float(a["cruda"]) <= 7.0 and absf(7.0 - baja - float(a["cruda"])) < 0.02, "%s: 7 menos lo que resta cada parte es la nota (%.2f, %.2f)" % [caso[0], 7.0 - baja, a["cruda"]])
		var antes := m.estado.calcular_huella()
		var mj := MejorasLinea.new(l, plan, v)
		while mj.seguir():
			pass
		_check(m.estado.calcular_huella() == antes, "buscar consejos no toca la partida")
		var mejores := mj.mejores()
		_check(mejores.size() <= int(l.cfg()["mejoras"]["muestra"]), "a lo más tres consejos")
		for c in mejores:
			var b := l.verificar(c["plan"])
			_check(is_equal_approx(float(b["estudio"]["cruda"]), float(c["cruda"])), "%s: «%s» da lo que promete" % [caso[0], c["clave"]])
			_check(bool(c["abre"]) or float(c["cruda"]) > float(a["cruda"]), "%s: «%s» sube la nota" % [caso[0], c["clave"]])


func _decisiones() -> void:
	## Cada opción cambia algo, la primera nada, y ninguna es mejor en todo.
	var m := _motor()  # el módulo solo tiene una referencia débil: hay que sostener el motor
	var l := m.mod.lineas
	for d in DecisionesLinea.lista(l):
		for modo in d.get("modos", l.cfg()["modos"].keys()):
			var plan := {"modo": modo, "est": Cap.puntos(Cap.SEXTA)}
			var base := l.estudiar(plan)
			for k in range((d["opciones"] as Array).size()):
				var o: Dictionary = d["opciones"][k]
				if not DecisionesLinea._sirve(o, modo) or bool(o.get("agrega", false)):
					continue
				var a := l.estudiar(plan.merged({"dec": {d["id"]: o["id"]}}))
				if k == 0:
					_check(JSON.stringify(a) == JSON.stringify(base), "%s: «%s» es la de siempre y no cambia nada" % [modo, o["id"]])
					continue
				var gana := float(a["costo"]) < float(base["costo"]) - 0.01 or float(a["plazo"]) < float(base["plazo"]) - 0.001 or float(a["viajes"]) > float(base["viajes"]) + 1.0 or float(a["fiscal"]) < float(base["fiscal"]) - 0.001 or int(a["expropiaciones"]) < int(base["expropiaciones"]) or float(a["cap_hora"]) > float(base["cap_hora"])
				var pierde := float(a["costo"]) > float(base["costo"]) + 0.01 or float(a["plazo"]) > float(base["plazo"]) + 0.001 or float(a["viajes"]) < float(base["viajes"]) - 1.0 or float(a["capital"]) > float(base["capital"]) or float(a["riesgo"]) > float(base["riesgo"]) or float(a["cap_hora"]) < float(base["cap_hora"]) or not (o.get("luego", {}) as Dictionary).is_empty()
				_check((gana or String(o["id"]) == "promesa") and pierde, "%s: «%s › %s» tiene algo a favor y algo en contra (%s, %s)" % [modo, d["id"], o["id"], gana, pierde])
	_check(DecisionesLinea.limpias(l, {"trenes": "autonomos", "pago": "caja", "nada": "x", "combina": 7}, "buses").is_empty(), "lo que no sirve, no cambia nada o no existe, no se guarda")
	var a := l.estudiar(_plan(CASOS[0]))
	var tocan := DecisionesLinea.que_tocan(l, a, 0)
	_check(tocan.size() >= 1 and tocan.size() <= int(l.cfg()["decisiones"]["maximo"]), "salen entre una y tres decisiones (%d)" % tocan.size())
	var con_ids := func(n: int) -> Array: return DecisionesLinea.que_tocan(l, a, n).map(func(d: Dictionary) -> String: return d["id"])
	_check(con_ids.call(0) != con_ids.call(1), "vehículos y andenes se turnan de una línea a otra")


func _despues() -> void:
	## Lo que se paga después: cuotas de la concesión y la palabra dada a una alcaldía.
	var m := _motor()
	var l := m.mod.lineas
	var plan := {"modo": "metro", "est": Cap.puntos(Cap.SEXTA), "dec": {"pago": "concesion"}}
	var a := l.estudiar(plan)
	var caja := float(m.estado.indicadores["fiscal"])
	_check(bool(l.aprobar(plan)["ok"]), "se aprueba con concesión")
	_check(absf(caja - float(m.estado.indicadores["fiscal"]) - float(a["fiscal"])) < 0.01, "hoy se paga solo la mitad")
	var id := String(m.estado.lineas_jugador[0]["id"])
	var cuota: Dictionary = DecisionesLinea.pendientes(m, id)[0]
	var cobros := 0
	var ciclo := m.estado.ciclo
	for s in range(1, 240):
		m.estado.turno_actual += 1
		if s == 60:  # cambia el gobierno: la deuda sigue
			m.estado.ciclo = ciclo + 1
			m.estado.turno_actual = 1
		var hoy := float(m.estado.indicadores["fiscal"])
		DecisionesLinea.semana(m)
		if float(m.estado.indicadores["fiscal"]) < hoy - 0.0001:
			cobros += 1
	_check(cobros == int(cuota["quedan"]) and DecisionesLinea.pendientes(m, id).is_empty() and not m.estado.extra.has("lineas_luego"), "se cobran las doce cuotas, también tras cambiar el gobierno, y nada más (%d)" % cobros)
	# la promesa
	for cumple in [true, false]:
		m = _motor()
		l = m.mod.lineas
		m.estado.extra["lineas_luego"] = [{"clave": "promesa", "linea": "P1", "comuna": l.mapa().comuna_en(Cap.puntos(CASOS[4][1])[2]), "sem": m.estado.turno_actual + 5, "aprobacion": -2.5, "ciclo": m.estado.ciclo}]
		if cumple:
			_check(bool(l.aprobar(_plan(CASOS[4]))["ok"]), "se aprueba la línea prometida")
			_check(not m.estado.extra.has("lineas_luego"), "parar en la comuna cumple la promesa")
		var antes := float(m.estado.aprobacion_regional["metropolitana"])
		for _s in range(12):
			m.estado.turno_actual += 1
			DecisionesLinea.semana(m)
		var queda := float(m.estado.aprobacion_regional["metropolitana"])
		_check((queda < antes) != cumple, "la promesa rota se cobra y la cumplida no (%.2f → %.2f)" % [antes, queda])


func _reproduce() -> void:
	## Una partida real con decisiones y consejos jugados se rehace idéntica desde el guardado.
	var m: MotorTurno = null
	var rng := RandomNumberGenerator.new()
	for s in range(3, 15):
		m = Partida.crear(_datos, s, _partido)
		rng.seed = s
		Bots.jugar_previa(m)
		for _i in range(int(_datos["leyes"]["hemiciclo"]["semanas_campana"])):
			Bots.jugar_turno(m, "codicioso", rng)
			m.terminar_turno()
		if Bots.elegir(m, _datos, "codicioso", rng):
			break
	var l := m.mod.lineas
	var usadas := {}
	for n in range(90):
		var caso: Array = CASOS[n % CASOS.size()]
		var plan := _plan(caso)
		var v := l.verificar(plan)
		if v.has("estudio"):
			var mj := MejorasLinea.new(l, plan, v)  # estudiar de más no puede cambiar lo que se guarda
			while mj.seguir():
				pass
			var dec := {}
			for d in DecisionesLinea.que_tocan(l, v["estudio"], m.estado.lineas_jugador.size()):
				var o: Dictionary = d["opciones"][1 + n % ((d["opciones"] as Array).size() - 1)]
				if not bool(o.get("agrega", false)):
					dec[d["id"]] = o["id"]
			if bool(l.aprobar(plan.merged({"dec": dec, "ritmo": "rapido" if n % 2 == 1 else "normal"}))["ok"]):
				for k in dec:
					usadas[k + ":" + dec[k]] = true
		Bots.jugar_turno(m, "codicioso", rng)
		m.terminar_turno()
		if m.estado.etapa != "gobierno" or m.estado.eleccion_pendiente(int(_datos["leyes"]["hemiciclo"]["semanas_campana"])):
			break
	_check(m.estado.lineas_jugador.size() >= 3 and usadas.size() >= 4, "se construyó con varias decisiones: %d líneas, %s" % [m.estado.lineas_jugador.size(), usadas.keys()])
	var g: Dictionary = JSON.parse_string(JSON.stringify(m.estado.exportar_guardado(Datos.huella(_datos))))
	var rep := Partida.reproducir(_datos, g)
	_check(rep != null and rep.estado.calcular_huella() == m.estado.calcular_huella(), "el guardado con decisiones se reproduce idéntico")
	_check(rep != null and JSON.stringify(rep.estado.lineas_jugador) == JSON.stringify(m.estado.lineas_jugador) and JSON.stringify(rep.estado.extra.get("lineas_luego", [])) == JSON.stringify(m.estado.extra.get("lineas_luego", [])), "con sus líneas y lo que se debe")


func _crecimiento() -> void:
	## «Tus líneas» cuenta igual las trazadas a mano y las del Comité (repaso conjunto, 29-dic-2026): cada una con su aprobación, y una ampliación no
	## devuelve a obras a la que ya funciona.
	var m := _motor()
	Cap.con_cinco(m)
	_llenar(m)
	m.estado.propuestas_abiertas.append("prop_buses_maipu")
	var r := m.aprobar_propuesta("prop_buses_maipu", "C")
	_check(bool(r["ok"]) and String(m.estado.lineas_jugador[-1]["id"]) == "P6", "la del Comité es la sexta: %s" % str(r))
	var marcas := RedCrecimiento.hitos(m).filter(func(h: Dictionary) -> bool: return h["tipo"] == "aprobada")
	_check(marcas.map(func(h: Dictionary) -> String: return String(h["id"])) == ["P1", "P2", "P3", "P4", "P5", "P6"], "cada línea con su aprobación: %s" % [marcas.map(func(h: Dictionary) -> String: return String(h["id"]))])
	_check(RedCrecimiento.lineas(m, RedCrecimiento.hoy(m), RedCrecimiento.hitos(m)).size() == 6, "las seis salen en el mapa para compartir")
	m.estado.obras_en_curso.append({"id": "obra_x", "linea": "P1", "ampliacion": true, "tramo": 1})
	m.estado.registrar_accion("obra_tramo", {"obra": "obra_x"})
	_check(RedCrecimiento.hitos(m).all(func(h: Dictionary) -> bool: return h["tipo"] != "tramo") and RedCrecimiento.con_tramo(m).is_empty(), "el tramo de una ampliación no es de la línea")
	m.estado.obras_en_curso.pop_back()
	_ampliada(m, "P2")
	m.estado.lineas_jugador[-1]["estado"] = "operativa"
	_ampliada(m, "P6")  # una del Comité, que no trae sus kilómetros


func _ampliada(m: MotorTurno, id: String) -> void:
	## Cada día muestra la línea como estaba ese día: sin las estaciones que se le sumaron después.
	var ln: Dictionary = m.mod.lineas.linea(id)
	m.estado.obras_terminadas.append({"id": "obra_" + id, "linea": id})
	m.estado.registrar_accion("obra_terminada", {"obra": "obra_" + id}, true)
	var antes := (ln["estaciones"] as Array).duplicate()
	var km := RedCrecimiento.km(ln)
	var cabo := Vector2(antes[0][0], antes[0][1])
	_llenar(m)
	var r := m.mod.lineas.aprobar({"modo": "", "linea": id, "desde": "ini", "est": PackedVector2Array([cabo + Vector2(-0.03, 0.035), cabo + Vector2(-0.06, 0.05)])})
	_check(bool(r["ok"]), "se amplía por el inicio: %s" % r.get("razon"))
	if not bool(r["ok"]):
		return
	_check(PantallaRed.por_abrir(RedCrecimiento.lineas(m, RedCrecimiento.hoy(m), RedCrecimiento.hitos(m))) != "", "la ampliación en obras cuenta como lo que falta abrir")
	var o: Dictionary = m.estado.obras_en_curso.pop_back()
	var ayer := RedCrecimiento.hoy(m)
	m.estado.turno_actual += 3
	m.estado.obras_terminadas.append(o)
	LineasLibres.unir_ampliacion(m.estado, o)
	m.estado.registrar_accion("obra_terminada", {"obra": o["id"]}, true)
	var hs := RedCrecimiento.hitos(m)
	_check(hs[-1]["tipo"] == "ampliada" and int(hs[-1]["suma"]) == 2 and RedCrecimiento.texto(hs[-1]).contains("2"), "la ampliación es un hito: %s" % hs[-1])
	for par in [[ayer, antes.size()], [RedCrecimiento.hoy(m), antes.size() + 2]]:
		var esa: Dictionary = RedCrecimiento.lineas(m, par[0], hs)[int(id.trim_prefix("P")) - 1]
		_check((esa["estaciones"] as Array).size() == par[1] and (esa["nombres_estaciones"] as Array).size() == par[1], "el día %d tiene %d estaciones" % par)
		_check(String(esa["estado"]) == String(ln["estado"]), "y sigue funcionando")
	var era: Dictionary = RedCrecimiento.lineas(m, ayer, hs)[int(id.trim_prefix("P")) - 1]
	_check(era["estaciones"] == antes and is_equal_approx(RedCrecimiento.km(era), km), "y son las de entonces")
	_check(m.mod.lineas.mapa().metros(AnalisisLinea.puntos_de(era["trazado"])[0], cabo) < 60.0, "el recorrido también parte donde partía")
