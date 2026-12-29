extends SceneTree
## Informe y cinemática del legado (dueño, 24-dic-2026: «el legado debe verse epico, con algo como una cinemtica» y «a detalle los
## indices, como si fuera un informe»): la bitácora anota fotos de los indicadores cada legado_informe.cada_semanas semanas de gobierno;
## el informe junta para cada índice su valor al asumir y al entregar, la serie y lo que más lo movió (cartas jugadas con efecto
## declarado), las leyes por herencia y la visión; el acta lo guarda. La cinemática no aparece sin animaciones, se salta, es sobria en un
## gobierno caído y solo despide (deja La Moneda) cuando no hay reelección.

var _fallos := 0


func _check(c: bool, msg: String) -> void:
	if not c:
		print("FALLO: ", msg)
		_fallos += 1


func _init() -> void:
	_correr.call_deferred()


func _correr() -> void:
	var datos := Datos.cargar_todo()
	var cfg: Dictionary = datos["leyes"]["legado_informe"]
	var m := AyudaV2.gobierno(datos, 2424)
	var e := m.estado
	var rng := RandomNumberGenerator.new()
	rng.seed = 2424
	var semanas := int(cfg["cada_semanas"]) * 2 + 2
	for _i in range(semanas):
		Bots.jugar_turno(m, "completo", rng)
		m.terminar_turno()
		if e.etapa != "gobierno":
			break
	_check(e.etapa == "gobierno", "el gobierno de prueba sigue en pie tras %d semanas" % semanas)
	var b: Dictionary = e.extra.get("bitacora_legado", {})
	_check(int(b.get("ciclo", -1)) == e.ciclo, "la bitácora es del periodo en curso")
	_check((b.get("p", []) as Array).size() == 3, "una foto al asumir y una cada %d semanas (hay %d)" % [int(cfg["cada_semanas"]), (b.get("p", []) as Array).size()])
	_check((b["e0"] as Dictionary).has("pobreza"), "guarda los valores económicos y sociales al asumir")
	# Índices sociales (docs/INDICES_SOCIALES.md, #282): los ocho entran al informe con su área, al asumir y al entregar, y lo que los movió.
	var inf0 := BitacoraLegado.informe(m)
	var soc_ids: Array = []
	for d in datos["leyes"]["indices_sociales"]["indices"]:
		soc_ids.append(String(d["id"]))
	var b0: Dictionary = b["p"][0]["v"]
	var con_motor := 0
	var reales: Dictionary = Datos.leer_json("res://data/indicadores_reales.json")["indicadores"]
	for f in inf0["indices"]:
		if not soc_ids.has(String(f["id"])):
			continue
		soc_ids.erase(String(f["id"]))
		var id := String(f["id"])
		_check(String(f["area"]) == {"economico": "economica"}.get(String(reales[id]["area"]), String(reales[id]["area"])), "«%s» va en el área de su ficha (%s)" % [id, f["area"]])
		_check(is_equal_approx(float(f["fin"]), m.mod.indices.valor(id)), "«%s» al entregar es su valor de hoy" % id)
		_check(absf(float(f["inicio"]) - float(b0.get(id, -999.0))) < 0.0001, "«%s» al asumir es el de la primera foto (%s y %s)" % [id, f["inicio"], b0.get(id)])
		con_motor += 1 if not ((f["suben"] as Array).is_empty() and (f["bajan"] as Array).is_empty()) else 0
	_check(soc_ids.is_empty(), "el informe trae los ocho índices sociales (faltan %s)" % [soc_ids])
	_check(con_motor >= 4, "las cartas del bot explican al menos cuatro índices sociales (%d)" % con_motor)
	var st_i: Dictionary = e.extra.get(MotorIndices.CLAVE, {})  # con la foto de MotorIndices al asumir (partida real), parte de ella
	var guard_ini: Variant = st_i.get("inicio", {})
	st_i["inicio"] = {"ciclo": e.ciclo, "v": {"gini": 0.5}}
	for f in BitacoraLegado.informe(m)["indices"]:
		if String(f["id"]) == "gini":
			_check(is_equal_approx(float(f["inicio"]), 0.5) and float((f["serie"] as Array)[0]) == 0.5, "el gini parte de la foto de MotorIndices al asumir")
	st_i["inicio"] = guard_ini
	var soc0: Dictionary = (e.extra.get("indices_sociales", {}) as Dictionary).duplicate()
	soc0["indice_prueba"] = 7.5
	e.extra["indices_sociales"] = soc0
	_check(float(BitacoraLegado.foto(m).get("indice_prueba", -1.0)) == 7.5, "los índices sociales del estado entran a la foto")
	e.etapa = "fin_mandato"
	e.resultado_final = {"puntaje": 1500}
	var inf := BitacoraLegado.informe(m)
	var por_id := {}
	for f in inf["indices"]:
		por_id[String(f["id"])] = f
	for id in ["aprobacion", "fiscal", "crecimiento", "pobreza", "simce"]:
		_check(por_id.has(id), "el informe trae «%s»" % id)
	var ap: Dictionary = por_id.get("aprobacion", {})
	_check(is_equal_approx(float(ap.get("fin", -1.0)), e.ind("aprobacion")), "la aprobación al entregar es la de hoy")
	_check(is_equal_approx(float(ap.get("inicio", -1.0)), float(b["p"][0]["v"]["aprobacion"])), "la aprobación al asumir es la primera foto")
	_check((ap.get("serie", []) as Array).size() == 4, "la serie de la aprobación tiene las 3 fotos y el valor de hoy")
	var pob: Dictionary = por_id.get("pobreza", {})
	_check(is_equal_approx(float(pob.get("inicio", -1.0)), float(b["e0"]["pobreza"])), "la pobreza al asumir es la que había al asumir")
	_check(is_equal_approx(float(pob.get("fin", -1.0)), m.economia.valor("pobreza")), "la pobreza al entregar es la de hoy")
	var con_motores := 0
	for f in inf["indices"]:
		for lado in ["suben", "bajan"]:
			var mot: Array = f[lado]
			_check(mot.size() <= int(cfg["max_motores"]), "a lo más %d motores por lado e índice" % int(cfg["max_motores"]))
			for i in range(mot.size()):
				_check((float(mot[i]["delta"]) > 0.0) == (lado == "suben"), "«%s» solo trae lo que %s (%s)" % [lado, "sube" if lado == "suben" else "baja", f["id"]])
				if i > 0:
					_check(absf(float(mot[i - 1]["delta"])) >= absf(float(mot[i]["delta"])), "los motores van de mayor a menor efecto (%s)" % f["id"])
			for x in mot:
				var o := String(x["origen"])
				_check(o.begins_with("carta:") or o.begins_with("evento:"), "un motor es una carta o un evento (%s)" % o)
				if o.begins_with("carta:"):
					_check(m._cartas_por_id.has(o.substr(6)) and int(x["veces"]) >= 1, "la carta del motor existe y se jugó (%s)" % o)
		con_motores += 1 if not (f["suben"] as Array).is_empty() or not (f["bajan"] as Array).is_empty() else 0
	var cap: Dictionary = por_id.get("capital", {})
	_check(not (cap.get("bajan", []) as Array).is_empty(), "el capital político trae también lo que lo bajó (no solo lo que lo subió)")
	_check(con_motores >= 3, "el bot movió al menos tres índices con sus cartas (%d)" % con_motores)
	var ids_area: Array = cfg["areas"].map(func(a: Dictionary) -> String: return String(a["id"]))
	for a in (inf["areas"] as Dictionary).keys():
		_check(ids_area.has(a), "las leyes van a una herencia conocida (%s)" % a)
	_check(int(inf["vision"]["promesas"]) == e.promesas_campana.size(), "la visión cuenta las promesas")
	var acta := ActaLegado.armar(m)
	_check(acta.has("informe") and not (acta["informe"]["indices"] as Array).is_empty(), "el acta guarda el informe")
	# Interfaz: el informe se arma con una sección por herencia con datos y la cinemática respeta las animaciones.
	var raiz := Control.new()
	raiz.size = Vector2(390, 844)
	root.add_child(raiz)
	var hoja := InformeLegado.crear(m, acta, Callable())
	raiz.add_child(hoja)
	await process_frame
	_check(hoja.find_children("CerrarInforme", "", true, false).size() == 1, "el informe tiene su botón para volver")
	_check(hoja.find_children("*", "GraficoSerie", true, false).size() == (acta["informe"]["indices"] as Array).size(), "un gráfico por índice")
	Movimiento.forzado = 0
	var llamado := [false]
	_check(CinematicaLegado.mostrar(raiz, m, func() -> void: llamado[0] = true) == null and llamado[0], "sin animaciones no hay cinemática y sigue al tiro")
	Movimiento.forzado = 1
	llamado[0] = false
	var c := CinematicaLegado.mostrar(raiz, m, func() -> void: llamado[0] = true)
	_check(c != null, "con animaciones aparece la cinemática")
	_check(c.despedida == CinematicaLegado.deja_la_moneda(m), "la despedida la decide la partida")
	c._llenar_mapa(1.0)
	_check(c._mapa.accessibility_name.contains("que dejaste") and not c._mapa.accessibility_name.contains("toca"), "el mapa de la cinemática conserva su nombre al llenarse (%s)" % c._mapa.accessibility_name)
	c.salir()
	await create_timer(0.6).timeout
	_check(llamado[0], "saltarla sigue al balance")
	e.cartas_ejecutadas["reforma_reeleccion"] = true
	_check(not CinematicaLegado.deja_la_moneda(m), "con la reelección aprobada no es despedida: cierre corto")
	e.cartas_ejecutadas.erase("reforma_reeleccion")
	_check(CinematicaLegado.deja_la_moneda(m), "sin reelección dejas La Moneda")
	e.etapa = "crisis"
	_check(CinematicaLegado.tono_sobrio(m, ActaLegado.armar(m)), "un gobierno caído tiene tono sobrio")
	_check(CinematicaLegado.deja_la_moneda(m), "un gobierno caído deja La Moneda")
	Movimiento.forzado = -1
	print("PRUEBA DEL INFORME Y LA CINEMÁTICA DEL LEGADO ", "SUPERADA" if _fallos == 0 else "CON FALLOS")
	quit(1 if _fallos > 0 else 0)
