extends SceneTree
## El presupuesto extra a Ciencia acelera las investigaciones en curso (n.º 40): cuentan como proyectos de ese ministerio, avanzan lo que se
## anuncia con tope, terminan antes, cancelar borra el avance suelto, sin extra nada cambia, la repetición es idéntica y se ve en pantalla.

const TEC := "clave_unica"

var _fallos := 0


func _init() -> void:
	_c.call_deferred()


func _check(ok: bool, que: String) -> void:
	if not ok:
		_fallos += 1
		print("FALLO CIENCIA: ", que)


func _c() -> void:
	var datos := Datos.cargar_todo()
	_acelera(datos)
	_bordes(datos)
	_sin_caja(datos)
	_varias(datos)
	_replay(datos)
	await _pantalla(datos)
	Idioma.aplicar("es")
	print("CIENCIA %s" % ("OK" if _fallos == 0 else ": %d fallos" % _fallos))
	quit(1 if _fallos > 0 else 0)


func _gob(datos: Dictionary, semilla: int = 31) -> MotorTurno:
	var m := AyudaV2.gobierno(datos, semilla)
	_fondos(m)
	return m


func _fondos(m: MotorTurno) -> void:
	for k in ["fiscal", "capital", "aprobacion", "cohesion"]:
		m.estado.indicadores[k] = maxf(m.estado.ind(k), 70.0)


func _semanas_hasta(datos: Dictionary, nivel: String) -> int:
	## Semanas que tarda la tecnología, con o sin presupuesto extra.
	var m := _gob(datos)
	m.mod.tecnologias.iniciar(TEC)
	if nivel != "":
		_check(bool(m.presupuesto.asignar("min_ciencia", nivel, ["tec:" + TEC])["ok"]), "se asigna un refuerzo %s a Ciencia por su investigación" % nivel)
	for i in 80:
		_fondos(m)
		m.terminar_turno()
		if m.mod.tecnologias.completas().has(TEC):
			return i + 1
	return 999


func _acelera(datos: Dictionary) -> void:
	var sin := _semanas_hasta(datos, "")
	var chico := _semanas_hasta(datos, "pequeno")
	var grande := _semanas_hasta(datos, "grande")
	_check(grande < sin and chico < sin and grande <= chico, "con extra termina antes (sin %d, pequeño %d, grande %d semanas)" % [sin, chico, grande])
	var tope := float(datos["leyes"]["tecnologias"]["impulso"]["max_dias_semana"])
	_check(sin - grande <= ceili(sin * tope / 7.0), "nunca más de la mitad más rápido")
	var m := _gob(datos)
	var mt := m.mod.tecnologias
	mt.iniciar(TEC)
	_check(mt.dias_impulso(TEC) == 0.0, "sin extra no hay impulso")
	var fila: Dictionary = (m.presupuesto.panel()["ministerios"] as Array).filter(func(x: Dictionary) -> bool: return String(x["slot"]) == "min_ciencia")[0]
	_check((fila["candidatos"] as Array).any(func(c: Dictionary) -> bool: return String(c["carta_id"]) == "tec:" + TEC), "la investigación es un proyecto de Ciencia")
	m.presupuesto.asignar("min_ciencia", "medio", ["tec:" + TEC])
	var dias := mt.dias_impulso(TEC)
	_check(dias > 0.0 and dias <= tope, "anuncia %.1f días por semana" % dias)
	m.presupuesto.amanecer()
	mt.amanecer()
	_check(is_equal_approx(float(mt._est()["impulso"][TEC]), dias), "y avanza justo eso")
	m.presupuesto._activos()["min_ciencia"]["hasta"] = m.estado.turno_actual + 1
	_check(mt.dias_impulso(TEC) == 0.0, "la última semana ya no promete días")
	m.presupuesto._activos()["min_ciencia"]["hasta"] = m.estado.turno_actual + 9
	m.mod.consultas.sumar_lealtad("min_ciencia", -30.0)
	var pocos := mt.dias_impulso(TEC)
	m.mod.consultas.sumar_lealtad("min_ciencia", 60.0)
	_check(pocos <= mt.dias_impulso(TEC), "un ministro leal acelera al menos lo mismo que uno resentido")


func _bordes(datos: Dictionary) -> void:
	var m := _gob(datos)
	var mt := m.mod.tecnologias
	_check(m.presupuesto._sector("min_ciencia").all(func(c: Dictionary) -> bool: return String(c["tipo"]) != "investigacion"), "sin investigar no hay proyecto")
	mt.impulsar(TEC, 3.0)
	_check(not m.estado.extra.has("tec"), "no se impulsa lo que no está en curso")
	mt.iniciar(TEC)
	mt.impulsar(TEC, 50.0)
	_check(is_equal_approx(float(mt._est()["impulso"][TEC]), 3.5), "el tope semanal se respeta")
	mt.impulsar(TEC, 3.5)
	_check(int(mt.activos()[TEC]) == 1 and is_zero_approx(float(mt._est()["impulso"][TEC])), "siete días son una semana")
	mt.impulsar(TEC, 2.0)
	mt.cancelar(TEC)
	mt.iniciar(TEC)
	_check(not (mt._est()["impulso"] as Dictionary).has(TEC) and int(mt.activos()[TEC]) == 0, "cancelar borra también los días sueltos")
	m.estado.extra["tec"]["activos"][TEC] = int(mt.definicion(TEC)["semanas"]) - 1
	mt.impulsar(TEC, 3.5)
	mt.impulsar(TEC, 3.5)
	_check(mt.completas().count(TEC) == 1 and not mt.activos().has(TEC), "el impulso puede terminarla, una sola vez")
	var n := _gob(datos)  # sin extra a Ciencia, un extra a otro ministerio no la toca
	n.mod.tecnologias.iniciar(TEC)
	n.obras.iniciar(n.estado, "Obra", 365, "", String(datos["cartas"].filter(func(c: Dictionary) -> bool: return String(c["categoria"]) == "salud")[0]["id"]), [])
	var slot := n.gabinete.slot_de(n.gabinete.titular("salud"))
	_check(bool(n.presupuesto.asignar(slot, "medio")["ok"]), "extra a otro ministerio")
	n.presupuesto.amanecer()
	n.mod.tecnologias.amanecer()
	_check(not (n.mod.tecnologias._est() as Dictionary).has("impulso"), "no acelera la investigación")


func _sin_caja(datos: Dictionary) -> void:
	## Sin caja para el costo semanal no se avanza gratis, y la pantalla lo dice; sin ministerio o sin poder dar extra, no se aconseja darlo.
	var m := _gob(datos)
	var mt := m.mod.tecnologias
	mt.iniciar(TEC)
	_check(mt.aviso_impulso(TEC) == "puede", "se le puede dar extra")
	m.presupuesto.asignar("min_ciencia", "medio", ["tec:" + TEC])
	_check(mt.aviso_impulso(TEC) == "gana", "gana días")
	m.estado.indicadores["fiscal"] = float(mt.definicion(TEC)["costo_fiscal_semanal"]) / 2.0
	_check(mt.aviso_impulso(TEC) == "sin_caja", "con la caja casi vacía lo advierte")
	m.presupuesto.amanecer()
	mt.amanecer()
	_check(int(mt.activos()[TEC]) == 0 and not (mt._est() as Dictionary).has("impulso"), "sin caja no avanza ni con extra")
	_fondos(m)
	m.presupuesto._terminar("min_ciencia")
	_check(mt.aviso_impulso(TEC) == "", "con el extra recién terminado no lo aconseja")
	var n := _gob(datos)
	n.mod.tecnologias.iniciar(TEC)
	n.estado.gabinete.erase(n.gabinete.de_ministerio("min_ciencia"))
	_check(n.mod.tecnologias.aviso_impulso(TEC) == "", "sin ministerio de Ciencia no lo aconseja")
	var topes := ["pequeno", "medio", "grande"].map(func(x: String) -> float: return m.presupuesto.dias_investigacion_nivel("min_ciencia", x))
	var pobre := _gob(datos)
	pobre.estado.indicadores["fiscal"] = float(datos["leyes"]["presupuesto_ministerial"]["piso_fiscal"]) + float(datos["leyes"]["presupuesto_ministerial"]["niveles"]["pequeno"]["fiscal"])
	_check(is_equal_approx(pobre.mod.tecnologias.dias_posibles(), pobre.presupuesto.dias_investigacion_nivel("min_ciencia", "pequeno")) or pobre.presupuesto.niveles_posibles("min_ciencia").is_empty(), "aconseja lo que alcanza a pagar")
	_check(float(topes[0]) > 0.0 and float(topes[0]) < float(topes[1]) and float(topes[1]) <= float(topes[2]) and float(topes[2]) <= mt.tope_impulso(), "días por refuerzo antes de pagar (%s)" % str(topes))


func _varias(datos: Dictionary) -> void:
	## Varias a la vez: cada una avanza lo que se anuncia; si termina la que marcaste, el extra sigue con las demás.
	var m := _gob(datos)
	var mt := m.mod.tecnologias
	var ids: Array[String] = []
	mt.iniciar(TEC)
	for t in datos["leyes"]["tecnologias"]["catalogo"].slice(0, 2):  # la segunda, puesta a mano: los cupos se abren con el tiempo
		if String(t["id"]) != TEC and ids.is_empty():
			m.estado.extra["tec"]["activos"][String(t["id"])] = 0
			ids.assign([TEC, String(t["id"])])
	_check(mt.activos().size() == 2, "dos investigaciones en curso")
	m.presupuesto.asignar("min_ciencia", "medio", ["tec:" + ids[0]])
	var d0 := mt.dias_impulso(ids[0])
	var d1 := mt.dias_impulso(ids[1])
	m.presupuesto.amanecer()
	mt.amanecer()
	_check(d0 > d1 and is_equal_approx(float(mt._est()["impulso"][ids[0]]), d0) and is_equal_approx(float(mt._est()["impulso"].get(ids[1], 0.0)), d1), "cada una lo suyo (%.1f y %.1f)" % [d0, d1])
	for id in ids:
		m.estado.extra["tec"]["impulso"].erase(id)
	m.estado.indicadores["fiscal"] = float(mt.definicion(ids[0])["costo_fiscal_semanal"]) + float(mt.definicion(ids[1])["costo_fiscal_semanal"]) / 2.0
	m.presupuesto.amanecer()
	mt.amanecer()
	_check((mt._est()["impulso"] as Dictionary).size() == 1, "si la caja alcanza para una sola, el extra acelera solo esa")
	_fondos(m)
	mt.cancelar(ids[0])
	_check(is_equal_approx(mt.dias_impulso(ids[1]), d0), "sin la que marcaste, la otra pasa a tener prioridad")


func _replay(datos: Dictionary) -> void:
	var resp: Array[Dictionary] = []
	for q in datos["ideologia"]["preguntas"]:
		resp.append(q["opciones"][1])
	var m: MotorTurno = null
	var rng := RandomNumberGenerator.new()
	for sd in range(6150, 6170):
		rng.seed = sd
		m = Partida.crear(datos, sd, GeneradorPartido.construir_partido("Cie", "CIE", "metropolitana", resp, datos["ideologia"]))
		for _s in range(int(datos["leyes"]["hemiciclo"]["semanas_campana"])):
			Bots.jugar_turno(m, "codicioso", rng)
			m.terminar_turno()
		if Bots.elegir(m, datos, "codicioso", rng) and m.estado.etapa == "gobierno" and m.gabinete.de_ministerio("min_ciencia") != "":
			break
	m.mod.trucos.aplicar("capital", 10.0)
	m.mod.tecnologias.iniciar(TEC)
	_check(bool(m.presupuesto.asignar("min_ciencia", "pequeno")["ok"]), "en una partida real se da el extra")
	for i in 5:
		m.terminar_turno()
	_check(int(m.mod.tecnologias.activos().get(TEC, 0)) > 0, "avanzó")
	var rep := Partida.reproducir(datos, JSON.parse_string(JSON.stringify(m.estado.exportar_guardado(Datos.huella(datos)))))
	_check(rep != null and rep.estado.calcular_huella() == m.estado.calcular_huella(), "al rehacer la partida queda idéntica")


func _pantalla(datos: Dictionary) -> void:
	for idioma in ["es", "en"]:
		Idioma.aplicar(idioma)
		root.size = Vector2i(390, 844)
		root.content_scale_size = root.size
		for con in [false, true]:
			var m := _gob(datos)
			m.mod.tecnologias.iniciar(TEC)
			if con:
				m.presupuesto.asignar("min_ciencia", "medio")
			var d := DetalleTecnologia.crear(m, TEC, func(_t: String) -> void: pass, func(_t: String) -> void: pass)
			root.add_child(d)
			var f := FichaPrograma.crear(m.mod.tecnologias, TEC)
			root.add_child(f)
			for i in 3:
				await process_frame
			var l := d.find_child("ImpulsoTec", true, false) as Label
			_check(l != null and l.text != "" and (con == (l.text.contains("gana") or l.text.contains("gains"))), "%s: el detalle dice cómo se acelera (%s)" % [idioma, l.text if l != null else "nada"])
			_check(f._semanas.text.contains("+") == con, "%s: la ficha muestra los días ganados solo con extra (%s)" % [idioma, f._semanas.text])
			_check(idioma == "es" or not (l.text + f._semanas.text).contains("semana"), "en inglés: %s / %s" % [l.text, f._semanas.text])
			PanelPresupuesto._abierto = "min_ciencia"
			var pp := PanelPresupuesto.crear(m, func(_t: String) -> void: pass, func() -> void: pass)
			root.add_child(pp)
			for i in 3:
				await process_frame
			var letras: Array = pp.find_children("*", "Label", true, false) + pp.find_children("*", "CheckButton", true, false)
			_check(letras.any(func(x: Control) -> bool: return String(x.get("text")).begins_with("Investigación:" if idioma == "es" else "Research:") or String(x.get("text")).contains("Investigación: " if idioma == "es" else "Research: ")), "%s: el panel nombra la investigación" % idioma)
			var dn := pp.find_child("DiasPorNivel", true, false) as Label
			_check((dn != null) == (not con), "%s: los días de cada refuerzo se ven antes de pagar" % idioma)
			_check(dn == null or (dn.text.count("+") == 3 and dn.size.x <= 390.0 and (idioma == "es" or not dn.text.contains("semana"))), "%s: %s" % [idioma, dn.text if dn != null else ""])
			if dn != null:
				print(dn.text)
			pp.queue_free()
			d.queue_free()
			f.queue_free()
			await process_frame
