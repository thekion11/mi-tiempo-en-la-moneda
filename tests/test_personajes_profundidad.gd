extends SceneTree
## Personajes con profundidad (dueño, 14-dic-2026): fichas que cambian con lo que haces (un veto baja la lealtad y la relación del ministro
## que impulsaba la moción), ánimo guardado con las cuatro claves que lee el retrato, memoria que aparece en sus líneas («vetó»), renuncia
## con lealtad muy baja (con decisión y por defecto al vencer), arcos alcanzables en partidas de bots, guardado que se reproduce igual,
## bancos de líneas completos y elenco ampliado opcional (rasgo por descripción, la oposición no traiciona).

var _fallos := 0


func _check(c: bool, msg: String) -> void:
	if not c:
		print("FALLO: ", msg)
		_fallos += 1


func _init() -> void:
	var datos := Datos.cargar_todo()
	_bancos(datos)
	_veto(datos)
	_renuncia(datos)
	_renuncia_por_defecto(datos)
	_traicion(datos)
	_bots_y_replay(datos)
	_ampliado(datos)
	print("test_personajes_profundidad: ", "OK" if _fallos == 0 else "FALLO")
	quit(1 if _fallos > 0 else 0)


func _avanzar(m: MotorTurno, n: int) -> void:
	for _i in range(n):
		m.terminar_turno()


func _bancos(datos: Dictionary) -> void:
	var l := FichasPersonajes.lineas()
	_check(not l.is_empty(), "data/lineas_personajes.json se carga")
	for sit in ["saludo", "delegacion_bien", "delegacion_mal", "consulta", "crisis", "sin_caja", "ley_aprobada", "ley_rechazada"]:
		for an in ProfundidadPersonajes.ANIMOS:
			var lista: Array = l.get("situaciones", {}).get(sit, {}).get(an, [])
			_check(lista.size() >= 8, "al menos 8 líneas de %s con ánimo %s (%d)" % [sit, an, lista.size()])
	for r in datos["leyes"]["personajes_profundidad"]["ficha"]["rasgos"]:
		_check((l["rasgo"].get(r, []) as Array).size() >= 5, "líneas del rasgo %s" % r)
	for h in datos["leyes"]["personajes_profundidad"]["hechos"]:
		_check((l["memoria"].get(h, []) as Array).size() >= 4, "líneas de memoria para el hecho %s" % h)
	for a in datos["leyes"]["personajes_profundidad"]["arcos"]:
		if datos["leyes"]["personajes_profundidad"]["arcos"][a] is Dictionary:
			for o in datos["leyes"]["personajes_profundidad"]["arcos"][a]["opciones"]:
				_check(l["arcos"][a]["opciones"].has(String(o["id"])), "texto de la opción %s del arco %s" % [o["id"], a])


func _gobierno(datos: Dictionary, semilla: int) -> MotorTurno:
	var m := AyudaV2.gobierno(datos, semilla)
	m.terminar_turno()  # primer amanecer de gobierno con la profundidad encendida
	return m


func _veto(datos: Dictionary) -> void:
	var m := _gobierno(datos, 21)
	var mv := m.mod.veto
	var n := 0
	while mv.pendiente().is_empty() and n < 30:
		m.terminar_turno()
		n += 1
	var p := mv.pendiente()
	_check(not p.is_empty(), "llega una moción al escritorio")
	if p.is_empty():
		return
	var cfg: Dictionary = datos["leyes"]["personajes_profundidad"]
	var slot := String(cfg["mociones"][String(p["mocion"]["id"])])
	var id := m.gabinete.de_ministerio(slot)
	_check(id != "", "el ministerio que impulsa la moción tiene ministro (%s)" % slot)
	var pr := m.mod.profundidad
	var antes := pr.ficha(id)
	var r := mv.decidir("vetar")
	_check(bool(r.get("ok", false)), "se puede vetar")
	_avanzar(m, int(datos["leyes"]["personajes_profundidad"]["lectura_semanas"]))  # el registro se lee cada lectura_semanas
	var despues := pr.ficha(id)
	_check(float(despues["lealtad"]) < float(antes["lealtad"]), "el veto baja la lealtad (%.1f -> %.1f)" % [antes["lealtad"], despues["lealtad"]])
	_check(float(despues["relacion"]) < float(antes["relacion"]), "el veto baja la relación (%.1f -> %.1f)" % [antes["relacion"], despues["relacion"]])
	var mem: Array = despues["memoria"]
	_check(not mem.is_empty() and String(mem[mem.size() - 1]["tipo"]) == "veto" and String(mem[mem.size() - 1]["ref"]) == String(p["mocion"]["titulo"]),
			"el ministro recuerda el veto con el título de la moción")
	_check(int(mem[mem.size() - 1]["semana"]) > 0 and mem[mem.size() - 1].has("tipo") and mem[mem.size() - 1].has("ref"), "memoria con {semana, tipo, ref}")
	var st: Dictionary = m.estado.extra["personajes"][id]
	_check(String(st["animo"]) in ProfundidadPersonajes.ANIMOS, "ánimo guardado en estado.extra.personajes[id].animo")
	_check(st.has("relacion") and st.has("memoria"), "relación y memoria guardadas en estado.extra.personajes[id]")
	for x in m.estado.gabinete:
		_check(String(m.estado.extra["personajes"].get(x, {}).get("animo", "")) in ProfundidadPersonajes.ANIMOS, "todo el gabinete tiene ánimo (%s)" % x)
	if String(st["animo"]) != "contento":
		var rec := LineasPersonajes.recuerdo(m, id)
		_check(rec.contains(String(p["mocion"]["titulo"])), "la línea de memoria menciona la ley vetada: «%s»" % rec)
		_check(rec.contains("vet"), "la línea de memoria dice que la vetó: «%s»" % rec)
	var charla := LineasPersonajes.charla(m, id)
	_check(not charla.is_empty(), "la charla del ministro tiene líneas")
	var con_memoria := false
	for l in charla:
		_check(not String(l["texto"]).contains("{"), "sin marcadores sin llenar: %s" % l["texto"])
		_check(String(l["animo"]) in ProfundidadPersonajes.ANIMOS and String(l["quien"]) != "", "la línea trae quién y su ánimo")
		con_memoria = con_memoria or String(l["texto"]).contains(String(p["mocion"]["titulo"]))
	_check(con_memoria, "la charla del ministro recuerda el veto")
	var del_ok := LineasPersonajes.linea(m, id, "delegacion_bien", {"carta": "Plan de prueba"})
	_check(String(del_ok.get("texto", "")).contains("Plan de prueba"), "la línea de delegación nombra la carta")


func _forzar_renuncia(m: MotorTurno) -> String:
	var id: String = m.estado.gabinete[3]
	var st := m.mod.profundidad.estado_de(id, true)
	st["lealtad"] = 2.0
	st["relacion"] = 2.0
	var mt := m.mod.profundidad.meta()
	mt["ult"] = -100
	mt["pend"] = {}  # sin otro arco abierto delante
	return id


func _evento_arco(m: MotorTurno, tipo: String, semanas: int = 6) -> Dictionary:
	## Cierra semanas (sin responder otros arcos) hasta que llegue el aviso del arco `tipo`; los arcos se revisan cada pase_semanas.
	for _i in range(semanas):
		m.terminar_turno()
		for ev in m.ultimos_eventos:
			if String(ev["id"]).begins_with("pjp_%s_" % tipo):
				return ev
	return {}


func _renuncia(datos: Dictionary) -> void:
	var m := _gobierno(datos, 33)
	_avanzar(m, 8)
	var id := _forzar_renuncia(m)
	var slot := m.gabinete.slot_de(id)
	var ev := _evento_arco(m, "renuncia")
	_check(not ev.is_empty(), "con lealtad muy baja el ministro presenta su renuncia")
	if ev.is_empty():
		return
	_check(String(ev["personaje"]) == id and (ev["opciones"] as Array).size() == 2, "el aviso de renuncia es del ministro y trae 2 opciones")
	_check(String(ev["descripcion"]).contains("«"), "el aviso trae la frase del ministro")
	var r := m.eventos.decidir(String(ev["id"]), 0)
	_check(bool(r["ok"]) and not (r["renuncia"] as Dictionary).is_empty(), "aceptar la renuncia saca al ministro (asume otro)")
	_check(not m.estado.gabinete.has(id) and m.gabinete.de_ministerio(slot) != "", "el cargo queda con otro ministro")
	_check(not bool(m.eventos.decidir(String(ev["id"]), 0)["ok"]), "no se decide dos veces")
	_avanzar(m, int(datos["leyes"]["personajes_profundidad"]["lectura_semanas"]))
	_check(bool(m.mod.profundidad.estado_de(id).get("fuera", false)), "el ministro que se fue queda marcado fuera del gabinete")


func _renuncia_por_defecto(datos: Dictionary) -> void:
	var m := _gobierno(datos, 34)
	_avanzar(m, 8)
	var id := _forzar_renuncia(m)
	_check(not _evento_arco(m, "renuncia").is_empty(), "se abre la renuncia")
	_avanzar(m, int(datos["leyes"]["personajes_profundidad"]["arcos"]["plazo_semanas"]))
	_check(not m.estado.gabinete.has(id), "si no respondes en el plazo, la renuncia se acepta sola")
	_check(m.mod.profundidad.arcos.pendiente().is_empty(), "no queda un arco abierto tras vencer")


func _traicion(datos: Dictionary) -> void:
	var m := _gobierno(datos, 35)
	_avanzar(m, 8)
	var id: String = m.estado.gabinete[7]
	var st := m.mod.profundidad.estado_de(id, true)
	st["rasgo"] = "filtrador"
	var mt := m.mod.profundidad.meta()
	var ev := {}
	for _i in range(64):  # se fija cada semana: la deriva del pase lo acerca a su lealtad de base
		st["lealtad"] = 18.0  # bajo el umbral de traición (aun con la deriva de un pase), sobre el de renuncia
		st["relacion"] = 40.0
		st["ambicion"] = 90.0
		mt["pend"] = {}
		mt["ult"] = -1000
		ev = _evento_arco(m, "traicion", 1)
		if not ev.is_empty():
			break
	_check(not ev.is_empty(), "un ministro filtrador, desleal y ambicioso termina filtrando (traición)")
	if ev.is_empty():
		return
	_check((ev["opciones"] as Array).size() == 3 and String(m.mod.profundidad.animo(id)) == "molesto", "la traición trae 3 opciones y el ministro queda molesto")
	var r := m.eventos.decidir(String(ev["id"]), 1)
	_check(bool(r["ok"]) and not m.estado.gabinete.has(id), "sacarlo del cargo lo saca del gabinete")


func _bots_y_replay(datos: Dictionary) -> void:
	var tipos := {}
	var huella := Datos.huella(datos)
	for par in [[3, "codicioso"], [5, "humano"], [11, "azar"]]:
		var m := Bots.partida_completa(datos, int(par[0]), String(par[1]))
		for a in m.estado.registro_acciones:
			if String(a["tipo"]) == "personaje_arco":
				tipos[String(a["detalle"]["arco"])] = true
		for id in m.estado.extra.get("personajes", {}):
			var st: Dictionary = m.estado.extra["personajes"][id]
			_check(String(st["animo"]) in ProfundidadPersonajes.ANIMOS, "ánimo válido al final (%s)" % id)
			for k in ["lealtad", "ambicion", "competencia", "relacion"]:
				_check(float(st[k]) >= 0.0 and float(st[k]) <= 100.0, "%s de %s en 0..100" % [k, id])
			_check((st["memoria"] as Array).size() <= int(datos["leyes"]["personajes_profundidad"]["memoria"]["max"]), "memoria acotada (%s)" % id)
		if int(par[0]) == 3:
			var g: Dictionary = JSON.parse_string(JSON.stringify(m.estado.exportar_guardado(huella)))
			var re := Partida.reproducir(datos, g)
			_check(re.estado.calcular_huella() == m.estado.calcular_huella(), "el guardado con arcos decididos se reproduce igual")
			_check(str(re.estado.extra.get("personajes", {})) == str(m.estado.extra.get("personajes", {})), "fichas, ánimos y memorias iguales tras el replay")
			_check(re.estado.entradas.size() == m.estado.entradas.size() and JSON.stringify(JSON.parse_string(JSON.stringify(re.estado.entradas))) == JSON.stringify(g["entradas"]),
					"tras cargar reproduciendo, las respuestas a los arcos siguen en el historial (guardar de nuevo no las pierde)")
	_check(tipos.size() >= 3, "en partidas de bots ocurren al menos 3 tipos de arco (%s)" % str(tipos.keys()))


func _ampliado(datos: Dictionary) -> void:
	var cfg: Dictionary = datos["leyes"]["personajes_profundidad"]["ficha"]
	_check(FichasPersonajes.rasgo_de("Fría y metódica, con memoria para cada voto", 10.0, 85.0, 80.0, cfg) == "tecnico", "rasgo por palabras de la descripción")
	_check(FichasPersonajes.rasgo_de("Sin pistas", 80.0, 20.0, 40.0, cfg) == "leal", "rasgo por valores (muy leal)")
	_check(FichasPersonajes.rasgo_de("filtrador", 50.0, 50.0, 50.0, cfg) == "filtrador", "un id de rasgo se respeta")
	_check(FichasPersonajes.postura_agenda(["salud", "-seguridad"], {"id": "x", "categoria": "seguridad"}) == -1, "agenda en contra")
	_check(FichasPersonajes.postura_agenda([{"categoria": "salud"}], {"id": "x", "categoria": "salud"}) == 1, "agenda a favor")
	var guardado := FichasPersonajes._ampliado.duplicate()
	var leido := FichasPersonajes._ampliado_leido
	FichasPersonajes._ampliado = [{"id": "opo_prueba", "nombre": "Senadora de Prueba", "rol": "Senadora", "grupo": "oposicion", "rasgo": "ambiciosa y frontal",
		"lealtad": 5, "ambicion": 95, "competencia": 70, "ideologia": {"eco": 0.6, "inst": 0.2}, "agenda": [], "lineas": {"critica": ["Usted no escucha a nadie."]}}]
	FichasPersonajes._ampliado_leido = true
	FichasPersonajes._agendas_listas = false
	FichasPersonajes._agendas = {}
	var m := _gobierno(datos, 41)
	_avanzar(m, 20)
	var f := m.mod.profundidad.ficha("opo_prueba")
	_check(not f.is_empty() and String(f["grupo"]) == "oposicion", "el elenco ampliado entra en las fichas")
	_check(String(f["animo"]) == "molesto", "la oposición con lealtad muy baja está molesta (%s)" % f.get("animo", ""))
	_check(LineasPersonajes.texto(m, "opo_prueba", "saludo") == "Usted no escucha a nadie.", "usa sus líneas propias según el ánimo")
	_check(not m.mod.profundidad.arcos.vividos("opo_prueba").has("traicion"), "la oposición no «traiciona» al gobierno")
	FichasPersonajes._ampliado = guardado
	FichasPersonajes._ampliado_leido = leido
	FichasPersonajes._agendas_listas = false
	FichasPersonajes._agendas = {}
