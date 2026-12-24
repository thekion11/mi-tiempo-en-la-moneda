extends SceneTree
## §ER (dueño, 8-dic-2026): cargos del partido (presidencia, secretaría general, tesorería y vocerías) y la semana del partido,
## una semana jugable antes de las semanas electorales de la etapa previa. Comprueba efectos, reglas, calendario, guardado y migración.

var _fallos := 0


func _check(c: bool, msg: String) -> void:
	if not c:
		_fallos += 1
		print("FALLO CARGOS: ", msg)


func _partido(datos: Dictionary, semana: bool) -> Dictionary:
	var resp: Array[Dictionary] = []
	for p in datos["ideologia"]["preguntas"]:
		resp.append(p["opciones"][1])
	var p := GeneradorPartido.construir_partido_afiliado("propio", {}, "S", "SSS", "metropolitana", resp, datos["ideologia"], datos["leyes"]["afiliacion"])
	p["previa"] = true
	if semana:
		p["semana_partido"] = true
	return p


func _init() -> void:
	var datos := Datos.cargar_todo()
	var leyes: Dictionary = datos["leyes"]
	var cc: Dictionary = leyes["partido_estructura"]["cargos"]
	var puestos: Dictionary = cc["puestos"]
	_check(bool(leyes["partido_estructura"]["cifras_ilustrativas"]) and String(cc["nota"]).contains("ILUSTRATIVO"), "cifras de los cargos rotuladas")
	for k in ["presidencia", "secretaria", "tesoreria", "vocero"]:
		_check(puestos.has(k), "existe el cargo «%s»" % k)
	for k in puestos:  # efectos modestos
		for ind in ["cohesion", "capital", "aprobacion"]:
			_check(absf(float(puestos[k].get(ind, 0.0))) * float(cc["multiplicador_oficio"]) <= 3.0, "%s: efecto pequeño en %s" % [k, ind])
	# 1) calendario: sin la marca, igual que antes; con ella, una semana antes y mismo cierre y fin
	var vieja := Partida.crear(datos, 41, _partido(datos, false))
	_check(vieja.mod.previa.semanas() == 8 and vieja.mod.previa.ultima_semana_inscripcion() == 4 and not vieja.mod.previa.es_semana_partido(), "sin marca: 8 semanas, cierre en la 4")
	_check(String(vieja.mod.partido.verificar_cargo("presidencia", "valdes").get("razon", "")) == "fuera_semana_partido", "sin semana del partido no hay cargos")
	vieja.cerrar()
	var m := Partida.crear(datos, 41, _partido(datos, true))
	var pv := m.mod.previa
	var po := m.mod.partido
	_check(pv.semanas() == 9 and pv.es_semana_partido() and pv.fecha_inicio() == "2025-07-20", "con la semana del partido: 9 semanas desde el 20-jul-2025")
	_check(Barras.fecha_iso(leyes, "previa", 1, 1, 1, 0, true) == "2025-07-20" and Barras.fecha_iso(leyes, "previa", 2, 1, 1, 0, true) == "2025-07-27", "la semana 2 es la primera electoral (27-jul)")
	_check(pv.ultima_semana_inscripcion() == 5 and Barras.fecha_iso(leyes, "previa", 5, 1, 1, 0, true) == "2025-08-17", "el 18-ago-2025 cae ahora en la semana 5")
	_check(m.eventos.director.mes_actual() == 7, "el director de eventos ve julio en la semana del partido")
	# 2) cargos: efectos y reglas
	var coh := m.estado.ind("cohesion")
	_check(bool(po.actuar("cargo", "presidencia", "valdes")["ok"]), "asignar la presidencia")
	_check(is_equal_approx(m.estado.ind("cohesion"), coh + float(puestos["presidencia"]["cohesion"]) * float(cc["multiplicador_oficio"])), "presidencia con oficio: cohesión x multiplicador")
	_check(String(po.actuar("cargo", "presidencia", "leiva").get("razon", "")) == "cargo_ocupado", "un solo presidente")
	_check(String(po.actuar("cargo", "tesoreria", "valdes").get("razon", "")) == "figura_con_cargo", "una figura, un cargo")
	_check(String(po.actuar("cargo", "nada", "leiva").get("razon", "")) == "opcion_invalida", "cargo inválido")
	var cap := m.estado.ind("capital")
	_check(bool(po.actuar("cargo", "tesoreria", "leiva")["ok"]) and is_equal_approx(m.estado.ind("capital"), cap + float(puestos["tesoreria"]["capital"]) - m.mod.personal.pretension("leiva")), "tesorería sin oficio: capital x1, menos su pretensión (§R12-estructura)")
	var cal0 := po.calidad_extra()
	_check(bool(po.actuar("cargo", "secretaria", "carrasco")["ok"]) and is_equal_approx(po.calidad_extra(), cal0 + float(puestos["secretaria"]["calidad_extra"]) * float(cc["multiplicador_oficio"])), "secretaría: más preparación por carta")
	var apr := m.estado.ind("aprobacion")
	_check(bool(po.actuar("cargo", "vocero", "aravena")["ok"]) and bool(po.actuar("cargo", "vocero", "quiroz")["ok"]), "dos vocerías")
	_check(m.estado.ind("aprobacion") > apr and String(po.actuar("cargo", "vocero", "munoz").get("razon", "")) == "cargo_ocupado", "vocerías suben aprobación y tienen cupo")
	# 3) guardado y replay
	var g: Dictionary = JSON.parse_string(m.estado.exportar_json())
	_check(int(g["version"]) == ValidarGuardado.VERSION and ValidarGuardado.VERSION >= 18 and bool(g["partido"]["semana_partido"]), "el guardado lleva la marca y la versión nueva")
	m.terminar_turno()
	_check(not pv.es_semana_partido() and String(po.actuar("cargo", "vocero", "munoz").get("razon", "")) == "fuera_semana_partido", "tras la semana del partido ya no se asignan cargos")
	var r := Partida.reproducir(datos, JSON.parse_string(m.estado.exportar_json()))
	_check(r != null and r.mod.partido.cargo("presidencia") == ["valdes"] and r.mod.partido.cargo("vocero").size() == 2 and r.estado.calcular_huella() == m.estado.calcular_huella(), "replay idéntico con cargos")
	if r != null:
		r.cerrar()
	# 4) la campaña sigue partiendo el 21-sep-2025
	var tope := 20
	while tope > 0 and m.estado.etapa == "previa":
		tope -= 1
		m.terminar_turno()
	_check(m.estado.etapa == "campana" and Barras.fecha_iso(leyes, "campana", 1, 1) == String(leyes["calendario"]["fecha_inicio_campana"]), "tras 9 semanas abre la campaña del 21-sep")
	m.cerrar()
	# 5) migración desde la 17: la marca se descarta y vuelve el calendario de 8 semanas
	var v17 := {"version": 17, "semilla": 41, "partido": _partido(datos, true), "entradas": []}
	var mg := Partida.reproducir(datos, v17)
	_check(mg != null and mg.mod.previa.semanas() == 8 and not mg.mod.previa.semana_partido(), "guardado 17: sin semana del partido")
	if mg != null:
		mg.cerrar()
	_check(not ValidarGuardado.partido_valido(_partido(datos, true).merged({"semana_partido": "si"}, true)), "la marca debe ser booleana")
	print("test_cargos_partido: ", "OK" if _fallos == 0 else "%d fallos" % _fallos)
	quit(1 if _fallos > 0 else 0)
