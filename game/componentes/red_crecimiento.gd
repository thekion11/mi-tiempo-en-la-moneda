class_name RedCrecimiento
extends RefCounted
## Cómo creció la red de Metro en tu gobierno (dueño, 26-dic-2026: «Prepara las cinco», idea 3: el mapa para compartir). Solo
## presentación: arma los hitos (línea aprobada, primer tramo, línea abierta) desde el registro de acciones de la partida y dice cómo
## estaba cada línea en cualquier día. No guarda nada y no toca el motor.

const TIPOS := {"propuesta_aprobada": "aprobada", "obra_tramo": "tramo", "obra_terminada": "abierta"}
const ORDEN := {"aprobada": 0, "tramo": 1, "abierta": 2}


static func inicio(motor: MotorTurno) -> int:
	## Hora Unix del primer día del mandato: el reloj único de la carrera (Barras.fecha_iso).
	return int(Time.get_unix_time_from_datetime_string(String(motor.catalogo_leyes["calendario"]["fecha_inicio_mandato"]) + "T00:00:00"))


static func iso(motor: MotorTurno, dia: int) -> String:
	return Time.get_date_string_from_unix_time(inicio(motor) + dia * 86400)


static func hoy(motor: MotorTurno) -> int:
	## Días desde el inicio del mandato hasta la semana actual, con el mismo reloj que los hitos (la fecha de Barras cuenta desde la
	## campaña cuando el gobierno ya terminó).
	var e := motor.estado
	return RelojPeriodos.base(e, e.registro_acciones.size()) + (e.turno_actual - 1) * e.dias_por_turno


static func hitos(motor: MotorTurno) -> Array[Dictionary]:
	## Hitos de la red, del más antiguo al más nuevo: {dia, iso, id, nombre, tipo} con tipo «aprobada», «tramo», «abierta» o «real»
	## (una línea real en construcción que abrió durante la partida).
	var e := motor.estado
	var linea_de := {}  # obra -> línea del jugador
	for o in e.obras_en_curso + e.obras_terminadas:
		if String(o.get("linea", "")) != "":
			linea_de[String(o["id"])] = String(o["linea"])
	var nombres := {}
	for ln in e.lineas_jugador:
		nombres[String(ln["id"])] = nombre(ln)
	var res: Array[Dictionary] = []
	if nombres.is_empty():
		return res
	var aprobadas := 0  # las líneas se numeran por orden de aprobación (MotorCartas.aprobar_propuesta): la misma propuesta puede repetirse en otro gobierno
	for i in range(e.registro_acciones.size()):
		var a: Dictionary = e.registro_acciones[i]
		var tipo := String(TIPOS.get(String(a["tipo"]), ""))
		if tipo == "":
			continue
		var det: Dictionary = a["detalle"]
		if tipo == "aprobada":
			aprobadas += 1
		var id := "P%d" % aprobadas if tipo == "aprobada" else String(linea_de.get(String(det.get("obra", "")), ""))
		if not nombres.has(id):
			continue
		var dia := RelojPeriodos.base(e, i) + (int(a["turno"]) - 1) * e.dias_por_turno
		res.append({"dia": dia, "iso": iso(motor, dia), "id": id, "nombre": nombres[id], "tipo": tipo})
	var desde: int = res[0]["dia"] if not res.is_empty() else 0
	var fin := hoy(motor)
	for l in UrbanoBase.datos().get("metro", []):
		if not bool(l.get("futuro", false)):
			continue
		var d := (int(Time.get_unix_time_from_datetime_string(String(l["apertura_fecha"]) + "T00:00:00")) - inicio(motor)) / 86400
		if d >= mini(desde, 0) and d <= fin:
			res.append({"dia": d, "iso": String(l["apertura_fecha"]), "id": String(l["id"]), "nombre": String(l["id"]), "tipo": "real"})
	res.sort_custom(func(x: Dictionary, y: Dictionary) -> bool:
		if int(x["dia"]) != int(y["dia"]):
			return int(x["dia"]) < int(y["dia"])
		return int(ORDEN.get(x["tipo"], 3)) < int(ORDEN.get(y["tipo"], 3)))
	return res


static func lineas(motor: MotorTurno, dia: int, marcas: Array[Dictionary]) -> Array:
	## Las líneas del jugador como estaban ese día (copias): las que aún no se aprobaban no aparecen y las abiertas van «operativa».
	var estado := {}
	for h in marcas:
		if int(h["dia"]) <= dia and String(h["tipo"]) != "real":
			estado[h["id"]] = h["tipo"]
	var res: Array = []
	for ln in motor.estado.lineas_jugador:
		var t := String(estado.get(String(ln["id"]), ""))
		if t == "":
			continue
		var c: Dictionary = (ln as Dictionary).duplicate()
		c["estado"] = "operativa" if t == "abierta" else "en_construccion"
		c["primer_tramo"] = float(motor.catalogo_leyes["obras"]["tramos"]["umbral"]) if t == "tramo" else 0.0  # parte de la línea que ya funciona
		res.append(c)
	return res


static func km(ln: Dictionary) -> float:
	## Largo del trazado en kilómetros, en metros reales del plano (UrbanoEsquema.M_ANCHO y M_ALTO).
	var t: Array = ln["trazado"]
	var m := 0.0
	for i in range(1, t.size()):
		var d := Vector2(float(t[i][0]) - float(t[i - 1][0]), float(t[i][1]) - float(t[i - 1][1]))
		m += (d * Vector2(UrbanoEsquema.M_ANCHO, UrbanoEsquema.M_ALTO)).length()
	return m / 1000.0


static func abierto(ln: Dictionary) -> Dictionary:
	## Lo que ya funciona de esa línea (una copia de lineas()): {estaciones, km}. Con el primer tramo, la parte abierta.
	var n := (ln["estaciones"] as Array).size()
	if String(ln["estado"]) == "operativa":
		return {"estaciones": n, "km": km(ln)}
	var p := float(ln.get("primer_tramo", 0.0))
	return {"estaciones": 0, "km": 0.0} if p <= 0.0 else {"estaciones": mini(n, clampi(roundi(p * float(n - 1)), 1, maxi(1, n - 2)) + 1), "km": km(ln) * p}


static func fechas(id: String, marcas: Array[Dictionary]) -> String:
	## La historia de una línea en pocas palabras: «completa 23 dic 2026».
	var ultimo := {}
	for h in marcas:
		if String(h["id"]) == id and String(h["tipo"]) != "real":
			ultimo = h
	if ultimo.is_empty():
		return ""
	return Idioma.t(String({"aprobada": "aprobada %s", "tramo": "abre el primer tramo %s", "abierta": "completa %s"}[ultimo["tipo"]])) % Hitos.fecha_corta(String(ultimo["iso"]))


static func nombre(ln: Dictionary) -> String:
	## El nombre que le puso el jugador, tal cual, o el de la propuesta en el idioma actual.
	return String(ln["nombre"]) if bool(ln.get("nombre_propio", false)) else Idioma.t(String(ln["nombre"]))


static func estacion(n: String) -> String:
	## «Estación 3» (sin nombre propio) en el idioma actual; los nombres del jugador, tal cual.
	var k := n.trim_prefix("Estación ")
	return Idioma.t("Estación %d") % int(k) if n.begins_with("Estación ") and k.is_valid_int() else n


static func texto(h: Dictionary) -> String:
	## Una línea para el hito: «Línea del Sol: proyecto aprobado».
	var n := String(h["nombre"])
	match String(h["tipo"]):
		"aprobada":
			return Idioma.t("%s: proyecto aprobado") % n
		"tramo":
			return Idioma.t("%s: abre el primer tramo") % n
		"abierta":
			return Idioma.t("%s: obra completa") % n
	return Idioma.t("Abre la Línea %s") % UrbanoBase.nombre_corto(String(h["id"]))
