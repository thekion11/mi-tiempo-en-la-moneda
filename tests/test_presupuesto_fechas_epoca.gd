extends SceneTree
## Semana del 29-dic-2026, puntos 45 y 65 (semana-29dic/registro.md):
## - 45: el reparto de la Ley de Presupuestos de un gobierno de época ya no cita la ley de 2026 (BasePresupuesto): desde 1833, «la ley de
##   presupuestos del año»; en la Colonia, «las cuentas de la Real Hacienda»; entre 1810 y 1832, «las cuentas del gobierno». Hoy, igual
##   que antes.
##   Revisión del 29-dic: la base sale de la fecha de la semana en curso, no del año en que empezó el gobierno (Prieto, 1831-1841, ya no
##   dice «las cuentas del gobierno» toda la partida); de 1828 a 1832, «el presupuesto que aprueba el Congreso» (Constitución de 1828,
##   art. 46 N°3); la Reconquista (Osorio, Marcó del Pont), «las cuentas de la Real Hacienda».
## - 65: las 129 fechas marcadas como aproximadas en data/epocas (precision_fecha, fecha_aproximada) se muestran con «hacia» («around»)
##   y solo con lo que se sabe (FechaHistorica): en la Enciclopedia, en la cabecera del evento y en la línea de tiempo final.

var fallos := 0
var _motor_1938: WeakRef = null  # el motor de la pantalla de 1938, para ver que se libera al cerrarla


func _check(cond: bool, msg: String) -> void:
	if not cond:
		fallos += 1
		print("FALLO: ", msg)


func _motor(datos: Dictionary, gob: String) -> MotorTurno:
	var respuestas: Array[Dictionary] = []
	for p in datos["ideologia"]["preguntas"]:
		respuestas.append(p["opciones"][1])
	var partido := GeneradorPartido.construir_partido("Partido Prueba", "PRU", "metropolitana", respuestas, datos["ideologia"])
	if gob != "":
		partido["escenario"] = Epoca.a_escenario(datos, Epoca.epoca_de(gob), gob)
	var m := Partida.crear(datos, 13, partido)
	m.elegir_gabinete(m.estado.gabinete.duplicate())
	return m


func _gobierno_hoy(datos: Dictionary) -> MotorTurno:
	## Partida de hoy ganada (como tests/test_presupuesto_crisis.gd): la ley se reparte gobernando.
	for sd in range(13, 33):
		var rng := RandomNumberGenerator.new()
		rng.seed = sd
		var resp: Array[Dictionary] = []
		for pr in datos["ideologia"]["preguntas"]:
			resp.append(pr["opciones"][1])
		var m := Partida.crear(datos, sd, GeneradorPartido.construir_partido("Pyc", "PYC", "metropolitana", resp, datos["ideologia"]))
		for _s in range(int(datos["leyes"]["hemiciclo"]["semanas_campana"])):
			Bots.jugar_turno(m, "codicioso", rng)
			m.terminar_turno()
		if Bots.elegir(m, datos, "codicioso", rng) and m.estado.etapa == "gobierno":
			return m
		LiberarMotor.liberar(m)
	return null


func _textos(n: Node, out: PackedStringArray) -> void:
	if n is Label:
		out.append((n as Label).text)
	elif n is Button:
		out.append((n as Button).text)
	for c in n.get_children():
		_textos(c, out)


func _todo(n: Node) -> String:
	var t := PackedStringArray()
	_textos(n, t)
	return "\n".join(t)


func _hasta_el_plazo(m: MotorTurno) -> bool:
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	var tope := 70
	while tope > 0 and m.estado.etapa == "gobierno" and not bool(m.mod.ley_presupuestos.ventana()["abierta"]):
		tope -= 1
		Bots.jugar_turno(m, "codicioso", rng)
		m.terminar_turno()
	return bool(m.mod.ley_presupuestos.ventana()["abierta"])


func _bases(datos: Dictionary) -> void:
	var hoy := _motor(datos, "")
	_check(BasePresupuesto.modo_manual(hoy) == "A mano, desde la ley 2026" and BasePresupuesto.sin_cambios(hoy, "X") == "X: sin cambios frente a la ley 2026."
		and BasePresupuesto.nota_bases(hoy).begins_with("Bases: Ley de Presupuestos 2026 por partida"), "hoy: los textos de siempre")
	LiberarMotor.liberar(hoy)
	for par in [["gob_valdivia_1541", "las cuentas de la Real Hacienda"], ["gob_pinto_1827", "las cuentas del gobierno"],
			["gob_prieto_1831", "el presupuesto que aprueba el Congreso"], ["gob_osorio_1814", "las cuentas de la Real Hacienda"],
			["gob_marco_del_pont_1815", "las cuentas de la Real Hacienda"], ["gob_primera_junta_1810", "las cuentas del gobierno"],
			["gob_aguirre_cerda_1938", "la ley de presupuestos del año"], ["gob_aylwin_1990", "la ley de presupuestos del año"]]:
		var m := _motor(datos, String(par[0]))
		var t := "\n".join([BasePresupuesto.modo_manual(m), BasePresupuesto.sin_cambios(m, "X"), BasePresupuesto.sin_subidas(m), BasePresupuesto.nota_bases(m)])
		_check(not t.contains("2026"), "%s: no cita la ley de 2026:\n%s" % [par[0], t])
		_check(BasePresupuesto.modo_manual(m) == "A mano, desde " + String(par[1]), "%s: «A mano, desde %s» (%s)" % [par[0], par[1], BasePresupuesto.modo_manual(m)])
		_check(BasePresupuesto.nota_bases(m).contains("ilustrativo"), "%s: la nota dice que el reparto es ilustrativo" % par[0])
		LiberarMotor.liberar(m)


func _adelantar(m: MotorTurno, hasta: String) -> void:
	## Corre el reloj del gobierno hasta la semana que contiene `hasta` (ISO), sin jugar los turnos: solo se lee la fecha.
	while BasePresupuesto.fecha(m) < hasta and m.estado.dia_actual < 40000:
		m.estado.dia_actual += m.estado.dias_por_turno


func _bases_por_fecha(datos: Dictionary) -> void:
	## La base cambia con la fecha de la partida, no con el año en que empezó el gobierno.
	var m := _motor(datos, "gob_prieto_1831")
	_check(BasePresupuesto.fecha(m).begins_with("1831"), "Prieto empieza en 1831 (%s)" % BasePresupuesto.fecha(m))
	_check(BasePresupuesto.nombre(m) == "el presupuesto que aprueba el Congreso", "Prieto 1831: Constitución de 1828 (%s)" % BasePresupuesto.nombre(m))
	_adelantar(m, "1832-12-20")
	_check(BasePresupuesto.nombre(m) == "el presupuesto que aprueba el Congreso", "Prieto en dic-1832: aún la de 1828 (%s, %s)" % [BasePresupuesto.fecha(m), BasePresupuesto.nombre(m)])
	_adelantar(m, "1833-01-08")
	_check(BasePresupuesto.fecha(m).begins_with("1833"), "el reloj llegó a 1833 (%s)" % BasePresupuesto.fecha(m))
	_check(BasePresupuesto.nombre(m) == "la ley de presupuestos del año", "Prieto desde 1833: la ley del año (%s)" % BasePresupuesto.nombre(m))
	_check(BasePresupuesto.modo_manual(m) == "A mano, desde la ley de presupuestos del año", "Prieto 1833: el botón sigue la fecha")
	LiberarMotor.liberar(m)
	var p := _motor(datos, "gob_pinto_1827")
	_check(BasePresupuesto.nombre(p) == "las cuentas del gobierno", "Pinto 1827: antes de la Constitución de 1828")
	_adelantar(p, "1828-08-15")
	_check(BasePresupuesto.nombre(p) == "el presupuesto que aprueba el Congreso", "Pinto desde ago-1828: la Constitución de 1828 (%s, %s)" % [BasePresupuesto.fecha(p), BasePresupuesto.nombre(p)])
	LiberarMotor.liberar(p)
	var o := _motor(datos, "gob_osorio_1814")
	_check(BasePresupuesto.reconquista(o), "Osorio es de la Reconquista")
	_adelantar(o, "1815-06-01")
	_check(BasePresupuesto.nombre(o) == "las cuentas de la Real Hacienda", "Osorio en 1815: Real Hacienda (%s)" % BasePresupuesto.nombre(o))
	Idioma.aplicar("en")
	_check(BasePresupuesto.nombre(o) == "the Royal Treasury accounts", "en inglés: «the Royal Treasury accounts» (%s)" % BasePresupuesto.nombre(o))
	Idioma.aplicar("es")
	LiberarMotor.liberar(o)
	var c := _motor(datos, "gob_carrera_1814")
	_check(not BasePresupuesto.reconquista(c) and BasePresupuesto.nombre(c) == "las cuentas del gobierno", "Carrera 1814 (Patria Vieja): no es la Reconquista")
	LiberarMotor.liberar(c)
	var ov := _motor(datos, "gob_ovalle_1830")
	Idioma.aplicar("en")
	_check(BasePresupuesto.nombre(ov) == "the budget approved by Congress", "en inglés, 1830: «the budget approved by Congress» (%s)" % BasePresupuesto.nombre(ov))
	Idioma.aplicar("es")
	LiberarMotor.liberar(ov)


func _pantalla(datos: Dictionary) -> void:
	## Pantalla completa de 1938: antes de ingresar, con el proyecto a mano y con la votación; nada cita 2026.
	var m := _motor(datos, "gob_aguirre_cerda_1938")
	_check(_hasta_el_plazo(m), "1938: se abre el plazo de la ley")
	var p := PantallaReparto.crear(m)
	root.add_child(p)
	var b := p.find_child("Ingresar_manual", true, false) as Button
	_check(b != null and b.text == "A mano, desde la ley de presupuestos del año", "1938: el modo manual parte desde la ley del año (%s)" % (b.text if b != null else "sin botón"))
	var antes := _todo(p)
	if b != null:
		b.pressed.emit()
	var durante := _todo(p)
	_check(p.find_child("Partida_salud", true, false) != null, "1938: con el proyecto ingresado se ven las partidas")
	_check(durante.contains("sin cambios frente a la ley de presupuestos del año"), "1938: el ministro compara con la ley del año")
	for t in [antes, durante]:
		_check(not t.contains("2026"), "1938: la pantalla no cita 2026:\n%s" % t)
	p.free()
	_motor_1938 = weakref(m)
	LiberarMotor.liberar(m)
	var hoy := _gobierno_hoy(datos)
	_check(hoy != null and _hasta_el_plazo(hoy), "hoy: se abre el plazo de la ley")
	if hoy == null:
		return
	var ph := PantallaReparto.crear(hoy)
	root.add_child(ph)
	(ph.find_child("Ingresar_manual", true, false) as Button).pressed.emit()
	var th := _todo(ph)
	_check(th.contains("sin cambios frente a la ley 2026") and th.contains("Bases: Ley de Presupuestos 2026"), "hoy: la pantalla sigue citando la ley 2026")
	ph.free()
	LiberarMotor.liberar(hoy)


func _fechas() -> void:
	_check(FechaHistorica.texto("1541", true) == "hacia 1541", "año aproximado: «hacia 1541» (%s)" % FechaHistorica.texto("1541", true))
	_check(FechaHistorica.texto("1541-03", true) == "hacia mar 1541", "mes aproximado: «hacia mar 1541»")
	_check(FechaHistorica.texto("1973-09-30", true) == "hacia sep 1973", "día aproximado: sin el día (%s)" % FechaHistorica.texto("1973-09-30", true))
	_check(FechaHistorica.texto("1990-04-25", false) == Hitos.fecha_corta("1990-04-25") and FechaHistorica.texto("1990", false) == "1990"
		and FechaHistorica.texto("1896/1901", true) == "1896/1901", "las fechas sin marca y los rangos no cambian")
	var marcadas := 0
	var mal: Array = []
	for e: Dictionary in Epoca.indice().get("epocas", []):
		for g: Dictionary in Epoca.cargar(String(e["id"])).get("gobiernos", []):
			for ev: Dictionary in g.get("eventos", []):
				var aprox := ev.has("precision_fecha") or bool(ev.get("fecha_aproximada", false))
				marcadas += 1 if aprox else 0
				if FechaHistorica.de_evento(ev).begins_with("hacia ") != aprox:
					mal.append("%s (%s)" % [ev.get("id"), FechaHistorica.de_evento(ev)])
	_check(marcadas == 127, "127 hechos con la fecha marcada como aproximada en data/epocas (el registro decía 129) (%d)" % marcadas)
	_check(mal.is_empty(), "«hacia» justo en las marcadas: %s" % [mal.slice(0, 5)])


func _enciclopedia_y_eventos(datos: Dictionary) -> void:
	var col := VBoxContainer.new()
	FichaEnciclopedia._gobierno(col, {"epoca": "colonia", "dato": {"id": "gob_valdivia_1541"}})
	var t := _todo(col)
	_check(t.contains("hacia 1541 · Lavaderos de oro de Marga Marga"), "Enciclopedia: «hacia 1541 · Lavaderos de oro…»:\n%s" % t.left(400))
	col.free()
	col = VBoxContainer.new()
	FichaEnciclopedia._gobierno(col, {"epoca": "regimen_militar", "dato": {"id": "gob_junta_1973"}})
	t = _todo(col)
	_check(t.contains("hacia sep 1973 · Caravana de la Muerte"), "Enciclopedia: «hacia sep 1973 · Caravana de la Muerte»")
	col.free()
	var esc := Epoca.a_escenario(datos, Epoca.epoca_de("gob_junta_1973"), "gob_junta_1973")
	var errs := Escenario.errores(esc, datos)
	_check(errs.is_empty(), "el escenario con fechas aproximadas sigue siendo válido: %s" % [errs.slice(0, 3)])
	var hallado := false
	for ev: Dictionary in esc.get("eventos", []):
		if String((ev.get("meta", {}) as Dictionary).get("fecha_real", "")) == "1973-09-30":
			hallado = true
			_check(FechaHistorica.de_meta(ev), "el evento de la Caravana trae meta.fecha_aproximada")
			_check(RotuloOrigen.de_evento(ev) == "HECHO HISTÓRICO · hacia 1973", "cabecera: «HECHO HISTÓRICO · hacia 1973» (%s)" % RotuloOrigen.de_evento(ev))
	_check(hallado, "la Caravana de la Muerte entra como evento de 1973")
	var exacto := {"meta": {"fecha_real": "1990-04-25"}}
	_check(RotuloOrigen.de_evento(exacto) == "HECHO HISTÓRICO · 1990", "sin marca, la cabecera no cambia")
	_check(HojaMemoria.fecha("1973-09") == "septiembre de 1973", "la hoja de memoria nombra el mes")
	Idioma.aplicar("en")
	_check(FechaHistorica.texto("1541", true) == "around 1541", "en inglés: «around 1541» (%s)" % FechaHistorica.texto("1541", true))
	Idioma.aplicar("es")


func _init() -> void:
	_correr.call_deferred()


func _correr() -> void:
	var datos := Datos.cargar_todo()
	_bases(datos)
	_bases_por_fecha(datos)
	_fechas()
	_enciclopedia_y_eventos(datos)
	_pantalla(datos)
	await process_frame  # los nodos que la pantalla soltó con queue_free se van en este cuadro
	await process_frame
	_check(_motor_1938 != null and _motor_1938.get_ref() == null, "cerrada la pantalla de 1938 y liberado su motor, no queda en memoria (la función de repintar no lo retiene)")
	if fallos > 0:
		print("test_presupuesto_fechas_epoca: %d fallos" % fallos)
		quit(1)
		return
	print("test_presupuesto_fechas_epoca OK")
	quit(0)
