extends SceneTree
## §CS: oposición activa. Postura (cambia cuánto rinden las cartas de oposición), duración elegible, comisiones con beneficio semanal,
## mesa con el gobierno, crítica y bancada; con topes por semana y por periodo, azar propio y replay idéntico.

var _fallos := 0


func _check(c: bool, msg: String) -> void:
	if not c:
		_fallos += 1
		print("FALLO OPOSICION: ", msg)


func _en_oposicion(datos: Dictionary, semilla: int) -> MotorTurno:
	var resp: Array[Dictionary] = []
	for pr in datos["ideologia"]["preguntas"]:
		resp.append(pr["opciones"][1])
	# La semilla es un punto de partida: con otro mazo una campaña sin cartas puede no terminar en la oposición
	# (p. ej. pasa a segunda vuelta), así que se prueba la siguiente hasta llegar a ella.
	var m: MotorTurno = null
	for k in range(20):
		m = Partida.crear(datos, semilla + k * 1000, GeneradorPartido.construir_partido("Opo", "OPO", "metropolitana", resp, datos["ideologia"]))
		for _i in range(int(datos["leyes"]["hemiciclo"]["semanas_campana"])):
			m.terminar_turno()
		m.resolver_eleccion_presidencial()  # sin promesas: derrota
		m.continuar_carrera()
		m.iniciar_turno()
		if m.estado.etapa == "oposicion":
			return m
	return m


func _init() -> void:
	var datos := Datos.cargar_todo()
	var cfg: Dictionary = datos["leyes"]["oposicion_activa"]
	var m := _en_oposicion(datos, 77)
	var e := m.estado
	_check(e.etapa == "oposicion", "la partida de prueba llega a la oposición (%s)" % e.etapa)
	# 0) Mirar no cambia nada: la vista es de solo lectura.
	var huella0 := e.calcular_huella()
	var v0 := m.oposicion.vista()
	_check(e.calcular_huella() == huella0 and String(v0["postura"]) == "" and int(v0["semanas"]) == int(datos["leyes"]["oposicion"]["semanas"]), "mirar la oposición no cambia el estado; sin elegir, dura lo de siempre")
	# 1) Postura: la primera es gratis; cambia cuánto rinden las cartas de oposición; cambiarla cuesta capital.
	var carta := {"categoria": "oposicion"}
	_check(m.oposicion.multiplicador(carta, {"ind": "rival"}) == 1.0, "sin postura las cartas rinden lo normal")
	var cap := e.ind("capital")
	_check(bool(m.oposicion.actuar("postura", "dura")["ok"]) and e.ind("capital") == cap, "la primera postura es gratis")
	var dura: Dictionary = cfg["posturas"][0]
	_check(is_equal_approx(m.oposicion.multiplicador(carta, {"ind": "rival"}), float(dura["mult"]["rival"])) and m.oposicion.multiplicador({"categoria": "obras"}, {"ind": "rival"}) == 1.0 and m.oposicion.multiplicador(carta, {"ind": "cohesion"}) == 1.0, "oposición dura: desgastas más al gobierno; no cambia otras cartas ni otros indicadores")
	_check(String(m.oposicion.actuar("postura", "dura").get("razon", "")) == "opo_opcion_invalida", "elegir la misma postura se rechaza")
	e.indicadores["capital"] = 40.0
	_check(bool(m.oposicion.actuar("postura", "dialogante")["ok"]) and is_equal_approx(e.ind("capital"), 40.0 - float(cfg["costo_cambio_postura"])), "cambiar de postura cuesta capital")
	# 2) Duración: se elige al principio; el periodo dura lo elegido.
	_check(bool(m.oposicion.actuar("duracion", "larga")["ok"]) and m.oposicion.semanas() == int(cfg["duraciones"]["larga"]["semanas"]), "se puede elegir la oposición larga al empezar")
	# 3) Comisión: cuesta capital, una negociación por semana, tope de comisiones, y su beneficio llega cada semana.
	e.indicadores["cohesion"] = 90.0  # peso alto en el Congreso: la negociación casi siempre resulta
	var obtenidas := 0
	var intentos := 0
	var ids: Array = (cfg["comisiones"] as Array).map(func(c: Dictionary) -> String: return String(c["id"]))
	while obtenidas < int(cfg["max_comisiones"]) and intentos < 30:
		e.indicadores["capital"] = 40.0
		var libre: String = ids.filter(func(i: String) -> bool: return not (m.oposicion.vista()["comisiones"] as Array).has(i))[0]
		var r := m.oposicion.actuar("comision", libre)
		_check(bool(r["ok"]), "negociar una comisión es posible (%s)" % str(r.get("razon", "")))
		_check(is_equal_approx(e.ind("capital"), 40.0 - float(cfg["costo_comision"])), "negociar cuesta capital, resulte o no")
		obtenidas = (m.oposicion.vista()["comisiones"] as Array).size()
		if obtenidas < int(cfg["max_comisiones"]):
			var otra: String = ids.filter(func(i: String) -> bool: return not (m.oposicion.vista()["comisiones"] as Array).has(i)).back()
			_check(String(m.oposicion.actuar("comision", otra).get("razon", "")) == "opo_ya_esta_semana", "una negociación por semana")
		intentos += 1
		m.terminar_turno()
	_check(obtenidas == int(cfg["max_comisiones"]), "con buen peso en el Congreso se consiguen las %d comisiones (%d en %d intentos)" % [int(cfg["max_comisiones"]), obtenidas, intentos])
	e.indicadores["capital"] = 40.0
	_check(String(m.oposicion.actuar("comision", ids[5]).get("razon", "")) == "opo_tope_comisiones", "no se preside más del tope")
	if (m.oposicion.vista()["comisiones"] as Array).has("hacienda"):
		e.indicadores["capital"] = 40.0
		m.oposicion.amanecer()
		_check(e.ind("capital") > 40.0, "la Comisión de Hacienda da capital cada semana")
	# 4) Mesa con el gobierno: separación entre mesas y tope del periodo.
	var r_mesa := m.oposicion.actuar("mesa", "apoyo_condicionado")
	_check(bool(r_mesa["ok"]) and not (r_mesa["efectos"] as Array).is_empty(), "sentarse a la mesa aplica su resultado (%s)" % ("acuerdo" if bool(r_mesa.get("exito", false)) else "fracaso"))
	m.terminar_turno()
	_check(String(m.oposicion.actuar("mesa", "levantarse").get("razon", "")) == "opo_ya_esta_semana", "entre una mesa y otra pasan semanas")
	# 5) Criticar y bancada: una vez por semana cada una; no consumen el azar de la partida.
	var azar := m.rng.state
	var rival := e.ind("rival")
	var r_cri := m.oposicion.actuar("criticar", "economia")
	_check(bool(r_cri["ok"]) and (e.ind("rival") < rival) == bool(r_cri["exito"]), "criticar desgasta al gobierno si sale bien")
	_check(String(m.oposicion.actuar("criticar", "seguridad").get("razon", "")) == "opo_ya_esta_semana", "una crítica por semana")
	var coh := e.ind("cohesion")
	e.indicadores["cohesion"] = 50.0
	_check(bool(m.oposicion.actuar("bancada", "ordenar")["ok"]) and e.ind("cohesion") > 50.0, "ordenar la bancada sube la cohesión")
	_check(m.rng.state == azar and coh > 0.0, "las acciones de oposición no consumen el azar de la partida")
	# 6) Replay idéntico y entradas en el guardado.
	var huella := e.calcular_huella()
	var g: Dictionary = JSON.parse_string(JSON.stringify(e.exportar_guardado(Datos.huella(datos))))
	_check((g["entradas"] as Array).filter(func(x: Dictionary) -> bool: return String(x["tipo"]) == "opo").size() >= 6, "las acciones de oposición están en el guardado")
	# (los indicadores forzados por la prueba no se reproducen: se compara una partida sin trampas)
	var limpio := _en_oposicion(datos, 91)
	limpio.oposicion.actuar("postura", "propositiva")
	limpio.oposicion.actuar("criticar", "probidad")
	limpio.oposicion.actuar("bancada", "libertad")
	limpio.terminar_turno()
	limpio.oposicion.actuar("comision", "seguridad")
	limpio.oposicion.actuar("mesa", "proyecto_propio")
	limpio.terminar_turno()
	var gl: Dictionary = JSON.parse_string(JSON.stringify(limpio.estado.exportar_guardado(Datos.huella(datos))))
	var re := Partida.reproducir(datos, gl)
	_check(re != null and re.estado.calcular_huella() == limpio.estado.calcular_huella(), "el replay de una oposición con acciones da el mismo estado")
	if re != null:
		re.cerrar()
	limpio.cerrar()
	# 7) Fuera de la oposición nada de esto se puede hacer, y el periodo largo termina cuando corresponde.
	var m2 := _en_oposicion(datos, 78)
	m2.oposicion.actuar("duracion", "larga")
	var semanas := 0
	var a_previa := PreviaCiclos.semanas_de_la_oposicion(m2)  # 27-dic-2026: las que pasan a la etapa previa corta si el salto no las cubre
	while m2.estado.etapa == "oposicion" and semanas < 80:
		m2.terminar_turno()
		semanas += 1
	_check(a_previa == 0, "tras una derrota el salto a la elección siguiente cubre la etapa previa corta: la oposición no se acorta (%d)" % a_previa)
	var tras_opo := m2.estado.etapa == "previa" or bool(m2.estado.resultado_final.get("primarias", false))  # 27-dic: etapa previa corta; §R13: o se perdieron las primarias
	_check(semanas == int(cfg["duraciones"]["larga"]["semanas"]) - a_previa and tras_opo, "la oposición larga dura %d semanas y después vienen las primarias y la campaña (%d)" % [int(cfg["duraciones"]["larga"]["semanas"]), semanas])
	_check(String(m2.oposicion.actuar("criticar", "economia").get("razon", "")) == "opo_fuera_de_etapa" and m2.oposicion.multiplicador(carta, {"ind": "rival"}) == 1.0, "en campaña no hay acciones de oposición ni multiplicadores")
	m2.cerrar()
	# 8) Pantalla: se arma, sus botones miden 44 px o más, y al tocar uno llega el aviso.
	var m4 := _en_oposicion(datos, 79)
	var avisos: Array[String] = []
	var panel := PanelOposicion.crear(m4, func(t: String) -> void: avisos.append(t))
	root.add_child(panel)
	var botones := panel.find_children("", "Button", true, false)
	_check(botones.size() >= 3 + 2 + 6 + 3 + 3 + 2, "el panel trae posturas, duraciones, comisiones, mesa, críticas y bancada (%d botones)" % botones.size())
	for b in botones:
		_check((b as Button).custom_minimum_size.y >= 44.0, "cada botón mide al menos 44 px")
	for b in botones:
		if String(b.get_meta("accion", "")) == "criticar:economia":
			(b as Button).pressed.emit()
	_check(avisos.size() == 1 and (avisos[0].begins_with("La crítica caló") or avisos[0].begins_with("La crítica se devolvió")) and RegEx.create_from_string("\\d\\.\\d").search(avisos[0]) == null, "al criticar llega el aviso con lo que pasó, con coma decimal: %s" % str(avisos))
	panel.queue_free()
	m4.cerrar()
	m.cerrar()
	print("OPOSICION ACTIVA: %s" % ("OK" if _fallos == 0 else "%d fallos" % _fallos))
	quit(1 if _fallos > 0 else 0)
