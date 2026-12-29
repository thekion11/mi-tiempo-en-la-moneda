extends SceneTree
## Acuerdos comerciales que se suspenden (n.º 38): aviso al caer la relación, suspensión con su costo en regiones y economía, las tres
## respuestas, dejarlo y reabrirlo, acuerdos nuevos con ganadores y perdedores, sin ciclos que regalen aprobación, replay y pantalla.

var _fallos := 0


func _init() -> void:
	_c.call_deferred()


func _check(ok: bool, que: String) -> void:
	if not ok:
		_fallos += 1
		print("FALLO SUSPENSION: ", que)


func _c() -> void:
	var datos := Datos.cargar_todo()
	_datos(datos)
	_tension(datos)
	_respuestas(datos)
	_dejar(datos)
	_cadena(datos)
	_arrastre(datos)
	_antiguas(datos)
	_firmar(datos)
	_replay(datos)
	for caso: Array in [[Vector2i(390, 844), "es", 1.0], [Vector2i(390, 693), "en", 1.5], [Vector2i(1280, 720), "en", 1.0]]:
		await _hoja(datos, caso)
	Idioma.aplicar("es")
	Ajustes.escala_prueba = 0.0
	print("SUSPENSION %s" % ("OK" if _fallos == 0 else ": %d fallos" % _fallos))
	quit(1 if _fallos > 0 else 0)


func _gob(datos: Dictionary) -> MotorTurno:
	var m := AyudaV2.gobierno(datos, 7)
	m.mod.voz.cargar(datos["regiones_voz"])
	_semanas(m, 1)
	return m


func _semanas(m: MotorTurno, n: int) -> void:
	for i in n:
		for k in ["aprobacion", "cohesion", "capital", "fiscal"]:
			m.estado.indicadores[k] = maxf(m.estado.ind(k), 50.0)
		m.terminar_turno()


func _hasta(m: MotorTurno, id: String, f: String, tope: int) -> bool:
	for i in tope:
		if String(SuspensionAcuerdos.situacion(m.mod.acuerdos, id).get("f", "")) == f:
			return true
		_semanas(m, 1)
	return false


func _datos(datos: Dictionary) -> void:
	var perfiles := {}
	for r in datos["regiones_voz"]["regiones"].values():
		for p in r["perfil"]:
			perfiles[p] = true
	for a in datos["acuerdos"]["lista"]:
		_check(not (a["gana"] as Array).is_empty() and (a["gana"] + a["cede"]).all(func(p: String) -> bool: return perfiles.has(p)), "%s: sus sectores existen" % a["id"])
	var mt := _gob(datos)
	var ac := mt.mod.acuerdos
	for a in datos["acuerdos"]["lista"]:
		var rs := SuspensionAcuerdos.regiones_de(ac, String(a["id"]))
		_check(not (rs["gana"] as Array).is_empty() and (rs["gana"] as Array).all(func(r: String) -> bool: return not (rs["cede"] as Array).has(r)), "%s: hay regiones que ganan y ninguna está en los dos lados" % a["id"])
	_check(SuspensionAcuerdos.regiones_de(ac, "brasil")["cede"].has("biobio") and SuspensionAcuerdos.regiones_de(ac, "brasil")["gana"].has("loslagos"), "Brasil: vende el salmón, compite la industria")


func _tension(datos: Dictionary) -> void:
	var m := _gob(datos)
	var ac: MotorAcuerdos = m.mod.acuerdos
	var c := SuspensionAcuerdos.cfg(ac)
	_semanas(m, 6)
	_check((ac._st().get("sus", {}) as Dictionary).is_empty() and not m.estado.extra.has("acuerdos"), "sin roces no pasa nada ni se guarda nada")
	m.mod.mundo.sumar_relacion("CHN", -float(c["caida_max"]) + 1.5)
	_semanas(m, 5)
	_check(SuspensionAcuerdos.situacion(ac, "china").is_empty(), "un roce chico no basta")
	m.mod.mundo.sumar_relacion("CHN", -3.0)
	_check(_hasta(m, "china", "aviso", 5), "al caer %s puntos avisan" % c["caida_max"])
	_check(SuspensionAcuerdos.situacion(ac, "hong_kong").is_empty(), "el mismo país reclama una sola vez")
	_check(PanelTension.linea(m).size() > 0, "la asistente lo cuenta")
	_check(ac.efecto_semanal()["inversion"] == 0.0 and bool(ac.verificar("modernizar", "china", "digital")["ok"]), "mientras avisan sigue rigiendo")
	var antes := float(m.estado.aprobacion_regional["antofagasta"])
	SuspensionAcuerdos._suspender(ac, "china", false)
	_check(absf(antes - float(m.estado.aprobacion_regional["antofagasta"]) - SuspensionAcuerdos.golpe(ac, "china")) < 0.01, "la región que le vende pierde lo que dice la hoja")
	_check(float(ac.efecto_semanal()["inversion"]) < 0.0 and float(ac.efecto_semanal()["inversion"]) >= -float(datos["leyes"]["acuerdos"]["tope_semanal"]["inversion"]), "la economía lo siente, con tope")
	_check(String(ac.verificar("modernizar", "china", "digital")["razon"]) == "acuerdo_suspendido", "suspendido no se moderniza")
	m.mod.mundo.sumar_relacion("CHN", 12.0)
	_semanas(m, 5)
	_check(SuspensionAcuerdos.situacion(ac, "china").is_empty() and ac.efecto_semanal()["inversion"] == 0.0, "si la relación mejora por otro lado, vuelve solo")
	var n := _gob(datos)
	n.mod.mundo.sumar_relacion("USA", -20.0)
	_check(_hasta(n, "eeuu", "aviso", 5), "EE. UU. avisa")
	var t0 := n.eventos.semana_abs()
	n.mod.mundo.sumar_relacion("USA", 9.0)  # mejoró, pero no lo suficiente: la hoja dice cuánto falta
	var baja := SuspensionAcuerdos.caida(n.mod.acuerdos, "eeuu")
	_check(PanelTension.estado_corto(n, "eeuu").contains(" %d o más" % ceili(baja - float(c["caida_vuelve"]))), "la hoja dice cuánto debe subir: %s" % PanelTension.estado_corto(n, "eeuu"))
	_check(_hasta(n, "eeuu", "suspendido", 16) and n.eventos.semana_abs() - t0 >= int(c["aviso_semanas"]), "sin respuesta lo suspenden, y no antes del plazo")
	var v := _aviso(datos, "eeuu", "USA", 20.0)  # el aviso quedó de un gobierno anterior: el plazo parte de nuevo
	v.estado.extra["acuerdos"]["sus"]["eeuu"]["t"] = v.eventos.semana_abs() - 200
	while posmod(v.eventos.semana_abs(), int(c["cada_semanas"])) != 0:
		v.estado.turno_actual += 1
	SuspensionAcuerdos.semana(v.mod.acuerdos)
	_check(String(SuspensionAcuerdos.situacion(v.mod.acuerdos, "eeuu")["f"]) == "aviso" and PanelTension.quedan(v, "eeuu") == int(c["aviso_semanas"]), "un aviso viejo no suspende de golpe")
	var h := _gob(datos)
	h.estado.partido["escenario"] = {"calendario": {"inicio_mandato": "1938-12-24"}}
	h.mod.mundo.sumar_relacion("USA", -20.0)
	for i in 5:
		SuspensionAcuerdos.semana(h.mod.acuerdos)
		h.estado.turno_actual += 1
	_check(not bool(SuspensionAcuerdos.verificar(h.mod.acuerdos, "dejar", "china")["ok"]), "en otra época no se deja un acuerdo de hoy")
	_check(not h.estado.extra.has("acuerdos"), "en otra época no hay acuerdos de hoy que suspender")


func _aviso(datos: Dictionary, id: String, iso: String, baja: float) -> MotorTurno:
	var m := _gob(datos)
	m.mod.mundo.sumar_relacion(iso, -baja)
	_check(_hasta(m, id, "aviso", 5), "%s avisa" % id)
	m.estado.pa_actual = 5
	m.estado.indicadores["capital"] = 50.0
	return m


func _respuestas(datos: Dictionary) -> void:
	for op in ["delegacion", "ceder", "firme"]:
		var m := _aviso(datos, "brasil", "BRA", 14.0)
		var ac: MotorAcuerdos = m.mod.acuerdos
		var p := SuspensionAcuerdos.prever(ac, "brasil", op)
		var rel := m.mod.mundo.relacion("BRA")
		var pa := m.estado.pa_actual
		var cap := m.estado.ind("capital")
		var bio := float(m.estado.aprobacion_regional["biobio"])
		var ap := m.estado.ind("aprobacion")
		var h0 := m.estado.calcular_huella()
		_check(not bool(SuspensionAcuerdos.hacer(ac, "responder", "japon", op)["ok"]) and not bool(SuspensionAcuerdos.hacer(ac, "responder", "brasil", "nada")["ok"]) and m.estado.calcular_huella() == h0, "lo inválido no cambia nada")
		var r := SuspensionAcuerdos.hacer(ac, "responder", "brasil", op)
		_check(bool(r["ok"]) and is_equal_approx(m.mod.mundo.relacion("BRA") - rel, float(p["relacion"])) and pa - m.estado.pa_actual == int(p["movimientos"]) and is_equal_approx(cap - m.estado.ind("capital"), float(p["capital"])), "%s: pasa lo que se anunció" % op)
		_check((String(SuspensionAcuerdos.situacion(ac, "brasil").get("f", "")) == "suspendido") == (op == "firme") and bool(p["vuelve"]) == SuspensionAcuerdos.situacion(ac, "brasil").is_empty(), "%s: queda como se anunció" % op)
		_check(op != "firme" or (float(p["aprobacion"]) > 0.0 and m.estado.ind("aprobacion") - ap <= float(p["aprobacion"])), "firme: el aplauso no pasa de lo anunciado")
		if op == "ceder":
			_check(float(m.estado.aprobacion_regional["biobio"]) < bio - 0.9, "ceder lo pagan las regiones que compiten")
		if op == "firme":
			_check(SuspensionAcuerdos.opciones(ac, "brasil").size() == 2, "ya suspendido, plantarse no es opción")
	var b := _aviso(datos, "bolivia", "BOL", 200.0)  # la relación ya está en cero: la hoja no promete una subida que no ocurre
	_check(b.mod.mundo.relacion("BOL") == 0.0 and is_zero_approx(float(SuspensionAcuerdos.prever(b.mod.acuerdos, "bolivia", "delegacion")["relacion"])), "bajo cero, la delegación no promete puntos")
	var hk := _aviso(datos, "china", "CHN", 14.0)
	SuspensionAcuerdos._suspender(hk.mod.acuerdos, "china", false)
	SuspensionAcuerdos._suspender(hk.mod.acuerdos, "hong_kong", false)
	SuspensionAcuerdos.hacer(hk.mod.acuerdos, "responder", "china", "ceder")
	_check(SuspensionAcuerdos.situacion(hk.mod.acuerdos, "china").is_empty() and SuspensionAcuerdos.situacion(hk.mod.acuerdos, "hong_kong").is_empty(), "arreglarse con China arregla los dos acuerdos")
	var g := _aviso(datos, "eeuu", "USA", 30.0)  # muy bajo: una delegación no basta y hay que esperar para insistir
	SuspensionAcuerdos.hacer(g.mod.acuerdos, "responder", "eeuu", "delegacion")
	var v := SuspensionAcuerdos.verificar(g.mod.acuerdos, "responder", "eeuu", "ceder")
	SuspensionAcuerdos.hacer(g.mod.acuerdos, "dejar", "eeuu")
	_check(String(SuspensionAcuerdos.verificar(g.mod.acuerdos, "responder", "eeuu", "ceder").get("razon", "")) == "acuerdo_recien_dejado", "dejarlo no se salta la espera")
	_check(String(v.get("razon", "")) == "acuerdo_respuesta_reciente" and int(v["semanas"]) == 4 and Razones.TEXTOS.has(String(v["razon"])), "no se puede insistir la misma semana")
	g.estado.pa_actual = 0
	_semanas(g, 4)
	g.estado.pa_actual = 0
	_check(String(SuspensionAcuerdos.verificar(g.mod.acuerdos, "responder", "eeuu", "delegacion")["razon"]) == "pa_insuficiente", "la delegación cuesta un movimiento")


func _dejar(datos: Dictionary) -> void:
	var m := _gob(datos)
	var ac: MotorAcuerdos = m.mod.acuerdos
	m.estado.pa_actual = 9
	m.estado.indicadores["capital"] = 80.0
	var ap := m.estado.ind("aprobacion")
	for i in 3:  # dejar y reabrir en ciclo no regala aprobación
		m.estado.pa_actual = 9
		_check(bool(SuspensionAcuerdos.hacer(ac, "dejar", "brasil")["ok"]) and bool(SuspensionAcuerdos.situacion(ac, "brasil")["propia"]), "se puede dejar un acuerdo")
		_check(String(SuspensionAcuerdos.verificar(ac, "dejar", "brasil")["razon"]) == "acuerdo_suspendido", "no se deja dos veces")
		SuspensionAcuerdos.semana(ac)
		_check(SuspensionAcuerdos.suspendido(ac, "brasil"), "lo que dejaste no vuelve solo")
		_check(String(SuspensionAcuerdos.hacer(ac, "responder", "brasil", "ceder").get("razon", "")) == "acuerdo_recien_dejado", "salir y ceder en la misma semana no sube la relación")
		(ac._st_rw()["sus"]["brasil"] as Dictionary)["resp"] -= int(SuspensionAcuerdos.cfg(ac)["espera_respuesta"])  # pasa la espera
		_check(bool(SuspensionAcuerdos.prever(ac, "brasil", "delegacion")["vuelve"]) and bool(SuspensionAcuerdos.hacer(ac, "responder", "brasil", "delegacion")["ok"]) and not SuspensionAcuerdos.suspendido(ac, "brasil"), "una delegación lo reabre")
	_check(m.estado.ind("aprobacion") < ap, "el ciclo deja menos aprobación (%.2f a %.2f)" % [ap, m.estado.ind("aprobacion")])
	_check(not bool(SuspensionAcuerdos.verificar(ac, "dejar", "tlc_filipinas")["ok"]), "no se deja lo que no se firmó")


func _cadena(datos: Dictionary) -> void:
	## Lo que anuncia la hoja es lo que pasa, región por región, y pelearse con un bloque entero para plantarse ante todos no regala aprobación.
	var m := _gob(datos)
	var ac: MotorAcuerdos = m.mod.acuerdos
	m.estado.pa_actual = 9
	var p := SuspensionAcuerdos.prever_dejar(ac, "mercosur")
	var antes: Dictionary = m.estado.aprobacion_regional.duplicate()
	var rel := {}
	for iso in ac.acuerdo("mercosur")["socios"]:
		rel[iso] = m.mod.mundo.relacion(String(iso))
	SuspensionAcuerdos.hacer(ac, "dejar", "mercosur")
	for iso in rel:
		_check(is_equal_approx(m.mod.mundo.relacion(String(iso)) - float(rel[iso]), float(p["relacion"])), "la relación baja con cada socio (%s)" % iso)
	for r in p["regiones"]["gana"]:
		_check(absf(float(antes[r]) - float(m.estado.aprobacion_regional[r]) - float(p["golpe"])) < 0.02, "%s pierde lo anunciado" % r)
	for r in p["regiones"]["cede"]:
		_check(absf(float(m.estado.aprobacion_regional[r]) - float(antes[r]) - float(p["sube"])) < 0.02 and float(p["sube"]) > 0.05, "%s gana lo anunciado" % r)
	antes = m.estado.aprobacion_regional.duplicate()
	var rinde := m.fx.rendimiento()
	SuspensionAcuerdos._volver(ac, "mercosur")
	for r in p["regiones"]["gana"]:
		_check(absf(float(m.estado.aprobacion_regional[r]) - float(antes[r]) - float(p["golpe"]) * 0.5 * rinde) < 0.02, "%s recupera la mitad" % r)
	var n := _gob(datos)
	ac = n.mod.acuerdos
	_semanas(n, posmod(-n.eventos.semana_abs(), 4))
	var suma := 0.0
	var firmes := 0
	for ronda in 12:
		n.estado.pa_actual = 9
		n.estado.indicadores["capital"] = 80.0
		for iso in ac.acuerdo("cptpp")["socios"]:  # ya algo fríos: dejar el bloque los lleva a todos al reclamo
			n.mod.mundo.sumar_relacion(String(iso), n.mod.mundo.relacion_base(String(iso)) - n.mod.mundo.relacion(String(iso)) - 4.0)
		var a0 := n.estado.ind("aprobacion")
		SuspensionAcuerdos.hacer(ac, "dejar", "cptpp")
		SuspensionAcuerdos.semana(ac)
		for id in (ac._st()["sus"] as Dictionary).keys():
			firmes += 1 if bool(SuspensionAcuerdos.hacer(ac, "responder", String(id), "firme")["ok"]) else 0
		SuspensionAcuerdos.hacer(ac, "responder", "cptpp", "ceder")
		suma += n.estado.ind("aprobacion") - a0
		n.estado.turno_actual += 4
	_check(firmes > 5 and suma < 0.0, "plantarse en cadena no regala aprobación (%d veces, %.1f puntos)" % [firmes, suma])


func _arrastre(datos: Dictionary) -> void:
	## Dejar un bloque enfría a cada socio: desde una relación normal no tumba lo firmado con ellos; si ya estaba fría, la hoja dice cuáles.
	var m := _gob(datos)
	var ac := m.mod.acuerdos
	_check((SuspensionAcuerdos.prever_dejar(ac, "cptpp")["arrastra"] as Array).is_empty(), "dejar un bloque no arrastra a nadie desde lo normal")
	for iso in ["JPN", "CAN"]:
		m.mod.mundo.sumar_relacion(iso, -4.0)
	var va: Array = SuspensionAcuerdos.prever_dejar(ac, "cptpp")["arrastra"]
	_check(va.size() == 2 and va.has("japon"), "con dos socios fríos avisa de los dos (%s)" % str(va))
	SuspensionAcuerdos.hacer(ac, "dejar", "cptpp")
	_semanas(m, int(datos["leyes"]["acuerdos"]["suspension"]["cada_semanas"]) + 1)
	var tensos: Array = (ac._st()["sus"] as Dictionary).keys().filter(func(x: String) -> bool: return x != "cptpp")
	tensos.sort()
	va.sort()
	_check(tensos == va, "y son justo esos los que quedan en tensión (%s)" % str(tensos))
	var r := SuspensionAcuerdos.prever(ac, "cptpp", "ceder")
	SuspensionAcuerdos.hacer(ac, "responder", "cptpp", "ceder")
	_check((r["levanta"] as Array).size() == 2 and (ac._st()["sus"] as Dictionary).is_empty(), "ceder ante el bloque también los arregla, y lo dice")


func _antiguas(datos: Dictionary) -> void:
	## Una partida empezada antes de esta regla sigue con las suyas: nada se suspende ni se ofrece.
	var m := _gob(datos)
	m.estado.partido[ReglasGuardado.MARCA] = ReglasGuardado.EXTERIOR - 1
	m.mod.mundo.sumar_relacion("BRA", -40.0)
	_semanas(m, 16)
	_check(not m.mod.acuerdos._st().has("sus") and PanelTension.boton(m, "brasil", func(_t: String) -> void: pass) == null and PanelTension.linea_regiones(m, "brasil") == "", "una partida de antes no recibe la regla")
	m.estado.partido.erase(ReglasGuardado.MARCA)
	_check(PanelTension.linea_regiones(m, "brasil") != "", "una de hoy sí")


func _firmar(datos: Dictionary) -> void:
	var m := _gob(datos)
	var ac: MotorAcuerdos = m.mod.acuerdos
	var gana := float(m.estado.aprobacion_regional["antofagasta"])
	var pierde := float(m.estado.aprobacion_regional["biobio"])
	for sem in 400:  # hasta que una negociación de verdad se ratifique
		ac._st_rw()["neg"] = {"id": "cepa_india", "cap": "", "fin": 0, "bono": 1.0}
		ac._cerrar(ac._st()["neg"])
		if ac.vigente("cepa_india"):
			break
		gana = float(m.estado.aprobacion_regional["antofagasta"])
		pierde = float(m.estado.aprobacion_regional["biobio"])
		m.estado.turno_actual += 1
	_check(ac.vigente("cepa_india"), "se ratifica")
	_check(float(m.estado.aprobacion_regional["antofagasta"]) > gana and float(m.estado.aprobacion_regional["biobio"]) < pierde, "firmar uno nuevo tiene ganadores y perdedores")
	var con := float(ac.efecto_semanal()["inversion"])
	SuspensionAcuerdos._suspender(ac, "cepa_india", true)
	_check(con > 0.0 and ac.efecto_semanal()["inversion"] == 0.0, "uno nuevo suspendido deja de empujar, sin restar")


func _replay(datos: Dictionary) -> void:
	var resp: Array[Dictionary] = []
	for q in datos["ideologia"]["preguntas"]:
		resp.append(q["opciones"][1])
	var m: MotorTurno = null
	var rng := RandomNumberGenerator.new()
	for sd in range(6150, 6170):
		rng.seed = sd
		m = Partida.crear(datos, sd, GeneradorPartido.construir_partido("Sus", "SUS", "metropolitana", resp, datos["ideologia"]))
		for _s in range(int(datos["leyes"]["hemiciclo"]["semanas_campana"])):
			Bots.jugar_turno(m, "codicioso", rng)
			m.terminar_turno()
		if Bots.elegir(m, datos, "codicioso", rng) and m.estado.etapa == "gobierno":
			break
	m.mod.trucos.aplicar("movimientos", 4.0)
	m.mod.trucos.aplicar("capital", 10.0)
	_check(bool(SuspensionAcuerdos.hacer(m.mod.acuerdos, "dejar", "japon")["ok"]), "en una partida real se deja uno")
	for i in 5:
		Bots.jugar_turno(m, "codicioso", rng)
		m.terminar_turno()
	m.mod.trucos.aplicar("movimientos", 4.0)
	m.mod.trucos.aplicar("capital", 10.0)
	_check(bool(SuspensionAcuerdos.hacer(m.mod.acuerdos, "responder", "japon", "delegacion")["ok"]), "y se reabre")
	m.terminar_turno()
	var rep := Partida.reproducir(datos, JSON.parse_string(JSON.stringify(m.estado.exportar_guardado(Datos.huella(datos)))))
	_check(rep != null and rep.estado.calcular_huella() == m.estado.calcular_huella(), "al rehacer la partida queda idéntica")


func _hoja(datos: Dictionary, caso: Array) -> void:
	var tam: Vector2i = caso[0]
	var donde := "%dx%d %s ×%s" % [tam.x, tam.y, caso[1], caso[2]]
	Idioma.aplicar(caso[1])
	Ajustes.escala_prueba = caso[2]
	Disposicion.escritorio = tam.x > tam.y
	root.size = tam
	root.content_scale_size = Disposicion.base(tam) if tam.x > tam.y else tam
	var m := _aviso(datos, "brasil", "BRA", 14.0)
	var col := VBoxContainer.new()
	root.add_child(col)
	PanelAcuerdos.crear(col, m, func(_t: String) -> void: pass)
	_check(col.find_child("Responder_brasil", true, false) != null and col.find_child("Dejar_china", true, false) != null and col.find_child("Dejar_brasil", true, false) == null, "%s: la lista ofrece responder o dejar" % donde)
	col.queue_free()
	for dejar in [false, true]:
		var id := "china" if dejar else "brasil"
		var h := PanelTension.crear(m, id, dejar, func(_t: String) -> void: pass)
		root.add_child(h)
		for k in 6:
			await process_frame
		var t := h.get_node("Tarjeta") as Control
		_check(t.position.x >= 0.0 and t.position.x + t.size.x <= h.size.x + 1.0 and t.position.y >= 0.0 and t.position.y + t.size.y <= h.size.y + 1.0, "%s: la hoja cabe (%s en %s)" % [donde, t.get_rect(), h.size])
		_check(h._mano.size() == (1 if dejar else 3), "%s: una carta por respuesta" % donde)
		for k in h._mano.size():
			h._elegir(k)
			await process_frame
			if caso[1] == "en":
				for l: Label in h.find_children("*", "Label", true, false):
					var visto := l.tr(l.text).to_lower()
					for mal in ["relación", "aprobación", "acuerdo", "movimiento", "compiten", " más"]:
						_check(not visto.contains(mal), "%s: en inglés (%s)" % [donde, visto])
		(h.find_child("Jugar", true, false) as Button).pressed.emit()
		await process_frame
		_check(h.find_child("Cerrar", true, false) != null and SuspensionAcuerdos.suspendido(m.mod.acuerdos, id), "%s: jugar la última carta lo suspende y muestra cómo salió" % donde)
		h.queue_free()
		await process_frame
