extends SceneTree
## Regiones con voz propia (dueño, 14-dic-2026): gobernadores y alcaldes que piden obras, protestan o te apoyan según cómo los trates
## (sim/voz_regional.gd y sim/voz_regional_eventos.gd, data/regiones_voz.json, data/leyes.json › regiones_voz).
## Revisa: datos completos (16 gobernadores en ejercicio, alcaldes con los nombres de AlcaldiasTexto); la relación responde al trato (obras,
## gira, perfil productivo, abandono); las protestas y crisis solo salen con relación y aprobación bajas; un pedido aprobado abre la obra y
## postergarlo enfría la relación; la cooperación acelera las obras de la región; topes contra la avalancha en un mandato entero; el replay
## da la misma huella; la vista de la ficha y su interfaz.

var _fallos := 0
var datos: Dictionary
var partido: Dictionary


func _check(c: bool, msg: String) -> void:
	if not c:
		_fallos += 1
		print("FALLO REGIONES VOZ: ", msg)


func _init() -> void:
	datos = Datos.cargar_todo()
	var resp: Array[Dictionary] = []
	for p in datos["ideologia"]["preguntas"]:
		resp.append(p["opciones"][1])
	partido = GeneradorPartido.construir_partido("Voz", "VOZ", "metropolitana", resp, datos["ideologia"])
	_datos()
	_trato()
	_protestas()
	_pedido()
	_cooperacion()
	_mandato_y_replay()
	_vista()
	_relevo()
	print("test_regiones_voz: %s" % ("OK" if _fallos == 0 else "%d fallos" % _fallos))
	quit(1 if _fallos > 0 else 0)


func _gobierno(semilla: int) -> MotorTurno:
	## Partida que llega al gobierno con el bot codicioso (la semilla 100 gana); null si no llega.
	var m := Partida.crear(datos, semilla, partido)
	var rng := RandomNumberGenerator.new()
	rng.seed = semilla
	while m.estado.etapa in ["previa", "campana"] and not m.estado.eleccion_pendiente(int(datos["leyes"]["hemiciclo"]["semanas_campana"])):
		Bots.jugar_turno(m, "codicioso", rng)
		m.terminar_turno()
	if not Bots.elegir(m, datos, "codicioso", rng):
		return null
	return m


func _semana(m: MotorTurno) -> void:
	## Cierra la semana sin jugar (y sin dejar caer el gobierno por la racha de aprobación baja: aquí no se juega carta alguna).
	m.estado.semanas_en_crisis = 0
	m.terminar_turno()


func _solo_voz(m: MotorTurno) -> MotorTurno:
	## El cupo compartido de la semana (sim/ritmo_eventos.gd) entero para las voces: estas pruebas miran la voz, no el ritmo.
	if m == null:
		return null
	var c: Dictionary = m.catalogo_leyes["director_eventos"]["cupo_compartido"]
	c["cuotas"] = {"agenda": 0.0, "voz": 1.0, "azar": 0.0}
	c["fichas_semana"] = float(c["fichas_tope"])
	c["prob_semana"] = 1.0
	m.eventos.ritmo.releer_configuracion()  # la ruta nativa (C++) compiló la configuración al empezar: que lea la nueva
	return m


func _st(m: MotorTurno) -> Dictionary:
	return m.estado.extra.get("voz_regional", {})


func _datos() -> void:
	var v: Dictionary = datos["regiones_voz"]
	var regiones := {}
	for g in v["gobernadores"]:
		regiones[String(g["region"])] = int(regiones.get(String(g["region"]), 0)) + 1
	_check(regiones.size() == 16, "las 16 regiones tienen gobernador (%d)" % regiones.size())
	for r in datos["regiones"]:
		_check(int(regiones.get(String(r["id"]), 0)) == 2, "%s tiene titular y relevo" % r["id"])
		var nombres := PackedStringArray()
		for a in v["alcaldes"]:
			if String(a["region"]) == String(r["id"]):
				var n := String(a.get("nombre", ""))
				if bool(a.get("elenco", false)):
					for p in datos["elenco_ampliado"]["personajes"]:
						if String(p["id"]) == String(a["id"]):
							n = " ".join(String(p["nombre"]).split(" ").slice(0, -1))
				nombres.append("%s, %s" % [a["comuna"], n])
		_check(AlcaldiasTexto.alcaldes(String(r["id"])) == "Alcaldes: " + " · ".join(nombres), "alcaldes de %s iguales en la ficha y en los datos (%s / %s)" % [r["id"], AlcaldiasTexto.alcaldes(String(r["id"])), nombres])
	var m := Partida.crear(datos, 5, partido)
	_check(m.mod.voz.activo(), "el módulo está activo con datos y sección en leyes.json")
	_check(m.mod.voz.st().is_empty(), "antes del gobierno no hay estado de voces")
	m.mod.voz.amanecer()
	_check(m.mod.voz.st().is_empty(), "en campaña el amanecer no hace nada")


func _trato() -> void:
	## Dos partidas iguales al empezar el gobierno: en una, obra y gira en el Maule y el royalty minero; en la otra, nada.
	var a := _gobierno(100)
	var b := _gobierno(100)
	if a == null or b == null:
		_check(false, "la semilla 100 llega al gobierno")
		return
	var v := a.mod.voz
	var i_maule := v.ids.find("maule")
	var i_anto := v.ids.find("antofagasta")
	var ini_maule := float(_st(a)["g"][i_maule])
	a.obras.iniciar(a.estado, "Obra de prueba", 70, "maule", "", [])
	a.estado.registrar_accion("carta", {"id": "pol_gira_presidencial", "costo": 1, "ministro": "", "region": "maule", "delegada": false}, true)
	a.estado.registrar_accion("carta", {"id": "cur_hacienda_royalty_escalonado", "costo": 1, "ministro": "", "region": "", "delegada": false}, true)
	for _k in range(8):
		_semana(a)
		_semana(b)
	var ra := float(_st(a)["g"][i_maule])
	var rb := float(_st(b)["g"][i_maule])
	_check(ra > rb + 5.0, "obra y gira suben la relación del gobernador del Maule (%.1f frente a %.1f)" % [ra, rb])
	_check(float(_st(a)["a"][a.mod.voz.na * i_maule]) > float(_st(b)["a"][b.mod.voz.na * i_maule]), "y también la de sus alcaldes")
	_check(float(_st(a)["g"][i_anto]) < float(_st(b)["g"][i_anto]) - 2.0, "el royalty minero baja la relación en Antofagasta (%.1f frente a %.1f)" % [float(_st(a)["g"][i_anto]), float(_st(b)["g"][i_anto])])
	# §R8: se compara la región contra su propio país (la aprobación nacional también la mueven otros sistemas semana a semana)
	_check(a.estado.aprobacion_regional["maule"] - a.estado.ind("aprobacion") > b.estado.aprobacion_regional["maule"] - b.estado.ind("aprobacion"), "mejor relación, más aprobación en la región")
	_check(ini_maule > 0.0, "la relación parte de la afinidad")
	# abandono: sin ninguna atención en 40 semanas, la relación media cae
	var m0 := 0.0
	for x in _st(b)["g"]:
		m0 += float(x)
	for _k in range(40):
		_semana(b)
	var m1 := 0.0
	for x in _st(b)["g"]:
		m1 += float(x)
	_check(m1 < m0 - 16.0, "el abandono enfría a los gobernadores (media %.1f → %.1f)" % [m0 / 16.0, m1 / 16.0])


func _eventos_de(m: MotorTurno, semanas: int, decidir := -1) -> Array:
	var res: Array = []
	for _k in range(semanas):
		for ev in m.ultimos_eventos:
			if String(ev["id"]).begins_with("vrg_"):
				res.append(ev)
				if decidir >= 0 and ev.has("opciones"):
					m.eventos.decidir(String(ev["id"]), decidir)
		_semana(m)
	return res


func _protestas() -> void:
	var m := _solo_voz(_gobierno(100))
	if m == null:
		return
	var s := _st(m)
	for k in range((s["g"] as Array).size()):
		s["g"][k] = 85.0
	for k in range((s["a"] as Array).size()):
		s["a"][k] = 85.0
	var evs := _eventos_de(m, 40, 0)
	var malos := evs.filter(func(e: Dictionary) -> bool: return String(e["voz"]) in ["protesta", "crisis"])
	_check(malos.is_empty(), "con buena relación no hay protestas ni crisis (%d)" % malos.size())
	# el Maule molesto y con la aprobación por el suelo
	var m2 := _solo_voz(_gobierno(100))
	var s2 := _st(m2)
	var i := m2.mod.voz.ids.find("maule")
	for k in range((s2["g"] as Array).size()):
		s2["g"][k] = 60.0
	for k in range((s2["a"] as Array).size()):
		s2["a"][k] = 60.0
	var forzar := func() -> void:
		s2["g"][i] = 5.0
		m2.regiones.aplicar_delta(m2.estado, -60.0, "maule", 0.0)
	var protesta: Dictionary = {}
	for _k in range(30):
		forzar.call()
		for ev in m2.ultimos_eventos:
			if String(ev["id"]).begins_with("vrg_") and String(ev["voz"]) in ["protesta", "crisis"]:
				protesta = ev
		if not protesta.is_empty():
			break
		_semana(m2)
	_check(not protesta.is_empty(), "con relación y aprobación bajas en el Maule sale una protesta (aprobación %.1f)" % m2.regiones.aprobacion_de(m2.estado, "maule"))
	if not protesta.is_empty():
		_check(String(protesta["region"]) == "maule", "la protesta es del Maule (%s)" % protesta["region"])
		_check(not (protesta["personaje"] as Dictionary).is_empty() and String(protesta["linea"]) != "", "la protesta trae la cara y una línea de quien la encabeza")
		_check((protesta["opciones"] as Array).size() == 3, "tres respuestas posibles")
		_check(not String(protesta["titulo"]).contains(" de el ") and not String(protesta["linea"]).contains(" de el "), "«del», no «de el» (%s)" % protesta["titulo"])
		var antes := float(s2["g"][i])
		var r := m2.eventos.decidir(String(protesta["id"]), 0)
		_check(bool(r.get("ok", false)), "se responde la protesta (%s)" % r)
		_check(float(s2["g"][i]) > antes, "negociar sube la relación")
		var re := m2.mod.voz.reaccion(String(protesta["id"]), 0)
		_check(String(re.get("texto", "")) != "" and String(re.get("gesto", "")) == "asentir", "la autoridad reacciona a tu respuesta (%s)" % re)
		_check(not bool(m2.eventos.decidir(String(protesta["id"]), 0).get("ok", true)), "no se responde dos veces")


func _pedido() -> void:
	var m := _solo_voz(_gobierno(100))
	if m == null:
		return
	var s := _st(m)
	var v := m.mod.voz
	for k in range((s["ped"] as Array).size()):
		s["ped"][k] = 100000  # nadie pide salvo la región forzada
		s["g"][k] = 75.0  # sobre el tope de toda crisis regional (las historias propias, 29-dic-2026, llegan a 58): aquí se mira solo el pedido
	var i := v.ids.find("biobio")
	s["ped"][i] = 0
	s["oi"][i] = 0  # turno del gobernador
	var ped: Dictionary = {}
	for _k in range(12):
		for ev in m.ultimos_eventos:
			if String(ev["id"]).begins_with("vrg_pedido"):
				ped = ev
		if not ped.is_empty():
			break
		_semana(m)
	_check(not ped.is_empty(), "el gobernador del Biobío pide una obra")
	if ped.is_empty():
		return
	_check(String(ped["region"]) == "biobio" and String(ped["personaje"]["id"]) == String(v.gobernador(i)["id"]), "la pide el gobernador de la región")
	var n0 := m.estado.obras_en_curso.size()
	var r0 := float(s["g"][i])
	var r := m.eventos.decidir(String(ped["id"]), 0)
	_check(bool(r.get("ok", false)) and String(r.get("obra", "")) != "", "aprobarla abre la obra (%s)" % r)
	_check(m.estado.obras_en_curso.size() == n0 + 1, "hay una obra más en curso")
	var o: Dictionary = m.estado.obras_en_curso[m.estado.obras_en_curso.size() - 1]
	_check(String(o["region"]) == "biobio" and String(o.get("voz", "")) == String(ped["personaje"]["id"]), "la obra es del Biobío y recuerda quién la pidió")
	_check(float(s["g"][i]) > r0, "aprobarla sube la relación")
	_check(int(s["ped"][i]) > m.eventos.semana_abs(), "el próximo pedido queda para más adelante")
	# postergar: el turno siguiente pide un alcalde y la relación baja
	s["ped"][i] = 0
	var ped2: Dictionary = {}
	for _k in range(20):
		_semana(m)
		for ev in m.ultimos_eventos:
			if String(ev["id"]).begins_with("vrg_pedido"):
				ped2 = ev
		if not ped2.is_empty():
			break
	_check(not ped2.is_empty() and String(ped2["personaje"]["id"]) == String(v.alc[i][0]["id"]), "después pide un alcalde de la región")
	if not ped2.is_empty():
		var j := v.na * i
		var ra := float(s["a"][j])
		var n1 := m.estado.obras_en_curso.size()
		m.eventos.decidir(String(ped2["id"]), 2)
		_check(float(s["a"][j]) < ra and m.estado.obras_en_curso.size() == n1, "postergar el pedido enfría al alcalde y no abre obra")


func _cooperacion() -> void:
	var m := _gobierno(100)
	if m == null:
		return
	m.estado.indicadores["riesgo_ejecucion"] = 0.0
	m.estado.obras_en_curso.clear()
	m.obras.iniciar(m.estado, "A", 700, "maule", "", [])
	m.obras.iniciar(m.estado, "B", 700, "nuble", "", [])
	_st(m)["coop"] = {"maule": 0.15, "nuble": -0.15}
	m.obras.avanzar(m.estado, 70, func(_e: Dictionary, _x: float, _r: String) -> void: pass, func(_c: String) -> void: pass)
	var da := int(m.estado.obras_en_curso[0]["dias_avanzados"])
	var db := int(m.estado.obras_en_curso[1]["dias_avanzados"])
	_check(da > db, "la cooperación del gobernador acelera las obras de su región (%d frente a %d días)" % [da, db])


func _mandato_y_replay() -> void:
	## Un mandato entero con el bot: topes de frecuencia, ninguna decisión de voz en una semana con otra decisión y replay idéntico.
	var c: Dictionary = datos["leyes"]["regiones_voz"]["eventos"]
	var total := 0
	for sem in [100, 101, 104]:
		var m := _gobierno(sem)
		if m == null:
			continue
		var rng := RandomNumberGenerator.new()
		rng.seed = sem
		var semanas: Array = []
		var por_aut := {}
		var t := 0
		while m.estado.etapa == "gobierno" and t < 208:
			var otra := false
			for ev in m.ultimos_eventos:
				if not String(ev["id"]).begins_with("vrg_") and (ev.get("opciones", null) != null or ev.get("votacion", null) != null):
					otra = true
			for ev in m.ultimos_eventos:
				if String(ev["id"]).begins_with("vrg_"):
					var w := m.eventos.semana_abs()
					semanas.append(w)
					var aut := String(ev["personaje"]["id"])
					if por_aut.has(aut) and String(ev["voz"]) != "apoyo":
						_check(w - int(por_aut[aut]) >= int(c["enfriamiento_autoridad"]), "enfriamiento por autoridad (%s)" % aut)
					por_aut[aut] = w
					if ev.has("opciones"):
						_check(not otra, "una decisión de voz no comparte la semana con otra decisión (%s)" % ev["id"])
						m.eventos.decidir(String(ev["id"]), int(rng.randi() % 3))  # respuestas variadas: también abre obras
			Bots.jugar_turno(m, "codicioso", rng)
			m.terminar_turno()
			t += 1
		total += semanas.size()
		for k in range(1, semanas.size()):
			_check(int(semanas[k]) - int(semanas[k - 1]) >= int(c["separacion_min"]), "separación mínima entre eventos de voz (%s)" % str(semanas))
		for k in range(semanas.size()):
			var en := semanas.filter(func(w: int) -> bool: return w >= int(semanas[k]) and w < int(semanas[k]) + int(c["ventana_semanas"])).size()
			_check(en <= int(c["max_por_ventana"]), "tope por ventana (%d en 13 semanas)" % en)
		# Desde la ronda 7 (15-dic-2026) las voces comparten el cupo de la semana también con los vecinos (exterior) y las instituciones:
		# unas 5 a 7 por mandato completo (antes unas 9). Subir su cuota quitaba agendas del elenco sin llegar a 8 (probado el 15-dic).
		# §R7: con el Congreso y la caja que cobran, el bot puede caer antes de terminar; el mínimo se mide sobre las semanas que gobernó (unas 5 a 7 por mandato: ~1 cada 40 semanas).
		_check(semanas.size() >= mini(5, t / 45) and semanas.size() <= 60, "un mandato trae voces regionales sin avalancha (%d en %d semanas)" % [semanas.size(), t])
		var g: Dictionary = JSON.parse_string(JSON.stringify(m.estado.exportar_guardado(Datos.huella(datos))))
		var r := Partida.reproducir(datos, g)
		_check(r != null and r.estado.calcular_huella() == m.estado.calcular_huella(), "el replay da la misma huella (semilla %d)" % sem)
		if r != null:
			_check(JSON.stringify(r.estado.extra.get("voz_regional", {})) == JSON.stringify(m.estado.extra.get("voz_regional", {})), "y el mismo estado de las voces")
	print("  voces regionales en 3 mandatos: %d eventos" % total)


func _vista() -> void:
	var m := _gobierno(100)
	if m == null:
		return
	for _k in range(12):
		_semana(m)
	var vi := m.mod.voz.vista("valparaiso")
	_check(not vi.is_empty() and (vi["alcaldes"] as Array).size() == 3, "la vista trae gobernador y tres alcaldes")
	_check(String(vi["gobernador"]["rol"]).begins_with("Goberna") and String(vi["gobernador"]["pide"]) != "", "el gobernador con su cargo y lo que pide")
	_check(String(vi["alcaldes"][0]["nombre"]) == "Leonardo Rivas Quiroga", "el alcalde de Valparaíso es el del elenco")
	_check(m.mod.voz.vista("region_inexistente").is_empty(), "sin vista para una región desconocida")
	var ui := VozRegionUI.crear(m, "valparaiso")
	_check(ui.find_children("Autoridad_*", "", true, false).size() == 4, "la ficha muestra gobernador y tres alcaldes con cara")
	_check(ui.find_children("Delegado_*", "", true, false).size() == 1, "y al delegado presidencial")
	_check(ui.find_children("*", "PersonajePixel", true, false).size() == 5, "cada uno con su cara de pixel art")
	ui.free()


func _relevo() -> void:
	## Tras las regionales de la partida, cada región queda con el gobernador de su bloque (el más afín si gana el oficialismo).
	var m := _gobierno(100)
	if m == null:
		return
	var v := m.mod.voz
	var s := _st(m)
	var i := v.ids.find("maule")
	var b0 := v.base(v.gob[i][0])
	var b1 := v.base(v.gob[i][1])
	var afin := 0 if b0 >= b1 else 1
	m.estado.intermedias = {"fecha_iso": "2028-10-29", "vuelta": 1, "regiones": [{"id": "maule", "gobernador": "oposicion"}]}
	v.eventos.relevo(s)
	_check(int(s["gi"][i]) == 1 - afin, "si gana la oposición, gobierna el menos afín")
	m.estado.intermedias = {"fecha_iso": "2028-10-29", "vuelta": 2, "regiones": [{"id": "maule", "gobernador": "oficialismo"}]}
	v.eventos.relevo(s)
	_check(int(s["gi"][i]) == afin, "si gana el oficialismo, gobierna el más afín")
	_check(String(v.vista("maule")["gobernador"]["id"]) == String(v.gob[i][afin]["id"]), "la ficha muestra al gobernador en ejercicio")
	var g := float(s["g"][i])
	v.eventos.relevo(s)
	_check(float(s["g"][i]) == g, "el mismo resultado no se aplica dos veces")
