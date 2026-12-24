extends SceneTree
## Medios interactivos (sim/medios_accion.gd; leyes.json › medios_accion; docs/DECISIONES.md › «Medios interactivos»). Cada acción y su
## consecuencia: la réplica ante un titular hostil sube o baja la aprobación y la relación con el periodista según salga; la relación
## cambia la postura del medio (lo que lo hace titular distinto); la filtración se desmiente, se explica o se deja pasar, y el desmentido
## de una cierta sale a la luz después; el avisaje mejora la relación y, concentrado, trae escrutinio y pausa. Topes, costos en
## movimientos, rechazos sin cambiar nada, determinismo (dos partidas iguales dan lo mismo), replay idéntico del guardado y textos
## completos en español e inglés. Sin eventos de pantalla nuevos.

var _fallos := 0


func _check(c: bool, msg: String) -> void:
	if not c:
		_fallos += 1
		print("FALLO MEDIOS: ", msg)


func _partido(datos: Dictionary) -> Dictionary:
	var resp: Array[Dictionary] = []
	for p in datos["ideologia"]["preguntas"]:
		resp.append(p["opciones"][1])
	return GeneradorPartido.construir_partido("Medios", "MED", "metropolitana", resp, datos["ideologia"])


func _gobierno(datos: Dictionary, semilla: int, rng: RandomNumberGenerator) -> MotorTurno:
	var m := Partida.crear(datos, semilla, _partido(datos))
	Bots.jugar_previa(m)
	for _s in range(int(datos["leyes"]["hemiciclo"]["semanas_campana"])):
		Bots.jugar_turno(m, "codicioso", rng)
		m.terminar_turno()
	if not Bots.elegir(m, datos, "codicioso", rng):
		m.cerrar()
		return null
	return m


func _rng(s: int) -> RandomNumberGenerator:
	var r := RandomNumberGenerator.new()
	r.seed = s
	return r


func _semana(m: MotorTurno, rng: RandomNumberGenerator) -> void:
	Bots.jugar_turno(m, "codicioso", rng)
	m.terminar_turno()


func _textos() -> void:
	var d: Variant = Datos.leer_json("res://data/medios_accion.json")
	_check(d is Dictionary, "data/medios_accion.json se lee")
	var leyes: Dictionary = Datos.leer_json("res://data/leyes.json")["medios_accion"]
	for t in leyes["filtracion"]["temas"]:
		for k in ["titulo", "nota", "cierta", "falsa"]:
			_check(String(d["temas"].get(String(t["id"]), {}).get(k, "")) != "", "tema %s sin %s" % [t["id"], k])
	for r in MediosAccion.RESPUESTAS:
		_check(d["respuestas"].has(r), "respuesta %s sin texto" % r)
	for k in ["replica", "desmentir", "explicar", "ignorar", "revelada", "crece", "apagada", "avisaje", "escrutinio"]:
		_check(d["historial"].has(k), "historial sin %s" % k)
	var en: Dictionary = Datos.leer_json("res://data/i18n/en/medios_accion.json")["textos"]
	_check(en.size() >= 60, "capa en inglés completa (%d)" % en.size())


func _replica(datos: Dictionary, g: Dictionary) -> void:
	## Desde el mismo punto: cada titular hostil admite una réplica; el resultado mueve aprobación y relación en el sentido del éxito.
	var m := Partida.reproducir(datos, g)
	var tits: Array = m.mod.prensa.titulares(m.mod.prensa.ultima())
	var hechas := 0
	for t in tits:
		var medio := String(t["medio"])
		var v := m.mod.medios.replica_vista(medio)
		if String(t["tono"]) != "hostil":
			_check(not bool(v["ok"]) and String(v["razon"]) == "medios_sin_titular_hostil", "%s: sin titular hostil no hay réplica" % medio)
			continue
		if hechas >= int(datos["leyes"]["medios_accion"]["replica"]["max_semana"]):
			_check(not bool(v["ok"]) and String(v["razon"]) == "medios_tope_semana", "tope de réplicas por semana")
			continue
		_check(bool(v["ok"]) and float(v["prob"]) > 0.0 and float(v["prob"]) < 1.0, "%s: réplica posible con probabilidad (%s)" % [medio, v])
		var ap := m.estado.ind("aprobacion")
		var rel := m.mod.medios.relacion(medio)
		var pa := m.estado.pa_actual
		var r := m.mod.medios.replicar(medio)
		_check(bool(r["ok"]), "réplica a " + medio)
		_check(m.estado.pa_actual == pa - int(v["costo"]), "la réplica cuesta movimientos")
		if bool(r["exito"]):
			_check(m.estado.ind("aprobacion") > ap and m.mod.medios.relacion(medio) > rel, "%s: réplica bien sube aprobación y relación" % medio)
		else:
			_check(m.estado.ind("aprobacion") < ap and m.mod.medios.relacion(medio) < rel, "%s: réplica mal baja aprobación y relación" % medio)
		_check(String(m.mod.medios.replica_vista(medio)["razon"]) in ["medios_replica_hecha", "medios_tope_semana"], "una réplica por medio y semana")
		hechas += 1
	m.cerrar()


func _relacion_postura(datos: Dictionary, g: Dictionary) -> void:
	## Subir la relación con el periodista (avisaje) sube la postura del medio: titula distinto.
	var m := Partida.reproducir(datos, g)
	var md: Dictionary = m.mod.prensa.medio("chispazo")
	var p0 := m.mod.prensa.postura(md)
	var r0 := m.mod.medios.relacion("chispazo")
	var v := m.mod.medios.avisaje_vista("chispazo")
	_check(bool(v["ok"]) and not bool(v["escrutinio"]), "primer avisaje sin escrutinio (%s)" % v)
	var fis := m.estado.ind("fiscal")
	_check(bool(m.mod.medios.avisar("chispazo")["ok"]), "avisaje al tabloide")
	_check(m.mod.medios.relacion("chispazo") > r0 and m.mod.prensa.postura(md) > p0, "el avisaje sube la relación y la postura (%.2f -> %.2f)" % [p0, m.mod.prensa.postura(md)])
	_check(m.estado.ind("fiscal") < fis, "el avisaje cuesta caja")
	_check(String(m.mod.medios.avisaje_vista("vocero")["razon"]) == "medios_tope_semana", "un avisaje por semana")
	m.cerrar()


func _avisaje_concentrado(datos: Dictionary, m: MotorTurno, rng: RandomNumberGenerator) -> void:
	## Avisaje siempre al mismo medio: al tercero llega el escrutinio (aprobación, capital, los demás medios molestos) y la pausa.
	var c: Dictionary = datos["leyes"]["medios_accion"]["avisaje"]
	var esc := false
	for _i in range(int(c["min_avisos"]) + 1):
		m.estado.pa_actual = maxi(m.estado.pa_actual, 3)
		var v := m.mod.medios.avisaje_vista("pulso")
		if not bool(v["ok"]):
			break
		var ap := m.estado.ind("aprobacion")
		var cap := m.estado.ind("capital")
		var otro := m.mod.medios.relacion("brecha")
		var r := m.mod.medios.avisar("pulso")
		if bool(r["escrutinio"]):
			esc = true
			_check(m.estado.ind("aprobacion") < ap and m.estado.ind("capital") < cap, "el escrutinio resta aprobación y capital")
			_check(m.mod.medios.relacion("brecha") < otro, "los demás medios se molestan")
			var b := m.mod.medios.avisaje_vista("vocero")
			_check(not bool(b["ok"]) and String(b["razon"]) == "medios_avisaje_bloqueado" and int(b["semanas"]) == int(c["bloqueo"]), "avisaje en pausa (%s)" % b)
			break
		_semana(m, rng)
	_check(esc, "el avisaje concentrado trae escrutinio")


func _filtraciones(datos: Dictionary, semilla: int, op: String, rng: RandomNumberGenerator) -> Dictionary:
	## Juega hasta 100 semanas respondiendo todas las filtraciones con `op`. {n, ciertas, reveladas, crecen, desmentidas, ok_relacion}.
	var out := {"n": 0, "explicadas_ciertas": 0, "reveladas": 0, "crecen": 0, "plazo_ok": true}
	var m := _gobierno(datos, semilla, rng)
	_check(m != null, "semilla %d llega al gobierno" % semilla)
	if m == null:
		return out
	var vistas := {}
	while m.estado.etapa == "gobierno" and m.estado.turno_actual < 100:
		var f := m.mod.medios.filtracion()
		if not f.is_empty() and String(f["r"]) == "" and not vistas.has(int(f["s"])):
			vistas[int(f["s"])] = true
			out["n"] += 1
			_check(String(f["sol"]) in ["alta", "media", "baja"] and int(f["resta"]) <= int(datos["leyes"]["medios_accion"]["filtracion"]["plazo"]), "filtración con solidez y plazo")
			m.estado.pa_actual = maxi(m.estado.pa_actual, 2)
			var ap := m.estado.ind("aprobacion")
			var r := m.mod.medios.responder(op)
			_check(bool(r["ok"]), "responder %s (%s)" % [op, r.get("razon", "")])
			if op == "desmentir":
				_check(m.estado.ind("aprobacion") >= ap, "desmentir rinde de inmediato")
			if op == "explicar":
				out["explicadas_ciertas"] += 1 if bool(r["cierta"]) else 0
				_check((m.estado.ind("aprobacion") < ap) == bool(r["cierta"]), "explicar: baja si era cierta, sube si era falsa")
			_check(not bool(m.mod.medios.filtracion_vista(op)["ok"]), "no se responde dos veces")
		_semana(m, rng)
	for h in m.mod.medios.historial():
		out["reveladas"] += 1 if String(h["k"]) == "revelada" else 0
		out["crecen"] += 1 if String(h["k"]) == "crece" else 0
	if op == "desmentir":
		var vr := false
		for a in m.estado.registro_acciones:
			vr = vr or (String(a["tipo"]) == "voceria" and String(a["detalle"].get("tipo", "")) == "desmentido")
		out["voceria"] = vr
	m.cerrar()
	return out


func _replay_y_determinismo(datos: Dictionary) -> void:
	## Una partida que usa todas las acciones: el guardado se reproduce idéntico, y la misma semilla con las mismas acciones da lo mismo.
	var huellas: Array[String] = []
	var estados: Array[String] = []
	for _vez in range(2):
		var rng := RandomNumberGenerator.new()
		rng.seed = 91
		var m := _gobierno(datos, 91, rng)
		_check(m != null, "la partida de replay llega al gobierno")
		if m == null:
			return
		var usadas := {}
		while m.estado.etapa == "gobierno" and m.estado.turno_actual < 60:
			for t in m.mod.prensa.titulares(m.mod.prensa.ultima()) if not m.mod.prensa.ultima().is_empty() else []:
				if bool(m.mod.medios.replica_vista(String(t["medio"]))["ok"]) and bool(m.mod.medios.replicar(String(t["medio"]))["ok"]):
					usadas["replica"] = true
			if not m.mod.medios.filtracion().is_empty() and bool(m.mod.medios.responder(["desmentir", "explicar", "ignorar"][m.estado.turno_actual % 3])["ok"]):
				usadas["filtracion"] = true
			if m.estado.turno_actual % 4 == 0 and bool(m.mod.medios.avisar(["canal", "sur", "vocero"][m.estado.turno_actual % 3])["ok"]):
				usadas["avisaje"] = true
			_semana(m, rng)
		_check(usadas.size() == 3, "la partida usó réplica, filtración y avisaje (%s)" % str(usadas.keys()))
		var h := Datos.huella(datos)
		var g: Dictionary = JSON.parse_string(JSON.stringify(m.estado.exportar_guardado(h)))
		var rep := Partida.reproducir(datos, g)
		_check(rep != null and rep.estado.calcular_huella() == m.estado.calcular_huella(), "el replay con medios es idéntico")
		if rep != null:
			_check(JSON.stringify(rep.estado.extra.get("medios", {})) == JSON.stringify(m.estado.extra.get("medios", {})), "el replay deja el mismo estado de medios")
			rep.cerrar()
		var n := 0
		for ent in g["entradas"]:
			n += 1 if String(ent["tipo"]) == "ext" and String(ent.get("modulo", "")) == MediosAccion.MODULO else 0
		_check(n > 0, "las acciones quedan en el guardado como «ext» de medios")
		_check(ValidarGuardado.guardado_valido(g), "el guardado con medios es válido")
		huellas.append(m.estado.calcular_huella())
		estados.append(JSON.stringify(m.estado.extra.get("medios", {})))
		m.cerrar()
	_check(huellas[0] == huellas[1] and estados[0] == estados[1], "misma semilla y mismas acciones: mismo resultado")


func _init() -> void:
	var datos := Datos.cargar_todo()
	_textos()
	var rng := RandomNumberGenerator.new()
	rng.seed = 33
	var m := _gobierno(datos, 33, rng)
	_check(m != null, "la partida llega al gobierno")
	if m != null:
		_check(m.mod.medios.activo(), "los medios actúan en gobierno")
		var hostil := false
		var g := {}
		for _s in range(40):  # una semana con titular hostil y otra sin acciones previas
			_semana(m, rng)
			if m.estado.etapa != "gobierno":
				break
			for t in m.mod.prensa.titulares(m.mod.prensa.ultima()):
				hostil = hostil or String(t["tono"]) == "hostil"
			if hostil:
				g = JSON.parse_string(JSON.stringify(m.estado.exportar_guardado(Datos.huella(datos))))
				break
		_check(hostil, "aparece un titular hostil en 40 semanas")
		if not g.is_empty():
			_replica(datos, g)
			_relacion_postura(datos, g)
		_check(not bool(m.mod.medios.filtracion_vista("desmentir")["ok"]) or not m.mod.medios.filtracion().is_empty(), "sin filtración no se responde")
		_check(not bool(m.mod.medios.responder("inventar")["ok"]), "respuesta inválida rechazada")
		var antes := JSON.stringify(m.estado.extra.get("medios", {}))
		_check(not bool(m.mod.medios.avisar("no_existe")["ok"]) and JSON.stringify(m.estado.extra.get("medios", {})) == antes, "medio inválido: nada cambia")
		_avisaje_concentrado(datos, m, rng)
		m.cerrar()
	var des := _filtraciones(datos, 33, "desmentir", _rng(33))
	var exp := _filtraciones(datos, 33, "explicar", _rng(33))
	var ign := _filtraciones(datos, 33, "ignorar", _rng(33))
	print("medios: filtraciones en 100 semanas: desmentir %s · explicar %s · ignorar %s" % [des, exp, ign])
	_check(int(des["n"]) >= 3 and int(exp["n"]) >= 3 and int(ign["n"]) >= 3, "llegan filtraciones (al menos 3 en 100 semanas)")
	_check((int(des["reveladas"]) > 0) == bool(des.get("voceria", false)), "un desmentido caído deja traspié de la vocería")
	_check(int(exp["explicadas_ciertas"]) > 0 and int(exp["explicadas_ciertas"]) < int(exp["n"]), "hay filtraciones ciertas y falsas")
	_check(int(des["crecen"]) == 0 and int(exp["crecen"]) == 0, "solo crece lo que no se responde")
	_replay_y_determinismo(datos)
	print("test_medios_accion: %s (%d fallos)" % ["OK" if _fallos == 0 else "FALLA", _fallos])
	quit(1 if _fallos > 0 else 0)
