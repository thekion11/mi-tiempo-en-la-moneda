extends SceneTree
## §R13: primarias internas al final de la oposición (PrimariasPartido). Se pueden perder: el periodo cierra como derrota, con su final
## propio, y la carrera sigue en otra oposición. Las acciones ofensivas que salen mal restan apoyo interno. Deterministas y sin consumir el
## azar de la partida. La pestaña de la oposición las muestra en palabras.

var _fallos := 0


func _check(cond: bool, msg: String) -> void:
	if not cond:
		_fallos += 1
		print("FALLO PRIMARIAS: ", msg)


func _en_oposicion(datos: Dictionary, semilla: int) -> MotorTurno:
	## Una partida que pierde la primera elección y queda en la oposición (prueba semillas hasta encontrarla).
	for k in range(40):
		var resp: Array[Dictionary] = []
		for p in datos["ideologia"]["preguntas"]:
			resp.append(p["opciones"][0])
		var m := Partida.crear(datos, semilla + k * 1000, GeneradorPartido.construir_partido("Pri", "PRI", "metropolitana", resp, datos["ideologia"]))
		for _s in range(int(datos["leyes"]["hemiciclo"]["semanas_campana"])):
			m.terminar_turno()
		var r := m.resolver_eleccion_presidencial()
		if bool(r["balotaje"]):
			m.iniciar_turno()
			for _s in range(int(datos["leyes"]["hemiciclo"]["semanas_balotaje"])):
				m.terminar_turno()
			m.resolver_eleccion_presidencial()
		if m.estado.etapa == "derrota_electoral":
			m.continuar_carrera()
			m.iniciar_turno()
			if m.estado.etapa == "oposicion":
				return m
		m.cerrar()
	return null


func _hasta_el_fin(m: MotorTurno, cohesion: float, pri: float, aprobacion: float = -1.0) -> void:
	## Juega la oposición hasta el final forzando la cohesión y lo que dejaron las acciones ofensivas (y la aprobación, si se da).
	var g := 0
	while m.estado.etapa == "oposicion" and g < 80:
		g += 1
		m.estado.indicadores["cohesion"] = cohesion
		m.estado.opo["pri"] = pri
		if aprobacion >= 0.0:
			m.estado.indicadores["aprobacion"] = aprobacion
			m.estado.extra["castigo_derrota"] = 0.0
		m.terminar_turno()


func _init() -> void:
	var datos := Datos.cargar_todo()
	var c: Dictionary = datos["leyes"]["primarias_partido"]
	# 1) Apoyo interno: partes, nivel y retador; la vía independiente no tiene primarias.
	var m := _en_oposicion(datos, 310)
	_check(m != null, "alguna partida llega a la oposición")
	if m == null:
		quit(1)
		return
	_check(PrimariasPartido.aplica(m), "en la oposición hay primarias")
	var a := PrimariasPartido.apoyo(m)
	_check((a["partes"] as Array).size() == 6 and String(a["nivel"]) in ["comodo", "peleado", "riesgo"], "el apoyo trae sus seis causas y un nivel")
	_check(not (a["retador"] as Dictionary).is_empty() and String(a["retador"]["nombre"]) != "", "hay un retador con nombre")
	_check(is_equal_approx(float(PrimariasPartido.apoyo(m)["total"]), float(a["total"])), "el apoyo es determinista")
	m.estado.partido["afiliacion"] = "independiente"
	_check(not PrimariasPartido.aplica(m), "la vía independiente no tiene primarias de partido")
	m.estado.partido["afiliacion"] = "propio"
	# 2) Las acciones ofensivas que salen mal restan; las que salen bien suman.
	var st := {}
	PrimariasPartido.registrar_accion(m, st, "interpelar", false)
	_check(is_equal_approx(float(st["pri"]), float(c["oposicion"]["interpelar"]["mal"])), "una interpelación fallida resta apoyo interno")
	PrimariasPartido.registrar_accion(m, st, "acusar", true)
	_check(is_equal_approx(float(st["pri"]), float(c["oposicion"]["interpelar"]["mal"]) + float(c["oposicion"]["acusar"]["ok"])), "una acusación aprobada suma")
	# 3) Con el partido dividido y todo saliendo mal se pierden: derrota con final propio, y la carrera sigue en la oposición.
	var azar := m.rng.state
	var antes := m.estado.dias_carrera
	_hasta_el_fin(m, 0.0, -float(c["tope_oposicion"]))
	_check(m.estado.etapa == "derrota_electoral" and bool(m.estado.resultado_final.get("primarias", false)), "con todo en contra se pierden las primarias")
	_check(bool(m.estado.extra.get("primarias", {}).get("gana", true)) == false and float(m.estado.extra["primarias"]["voto"]) < float(c["umbral"]), "el resultado queda guardado para la pantalla")
	_check(m.estado.dias_carrera > antes, "los días de la oposición cuentan en la carrera")
	var epi := m.mandato.epilogo()
	_check(String(epi["id"]) == "derrota_primarias", "el final es «Tu partido eligió a otro» (%s)" % String(epi["id"]))
	_check(String(epi["texto"]).contains(String(m.estado.ultima_eleccion.get("retador", "???"))), "el final nombra al retador")
	m.continuar_carrera()
	m.iniciar_turno()
	_check(m.estado.etapa == "oposicion", "tras perder las primarias la carrera sigue en otra oposición")
	_check(azar != 0, "la partida tiene azar propio")
	m.cerrar()
	# 4) Con el partido unido y la oposición bien jugada se ganan y viene la campaña.
	var m2 := _en_oposicion(datos, 410)
	if m2 != null:
		_hasta_el_fin(m2, 100.0, float(c["tope_oposicion"]), 70.0)
		Bots.jugar_previa(m2)  # 27-dic-2026: ganadas las primarias, etapa previa corta antes de la campaña
		_check(m2.estado.etapa == "campana" and bool(m2.estado.extra.get("primarias", {}).get("gana", false)), "con todo a favor se ganan las primarias (%s, %s)" % [m2.estado.etapa, str(m2.estado.extra.get("primarias", {}))])
		# 6) La pestaña de la oposición: tarjeta de primarias con nivel en palabras y cuatro pestañas.
		m2.cerrar()
	# 5) Sin tocar nada, el replay da las mismas primarias (gane o pierda).
	var m4 := _en_oposicion(datos, 610)
	if m4 != null:
		var g := 0
		while m4.estado.etapa == "oposicion" and g < 80:
			g += 1
			m4.terminar_turno()
		var gl: Dictionary = JSON.parse_string(JSON.stringify(m4.estado.exportar_guardado(Datos.huella(datos))))
		var re := Partida.reproducir(datos, gl)
		_check(not m4.estado.extra.get("primarias", {}).is_empty() and re != null and re.estado.calcular_huella() == m4.estado.calcular_huella() and re.estado.etapa == m4.estado.etapa, "el replay da las mismas primarias")
		if re != null:
			re.cerrar()
		m4.cerrar()
	var m3 := _en_oposicion(datos, 510)
	if m3 != null:
		var panel := PanelOposicion.crear(m3, func(_t: String) -> void: pass)
		root.add_child(panel)
		_check(panel.find_child("TarjetaPrimarias", true, false) != null, "el panel muestra las primarias")
		var fila := panel.find_child("PestanasOposicion", true, false)
		_check(fila != null and fila.get_child_count() == 4, "cuatro pestañas: Postura, Fiscalizar, Leyes y Alianza")
		var texto := ""
		for l in panel.find_children("", "Label", true, false):
			texto += (l as Label).text + "\n"
		for b in panel.find_children("", "Button", true, false):
			texto += (b as Button).text + "\n"
		_check(not texto.contains("×"), "sin multiplicadores crípticos («×») en el panel")
		_check(texto.contains("Vas cómodo") or texto.contains("Vas peleado") or texto.contains("Vas en riesgo"), "el nivel va en palabras")
		var visibles := 0
		for k in ["postura", "fiscalizar", "leyes", "alianza"]:
			var sc := panel.find_child("Pestana_" + k, true, false) as Control
			visibles += 1 if sc != null and sc.visible else 0
		_check(visibles == 1, "se ve una pestaña a la vez (%d)" % visibles)
		panel.queue_free()
		m3.cerrar()
	print("PRIMARIAS: %s" % ("OK" if _fallos == 0 else "%d fallos" % _fallos))
	quit(1 if _fallos > 0 else 0)
