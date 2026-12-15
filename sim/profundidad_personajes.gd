class_name ProfundidadPersonajes
extends RefCounted
## Personajes con profundidad (dueño, 14-dic-2026: «los personajes, sobre todo los ministros, deben tener sentido y profundidad: sus textos y
## su personalidad deben cambiar con lo que hacen en el juego»). Cada ministro del gabinete, asesor contratado y personaje del elenco
## ampliado tiene una ficha viva (lealtad, ambición, competencia, ideología y rasgo; base en FichasPersonajes), un ánimo («neutral»,
## «contento», «molesto», «preocupado»), una relación con el jugador y una memoria corta de tus decisiones que lo tocaron. Cada amanecer de
## gobierno lee (cada lectura_semanas) las acciones nuevas del registro (cartas de su área, delegaciones, leyes aprobadas o rechazadas, vetos,
## consultas, presupuesto, escándalos, despidos de aliados, promesas cumplidas) y aplica los hechos de leyes.json › personajes_profundidad ›
## hechos (multiplicados por su rasgo; los cotidianos, juntos en el pase); cada pase_semanas deriva la lealtad hacia lo que dicta tu
## ideología frente a la suya (DerivaPersonajes) y busca arcos cortos (ArcosPersonajes).
## Estado: estado.extra["personajes"][id] = {animo, relacion, memoria: [{semana, tipo, ref}], lealtad, ambicion, competencia, ideologia,
## rasgo, humor, arco, exitos[, fuera, herida]} (la clave «animo» la lee el retrato para elegir la cara) y estado.extra["personajes_arcos"]
## (cursor del registro, arco pendiente, arcos ya vividos y hechos cotidianos por aplicar). Sin RNG del motor: los sorteos de los arcos usan Huella.fnv32 de la semilla.

const ANIMOS := ["neutral", "contento", "molesto", "preocupado"]

var _ref: WeakRef
var arcos: ArcosPersonajes
var deriva: DerivaPersonajes
var m: MotorTurno:
	get:
		return _ref.get_ref() as MotorTurno


func _init(p_motor: MotorTurno) -> void:
	_ref = weakref(p_motor)
	arcos = ArcosPersonajes.new(p_motor, self)
	deriva = DerivaPersonajes.new(p_motor, self)


var _cfg_c: Dictionary = {}  # caché de la sección de leyes (los datos no se reemplazan durante la partida; solo se ajustan en su lugar)
var _h: Dictionary = {}  # subsecciones usadas en cada hecho (hechos, rasgos, deriva, ánimo): se leen una vez
var _r: Dictionary = {}
var _dv: Dictionary = {}
var _an: Dictionary = {}
var _en_lote := false  # dentro del amanecer: el ánimo se recalcula una vez al final, no en cada hecho
var _crisis := false  # señales de la semana para el ánimo (se fijan al empezar el amanecer o al decidir)
var _sin_caja := false
# Umbrales leídos una vez con la sección (por costo: cada operación cuenta en el turno).
var _an_mh := 0.0  # ánimo › molesto_humor, molesto_relacion, contento_humor, contento_relacion
var _an_mr := 0.0
var _an_ch := 0.0
var _an_cr := 0.0
var _hmax := 0.0  # deriva › humor_max
var _mem_max := 0  # memoria › max y olvido_semanas
var _mem_olvido := 0
var _fiscal_critico := 0.0
var _hacienda: Dictionary = {}  # id -> true si su ficha base es del área de hacienda (la caja en rojo lo preocupa)
var _nativa := PersonajesNativo.new()  # ruta nativa del amanecer (C++, docs/NATIVO.md); si no hay binario, todo sigue por GDScript


func cfg() -> Dictionary:
	## Sección leyes.json › personajes_profundidad ({} si no existe: el módulo queda apagado).
	if _cfg_c.is_empty():
		_cfg_c = (_ref.get_ref() as MotorTurno).catalogo_leyes.get("personajes_profundidad", {})
		if not _cfg_c.is_empty():
			_h = _cfg_c["hechos"]
			_r = _cfg_c["rasgos"]
			_dv = _cfg_c["deriva"]
			_an = _cfg_c["animo"]
			_an_mh = float(_an["molesto_humor"])
			_an_mr = float(_an["molesto_relacion"])
			_an_ch = float(_an["contento_humor"])
			_an_cr = float(_an["contento_relacion"])
			_hmax = float(_dv["humor_max"])
			var mc: Dictionary = _cfg_c["memoria"]
			_mem_max = int(mc["max"])
			_mem_olvido = int(mc["olvido_semanas"])
			for t in mc["menores"]:
				_menores[t] = true
			_fiscal_critico = float((_ref.get_ref() as MotorTurno).catalogo_leyes["dinamica"]["fiscal_critico"])
	return _cfg_c


func activo() -> bool:
	## ¿Está encendida la profundidad de personajes (hay sección en leyes.json)?
	return not cfg().is_empty()


const _NADA := {}  # valor por omisión de las búsquedas en caliente (un diccionario literal se crearía en cada llamada)
const CLAVES := ["lealtad", "relacion", "ambicion", "competencia"]
const _VACIO: Array = []


func _todos() -> Dictionary:
	return (_ref.get_ref() as MotorTurno).estado.extra.get("personajes", _NADA)


func meta() -> Dictionary:
	## Estado común (cursor del registro, arco pendiente, arcos vividos); lo crea si falta.
	var e := (_ref.get_ref() as MotorTurno).estado
	if not e.extra.has("personajes_arcos"):
		e.extra["personajes_arcos"] = {"cursor": 0, "ult": -1000, "pend": {}, "vividos": {}, "prom": {}, "acum": {}}
	return e.extra["personajes_arcos"]


var _elenco: Array[String] = []
var _elenco_firma: int = -1


func elenco() -> Array[String]:
	## Personajes en juego ahora: ministros del gabinete, asesores contratados y elenco ampliado (en ese orden, sin repetir). Se rearma
	## solo si cambió el gabinete o los asesores (no modificar la lista devuelta).
	var _m: MotorTurno = _ref.get_ref()
	var firma := hash([_m.estado.gabinete, _m.estado.asesores])
	if firma == _elenco_firma:
		return _elenco
	_elenco_firma = firma
	var res: Array[String] = []
	var ya := {}
	for lista in [_m.estado.gabinete, _m.estado.asesores, FichasPersonajes.ampliado()]:
		for x in lista:
			var id := String(x["id"]) if x is Dictionary else String(x)
			if not ya.has(id):
				ya[id] = true
				res.append(id)
	_elenco = res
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


func hecho(id: String, tipo: String, ref: String = "", recordar := true, veces: float = 1.0) -> void:
	## Aplica un hecho de leyes.json › personajes_profundidad › hechos al personaje (con los multiplicadores de su rasgo; `veces` lo
	## repite: varias cartas de su área en la misma semana), lo anota en su memoria y recalcula su ánimo. Lo usan los arcos (decisiones del
	## jugador) y la salida de un ministro; la lectura del registro usa hechos(), que junta los de cada personaje.
	hechos(id, [[tipo, veces, ref]], recordar)


var _vec: Dictionary = {}  # rasgo -> {tipo de hecho -> [lealtad, relación, ambición, competencia, humor, éxito] ya con los multiplicadores}


func _vector(rasgo: Variant, tipo: Variant) -> PackedFloat64Array:
	## Efecto de un hecho sobre un personaje de ese rasgo (se arma una vez por par: cada operación cuenta en el turno).
	var por: Variant = _vec.get(rasgo)
	if por == null:
		por = {}
		_vec[rasgo] = por
	var v: Variant = por.get(tipo)
	if v == null:
		var h: Dictionary = _h.get(tipo, _NADA)
		var r: Dictionary = _r.get(rasgo, _NADA)
		v = PackedFloat64Array()
		if not h.is_empty():
			for k in CLAVES:
				var dl := float(h.get(k, 0.0))
				v.append(dl * float(r.get("pos" if dl >= 0.0 else "neg", 1.0)))
			v.append(float(h.get("humor", 0.0)) * float(r.get("humor", 1.0)))
			v.append(float(h.get("exito", 0.0)))
		por[tipo] = v
	return v


func hechos(id: String, lista: Array, recordar := true) -> void:
	## Varios hechos del mismo personaje de una vez ([[tipo, veces, referencia], …]): suma sus efectos (con su rasgo), anota cada uno en su
	## memoria y, fuera de la lectura del amanecer, recalcula su ánimo.
	if cfg().is_empty():
		return
	var stv: Variant = _todos().get(id)
	var st: Dictionary = stv if stv != null else estado_de(id, true)
	if st.is_empty() or not aplicar(st, lista, recordar):
		return
	_tocados[id] = true
	if not _en_lote:
		_senales((_ref.get_ref() as MotorTurno))
		st["animo"] = animo_de(st, id)


func aplicar(st: Dictionary, lista: Array, recordar: bool) -> bool:
	## Suma a un estado los hechos de la lista y los anota en su memoria (sin recalcular el ánimo); false si ninguno tenía efecto.
	var rasgo: Variant = st["rasgo"]
	var le := 0.0
	var re := 0.0
	var am := 0.0
	var co := 0.0
	var hu := 0.0
	var ex := 0.0
	var algo := false
	var por: Variant = _vec.get(rasgo)
	for x in lista:
		var vv: Variant = por.get(x[0]) if por != null else null
		var v: PackedFloat64Array = vv if vv != null else _vector(rasgo, x[0])
		if v.is_empty():
			continue
		algo = true
		var n := float(x[1])
		le += v[0] * n
		re += v[1] * n
		am += v[2] * n
		co += v[3] * n
		hu += v[4] * n
		ex += v[5] * n
		if recordar:
			recordar_en(st, String(x[0]), String(x[2]))
	if not algo:
		return false
	st["lealtad"] = clampf(float(st["lealtad"]) + le, 0.0, 100.0)
	st["relacion"] = clampf(float(st["relacion"]) + re, 0.0, 100.0)
	st["ambicion"] = clampf(float(st["ambicion"]) + am, 0.0, 100.0)
	st["competencia"] = clampf(float(st["competencia"]) + co, 0.0, 100.0)
	if hu != 0.0:
		st["humor"] = clampf(float(st["humor"]) + hu, -_hmax, _hmax)
	if ex != 0.0:
		st["exitos"] = int(st["exitos"]) + roundi(ex)
	return true


var _menores: Dictionary = {}  # memoria › menores como conjunto (se arma con la sección)
var _acumulados: Dictionary = {}


func acumulados() -> Dictionary:
	## leyes.json › personajes_profundidad › acumulados como conjunto: hechos cotidianos que la lectura guarda en meta › acum y DerivaPersonajes.pase aplica.
	if _acumulados.is_empty():
		for t in cfg().get("acumulados", []):
			_acumulados[t] = true
	return _acumulados


func recordar_en(st: Dictionary, tipo: String, ref: String, sem: int = -1) -> void:
	## Anota en la memoria (hasta memoria › max entradas; olvida lo más viejo y lo de hace más de olvido_semanas). `sem`: semana absoluta
	## ya conocida (si no, la de la lectura en curso o la actual).
	if sem < 0:
		sem = _sem if _en_lote else (_ref.get_ref() as MotorTurno).eventos.semana_abs()
	var mem: Array = st["memoria"]
	var n := mem.size()
	if n > 0 and _menores.has(tipo) and mem[n - 1]["tipo"] == tipo:
		mem.pop_back()  # lo cotidiano (una carta más de su área) reemplaza al recuerdo igual de la semana anterior: no desplaza lo importante
		n -= 1
	if n > 0 and sem - int(mem[0]["semana"]) > _mem_olvido:
		while not mem.is_empty() and sem - int(mem[0]["semana"]) > _mem_olvido:
			mem.pop_front()
		n = mem.size()
	if n >= _mem_max:
		var k := 0  # se olvida primero lo cotidiano más viejo; si todo es importante, lo más viejo
		while k < n and not _menores.has(mem[k]["tipo"]):
			k += 1
		mem.remove_at(k if k < n else 0)
	mem.append({"semana": sem, "tipo": tipo, "ref": ref})


func _senales(_m: MotorTurno) -> void:
	_crisis = _m.estado.semanas_en_crisis > 0
	_sin_caja = float(_m.estado.indicadores.get("fiscal", 0.0)) < _fiscal_critico


func animo_de(st: Dictionary, id: String) -> String:
	## Ánimo con las señales de la semana ya fijadas (_senales): molesto, preocupado, contento o neutral, en ese orden.
	var hum := float(st["humor"])
	var rel := float(st["relacion"])
	var arco: String = st["arco"]
	if hum <= _an_mh or rel <= _an_mr or arco == "traicion":
		return "molesto"
	if _crisis or arco == "escandalo" or arco == "renuncia" or (_sin_caja and es_hacienda(id)):
		return "preocupado"
	if hum >= _an_ch or rel >= _an_cr:
		return "contento"
	return "neutral"


func es_hacienda(id: String) -> bool:
	## ¿La ficha base del personaje es del área de hacienda? (memoria por id: la ficha base no cambia en la partida).
	var h: Variant = _hacienda.get(id)
	if h == null:
		h = String(FichasPersonajes.base((_ref.get_ref() as MotorTurno), id).get("categoria", "")) == "hacienda"
		_hacienda[id] = h
	return h


# ---------------------------------------------------------------- amanecer
func amanecer() -> void:
	## Por costo (cada operación cuenta en el turno): cada `pase_semanas` semanas primero deriva lealtad, relación, ambición, competencia y
	## humor de todo el elenco y aplica los hechos cotidianos guardados; cada `lectura_semanas` (y en el pase) lee después las acciones
	## nuevas del registro, juntas por personaje y hecho (así un hecho reciente pesa entero en el ánimo), y fija el ánimo de quienes tocó;
	## cada semana vence el arco abierto si pasó su plazo y, en las semanas de pase, busca uno nuevo.
	var _m: MotorTurno = _ref.get_ref()
	if not activo() or _m.estado.etapa != "gobierno":
		return
	if _elenco_firma != hash([_m.estado.gabinete, _m.estado.asesores]):
		var todos0 := _todos()
		for id in elenco():  # quien llega al gabinete o al equipo tiene ficha viva (y ánimo) desde su primera semana
			if not todos0.has(id):
				estado_de(id, true)
				todos0 = _todos()
	_senales(_m)
	if _nativa.amanecer(self, _m): return  # el resto del amanecer por la ruta nativa (sim/personajes_nativo.gd), mismo resultado
	var n := int(_cfg_c["pase_semanas"])
	var pase := _m.estado.turno_actual % n == 0
	if pase:
		deriva.pase(_m, n)
	else:
		_si_cambian_senales(_m)
	if pase or _m.estado.turno_actual % int(_cfg_c["lectura_semanas"]) == 0:
		_en_lote = true
		_sem = _m.eventos.semana_abs()
		_tocados.clear()
		HechosPersonajes.leer(self, _m, pase)
		_en_lote = false
		var todos := _todos()
		for id in _tocados:
			var st: Variant = todos.get(id)
			if st != null:
				st["animo"] = animo_de(st, String(id))
	arcos.amanecer(pase)


var _senal_vista := [false, false, false]  # [ya comparada con el estado, crisis, sin caja] de la última revisión


func fijar_senales() -> Array:
	## Guarda en el estado las señales de la semana (crisis, sin caja) con que se calcula el ánimo y las devuelve.
	var senal := [_crisis, _sin_caja]
	meta()["senal"] = senal
	_senal_vista = [true, _crisis, _sin_caja]
	return senal


func _si_cambian_senales(_m: MotorTurno) -> void:
	## Si empezó o terminó una crisis (o la caja cruzó la zona crítica) desde el último cálculo, el ánimo de todos cambia ya, sin esperar
	## al pase (las señales guardadas van en el estado, así el resultado no depende de cuándo se cargó la partida).
	if _senal_vista[0] and _senal_vista[1] == _crisis and _senal_vista[2] == _sin_caja:
		return  # lo común: nada cambió desde la semana pasada
	_senal_vista = [true, _crisis, _sin_caja]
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


func tocar(id: String) -> void:
	## Marca a un personaje para recalcular su ánimo al cerrar la lectura en curso (o ya, fuera de ella).
	if _en_lote:
		_tocados[id] = true
	elif _todos().has(id):
		_senales((_ref.get_ref() as MotorTurno))
		_todos()[id]["animo"] = animo_de(_todos()[id], id)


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


# ---------------------------------------------------------------- eventos y decisiones (ArcosPersonajes)
func eventos_semana() -> Array[Dictionary]:
	## Avisos con decisión de los arcos abiertos esta semana (los entrega una vez, para la lista de MotorEventos).
	return arcos.eventos_semana()


func decidir(evento_id: String, idx: int) -> Dictionary:
	## Respuesta del jugador a un arco (la llama MotorEventos.decidir con los ids «pjp_»). Mismo formato de resultado.
	return arcos.decidir(evento_id, idx)


func reproducir(ent: Dictionary) -> void:
	## Replay de una entrada «ext» del módulo «personajes» (respuesta a un arco o charla con respuesta, CharlaPersonajes).
	if String(ent["accion"]) == "charla":
		CharlaPersonajes.reproducir((_ref.get_ref() as MotorTurno), ent)
	else:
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
