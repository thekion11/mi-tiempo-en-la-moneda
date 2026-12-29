class_name AyudaLineas
extends RefCounted
## Traza líneas razonables sola, para las pruebas y las mediciones: parte de una estación existente y avanza hacia donde hay más gente sin
## Metro cerca. No usa azar: con el mismo estado propone siempre la misma línea.


static func _valor(l: LineasLibres, red: Dictionary, p: Vector2, radio: float) -> float:
	var geo := l.mapa().geo
	var v := 0.0
	for c in l.mapa()._celdas(p, radio):
		v += (float(geo["hab"][c[0]]) + float(geo["dest"][c[0]]) * 40.0) * float(c[1]) * (1.0 - minf(1.0, red["cubre"][c[0]]))
	return v


static func proponer(l: LineasLibres, modo: String, n: int, salto: int = 0) -> PackedVector2Array:
	## `n` estaciones para una línea nueva de ese modo, desde la existente con mejor primer tramo; `salto` elige la siguiente mejor.
	var red := l.mapa().red(l.propias())
	var mo: Dictionary = l.cfg()["modos"][modo]
	var paso := (float(mo["ideal_m"][0]) + float(mo["ideal_m"][1])) * 0.5
	var inicios: Array = []
	for e in red["est"]:
		var mejor := 0.0
		for k in range(8):
			mejor = maxf(mejor, _valor(l, red, e["p"] + Vector2.from_angle(TAU * k / 8.0) * paso / l.mapa().esc, float(mo["radio_m"])))
		inicios.append([mejor, e["p"]])
	inicios.sort_custom(func(a: Array, b: Array) -> bool: return a[0] > b[0])
	return _seguir(l, red, mo, PackedVector2Array([inicios[salto % inicios.size()][1]]), paso, n)


static func _seguir(l: LineasLibres, red: Dictionary, mo: Dictionary, est: PackedVector2Array, paso: float, n: int) -> PackedVector2Array:
	var rumbo := INF
	while est.size() < n:
		var mejor := -1.0
		var elegido := Vector2.INF
		var ang := 0.0
		for k in range(16):
			var a := TAU * k / 16.0
			if rumbo != INF and absf(angle_difference(rumbo, a)) > 0.9:
				continue
			var q := est[est.size() - 1] + Vector2.from_angle(a) * paso / l.mapa().esc
			if q.x < 0.02 or q.y < 0.02 or q.x > 0.98 or q.y > 0.98:
				continue
			var v := _valor(l, red, q, float(mo["radio_m"]))
			if v > mejor:
				mejor = v
				elegido = q
				ang = a
		if elegido == Vector2.INF:
			break
		rumbo = ang
		est.append(elegido)
	return est


static func ampliar(l: LineasLibres, id: String, n: int) -> Dictionary:
	## Plan que extiende la línea `id` en `n` estaciones desde su final.
	var ln := l.linea(id)
	var mo: Dictionary = l.cfg()["modos"][l.modo_de(ln)]
	var est := AnalisisLinea.puntos_de(ln["estaciones"])
	var paso := (float(mo["ideal_m"][0]) + float(mo["ideal_m"][1])) * 0.5
	var red := l.mapa().red(l.propias())
	return {"modo": l.modo_de(ln), "est": _seguir(l, red, mo, PackedVector2Array([est[est.size() - 1]]), paso, n + 1).slice(1), "linea": id, "desde": "fin"}


static func construir(motor: MotorTurno, minimo: float = 5.0) -> bool:
	## Lo que haría quien construye con criterio: aprueba la mejor línea que pueda pagar, si su nota llega a `minimo`.
	var l := motor.mod.lineas
	if not l.activo() or motor.estado.pa_actual < int(l.cfg()["costo_mov"]):
		return false
	var mejor := {}
	var nota := minimo
	for modo in ["viaducto", "metro", "tranvia", "buses"]:
		for salto in [0, 7]:
			var v := l.verificar({"modo": modo, "est": proponer(l, modo, 7, salto)})
			if bool(v["ok"]) and float(v["estudio"]["nota"]) >= nota:
				nota = float(v["estudio"]["nota"]) + 0.01
				mejor = v["plan"]
	return not mejor.is_empty() and bool(l.aprobar(mejor)["ok"])
