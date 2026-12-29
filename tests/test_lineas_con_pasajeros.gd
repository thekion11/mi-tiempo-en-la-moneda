extends SceneTree
## Las líneas trazadas a mano viven igual que las del Comité (repaso conjunto, 29-dic-2026): al abrir llevan los pasajeros que prometió el análisis y al
## ampliarlas crece la demanda.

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
	_ampliar("fin")
	_ampliar("ini")
	_check(_hechos == 7, "se jugaron los siete casos (%d)" % _hechos)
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
	_check(RedMetro._region(m, String(m.estado.lineas_jugador[0]["prop"])) == "metropolitana", "%s: opina su región, no el país" % modo)
	_abrir(m)
	_check(m.mod.metro.funciona("P1"), "%s: abre con pasajeros" % modo)
	var c: Dictionary = m.mod.metro.calcular("P1", int(m.mod.metro.estado("P1")["i"]), false, int(m.mod.metro.cfg()["reglas"]["semanas_madurez"]))
	var prometido := float(r["estudio"]["viajes"])
	_check(absf(float(c["viajes"]) / prometido - 1.0) < 0.35, "%s: madura lleva lo prometido (%d de %d)" % [modo, c["viajes"], prometido])
	var vehiculo: String = {"tranvia": "tranvia", "buses": "bus"}.get(modo, "tren")
	_check(String(m.mod.metro.de_linea("P1")["vehiculo"]) == vehiculo, "%s: con sus vehículos" % modo)
	_hechos += 1


func _ampliar(desde: String) -> void:
	var m := _motor()
	_llenar(m)
	m.mod.lineas.aprobar({"modo": "metro", "est": Cap.puntos(Cap.SEXTA)})
	_abrir(m)
	var ln: Dictionary = m.estado.lineas_jugador[0]
	var nombre := String(ln["nombres_estaciones"][0])
	var antes: Dictionary = m.mod.metro.estado("P1").duplicate()
	var cabo: Array = ln["estaciones"][0 if desde == "ini" else 6]
	var p := Vector2(cabo[0], cabo[1])
	var signo := 1.0 if desde == "ini" else -1.0
	_llenar(m)
	var r := m.mod.lineas.aprobar({"modo": "", "linea": "P1", "desde": desde, "est": PackedVector2Array([p + Vector2(0.03, 0.045 * signo), p + Vector2(0.06, 0.09 * signo)])})
	_check(bool(r["ok"]), "%s: se amplía: %s" % [desde, r.get("razon")])
	if not bool(r["ok"]):
		return
	_abrir(m)
	_check((ln["estaciones"] as Array).size() == 9, "%s: la línea queda con nueve" % desde)
	var corre := 2 if desde == "ini" else 0
	_check(String(ln["nombres_estaciones"][corre]) == nombre, "%s: los nombres siguen en su estación" % desde)
	var ahora: Dictionary = m.mod.metro.estado("P1")
	_check(float(ahora["pob"]) > float(antes["pob"]) and float(ahora["km"]) > float(antes["km"]) and int(ahora["f"]) >= m.mod.metro.trenes_para("P1", int(ahora["i"])), "%s: más gente, más largo y con los trenes que hacen falta" % desde)
	_hechos += 1
