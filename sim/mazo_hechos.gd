class_name MazoHechos
extends RefCounted
## §FB: cartas que responden a los hechos del gobierno (MotorMazo.por_hecho), con sus cachés por id de evento. No guarda el mazo ni el motor:
## se pasan en cada llamada (MotorMazo mantiene la referencia débil).


func por_hecho(mz: MotorMazo, _m: MotorTurno, evt: Dictionary) -> String:
	## §FB: un hecho del gobierno trae su respuesta: la primera carta disponible del mazo con una categoría ligada al hecho (leyes.json ›
	## hechos_cartas) sube al tope. Devuelve el id de la carta ("" si no hay). Determinista: recorre el mazo en su orden.
	var cfg: Dictionary = _m.catalogo_leyes.get("hechos_cartas", {})
	if cfg.is_empty() or _m.estado.etapa != "gobierno":
		return ""
	var eid := String(evt["id"])
	var cats: Array = _cats_hecho(cfg, eid)
	if cats.is_empty():
		return ""
	mz._preparar_disp(_m, _m.estado)
	var elegida := ""
	var mazo := _m.estado.mazo
	var por_id := _m._cartas_por_id
	var ix := _m.indices
	var info: Dictionary = ix.info if por_id.size() == ix.n else {}  # sin cartas sueltas, la categoría de cada carta del catálogo sale del índice
	var ok := _cats_ok(ix, eid, cats)
	for i in range(mazo.size() - 1, -1, -1):  # el tope del mazo es el final del arreglo
		var cid := mazo[i]
		var inf: Variant = info.get(cid)
		if inf != null and ok[int(inf) >> 1] == 0:
			continue  # su categoría no responde a este hecho (= not cats.has(categoría))
		var c: Variant = por_id.get(cid, null)
		if c != null and (inf != null or cats.has(String(c["categoria"]))) and mz._disp(c):
			elegida = cid
			break
	if elegida == "" or int(cfg.get("max_por_evento", 1)) <= 0:
		return ""
	mz._incorporar(_m, [elegida])  # con la disponibilidad preparada arriba (el estado no cambió)
	_m.estado.registrar_accion("carta_por_hecho", {"evento": eid, "titulo_evento": String(evt.get("titulo", "")), "carta": elegida, "titulo": String(_m._cartas_por_id[elegida]["titulo"])}, true)
	return elegida


var _hc_de: Dictionary = {}  # hechos_cartas con que se armó _hc (caché por id de evento de sus categorías)
var _hc: Dictionary = {}


func _cats_hecho(cfg: Dictionary, eid: String) -> Array:
	## Categorías ligadas a un hecho por las palabras de su id (leyes.json › hechos_cartas › por_palabra), en el orden de los datos.
	if not is_same(cfg, _hc_de):
		_hc_de = cfg
		_hc = {}
	var r: Variant = _hc.get(eid)
	if r != null:
		return r
	var cats: Array = []
	for palabra in cfg["por_palabra"].keys():
		if eid.contains(String(palabra)):
			cats.append_array(cfg["por_palabra"][palabra])
	_hc[eid] = cats
	return cats


var _ok_ix: IndicesCartas  # índice con que se armaron las marcas de _ok (por id de evento: 1 si la categoría del índice responde al hecho)
var _ok: Dictionary = {}


func _cats_ok(ix: IndicesCartas, eid: String, cats: Array) -> PackedByteArray:
	if not is_same(ix, _ok_ix):
		_ok_ix = ix
		_ok = {}
	var r: Variant = _ok.get(eid)
	if r != null:
		return r
	var ok := PackedByteArray()
	for cat in ix.cats:
		ok.append(1 if cats.has(cat) else 0)
	_ok[eid] = ok
	return ok
