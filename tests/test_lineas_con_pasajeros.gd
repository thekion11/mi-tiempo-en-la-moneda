extends SceneTree
## Las líneas trazadas a mano viven igual que las del Comité (repaso conjunto, 29-dic-2026): al abrir llevan los pasajeros que prometió el análisis,
## sus imprevistos son los de su tipo de obra y solo mueven a su región, y al ampliarlas crece la demanda y nada elegido cambia de estación.

const Cap := preload("res://tests/captura_lineas_libres.gd")
var _fallos := 0
var _hechos := 0  # casos que llegaron al final
var _datos: Dictionary


func _check(c: bool, m: String) -> void:
	if not c:
		_fallos += 1
		print("FALLO LINEAS CON PASAJEROS: ", m)


func _init() -> void:
	_datos = Datos.cargar_todo()
	for modo in ["metro", "viaducto", "tranvia", "tren", "buses"]:
		_una(modo)
	_decisiones()
	_buses_que_crecen()
	_ampliar("fin")
	_ampliar("ini")
	_check(_hechos == 9, "se jugaron los nueve casos (%d)" % _hechos)
	if _fallos == 0:
		print("LINEAS CON PASAJEROS OK")
	quit(0 if _fallos == 0 else 1)


func _motor() -> MotorTurno:
	var resp: Array[Dictionary] = []
	for p in _datos["ideologia"]["preguntas"]:
		resp.append(p["opciones"][1])
	var m := Partida.crear(_datos, 7, GeneradorPartido.construir_partido("P", "P", "metropolitana", resp, _datos["ideologia"]))
	m.estado.etapa = "gobierno"
	return m


func _llenar(m: MotorTurno) -> void:
	m.estado.pa_actual = 10
	m.estado.indicadores["fiscal"] = 95.0
	m.estado.indicadores["capital"] = 90.0


func _abrir(m: MotorTurno) -> void:
	for o in m.estado.obras_en_curso:
		o["dias_avanzados"] = o["dias_totales"]
	m.obras.avanzar(m.estado, 5, m.fx.aplicar_efecto, func(_x: String) -> void: pass)
	m.mod.metro.amanecer()


func _una(modo: String) -> void:
	var m := _motor()
	_llenar(m)
	var r := m.mod.lineas.aprobar({"modo": modo, "est": Cap.puntos(Cap.SEXTA)})
	_check(bool(r["ok"]), "%s se aprueba: %s" % [modo, r.get("razon")])
	if not bool(r["ok"]):
		return
	var esperado: Array = {"metro": ["subterranea"], "viaducto": ["elevada"]}.get(modo, ["superficie"])
	_check(m.mod.imprevistos.por_donde(m, m.estado.lineas_jugador[0]) == esperado, "%s: los imprevistos son de su tipo de obra" % modo)
	_check(RedMetro.region(m, String(m.estado.lineas_jugador[0]["prop"])) == "metropolitana", "%s: opina su región, no el país" % modo)
	_abrir(m)
	_check(m.mod.metro.funciona("P1"), "%s: abre con pasajeros" % modo)
	var c: Dictionary = m.mod.metro.calcular("P1", int(m.mod.metro.estado("P1")["i"]), false, int(m.mod.metro.cfg()["reglas"]["semanas_madurez"]))
	var prometido := float(r["estudio"]["viajes"])
	_check(float(c["ocupacion"]) > 0.3 or modo in ["metro", "viaducto", "tren"], "%s: abre pasando tan seguido como pide su gente, no vacía (%.2f)" % [modo, c["ocupacion"]])
	_check(absf(RedCrecimiento.km(m.estado.lineas_jugador[0]) - float(r["estudio"]["km"])) < 0.06, "%s: los kilómetros son los del análisis en todas partes" % modo)
	_check(absf(float(c["viajes"]) / prometido - 1.0) < 0.35, "%s: madura lleva lo prometido (%d de %d)" % [modo, c["viajes"], prometido])
	var vehiculo: String = {"tranvia": "tranvia", "buses": "bus"}.get(modo, "tren")
	_check(String(m.mod.metro.de_linea("P1")["vehiculo"]) == vehiculo, "%s: con sus vehículos" % modo)
	_hechos += 1


func _decisiones() -> void:
	## Lo que elegiste al presentarla se nota cuando ya lleva gente: en andenes cortos cabe la mitad.
	var caben := {}
	for op in ["largos", "cortos"]:
		var m := _motor()
		_llenar(m)
		m.mod.lineas.aprobar({"modo": "metro", "est": Cap.puntos(Cap.SEXTA), "dec": {"andenes": op}})
		_abrir(m)
		caben[op] = float(m.mod.metro.de_linea("P1")["capacidad"])
	_check(is_equal_approx(caben["cortos"], caben["largos"] * 0.5), "los andenes cortos llevan la mitad (%s)" % caben)
	_hechos += 1


func _buses_que_crecen() -> void:
	## Una línea de buses que se amplía varias veces pasa más seguido, en vez de ir cada vez más llena.
	var m := _motor()
	_llenar(m)
	m.mod.lineas.aprobar({"modo": "buses", "est": Cap.puntos(Cap.SEXTA)})
	_abrir(m)
	var antes := int(m.mod.metro.estado("P1")["i"])
	RedMetro.crecer(m.estado, "P1", float(m.mod.metro.estado("P1")["pob"]) * 2.0, 5.0)
	m.mod.metro.amanecer()
	var s := m.mod.metro.estado("P1")
	var c := m.mod.metro.calcular("P1", int(s["i"]), false, int(m.mod.metro.cfg()["reglas"]["semanas_madurez"]))
	_check(int(s["i"]) > antes and float(c["ocupacion"]) < 0.95 and int(s["f"]) >= m.mod.metro.trenes_para("P1", int(s["i"])), "los buses crecen con su gente (%.2f)" % c["ocupacion"])
	_hechos += 1


func _ampliar(desde: String) -> void:
	var m := _motor()
	_llenar(m)
	m.mod.lineas.aprobar({"modo": "metro", "est": Cap.puntos(Cap.SEXTA)})
	_abrir(m)
	var ln: Dictionary = m.estado.lineas_jugador[0]
	m.estado.extra["estaciones"] = {"P1": {"e": {"0": {"m": "barrio"}, "3": {"c": "x"}}, "ab": 7, "g": {"0:m": 1.0}}}
	m.estado.extra["imprevistos"] = {"o": {}, "act": {}, "h": [{"id": "vasijas", "lin": "P1", "est": 2, "v": 2, "op": 0, "c": 1, "sem": 0, "s": 1}]}
	var nombre: Array = [String(ln["nombres_estaciones"][0]), String(ln["nombres_estaciones"][2])]
	var antes: Dictionary = m.mod.metro.estado("P1").duplicate()
	var cabo: Array = ln["estaciones"][0 if desde == "ini" else 6]
	var p := Vector2(cabo[0], cabo[1])
	var signo := 1.0 if desde == "ini" else -1.0
	_llenar(m)
	var r := m.mod.lineas.aprobar({"modo": "", "linea": "P1", "desde": desde, "est": PackedVector2Array([p + Vector2(0.03, 0.045 * signo), p + Vector2(0.06, 0.09 * signo)])})
	_check(bool(r["ok"]), "%s: se amplía: %s" % [desde, r.get("razon")])
	if not bool(r["ok"]):
		return
	var ob: Dictionary = m.estado.obras_en_curso[-1]
	ob["dias_avanzados"] = int(float(ob["dias_totales"]) * 0.7)
	_check(m.mod.imprevistos._llega(m, m.estado.extra["imprevistos"], ob, "P1", 0.7), "%s: la ampliación tiene sus imprevistos" % desde)
	var est := int(m.estado.extra["imprevistos"]["act"]["est"])
	var donde := ImprevistosObra.nombre_estacion(ln, est)
	_check((ln["ampliaciones"][0]["nombres_estaciones"] as Array).has(donde), "%s: ocurren en una estación nueva (%s)" % [desde, donde])
	ob["pausa"] = 0
	_check(not ObrasVista.proxima_apertura(m, ob)["tramo"], "%s: una ampliación no anuncia un primer tramo" % desde)
	m.obras.avanzar(m.estado, 5, m.fx.aplicar_efecto, func(_x: String) -> void: pass)
	_check(not ob.has("tramo"), "%s: ni lo abre" % desde)
	var es := m.mod.estaciones
	var nueva := -1 if desde == "ini" else 7
	_check(es.indices("P1").size() == 9 and es.indices("P1").has(nueva) and not es.abierta("P1", nueva), "%s: sus estaciones ya se pueden preparar" % desde)
	_llenar(m)
	var prev := es.prever("P1:%d" % nueva, "m:mar")
	_check(int(prev["abiertas"]) == 0 and absf(float(prev["caja"]) + float(es.prever("P1:0", "m:mar")["caja"])) > 0.0 and bool(es.decidir("P1:%d" % nueva, "m:mar")["ok"]), "%s: al precio de antes de abrir" % desde)
	var plano := RedVista.new()  # con la ampliación en obras hay dos trozos con el mismo id
	plano.cargas = PantallaRed._cargas(m)
	var trozos: Array = UrbanoEsquema.preparar(Vector2(360, 500), Vector2(10, 10), m.estado.lineas_jugador)["lineas"].filter(func(l: Dictionary) -> bool: return String(l["id"]) == "P1")
	_check(trozos.size() == 2 and plano._llenas(trozos, 1.0).size() == 7, "%s: «Tus líneas» pinta la carga de las siete que funcionan" % desde)
	plano.free()
	_abrir(m)
	_check((ln["estaciones"] as Array).size() == 9, "%s: la línea queda con nueve" % desde)
	var corre := 2 if desde == "ini" else 0
	_check(String(ln["nombres_estaciones"][corre]) == nombre[0] and m.estado.extra["estaciones"]["P1"]["e"].has(str(corre)) and m.estado.extra["estaciones"]["P1"]["g"].has("%d:m" % corre), "%s: lo elegido sigue en su estación" % desde)
	_check(String(ln["nombres_estaciones"][int(m.estado.extra["imprevistos"]["h"][0]["est"])]) == nombre[1], "%s: lo hallado, también" % desde)
	_check(String(ln["nombres_estaciones"][int(m.estado.extra["imprevistos"]["act"]["est"])]) == donde, "%s: y el imprevisto nuevo" % desde)
	_check(String(es.elegido("P1", 1 if desde == "ini" else 7).get("m", "")) == "mar" and es.abierta("P1", 1 if desde == "ini" else 7), "%s: lo preparado abre con ella" % desde)
	es.amanecer()
	_check(not m.estado.extra["estaciones"]["P1"].has("nuevas") and int(m.estado.extra["estaciones"]["P1"]["ab"]) == 9, "%s: y se celebra una vez" % desde)
	var ahora: Dictionary = m.mod.metro.estado("P1")
	_check(float(ahora["pob"]) > float(antes["pob"]) and float(ahora["km"]) > float(antes["km"]) and int(ahora["f"]) >= m.mod.metro.trenes_para("P1", int(ahora["i"])), "%s: más gente, más largo y con los trenes que hacen falta" % desde)
	_hechos += 1
