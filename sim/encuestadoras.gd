class_name Encuestadoras
extends RefCounted
## Encuestadoras del gobierno (leyes.json › prensa › encuestadoras): cada una publica con su cadencia (semanal, quincenal o mensual) la
## aprobación del gobierno y la aprobación por tema (seguridad, economía, costo de la vida, salud, educación), con su efecto de casa (sesgo
## fijo de su método) y un error de muestreo determinista: hash de (semilla, semana, encuestadora, tema), sin el azar de la partida. Solo lee
## el estado: publicar nunca cambia la aprobación verdadera. La aprobación por tema verdadera sale de la aprobación general, el sesgo del tema,
## los indicadores que lo miden (desvío desde su valor inicial, con tope) y las cartas de su categoría jugadas en las últimas semanas.
## Estado: estado.extra["encuestas_prensa"] = [{enc, semana, turno, aprob, real, temas: {id: x}}] (lo más reciente al final, con tope).

var _ref: WeakRef
var _inicial: Dictionary = {}  # id de indicador económico -> valor inicial (leyes.json › economia › indicadores)


func _init(p_motor: MotorTurno) -> void:
	_ref = weakref(p_motor)


func _cfg() -> Dictionary:
	return (_ref.get_ref() as MotorTurno).catalogo_leyes["prensa"]


func publicadas() -> Array:
	## Todas las encuestas guardadas, de la más antigua a la más reciente (solo lectura).
	return (_ref.get_ref() as MotorTurno).estado.extra.get("encuestas_prensa", [])


func de(enc_id: String) -> Array:
	## Encuestas de una encuestadora, de la más antigua a la más reciente.
	return publicadas().filter(func(x: Dictionary) -> bool: return String(x["enc"]) == enc_id)


func ultimas() -> Dictionary:
	## Última encuesta de cada encuestadora que ya publicó: {id: encuesta}.
	var res := {}
	for x in publicadas():
		res[String(x["enc"])] = x
	return res


func toca(enc: Dictionary, sem: int) -> bool:
	## ¿Publica esta encuestadora en la semana `sem`? (cadencia y desfase).
	return posmod(sem + int(enc["desfase"]), maxi(1, int(enc["cadencia"]))) == 0


func ruido(sem: int, enc_id: String, clave: String) -> float:
	## Error de muestreo entre -1 y 1 (se multiplica por el ruido de la encuestadora): hash de semilla, semana, encuestadora y clave.
	var s := (_ref.get_ref() as MotorTurno).estado.semilla
	return float(Huella.fnv32("%d:%d:%s:%s:encuesta" % [s, sem, enc_id, clave]) % 10001) / 10000.0 * 2.0 - 1.0


func real_tema(tema: Dictionary) -> float:
	## Aprobación verdadera de un tema: aprobación general + sesgo del tema + desvío de sus indicadores (con tope) + cartas recientes de su categoría.
	var _m: MotorTurno = _ref.get_ref()
	var c := _cfg()
	if _inicial.is_empty():
		for ind in _m.catalogo_leyes["economia"]["indicadores"]:
			_inicial[String(ind["id"])] = float(ind["inicial"])
	var desvio := 0.0
	for x in tema["indicadores"]:
		var id := String(x["ind"])
		if _m.economia.tiene(id):
			desvio += float(x["peso"]) * (_m.economia.valor(id) - float(_inicial.get(id, 0.0)))
	var tope := float(c["temas_tope"])
	desvio = clampf(desvio, -tope, tope)
	var cartas := minf(float(c["temas_tope_cartas"]), float(c["temas_bono_carta"]) * float(_m.mod.prensa.cartas_tema(String(tema["categoria"]))))
	return clampf(_m.estado.ind("aprobacion") + float(tema["sesgo"]) + desvio + cartas, 0.0, 100.0)


func medir(enc: Dictionary, sem: int, real: float, clave: String) -> float:
	## Lo que publica la encuestadora sobre un valor verdadero: efecto de casa + error de muestreo, entre 0 y 100, con un decimal.
	return snappedf(clampf(real + float(enc["efecto_casa"]) + ruido(sem, String(enc["id"]), clave) * float(enc["ruido"]), 0.0, 100.0), 0.1)


func publicar(sem: int) -> void:
	## Publica las encuestas que tocan esta semana (las llama MotorPrensa al final de su amanecer).
	var _m: MotorTurno = _ref.get_ref()
	var c := _cfg()
	var e := _m.estado
	if not e.extra.has("encuestas_prensa"):
		e.extra["encuestas_prensa"] = []
	var lista: Array = e.extra["encuestas_prensa"]
	var real := e.ind("aprobacion")
	for enc in c["encuestadoras"]:
		if not toca(enc, sem):
			continue
		var temas := {}
		for t in c["temas"]:
			temas[String(t["id"])] = medir(enc, sem, real_tema(t), String(t["id"]))
		lista.append({"enc": String(enc["id"]), "semana": sem, "turno": e.turno_actual, "aprob": medir(enc, sem, real, "aprobacion"), "real": snappedf(real, 0.1), "temas": temas})
	while lista.size() > int(c["historial_encuestas"]):
		lista.pop_front()
