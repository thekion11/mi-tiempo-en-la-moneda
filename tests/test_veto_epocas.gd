extends SceneTree
## Proyectos del Congreso por época (repaso conjunto, 27-dic-2026): el Congreso mandaba al escritorio cualquiera de las 31 mociones en
## cualquier año (combustibles en 1831) y, sin Congreso, una moción se promulgaba sola. Comprueba, recorriendo todos los gobiernos
## históricos: sin Congreso no llega ninguna moción ni se promulga nada solo; con Congreso, cada moción que llega cabe en la fecha de su
## semana (leyes.json › veto › mociones › desde, con fuente); y una partida de hoy sortea como siempre (caben todas). Imprime cuántas
## mociones caben al empezar cada gobierno. El Comité no ofrece la cartera de SECTRA de hoy en un gobierno de época.

var _fallos := 0


func _check(c: bool, msg: String) -> void:
	if not c:
		_fallos += 1
		print("FALLO VETO: ", msg)


func _init() -> void:
	_correr.call_deferred()


func _partido(datos: Dictionary, esc: Variant) -> Dictionary:
	var resp: Array[Dictionary] = []
	for p in datos["ideologia"]["preguntas"]:
		resp.append(p["opciones"][1])
	var partido := GeneradorPartido.construir_partido("Partido Prueba", "PRU", "metropolitana", resp, datos["ideologia"])
	if esc != null:
		partido["previa"] = true
		partido["semana_partido"] = true
		partido["escenario"] = esc
	return partido


func _datos(datos: Dictionary) -> void:
	var v: Dictionary = datos["leyes"]["veto"]
	var ids := {}
	for f in datos["fuentes"]:
		ids[String(f["id"])] = true
	var maximo := ""
	for mo in v["mociones"]:
		var d := String(mo.get("desde", ""))
		_check(d.length() == 10 and d.substr(4, 1) == "-", "%s trae «desde» como fecha ISO" % mo["id"])
		_check(ids.has(String(mo.get("fuente_desde", ""))), "%s: la fuente de su «desde» existe" % mo["id"])
		if mo.has("hasta"):  # las del siglo XIX que después fueron ley: llegan hasta el día antes, con fuente
			_check(String(mo["hasta"]) > d and ids.has(String(mo.get("fuente_hasta", ""))), "%s: «hasta» después de «desde», con fuente" % mo["id"])
		elif d > maximo:
			maximo = d
		for va in mo.get("variantes", []):
			_check(ids.has(String(va.get("fuente", ""))) and (va.has("desde") or va.has("hasta")), "%s: cada variante trae fecha y fuente" % mo["id"])
	_check(String(v["todas_desde"]) == maximo, "todas_desde es la última fecha «desde» de las mociones de hoy (%s)" % maximo)


func _hoy(datos: Dictionary) -> void:
	## Una partida de hoy: caben todas las de hoy (sin «hasta»; las del siglo XIX ya son ley), así que el sorteo es el de siempre.
	var m := Partida.crear(datos, 9, _partido(datos, null))
	var vt := m.mod.veto
	var hoy: Array = (datos["leyes"]["veto"]["mociones"] as Array).filter(func(mo: Dictionary) -> bool: return not mo.has("hasta"))
	_check(vt._vigentes(3) == hoy, "hoy caben las %d mociones de hoy, en su orden" % hoy.size())
	_check(m.sectra.disponible(), "hoy el Comité ofrece la cartera de SECTRA")
	LiberarMotor.liberar(m)


func _gobierno(datos: Dictionary, gob: String, semanas: int) -> Dictionary:
	var esc := Epoca.a_escenario(datos, Epoca.epoca_de(gob), gob)
	var m := Partida.crear(datos, 17, _partido(datos, esc))
	m.elegir_gabinete(m.estado.gabinete.duplicate())
	var sin := m.legal.sin_congreso()
	var al_empezar := m.mod.veto._vigentes(3).size()
	var rng := RandomNumberGenerator.new()
	rng.seed = 17
	var vistas := 0
	for _s in range(semanas):
		if m.estado.etapa != "gobierno":
			break
		var p := m.mod.veto.pendiente()
		if not p.is_empty():
			vistas += 1
			var mo: Dictionary = p["mocion"]
			var f: String = m.mod.veto._fecha(int(p["inicio"]))
			_check(not sin, "%s: sin Congreso no llega la moción %s" % [gob, mo["id"]])
			_check(f >= String(mo["desde"]), "%s: %s llega el %s, antes de su «desde» (%s)" % [gob, mo["id"], f, mo["desde"]])
			_check(not mo.has("hasta") or f <= String(mo["hasta"]), "%s: %s llega el %s, cuando ya era ley (%s)" % [gob, mo["id"], f, mo.get("hasta", "")])
		Bots.jugar_turno(m, "experto", rng)
		m.terminar_turno()
	if m.mod.indices.epoca():
		_check(not m.sectra.disponible() and not bool(m.sectra.impulsar(String(m.sectra._por_id.keys()[0]))["ok"]), "%s: el Comité no ofrece la cartera de SECTRA de hoy" % gob)
	var res: Dictionary = m.estado.extra.get("veto", {"res": {}})["res"]
	if sin:
		_check(res.is_empty(), "%s: sin Congreso nada se promulga solo (%s)" % [gob, str(res)])
	LiberarMotor.liberar(m)
	return {"sin": sin, "caben": al_empezar, "vistas": vistas, "res": res.size()}


func _correr() -> void:
	var datos := Datos.cargar_todo()
	_datos(datos)
	_hoy(datos)
	var n := 0
	for e in Epoca.indice().get("epocas", []):
		for g in e["gobiernos"]:
			var r := _gobierno(datos, String(g["id"]), 30)
			n += 1
			print("VETO,%s,%s,caben %d,llegaron %d,resueltas %d" % [g["id"], "sin Congreso" if r["sin"] else "con Congreso", r["caben"], r["vistas"], r["res"]])
	_check(n > 70, "se recorrieron todos los gobiernos históricos (%d)" % n)
	print("VETO: ", "OK" if _fallos == 0 else "FALLO", " (%d fallos)" % _fallos)
	quit(1 if _fallos > 0 else 0)
