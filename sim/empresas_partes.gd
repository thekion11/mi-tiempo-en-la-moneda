class_name EmpresasPartes
extends RefCounted
## Tablas de MotorEmpresas._partes (§EX): datos fijos de cada empresa vigente en arrays paralelos, armados una vez por lista de empresas
## (la misma mientras la propiedad no cambie). Solo una caché de lectura: el resultado es el mismo que recorrer las empresas.

const _VACIO := {}


func partes(me: MotorEmpresas, _m: MotorTurno) -> Dictionary:
	## {precio, gestion} por semana de las empresas de `me` (= MotorEmpresas._partes): mismo cálculo que resultado_anual por empresa, con las tablas leídas una vez.
	var precio := 0.0
	var s := -me.prop.flujo_perdido_anual(me.catalogo.get("empresas", []))
	var cfg := me._cfg()
	var eco := _m.economia
	var acciones: Dictionary = _m.estado.extra.get("empresas", _VACIO)
	var modelos: Dictionary = _m.estado.extra.get("empresas_prop", _VACIO).get("modelos", _VACIO)
	var lista := me.empresas()
	if not is_same(lista, _pt_lista) or lista.size() != _pt_id.size():
		_tablas(lista, cfg)
	var rel := _pt_fijas.duplicate()  # §EX: solo las empresas cuyo término puede no ser cero (ligadas a un precio, creadas, con acciones o con modelo)
	for id in acciones:
		var ix: Variant = _pt_pos.get(id)
		if ix != null:
			rel.append(ix)
	for id in modelos:
		var ix: Variant = _pt_pos.get(id)
		if ix != null and String(modelos[id]) != "":
			rel.append(ix)
	rel.sort()
	var ids := _pt_id
	var bases := _pt_base
	var ligas := _pt_liga
	var els := _pt_el
	var creada := _pt_creada
	var prev := -1
	for i in rel:  # mismo orden y mismas operaciones que recorrer las empresas; las demás suman +0,0 (solo pueden cambiar el signo de un cero)
		if i == prev:
			continue
		if i > prev + 1 and s == 0.0:
			s = 0.0
		prev = i
		var id := ids[i]
		var base := bases[i]
		var f := 1.0
		var liga := ligas[i]
		if liga != "":
			var media := eco.media(liga)
			if media > 0.0:
				f = 1.0 + els[i] * (eco.valor(liga) / media - 1.0)
		var mult := me.multiplicador(id) if acciones.has(id) else 1.0
		var rm := me.prop.resultado_modelo(id) if String(modelos.get(id, "")) != "" else 0.0
		precio += base * (f - 1.0)
		s += base + absf(base) * (mult - 1.0 + rm) - (0.0 if creada[i] == 1 else base)
	if prev < ids.size() - 1 and s == 0.0:
		s = 0.0
	var sem := float(cfg["semanas_por_anio"])
	return {"precio": precio / sem, "gestion": s / sem}


var _pt_lista: Variant = null  # lista de empresas vigentes con que se armaron las tablas de _partes (la misma mientras la propiedad no cambie)
var _pt_id := PackedStringArray()
var _pt_base := PackedFloat64Array()
var _pt_liga := PackedStringArray()  # precio ligado con elasticidad ("" si no tiene)
var _pt_el := PackedFloat64Array()
var _pt_creada := PackedByteArray()
var _pt_pos: Dictionary = {}  # id -> índice en la lista (la primera aparición)
var _pt_fijas := PackedInt32Array()  # índices de las ligadas a un precio y de las creadas


func _tablas(lista: Array, cfg: Dictionary) -> void:
	var el: Dictionary = cfg.get("elasticidad", {})
	_pt_lista = lista
	_pt_id.clear()
	_pt_base.clear()
	_pt_liga.clear()
	_pt_el.clear()
	_pt_creada.clear()
	_pt_pos = {}
	_pt_fijas.clear()
	for e in lista:
		if not _pt_pos.has(String(e["id"])):
			_pt_pos[String(e["id"])] = _pt_id.size()
		_pt_id.append(String(e["id"]))
		_pt_base.append(float(e["resultado_anual_ilustrativo"]))
		var liga: Variant = e.get("ligada_a", null)
		var con := liga != null and el.has(String(liga))
		_pt_liga.append(String(liga) if con else "")
		_pt_el.append(float(el[String(liga)]) if con else 0.0)
		_pt_creada.append(1 if bool(e.get("creada", false)) else 0)
		if con or bool(e.get("creada", false)) or _pt_pos[String(e["id"])] != _pt_id.size() - 1:
			_pt_fijas.append(_pt_id.size() - 1)  # (un id repetido siempre se recorre)
