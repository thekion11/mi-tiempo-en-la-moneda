class_name ProfundidadPersonajes
extends RefCounted
## Personajes con profundidad (dueño, 14-dic-2026: «los personajes, sobre todo los ministros, deben tener sentido y profundidad: sus textos y
## su personalidad deben cambiar con lo que hacen en el juego»). Cada ministro del gabinete, asesor contratado y personaje del elenco
## ampliado tiene una ficha viva (lealtad, ambición, competencia, ideología y rasgo; base en FichasPersonajes), un ánimo («neutral»,
## «contento», «molesto», «preocupado»), una relación con el jugador y una memoria corta de tus decisiones que lo tocaron. Cada amanecer de
## gobierno lee las acciones nuevas del registro (cartas de su área, delegaciones, leyes aprobadas o rechazadas, vetos, consultas,
## presupuesto, escándalos, despidos de aliados, promesas cumplidas), aplica los hechos de leyes.json › personajes_profundidad › hechos
## (multiplicados por su rasgo), deriva la lealtad hacia lo que dicta tu ideología frente a la suya y abre arcos cortos (ArcosPersonajes).
## Estado: estado.extra["personajes"][id] = {animo, relacion, memoria: [{semana, tipo, ref}], lealtad, ambicion, competencia, ideologia,
## rasgo, humor, arco, exitos[, fuera, herida]} (la clave «animo» la lee el retrato para elegir la cara) y estado.extra["personajes_arcos"]
## (cursor del registro, arco pendiente y arcos ya vividos). Sin RNG del motor: los sorteos de los arcos usan Huella.fnv32 de la semilla.

const ANIMOS := ["neutral", "contento", "molesto", "preocupado"]

var _ref: WeakRef
var arcos: ArcosPersonajes
var m: MotorTurno:
	get:
		return _ref.get_ref() as MotorTurno


func _init(p_motor: MotorTurno) -> void:
	_ref = weakref(p_motor)
	arcos = ArcosPersonajes.new(p_motor, self)


var _cfg_c: Dictionary = {}  # caché de la sección de leyes (los datos no se reemplazan durante la partida; solo se ajustan en su lugar)
var _h: Dictionary = {}  # subsecciones usadas en cada hecho (hechos, rasgos, deriva, ánimo): se leen una vez
var _r: Dictionary = {}
var _dv: Dictionary = {}
var _an: Dictionary = {}
var _en_lote := false  # dentro del amanecer: el ánimo se recalcula una vez al final, no en cada hecho
var _crisis := false  # señales de la semana para el ánimo (se fijan al empezar el amanecer o al decidir)
var _sin_caja := false


func cfg() -> Dictionary:
	## Sección leyes.json › personajes_profundidad ({} si no existe: el módulo queda apagado).
	if _cfg_c.is_empty():
		_cfg_c = (_ref.get_ref() as MotorTurno).catalogo_leyes.get("personajes_profundidad", {})
		if not _cfg_c.is_empty():
			_h = _cfg_c["hechos"]
			_r = _cfg_c["rasgos"]
			_dv = _cfg_c["deriva"]
			_an = _cfg_c["animo"]
	return _cfg_c


func activo() -> bool:
	## ¿Está encendida la profundidad de personajes (hay sección en leyes.json)?
	return not cfg().is_empty()


const _NADA := {}  # valor por omisión de las búsquedas en caliente (un diccionario literal se crearía en cada llamada)
const CLAVES := ["lealtad", "relacion", "ambicion", "competencia"]


func _todos() -> Dictionary:
	return (_ref.get_ref() as MotorTurno).estado.extra.get("personajes", _NADA)


func meta() -> Dictionary:
	## Estado común (cursor del registro, arco pendiente, arcos vividos); lo crea si falta.
	var e := (_ref.get_ref() as MotorTurno).estado
	if not e.extra.has("personajes_arcos"):
		e.extra["personajes_arcos"] = {"cursor": 0, "ult": -1000, "pend": {}, "vividos": {}, "prom": []}
	return e.extra["personajes_arcos"]


func elenco() -> Array[String]:
	## Personajes en juego ahora: ministros del gabinete, asesores contratados y elenco ampliado (en ese orden, sin repetir).
	var _m: MotorTurno = _ref.get_ref()
	var res: Array[String] = []
	res.append_array(_m.estado.gabinete)
	for a in _m.estado.asesores:
		if not res.has(a):
			res.append(a)
	for p in FichasPersonajes.ampliado():
		if not res.has(String(p["id"])):
			res.append(String(p["id"]))
	return res


func _nuevo(id: String) -> Dictionary:
	## Estado inicial de un personaje: su ficha base con la afinidad ideológica con tu partido sumada a la lealtad.
	var _m: MotorTurno = _ref.get_ref()
	var b := FichasPersonajes.base(_m, id)
	if b.is_empty():
		return {}
	var c: Dictionary = cfg()["ficha"]
	var af := FichasPersonajes.afinidad(b["perfil"], _m.estado.partido, float(_m.catalogo_leyes["gabinete"]["identidad"]["distancia_max"]))
	var leal := clampf(float(b["lealtad"]) + float(c["lealtad_por_afinidad"]) * (af - 0.5) * 2.0, 0.0, 100.0)
	return {"animo": "neutral", "relacion": leal, "memoria": [], "lealtad": leal, "ambicion": float(b["ambicion"]), "competencia": float(b["competencia"]),
		"ideologia": float(b["ideologia"]), "rasgo": String(b["rasgo"]), "humor": 0.0, "arco": "", "exitos": 0}


func estado_de(id: String, crear := false) -> Dictionary:
	## Estado vivo de un personaje. Sin `crear` no cambia nada: si aún no existe, devuelve el inicial sin guardarlo ({} si no existe el personaje).
	var st: Variant = _todos().get(id)
	if st != null:
		return st
	var n := _nuevo(id)
	if crear and not n.is_empty():
		var e := (_ref.get_ref() as MotorTurno).estado
		if not e.extra.has("personajes"):
			e.extra["personajes"] = {}
		e.extra["personajes"][id] = n
	return n


func ficha(id: String) -> Dictionary:
	## Ficha completa para la interfaz: base (nombre, cargo, grupo, tipo) más los valores vivos (lealtad, ánimo, relación, memoria, arco).
	var b := FichasPersonajes.base((_ref.get_ref() as MotorTurno), id)
	if b.is_empty():
		return {}
	var r := b.duplicate()
	r.merge(estado_de(id), true)
	return r


func animo(id: String) -> String:
	## Ánimo del personaje: «neutral», «contento», «molesto» o «preocupado».
	return String(estado_de(id).get("animo", "neutral"))


func relacion(id: String) -> float:
	## Relación con el jugador (0 a 100).
	return float(estado_de(id).get("relacion", 0.0))


func memoria(id: String) -> Array:
	## Decisiones tuyas que el personaje recuerda, de la más antigua a la más reciente: [{semana, tipo, ref}].
	return estado_de(id).get("memoria", [])


func _mult(st: Dictionary, delta: float, clave: String) -> float:
	var r: Dictionary = _r.get(st["rasgo"], _NADA)
	if clave == "humor":
		return delta * float(r.get("humor", 1.0))
	return delta * float(r.get("pos" if delta >= 0.0 else "neg", 1.0))


func hecho(id: String, tipo: String, ref: String = "", recordar := true, veces: float = 1.0) -> void:
	## Aplica un hecho de leyes.json › personajes_profundidad › hechos al personaje (con los multiplicadores de su rasgo; `veces` lo
	## repite: varias cartas de su área en la misma semana), lo anota en su memoria y recalcula su ánimo. Lo usan el amanecer (acciones del
	## registro) y los arcos (decisiones del jugador).
	if cfg().is_empty():
		return
	var h: Dictionary = _h.get(tipo, _NADA)
	var st := estado_de(id, true)
	if h.is_empty() or st.is_empty():
		return
	_tocados[id] = true
	var r: Dictionary = _r.get(st["rasgo"], _NADA)
	var pos := float(r.get("pos", 1.0))
	var neg := float(r.get("neg", 1.0))
	for k in CLAVES:
		var v: Variant = h.get(k)
		if v != null:
			var dl := float(v) * veces
			st[k] = clampf(float(st[k]) + dl * (pos if dl >= 0.0 else neg), 0.0, 100.0)
	var hv: Variant = h.get("humor")
	if hv != null:
		var hmax := float(_dv["humor_max"])
		st["humor"] = clampf(float(st["humor"]) + float(hv) * veces * float(r.get("humor", 1.0)), -hmax, hmax)
	if h.has("exito"):
		st["exitos"] = int(st["exitos"]) + int(h["exito"])
	if recordar:
		recordar_en(st, tipo, ref)
	if not _en_lote:
		_senales((_ref.get_ref() as MotorTurno))
		st["animo"] = animo_de(st, id)


func recordar_en(st: Dictionary, tipo: String, ref: String) -> void:
	## Anota en la memoria (hasta memoria › max entradas; olvida lo más viejo y lo de hace más de olvido_semanas).
	var mc: Dictionary = _cfg_c["memoria"]
	var sem := _sem if _en_lote else (_ref.get_ref() as MotorTurno).eventos.semana_abs()
	var mem: Array = st["memoria"]
	var menores: Array = mc["menores"]
	if menores.has(tipo) and not mem.is_empty() and String(mem[mem.size() - 1]["tipo"]) == tipo:
		mem.pop_back()  # lo cotidiano (una carta más de su área) reemplaza al recuerdo igual de la semana anterior: no desplaza lo importante
	while not mem.is_empty() and sem - int(mem[0]["semana"]) > int(mc["olvido_semanas"]):
		mem.pop_front()
	if mem.size() >= int(mc["max"]):
		var k := 0  # se olvida primero lo cotidiano más viejo; si todo es importante, lo más viejo
		while k < mem.size() and not menores.has(String(mem[k]["tipo"])):
			k += 1
		mem.remove_at(k if k < mem.size() else 0)
	mem.append({"semana": sem, "tipo": tipo, "ref": ref})


func _senales(_m: MotorTurno) -> void:
	_crisis = _m.estado.semanas_en_crisis > 0
	_sin_caja = _m.estado.ind("fiscal") < float(_m.catalogo_leyes["dinamica"]["fiscal_critico"])


func animo_de(st: Dictionary, id: String) -> String:
	## Ánimo con las señales de la semana ya fijadas (_senales): molesto, preocupado, contento o neutral, en ese orden.
	var a := _an
	var hum := float(st["humor"])
	var rel := float(st["relacion"])
	var arco := String(st["arco"])
	if hum <= float(a["molesto_humor"]) or rel <= float(a["molesto_relacion"]) or arco == "traicion":
		return "molesto"
	if _crisis or arco == "escandalo" or arco == "renuncia" or (_sin_caja and String(FichasPersonajes.base((_ref.get_ref() as MotorTurno), id).get("categoria", "")) == "hacienda"):
		return "preocupado"
	if hum >= float(a["contento_humor"]) or rel >= float(a["contento_relacion"]):
		return "contento"
	return "neutral"


# ---------------------------------------------------------------- amanecer
func amanecer() -> void:
	## Cada `pase_semanas` semanas (por costo: la deriva es lenta) primero deriva lealtad, relación, ambición, competencia y humor de
	## todo el elenco; cada semana lee después las acciones nuevas del registro (así un hecho reciente pesa entero en el ánimo) y fija el
	## ánimo de quienes tocó; al final vence el arco abierto si pasó su plazo y, en las semanas de pase, busca uno nuevo.
	var _m: MotorTurno = _ref.get_ref()
	if not activo() or _m.estado.etapa != "gobierno":
		return
	_senales(_m)
	var n := int(_cfg_c["pase_semanas"])
	var pase := _m.estado.turno_actual % n == 0
	if pase:
		_semana(_m, n)
	else:
		_si_cambian_senales(_m)
	_en_lote = true
	_sem = _m.eventos.semana_abs()
	_tocados = {}
	HechosPersonajes.leer(self, _m)
	_en_lote = false
	var todos := _todos()
	for id in _tocados:
		if todos.has(id):
			todos[id]["animo"] = animo_de(todos[id], String(id))
	arcos.amanecer(pase)


func _si_cambian_senales(_m: MotorTurno) -> void:
	## Si empezó o terminó una crisis (o la caja cruzó la zona crítica) desde el último cálculo, el ánimo de todos cambia ya, sin esperar
	## al pase (las señales guardadas van en el estado, así el resultado no depende de cuándo se cargó la partida).
	var mt := meta()
	var senal := [_crisis, _sin_caja]
	if mt.get("senal", []) == senal:
		return
	mt["senal"] = senal
	var todos := _todos()
	for id in elenco():
		if todos.has(id):
			todos[id]["animo"] = animo_de(todos[id], id)


var _tocados: Dictionary = {}  # personajes con algún hecho en la lectura del registro en curso
var _sem: int = 0  # semana de la lectura en curso (para la memoria)


func salida(id: String, despedido: bool) -> void:
	## Un personaje deja su cargo. Si lo despediste tú, sus aliados en el gabinete lo recuerdan.
	var _m: MotorTurno = _ref.get_ref()
	if not _todos().has(id):
		return
	var st: Dictionary = _todos()[id]
	st["fuera"] = true
	st["arco"] = ""
	if not despedido:
		return
	var b := FichasPersonajes.base(_m, id)
	var dist := float(cfg()["aliado_distancia"])
	for otro in _m.estado.gabinete:
		var bo := FichasPersonajes.base(_m, otro)
		if otro != id and not bo.is_empty() and FichasPersonajes.aliados(b, bo, dist):
			hecho(otro, "aliado_despedido", String(b["nombre"]))


var _obj_firma: int = 0  # firma de tu ideología con que se calcularon _obj (lealtad objetivo de cada personaje): cambia muy poco
var _obj: Dictionary = {}


func _revisar_ideologia(_m: MotorTurno) -> void:
	var firma := hash([_m.estado.partido.get("eje_eco", 0.0), _m.estado.partido.get("eje_inst", 0.0)])
	if firma != _obj_firma:
		_obj_firma = firma
		_obj = {}


func _objetivo(_m: MotorTurno, id: String, b: Dictionary) -> float:
	## Lealtad hacia la que tiende el personaje: su base más su afinidad con tu ideología (memoria por personaje mientras no cambie tu
	## ideología; _revisar_ideologia la vacía si cambió).
	var o: Variant = _obj.get(id)
	if o == null:
		var dmax := float(_m.catalogo_leyes["gabinete"]["identidad"]["distancia_max"])
		o = clampf(float(b["lealtad"]) + float(cfg()["ficha"]["lealtad_por_afinidad"]) * (FichasPersonajes.afinidad(b["perfil"], _m.estado.partido, dmax) - 0.5) * 2.0, 0.0, 100.0)
		_obj[id] = o
	return float(o)


static func _paso(k: float, n: int) -> float:
	## Fracción que avanza en `n` semanas una deriva semanal de fracción `k`.
	return 1.0 - pow(1.0 - k, n)


func _semana(_m: MotorTurno, n: int) -> void:
	## Pase de `n` semanas sobre todo el elenco (derivas semanales compuestas en n semanas).
	meta()["senal"] = [_crisis, _sin_caja]
	var dv := _dv
	var k_leal := _paso(float(dv["lealtad_hacia_objetivo"]), n)
	var k_rel := _paso(float(dv["relacion_hacia_lealtad"]), n)
	var k_amb := _paso(float(dv["ambicion_hacia_base"]), n)
	var k_comp := _paso(float(dv["competencia_hacia_base"]), n)
	var decae := pow(float(dv["humor_decae"]), n)
	var h_crisis := float(dv["humor_crisis"]) * n if _crisis else 0.0
	var h_caja := float(dv["humor_sin_caja"]) * n if _sin_caja else 0.0
	var hmax := float(dv["humor_max"])
	_revisar_ideologia(_m)
	var todos: Dictionary = _todos()
	for id in elenco():
		var st: Dictionary = todos[id] if todos.has(id) else estado_de(id, true)
		if st.is_empty():
			continue
		if st.has("fuera"):
			st.erase("fuera")
		var b := FichasPersonajes.base(_m, id)
		var leal := float(st["lealtad"])
		leal += (_objetivo(_m, id, b) - leal) * k_leal
		st["lealtad"] = leal
		st["relacion"] = clampf(float(st["relacion"]) + (leal - float(st["relacion"])) * k_rel, 0.0, 100.0)
		st["ambicion"] = float(st["ambicion"]) + (float(b["ambicion"]) - float(st["ambicion"])) * k_amb
		st["competencia"] = float(st["competencia"]) + (float(b["competencia"]) - float(st["competencia"])) * k_comp
		var hum := float(st["humor"]) * decae
		if h_crisis != 0.0:
			hum += _mult(st, h_crisis, "humor")
		if h_caja != 0.0 and String(b["categoria"]) == "hacienda":
			hum += _mult(st, h_caja, "humor")
		st["humor"] = clampf(hum, -hmax, hmax)
		st["animo"] = animo_de(st, id)


# ---------------------------------------------------------------- eventos y decisiones (ArcosPersonajes)
func eventos_semana() -> Array[Dictionary]:
	## Avisos con decisión de los arcos abiertos esta semana (los entrega una vez, para la lista de MotorEventos).
	return arcos.eventos_semana()


func decidir(evento_id: String, idx: int) -> Dictionary:
	## Respuesta del jugador a un arco (la llama MotorEventos.decidir con los ids «pjp_»). Mismo formato de resultado.
	return arcos.decidir(evento_id, idx)


func reproducir(ent: Dictionary) -> void:
	## Replay de una entrada «ext» del módulo «personajes».
	arcos.reproducir(ent)


func destacados(n: int) -> Array[String]:
	## Hasta `n` ministros del gabinete con algo que decir (ánimo no neutral o un recuerdo reciente), los más recientes primero.
	var _m: MotorTurno = _ref.get_ref()
	var sem := _m.eventos.semana_abs()
	var cand: Array = []
	for id in _m.estado.gabinete:
		var st := estado_de(id)
		var mem: Array = st.get("memoria", [])
		var ult := int(mem[mem.size() - 1]["semana"]) if not mem.is_empty() else -1000
		if String(st.get("animo", "neutral")) != "neutral" or sem - ult <= int(cfg().get("memoria", {}).get("recuerdo_semanas", 0)):
			cand.append([ult, id])
	cand.sort_custom(func(x: Array, y: Array) -> bool: return int(x[0]) > int(y[0]) or (int(x[0]) == int(y[0]) and String(x[1]) < String(y[1])))
	var res: Array[String] = []
	for x in cand.slice(0, n):
		res.append(String(x[1]))
	return res
