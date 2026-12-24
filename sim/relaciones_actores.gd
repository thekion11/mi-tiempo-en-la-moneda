class_name RelacionesActores
extends RefCounted
## Marco de actores (PR-24): relación (0-100) con cada actor con quien ya decidiste algo, derivada de estado.decisiones y memoizada.
## Salió de MotorEventos (tope de líneas). La memoria se invalida con la firma de las decisiones, pero si las decisiones de los eventos
## con actor siguen iguales (la nueva decisión fue de otro evento) se conserva la misma lista: mismo contenido, sin volver a armarla (§EX).

const SIN := -1000  # sin decisión en ese evento con actor

var _ref: WeakRef  # referencia débil a MotorEventos
var _firma: int = -1
var _sello := -1  # entradas, tamaño y diccionario de las decisiones en la última consulta (atajo de memo al reproducir)
var _n_dec := -1
var _dec: Variant = null
var _hay := false
var _vec := PackedInt32Array()  # decisión de cada evento con actor con que se armó _lista
var _mapa: Dictionary = {}  # actor -> relación
var _lista: Array[Dictionary] = []  # lista compartida (solo lectura)
var _base: float = 0.0
var version := 0  ## sube cada vez que cambian el mapa y la base (la ruta nativa de las agendas guarda la relación de cada una hasta entonces)


func _init(p_eventos: MotorEventos) -> void:
	_ref = weakref(p_eventos)


func relacion(id: String) -> float:
	## Relación con el actor (la base si aún no hay decisiones con él).
	memo()
	return float(_mapa[id]) if _mapa.has(id) else _base


func mapa() -> Dictionary:
	## Relación de cada actor con decisiones ({id: relación}; los demás valen base()). Compartido: no modificar; vale hasta la próxima decisión.
	memo()
	return _mapa


func base() -> float:
	## Relación de un actor sin decisiones (vale tras memo() o mapa()).
	return _base


func memo() -> Array[Dictionary]:
	## Lista de relaciones memoizada y compartida (no se debe modificar).
	var ev: MotorEventos = _ref.get_ref()
	var _m: MotorTurno = ev._ref.get_ref()
	var e := _m.estado
	var dec: Dictionary = e.decisiones
	# Al reproducir (motivos apagados) solo el motor cambia las decisiones: agregar una anota su entrada y quitarla cambia el tamaño. Con el
	# mismo tamaño y solo cartas jugadas y cierres (que no agregan decisiones) desde la última consulta no cambiaron, y sobra el hash. En vivo, siempre hash.
	var ent := e.entradas
	var sello := ent.size()
	if dec.size() == _n_dec and _sello >= 0 and sello >= _sello and not _m.fx.motivos_activos and is_same(dec, _dec):
		var i := _sello
		while i < sello and (ent[i]["tipo"] == "jugar" or ent[i]["tipo"] == "cerrar"):
			i += 1
		if i == sello:
			_sello = sello
			return _lista
	_sello = sello
	_n_dec = dec.size()
	_dec = dec
	var firma := dec.hash()
	if firma != _firma:
		_firma = firma
		var v := _vector(ev, dec)
		if not _hay or v != _vec:
			_hay = true
			_vec = v
			_mapa.clear()
			version += 1
			_lista = _lista_de(ev, v)
			_base = float(_m.catalogo_leyes["actores"]["base"])
			for a in _lista:
				_mapa[String(a["id"])] = float(a["relacion"])
	return _lista


func calcular() -> Array[Dictionary]:
	## [{id, nombre, relacion}] recién armada (no compartida), de mayor a menor relación.
	var ev: MotorEventos = _ref.get_ref()
	return _lista_de(ev, _vector(ev, (ev._ref.get_ref() as MotorTurno).estado.decisiones))


func _vector(ev: MotorEventos, dec: Dictionary) -> PackedInt32Array:
	ev._indice()
	var ids := ev._ca_ids
	var v := PackedInt32Array()
	v.resize(ids.size())
	v.fill(SIN)
	var pos := ev._ca_pos
	if not pos.is_empty() and dec.size() < ids.size():  # se recorren las decisiones (pocas) y no todos los eventos con actor: mismo vector
		for k in dec:
			var i: Variant = pos.get(k)
			if i != null:
				var d: Variant = dec[k]
				v[i] = SIN if d == null else int(d)
		return v
	for i in range(ids.size()):  # arrays paralelos de los eventos con actor: mismo orden que el catálogo
		var d: Variant = dec.get(ids[i])
		v[i] = SIN if d == null else int(d)
	return v


func _lista_de(ev: MotorEventos, v: PackedInt32Array) -> Array[Dictionary]:
	var cfg: Dictionary = (ev._ref.get_ref() as MotorTurno).catalogo_leyes["actores"]
	var suma := {}
	var nombres := {}
	for i in range(v.size()):
		if v[i] == SIN:
			continue
		var a: Dictionary = ev._con_actor[i]["actor"]
		suma[a["id"]] = float(suma.get(a["id"], 0.0)) + ev._ca_rel[i][v[i]]
		nombres[a["id"]] = String(a["nombre"])
	var res: Array[Dictionary] = []
	for id in suma.keys():
		res.append({"id": id, "nombre": nombres[id], "relacion": clampf(float(cfg["base"]) + float(cfg["paso"]) * float(suma[id]), 0.0, 100.0)})
	res.sort_custom(func(x: Dictionary, y: Dictionary) -> bool: return float(x["relacion"]) > float(y["relacion"]))
	return res
