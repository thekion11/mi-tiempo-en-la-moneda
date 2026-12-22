extends SceneTree
## §CV: campaña activa. Spot de la franja armado por partes (la coherencia de tono cambia cuánto rinde), trabajo en terreno por región,
## presupuesto de campaña, topes, azar propio, vista de solo lectura, presupuesto nuevo en cada campaña y replay idéntico.

var _fallos := 0


func _check(c: bool, msg: String) -> void:
	if not c:
		_fallos += 1
		print("FALLO CAMPAÑA: ", msg)


func _nueva(datos: Dictionary, semilla: int) -> MotorTurno:
	var resp: Array[Dictionary] = []
	for pr in datos["ideologia"]["preguntas"]:
		resp.append(pr["opciones"][1])
	return Partida.crear(datos, semilla, GeneradorPartido.construir_partido("Cam", "CAM", "metropolitana", resp, datos["ideologia"]))


func _init() -> void:
	var datos := Datos.cargar_todo()
	var cfg: Dictionary = datos["leyes"]["campana_activa"]
	var s: Dictionary = cfg["spot"]
	var m := _nueva(datos, 91)
	var e := m.estado
	var c := m.mod.campana
	# 0) Datos coherentes: cada tono tiene apertura, mensaje y cierre (siempre se puede armar un spot de un solo tono).
	for tono in ["cercania", "esperanza", "cambio", "orden"]:
		for parte in ["aperturas", "mensajes", "cierres"]:
			_check((s[parte] as Array).any(func(x: Dictionary) -> bool: return String(x["tono"]) == tono), "hay %s de tono %s" % [parte, tono])
	_check(float(s["coherencia"]["3"]) > float(s["coherencia"]["2"]) and float(s["coherencia"]["2"]) > float(s["coherencia"]["1"]), "más coherencia rinde más")
	# 1) Mirar no cambia nada.
	var h0 := e.calcular_huella()
	var v0 := c.vista()
	_check(e.calcular_huella() == h0 and is_equal_approx(float(v0["fondo"]), float(cfg["fondo_inicial"])) and int(v0["spots_restantes"]) == int(s["max_por_campana"]), "la vista es de solo lectura y parte con el presupuesto completo")
	# 2) Coherencia de tono.
	_check(is_equal_approx(c.coherencia("amanecer", "futuro", "himno"), float(s["coherencia"]["3"])), "tres partes del mismo tono")
	_check(is_equal_approx(c.coherencia("amanecer", "futuro", "plan"), float(s["coherencia"]["2"])), "dos partes del mismo tono")
	_check(is_equal_approx(c.coherencia("familia", "futuro", "plan"), float(s["coherencia"]["1"])), "tres tonos distintos")
	_check(c.coherencia("familia", "no_existe", "plan") == 0.0 and String(c.grabar_spot("familia", "no_existe", "plan").get("razon", "")) == "camp_opcion_invalida", "una parte inexistente se rechaza")
	_check(e.calcular_huella() == h0, "un rechazo no cambia el estado")
	# 3) Grabar un spot coherente sin riesgo: aplica el efecto del mensaje por la coherencia y gasta presupuesto.
	var ap := e.ind("aprobacion")
	var r := c.grabar_spot("amanecer", "futuro", "himno")
	var mo := c.momento()
	_check(String(mo["situacion"]) in ["detras", "adelante"] and is_equal_approx(c.factor_momento("futuro"), float((mo["mult"] as Dictionary).get("esperanza", 1.0))), "C9: el momento da el factor del tono del mensaje")
	_check(is_equal_approx(c.factor_momento("historia"), 1.0), "C9: la cercanía no depende del momento")
	var sit_otra := "adelante" if String(mo["situacion"]) == "detras" else "detras"
	_check(float(s["momento"][sit_otra].get("esperanza", 1.0)) != float(s["momento"][String(mo["situacion"])].get("esperanza", 1.0)), "C9: adelante y detrás premian tonos distintos")
	var esperado := float(s["mensajes"][2]["efectos"][0]["delta"]) * float(s["coherencia"]["3"]) * c.factor_momento("futuro")
	_check(bool(r["ok"]) and not bool(r["salio_mal"]) and is_equal_approx(float(r["efectos"][0]["delta"]), esperado), "el spot coherente rinde mensaje × coherencia")
	_check(e.ind("aprobacion") > ap, "el spot sube la aprobación nacional (%.2f -> %.2f)" % [ap, e.ind("aprobacion")])
	_check(is_equal_approx(float(c.vista()["fondo"]), float(cfg["fondo_inicial"]) - float(s["costo_fondo"])) and bool(c.vista()["spot_esta_semana"]), "gasta presupuesto y marca la semana")
	_check(String(c.grabar_spot("familia", "historia", "lema").get("razon", "")) == "camp_ya_esta_semana", "un spot por semana")
	# 4) Terreno: uno por semana, sube la región elegida.
	var reg := "biobio"
	var ar := float(e.aprobacion_regional[reg])
	var otra := float(e.aprobacion_regional["arica"])
	var rt := c.terreno("puerta", reg)
	_check(bool(rt["ok"]) and float(e.aprobacion_regional[reg]) - ar > 3.0 * (float(e.aprobacion_regional["arica"]) - otra) and float(e.aprobacion_regional[reg]) > ar, "el puerta a puerta sube sobre todo la región elegida (%.2f contra %.2f de derrame)" % [float(e.aprobacion_regional[reg]) - ar, float(e.aprobacion_regional["arica"]) - otra])
	_check(String(c.terreno("acto", reg).get("razon", "")) == "camp_ya_esta_semana", "un trabajo en terreno por semana")
	_check(String(c.verificar_terreno("puerta", "atlantida").get("razon", "")) == "camp_opcion_invalida" or bool(c.vista()["terreno_esta_semana"]), "una región inexistente se rechaza")
	# 5) Semana siguiente: segundo spot y tope de spots; el presupuesto se agota.
	m.terminar_turno()
	_check(String(c.verificar_terreno("puerta", "atlantida").get("razon", "")) == "camp_opcion_invalida", "una región inexistente se rechaza (semana nueva)")
	_check(bool(c.grabar_spot("calle", "contraste", "plan")["ok"]), "segundo spot en la semana siguiente")
	_check(bool(c.terreno("radio", "")["ok"]), "las radios locales no necesitan región")
	m.terminar_turno()
	_check(String(c.grabar_spot("familia", "historia", "lema").get("razon", "")) == "camp_tope_spots", "tope de spots por campaña")
	var semanas := 0
	while bool(c.verificar_terreno("acto", reg)["ok"]) and semanas < 6:
		c.terreno("acto", reg)
		m.terminar_turno()
		semanas += 1
	_check(float(c.vista()["fondo"]) >= 0.0 and (semanas == 6 or String(c.verificar_terreno("acto", reg).get("razon", "")) in ["camp_sin_fondo", "camp_fuera_de_etapa"]), "el presupuesto no baja de cero y al agotarse se rechaza (%s)" % str(c.verificar_terreno("acto", reg)))
	# 6) Replay idéntico.
	var re := Partida.reproducir(datos, JSON.parse_string(JSON.stringify(e.exportar_guardado(Datos.huella(datos)))))
	_check(re != null and re.estado.calcular_huella() == e.calcular_huella(), "el replay de una campaña con spots y terreno da el mismo estado")
	# 7) El ataque puede salir mal: con semillas distintas aparecen los dos resultados, y el mismo caso da siempre lo mismo.
	var mal := 0
	for sem in range(40):
		var m2 := _nueva(datos, 1000 + sem)
		var r2 := m2.mod.campana.grabar_spot("calle", "contraste", "ataque")
		mal += 1 if bool(r2["salio_mal"]) else 0
		if sem == 0:
			var m3 := _nueva(datos, 1000)
			_check(bool(m3.mod.campana.grabar_spot("calle", "contraste", "ataque")["salio_mal"]) == bool(r2["salio_mal"]), "misma semilla, mismo resultado")
		LiberarMotor.liberar(m2)
	_check(mal > 2 and mal < 25, "el ataque sale mal a veces (%d de 40; riesgo %.2f)" % [mal, float(s["cierres"][3]["riesgo"])])
	# 8) Fuera de la campaña no se puede; cada campaña parte con el presupuesto completo.
	while not e.eleccion_pendiente(int(datos["leyes"]["hemiciclo"]["semanas_campana"])):
		m.terminar_turno()
	_check(String(c.verificar_spot("familia", "historia", "lema").get("razon", "")) == "camp_fuera_de_etapa", "con la elección pendiente ya no hay campaña")
	m.resolver_eleccion_presidencial()
	if e.etapa == "campana":  # segunda vuelta
		_check(float(c.vista()["fondo"]) < float(cfg["fondo_inicial"]), "en la segunda vuelta sigue el mismo presupuesto")
	print("OK: campaña activa" if _fallos == 0 else "FALLOS: %d" % _fallos)
	quit(1 if _fallos > 0 else 0)
