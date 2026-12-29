class_name RedCrecimiento
extends RefCounted
## Cómo creció la red de Metro en tu gobierno (dueño, 26-dic-2026: «Prepara las cinco», idea 3: el mapa para compartir). Solo
## presentación: arma los hitos (línea aprobada, primer tramo, línea abierta) desde el registro de acciones de la partida y dice cómo
## estaba cada línea en cualquier día. No guarda nada y no toca el motor.

const TIPOS := {"propuesta_aprobada": "aprobada", "linea_libre": "aprobada", "obra_tramo": "tramo", "obra_terminada": "abierta"}
const RED_REAL_DESDE := "2026-01-01"  # fecha de los datos de data/geo/urbano_real.json
const ORDEN := {"aprobada": 0, "tramo": 1, "abierta": 2, "ampliada": 2}


static func hay_red_real(motor: MotorTurno) -> bool:
	## El mapa trae la red de Metro de 2026: en un gobierno de otra época no se dibuja, porque esas líneas no existían.
	return iso(motor, 0) >= RED_REAL_DESDE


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


static func con_tramo(motor: MotorTurno) -> Array[String]:
	## Tus líneas que ya abrieron su primer tramo y siguen en obras, para que el mapa y «Tus líneas» digan lo mismo.
	var res: Array[String] = []
	for o in motor.estado.obras_en_curso:
		if o.has("tramo") and String(o.get("linea", "")) != "" and not bool(o.get("ampliacion", false)):
			res.append(String(o["linea"]))
	return res


static func hitos(motor: MotorTurno) -> Array[Dictionary]:
	## Hitos de la red, del más antiguo al más nuevo: {dia, iso, id, nombre, tipo} con tipo «aprobada», «tramo», «abierta», «ampliada» (con
	## `suma`, cuántas estaciones, `km` y `desde`, en qué punta) o «real» (una línea real en construcción que abrió durante la partida).
	var e := motor.estado
	var linea_de := {}  # obra -> línea del jugador (sin las ampliaciones: esa línea ya estaba abierta)
	var amplia := {}  # obra de ampliación terminada
	for o in e.obras_en_curso + e.obras_terminadas:
		if bool(o.get("ampliacion", false)):
			amplia[String(o["id"])] = o
		elif String(o.get("linea", "")) != "":
			linea_de[String(o["id"])] = String(o["linea"])
	var nombres := {}
	for ln in e.lineas_jugador:
		nombres[String(ln["id"])] = nombre(ln)
	var res: Array[Dictionary] = []
	if nombres.is_empty():
		return res
	var aprobadas := 0  # las del Comité y las trazadas a mano se numeran juntas, por orden de aprobación: la misma propuesta puede repetirse en otro gobierno
	for i in range(e.registro_acciones.size()):
		var a: Dictionary = e.registro_acciones[i]
		var tipo := String(TIPOS.get(String(a["tipo"]), ""))
		if tipo == "":
			continue
		var det: Dictionary = a["detalle"]
		if bool(det.get("ampliacion", false)):
			continue
		if tipo == "aprobada":
			aprobadas += 1
		var id := "P%d" % aprobadas if tipo == "aprobada" else String(linea_de.get(String(det.get("obra", "")), ""))
		var dia := RelojPeriodos.base(e, i) + (int(a["turno"]) - 1) * e.dias_por_turno
		var am: Dictionary = amplia.get(String(det.get("obra", "")), {})
		if tipo == "abierta" and nombres.has(String(am.get("linea", ""))):
			id = String(am["linea"])
			res.append({"dia": dia, "iso": iso(motor, dia), "id": id, "nombre": nombres[id], "tipo": "ampliada", "suma": (am["estaciones"] as Array).size(), "desde": am["desde"], "km": float(am.get("km", 0.0))})
		if not nombres.has(id) or not am.is_empty():
			continue
		res.append({"dia": dia, "iso": iso(motor, dia), "id": id, "nombre": nombres[id], "tipo": tipo})
	var desde: int = res[0]["dia"] if not res.is_empty() else 0
	var fin := hoy(motor)
	var aperturas := LineasReales.aperturas(motor)  # con la fecha en que abre cada una en esta partida (la carta «Acelerar» la adelanta)
	for l in UrbanoBase.datos().get("metro", []) if hay_red_real(motor) else []:
		if not bool(l.get("futuro", false)):
			continue
		var abre := String(aperturas.get(String(l["id"]), l["apertura_fecha"]))
		var d := (int(Time.get_unix_time_from_datetime_string(abre + "T00:00:00")) - inicio(motor)) / 86400
		if d >= mini(desde, 0) and d <= fin:
			res.append({"dia": d, "iso": abre, "id": String(l["id"]), "nombre": String(l["id"]), "tipo": "real"})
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
		c["estado"] = "operativa" if t in ["abierta", "ampliada"] else "en_construccion"
		if dia < hoy(motor):
			c.erase("ampliaciones")
		for k in range(marcas.size() - 1, -1, -1):  # las ampliaciones que ese día aún no abrían
			var h := marcas[k]
			if int(h["dia"]) > dia and h["tipo"] == "ampliada" and h["id"] == ln["id"]:
				_recortar(c, int(h["suma"]), String(h["desde"]) == "ini")
				if c.has("km"):  # las del Comité no lo traen: se miden de estación a estación
					c["km"] = float(c["km"]) - float(h["km"])
		c["primer_tramo"] = float(motor.catalogo_leyes["obras"]["tramos"]["umbral"]) if t == "tramo" else 0.0  # parte de la línea que ya funciona
		res.append(c)
	return res


static func _recortar(ln: Dictionary, suma: int, al_inicio: bool) -> void:
	## Le quita a esa copia las estaciones de una ampliación y el pedazo de recorrido que llega hasta ellas.
	var n := (ln["estaciones"] as Array).size()
	for k in ["estaciones", "nombres_estaciones"]:
		ln[k] = (ln[k] as Array).slice(suma) if al_inicio else (ln[k] as Array).slice(0, n - suma)
	var cabo: Array = ln["estaciones"][0 if al_inicio else -1]
	var t: Array = ln["trazado"]
	var corte := 0
	for i in range(t.size()):
		if NombresEstacion.metros(t[i], cabo) < NombresEstacion.metros(t[corte], cabo):
			corte = i
	ln["trazado"] = t.slice(corte) if al_inicio else t.slice(0, corte + 1)


static func km(ln: Dictionary, hasta: int = -1) -> float:
	## Kilómetros de la línea (o hasta su estación número `hasta`), de estación a estación. No se mide el trazado guardado: en algunas
	## propuestas entra y sale de una estación por la misma calle y lo contaba dos veces.
	var t: Array = ln["estaciones"]
	if ln.has("km") and (hasta < 0 or hasta >= t.size() - 1):  # una trazada a mano ya midió su recorrido por las calles
		return float(ln["km"])
	var m := 0.0
	for i in range(1, t.size() if hasta < 0 else mini(t.size(), hasta + 1)):
		var d := Vector2(float(t[i][0]) - float(t[i - 1][0]), float(t[i][1]) - float(t[i - 1][1]))
		m += (d * Vector2(UrbanoEsquema.M_ANCHO, UrbanoEsquema.M_ALTO)).length()
	return m / 1000.0


static func abierto(ln: Dictionary) -> Dictionary:
	## Lo que ya funciona de esa línea (una copia de lineas()): {estaciones, km}. Con el primer tramo, hasta la estación donde termina.
	var n := (ln["estaciones"] as Array).size()
	if String(ln["estado"]) == "operativa":
		return {"estaciones": n, "km": km(ln)}
	var hasta := ultima_abierta(float(ln.get("primer_tramo", 0.0)), n)
	return {"estaciones": 0, "km": 0.0} if hasta < 1 else {"estaciones": hasta + 1, "km": km(ln, hasta)}


static func ultima_abierta(parte: float, n: int) -> int:
	## Índice de la estación donde termina el primer tramo (al menos la segunda, nunca la última); 0 si no hay.
	return 0 if parte <= 0.0 or n < 3 else clampi(roundi(parte * float(n - 1)), 1, n - 2)


static func distintas(ls: Array) -> int:
	## Estaciones que ya funcionan, sin contar dos veces la que comparten dos líneas tuyas.
	var vistas: Array = []
	for ln in ls:
		for i in range(int(abierto(ln)["estaciones"])):
			var x := [String(ln["nombres_estaciones"][i]), ln["estaciones"][i]]
			if not vistas.any(func(v: Array) -> bool: return v[0] == x[0] and NombresEstacion.metros(v[1], x[1]) < NombresEstacion.COMBINA_M * 2.0):
				vistas.append(x)
	return vistas.size()


static func fechas(id: String, marcas: Array[Dictionary], dia: int) -> String:
	## Cómo iba esa línea ese día, en pocas palabras: «completa desde el 23 dic 2026».
	var ultimo := {}
	for h in marcas:
		if String(h["id"]) == id and String(h["tipo"]) != "real" and int(h["dia"]) <= dia:
			ultimo = h
	if ultimo.is_empty():
		return ""
	return Idioma.t(String({"aprobada": "en obras desde %s", "tramo": "primer tramo abierto desde %s", "abierta": "completa desde %s", "ampliada": "ampliada desde %s"}[ultimo["tipo"]])) % Hitos.fecha_corta(String(ultimo["iso"]))


static func sale_de_santiago(ln: Dictionary) -> bool:
	## ¿Sigue más allá del plano?
	return RecorridoTrazado.SIGUE_FUERA.has(String(ln["prop"]))


static func nombre(ln: Dictionary) -> String:
	## El nombre que le puso el jugador, tal cual, o el de la propuesta en el idioma actual.
	return String(ln["nombre"]) if bool(ln.get("nombre_propio", false)) else Idioma.t(String(ln["nombre"]))


static func estacion(n: String) -> String:
	## «Estación 3» (sin nombre propio) en el idioma actual; los nombres del jugador, tal cual.
	var k := n.trim_prefix("Estación ")  # i18n: no (prefijo que se reconoce)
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
		"ampliada":
			return Idioma.t("%s: abre su ampliación, con %s más") % [n, Tema.cuantos(int(h["suma"]), "estación", "estaciones")]
	return Idioma.t("Abre la Línea %s") % UrbanoBase.nombre_corto(String(h["id"]))
