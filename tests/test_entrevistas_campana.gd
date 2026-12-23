extends SceneTree
## §R11: entrevistas de campaña. Llegan en sus semanas con un medio y un tema que cambian con la semilla (sin repetir tema en la
## campaña); el medio premia o castiga el estilo de la respuesta; las apuestas pueden volverse en contra; dejan huella para la elección;
## el replay da lo mismo.

var _fallos := 0


func _check(c: bool, msg: String) -> void:
	if not c:
		_fallos += 1
		print("FALLO ENTREVISTAS: ", msg)


func _nueva(datos: Dictionary, semilla: int) -> MotorTurno:
	var resp: Array[Dictionary] = []
	for pr in datos["ideologia"]["preguntas"]:
		resp.append(pr["opciones"][1])
	return Partida.crear(datos, semilla, GeneradorPartido.construir_partido("Ent", "ENT", "metropolitana", resp, datos["ideologia"]))


func _campana(m: MotorTurno, elegir: int) -> Array:
	## Juega la primera vuelta respondiendo cada entrevista con la opción `elegir`; devuelve [{medio, tema, huella}].
	var vistas: Array = []
	var nsem := int(m.catalogo_leyes["hemiciclo"]["semanas_campana"])
	for _s in range(nsem - 1):
		var evs := m.ultimos_eventos
		for ev in evs:
			if String(ev["id"]).begins_with(CampanaDecisiones.PREFIJO + EntrevistasCampana.TIPO):
				var p := m.mod.campana_dec.pendiente()
				var r := m.eventos.decidir(String(ev["id"]), elegir)
				vistas.append({"medio": String(p["medio"]), "tema": String(p["tema"]), "ok": bool(r.get("ok", false)), "titulo": String(ev["titulo"]), "desc": String(ev["descripcion"]), "n": (ev["opciones"] as Array).size()})
		m.terminar_turno()
	return vistas


func _init() -> void:
	var datos := Datos.cargar_todo()
	var c: Dictionary = datos["leyes"]["entrevistas_campana"]
	# 1) En sus semanas llega una entrevista con 3 respuestas; se puede responder; el tema no se repite en la campaña.
	var pares := {}
	var temas_ok := true
	for semilla in range(400, 424):
		var m := _nueva(datos, semilla)
		var v := _campana(m, semilla % 3)
		_check(v.size() == (c["semanas"] as Array).size(), "semilla %d: %d entrevistas en la primera vuelta (%d)" % [semilla, (c["semanas"] as Array).size(), v.size()])
		var temas := {}
		for x in v:
			_check(bool(x["ok"]) and int(x["n"]) == 3 and String(x["titulo"]) != "" and not String(x["desc"]).contains("{"), "la entrevista se responde y su texto está completo")
			if temas.has(x["tema"]):
				temas_ok = false
			temas[x["tema"]] = true
			pares["%s/%s" % [x["medio"], x["tema"]]] = true
		m.cerrar()
	_check(temas_ok, "el tema no se repite en una campaña")
	_check(pares.size() >= 14, "variedad: al menos 14 combinaciones de medio y tema en 24 campañas (%d)" % pares.size())
	# 2) El medio cambia lo que deja cada estilo; las apuestas tienen riesgo.
	var m2 := _nueva(datos, 431)
	var p_mat := {"medio": "matinal", "tema": "pensiones"}
	var p_dia := {"medio": "diario", "tema": "pensiones"}
	var o_mat := EntrevistasCampana.opciones(m2, p_mat)
	var o_dia := EntrevistasCampana.opciones(m2, p_dia)
	_check(float(o_dia[0]["huella"]) > float(o_mat[0]["huella"]) and float(o_mat[1]["huella"]) > float(o_dia[1]["huella"]), "el diario premia las cifras y el matinal la cercanía")
	_check(float(o_mat[2]["huella"]) < 0.0, "esquivar deja huella negativa")
	var o_viv := EntrevistasCampana.opciones(m2, {"medio": "en_vivo", "tema": "rival"})
	_check(o_viv[0].has("riesgo_inverso") and float(o_viv[0]["riesgo_inverso"]) > float(EntrevistasCampana.opciones(m2, {"medio": "diario", "tema": "rival"})[0]["riesgo_inverso"]), "en vivo, atacar al rival es más riesgoso")
	m2.cerrar()
	# 3) Responder deja huella hasta la elección, y el replay da lo mismo.
	var m3 := _nueva(datos, 437)
	_campana(m3, 0)
	var de_ent := m3.mod.campana_dec.historial().filter(func(x: Dictionary) -> bool: return String(x["fuente"]) == EntrevistasCampana.TIPO)
	_check(de_ent.size() == (c["semanas"] as Array).size(), "cada entrevista respondida deja su huella (%d)" % de_ent.size())
	var g: Dictionary = JSON.parse_string(JSON.stringify(m3.estado.exportar_guardado(Datos.huella(datos))))
	var re := Partida.reproducir(datos, g)
	_check(re != null and re.estado.calcular_huella() == m3.estado.calcular_huella(), "el replay con entrevistas da el mismo estado")
	if re != null:
		re.cerrar()
	m3.cerrar()
	print("ENTREVISTAS CAMPANA: %s" % ("OK" if _fallos == 0 else "%d fallos" % _fallos))
	quit(1 if _fallos > 0 else 0)
