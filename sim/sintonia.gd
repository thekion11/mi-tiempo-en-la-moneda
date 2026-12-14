class_name Sintonia
extends RefCounted
## Aprobación ligada al partido, al sector político y al personaje (P07-07; dueño 7-dic-2026: «la aprobación también debe estar
## ligada a la opinión del partido, sector político y al jugador»). Cada semana de gobierno suma a la aprobación nacional:
##   peso_partido × ánimo de tu partido + peso_sector × ánimo de los aliados afines + peso_personaje × imagen del personaje,
## donde cada ánimo va de -1 (satisfacción 0) a 1 (satisfacción 100), acotado a ±efecto_max. Sin partido propio en la coalición,
## el ánimo del partido sale de la cohesión. El personaje (V3-15) aún no existe: su peso es 0. Cifras en leyes.json › aprobacion_sintonia.
## Solo se calcula sobre el estado (no guarda nada) y no usa el RNG.

var _ref: WeakRef
var m: MotorTurno:
	get:
		return _ref.get_ref() as MotorTurno


func _init(p_motor: MotorTurno) -> void:
	_ref = weakref(p_motor)


var _cfg_c: Dictionary = {}  # caché de la sección de leyes (los datos no se reemplazan durante la partida; solo se ajustan en su lugar)


func _cfg() -> Dictionary:
	if _cfg_c.is_empty():
		_cfg_c = (_ref.get_ref() as MotorTurno).catalogo_leyes.get("aprobacion_sintonia", {})
	return _cfg_c


func animo_partido() -> float:
	## -1..1: satisfacción de tu propio partido (o la cohesión si no está en la coalición).
	var _m: MotorTurno = _ref.get_ref()  # una sola resolución de la referencia débil por llamada (§EX)
	for c in _m.estado.coalicion.values():
		if bool(c.get("propio", false)):
			return (float(c["satisfaccion"]) - 50.0) / 50.0
	return (float(_m.estado.indicadores.get("cohesion", 0.0)) - 50.0) / 50.0


func animo_sector() -> float:
	## -1..1: satisfacción media de los aliados, pesada por su afinidad ideológica contigo (0 sin aliados).
	var _m: MotorTurno = _ref.get_ref()  # una sola resolución de la referencia débil por llamada (§EX)
	var s := 0.0
	var w := 0.0
	for id in _m.estado.coalicion:
		var c: Dictionary = _m.estado.coalicion[id]
		if bool(c.get("propio", false)) or not _m.coalicion.partidos.has(id):
			continue
		var a := _m.coalicion.afinidad(String(id))
		s += a * (float(c["satisfaccion"]) - 50.0) / 50.0
		w += a
	return s / w if w > 0.0 else 0.0


func efecto() -> float:
	## Puntos de aprobación nacional que suma (o resta) la sintonía esta semana.
	var c := _cfg()
	if c.is_empty():
		return 0.0
	var e := float(c["peso_partido"]) * animo_partido() + float(c["peso_sector"]) * animo_sector()
	return clampf(e, -float(c["efecto_max"]), float(c["efecto_max"]))


func amanecer() -> void:
	## Paso 1 (gobierno): aplica la sintonía y la anota en los motivos de la semana.
	var _m: MotorTurno = _ref.get_ref()  # una sola resolución de la referencia débil por llamada (§EX)
	if _m.estado.etapa != "gobierno" or _cfg().is_empty():
		return
	var e := efecto()
	if e != 0.0:
		_m.fx.sumar_ind("aprobacion", e, String(_cfg()["texto_motivo"]))
