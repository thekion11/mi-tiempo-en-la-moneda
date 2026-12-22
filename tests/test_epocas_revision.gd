extends SceneTree
## Revisión del Congreso y la economía de la época (§FD, 22-dic-2026; docs/EPOCAS.md). (1) 1831 entrando al bando más grande: la bancada
## heredada no pasa del Senado de 20 y la primera elección cabe; la proyección de la pantalla del partido tampoco pasa. (2) Paridad con
## tools/validar_escenarios.py: fuerza por región + Congreso de 20/72 + bancada propia (lo que acepta GDScript lo acepta Python).
## (3) Votos firmes de un evento (29, pensados para un Senado de 50) llevados a un Senado de 20 y topados: sin abstenciones negativas.
## (4) 1541 «desde la campaña» empieza sin etapa previa. (5) Un decreto ley se promulga en los días del decreto supremo, sin plebiscito ni
## «adelantar votación». (6) Las épocas sin Congreso quitan las acusaciones y las votaciones de la oposición. (7) Techo de seguridad de los
## indicadores sin «max»: 1e300 no entra. (8) Partida normal intacta.

const GOB_1831 := "gob_prieto_1831"
const COLONIA := "gob_valdivia_1541"
const JUNTA := "gob_junta_1973"

var fallos := 0


func _init() -> void:
	_correr.call_deferred()


func _check(cond: bool, msg: String) -> void:
	if not cond:
		fallos += 1
		print("FALLO: ", msg)


func _textos(n: Node, acc: Array) -> Array:
	if n is Label:
		acc.append((n as Label).text)
	elif n is Button:
		acc.append((n as Button).text)
	for h in n.get_children():
		_textos(h, acc)
	return acc


func _respuestas(datos: Dictionary) -> Array[Dictionary]:
	var r: Array[Dictionary] = []
	for p in datos["ideologia"]["preguntas"]:
		r.append(p["opciones"][1])
	return r


func _esc(datos: Dictionary, gob: String) -> Dictionary:
	return Epoca.a_escenario(datos, Epoca.epoca_de(gob), gob)


func _mayor(d: Dictionary) -> Dictionary:
	var mejor: Dictionary = {}
	for p in d["coalicion"]:
		if mejor.is_empty() or int(p["escanos_senado"]) > int(mejor["escanos_senado"]):
			mejor = p
	return mejor


func _bancada_1831(datos: Dictionary) -> void:
	## (1) El bando más grande de 1831 trae 14 senadores: por escanos_mult (×2) serían 28 de un Senado de 20.
	var esc := _esc(datos, GOB_1831)
	var d := Escenario.aplicar(datos, esc)
	var total := int(d["leyes"]["hemiciclo"]["total_senadores"])
	var base := _mayor(d)
	var op: Dictionary = datos["leyes"]["afiliacion"]["opciones"]["existente"]
	var sin_tope := roundi(float(base["escanos_senado"]) * float(op["escanos_mult"]))
	_check(total == 20 and sin_tope > total, "1831: Senado de 20 y una bancada heredada sin tope de %d (es %d)" % [sin_tope, total])
	var p := GeneradorPartido.construir_partido_afiliado("existente", base, "Partido Prueba", "PRU", "metropolitana", _respuestas(datos), datos["ideologia"], datos["leyes"]["afiliacion"], total)
	_check(int(p["escanos_propios"]) <= total, "1831: los escaños propios no pasan del Senado (%d de %d)" % [int(p["escanos_propios"]), total])
	var sin := GeneradorPartido.construir_partido_afiliado("existente", base, "Partido Prueba", "PRU", "metropolitana", _respuestas(datos), datos["ideologia"], datos["leyes"]["afiliacion"])
	sin["escenario"] = esc  # un partido de antes del tope (guardado viejo): Partida.crear lo topa igual
	var m := Partida.crear(datos, 5, sin)
	_check(int(m.estado.partido["escanos_propios"]) <= total, "1831: Partida.crear topa la bancada (%d)" % int(m.estado.partido["escanos_propios"]))
	var ce: Dictionary = m.estado.extra.get("congreso", {})
	_check(not ce.is_empty() and int(ce["senadores"]) <= total and int(ce["heredado"]) >= 0, "1831: la primera elección cabe en el Senado de 20 (%s)" % str([ce.get("senadores"), ce.get("heredado")]))
	var filas: Array = []
	for r in m.regiones.catalogo:
		filas.append({"id": String(r["id"]), "voto": 100.0})
	var r2 := EleccionParlamentaria.calcular(filas, m.catalogo_leyes["congreso_electo"], 1, 28, total)
	_check(int(r2["senadores"]) <= total and int(r2["heredado"]) <= total, "1831: con 28 escaños y todo el voto, el Senado electo es de a lo más 20 (%d)" % int(r2["senadores"]))
	var r3 := EleccionParlamentaria.calcular(filas, m.catalogo_leyes["congreso_electo"], 1, 0, total, {"fijo": true, "senadores": 40})
	_check(int(r3["senadores"]) <= total, "bancada fija mayor que el Senado: cabe (%d)" % int(r3["senadores"]))
	m.cerrar()
	var pp := PantallaPartido.new()
	pp.datos = d
	pp.afiliacion = "existente"
	pp.base = base
	root.add_child(pp)
	pp._respuestas = _respuestas(datos)
	pp._actualizar_franja()
	_check(pp._franja_escanos.text.contains("de 20 escaños") and not pp._franja_escanos.text.contains("28 de") and not pp._franja_escanos.text.contains("22 de"), "la proyección dice «N de 20» sin pasar: «%s»" % pp._franja_escanos.text)
	pp.free()


func _paridad(datos: Dictionary) -> void:
	## (2) Fuerza por región + Congreso de 20/72 + bancada propia: los partidos reparten 17/69 (hacia abajo), así que 3/3 cabe y 4/3 no.
	var base: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/escenarios/chile_2025.json"))
	var ids: Array = []
	for p in datos["coalicion"].slice(0, 2):
		ids.append(String(p["id"]))
	var fz := {"metropolitana": {ids[0]: 10, ids[1]: 10}}
	var bueno := base.duplicate(true)
	bueno.merge({"inicio": "gobierno", "congreso": {"senadores": 20, "diputados": 72}, "bancada_propia": {"senadores": 3, "diputados": 3}, "fuerza_regional": fz}, true)
	var malo := bueno.duplicate(true)
	malo["bancada_propia"] = {"senadores": 4, "diputados": 3}
	_check(Escenario.errores(bueno, datos, true).is_empty(), "paridad: GDScript acepta la bancada de 3/3 (%s)" % str(Escenario.errores(bueno, datos, true)))
	_check(not Escenario.errores(malo, datos, true).is_empty(), "paridad: GDScript rechaza la bancada de 4 senadores (17 + 4 > 20)")
	var out := []
	var cod := OS.execute("python3", [ProjectSettings.globalize_path("res://tools/validar_escenarios.py")], out, true)
	_check(cod == 0, "tools/validar_escenarios.py (con el caso de paridad en su autoprueba) sale con 0: %s" % str(out).left(300))


func _firmes(datos: Dictionary) -> void:
	## (3) 29 votos firmes en un Senado de 20 (1831): se llevan a 12 (29 × 20 / 50) y nunca pasan del Senado.
	var esc := _esc(datos, GOB_1831)  # Senado de 20 de 1831
	var m := Partida.crear(datos, 3, {"escenario": esc}.merged(GeneradorPartido.construir_partido("Partido Prueba", "PRU", "metropolitana", _respuestas(datos), datos["ideologia"])))
	var h: Dictionary = m.catalogo_leyes["hemiciclo"]
	_check(int(h["total_senadores"]) == 20, "1831 aplicado (Senado de %d)" % int(h["total_senadores"]))
	var v := m.legal.votar(m.estado, "ley_simple", 29)
	_check(int(v["senado"]) == 12 and int(v["abst_senado"]) >= 0 and int(v["contra_senado"]) >= 0 and int(v["en_contra_senado"]) >= 0, "29 votos firmes en un Senado de 20: %d, sin negativos (%s)" % [int(v["senado"]), str([v["abst_senado"], v["contra_senado"]])])
	_check(EscenarioCamaras.firmes(29, {"total_senadores": 20}) == 20 and EscenarioCamaras.firmes(29, datos["leyes"]["hemiciclo"]) == 29, "firmes: topa en la cámara y no cambia con las cámaras de hoy")
	m.cerrar()


func _campana_1541(datos: Dictionary) -> void:
	## (4) La Colonia «desde la campaña»: sin etapa previa (no hay candidaturas parlamentarias que inscribir).
	var esc := HojaInicio.con_inicio(_esc(datos, COLONIA), "campana")
	var p := GeneradorPartido.construir_partido("Partido Prueba", "PRU", "metropolitana", _respuestas(datos), datos["ideologia"])
	p["previa"] = true
	p["semana_partido"] = true
	p["escenario"] = esc
	var m := Partida.crear(datos, 11, p)
	_check(m.legal.sin_congreso() and m.estado.etapa == "campana" and not m.mod.previa.hay_previa(), "1541 desde la campaña: empieza en la campaña, sin etapa previa (etapa %s)" % m.estado.etapa)
	m.cerrar()


func _decreto(datos: Dictionary) -> void:
	## (5) El régimen militar: un decreto ley tarda lo del decreto supremo; sin plebiscito, sin adelantar votación, sin comisiones ni bancada.
	var dias := -1
	for t in datos["leyes"]["tipos_ley"]:
		if String(t["id"]) == "decreto_supremo":
			dias = int(t["dias_tramitacion_base"])
	var m := Partida.crear(datos, 21, GeneradorPartido.construir_partido("Partido Prueba", "PRU", "metropolitana", _respuestas(datos), datos["ideologia"]).merged({"escenario": _esc(datos, JUNTA)}))
	m.elegir_gabinete(m.estado.gabinete.duplicate())
	for id in ["ley_simple", "reforma_constitucional", "ley_interpretativa"]:
		_check(int(m.legal.tipo(id)["dias_tramitacion_base"]) == dias, "%s por decreto: %d días (tarda %d)" % [id, dias, int(m.legal.tipo(id)["dias_tramitacion_base"])])
	var rng := RandomNumberGenerator.new()
	rng.seed = 21
	var lentos := 0
	for _s in range(8):
		Bots.jugar_turno(m, "experto", rng)
		for pl in m.estado.proyectos_ley:
			if int(pl["dia_votacion"]) - m.estado.dia_actual > dias:
				lentos += 1
		_check(m.mod.plebiscito.candidatos().is_empty(), "sin Congreso no hay medidas para plebiscito")
		m.terminar_turno()
	_check(lentos == 0, "ningún decreto ley espera más de %d días (%d)" % [dias, lentos])
	_check(String(m.oposicion.verificar("comision", "x").get("razon", "")) in ["opo_fuera_de_etapa", "opo_sin_congreso"], "comisiones de la oposición no disponibles")
	_check(m.eventos.prob_bloqueo() == float(m.catalogo_leyes["oposicion"]["congreso"]["min"]), "sin Congreso, la postura de la oposición queda en el mínimo")
	m.estado.etapa = "oposicion"  # como tras perder la reelección
	_check(String(m.oposicion.verificar("comision", String(m.catalogo_leyes["oposicion_activa"]["comisiones"][0]["id"]))["razon"]) == "opo_sin_congreso" and String(m.oposicion.verificar("bancada", String(m.catalogo_leyes["oposicion_activa"]["bancada"][0]["id"]))["razon"]) == "opo_sin_congreso", "oposición sin Congreso: ni comisiones ni bancada")
	var panel := PanelesDia.congreso(m)
	root.add_child(panel)
	var tx := "\n".join(PackedStringArray(_textos(panel, [])))
	panel.queue_free()
	_check(tx.contains("Sin Congreso en esta época") and not tx.contains("COMISIONES") and not tx.contains("TU BANCADA") and not tx.contains("miembros"), "pestaña Congreso en la oposición sin Congreso: sin comisiones, bancada ni hemiciclo")
	m.cerrar()
	var normal := datos["leyes"]["tipos_ley"] as Array
	_check(int(normal[1]["dias_tramitacion_base"]) > dias, "las leyes de los datos conservan su trámite")


func _eventos(datos: Dictionary) -> void:
	## (6) Épocas sin Congreso: fuera las acusaciones y las votaciones de la oposición; con Congreso (1891) se quedan.
	var con := EscenarioCamaras.eventos_con_congreso(datos)
	_check(con.has("evt_acusacion_interior") and con.size() >= 5, "hay acusaciones y votaciones de la oposición en el catálogo (%d)" % con.size())
	for gob in [JUNTA, COLONIA, "gob_ohiggins_1817"]:
		var q: Array = _esc(datos, gob).get("quitar_eventos", [])
		_check(con.all(func(id: String) -> bool: return q.has(id)), "%s: quita los %d eventos de Congreso" % [gob, con.size()])
		_check(Escenario.errores(_esc(datos, gob), datos, true).is_empty(), "%s: el escenario sigue válido" % gob)
	var q91: Array = _esc(datos, "gob_jorge_montt_1891").get("quitar_eventos", [])
	_check(not con.all(func(id: String) -> bool: return q91.has(id)), "1891 (con Congreso) conserva eventos de Congreso")


func _techo(datos: Dictionary) -> void:
	## (7) Indicadores sin «max» (crecimiento, listas de espera): techo de seguridad de los datos; 1e300 no entra.
	var base: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/escenarios/chile_2025.json"))
	for ind in datos["leyes"]["economia"]["indicadores"]:
		if ind.has("max"):
			continue
		var t := EscenarioEconomia.techo(ind)
		_check(is_finite(t) and t > float(ind["media"]), "%s: techo finito sobre la media (%s)" % [String(ind["id"]), str(t)])
		for v in [1e300, t + 1.0]:
			var e := base.duplicate(true)
			e["economia"] = {"indicadores": {String(ind["id"]): {"inicial": v}}}
			_check(not Escenario.errores(e, datos, false).is_empty(), "%s: %s se rechaza (seguridad)" % [String(ind["id"]), str(v)])
		var ok := base.duplicate(true)
		ok["economia"] = {"indicadores": {String(ind["id"]): {"inicial": t}}}
		_check(Escenario.errores(ok, datos, false).is_empty(), "%s: el techo mismo entra" % String(ind["id"]))
	_check(EpocaEconomia._cifra(26.0) == "26,0" and EpocaEconomia._cifra(2.22) == "2,22", "cifras de inflación con coma y un decimal al menos: %s y %s" % [EpocaEconomia._cifra(26.0), EpocaEconomia._cifra(2.22)])


func _normal(datos: Dictionary) -> void:
	## (8) Partida normal: sin las claves del tamaño de hoy, decretos de los datos, mismos escaños.
	var p := GeneradorPartido.construir_partido("Partido Prueba", "PRU", "metropolitana", _respuestas(datos), datos["ideologia"])
	var m := Partida.crear(datos, 9, p)
	_check(not (m.catalogo_leyes["hemiciclo"] as Dictionary).has("total_senadores_hoy") and int(m.estado.partido["escanos_propios"]) == int(p["escanos_propios"]), "partida normal: hemiciclo y bancada de siempre")
	_check(int(m.legal.tipo("ley_simple")["dias_tramitacion_base"]) == int((datos["leyes"]["tipos_ley"] as Array)[1]["dias_tramitacion_base"]), "partida normal: trámite de los datos")
	_check(is_same(GeneradorPartido.con_tope_senado(p, 50), p), "con_tope_senado no copia en una partida normal")
	m.cerrar()


func _correr() -> void:
	var datos := Datos.cargar_todo()
	_bancada_1831(datos)
	_paridad(datos)
	_firmes(datos)
	_campana_1541(datos)
	_decreto(datos)
	_eventos(datos)
	_techo(datos)
	_normal(datos)
	for _i in range(2):  # lo que la interfaz liberó con queue_free se libera antes de salir
		await process_frame
	print("test_epocas_revision: ", "OK" if fallos == 0 else "%d fallos" % fallos)
	quit(1 if fallos > 0 else 0)
