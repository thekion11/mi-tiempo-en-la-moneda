extends SceneTree
## Tres fallas del repaso de variantes (dueño, 28-dic-2026: «ve que todas las varrienates tengan sentido»; docs/DECISIONES.md «Tres fallas graves»):
## un incendio apagado a tiempo no quema casas, «Asumes cuesta arriba» baja de verdad la aprobación al asumir y la segunda vuelta dice en
## todas partes el mismo umbral con que se decide.

var _fallos := 0


func _check(c: bool, msg: String) -> void:
	if not c:
		_fallos += 1
		print("FALLO GRAVES: ", msg)


func _init() -> void:
	var datos := Datos.cargar_todo()
	_incendio(datos)
	_cuesta_arriba(datos)
	_segunda_vuelta(datos)
	print("test_graves_repaso: OK" if _fallos == 0 else "test_graves_repaso: %d FALLOS" % _fallos)
	quit(_fallos)


func _partido(datos: Dictionary, dif: String = "normal") -> Dictionary:
	var resp: Array[Dictionary] = []
	for p in datos["ideologia"]["preguntas"]:
		resp.append(p["opciones"][1])
	var x := GeneradorPartido.construir_partido("Prueba", "PRU", "metropolitana", resp, datos["ideologia"])
	x["dificultad"] = dif
	return x


func _incendio(datos: Dictionary) -> void:
	var m := Partida.crear(datos, 41, _partido(datos))
	m.estado.etapa = "gobierno"
	var ev: Dictionary = m.eventos._por_id["evt_cri_incendio"]
	for i in range((ev["opciones"] as Array).size()):
		var va := String((ev["opciones"][i] as Dictionary).get("cadena", {}).get("evento", ""))
		_check(va != "evt_cad_inc_volver", "apagar el incendio (opción %d) no lleva a las casas quemadas" % i)
		if i in [0, 1]:
			_check(va == "evt_cad_inc_culpa", "un incendio apagado sigue con la investigación (opción %d: «%s»)" % [i, va])
	for i in [0, 1]:  # si llegó a las casas, el capítulo de reconstruir sigue ahí
		_check(String(m.eventos._por_id["evt_cad_incendio_urbano"]["opciones"][i]["cadena"]["evento"]) == "evt_cad_inc_volver", "el incendio que llegó a las casas lleva a reconstruir")
	for caso in [[-1, 0, "evt_cad_inc_verano"], [-1, 2, "evt_cad_inc_libre"], [0, 2, "evt_cad_inc_libre"], [1, 2, "evt_cad_inc_libre"], [2, 0, "evt_cad_inc_repite"], [2, 2, "evt_cad_inc_repite"]]:
		m.estado.decisiones.clear()
		m.estado.eventos_ocurridos["evt_cri_incendio"] = 10
		m.estado.eventos_ocurridos["evt_cad_inc_culpa"] = 20
		m.estado.eventos_ocurridos.erase("evt_cad_inc_volver")
		if int(caso[0]) >= 0:
			m.estado.decisiones["evt_cad_inc_volver"] = int(caso[0])
			m.estado.eventos_ocurridos["evt_cad_inc_volver"] = 15
		m.estado.decisiones["evt_cad_inc_culpa"] = int(caso[1])
		var r := String(CrisisLargas.rama(m, m.eventos._por_id, "evt_cad_inc_verano")["id"])
		_check(r == String(caso[2]), "con casas=%d y culpa=%d llega %s (llegó %s)" % [caso[0], caso[1], caso[2], r])


func _foto(m: MotorTurno) -> float:
	## Aprobación en la foto con que parte el gobierno (Gestión › Indicadores y la vitrina).
	return float((m.mod.indices._st(false)["inicio"] as Dictionary)["v"]["aprobacion"])


func _cuesta_arriba(datos: Dictionary) -> void:
	var leyes: Dictionary = datos["leyes"]
	var cambio := float(DesafioSemanal.modificador(leyes, "cuesta_arriba")["indicadores"]["aprobacion"])
	var vistos := {}
	for s in range(1, 53):  # una semana por cada escenario de la rotación
		var c := DesafioSemanal.condiciones("2027-W%02d" % s, leyes, datos["regiones"], datos["ideologia"])
		var esc := String(c["rotacion"]["id"])
		if vistos.has(esc):
			continue
		vistos[esc] = true
		c["modificador"] = DesafioSemanal.modificador(leyes, "cuesta_arriba")
		var sin := c.duplicate()
		sin["modificador"] = {"id": "nada", "nombre": "", "descripcion": ""}
		var p := DesafioSemanal.partido(c, datos)
		_check(ValidarGuardado.partido_valido(p), "%s: el partido es válido" % esc)
		var m := Partida.crear(datos, int(c["semilla"]), p)
		var m0 := Partida.crear(datos, int(c["semilla"]), DesafioSemanal.partido(sin, datos))
		var dif := m.estado.ind("aprobacion") - m0.estado.ind("aprobacion")
		_check(m.estado.etapa == "gobierno" and dif < cambio * 0.6 and dif > cambio - 0.5, "%s: parte con %.1f puntos de aprobación (pedido %.0f)" % [esc, dif, cambio])
		var df := _foto(m) - _foto(m0)
		_check(df < cambio * 0.6 and df > cambio - 0.5, "%s: la foto con que parte el gobierno ya trae la baja (%.1f)" % [esc, df])
		m.terminar_turno()
		var g: Dictionary = JSON.parse_string(JSON.stringify(m.estado.exportar_guardado("x")))
		var r := Partida.reproducir(datos, g)
		_check(r != null and r.estado.calcular_huella() == m.estado.calcular_huella(), "%s: el desafío se reproduce exacto desde el guardado" % esc)
		if vistos.size() == 1:
			g["partido"]["desafio"]["aprobacion_al_asumir"] = "mucho"
			_check(not ValidarGuardado.guardado_valido(g), "un «al_asumir» que no es número se descarta")
	_check(vistos.size() >= 4, "se probaron los escenarios de la rotación (%d)" % vistos.size())


func _segunda_vuelta(datos: Dictionary) -> void:
	var h: Dictionary = datos["leyes"]["hemiciclo"]
	var decide := float(h["umbral_victoria_balotaje"])
	for dif in datos["leyes"]["dificultad"]["niveles"]:
		var primera := float(h["umbral_victoria_presidencial"]) + float(datos["leyes"]["dificultad"]["niveles"][dif]["umbral_delta"])
		var m := Partida.crear(datos, 41, _partido(datos, String(dif)))
		_check(is_equal_approx(UmbralEleccion.de_ronda(m), primera) and is_equal_approx(UmbralEleccion.de_ronda(m, 2), decide), "%s: umbral de cada vuelta" % dif)
		_check(is_equal_approx(float(m.estado.encuestas.back()["umbral"]), snappedf(primera, 0.1)), "%s: la encuesta de la primera vuelta" % dif)
		var res := {"balotaje": false, "voto_final": 0.0}
		var regional := {}
		for ap in range(46, 82, 3):  # con la aprobación que deje el voto entre el piso y el umbral se pasa a segunda vuelta
			m = Partida.crear(datos, 41, _partido(datos, String(dif)))
			while not m.estado.eleccion_pendiente(int(h["semanas_campana"])):
				m.terminar_turno()
			for id in m.estado.aprobacion_regional:
				m.estado.aprobacion_regional[id] = float(ap)
			m.regiones.recalcular(m.estado)
			regional = m.estado.aprobacion_regional.duplicate()
			res = m.resolver_eleccion_presidencial()
			if bool(res["balotaje"]):
				break
		if not bool(res["balotaje"]):
			_check(false, "%s: se esperaba segunda vuelta (voto %.1f)" % [dif, float(res["voto_final"])])
			continue
		var p := PantallaEleccion.crear(m, datos["regiones"], regional, res, func() -> void: pass)
		var aviso := ""
		for l in p.find_children("*", "Label", true, false):
			if (l as Label).text.contains(Idioma.t("Aviso: no llegaste al umbral, pero superaste el piso. Tienes %d semanas más de campaña para subir tu aprobación; en la segunda vuelta necesitas más del %.0f %%, sin ajuste por dificultad.") % [int(h["semanas_balotaje"]), decide]):
				aviso = (l as Label).text
		_check(aviso != "", "%s: el aviso pide %.0f %% para la segunda vuelta" % [dif, decide])
		p.free()
		m.iniciar_turno()
		_check(is_equal_approx(float(m.estado.encuestas.back()["umbral"]), decide), "%s: la encuesta de la segunda vuelta trae %.0f" % [dif, decide])
		m.estado.encuestas.back()["intencion"] = decide - 0.5
		_check(String(m.mod.campana.momento()["situacion"]) == "detras", "%s: con medio punto menos vas detrás" % dif)
		m.estado.encuestas.back()["intencion"] = decide + 0.5
		_check(String(m.mod.campana.momento()["situacion"]) == "adelante", "%s: con medio punto más vas adelante" % dif)
		while not m.estado.eleccion_pendiente(int(h["semanas_campana"])):
			m.terminar_turno()
		var fin := m.resolver_eleccion_presidencial()
		_check(int(fin["ronda"]) == 2 and is_equal_approx(float(fin["umbral"]), decide), "%s: la segunda vuelta se decide con %.0f" % [dif, decide])
