extends SceneTree
## Debate que pregunta por lo que hiciste (sim/debate_memoria.gd, data/debate_memoria.json; dueño, 23-dic-2026: «Las cinco, en orden»).
## Datos: cada situación tiene 2 preguntas, 4 respuestas, 4 notas con una mejor, y ataques de los 4 estilos para su tipo; inglés completo y
## con las mismas marcas. Juego: el debate de campaña trae una ronda de memoria y el de mitad de mandato dos, sin marcas sin llenar; las
## situaciones salen de hechos de verdad (una promesa rechazada no se pregunta como «nunca la presentó»); la nota sigue lo que pasó; no se
## repite una pregunta en la partida; la racha y el público se mueven; replay idéntico.

var _fallos := 0


func _check(c: bool, msg: String) -> void:
	if not c:
		_fallos += 1
		print("FALLO DEBATE MEMORIA: ", msg)


func _datos(d: Dictionary, en: Dictionary) -> void:
	var tonos := ["tecnico", "empatico", "combativo", "conciliador"]
	var estilos := ["cifras", "emocion", "golpe", "promesa"]
	_check((d["hechos"] as Dictionary).size() >= 20, "al menos 20 situaciones")
	for id in d["hechos"]:
		var h: Dictionary = d["hechos"][id]
		_check((h["preguntas"] as Array).size() >= 2, "%s: 2 preguntas" % id)
		_check(d["ataques"].has(h["tipo"]), "%s: tipo %s sin ataques" % [id, h["tipo"]])
		var mejor := -INF
		var peor := INF
		for t in tonos:
			_check(String(h["respuestas"].get(t, "")).length() in range(10, 100), "%s: respuesta %s vacía o larga" % [id, t])
			mejor = maxf(mejor, float(h["postura"][t]))
			peor = minf(peor, float(h["postura"][t]))
		_check(mejor >= 1.0 and mejor <= 1.5 and peor <= 0.5 and peor >= -1.5, "%s: notas entre -1,5 y 1,5 con algo que ganar y que perder" % id)
	for t in d["ataques"]:
		for es in estilos:
			_check(String(d["ataques"][t].get(es, "")) != "", "ataque %s/%s" % [t, es])
	var marcas := RegEx.create_from_string("\\{[a-z]+\\}")
	for ruta in en["textos"]:
		var o: Variant = IdiomaDatos._en_ruta(d, ruta)
		_check(o is String, "inglés de una ruta que no existe: " + ruta)
		if o is String:
			var a := marcas.search_all(String(o)).map(func(x: RegExMatch) -> String: return x.get_string())
			var b := marcas.search_all(String(en["textos"][ruta])).map(func(x: RegExMatch) -> String: return x.get_string())
			a.sort()
			b.sort()
			_check(a == b, "marcas distintas en " + ruta)


func _mejor(m: MotorTurno, peor := false) -> String:
	## Tono con más puntos (o menos) en la ronda en curso.
	var p := m.mod.debate.pendiente()
	var res := ""
	var v := INF if peor else -INF
	for to in m.mod.debate.cfg()["tonos"]:
		var x := m.mod.debate._puntos(p, int(p["ronda"]), String(to["id"]))
		if (peor and x < v) or (not peor and x > v):
			v = x
			res = String(to["id"])
	return res


func _partida(datos: Dictionary, sd: int, vistos: Dictionary) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = sd
	var resp: Array[Dictionary] = []
	for pr in datos["ideologia"]["preguntas"]:
		resp.append(pr["opciones"][1])
	var m := Partida.crear(datos, sd, GeneradorPartido.construir_partido("Memoria", "MEM", "metropolitana", resp, datos["ideologia"]))
	var claves := {}
	var motivos := {}
	for _t in range(230):
		Bots.jugar_turno(m, "humano", rng)
		var p := m.mod.debate.pendiente()
		if not p.is_empty():
			var mot := String(p["motivo"])
			motivos[mot] = true
			var n := (p.get("mem", {}) as Dictionary).size()
			_check(n == int(datos["leyes"]["debate_memoria"]["rondas"][mot]), "semilla %d, %s: %d rondas de memoria" % [sd, mot, n])
			var antes := 50.0
			while not m.mod.debate.pendiente().is_empty():
				var r := m.mod.debate.ronda_actual()
				var mem: Dictionary = r["memoria"]
				for s in [r["pregunta"], r["ataque"]] + (r["opciones"] as Array).map(func(o: Dictionary) -> String: return String(o["respuesta"])):
					_check(String(s) != "" and not String(s).contains("{") and not String(s).contains("«»"), "texto con marcas o vacío: %s" % s)
				if not mem.is_empty():
					vistos[mem["h"]] = int(vistos.get(mem["h"], 0)) + 1
					var clave := "%s|%s" % [datos["leyes"]["debate_memoria"]["hechos"][mem["h"]]["tipo"], mem["ref"]]
					_check(not claves.has(clave), "semilla %d: repite %s" % [sd, clave])
					claves[clave] = true
					_verdad(m, mem, sd)
				var x := m.mod.debate.responder(_mejor(m, sd % 2 == 1))
				_check(absf(float(x["publico"]) - antes) > 0.01 and float(x["publico"]) >= 8.0 and float(x["publico"]) <= 92.0, "el público se mueve")
				_check((String(x["porque"]) != "") == (not mem.is_empty() and String(x["veredicto"]) != "parejo"), "explica por qué en las rondas de memoria")
				_check(String(x["remate"]) != "", "el rival remata")
				antes = float(x["publico"])
				if bool(x["fin"]):
					_check(String(x["resultado"]["resultado"]) == ("perdido" if sd % 2 == 1 else "ganado"), "semilla %d %s: %s con %.2f puntos" % [sd, mot, x["resultado"]["resultado"], x["resultado"]["puntos"]])
		m.terminar_turno()
		if m.estado.etapa == "campana" and m.estado.eleccion_pendiente(int(datos["leyes"]["hemiciclo"]["semanas_campana"])) and not Bots.elegir(m, datos, "humano", rng) and m.estado.etapa != "campana":
			break
		if not m.estado.etapa in ["previa", "campana", "gobierno"]:
			break
	_check(motivos.has("campana"), "semilla %d: hubo debate de campaña" % sd)
	var g: Dictionary = JSON.parse_string(JSON.stringify(m.estado.exportar_guardado(Datos.huella(datos))))
	_check(ValidarGuardado.guardado_valido(g), "guardado válido")
	var b := Partida.reproducir(datos, g)
	_check(b != null and b.estado.calcular_huella() == m.estado.calcular_huella(), "semilla %d: replay idéntico" % sd)
	LiberarMotor.liberar(b)
	LiberarMotor.liberar(m)


func _verdad(m: MotorTurno, mem: Dictionary, sd: int) -> void:
	## El hecho preguntado ocurrió de verdad.
	var ref := String(mem["ref"])
	var ctx := "semilla %d: %s «%s»" % [sd, mem["h"], ref]
	match String(mem["h"]):
		"promesa_rechazada", "promesa_nunca", "promesa_tramite":
			var pr := m.estado.promesas_pendientes().filter(func(p: Dictionary) -> bool: return String(p["titulo"]) == ref)
			_check(not pr.is_empty(), ctx + " no está pendiente")
			if not pr.is_empty():
				var rech := m.estado.registro_acciones.any(func(a: Dictionary) -> bool: return a["tipo"] == "votacion" and String(a["detalle"]["carta"]) == String(pr[0]["carta_id"]) and not bool(a["detalle"]["aprobada"]))
				_check(not (String(mem["h"]) == "promesa_nunca" and rech), ctx + " sí se votó")
				_check(String(mem["h"]) != "promesa_rechazada" or rech, ctx + " no fue rechazada")
		"decision_bien", "decision_mal":
			_check(m.estado.registro_acciones.any(func(a: Dictionary) -> bool: return a["tipo"] == "decision" and String(m.eventos._por_id.get(String(a["detalle"]["evento"]), {}).get("titulo", "")) == ref and bool(a["detalle"]["mal"]) == (String(mem["h"]) == "decision_mal")), ctx + " no pasó")
		"camp_muchas":
			_check(int(mem["n"]) >= 10, ctx + " con pocas promesas")


func _init() -> void:
	var datos := Datos.cargar_todo()
	_datos(datos["leyes"]["debate_memoria"], Datos.leer_json("res://data/i18n/en/debate_memoria.json"))
	var vistos := {}
	for sd in [41, 42, 77, 78]:
		_partida(datos, sd, vistos)
	print("situaciones vistas: ", vistos)
	_check(vistos.size() >= 5, "salen situaciones distintas (%d)" % vistos.size())
	print("test_debate_memoria: ", "OK" if _fallos == 0 else "%d fallos" % _fallos)
	quit(1 if _fallos > 0 else 0)
