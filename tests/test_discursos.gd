extends SceneTree
## Ronda 13 («Súmalas todas», 16-dic-2026): Cuenta Pública con anuncios (sim/cuenta_publica.gd) y punto de prensa con preguntas
## (sim/punto_prensa.gd). Datos y textos completos (también en inglés); la Cuenta del 1 de junio ofrece leyes en trámite, obras, promesas
## y medidas; pide de 1 a 3 anuncios distintos; la reacción depende de los anuncios (más anuncios, más aprobación; cada medida con su
## costo fiscal); los compromisos se cumplen o se incumplen y mueven la aprobación y la credibilidad; el punto de prensa trae de 2 a 4
## preguntas de medios distintos sobre la semana, en orden, con riesgo solo en la frase y el contraataque; una frase viral queda como
## traspié que recoge la tendencia del muro; espera entre puntos; replay idéntico con Cuenta y puntos de prensa.

var _fallos := 0


func _check(c: bool, msg: String) -> void:
	if not c:
		_fallos += 1
		print("FALLO DISCURSOS: ", msg)


func _partido(datos: Dictionary) -> Dictionary:
	var resp: Array[Dictionary] = []
	for p in datos["ideologia"]["preguntas"]:
		resp.append(p["opciones"][1])
	return GeneradorPartido.construir_partido("Discursos", "DIS", "metropolitana", resp, datos["ideologia"])


func _datos(datos: Dictionary) -> void:
	var s: Dictionary = datos["leyes"]["discursos"]
	var tx: Dictionary = TextosPrensa.datos()["discursos"]
	var en: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/i18n/en/prensa.json"))["textos"]
	var sectores: Array = datos["leyes"]["cadena_debates"]["sectores"]["lista"]
	var cp: Dictionary = s["cuenta_publica"]
	for md in cp["medidas"]:
		var t: Dictionary = tx["medidas"].get(String(md["id"]), {})
		_check(String(t.get("nombre", "")) != "" and String(t.get("linea", "")).length() <= 260, "medida %s con textos" % md["id"])
		_check(en.has("discursos.medidas.%s.nombre" % md["id"]), "medida %s traducida" % md["id"])
		for k in md["sectores"]:
			_check(sectores.has(k), "medida %s: sector %s" % [md["id"], k])
	for tp in cp["tipos"]:
		for k in cp["tipos"][tp]["sectores"]:
			_check(sectores.has(k), "anuncio %s: sector %s" % [tp, k])
		_check(tx["anuncios"].has(tp), "anuncio %s con textos" % tp)
	var pp: Dictionary = s["punto_prensa"]
	for t in pp["temas"]:
		_check((tx["preguntas"].get(t, []) as Array).size() >= 2, "tema %s con al menos dos preguntas" % t)
		_check(en.has("discursos.preguntas.%s.0" % t), "tema %s traducido" % t)
		for q in tx["preguntas"].get(t, []):
			_check(String(q).contains("{medio}") and String(q).length() <= 260, "pregunta de %s con medio y corta" % t)
	for r in pp["respuestas"]:
		_check((tx["respuestas"].get(String(r["id"]), {}).get("frases", []) as Array).size() >= 3, "respuesta %s con frases" % r["id"])
	for k in ["bien", "regular", "viral"]:
		_check((tx["reacciones"][k] as Array).size() >= 2, "reacciones %s" % k)
	for e in datos["eventos"]:
		if String(e["id"]).begins_with("evt_cuenta_publica"):
			_check(not e.has("opciones") and String(e["descripcion"]).contains("anuncias"), "%s: la decisión pasó a los anuncios" % e["id"])


func _al_gobierno(datos: Dictionary, semilla: int, rng: RandomNumberGenerator) -> MotorTurno:
	var m := Partida.crear(datos, semilla, _partido(datos))
	Bots.jugar_previa(m)
	for _s in range(int(datos["leyes"]["hemiciclo"]["semanas_campana"])):
		Bots.jugar_turno(m, "codicioso", rng)
		m.terminar_turno()
	if not Bots.elegir(m, datos, "codicioso", rng):
		m.cerrar()
		return null
	return m


func _hasta_cuenta(m: MotorTurno, rng: RandomNumberGenerator) -> bool:
	## Juega hasta que la Cuenta Pública esté disponible; deja una promesa presentada en el Congreso (ley en trámite) por el camino.
	var presento := false
	for _s in range(30):
		if m.mod.cuenta.disponible():
			return true
		if not presento and m.estado.turno_actual >= 4:
			for pr in m.estado.promesas_pendientes():
				m.estado.pa_actual = maxi(m.estado.pa_actual, 10)
				if bool(m.agenda.presentar(String(pr["carta_id"]), "simple")["ok"]):
					presento = true
					break
		Bots.jugar_turno(m, "humano", rng)
		m.terminar_turno()
	return m.mod.cuenta.disponible()


func _cuenta(datos: Dictionary, g: Dictionary) -> void:
	var cp: Dictionary = datos["leyes"]["discursos"]["cuenta_publica"]
	var m := Partida.reproducir(datos, g)
	var cu := m.mod.cuenta
	_check(cu.disponible() and m.mod.cadena.motivo() == "cuenta_publica", "la Cuenta Pública está disponible en su semana")
	var ops := cu.opciones()
	var tipos := {}
	for o in ops:
		tipos[String(o["tipo"])] = int(tipos.get(String(o["tipo"]), 0)) + 1
	_check(int(tipos.get("medida", 0)) == (cp["medidas"] as Array).size() and int(tipos.get("promesa", 0)) >= 1, "anuncios de medidas y promesas (%s)" % tipos)
	print("anuncios posibles: ", tipos)
	_check(String(cu.verificar([], "tecnico", "breve")["razon"]) == "cuenta_anuncios", "sin anuncios no hay Cuenta")
	_check(String(cu.verificar(["medida:bono_invierno", "medida:bono_invierno"], "tecnico", "breve")["razon"]) == "cuenta_anuncios", "sin anuncios repetidos")
	var cuatro: Array = ops.slice(0, 4).map(func(o: Dictionary) -> String: return String(o["id"]))
	_check(String(cu.verificar(cuatro, "tecnico", "breve")["razon"]) == "cuenta_anuncios", "máximo tres anuncios")
	_check(String(cu.verificar(["medida:austeridad"], "tecnico", "anuncio")["razon"]) == "cadena_invalida", "sin el cierre «anuncio» (las medidas lo reemplazan)")
	var uno := cu.vista(["medida:austeridad"], "tecnico", "breve")
	var otro := cu.vista(["medida:bono_invierno"], "tecnico", "breve")
	_check(float(otro["aprob"]) > float(uno["aprob"]), "la reacción depende del anuncio (bono > austeridad)")
	var no_medida: Array = ops.filter(func(o: Dictionary) -> bool: return String(o["tipo"]) != "medida")
	var ids: Array = ["medida:bono_invierno", String(no_medida[0]["id"])]
	if no_medida.size() > 1:
		ids.append(String(no_medida[1]["id"]))
	var tres := cu.vista(ids, "tecnico", "breve")
	_check(float(tres["aprob"]) > float(otro["aprob"]), "más anuncios, más reacción")
	_check((tres["efectos"] as Array).any(func(e: Dictionary) -> bool: return String(e["ind"]) == "fiscal" and float(e["delta"]) < 0.0), "el bono tiene costo fiscal")
	var fis := m.estado.ind("fiscal")
	var ap := m.estado.ind("aprobacion")
	var r := cu.emitir(ids, "tecnico", "breve")
	_check(bool(r.get("ok", false)), "dar la Cuenta Pública (%s)" % r.get("razon", ""))
	_check(m.estado.ind("fiscal") < fis, "el fiscal baja con la medida")
	if not bool(r["salio_mal"]):
		_check(m.estado.ind("aprobacion") > ap, "la Cuenta que sale bien sube la aprobación")
	_check((r["compromisos"] as Array).size() == ids.size() - 1 and cu.compromisos(true).size() == ids.size() - 1, "quedan compromisos por cada anuncio que no es medida")
	_check(not cu.disponible() and m.mod.cadena.oportunidad().is_empty(), "la Cuenta se da una vez")
	_check(not cu.opciones().any(func(o: Dictionary) -> bool: return String(o["id"]) in ids), "lo anunciado no se vuelve a ofrecer")
	var hay_cadena := false
	for a in m.estado.registro_acciones:
		if String(a["tipo"]) == "cadena_nacional" and String(a["detalle"]["motivo"]) == "cuenta_publica":
			hay_cadena = true
	_check(hay_cadena, "la Cuenta queda como cadena nacional para la prensa")
	# Compromisos: uno se cumple (promesa marcada cumplida) y otro vence sin cumplirse.
	var cred := cu.credibilidad()
	var ks := cu.compromisos(true)
	var k0: Dictionary = ks[0]
	k0["vence"] = m.eventos.semana_abs() - 1
	var ap2 := m.estado.ind("aprobacion")
	cu.amanecer()
	_check(String(k0["est"]) in ["cumplido", "incumplido"], "el compromiso vencido se resuelve (%s)" % k0["est"])
	if String(k0["est"]) == "incumplido":
		_check(m.estado.ind("aprobacion") < ap2 and cu.credibilidad() < cred, "incumplir resta aprobación y credibilidad")
	if ks.size() > 1:
		var k1: Dictionary = ks[1]
		if String(k1["k"]) == "promesa":
			for p in m.estado.promesas_campana:
				if String(p["carta_id"]) == String(k1["ref"]):
					p["cumplida"] = true
			var ap3 := m.estado.ind("aprobacion")
			cu.amanecer()
			_check(String(k1["est"]) == "cumplido" and m.estado.ind("aprobacion") > ap3, "cumplir la promesa anunciada suma")
	var reg := false
	for a in m.estado.registro_acciones:
		reg = reg or String(a["tipo"]) == "anuncio_cuenta"
	_check(reg, "el compromiso resuelto queda en el registro (la prensa pregunta por él)")
	m.cerrar()


func _punto(datos: Dictionary, g: Dictionary, h: String, rng: RandomNumberGenerator) -> void:
	var pp_cfg: Dictionary = datos["leyes"]["discursos"]["punto_prensa"]
	var m := Partida.reproducir(datos, g)
	var pp := m.mod.punto
	m.estado.pa_actual = maxi(m.estado.pa_actual, 5)
	var pa := m.estado.pa_actual
	_check(bool(pp.verificar()["ok"]), "se puede citar a la prensa (%s)" % pp.verificar())
	var r := pp.abrir()
	_check(bool(r["ok"]) and m.estado.pa_actual == pa - int(pp_cfg["costo_movimientos"]), "abrir cuesta un movimiento")
	var ps: Array = r["preguntas"]
	_check(ps.size() >= int(pp_cfg["preguntas_min"]) and ps.size() <= int(pp_cfg["preguntas_max"]), "entre 2 y 4 preguntas (%d)" % ps.size())
	var medios := {}
	for q in ps:
		_check(not medios.has(q["m"]) and String(q["per"]) != "", "cada pregunta de un medio distinto con periodista")
		medios[q["m"]] = true
		_check((TextosPrensa.datos()["discursos"]["preguntas"] as Dictionary).has(String(q["t"])), "hay texto para el tema %s" % q["t"])
	print("preguntas: ", ps.map(func(q: Dictionary) -> String: return "%s/%s" % [q["t"], q["m"]]))
	_check(String(pp.verificar()["razon"]) == "punto_abierto", "un punto por semana")
	_check(not bool(pp.responder(1, "datos")["ok"]), "las preguntas se responden en orden")
	_check(float(pp.vista(0, "datos")["riesgo"]) == 0.0 and float(pp.vista(0, "frase")["riesgo"]) > 0.0, "solo la frase arriesga")
	_check(float(pp.vista(0, "contraataque")["riesgo"]) > float(pp.vista(0, "frase")["riesgo"]), "contraatacar arriesga más")
	var per := String(ps[0]["per"])
	var rel := m.mod.profundidad.relacion(per)
	_check(bool(pp.responder(0, "evasiva")["ok"]) and m.mod.profundidad.relacion(per) < rel, "esquivar enfría la relación con el periodista")
	for i in range(1, ps.size()):
		_check(bool(pp.responder(i, "datos")["ok"]), "responder %d" % i)
	_check(pp.pendiente() < 0 and absf(float(pp.actual()["d"])) <= float(pp_cfg["tope_aprobacion"]) + 0.001, "todo respondido y dentro del tope")
	m.terminar_turno()
	_check(String(pp.verificar().get("razon", "")) == "punto_espera" or int(pp_cfg["semanas_espera"]) <= 1, "hay que esperar para otro punto")
	# Contraataques semana a semana hasta que una frase se vuelve viral: traspié en el registro y tendencia del muro.
	var virales := 0
	var traspie := 0
	for _s in range(60):
		if m.estado.etapa != "gobierno":
			break
		var tenia := false
		m.estado.pa_actual = maxi(m.estado.pa_actual, 3)
		if bool(pp.verificar()["ok"]):
			pp.abrir()
			for i in range((pp.actual()["p"] as Array).size()):
				var x := pp.responder(i, "contraataque")
				tenia = tenia or bool(x.get("viral", false))
		if tenia:
			virales += 1
			var hay := false
			for a in m.estado.registro_acciones.slice(-30):
				hay = hay or (String(a["tipo"]) == "voceria" and String(a["detalle"].get("tipo", "")) == "punto_prensa" and bool(a["detalle"]["mal"]))
			_check(hay, "la frase viral queda como traspié en el registro")
		Bots.jugar_turno(m, "humano", rng)
		m.terminar_turno()
		if tenia and String(m.mod.tendencia.actual().get("tipo", "")) == "traspie":
			traspie += 1
	print("frases virales: %d, tendencias de traspié tras ellas: %d" % [virales, traspie])
	_check(virales >= 1, "contraatacando, alguna frase se vuelve viral")
	_check(traspie >= 1 or not m.mod.tendencia.activa(), "la frase viral alimenta la tendencia del muro")
	# Replay idéntico.
	var gf: Dictionary = JSON.parse_string(JSON.stringify(m.estado.exportar_guardado(h)))
	var rep := Partida.reproducir(datos, gf)
	_check(rep != null and rep.estado.calcular_huella() == m.estado.calcular_huella(), "el replay con puntos de prensa es idéntico")
	if rep != null:
		_check(JSON.stringify(rep.estado.extra.get("punto", {})) == JSON.stringify(m.estado.extra.get("punto", {})), "el replay deja el mismo estado del punto de prensa")
		rep.cerrar()
	m.cerrar()


func _replay_cuenta(datos: Dictionary, g: Dictionary, h: String) -> void:
	var m := Partida.reproducir(datos, g)
	var ops := m.mod.cuenta.opciones()
	var ids: Array = [String(ops[0]["id"]), "medida:plan_vivienda"]
	_check(bool(m.mod.cuenta.emitir(ids, "empatico", "acuerdo")["ok"]), "Cuenta para el replay")
	for _s in range(3):
		m.terminar_turno()
	var g2: Dictionary = JSON.parse_string(JSON.stringify(m.estado.exportar_guardado(h)))
	var rep := Partida.reproducir(datos, g2)
	_check(rep != null and rep.estado.calcular_huella() == m.estado.calcular_huella(), "el replay con la Cuenta Pública es idéntico")
	if rep != null:
		_check(JSON.stringify(rep.estado.extra.get("cuenta", {})) == JSON.stringify(m.estado.extra.get("cuenta", {})), "el replay deja los mismos compromisos")
		rep.cerrar()
	m.cerrar()


func _ronda14(datos: Dictionary, g: Dictionary) -> void:
	## Ronda 14 (22-dic-2026): lo anunciado se recuerda y se cobra. La prensa pregunta por lo que está por vencer, lo incumplido sube el
	## riesgo de frase viral, el asistente cuenta lo que se resolvió esta semana y la Cuenta siguiente recuerda lo anunciado.
	var pp_cfg: Dictionary = datos["leyes"]["discursos"]["punto_prensa"]
	var m := Partida.reproducir(datos, g)
	var cu := m.mod.cuenta
	var pp := m.mod.punto
	var no_medida: Array = cu.opciones().filter(func(o: Dictionary) -> bool: return String(o["tipo"]) == "promesa")
	_check(not no_medida.is_empty(), "hay promesas para anunciar")
	if no_medida.is_empty():
		m.cerrar()
		return
	var ids: Array = [String(no_medida[0]["id"])]
	_check(bool(cu.emitir(ids, "tecnico", "breve").get("ok", false)), "Cuenta con una promesa")
	_check(cu.por_vencer(int(pp_cfg["aviso_anuncio_semanas"])).is_empty(), "recién anunciado no está por vencer")
	_check(DiscursosUI.compromisos_texto(m).contains(String(no_medida[0]["titulo"]) if no_medida[0].has("titulo") else String(no_medida[0]["nombre"])), "el Despacho nombra lo pendiente con su plazo")
	var k: Dictionary = cu.compromisos(true)[0]
	k["vence"] = m.eventos.semana_abs() + 5
	_check(cu.por_vencer(int(pp_cfg["aviso_anuncio_semanas"])).size() == 1, "a 5 semanas del plazo está por vencer")
	var temas := pp.temas_semana()
	_check(temas.any(func(t: Dictionary) -> bool: return String(t["t"]) == "anuncio_pendiente" and String(t["r"]) == String(k["nombre"])), "la prensa pregunta por el anuncio que vence")
	k["vence"] = m.eventos.semana_abs() - 1
	cu.amanecer()
	_check(String(k["est"]) == "incumplido" and cu.incumplidos() == 1, "la promesa no cumplida vence incumplida")
	_check(cu.resueltos_semana().size() == 1 and DiscursosUI.linea_resueltos(m).contains(String(k["nombre"])), "el asistente cuenta el anuncio incumplido de la semana")
	_check(DiscursosUI.rendicion(m).contains(String(k["nombre"])), "la próxima Cuenta recuerda lo anunciado")
	_check(DiscursosUI.riesgo_incumplidos(m) != "", "la vocera avisa que lo incumplido sube el riesgo")
	m.estado.pa_actual = maxi(m.estado.pa_actual, 5)
	_check(bool(pp.abrir().get("ok", false)), "punto de prensa tras el incumplimiento")
	var con := float(pp.vista(0, "frase")["riesgo"])
	k["est"] = "abierto"
	var sin := float(pp.vista(0, "frase")["riesgo"])
	k["est"] = "incumplido"
	_check(absf(con - sin - float(pp_cfg["riesgo_por_incumplido"])) < 0.001 or con >= 1.0, "cada anuncio incumplido sube el riesgo de frase viral (%.2f vs %.2f)" % [con, sin])
	_check(float(pp.vista(0, "datos")["riesgo"]) == 0.0, "responder con datos sigue sin riesgo")
	m.cerrar()


func _init() -> void:
	var datos := Datos.cargar_todo()
	_datos(datos)
	var h := Datos.huella(datos)
	var rng := RandomNumberGenerator.new()
	rng.seed = 13
	var m: MotorTurno = null
	for semilla in [41, 42, 43]:
		m = _al_gobierno(datos, semilla, rng)
		if m != null:
			break
	_check(m != null, "la partida de prueba llega al gobierno")
	if m == null:
		quit(1)
		return
	_check(_hasta_cuenta(m, rng), "llega la Cuenta Pública del 1 de junio")
	var g: Dictionary = JSON.parse_string(JSON.stringify(m.estado.exportar_guardado(h)))
	m.cerrar()
	_cuenta(datos, g)
	_replay_cuenta(datos, g, h)
	_punto(datos, g, h, rng)
	_ronda14(datos, g)
	print("test_discursos: %s" % ("OK" if _fallos == 0 else "%d fallos" % _fallos))
	quit(1 if _fallos > 0 else 0)
