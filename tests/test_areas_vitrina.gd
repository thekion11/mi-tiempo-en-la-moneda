extends SceneTree
## Entrada 4 del registro del 29-dic-2026: las cartas y eventos de siempre de deporte, ciencia y cultura también mueven la vitrina
## (docs/VITRINA.md). Comprueba: data/vitrina_areas.json marca cartas y eventos que existen, con un área válida, y la carga les pone
## «area» (cartas con «area_peso», eventos con «area_lista»); ejecutar una carta del área sin ley por el camino de siempre (MotorCartas)
## sube su nivel (antes recibía una carta vacía y no contaba), una ley marcada sube la mitad; inaugurar un estadio de siempre sube el
## deporte; la petición del ministerio con plata sube su área; el encargo propio del ministro, la Ley de Presupuestos y el paso «El
## gimnasio abre de noche» de la Hoja de ruta también suben (y se anotan en «otros»); los eventos marcados no gastan ficha del cupo.
## Revisión: el índice del área también pesa area_peso (una ley marcada deja la mitad, menos que un estadio); el informe del legado cuenta
## lo del área; la Ley de Presupuestos pesa la parte del ministerio en su partida; las leyes de fiscalización o penales no se marcan.

const SEMILLA := 41

var _fallos := 0


func _check(c: bool, msg: String) -> void:
	if not c:
		_fallos += 1
		print("FALLO AREAS VITRINA: ", msg)


func _init() -> void:
	_correr.call_deferred()


func _hasta_gobierno(datos: Dictionary) -> MotorTurno:
	var rng := RandomNumberGenerator.new()
	rng.seed = SEMILLA
	var resp: Array[Dictionary] = []
	for p in datos["ideologia"]["preguntas"]:
		resp.append(p["opciones"][1])
	var m := Partida.crear(datos, SEMILLA, GeneradorPartido.construir_partido("Partido Prueba", "PRU", "metropolitana", resp, datos["ideologia"]))
	Bots.jugar_previa(m)
	for _s in range(int(datos["leyes"]["hemiciclo"]["semanas_campana"])):
		Bots.jugar_turno(m, "codicioso", rng)
		m.terminar_turno()
	return m if Bots.elegir(m, datos, "codicioso", rng) else null


func _por_id(lista: Array) -> Dictionary:
	var d := {}
	for x in lista:
		d[String(x["id"])] = x
	return d


func _datos(datos: Dictionary) -> void:
	var marca: Dictionary = Datos.leer_json("res://data/vitrina_areas.json")
	var cartas := _por_id(datos["cartas"])
	var eventos := _por_id(datos["eventos"])
	var areas := ["deporte", "ciencia", "cultura"]
	var por_area := {}
	for x in marca["cartas"]:
		var c: Dictionary = cartas.get(String(x["id"]), {})
		_check(not c.is_empty() and areas.has(String(x["area"])), "%s existe y su área es válida" % x["id"])
		_check(String(c.get("area", "")) == String(x["area"]) and is_equal_approx(float(c.get("area_peso", -1.0)), float(x["peso"])), "%s: la carga le pone área y peso" % x["id"])
		por_area[String(x["area"])] = int(por_area.get(String(x["area"]), 0)) + 1
	_check(areas.all(func(a: String) -> bool: return int(por_area.get(a, 0)) >= 3), "las tres áreas tienen cartas de siempre marcadas (%s)" % por_area)
	for x in marca["eventos"]:
		var e: Dictionary = eventos.get(String(x["id"]), {})
		_check(String(e.get("area", "")) == String(x["area"]) and e.has("area_lista"), "%s: la carga le pone área" % x["id"])
	for par in [["real_obra_cur_metropolitana_estadio_la_montura_san_miguel", "deporte"], ["real_obra_mop_www_14770_construccion_biblioteca_regional_de_la_araucania", "cultura"],
			["real_obra_mop_www_14321_construccion_museo_arqueologico_san_miguel_de_azap", "cultura"], ["eco_ciencia", "ciencia"], ["soc_deporte", "deporte"]]:
		_check(String((cartas.get(par[0], {}) as Dictionary).get("area", "")) == par[1], "%s es de %s" % par)
	for par in [["evt_min_deporte", "deporte"], ["evt_min_ciencia", "ciencia"], ["evt_min_cultura", "cultura"]]:
		_check(String((eventos.get(par[0], {}) as Dictionary).get("area", "")) == par[1], "la petición %s es de %s" % par)
	_check(not (cartas["real_ley_18827_11"] as Dictionary).has("area") and not (cartas["real_ley_16223_29"] as Dictionary).has("area"), "el tabaco y el orden en los estadios no son deporte")
	_check(not (cartas["vit_dep_estadio"] as Dictionary).has("area_peso"), "las cartas de la vitrina conservan su área propia")
	for id in ["real_ley_18284_29", "real_ley_14818_29", "real_ley_18229_11", "real_ley_18403_24"]:
		_check(not (cartas[id] as Dictionary).has("area"), "%s (fiscalización, salud o ley penal) no se marca" % id)
	var ruta: Array = datos["leyes"]["hoja_de_ruta"]["pasos"].filter(func(p: Dictionary) -> bool: return String(p["id"]) == "vid_3")
	_check(ruta.size() == 1 and (ruta[0] as Dictionary).get("vitrina", {}).has("deporte") and (ruta[0] as Dictionary).get("vitrina", {}).has("cultura"), "el gimnasio que abre de noche es deporte y cultura")


func _motor(datos: Dictionary) -> void:
	var m := _hasta_gobierno(datos)
	_check(m != null, "el bot llega al gobierno")
	if m == null:
		return
	var vt := m.mod.vitrina
	var cfg: Dictionary = datos["leyes"]["vitrina"]
	var por := float(cfg["nivel"]["por_carta"])
	var cartas := _por_id(datos["cartas"])
	vt.semana()  # deja el estado del mandato armado
	var st: Dictionary = m.estado.extra[MotorVitrina.CLAVE]
	for a in st["n"]:
		st["n"][a] = 50.0
	# Una carta del área sin ley por el camino de siempre (antes llegaba vacía a la vitrina).
	m.cartas._ejecutar_carta(cartas["soc_deporte"], 1.0, "")
	_check(is_equal_approx(vt.nivel("deporte"), 50.0 + por), "la infraestructura deportiva barrial sube el deporte (%.2f)" % vt.nivel("deporte"))
	m.cartas._ejecutar_carta(cartas["vit_cul_gira"], 1.0, "")
	_check(is_equal_approx(vt.nivel("cultura"), 50.0 + por), "una carta de la vitrina sin ley sube la cultura (%.2f)" % vt.nivel("cultura"))
	vt.carta_jugada(cartas["real_ley_18466_37"], 1.0)
	_check(is_equal_approx(vt.nivel("cultura"), 50.0 + por * 1.5), "una ley marcada sube la mitad (%.2f)" % vt.nivel("cultura"))
	# El índice del área pesa area_peso, como el nivel: una ley marcada deja la mitad (con factor_ley), menos que un estadio.
	_indices_peso(m, datos, cartas)
	# Inaugurar un estadio de siempre.
	var d0 := vt.nivel("deporte")
	m.estado.obras_terminadas.append({"carta_id": "real_obra_cur_metropolitana_estadio_la_montura_san_miguel"})
	vt.semana()
	_check(vt.nivel("deporte") > d0 + float(cfg["nivel"]["por_obra_inaugurada"]) - 0.5, "inaugurar el estadio La Montura sube el deporte (%.2f → %.2f)" % [d0, vt.nivel("deporte")])
	# La petición del ministerio, con plata.
	var evt: Dictionary = _por_id(datos["eventos"])["evt_min_ciencia"]
	var c0 := vt.nivel("ciencia")
	vt.decision(evt, evt["opciones"][0])
	_check(is_equal_approx(vt.nivel("ciencia"), c0 + float(cfg["nivel"]["por_decision"])), "aumentar los fondos de investigación sube la ciencia")
	# Otras vías: encargo, Ley de Presupuestos y Hoja de ruta.
	var ov: Dictionary = cfg["otras_vias"]
	d0 = vt.nivel("deporte")
	vt.encargo("min_deporte", 1.0)
	_check(is_equal_approx(vt.nivel("deporte"), d0 + por * float(ov["encargo"])), "el encargo del ministro del Deporte sube el deporte")
	var deb: Dictionary = datos["leyes"]["ley_presupuestos"]["debate"]
	var rep := {}
	for id in deb["orden"]:
		rep[id] = int(deb["partidas"][id]["base"])
	rep["educacion"] = int(rep["educacion"]) + 2
	rep["resto"] = int(rep["resto"]) - 15
	c0 = vt.nivel("ciencia")
	var k0 := vt.nivel("cultura")
	d0 = vt.nivel("deporte")
	m.mod.ejecucion_lp.aplicar_ley(2027, {"reparto": rep})
	var pp := float(ov["presupuesto_por_punto"])
	var parte := func(partida: String, mi: String) -> float:
		var mp: Dictionary = deb["partidas"][partida]["ministerios_peso"]
		var t := 0.0
		for k in mp:
			t += float(mp[k])
		return float(mp[mi]) / t
	var sc: float = 2.0 * pp * parte.call("educacion", "min_ciencia")
	_check(is_equal_approx(vt.nivel("ciencia"), c0 + sc) and sc < 0.1 * por, "dos puntos más a Educación suben la ciencia solo por su parte de la partida (%.4f, esperado +%.4f)" % [vt.nivel("ciencia") - c0, sc])
	var sk: float = -15.0 * pp * parte.call("resto", "min_cultura")
	var sd: float = -15.0 * pp * parte.call("resto", "min_deporte")
	_check(is_equal_approx(vt.nivel("cultura"), k0 + sk) and sk > -float(ov["presupuesto_tope"]), "un recorte grande al resto baja la cultura por su parte (%.3f, esperado %.3f)" % [vt.nivel("cultura") - k0, sk])
	_check(is_equal_approx(vt.nivel("deporte"), d0 + sd) and sd > sk, "y el deporte por la suya, más chica (%.3f, esperado %.3f)" % [vt.nivel("deporte") - d0, sd])
	rep["educacion"] = int(deb["partidas"]["educacion"]["base"])
	rep["resto"] = int(deb["partidas"]["resto"]["base"]) + 15  # repaso 29-dic: un empujón fuerte vale cerca de una carta en el área mayor
	k0 = vt.nivel("cultura")
	m.mod.ejecucion_lp.aplicar_ley(2029, {"reparto": rep})
	var sube := vt.nivel("cultura") - k0
	_check(sube >= 0.85 * por and sube <= float(ov["presupuesto_tope"]) + 0.0001,
			"+15 puntos al resto suben la cultura casi una carta (%.2f; una carta: %.2f; tope %.2f)" % [sube, por, float(ov["presupuesto_tope"])])
	_check(float(ov["presupuesto_tope"]) <= por + 0.0001, "una ley de presupuestos no sube un área más que una carta (tope %.2f)" % float(ov["presupuesto_tope"]))
	rep["resto"] = int(deb["partidas"]["resto"]["base"]) - 400
	k0 = vt.nivel("cultura")
	m.mod.ejecucion_lp.aplicar_ley(2028, {"reparto": rep})
	_check(is_equal_approx(vt.nivel("cultura"), k0 - float(ov["presupuesto_tope"])), "un recorte enorme queda en el tope (%.2f)" % (vt.nivel("cultura") - k0))
	d0 = vt.nivel("deporte")
	k0 = vt.nivel("cultura")
	m.mod.ruta._completar(m.mod.ruta._est_rw(), "vid_3")
	_check(is_equal_approx(vt.nivel("deporte"), d0 + por) and is_equal_approx(vt.nivel("cultura"), k0 + por), "el gimnasio que abre de noche sube deporte y cultura")
	var v: Dictionary = (vt.vista()["areas"] as Array).filter(func(x: Dictionary) -> bool: return String(x["id"]) == "deporte")[0]
	_check(float(v["otros"]) > 0.0 and int(v["obras"]) == 1, "la vitrina cuenta las otras vías y la obra (%s)" % v)
	# Los eventos marcados ya estaban en el sorteo: no gastan ficha; los de la vitrina sí.
	var r := m.eventos.ritmo.st()
	r["f"] = 5.0
	vt.semana([{"id": "evt_min_deporte"}])
	_check(is_equal_approx(float(r["f"]), 5.0), "la petición del ministerio no gasta ficha del cupo")
	vt.semana([{"id": "evt_vit_dep_rifa"}])
	_check(float(r["f"]) < 5.0, "un evento propio de la vitrina sí la gasta")
	m.cerrar()


func _indices_peso(m: MotorTurno, datos: Dictionary, cartas: Dictionary) -> void:
	var ix := m.mod.indices
	if not ix.activo():
		_check(false, "la partida calcula índices sociales")
		return
	var fl := float(datos["leyes"]["indices_sociales"]["factor_ley"])
	var base := float(datos["leyes"]["vitrina"]["indices_por_area"]["deporte"]["actividad_fisica"])
	var ley: Dictionary = cartas["real_ley_17981_35"]
	var estadio: Dictionary = cartas["real_obra_cur_metropolitana_estadio_la_montura_san_miguel"]
	_check(is_equal_approx(float(ley["area_peso"]), 0.5) and is_equal_approx(float(estadio["area_peso"]), 1.0), "la ley pesa 0,5 y el estadio 1")
	var empuje := func(c: Dictionary, es_ley: bool) -> float:
		for ef in ix.efectos_carta(String(c["categoria"]), es_ley, String(c["area"]), float(c["area_peso"])):
			if String(ef["ind"]) == "actividad_fisica":
				return float(ef["delta"])
		return 0.0
	var e_ley: float = empuje.call(ley, true)
	var e_est: float = empuje.call(estadio, false)
	_check(is_equal_approx(e_ley, base * 0.5 * fl), "la ley del deporte deja media carta en actividad física × factor_ley (%.4f)" % e_ley)
	_check(e_ley < e_est, "una ley marcada mueve la actividad física menos que un estadio (%.4f < %.4f)" % [e_ley, e_est])
	# Por el camino de siempre (MotorEconomia.carta_jugada → índices): lo encolado es lo mismo.
	var c0 := ix.en_camino("actividad_fisica")
	m.economia.carta_jugada(String(ley["categoria"]), 1.0, ley)
	_check(is_equal_approx(ix.en_camino("actividad_fisica") - c0, e_ley), "la economía pasa el area_peso a los índices (%.4f)" % (ix.en_camino("actividad_fisica") - c0))
	# El informe del legado cuenta lo del área con su peso.
	m.estado.registrar_accion("carta", {"id": String(ley["id"])})
	var mot := BitacoraLegado._motores(m, {})
	var af: Dictionary = mot.get("actividad_fisica", {})
	_check(is_equal_approx(float(af.get("carta:" + String(ley["id"]), 0.0)), e_ley), "el legado atribuye a la ley su empuje del área (%s)" % af)


func _correr() -> void:
	var datos := Datos.cargar_todo()
	_datos(datos)
	_motor(datos)
	print("test_areas_vitrina: %s" % ("OK" if _fallos == 0 else "%d fallos" % _fallos))
	quit(1 if _fallos > 0 else 0)
