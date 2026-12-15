class_name Encuestadoras
extends RefCounted
## Encuestadoras del gobierno (leyes.json › prensa › encuestadoras): cada una publica con su cadencia (semanal, quincenal o mensual) la
## aprobación del gobierno y la aprobación por tema (seguridad, economía, costo de la vida, salud, educación), con su efecto de casa (sesgo
## fijo de su método) y un error de muestreo determinista: bits del hash de (semilla, semana, encuestadora), sin el azar de la partida. Solo lee
## el estado: publicar nunca cambia la aprobación verdadera. La aprobación por tema verdadera sale de la aprobación general, el sesgo del tema,
## los indicadores que lo miden (desvío desde su valor inicial, con tope) y las cartas de su categoría jugadas en las últimas semanas.
## Estado: estado.extra["encuestas_prensa"] = [{enc, semana, turno, aprob, real, temas: {id: x}}] (lo más reciente al final, con tope).

var _ref: WeakRef
var nat: Object = null  ## NucleoPrensa (C++) si MotorPrensa eligió la ruta nativa (sim/nativo.gd); null = GDScript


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


func ruido(sem: int, enc_id: String, k: int) -> float:
	## Error de muestreo entre -1 y 1 de la medición `k` (0 = aprobación, 1.. = temas en su orden) de una encuestadora en una semana.
	return _ruidos(_base(sem, enc_id), k + 1)[k]


func _base(sem: int, enc_id: String) -> int:
	var sd := (_ref.get_ref() as MotorTurno).estado.semilla  # = fnv32("semilla:sem:enc:encuesta"), con el prefijo de la semilla ya convertido
	if sd != _pre_sd or not _pre_ok:
		_pre_sd = sd
		_pre_ok = true
		_pre_h = Huella.fnv32("%d:" % sd)
	return Huella.fnv32_mas(_pre_h, "%d:%s:encuesta" % [sem, enc_id])


var _pre_sd := 0
var _pre_ok := false
var _pre_h := 0


static func _ruidos(base: int, n: int) -> PackedFloat64Array:
	## n errores entre -1 y 1 sacados de los bits del hash (cada 32 bits dan tres de 10 bits; el siguiente bloque sigue el FNV con «+»).
	var res := PackedFloat64Array()
	var h := base
	while res.size() < n:
		for j in range(3):
			if res.size() < n:
				res.append(float((h >> (j * 10)) & 1023) / 1023.0 * 2.0 - 1.0)
		h = Huella.fnv32_mas(h, "+")
	return res


var _temas: Array = []  # temas ya compilados: [[id, sesgo, categoría, [[indicador, peso, valor inicial], …]], …] (caché; no es estado)


func reales() -> Dictionary:
	## Aprobación verdadera de cada tema {id: x}: aprobación general + sesgo del tema + desvío de sus indicadores desde su valor inicial (con
	## tope) + cartas de su categoría jugadas en las últimas semanas (con tope).
	var _m: MotorTurno = _ref.get_ref()
	var c := _cfg()
	if _temas.is_empty():
		var ini := {}
		for ind in _m.catalogo_leyes["economia"]["indicadores"]:
			ini[String(ind["id"])] = float(ind["inicial"])
		for t in c["temas"]:
			var inds: Array = []
			for x in t["indicadores"]:
				if ini.has(String(x["ind"])):
					inds.append([String(x["ind"]), float(x["peso"]), float(ini[String(x["ind"])])])
			_temas.append([String(t["id"]), float(t["sesgo"]), String(t["categoria"]), inds])
	var cats := {}
	for cs in _m.estado.extra.get("prensa", _NADA).get("cats", []):
		for k in cs:
			cats[k] = int(cats.get(k, 0)) + int(cs[k])
	var tope := float(c["temas_tope"])
	var tope_c := float(c["temas_tope_cartas"])
	var bono := float(c["temas_bono_carta"])
	var apr := _m.estado.ind("aprobacion")
	var vals := _m.economia.valores()  # = economia.valor(id) de cada indicador, leídos del mismo diccionario
	var res := {}
	for t in _temas:
		var desvio := 0.0
		for x in t[3]:
			desvio += float(x[1]) * (float(vals.get(x[0], 0.0)) - float(x[2]))
		res[t[0]] = clampf(apr + float(t[1]) + clampf(desvio, -tope, tope) + minf(tope_c, bono * float(cats.get(t[2], 0))), 0.0, 100.0)
	return res


const _NADA := {}


func medir(enc: Dictionary, real: float, r: float) -> float:
	## Lo que publica la encuestadora sobre un valor verdadero con un error `r` (-1 a 1): efecto de casa + r × su ruido, entre 0 y 100, con un decimal.
	return snappedf(clampf(real + float(enc["efecto_casa"]) + r * float(enc["ruido"]), 0.0, 100.0), 0.1)


func publicar(sem: int) -> void:
	## Publica las encuestas que tocan esta semana (las llama MotorPrensa al final de su amanecer). La aprobación verdadera por tema se
	## calcula una vez por semana; los errores salen de un hash por encuestadora y semana.
	var _m: MotorTurno = _ref.get_ref()
	var e := _m.estado
	if nat != null:  # = lo de abajo, en C++
		nat.publicar(e.extra, e.extra.get("prensa", _NADA), _m.economia.valores(), e.ind("aprobacion"), sem, e.turno_actual, e.semilla)
		return
	var c := _cfg()
	var rt := {}  # aprobación verdadera por tema: se calcula solo si alguna encuestadora publica
	for enc in c["encuestadoras"]:
		if not toca(enc, sem):
			continue
		if rt.is_empty():
			rt = reales()
		if not e.extra.has("encuestas_prensa"):
			e.extra["encuestas_prensa"] = []
		var rs := _ruidos(_base(sem, String(enc["id"])), rt.size() + 1)
		var temas := {}
		var k := 1
		var casa := float(enc["efecto_casa"])  # = medir(enc, x, r), en línea: efecto de casa + r × ruido, entre 0 y 100, con un decimal
		var rui := float(enc["ruido"])
		for id in rt:
			temas[id] = snappedf(clampf(float(rt[id]) + casa + rs[k] * rui, 0.0, 100.0), 0.1)
			k += 1
		var real := e.ind("aprobacion")
		e.extra["encuestas_prensa"].append({"enc": String(enc["id"]), "semana": sem, "turno": e.turno_actual, "aprob": snappedf(clampf(real + casa + rs[0] * rui, 0.0, 100.0), 0.1), "real": snappedf(real, 0.1), "temas": temas})
	var lista: Array = e.extra.get("encuestas_prensa", [])
	while lista.size() > int(c["historial_encuestas"]):
		lista.pop_front()
