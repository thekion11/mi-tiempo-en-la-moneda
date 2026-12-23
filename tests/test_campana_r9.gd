extends SceneTree
## §R9 (revisión del 22-dic-2026): la campaña que importa (sim/campana_decisiones.gd, data/leyes.json › campana_r9).
## 1) Huella: un spot y el terreno de la semana 1 siguen pesando el día de la elección (la aprobación de la semana vuelve; la huella no).
## 2) Terreno: repetir región rinde menos; el acto en una región hostil tiene riesgo; la alianza con un alcalde abre una decisión.
## 3) Rivales distintos según la semilla. 4) Segunda vuelta: decisión de apoyos y debate a dos. 5) Perder cuesta en la campaña siguiente.
## 6) Todo se reproduce igual desde el guardado. 7) Intermedias: lo local de cada región cambia el resultado.

var _fallos := 0


func _check(c: bool, msg: String) -> void:
	if not c:
		_fallos += 1
		print("FALLO CAMPAÑA R9: ", msg)


func _partido(datos: Dictionary, afil := "") -> Dictionary:
	var resp: Array[Dictionary] = []
	for p in datos["ideologia"]["preguntas"]:
		resp.append(p["opciones"][1])
	if afil != "":
		return GeneradorPartido.construir_partido_afiliado(afil, datos["coalicion"][0] if afil == "existente" else {}, "Prueba", "PRB", "metropolitana", resp, datos["ideologia"], datos["leyes"]["afiliacion"])
	return GeneradorPartido.construir_partido("Prueba", "PRB", "metropolitana", resp, datos["ideologia"])


func _a_campana(m: MotorTurno) -> void:
	Bots.jugar_previa(m)


func _init() -> void:
	var datos := Datos.cargar_todo()
	var cfg: Dictionary = datos["leyes"]["campana_r9"]
	# 1) huella que dura
	var m := Partida.crear(datos, 501, _partido(datos))
	_a_campana(m)
	var cd := m.mod.campana_dec
	_check(is_zero_approx(cd.nacional()), "la campaña parte sin huella")
	var r := m.mod.campana.grabar_spot("amanecer", "futuro", "himno")
	_check(bool(r["ok"]) and cd.nacional() > 0.0, "el spot deja huella nacional (%s)" % str(r.get("huella")))
	var reg := "metropolitana"
	var p1: Dictionary = cd.previa_terreno(Datos.por_id(datos["leyes"]["campana_activa"]["terreno"], "puerta"), reg)
	var t := m.mod.campana.terreno("puerta", reg)
	_check(bool(t["ok"]) and float(cd.regional().get(reg, 0.0)) > 0.0, "el terreno deja huella en la región")
	var p2: Dictionary = cd.previa_terreno(Datos.por_id(datos["leyes"]["campana_activa"]["terreno"], "puerta"), reg)
	_check(float(p2["huella"]) < float(p1["huella"]), "volver a la misma región rinde menos (%.2f -> %.2f)" % [float(p1["huella"]), float(p2["huella"])])
	var reg_s1 := float(cd.regional().get(reg, 0.0))
	for _s in range(int(datos["leyes"]["hemiciclo"]["semanas_campana"])):
		m.terminar_turno()
	_check(is_equal_approx(float(cd.regional().get(reg, 0.0)), reg_s1), "la huella del terreno de la semana 1 llega intacta al día de la elección")
	_check(String((cd.historial()[0] as Dictionary)["fuente"]) == "spot", "el historial de la huella guarda el spot de la semana 1")
	_check(not m.estado.encuestas.is_empty(), "hay encuestas de campaña")
	var con := cd.ajuste_voto()
	_check(con >= cd.nacional() - 3.0, "el voto suma la huella (ajuste %.2f)" % con)
	# 2) riesgo y decisiones del terreno
	var acto: Dictionary = Datos.por_id(datos["leyes"]["campana_activa"]["terreno"], "acto")
	var m2 := Partida.crear(datos, 502, _partido(datos))
	_a_campana(m2)
	var hostil := ""
	var amigable := ""
	for id in m2.estado.aprobacion_regional:
		if float(m2.estado.aprobacion_regional[id]) < float(acto["riesgo"]["hostil_bajo"]):
			hostil = String(id)
		else:
			amigable = String(id)
	if hostil != "":
		_check(m2.mod.campana_dec.riesgo_terreno(acto, hostil) > 0.0, "el acto en una región donde te va mal tiene riesgo")
	if amigable != "":
		_check(is_zero_approx(m2.mod.campana_dec.riesgo_terreno(acto, amigable)), "el acto en una región amigable no tiene riesgo")
	var abrio := false
	for semilla in range(600, 640):
		var m3 := Partida.crear(datos, semilla, _partido(datos))
		_a_campana(m3)
		m3.mod.campana.terreno("alianza", "valparaiso")
		m3.terminar_turno()
		for ev in m3.ultimos_eventos:
			if String(ev["id"]).begins_with(CampanaDecisiones.PREFIJO) and ev.has("opciones"):
				abrio = true
				var res := m3.eventos.decidir(String(ev["id"]), 0)
				_check(bool(res.get("ok", false)), "la decisión del alcalde se puede tomar")
				var g: Dictionary = JSON.parse_string(JSON.stringify(m3.estado.exportar_guardado("x")))
				var rep := Partida.reproducir(datos, g)
				_check(rep != null and rep.estado.calcular_huella() == m3.estado.calcular_huella(), "la decisión de campaña se reproduce igual desde el guardado")
		m3.cerrar()
		if abrio:
			break
	_check(abrio, "la alianza con un alcalde abre su decisión en alguna partida")
	# 3) rivales distintos
	var nombres := {}
	for semilla in range(700, 712):
		var mr := Partida.crear(datos, semilla, _partido(datos))
		nombres[String(mr.mod.campana_dec.rival().get("nombre", ""))] = true
		mr.cerrar()
	_check(nombres.size() >= 3, "el rival cambia con la semilla (%d distintos en 12)" % nombres.size())
	# 4) segunda vuelta con juego propio
	var vio_apoyos := false
	var vio_debate := false
	for semilla in range(100, 140):
		var rng := RandomNumberGenerator.new()
		rng.seed = semilla
		var mb := Partida.crear(datos, semilla, _partido(datos))
		_a_campana(mb)
		for _s in range(int(datos["leyes"]["hemiciclo"]["semanas_campana"])):
			Bots.jugar_turno(mb, "azar", rng)  # al azar: suele quedar entre el piso y el umbral (segunda vuelta)
			mb.terminar_turno()
		var re := mb.resolver_eleccion_presidencial()
		if bool(re["balotaje"]):
			mb.iniciar_turno()
			for _s in range(2):
				for ev in mb.ultimos_eventos:
					vio_apoyos = vio_apoyos or String(ev["id"]).begins_with(CampanaDecisiones.PREFIJO + "apoyos")
					vio_debate = vio_debate or (ev.has("debate") and String(ev["debate"]["motivo"]) == "balotaje")
				mb.terminar_turno()
		mb.cerrar()
		if vio_apoyos and vio_debate:
			break
	_check(vio_apoyos, "al empezar la segunda vuelta llegan los apoyos de los que quedaron fuera")
	_check(vio_debate, "la segunda vuelta trae su debate a dos")
	# 5) perder cuesta
	var md := Partida.crear(datos, 801, _partido(datos))
	_a_campana(md)
	for _s in range(int(datos["leyes"]["hemiciclo"]["semanas_campana"])):
		md.terminar_turno()
	var rd := md.resolver_eleccion_presidencial()
	while bool(rd["balotaje"]):
		md.iniciar_turno()
		for _s in range(int(datos["leyes"]["hemiciclo"]["semanas_balotaje"])):
			md.terminar_turno()
		rd = md.resolver_eleccion_presidencial()
	if not bool(rd["electo"]):
		md.continuar_carrera()
		_check(float(md.estado.extra.get("castigo_derrota", 0.0)) >= float(cfg["derrota"]["castigo_base"]), "la derrota deja un castigo para la campaña siguiente")
		_check(md.estado.extra.has("rival_media"), "el gobierno rival tiene su propia media en este periodo")
	_check(md.mandato.efecto_rival_voto() <= float(cfg["derrota"]["tope_efecto_rival"]), "el voto que da un rival débil tiene tope")
	# 6) afiliación: el independiente tiene menos presupuesto; el partido existente, maquinaria
	var mi := Partida.crear(datos, 901, _partido(datos, "independiente"))
	_a_campana(mi)
	_check(float(mi.mod.campana.vista()["fondo"]) < float(datos["leyes"]["campana_activa"]["fondo_inicial"]), "el independiente parte con menos presupuesto de campaña")
	var me := Partida.crear(datos, 902, _partido(datos, "existente"))
	_a_campana(me)
	me.terminar_turno()
	_check(me.mod.campana_dec.nacional() > 0.0, "el partido existente pone su maquinaria desde el día 1")
	# 7) intermedias con lo local de cada región
	var mm := Partida.crear(datos, 903, _partido(datos))
	var locales := {}
	for rr in mm.regiones.catalogo:
		locales[snappedf(mm.intermedias._local(String(rr["id"])), 0.01)] = true
	_check(locales.size() >= 8, "la calidad del candidato cambia por región (%d valores distintos)" % locales.size())
	for x in [m, m2, mi, me, md, mm]:
		x.cerrar()
	print("test_campana_r9: ", "OK" if _fallos == 0 else "%d fallos" % _fallos)
	quit(1 if _fallos > 0 else 0)
