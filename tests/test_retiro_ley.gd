extends SceneTree
## Retirar un proyecto de ley que va a perder (registro de pendientes n.º 35): sale del trámite sin quedar rechazado (cuatro semanas de espera
## en vez del año del Art. 68), vuelve parte del capital de sus urgencias, los aliados reaccionan según pedían o rechazaban el área, se ve
## en «Proyectos que cayeron», el replay es idéntico, no se repite ni se hace fuera de plazo, y la hoja cabe y se juega a 390 y 1.280 px.

var _fallos := 0


func _check(c: bool, msg: String) -> void:
	if not c:
		_fallos += 1
		print("FALLO RETIRO LEY: ", msg)


func _init() -> void:
	_ir.call_deferred()


func _ir() -> void:
	var datos := Datos.cargar_todo()
	for id in ["silencio", "explicar", "acordar"]:
		_agenda(datos, id)
	_mano(datos)
	_sin_trampas(datos)
	_comision_y_noticia(datos)
	_mano_contra_votos(datos)
	_replay(datos)
	_aviso(datos)
	for tam: Vector2i in [Vector2i(390, 693), Vector2i(390, 844), Vector2i(1280, 720)]:
		for idioma in ["es", "en"]:
			await _hoja(datos, tam, idioma)
	Idioma.aplicar("es")
	Disposicion.escritorio = false
	print("RETIRO LEY OK" if _fallos == 0 else "RETIRO LEY: %d fallos" % _fallos)
	quit(1 if _fallos > 0 else 0)


func _gob(datos: Dictionary) -> MotorTurno:
	var m := AyudaV2.gobierno(datos, 11)
	for i in range(3):
		_semana(m)
	return m


func _semana(m: MotorTurno) -> void:
	for k in ["aprobacion", "cohesion", "capital", "fiscal"]:
		m.estado.indicadores[k] = maxf(m.estado.ind(k), 50.0)
	m.terminar_turno()


func _presentar(m: MotorTurno, urgencia: String) -> String:
	## Presenta el primer proyecto del catálogo que se pueda, de un área que un partido pida y otro rechace.
	m.estado.pa_actual = 10
	var pide := {}
	var rechaza := {}
	for pid in m.coalicion.partidos:
		for k in m.coalicion.partidos[pid]["categorias_pedidas"]:
			pide[k] = true
		for k in m.coalicion.partidos[pid]["categorias_rechazadas"]:
			rechaza[k] = true
	for e in m.agenda.agenda_catalogo():
		var cid := String(e["carta_id"])
		if pide.has(e["categoria"]) and rechaza.has(e["categoria"]) and bool(m.agenda.presentar(cid, urgencia).get("ok", false)):
			return cid
	return ""


func _agenda(datos: Dictionary, id: String) -> void:
	var m := _gob(datos)
	var cid := _presentar(m, "suma")
	_check(cid != "", "hay un proyecto que presentar")
	_semana(m)
	if not bool(m.mod.tabla.verificar("retirar", cid, "")["ok"]):
		_check(false, "%s: el proyecto recién ingresado se puede retirar" % id)
		return
	var cat := String(m._cartas_por_id[cid]["categoria"])
	var aliado_pide := ""
	var aliado_rechaza := ""
	for pid in m.coalicion.partidos:  # un aliado que pide el área y otro que la rechaza, para mirar las dos reacciones
		if aliado_pide == "" and m.coalicion.partidos[pid]["categorias_pedidas"].has(cat):
			aliado_pide = pid
		elif aliado_rechaza == "" and m.coalicion.partidos[pid]["categorias_rechazadas"].has(cat):
			aliado_rechaza = pid
	m.estado.coalicion.clear()
	for pid in [aliado_pide, aliado_rechaza]:
		if pid != "":
			m.coalicion.unirse(pid)
	m.estado.pa_actual = 3
	var o := RetiroLey.opcion(m.mod.tabla, id)
	var p := RetiroLey.prever(m, cid, id)
	var urg := float(m.agenda.urgencia("suma")["costo_capital"])
	_check(is_equal_approx(float(p["capital"]), urg * float(o["devuelve"])), "%s: vuelve %.2f del capital de la urgencia (%.2f)" % [id, float(p["capital"]), urg])
	var antes := {"sat": {}, "capital": m.estado.ind("capital"), "ap": m.estado.ind("aprobacion"), "huella": m.estado.calcular_huella()}
	for pid in m.estado.coalicion:
		antes["sat"][pid] = float(m.estado.coalicion[pid]["satisfaccion"])
	_check(RetiroLey.prever(m, cid, id) == p and m.estado.calcular_huella() == antes["huella"], "%s: mirar no cambia nada" % id)
	var r := m.mod.tabla.decidir("retirar", cid, id)
	_check(bool(r["ok"]), "%s: se retira" % id)
	_check(m.estado.agenda.is_empty() and not m.estado.cartas_ejecutadas.has(cid), "%s: sale del trámite y no cuenta como ley tuya" % id)
	_check(m.estado.pa_actual == 3 - int(o["movimientos"]), "%s: cuesta sus movimientos" % id)
	_check(is_equal_approx(m.estado.ind("capital"), minf(100.0, float(antes["capital"]) + float(p["capital"]))), "%s: capital %.2f, había %.2f" % [id, m.estado.ind("capital"), float(antes["capital"])])
	_check(m.estado.ind("aprobacion") < float(antes["ap"]), "%s: cuesta aprobación" % id)
	if aliado_pide != "":
		_check(is_equal_approx(float(m.estado.coalicion[aliado_pide]["satisfaccion"]), float(antes["sat"][aliado_pide]) + float(o["pide"])), "%s: a quien lo pedía le molesta" % id)
	if aliado_rechaza != "":
		_check(is_equal_approx(float(m.estado.coalicion[aliado_rechaza]["satisfaccion"]), float(antes["sat"][aliado_rechaza]) + float(o["rechaza"])), "%s: a quien no lo quería le gusta" % id)
	_check(m.estado.coalicion.size() == 2, "%s: hay un aliado que lo pedía y otro que no lo quería" % id)
	_check(RegistroLeyes.semanas_espera(m, cid) == int(p["espera"]) and int(p["espera"]) < int(datos["leyes"]["agenda"]["cooldown_rechazo_semanas"]), "%s: espera menos que un rechazo" % id)
	_check(int(p["espera"]) == (2 if id == "acordar" else 4), "%s: vuelve antes si lo acordaste (%d semanas)" % [id, int(p["espera"])])
	_check(String(m.agenda.presentar(cid).get("razon", "")) == "en_espera_tras_rechazo", "%s: no vuelve de inmediato" % id)
	_check(String(m.mod.tabla.decidir("retirar", cid, id).get("razon", "")) == "proyecto_no_en_tramite", "%s: no se retira dos veces" % id)
	var caidas := RegistroLeyes.caidas(m).filter(func(c: Dictionary) -> bool: return String(c["carta_id"]) == cid)
	_check(caidas.size() == 1 and String(caidas[0]["razon"]) == "retirada", "%s: queda entre los proyectos que cayeron, como retirado" % id)
	for i in range(int(p["espera"])):
		_semana(m)
	_check(not m.agenda.en_espera(cid), "%s: tras la espera puede volver" % id)


func _mano(datos: Dictionary) -> void:
	## Una ley jugada desde la mano también se retira, y sin movimientos no se puede explicar.
	var m := _gob(datos)
	var cid := _presentar(m, "inmediata")
	m.estado.agenda.clear()  # la misma ley, pero como si viniera de la mano
	m.estado.proyectos_ley.append({"carta_id": cid, "tipo_ley": "ley_simple", "escala": 1.0, "region": "", "origen": "camara", "dia_ingreso": m.estado.dia_actual, "dia_votacion": m.estado.dia_actual + 40})
	_semana(m)
	m.estado.pa_actual = 0
	_check(String(m.mod.tabla.verificar("retirar", cid, "explicar").get("razon", "")) == "pa_insuficiente", "explicarlo pide un movimiento")
	_check(not bool(m.mod.tabla.verificar("retirar", cid, "inventada")["ok"]), "una manera que no existe no se juega")
	_check(bool(m.mod.tabla.decidir("retirar", cid, "silencio")["ok"]) and m.estado.proyectos_ley.is_empty(), "una ley de la mano también se retira")


func _sin_trampas(datos: Dictionary) -> void:
	## Ni capital infinito, ni atajo para el año del Art. 68, ni aliados contentos por presentar y retirar en ciclo.
	var m := _gob(datos)
	var cid := _presentar(m, "inmediata")
	_semana(m)
	_check(RetiroLey.pagado(m, cid) > 0.0, "la discusión inmediata se pagó")
	m.mod.tabla.decidir("retirar", cid, "silencio")
	m.estado.registrar_accion("carta", {"id": cid, "costo": 2, "ministro": "", "region": "", "delegada": false})  # la misma ley, ahora desde la mano: no se le puso urgencia
	_check(RetiroLey.pagado(m, cid) == 0.0, "jugarla desde la mano parte la cuenta de cero")
	m.estado.registrar_accion("reingresar", {"id": cid, "urgencia": "suma", "costo": 1})
	_check(is_equal_approx(RetiroLey.pagado(m, cid), float(m.agenda.urgencia("suma")["costo_capital"]) * float(datos["leyes"]["agenda"]["reingreso_reducido"]["factor_costo"])), "la versión reducida cuenta lo que costó")
	var r := _gob(datos)
	var c2 := _presentar(r, "simple")
	r.agenda._rechazar(r.estado.agenda[0], {}, {"recurso": false})
	r.estado.agenda.clear()
	var falta := RegistroLeyes.semanas_espera(r, c2)
	r.estado.pa_actual = 10
	_check(falta == int(datos["leyes"]["agenda"]["semanas_art68_origen"]) and bool(r.agenda.reingresar_reducida(c2).get("ok", false)), "rechazada en su cámara de origen, vuelve reducida")
	_semana(r)
	_check(bool(r.mod.tabla.decidir("retirar", c2, "silencio").get("ok", false)) and RegistroLeyes.semanas_espera(r, c2) == falta - 1, "retirar la reducida no borra el año del Art. 68 (%d)" % RegistroLeyes.semanas_espera(r, c2))
	var q := _gob(datos)  # rechazada en la cámara revisora: la espera corta, no el año; y en otro gobierno la espera sigue
	var c4 := _presentar(q, "simple")
	q.agenda.liberar_rechazada(c4, false)
	q.estado.agenda.clear()
	q.estado.pa_actual = 10
	q.agenda.reingresar_reducida(c4)
	q.estado.registro_acciones.clear()  # como al pasar a otro gobierno: la espera no depende del registro
	_semana(q)
	var corta := int(datos["leyes"]["agenda"]["cooldown_rechazo_semanas"]) - 1
	var x4 := q.mod.tabla._buscar(c4)
	var sin_bono: Dictionary = (x4["p"] as Dictionary).duplicate(true)
	sin_bono.erase("recargo_extra")
	q.estado.indicadores["cohesion"] = 40.0
	for cap in range(100, -1, -5):
		q.estado.indicadores["capital"] = float(cap)
		if q.agenda.prob_hoy(sin_bono, true) < 0.9:
			break
	_check(q.agenda.prob_hoy(x4["p"], true) > q.agenda.prob_hoy(sin_bono, true), "el bono de la versión reducida cuenta en la probabilidad")
	_check(int(RetiroLey.prever(q, c4, "silencio")["espera"]) == maxi(corta, 4), "rechazada en la revisora: quedan %d semanas (%d)" % [corta, int(RetiroLey.prever(q, c4, "silencio")["espera"])])
	q.mod.movil._retirar(q, c4)
	_check(RegistroLeyes.semanas_espera(q, c4) == corta, "si la retira una movilización tampoco se borra la espera (%d)" % RegistroLeyes.semanas_espera(q, c4))
	r.estado.registrar_accion("votacion", {"carta": c2, "aprobada": false})
	_check(RetiroLey.pagado(r, c2) == 0.0, "tras una votación la cuenta parte de cero")
	_check(not RetiroLey.fue_retirada(r, c2), "una reducida retirada venía de un rechazo")
	var co: Dictionary = datos["leyes"]["coalicion"]
	for o in RetiroLey.cfg(m.mod.tabla)["opciones"]:
		_check(float(co["bono_carta_afin"]) + float(o["pide"]) <= 0.0 and float(o["rechaza"]) - float(co["penal_carta_rechazada"]) <= 0.0, "%s: presentar y retirar no deja aliados más contentos" % o["id"])
	m.estado.coalicion.clear()
	m.estado.pa_actual = 10
	var c3 := _presentar(m, "simple")
	_semana(m)
	m.estado.coalicion.clear()
	_check(String(m.mod.tabla.verificar("retirar", c3, "acordar").get("razon", "")) == "retiro_sin_aliados", "sin coalición no hay con quién acordarlo")


func _mano_contra_votos(datos: Dictionary) -> void:
	## Lo que dice la hoja de una ley de la mano es lo que pasa al votarla.
	var m := _gob(datos)
	var tipo := "ley_simple"
	var p := {"carta_id": "", "tipo_ley": tipo, "neg": {}}
	var peor := 0.0
	for coh in [60.0, 45.0, 35.0]:
		for cap in [80.0, 50.0, 30.0]:
			m.estado.indicadores["cohesion"] = coh
			m.estado.indicadores["capital"] = cap
			var si := 0
			for i in 400:
				si += 1 if bool(m.legal.votar(m.estado, tipo)["aprobada"]) else 0
			var tc := m.agenda._prob_tc(tipo)
			peor = maxf(peor, absf(m.agenda.prob_hoy(p, false) - tc * float(si) / 400.0))
	_check(peor < 0.09, "la probabilidad de la mano calza con 400 votaciones (peor diferencia %.2f)" % peor)


func _comision_y_noticia(datos: Dictionary) -> void:
	## La probabilidad cuenta el informe de la comisión, la bancada que lo trababa lo agradece, el silencio es noticia y los botones están.
	var m := _gob(datos)
	var cid := _presentar(m, "simple")
	_semana(m)
	m.estado.pa_actual = 5
	m.estado.indicadores["capital"] = 60.0
	_check(bool(m.mod.tabla.decidir("urgencia", cid, "suma").get("ok", false)) and is_equal_approx(RetiroLey.pagado(m, cid), float(m.agenda.urgencia("suma")["costo_capital"])), "cuenta la urgencia puesta desde la Tabla")
	var en: Dictionary = m.mod.tabla._st()["p"][cid]
	en["inf"] = "fav"
	m.estado.indicadores["cohesion"] = 40.0
	for x in range(100, -1, -5):  # baja el apoyo hasta que la votación quede en duda
		m.estado.indicadores["capital"] = float(x)
		if RetiroLey.prob(m, cid) < 0.98:
			break
	var antes := RetiroLey.prob(m, cid)
	for pid in m.coalicion.partidos:
		en["b"] = pid
		break
	en["inf"] = "desf"
	en["h"] = 1.0
	_check(RetiroLey.prob(m, cid) < antes, "un informe en contra baja la probabilidad (%.2f a %.2f)" % [antes, RetiroLey.prob(m, cid)])
	_check(is_equal_approx(float(m.agenda.en_tramite()[0]["prob_aprobacion"]), RetiroLey.prob(m, cid)), "la agenda y la hoja dicen la misma probabilidad")
	var col := PanelAgenda.tramite(m)
	_check((col.find_child("Retirar_" + cid, true, false) != null) == (RetiroLey.prob(m, cid) < PanelAgenda.OFRECE_RETIRAR), "la agenda ofrece retirar el que va mal")
	col.free()
	var t := PanelTabla.crear(m, Callable())
	root.add_child(t)
	_check(t.find_child("Retirar_" + cid, true, false) != null, "la Tabla ofrece retirarlo siempre")
	t.queue_free()
	var ini := float(m.mod.bancadas.cfg()["confianza_inicial"])
	var conf := float((m.mod.bancadas._st()["b"] as Dictionary).get(en["b"], {"conf": ini})["conf"])
	var quien := String(en["b"])
	_check(bool(RetiroLey.prever(m, cid, "silencio")["noticia"]) and bool(m.mod.tabla.decidir("retirar", cid, "silencio").get("ok", false)), "retirarlo en silencio avisa que será noticia")
	_check(float((m.mod.bancadas._st()["b"] as Dictionary)[quien]["conf"]) > conf, "la bancada que lo trababa lo agradece")
	_check(String((m.estado.registro_acciones[-1]["detalle"] as Dictionary).get("prensa", "")) != "", "y sale en la prensa")
	_check(RetiroLey.fue_retirada(m, cid), "se sabe que la retiraste y no que la rechazaron")
	var pl: MotorPlebiscito = m.mod.plebiscito
	for x in m._cartas_por_id:  # una reforma que sí podría ir a plebiscito tras un rechazo
		var tp := pl._tipo_de(m._cartas_por_id[x])
		if tp in ["", "consulta"] or m.agenda.en_espera(String(x)):
			continue
		m.estado.agenda_rechazos[x] = 99999
		var con := pl.candidatos().any(func(c: Dictionary) -> bool: return String(c["carta_id"]) == String(x))
		m.estado.registrar_accion("tabla", {"accion": "retirar", "carta": x, "opcion": "silencio"})
		_check(con and not pl.candidatos().any(func(c: Dictionary) -> bool: return String(c["carta_id"]) == String(x)), "una reforma que retiraste no figura como rechazada en el plebiscito")
		break


func _replay(datos: Dictionary) -> void:
	## Partida jugada de verdad (campaña, elección y gobierno) que retira proyectos de las tres maneras: el guardado se reproduce idéntico.
	var resp: Array[Dictionary] = []
	for pr in datos["ideologia"]["preguntas"]:
		resp.append(pr["opciones"][0])
	var rng := RandomNumberGenerator.new()
	var m: MotorTurno = null
	for semilla in range(7700, 7720):
		rng.seed = semilla
		var x := Partida.crear(datos, semilla, GeneradorPartido.construir_partido("Ret", "RET", "metropolitana", resp, datos["ideologia"]))
		Bots.jugar_previa(x)
		for _s in range(int(datos["leyes"]["hemiciclo"]["semanas_campana"])):
			Bots.jugar_turno(x, "codicioso", rng)
			x.terminar_turno()
		if Bots.elegir(x, datos, "codicioso", rng) and x.estado.etapa == "gobierno":
			m = x
			break
	_check(m != null, "llega al gobierno para el replay")
	if m == null:
		return
	var maneras := ["silencio", "explicar", "acordar"]
	var n := 0
	for _i in range(60):
		if m.estado.etapa != "gobierno" or n >= 6:
			break
		var hubo := false
		for x in m.mod.tabla.en_comision():
			for k in range(3):  # sin aliados no se puede acordar: prueba con la siguiente
				if not hubo and bool(m.mod.tabla.decidir("retirar", String(x["carta_id"]), maneras[(n + k) % 3])["ok"]):
					n += 1
					hubo = true
		Bots.jugar_turno(m, "codicioso", rng)
		m.terminar_turno()
	_check(n >= 3, "la partida retiró proyectos (%d)" % n)
	var g: Dictionary = JSON.parse_string(JSON.stringify(m.estado.exportar_guardado(Datos.huella(datos))))
	_check(ValidarGuardado.guardado_valido(g), "el guardado es válido")
	var re := Partida.reproducir(datos, g)
	_check(re != null and re.estado.calcular_huella() == m.estado.calcular_huella(), "el replay da la misma partida")


func _aviso(datos: Dictionary) -> void:
	## La asistente avisa cuando el proyecto que se vota esta semana va a perder.
	var m := _gob(datos)
	var cid := _presentar(m, "simple")
	_semana(m)
	m.estado.agenda[0]["dia_etapa_fin"] = m.estado.dia_actual + 1
	m.mod.tabla._st()["p"][cid]["cong"] = false
	var cfg: Dictionary = RetiroLey.cfg(m.mod.tabla)
	var pr := RetiroLey.prob(m, cid)
	var original := float(cfg["aviso_prob"])
	cfg["aviso_prob"] = pr + 0.01
	_check(String(AvisosTabla.linea(m).get("texto", "")).contains("puedes retirarlo"), "la asistente avisa si va a perder (%s)" % AvisosTabla.linea(m))
	cfg["aviso_prob"] = pr - 0.01
	_check(not String(AvisosTabla.linea(m).get("texto", "")).contains("puedes retirarlo"), "y no avisa si tiene votos")
	cfg["aviso_prob"] = original


func _hoja(datos: Dictionary, tam: Vector2i, idioma: String) -> void:
	Idioma.aplicar(idioma)
	Disposicion.escritorio = tam.x > 700
	root.content_scale_size = Disposicion.base(tam) if tam.x > tam.y else tam
	root.size = tam
	var m := _gob(datos)
	var cid := _presentar(m, "suma")
	_semana(m)
	m.estado.pa_actual = 3
	var donde := "%s %s" % [tam, idioma]
	var avisos := [""]
	var h := PanelRetiro.crear(m, cid, func(t: String) -> void: avisos[0] = t)
	root.add_child(h)
	await _cuadros(4)
	var cartas := h.find_children("CartaOpcion*", "", true, false)
	_check(cartas.size() == 3, "%s: tres cartas (%d)" % [donde, cartas.size()])
	for c: Control in h.find_children("*", "Control", true, false):
		if c.is_visible_in_tree() and c.size.x > 0.0:
			_check(c.get_global_rect().end.x <= h.size.x + 1.0 and c.get_global_rect().position.x >= -1.0, "%s: «%s» se sale por el lado" % [donde, c.name])
	(h.find_child("Opcion1", true, false) as Button).pressed.emit()
	await _cuadros(2)
	var jugar: Button = h.find_child("Jugar", true, false)
	_check(not jugar.disabled and jugar.size.y >= 44.0, "%s: la carta elegida se puede jugar" % donde)
	_check(m.estado.agenda.size() == 1, "%s: elegir no retira nada" % donde)
	if idioma == "en":
		for l: Control in h.find_children("*", "Label", true, false):
			var t := " %s " % Idioma.t(String(l.get("text"))).to_lower()
			_check(not (t.contains(" retir") or t.contains(" semanas") or t.contains(" aliados") or t.contains(" proyecto")), "%s: quedó en español «%s»" % [donde, t.left(70)])
	jugar.pressed.emit()
	await _cuadros(2)
	_check(m.estado.agenda.is_empty() and h.find_child("Cerrar", true, false) != null, "%s: jugarla lo retira y cuenta cómo quedó" % donde)
	(h.find_child("Cerrar", true, false) as Button).pressed.emit()
	await _cuadros(2)
	_check(avisos[0] != "", "%s: al cerrar avisa a la pantalla" % donde)


func _cuadros(n: int) -> void:
	for i in range(n):
		await process_frame
