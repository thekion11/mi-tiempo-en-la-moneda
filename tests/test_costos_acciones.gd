extends SceneTree
## R1-equilibrio (22-dic-2026): delegar, los movimientos internos y las redes ya no son gratis.
## Delegar cuesta delegacion.costo_mov movimientos, cada interno cuesta movimientos_internos.costo_capital de capital
## y cada interacción en redes cuesta redes.costo_mov movimientos. Sin recursos, el motor rechaza la acción sin cambiar nada.

var _fallos := 0


func _check(c: bool, msg: String) -> void:
	if not c:
		print("FALLO: ", msg)
		_fallos += 1


func _gobierno(datos: Dictionary) -> MotorTurno:
	var rng := RandomNumberGenerator.new()
	rng.seed = 91
	var resp: Array[Dictionary] = []
	for p in datos["ideologia"]["preguntas"]:
		resp.append(p["opciones"][1])
	var m := Partida.crear(datos, 4242, GeneradorPartido.construir_partido("Costo", "CST", "metropolitana", resp, datos["ideologia"]))
	Bots.jugar_previa(m)
	for _s in range(int(datos["leyes"]["hemiciclo"]["semanas_campana"])):
		Bots.jugar_turno(m, "codicioso", rng)
		m.terminar_turno()
	if not Bots.elegir(m, datos, "codicioso", rng):
		return null
	return m


func _init() -> void:
	var datos := Datos.cargar_todo()
	var leyes: Dictionary = datos["leyes"]
	var m := _gobierno(datos)
	_check(m != null and m.estado.etapa == "gobierno", "la partida de referencia llega al gobierno")
	if m == null:
		quit(1)
		return
	var e := m.estado
	var costo_del := int(leyes["delegacion"]["costo_mov"])
	var costo_int := float(leyes["movimientos_internos"]["costo_capital"])
	var costo_red := int(leyes["redes"]["costo_mov"])
	_check(costo_del > 0 and costo_int > 0.0 and costo_red > 0, "las tres acciones tienen costo en los datos")
	# Delegar: cuesta sus movimientos (menos que jugar la carta) y sin ellos no se puede.
	var ministro := String(e.gabinete[0])
	e.pa_actual = 5
	var idx := -1
	for i in range(e.mano.size()):
		if not e.mano[i].has("obra") and m.costo_carta(e.mano[i]) > costo_del:
			idx = i
			break
	if idx >= 0:
		var r := m.delegar_carta(idx, ministro)
		_check(bool(r["ok"]) and e.pa_actual == 5 - costo_del, "delegar cuesta %d movimiento(s) (quedan %d)" % [costo_del, e.pa_actual])
	e.pa_actual = costo_del - 1
	var n_mano := e.mano.size()
	var r0 := m.delegar_carta(0, ministro)
	_check(not bool(r0["ok"]) and String(r0["razon"]) == "pa_insuficiente" and e.mano.size() == n_mano, "sin movimientos no se delega")
	# Internos: cada uno cuesta capital político; sin capital se rechaza.
	e.indicadores["riesgo_ejecucion"] = 40.0
	e.indicadores["capital"] = 30.0
	e.internos_actual = 3
	var ri := m.reducir_errores()
	_check(bool(ri["ok"]) and is_equal_approx(e.ind("capital"), 30.0 - costo_int), "un interno cuesta %.2f de capital (queda %.2f)" % [costo_int, e.ind("capital")])
	e.indicadores["capital"] = costo_int * 0.5
	var internos := e.internos_actual
	var rn := m.reducir_errores()
	_check(not bool(rn["ok"]) and String(rn["razon"]) == "internos_sin_capital" and e.internos_actual == internos, "sin capital no hay movimientos internos")
	# Redes: cada interacción cuesta movimientos; sin ellos se rechaza.
	if m.redes.activa():
		e.pa_actual = 0
		var rr := m.redes.interactuar(-1, "logro")
		_check(not bool(rr["ok"]) and String(rr["razon"]) == "redes_sin_movimientos", "sin movimientos no se publica en redes")
		e.pa_actual = 4
		var ok := m.redes.interactuar(-1, "logro")
		_check(bool(ok["ok"]) and e.pa_actual == 4 - costo_red, "publicar en redes cuesta %d movimiento(s)" % costo_red)
	m.cerrar()
	if _fallos == 0:
		print("COSTOS DE ACCIONES OK")
	quit(0 if _fallos == 0 else 1)
