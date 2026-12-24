extends SceneTree
## §R12-estructura (dueño, 16-dic-2026: «no se puede organizar la estcutyra y decidir los primeros empelados en base a curruculum»): organigrama del
## partido (cargos opcionales, de quién depende cada uno, tramo de control) y contratación por currículum (rinde por oficio y fortaleza,
## pretensión en capital, riesgo de escándalo). Comprueba datos, reglas, efectos semanales, escándalos, replay y el panel.

var _fallos := 0


func _check(c: bool, msg: String) -> void:
	if not c:
		_fallos += 1
		print("FALLO ORGANIGRAMA: ", msg)


func _partido(datos: Dictionary) -> Dictionary:
	var resp: Array[Dictionary] = []
	for p in datos["ideologia"]["preguntas"]:
		resp.append(p["opciones"][1])
	var p := GeneradorPartido.construir_partido_afiliado("propio", {}, "S", "SSS", "metropolitana", resp, datos["ideologia"], datos["leyes"]["afiliacion"])
	p["previa"] = true
	p["semana_partido"] = true
	return p


func _init() -> void:
	var datos := Datos.cargar_todo()
	var cc: Dictionary = datos["leyes"]["partido_estructura"]["cargos"]
	var org: Dictionary = cc["organigrama"]
	_datos(cc)
	var m := Partida.crear(datos, 77, _partido(datos))
	var po := m.mod.partido
	var pe := m.mod.personal
	# 1) organigrama por omisión: sin cargos opcionales, presidencia en la raíz
	_check(pe.activo() and pe.puestos() == ["presidencia", "secretaria", "tesoreria", "vocero"], "por omisión existen los 4 cargos de §ER")
	_check(pe.opcionales() == ["jefatura_campana", "territorial"], "dos cargos opcionales por crear")
	var arbol := pe.vista()
	_check(arbol.size() == 4 and String(arbol[0]["puesto"]) == "presidencia" and int(arbol[0]["nivel"]) == 0, "la presidencia es la raíz del árbol")
	_check(pe.jefe("tesoreria") == "secretaria" and pe.opciones_jefe("presidencia").is_empty(), "la tesorería depende de la secretaría; la raíz no cambia")
	_check(String(po.actuar("cargo", "jefatura_campana", "fuentes").get("razon", "")) == "cargo_no_creado", "no se contrata en un cargo que no existe")
	# 2) crear un cargo y contratar mirando el currículum: rinde, pretensión
	_check(bool(pe.actuar("crear", "jefatura_campana")["ok"]) and pe.existe("jefatura_campana"), "crear la jefatura de campaña")
	_check(String(pe.actuar("crear", "jefatura_campana").get("razon", "")) == "opcion_invalida", "no se crea dos veces")
	_check(pe.candidatos("jefatura_campana").slice(0, 3).has("fuentes") and pe.rinde("jefatura_campana", "fuentes") == float(cc["multiplicador_oficio"]), "los de oficio van primero y rinden x oficio")
	_check(pe.rinde("secretaria", "sepulveda") == float(cc["multiplicador_fortaleza"]) and pe.rinde("vocero", "inostroza") == 1.0, "una fortaleza rinde algo más; sin ella, x1")
	var cap := m.estado.ind("capital")
	_check(bool(po.actuar("cargo", "jefatura_campana", "fuentes")["ok"]) and is_equal_approx(m.estado.ind("capital"), cap - pe.pretension("fuentes")), "contratar cobra la pretensión en capital")
	_check(pe.nivel_riesgo("fuentes") == "alto" and pe.nivel_riesgo("inostroza") == "bajo", "riesgo por tramos")
	# 3) sin jefatura: rinde la mitad y resta cohesión
	var ef := pe.efecto_semanal()
	var apr_sem := float(cc["puestos"]["jefatura_campana"]["semanal"]["aprobacion"]) * float(cc["multiplicador_oficio"])
	_check(is_equal_approx(float(ef["aprobacion"]), apr_sem * float(org["factor_sin_jefatura"])) and is_equal_approx(float(ef["cohesion"]), float(org["cohesion_sin_jefatura"])), "jefatura vacante: la mitad y menos cohesión")
	_check(bool(po.actuar("cargo", "presidencia", "valdes")["ok"]), "contratar la presidencia")
	ef = pe.efecto_semanal()
	_check(is_equal_approx(float(ef["aprobacion"]), apr_sem) and is_equal_approx(float(ef["cohesion"]), 0.0), "con la jefatura ocupada rinde completo")
	# 4) dependencias: cambiar, ciclos, tramo de control
	_check(bool(pe.actuar("crear", "territorial")["ok"]) and pe.jefe("territorial") == "secretaria", "la coordinación territorial nace bajo la secretaría")
	_check(bool(pe.actuar("depende", "territorial", "jefatura_campana")["ok"]) and pe.jefe("territorial") == "jefatura_campana", "cambiar de quién depende")
	_check(bool(pe.actuar("depende", "jefatura_campana", "secretaria")["ok"]), "la jefatura de campaña pasa bajo la secretaría")
	_check(String(pe.actuar("depende", "secretaria", "jefatura_campana").get("razon", "")) == "organigrama_ciclo", "sin ciclos en la cadena de mando")
	_check(bool(pe.actuar("depende", "jefatura_campana", "presidencia")["ok"]) and bool(pe.actuar("depende", "tesoreria", "presidencia")["ok"]), "volver bajo la presidencia")
	_check(pe.sobre_tramo("presidencia") and is_equal_approx(float(pe.efecto_semanal()["cohesion"]), float(org["cohesion_tramo"])), "cuatro cargos directos: demasiados frentes")
	_check(bool(pe.actuar("depende", "tesoreria", "secretaria")["ok"]) and not pe.sobre_tramo("presidencia"), "repartir los cargos arregla el tramo")
	# 5) suprimir: solo vacíos y sin dependientes
	_check(String(pe.actuar("suprimir", "jefatura_campana").get("razon", "")) == "cargo_ocupado", "no se suprime un cargo ocupado")
	_check(String(pe.actuar("suprimir", "presidencia").get("razon", "")) == "opcion_invalida", "los cargos de base no se suprimen")
	_check(bool(pe.actuar("crear", "territorial").get("ok", true)) == false and bool(pe.actuar("suprimir", "territorial")["ok"]) and not pe.existe("territorial"), "suprimir la coordinación territorial vacía")
	_check(bool(pe.actuar("crear", "territorial")["ok"]) and bool(po.actuar("cargo", "territorial", "cardenas")["ok"]), "volver a crearla y contratar")
	# 6) semana: efectos y escándalos deterministas; fuera de la semana del partido no se toca el organigrama
	var mil := po.militantes()
	var apr := m.estado.ind("aprobacion")
	var ef2 := pe.efecto_semanal()
	m.terminar_turno()
	_check(po.militantes() >= mil + int(float(ef2["militantes"])) - 1 and float(ef2["militantes"]) > 0.0, "la coordinación territorial suma militancia cada semana")
	_check(m.estado.ind("aprobacion") != apr, "la semana mueve la aprobación")
	_check(String(pe.actuar("crear", "territorial").get("razon", "")) == "fuera_semana_partido" and String(pe.actuar("depende", "tesoreria", "presidencia").get("razon", "")) == "fuera_semana_partido", "el organigrama se fija al cerrar la semana del partido")
	var r := Partida.reproducir(datos, JSON.parse_string(m.estado.exportar_json()))
	_check(r != null and r.mod.personal.existe("jefatura_campana") and r.mod.personal.jefe("tesoreria") == "secretaria" and r.estado.calcular_huella() == m.estado.calcular_huella(), "replay idéntico con el organigrama")
	if r != null:
		r.cerrar()
	_escandalo(datos)
	_panel(m)
	m.cerrar()
	print("test_organigrama_partido: ", "OK" if _fallos == 0 else "%d fallos" % _fallos)
	quit(1 if _fallos > 0 else 0)


func _datos(cc: Dictionary) -> void:
	var entorno := FichasPersonajes.entorno()
	var oficios := {}
	for k in cc["figuras_partido"]:
		var f: Dictionary = cc["figuras_partido"][k]
		for campo in ["nombre", "papel", "oficio", "edad", "estudios", "trayectoria", "fortalezas", "riesgo", "riesgo_texto", "pretension"]:
			_check(f.has(campo), "%s: currículum con «%s»" % [k, campo])
		for campo in ["estudios", "trayectoria", "riesgo_texto"]:
			_check(String(f.get(campo, "")).length() <= 260, "%s: «%s» de 260 caracteres o menos" % [k, campo])
		_check(cc["puestos"].has(String(f.get("oficio", ""))), "%s: su oficio es un cargo" % k)
		_check(entorno.has("partido:" + String(k)), "%s: tiene cara y ficha" % k)
		_check(float(f.get("riesgo", 0.0)) <= 0.1 and float(f.get("pretension", 0.0)) <= 2.0, "%s: riesgo y pretensión modestos" % k)
		oficios[String(f.get("oficio", ""))] = int(oficios.get(String(f.get("oficio", "")), 0)) + 1
	for p in cc["puestos"]:
		_check(int(oficios.get(String(p), 0)) >= 1, "el cargo %s tiene al menos un candidato de oficio" % p)
	_check(String(cc["nota"]).contains("ILUSTRATIVO") and String(cc["organigrama"]["nota"]).contains("ILUSTRATIVO"), "cifras rotuladas")


func _escandalo(datos: Dictionary) -> void:
	# Con riesgo 1 el escándalo llega la primera semana, una sola vez, y quita aprobación y cohesión.
	var d2: Dictionary = datos.duplicate(true)
	d2["leyes"]["partido_estructura"]["cargos"]["figuras_partido"]["aravena"]["riesgo"] = 1.0
	var m := Partida.crear(d2, 5, _partido(d2))
	_check(bool(m.mod.partido.actuar("cargo", "vocero", "aravena")["ok"]), "contratar al vocero arriesgado")
	var coh := m.estado.ind("cohesion")
	m.terminar_turno()
	var sem := m.mod.personal.escandalo("aravena")
	_check(sem >= 0 and m.estado.ind("cohesion") < coh, "escándalo: aparece y resta cohesión")
	m.terminar_turno()
	_check(m.mod.personal.escandalo("aravena") == sem, "un solo escándalo por persona")
	var otra := Partida.crear(d2, 5, _partido(d2))
	otra.mod.partido.actuar("cargo", "vocero", "aravena")
	otra.terminar_turno()
	_check(otra.mod.personal.escandalo("aravena") == sem, "misma semilla, mismo escándalo")
	otra.cerrar()
	m.cerrar()


func _panel(m: MotorTurno) -> void:
	# El panel después de la semana del partido: árbol a la vista, sin botones de contratar.
	var vista := PanelCargos.crear(m, Callable())
	_check(vista.find_child("Cargo_jefatura_campana", true, false) != null and vista.find_child("EfectoSemanal", true, false) != null, "el organigrama queda a la vista")
	_check(vista.find_children("CV_*", "", true, false).is_empty(), "sin currículums fuera de la semana del partido")
	vista.free()
	var datos := Datos.cargar_todo()
	var n := Partida.crear(datos, 78, _partido(datos))
	var hechos: Array[String] = []
	var al := func(t: String) -> void: hechos.append(t)
	var p := PanelCargos.crear(n, al)
	_check(p.find_child("Cargo_presidencia_valdes", true, false) != null, "currículums abiertos en el primer cargo vacante")
	_check(p.find_children("CV_*", "", true, false).size() == n.mod.partido.figuras_partido().size(), "compara a todas las figuras sin cargo")
	(p.find_child("Crear_jefatura_campana", true, false) as Button).pressed.emit()
	_check(n.mod.personal.existe("jefatura_campana") and not hechos.is_empty(), "crear un cargo desde el panel")
	p.free()
	p = PanelCargos.crear(n, al)
	var b := p.find_child("Cargo_jefatura_campana_sepulveda", true, false) as Button
	_check(b != null, "al crear el cargo se abren sus currículums")
	if b != null:
		b.pressed.emit()
	_check(n.mod.partido.cargo("jefatura_campana") == ["sepulveda"], "contratar desde la tarjeta del currículum")
	var dep := p.find_child("Depende_tesoreria", true, false) as Button
	_check(dep != null, "botón para cambiar la jefatura")
	if dep != null:
		dep.pressed.emit()
	_check(n.mod.personal.jefe("tesoreria") != "secretaria", "cambiar la jefatura desde el panel")
	p.free()
	n.cerrar()
