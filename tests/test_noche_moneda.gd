extends SceneTree
## La Moneda de noche (ronda 18, 23-dic-2026; idea 4 del dueño: «escenas cortas con tu familia, tu asesor o un ministro que duda, que
## cambian su lealtad»): (a) datos: al menos 30 escenas con 2 o 3 respuestas y sus textos en español e inglés; (b) la escena aparece cada
## `cada_semanas` en gobierno, no es un evento de pantalla y se apaga en las épocas históricas; (c) cada respuesta cambia la lealtad del
## ministro, la cercanía de la familia, la confianza del jefe de gabinete o el desvelo; (d) las escenas urgentes y las de un protagonista
## concreto llegan cuando su situación se da; (e) se recuerdan: escena en cola, promesas cumplidas y rotas, filtración, agotamiento, la
## familia en la prensa, la memoria del ministro; (f) la información que trae; (g) replay idéntico; (h) la hoja a 390 y 1280 px.

var _fallos := 0


func _check(c: bool, msg: String) -> void:
	if not c:
		print("FALLO NOCHE: ", msg)
		_fallos += 1


func _init() -> void:
	var datos := Datos.cargar_todo()
	_datos(datos)
	_ritmo(datos)
	_efectos(datos)
	_urgentes(datos)
	_secuelas(datos)
	_info(datos)
	_replay(datos)
	await _interfaz(datos)
	print("test_noche_moneda: ", "OK" if _fallos == 0 else "%d fallos" % _fallos)
	quit(1 if _fallos > 0 else 0)


func _gob(datos: Dictionary, semilla: int, hasta_turno: int) -> MotorTurno:
	var m := AyudaV2.gobierno(datos, semilla)
	m.mod.agendas.cargar(datos["elenco_ampliado"])
	while m.estado.turno_actual < hasta_turno and m.estado.etapa == "gobierno":
		_avanzar(m)
	return m


func _avanzar(m: MotorTurno) -> void:
	for k in ["aprobacion", "cohesion", "capital", "fiscal"]:
		m.estado.indicadores[k] = maxf(m.estado.ind(k), 50.0)
	m.terminar_turno()


func _poner(m: MotorTurno, esc: String, pj: String) -> void:
	## Deja ofrecida esta semana la escena `esc` con `pj` (como si el amanecer la hubiera elegido).
	var n := m.mod.noche
	var st := n._st()
	var sem := m.eventos.semana_abs()
	st["ult"] = sem
	st["resp"] = -1
	n._cache = {"k": "%d:%d" % [int(st["ciclo"]), sem], "of": {"sem": sem, "esc": esc, "pj": pj}}


func _datos(datos: Dictionary) -> void:
	var c: Dictionary = datos["leyes"]["noche_moneda"]
	var esc: Array = c["escenas"]
	_check(esc.size() >= 30, "al menos 30 escenas (%d)" % esc.size())
	var es: Dictionary = FichasPersonajes.lineas_es()["noche"]["escenas"]
	var en: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/i18n/en/lineas_personajes.json"))["textos"]
	var hechos: Dictionary = datos["leyes"]["personajes_profundidad"]["hechos"]
	var memoria: Dictionary = FichasPersonajes.lineas_es()["memoria"]
	var grupos := {}
	for e in esc:
		var id := String(e["id"])
		var ops: Array = e["op"]
		_check(ops.size() >= 2 and ops.size() <= 3, "%s tiene 2 o 3 respuestas" % id)
		_check(es.has(id) and (es[id]["op"] as Array).size() == ops.size() and (es[id]["res"] as Array).size() == ops.size(), "%s tiene sus textos" % id)
		_check(en.has("noche.escenas.%s.texto" % id) and en.has("noche.escenas.%s.op.%d" % [id, ops.size() - 1]), "%s está en inglés" % id)
		grupos[NocheEscenas.grupo(String(e["quien"]))] = true
		for o in ops:
			if o.has("hecho"):
				_check(hechos.has(String(o["hecho"])) and memoria.has(String(o["hecho"])), "%s: el hecho %s existe y se recuerda" % [id, o["hecho"]])
			if o.has("sigue"):
				_check(not datos["leyes"]["noche_moneda"]["escenas"].filter(func(x: Dictionary) -> bool: return String(x["id"]) == String(o["sigue"]["esc"])).is_empty(), "%s sigue con una escena que existe" % id)
	_check(grupos.size() == 3, "hay escenas de familia, jefe de gabinete y ministros (%s)" % str(grupos.keys()))


func _ritmo(datos: Dictionary) -> void:
	var m := _gob(datos, 801, 1)
	var c := m.mod.noche.cfg()
	var vistas: Array[int] = []
	while m.estado.turno_actual < 40:
		if not m.mod.noche.oferta().is_empty():
			vistas.append(m.estado.turno_actual)
			_check(not m.ultimos_eventos.any(func(ev: Dictionary) -> bool: return String(ev.get("id", "")).begins_with("noche")), "la noche no es un evento de pantalla")
		_avanzar(m)
	_check(not vistas.is_empty() and vistas[0] == int(c["primera_semana"]), "la primera noche llega en la semana %d (%s)" % [int(c["primera_semana"]), str(vistas)])
	var ok := true
	for i in range(1, vistas.size()):
		ok = ok and vistas[i] - vistas[i - 1] >= int(c["cada_semanas"])
	_check(ok and vistas.size() >= 10, "una noche cada %d semanas como mucho (%s)" % [int(c["cada_semanas"]), str(vistas)])
	_check(m.mod.noche.estado()["ult"] != null, "sin responder, la noche pasa sin costo")
	var ep := _gob(datos, 802, 1)
	ep.estado.partido["escenario"] = {"id": "x", "quitar_eventos_reales": true}
	_check(not ep.mod.noche.activo(), "en una época histórica no hay noches (textos de hoy)")


func _efectos(datos: Dictionary) -> void:
	var m := _gob(datos, 811, 4)
	var n := m.mod.noche
	var pr := m.mod.profundidad
	var id := String(m.estado.gabinete[0])
	var l0 := float(pr.estado_de(id, true)["lealtad"])
	_poner(m, "m_molesto", id)
	var r := n.elegir(0)
	_check(bool(r["ok"]), "responde la escena del ministro")
	_check(float(pr.estado_de(id)["lealtad"]) > l0, "escucharle sube su lealtad (%.1f → %.1f)" % [l0, float(pr.estado_de(id)["lealtad"])])
	_check(pr.memoria(id).any(func(x: Dictionary) -> bool: return String(x["tipo"]) == "noche_escucha"), "el ministro recuerda esa noche")
	_check(not bool(n.elegir(0)["ok"]) and String(n.elegir(1)["razon"]) == "noche_sin_escena", "una sola respuesta por noche")
	_check(n.respondida(), "queda respondida esta semana")
	_avanzar(m)
	var c0 := n.cercania("pareja")
	var d0 := n.desvelo()
	_poner(m, "f_cena_fria", "pareja")
	n.elegir(0)
	_check(n.cercania("pareja") > c0 and n.desvelo() < d0, "comer con la pareja la acerca y te hace descansar")
	_avanzar(m)
	var k0 := n.confianza()
	_poner(m, "a_lista", "asesor")
	var ri := n.elegir(0)
	_check(n.confianza() > k0 and not (ri["info"] as Dictionary).is_empty(), "leer la lista sube la confianza del jefe de gabinete y trae información")
	_avanzar(m)
	var dudoso := String(m.estado.gabinete[1])
	var slot := m.gabinete.slot_de(dudoso)
	_poner(m, "m_renuncia", dudoso)
	var rs := n.elegir(2)
	_check(not m.estado.gabinete.has(dudoso) and m.gabinete.de_ministerio(slot) != "", "aceptar la renuncia saca al ministro y asume otro")
	_check(not (rs["sale"] as Dictionary).is_empty(), "el resultado avisa la salida")


func _urgentes(datos: Dictionary) -> void:
	var m := _gob(datos, 821, 4)
	var n := m.mod.noche
	var st := n._st()
	var sem := m.eventos.semana_abs()
	st["fam"]["hijo"] = 10.0
	var of := NocheEscenas.elegir(m, n, st, sem)
	_check(String(of.get("esc", "")) == "f_familia_prensa" and String(of["pj"]) == "hijo", "con la familia lejos, la familia en la prensa va primero (%s)" % str(of))
	st["fam"]["hijo"] = 55.0
	st["conf"] = 10.0
	of = NocheEscenas.elegir(m, n, st, sem)
	_check(String(of.get("esc", "")) == "a_cansado", "con el jefe de gabinete sin confianza, pide hablar (%s)" % str(of))
	st["conf"] = 60.0
	st["desv"] = 90.0
	st["sd"] = sem
	of = NocheEscenas.elegir(m, n, st, sem)
	_check(String(of.get("esc", "")) in ["a_dormir", "f_no_te_reconozco"], "con el desvelo alto te mandan a dormir (%s)" % str(of))
	st["desv"] = 10.0
	m.estado.indicadores["fiscal"] = 5.0
	var ctx := {}
	_check(NocheEscenas.quien(m, n, st, "min:hacienda", sem, ctx) == m.gabinete.de_ministerio("min_hacienda") and NocheEscenas._cumple(m, n, st, "caja_roja", sem, ctx),
		"con la caja en rojo, Hacienda puede venir de noche")
	var bajo := String(m.estado.gabinete[2])
	m.mod.profundidad.estado_de(bajo, true)["lealtad"] = 5.0
	_check(NocheEscenas.quien(m, n, st, "min:dudoso", sem, {}) == bajo, "el que más duda es el de menor lealtad")
	st["ultpj"][bajo] = sem
	_check(NocheEscenas.quien(m, n, st, "min:dudoso", sem, {}) != bajo, "un ministro no vuelve de noche hasta pasadas unas semanas")
	var perdio := String(m.estado.gabinete[3])
	m.mod.profundidad.hecho(perdio, "choque_perdido", "x")
	_check(NocheEscenas.quien(m, n, st, "min:perdio_choque", sem, {}) == perdio, "quien perdió un choque viene después")
	var vistas := {}
	for x in m.mod.noche.cfg()["escenas"]:
		if not bool(x.get("repite", false)):
			vistas[String(x["id"])] = sem
	st["vistas"] = vistas
	st["fam"]["hijo"] = 55.0
	st["desv"] = 10.0
	for _i in range(5):
		of = NocheEscenas.elegir(m, n, st, sem)
		_check(of.is_empty() or n.escena(String(of["esc"])).get("repite", false), "una escena vista no se repite en el mismo gobierno (%s)" % str(of))


func _secuelas(datos: Dictionary) -> void:
	var m := _gob(datos, 831, 4)
	var n := m.mod.noche
	var st := n._st()
	# escena en cola: el domingo prometido llega dos semanas después
	_poner(m, "f_cena_fria", "pareja")
	n.elegir(2)
	st["ult"] = m.eventos.semana_abs()
	for _i in range(2):
		_avanzar(m)
	st["ult"] = -1000
	m.mod.noche.amanecer()
	_check(String(n.oferta().get("esc", "")) == "f_domingo", "el domingo prometido vuelve como escena (%s)" % str(n.oferta()))
	var c0 := n.cercania("pareja")
	n.elegir(1)
	_check(n.cercania("pareja") < c0 and (st["mar"] as Dictionary).has("promesa_rota_casa"), "cancelar el domingo aleja a la pareja y queda anotado")
	# promesa a un ministro: cumplida si haces algo por su área, rota si no
	var a := String(m.estado.gabinete[0])
	var b := String(m.estado.gabinete[1])
	_avanzar(m)
	_poner(m, "m_renuncia", a)
	n.elegir(0)
	_avanzar(m)
	_poner(m, "m_recorte", b)
	n.elegir(1)
	m.mod.profundidad.hecho(a, "presupuesto_alza", "")
	var la := float(m.mod.profundidad.estado_de(a)["lealtad"])
	var lb := float(m.mod.profundidad.estado_de(b)["lealtad"])
	for _i in range(9):
		_avanzar(m)
	var tipos := {}
	for x in m.mod.profundidad.memoria(a) + m.mod.profundidad.memoria(b):
		tipos[String(x["tipo"])] = true
	_check(tipos.has("noche_promesa_cumplida"), "la promesa cumplida se recuerda (%s)" % str(tipos.keys()))
	_check(tipos.has("noche_promesa_rota") and float(m.mod.profundidad.estado_de(b)["lealtad"]) < lb, "la promesa rota baja la lealtad")
	_check(float(m.mod.profundidad.estado_de(a)["lealtad"]) >= la - 3.0, "quien vio cumplida su promesa no pierde lealtad")
	# confidencia al filtrador: sale en la prensa y cuesta aprobación
	var f := String(m.estado.gabinete[2])
	m.mod.profundidad.estado_de(f, true)["rasgo"] = "filtrador"
	_poner(m, "m_filtrador", f)
	n.elegir(0)
	var ap := m.estado.ind("aprobacion")
	var hubo := false
	for _i in range(4):
		m.terminar_turno()
		hubo = hubo or n.secuelas_semana().any(func(x: Dictionary) -> bool: return String(x["k"]) == "filtra")
	_check(hubo, "la confidencia al filtrador sale en la prensa")
	_check(m.estado.registro_acciones.any(func(x: Dictionary) -> bool: return String(x["tipo"]) == "noche" and String(x["detalle"].get("k", "")) == "filtra"), "la filtración queda en el registro")
	# desvelo: seguir trabajando con el desvelo alto termina en un error
	st["desv"] = 95.0
	st["sd"] = m.eventos.semana_abs()
	_poner(m, "a_dormir", "asesor")
	n.elegir(1)
	var err := false
	for _i in range(3):
		_avanzar(m)
		err = err or n.secuelas_semana().any(func(x: Dictionary) -> bool: return String(x["k"]) == "agotamiento")
	_check(err, "ignorar el consejo de dormir termina en un error en la radio")
	# la familia en la prensa: pedirle al hijo que borre su publicación, con la cercanía baja
	st["fam"]["hijo"] = 20.0
	_poner(m, "f_hijo_redes", "hijo")
	n.elegir(1)
	var fp := false
	for _i in range(4):
		_avanzar(m)
		fp = fp or n.secuelas_semana().any(func(x: Dictionary) -> bool: return String(x["k"]) == "familia_prensa")
	_check(fp, "con la familia lejos, el hijo habla con la prensa")
	_check(n.diario().any(func(x: Dictionary) -> bool: return x.has("sec")), "el diario de las noches guarda las secuelas")


func _info(datos: Dictionary) -> void:
	var m := _gob(datos, 841, 8)
	for k in ["lealtad_baja", "rival", "faccion", "choque", "tema", "filtrador"]:
		var i := NocheSecuelas.info(m, k)
		_check(not i.is_empty() and NocheTextos.info_texto(m, i) != "", "la información «%s» tiene texto (%s)" % [k, str(i)])
	var lb := NocheSecuelas.info(m, "lealtad_baja")
	var minimo := 101.0
	for id in m.estado.gabinete:
		minimo = minf(minimo, float(m.mod.profundidad.estado_de(id)["lealtad"]))
	_check(int(lb["v"]) == roundi(minimo), "la lista dice la lealtad más baja del gabinete")
	for e in m.mod.noche.cfg()["escenas"]:
		var pj := "pareja" if NocheEscenas.grupo(String(e["quien"])) == "familia" else ("asesor" if String(e["quien"]) == "asesor" else String(m.estado.gabinete[0]))
		var t := NocheTextos.escena(m, String(e["id"]), pj)
		_check(not String(t["texto"]).contains("{") and not String(t["titulo"]).contains("{"), "%s sin marcadores sin llenar" % e["id"])
		for o in range(t["ops"].size()):
			_check(not NocheTextos.respuesta(m, String(e["id"]), o, pj, NocheSecuelas.info(m, "lealtad_baja")).contains("{"), "%s/%d: respuesta llena" % [e["id"], o])


func _replay(datos: Dictionary) -> void:
	var resp: Array[Dictionary] = []
	for pr in datos["ideologia"]["preguntas"]:
		resp.append(pr["opciones"][0])
	var m: MotorTurno = null
	var rng := RandomNumberGenerator.new()
	for s in range(8800, 8820):
		rng.seed = s
		var x := Partida.crear(datos, s, GeneradorPartido.construir_partido("Noc", "NOC", "metropolitana", resp, datos["ideologia"]))
		Bots.jugar_previa(x)
		for _s in range(int(datos["leyes"]["hemiciclo"]["semanas_campana"])):
			Bots.jugar_turno(x, "humano", rng)
			x.terminar_turno()
		if Bots.elegir(x, datos, "humano", rng) and x.estado.etapa == "gobierno":
			m = x
			break
	_check(m != null, "llega al gobierno para el replay")
	if m == null:
		return
	var hechas := 0
	for _i in range(80):
		if m.estado.etapa != "gobierno":
			break
		var of := m.mod.noche.oferta()
		if not of.is_empty():
			var no := (m.mod.noche.escena(String(of["esc"]))["op"] as Array).size()
			hechas += 1 if bool(m.mod.noche.elegir(hechas % no)["ok"]) else 0
		Bots.jugar_turno(m, "humano", rng)
		m.terminar_turno()
	_check(hechas >= 15, "la partida respondió noches (%d)" % hechas)
	var g: Dictionary = JSON.parse_string(JSON.stringify(m.estado.exportar_guardado(Datos.huella(datos))))
	_check(ValidarGuardado.guardado_valido(g), "el guardado es válido")
	var re := Partida.reproducir(datos, g)
	_check(re != null and re.estado.calcular_huella() == m.estado.calcular_huella(), "el replay con noches es idéntico")
	if re != null:
		_check(str(re.estado.extra.get("noche", {})) == str(m.estado.extra.get("noche", {})), "mismo estado de la noche tras el replay")
		_check(str(re.estado.extra.get("personajes", {})) == str(m.estado.extra.get("personajes", {})), "mismos personajes tras el replay")


func _interfaz(datos: Dictionary) -> void:
	var m := _gob(datos, 851, 4)
	Animo.usar(m)
	for caso in [["m_renuncia", String(m.estado.gabinete[0])], ["f_hijo_acto", "hijo"], ["a_lista", "asesor"]]:
		for tam in [Vector2(390, 844), Vector2(1280, 720)]:
			root.size = Vector2i(tam)
			_poner(m, caso[0], caso[1])
			var p := PanelNoche.crear(m, Callable())
			root.add_child(p)
			await process_frame
			await process_frame
			var t := p.find_child("Tarjeta", true, false) as Control
			_check(t != null and t.get_combined_minimum_size().x <= tam.x, "la hoja de %s cabe en %d px" % [caso[0], int(tam.x)])
			_check(p.find_child("Cara", true, false) is PersonajePixel, "la escena muestra el retrato de %s" % caso[1])
			for b in p.find_children("*", "Button", true, false):
				if (b as Button).visible:
					_check((b as Button).get_combined_minimum_size().y >= 44.0, "botón táctil: %s" % (b as Button).name)
			var ops := p.find_children("Opcion_*", "Button", true, false)
			_check(ops.size() == (m.mod.noche.escena(caso[0])["op"] as Array).size(), "una respuesta por botón en %s" % caso[0])
			for o in ops:
				_check((o as Button).size.x <= tam.x and (o as Button).get_combined_minimum_size().y <= 120.0, "la respuesta %s no se desborda" % (o as Button).name)
			if tam.x > 1000.0:
				(ops[0] as Button).pressed.emit()
				await process_frame
				_check(p.find_child("Burbuja", true, false) != null and p.find_child("Elegiste", true, false) != null, "al responder se ve lo que contesta")
				_check(m.mod.noche.respondida(), "el botón responde la escena")
			p.queue_free()
			await process_frame
	_avanzar(m)
	_check(Despacho.areas(m).any(func(a: Dictionary) -> bool: return String(a["id"]) == "noche"), "el Despacho ofrece la noche")
	_check(not Despacho.frases(m, "noche").is_empty(), "el Despacho tiene frases para la noche")
	Animo.usar(null)
	await process_frame
