extends SceneTree
## Bajar impuestos con lo que ganan las empresas del Estado (registro de contenido perdido, entrada 31; sim/rebaja_empresas.gd): la rebaja
## solo se aprueba si el aporte de tu gestión la cubre con holgura junto con las que rigen; cuesta caja y se nota en la aprobación cada
## periodo, con su motivo; si el aporte cae, sigue y la pantalla lo avisa; quitarla se puede y se nota. Sin rebajas no hay clave en el
## estado; antes de 1990 no existen; la ficha dice en cuánto se paga cada inversión; el replay es idéntico.

var _fallos := 0


func _check(c: bool, msg: String) -> void:
	if not c:
		print("FALLO: ", msg)
		_fallos += 1


func _init() -> void:
	_correr.call_deferred()


func _gobierno(datos: Dictionary, sd: int) -> MotorTurno:
	var resp: Array[Dictionary] = []
	for p in datos["ideologia"]["preguntas"]:
		resp.append(p["opciones"][1])
	var m := Partida.crear(datos, sd, GeneradorPartido.construir_partido("Rebaja", "REB", "metropolitana", resp, datos["ideologia"]))
	m.estado.etapa = "gobierno"
	return m


func _aporte(m: MotorTurno, capacidad: float) -> void:
	for id in ["codelco", "bancoestado", "enap"]:
		m.estado.extra.get_or_add("empresas", {})[id] = m.mod.empresas.estado_de(id).merged({"cap": capacidad}, true)


func _reglas(datos: Dictionary) -> void:
	var m := _gobierno(datos, 31)
	var me: MotorEmpresas = m.mod.empresas
	var rb := me.rebaja
	var c := rb.cfg()
	m.estado.indicadores["capital"] = 50.0
	_check(rb.disponibles() == c["orden"], "en 2026 están las tres rebajas")
	var r := me.actuar("rebaja", "mesa")
	_check(not bool(r["ok"]) and String(r["razon"]) == "rebaja_sin_aporte" and rb.falta("mesa") > 0.0, "sin aporte no se aprueba (%s)" % r)
	_check(not m.estado.extra.has("rebaja"), "sin rebajas no hay clave en el estado")
	_check(String(me.actuar("rebaja", "nada")["razon"]) == "empresa_parametro", "una rebaja que no existe se rechaza")
	_aporte(m, 0.8)
	var ap := float(me.aporte_anual()["gestion"])
	_check(ap > float(c["tipos"]["mesa"]["costo_anual"]) * float(c["holgura"]), "invertir da aporte (%.2f)" % ap)
	_check(bool(me.actuar("rebaja", "mesa")["ok"]) and is_equal_approx(m.estado.ind("capital"), 50.0 - float(c["costo_capital"])), "se aprueba y cuesta capital")
	_check(is_equal_approx(rb.costo_anual(), float(c["tipos"]["mesa"]["costo_anual"])) and rb.descubierto() == 0.0, "rige y está cubierta")
	_check(String(me.actuar("rebaja", "pyme")["razon"]) == "rebaja_espera" and rb.espera() == int(c["espera_semanas"]), "hay que esperar para la siguiente")
	m.estado.extra["rebaja"].erase("ult")
	# cada periodo: caja y aprobación, con su motivo
	var caja := m.estado.ind("fiscal")
	var apro := m.estado.ind("aprobacion")
	rb.periodo(1.0 / 13.0)
	_check(is_equal_approx(caja - m.estado.ind("fiscal"), float(c["tipos"]["mesa"]["costo_anual"]) / 13.0), "cuesta caja cada periodo")
	_check(m.estado.ind("aprobacion") > apro, "la gente la nota")
	# si el aporte cae, sigue rigiendo, la caja la paga y no se aprueba otra
	_aporte(m, 0.0)
	_check(rb.activas().has("mesa") and rb.descubierto() > 0.0, "si el aporte cae, la rebaja queda descubierta")
	_check(String(me.actuar("rebaja", "pyme")["razon"]) == "rebaja_sin_aporte", "descubierto no se aprueba otra")
	apro = m.estado.ind("aprobacion")
	_check(bool(me.actuar("quitar_rebaja", "mesa")["ok"]) and rb.activas().is_empty() and m.estado.ind("aprobacion") < apro, "quitarla se puede y se nota")
	# lo que rinde una inversión: Codelco se paga en pocos años; una empresa chica, no
	var bueno := me.rinde("modernizar", "codelco")
	var malo := me.rinde("modernizar", "polla")
	for cap in [0.0, 0.8, 2.0]:  # lo que promete la ficha es lo que cambia el aporte, también con la curva
		_aporte(m, cap)
		var antes := float(me.aporte_anual()["gestion"])
		var promete := float(me.rinde("modernizar", "codelco")["anual"])
		var s := me.estado_de("codelco")
		s["cap"] = me._crecer(cap, float(datos["leyes"]["empresas_estado"]["acciones"]["modernizar"]["capacidad"]))
		m.estado.extra["empresas"]["codelco"] = s
		_check(is_equal_approx(float(me.aporte_anual()["gestion"]) - antes, promete), "capacidad %.1f: la ficha promete %.2f y rinde %.2f" % [cap, promete, float(me.aporte_anual()["gestion"]) - antes])
	_check(float(bueno["anios"]) < 4.0 and float(malo["anios"]) > 20.0, "rinde distinto: Codelco %.1f años, Polla %.1f" % [bueno["anios"], malo["anios"]])


func _epoca(datos: Dictionary) -> void:
	var gob := "gob_ibanez_1952"
	var d := Escenario.aplicar(datos, Epoca.a_escenario(datos, Epoca.epoca_de(gob), gob))
	_check(not d.is_empty(), "existe un gobierno anterior a 1990")
	var viejo := MotorTurno.new()
	viejo.catalogo_leyes = d["leyes"]
	viejo.estado = EstadoSimulacion.new()
	_check(RebajaEmpresas.new(viejo).disponibles().is_empty(), "antes de 1990 no hay estas rebajas")
	viejo.estado.dias_carrera = 40 * 366
	_check(not RebajaEmpresas.new(viejo).disponibles().is_empty(), "una carrera que pasa de 1990 sí las ve")


func _pantalla(datos: Dictionary) -> void:
	for ancho in [390, 1280]:
		root.content_scale_size = Vector2i(ancho, 844 if ancho == 390 else 720)
		var m := _gobierno(datos, 77)
		m.estado.indicadores["capital"] = 50.0
		var pe := PantallaEmpresas.crear(m)
		root.add_child(pe)
		await _cuadros(3)
		_check(pe.find_child("RebajasEmpresas", true, false) != null and pe.find_child("ParteDelGasto", true, false) != null, "%d: la pantalla dice qué parte del gasto pagan" % ancho)
		_check(pe.find_child("BotonRebaja_mesa", true, false) == null and pe.find_child("Falta", true, false) != null, "%d: sin aporte dice cuánto falta" % ancho)
		pe.free()
		_aporte(m, 0.8)
		pe = PantallaEmpresas.crear(m)
		root.add_child(pe)
		await _cuadros(3)
		var b := pe.find_child("BotonRebaja_mesa", true, false) as Button
		_check(b != null and b.size.y >= Tema.TACTIL - 0.5 and b.get_global_rect().end.x <= ancho, "%d: con aporte hay botón de 44 px que cabe" % ancho)
		if b != null:
			b.pressed.emit()
			await _cuadros(3)
			_check(m.mod.empresas.rebaja.activas().has("mesa"), "%d: el botón la aprueba" % ancho)
			_check(pe.find_child("AvisoRebaja", true, false) != null, "%d: y lo avisa" % ancho)
			b = pe.find_child("BotonRebaja_mesa", true, false) as Button
			_check(b != null and b.text == "Quitar", "%d: ahora se puede quitar" % ancho)
		_aporte(m, 0.0)
		(pe.find_child("Filtro_total", true, false) as Button).pressed.emit()
		await _cuadros(2)
		_check(pe.find_child("RebajasEmpresas", true, false) == null, "%d: la tarjeta va solo en «Todas»" % ancho)
		(pe.find_child("Filtro_todas", true, false) as Button).pressed.emit()
		await _cuadros(2)
		_check(pe.find_child("RebajaDescubierta", true, false) != null, "%d: avisa si la caja la está pagando" % ancho)
		pe.free()


func _cuadros(n: int) -> void:
	for _i in range(n):
		await process_frame


func _replay(datos: Dictionary) -> void:
	## Con holgura 0 la rebaja se aprueba sin invertir: así la partida entera sale de sus entradas y se compara el replay.
	var d := datos.duplicate()
	d["leyes"] = (datos["leyes"] as Dictionary).duplicate(true)
	d["leyes"]["empresas_estado"]["rebaja"]["holgura"] = 0.0
	d["leyes"]["empresas_estado"]["rebaja"]["espera_semanas"] = 3
	var resp: Array[Dictionary] = []
	for p in d["ideologia"]["preguntas"]:
		resp.append(p["opciones"][1])
	var rng := RandomNumberGenerator.new()
	for sd in range(5652, 5670):
		rng.seed = sd
		var m := Partida.crear(d, sd, GeneradorPartido.construir_partido("Reb", "REB", "metropolitana", resp, d["ideologia"]))
		for _s in range(int(d["leyes"]["hemiciclo"]["semanas_campana"])):
			Bots.jugar_turno(m, "codicioso", rng)
			m.terminar_turno()
		if not Bots.elegir(m, d, "codicioso", rng) or m.estado.etapa != "gobierno":
			continue
		_check(bool(m.mod.empresas.actuar("rebaja", "mesa")["ok"]), "se aprueba en una partida jugada")
		for _s in range(5):
			m.terminar_turno()
		_check(bool(m.mod.empresas.actuar("quitar_rebaja", "mesa")["ok"]) and not bool(m.mod.empresas.actuar("rebaja", "trabajo")["ok"]), "se quita y la siguiente espera")
		for _s in range(3):
			m.terminar_turno()
		_check(bool(m.mod.empresas.actuar("rebaja", "trabajo")["ok"]), "pasada la espera se aprueba otra")
		m.terminar_turno()
		var h := Datos.huella(d)
		var rep := Partida.reproducir(d, JSON.parse_string(JSON.stringify(m.estado.exportar_guardado(h))))
		_check(rep != null and rep.estado.calcular_huella() == m.estado.calcular_huella(), "el replay es idéntico")
		return
	_check(false, "ningún bot llegó al gobierno")


func _correr() -> void:
	Movimiento.forzado = 0
	var datos := Datos.cargar_todo()
	_reglas(datos)
	_epoca(datos)
	await _pantalla(datos)
	_replay(datos)
	if _fallos == 0:
		print("test_rebaja_empresas OK")
	quit(1 if _fallos > 0 else 0)
