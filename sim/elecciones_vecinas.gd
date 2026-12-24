class_name EleccionesVecinas
extends RefCounted
## Elecciones de los países vecinos (§EE; dueño, 8-dic-2026: «4 a»). Argentina, Perú y Bolivia votan en sus fechas reales
## (leyes.json › elecciones_vecinas, fuentes en data/fuentes.json); el resultado es FICTICIO y rotulado: un gobierno «afín» o
## «distante» sorteado con la semilla de la partida y el id de la elección. Sin estado propio: lo ocurrido se deriva de la fecha
## de la semana, así que el guardado no cambia. Desde esa semana la relación con el país se mueve y la noticia entra al noticiero.

var _ref: WeakRef  # referencia débil: evita el ciclo RefCounted motor <-> módulo
var _dias: Dictionary = {}  # id -> días desde el inicio del mandato (el calendario no cambia)
var _afin: Dictionary = {}  # "semilla:id" -> resultado ficticio ya sorteado
var m: MotorTurno:
	get:
		return _ref.get_ref() as MotorTurno


func _init(p_motor: MotorTurno) -> void:
	_ref = weakref(p_motor)


func _cfg() -> Dictionary:
	return (_ref.get_ref() as MotorTurno).catalogo_leyes["elecciones_vecinas"]


func _dia(el: Dictionary) -> int:
	## Día de la carrera (0 = inicio del primer mandato) en que se vota.
	var ya: Variant = _dias.get(el["id"])
	if ya != null:
		return ya
	var id := String(el["id"])
	if not _dias.has(id):
		var base := Time.get_unix_time_from_datetime_string(String((_ref.get_ref() as MotorTurno).catalogo_leyes["calendario"]["fecha_inicio_mandato"]) + "T00:00:00")
		_dias[id] = int((Time.get_unix_time_from_datetime_string(String(el["fecha"]) + "T00:00:00") - base) / 86400)
	return _dias[id]


func _hoy() -> int:
	## Primer día de la semana en curso, contado desde el inicio del primer mandato.
	var e := (_ref.get_ref() as MotorTurno).estado
	return (e.dia_actual - 1) + (e.dias_carrera if e.ciclo > 1 else 0)


func afin(el: Dictionary) -> bool:
	## Resultado ficticio y determinista: ¿gana un gobierno afín a Chile?
	var _m: MotorTurno = _ref.get_ref()  # una sola resolución de la referencia débil por llamada (§EX)
	var clave := "%d:%s" % [_m.estado.semilla, String(el["id"])]
	if _afin.has(clave):
		return _afin[clave]
	var c := _cfg()
	var mu: Dictionary = _m.catalogo_leyes["mundo"]
	var neutral := float(mu["relacion_neutral"])
	var ini := float(mu["relaciones_iniciales"].get(String(el["iso"]), neutral))
	var p := clampf(float(c["afin_base"]) + float(c["afin_por_relacion"]) * (ini - neutral), float(c["afin_min"]), float(c["afin_max"]))
	_afin[clave] = float(Huella.fnv32("%d:vecina:%s" % [_m.estado.semilla, String(el["id"])]) % 10000) / 10000.0 < p
	return _afin[clave]


func delta_relacion(iso: String) -> float:
	## Lo que las elecciones ya ocurridas de ese país suman a la relación con Chile (0 fuera de gobierno o sin elecciones).
	var _m: MotorTurno = _ref.get_ref()  # una sola resolución de la referencia débil por llamada (§EX)
	if _m.estado.etapa != "gobierno":
		return 0.0
	var c := _cfg()
	var hoy := _hoy()
	var d := 0.0
	for el in c["lista"]:
		if String(el["iso"]) == iso and _dia(el) < hoy:
			d += float(c["relacion_afin" if afin(el) else "relacion_distante"])
	return d


func eventos_semana() -> Array[Dictionary]:
	## Noticias de las elecciones vecinas que caen en la semana que se procesa (para la lista de MotorEventos y el noticiero).
	var _m: MotorTurno = _ref.get_ref()  # una sola resolución de la referencia débil por llamada (§EX)
	var r: Array[Dictionary] = []
	if _m.estado.etapa != "gobierno":
		return r
	var c: Dictionary = _m.catalogo_leyes["elecciones_vecinas"]
	var hoy := _hoy()
	var hasta := hoy + _m.estado.dias_por_turno
	for el in c["lista"]:
		var dv: Variant = _dias.get(el["id"])  # = _dia(el), en línea cuando ya se conoce
		var dia: int = dv if dv != null else _dia(el)
		if dia < hoy or dia >= hasta:
			continue
		var nombre := String(_m.mod.mundo.pais(String(el["iso"])).get("nombre", el["iso"]))
		var ok := afin(el)
		var tit := "%s: gana un gobierno %s a Chile" % [nombre, "afín" if ok else "distante"]
		var desc := "Tras %s, la relación con %s %s %d puntos. %s" % [String(el["cargo"]), nombre, "sube" if ok else "baja", absi(roundi(float(c["relacion_afin" if ok else "relacion_distante"]))), String(c["rotulo"])]
		r.append({"id": "vecina_" + String(el["id"]), "titulo": tit, "descripcion": desc, "hora": String(c["hora"]), "votacion": null, "efectos": [], "menor": false, "pais": String(el["iso"])})
	return r
