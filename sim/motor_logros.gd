class_name MotorLogros
extends RefCounted
## Logros con bono de aprobación (P07-02, dueño 7-dic-2026). Catálogo y cifras en data/leyes.json › logros.
## Cada amanecer de gobierno se revisan las condiciones; lo que se cumple queda desbloqueado para siempre en
## estado.extra["logros"] = {id: semana}. Con modo «semanal» cada logro suma su bono cada semana «sin tope» (solo el techo de 100);
## con modo «unico» (R1-equilibrio, 22-dic-2026: el bono semanal acumulaba ventaja permanente) lo suma una sola vez, al desbloquearse.
## «Palabra cumplida» (todas las promesas) suma bono_promesas y cada otro suma bono_por_logro.
## Todo se deriva del estado (no hay entrada de guardado): el replay lo vuelve a calcular igual. No usa el RNG.
## Una partida «con trucos» (P07-01) no gana logros ni bonos.
## §R14 (dueño, 23-dic-2026: «los logros tendran tope pero las habiliades del perosanje tendra una oculta para sacar el tope»): el
## rendimiento decreciente (logros › rendimiento) queda encendido y reemplaza el «sin tope» de P07-02; la habilidad oculta lo quita.

var _ref: WeakRef
var m: MotorTurno:
	get:
		return _ref.get_ref() as MotorTurno


func _init(p_motor: MotorTurno) -> void:
	_ref = weakref(p_motor)


var _cfg_c: Dictionary = {}  # caché de la sección de leyes (los datos no se reemplazan durante la partida; solo se ajustan en su lugar)


func _cfg() -> Dictionary:
	if _cfg_c.is_empty():
		_cfg_c = (_ref.get_ref() as MotorTurno).catalogo_leyes.get("logros", {})
	return _cfg_c


func desbloqueados() -> Dictionary:
	## {id: semana absoluta en que se desbloqueó}.
	return (_ref.get_ref() as MotorTurno).estado.extra.get("logros", {})


func catalogo() -> Array:
	## Lista de logros con su estado: [{id, nombre, texto, logrado, semana}].
	var res: Array = []
	var d := desbloqueados()
	for l in _cfg().get("catalogo", []):
		res.append({"id": l["id"], "nombre": l["nombre"], "texto": l["texto"], "logrado": d.has(l["id"]), "semana": int(d.get(l["id"], -1))})
	return res


func unico() -> bool:
	## R1-equilibrio (22-dic-2026): con modo «unico» cada logro suma su bono una sola vez, al desbloquearse, en vez de cada semana.
	return String(_cfg().get("modo", "semanal")) == "unico" and not sin_tope()  # §R14: la habilidad oculta también quita este tope (vuelve el bono semanal)


func bono_de(id: String) -> float:
	## Bono de aprobación de un logro: el de las promesas o el común.
	var c := _cfg()
	return float(c["bono_promesas"]) if id == String(c["id_promesas"]) else float(c["bono_por_logro"])


func bono_semanal() -> float:
	## Aprobación que suman los logros cada semana (0 en una partida con trucos y en modo «unico», donde suman una sola vez).
	var _m: MotorTurno = _ref.get_ref()  # una sola resolución de la referencia débil por llamada (§EX)
	if _m.mod.trucos.con_trucos():
		return 0.0
	var st := sin_tope()  # una sola vez (= lo que preguntan unico() y la condición del rendimiento; §R12-R14 rendimiento)
	var c := _cfg()
	if String(c.get("modo", "semanal")) == "unico" and not st:  # = unico()
		return 0.0
	var ya := desbloqueados()
	var rd: Dictionary = c.get("rendimiento", _VACIO)
	if (int(rd.get("semanas_completo", 0)) > 0 or float(rd.get("tope_semanal", 0.0)) > 0.0 or float(rd.get("factor_por_logro", 1.0)) < 1.0) and not st:
		return _bono_decreciente(ya, c, rd)
	var clave := [c["bono_promesas"], c["id_promesas"], c["bono_por_logro"], ya.size()]
	if _b_ya != null and is_same(ya, _b_ya) and clave == _b_clave:
		return _b_total  # mismos logros y misma configuración que la semana anterior: misma suma (§EX)
	var total := 0.0
	for id in ya:
		total += float(c["bono_promesas"]) if String(id) == String(c["id_promesas"]) else float(c["bono_por_logro"])
	_b_ya = ya
	_b_clave = clave
	_b_total = total
	return total


const _VACIO := {}


func sin_tope() -> bool:
	## §R14: la habilidad oculta «Leyenda viva» (mods.logros_sin_tope) quita el tope de los logros: cada uno vuelve a rendir completo.
	var _m: MotorTurno = _ref.get_ref()
	var h: Variant = _m.estado.extra.get("habilidad")
	if h == null or (h["nodos"] as Array).is_empty():
		return false  # sin nodos comprados la suma es 0 (lo común: se pregunta 3 veces por semana; §R12-R14 rendimiento)
	return _m.mod.habilidad != null and _m.mod.habilidad.suma_mod("logros_sin_tope") > 0.0


var _o_ya: Variant = null  # caché del orden de llegada de _bono_decreciente: diccionario de logros con que se ordenó, su tamaño y el orden
var _o_n := -1
var _o_orden: Array = []


func _bono_decreciente(ya: Dictionary, c: Dictionary, rd: Dictionary) -> float:
	## §R12/§R14: rendimiento de los logros. Cada logro rinde completo sus primeras semanas_completo semanas (0 = siempre) y después
	## factor_despues de su bono; el k-ésimo logro por orden de llegada rinde además factor_por_logro^k (cada uno suma menos mientras
	## más llevas; «Palabra cumplida» solo si incluye_promesas); el total semanal no pasa de tope_semanal (0 = sin tope).
	var ahora := (_ref.get_ref() as MotorTurno).eventos.semana_abs()
	var sc := int(rd.get("semanas_completo", 0))
	var fk := float(rd.get("factor_por_logro", 1.0))  # §R14: el k-ésimo logro (por orden de llegada) rinde fk^k de su bono
	var clave := [c["bono_promesas"], c["id_promesas"], c["bono_por_logro"], sc, fk, rd.get("factor_despues", 1.0), rd.get("incluye_promesas", false),
			rd.get("tope_semanal", 0.0), ya.size()]
	if is_same(ya, _d_ya) and clave == _d_clave and ahora >= _d_desde and (_d_hasta < 0 or ahora < _d_hasta):
		return _d_total  # mismos logros, misma configuración y ningún logro cruzó semanas_completo: la misma suma (§R12-R14 rendimiento)
	if not is_same(ya, _o_ya) or ya.size() != _o_n:  # el orden de llegada solo cambia con un logro nuevo (revisar() deja otro diccionario)
		_o_orden = ya.keys()
		_o_orden.sort_custom(func(x: Variant, y: Variant) -> bool: return int(ya[x]) < int(ya[y]) or (int(ya[x]) == int(ya[y]) and String(x) < String(y)))
		_o_ya = ya
		_o_n = ya.size()
	var orden := _o_orden
	var k := 0
	var total := 0.0
	for id in orden:
		var prom := String(id) == String(c["id_promesas"])
		var aplica := not prom or bool(rd.get("incluye_promesas", false))
		var b := float(c["bono_promesas"]) if prom else float(c["bono_por_logro"])
		if sc > 0 and ahora - int(ya[id]) >= sc and aplica:
			b *= float(rd.get("factor_despues", 1.0))
		if aplica:
			b *= pow(fk, k)
			k += 1
		total += b
	var tope := float(rd.get("tope_semanal", 0.0))
	_d_ya = ya
	_d_clave = clave
	_d_desde = ahora
	_d_hasta = -1  # -1: sin límite (con semanas_completo 0 la suma no depende de la semana); si no, vale hasta que el próximo logro cruce ese plazo
	if sc > 0:
		for id in ya:
			var cruza := int(ya[id]) + sc
			if cruza > ahora and (_d_hasta < 0 or cruza < _d_hasta):
				_d_hasta = cruza
	_d_total = minf(total, tope) if tope > 0.0 else total
	return _d_total


var _d_ya: Variant = null  # caché de _bono_decreciente: diccionario de logros, configuración y semanas [_d_desde, _d_hasta) en que la suma no cambia
var _d_clave: Array = []
var _d_desde := 0
var _d_hasta := 0
var _d_total := 0.0


var _b_ya: Variant = null  # caché de bono_semanal: diccionario de logros, su tamaño y la suma
var _b_clave: Array = []
var _b_total := 0.0


func _pendientes(e: EstadoSimulacion) -> int:
	## Promesas sin cumplir, contadas una vez por revisión (-1 = aún no contadas).
	if _n_pend < 0:
		var n := 0
		for p in e.promesas_campana:  # = promesas_pendientes().size(), sin armar el arreglo
			if not bool(p.get("cumplida", false)):
				n += 1
		_n_pend = n
	return _n_pend


var _n_pend := -1


func _cumple(cond: Dictionary, e: EstadoSimulacion) -> bool:
	match String(cond["tipo"]):
		"promesas_todas":
			return not e.promesas_campana.is_empty() and _pendientes(e) == 0
		"promesas_frac":
			if e.promesas_campana.is_empty():
				return false
			return float(e.promesas_campana.size() - _pendientes(e)) / float(e.promesas_campana.size()) >= float(cond["valor"])
		"ind_min":
			return e.ind(String(cond["ind"])) >= float(cond["valor"])
		"conteo_min":
			return (e.get(String(cond["campo"])) as Array).size() >= int(cond["valor"])
		"semanas_gobierno":
			return e.turno_actual >= int(cond["valor"])
	return false


func revisar() -> Array[String]:
	## Desbloquea los logros cuyas condiciones se cumplen ahora. Devuelve los ids nuevos.
	var nuevos: Array[String] = []
	var _m: MotorTurno = _ref.get_ref()  # una sola resolución de la referencia débil
	if _cfg().is_empty() or _m.estado.etapa != "gobierno" or _m.mod.trucos.con_trucos():
		return nuevos
	var e := _m.estado
	var ya: Dictionary = e.extra.get("logros", {})  # = desbloqueados()
	var d: Dictionary = {}  # copia solo si algo se desbloquea
	_n_pend = -1
	var cat: Array = _cfg()["catalogo"]
	if _c_n != cat.size():
		_compilar(cat)
		_c_ya = null
	if _c_ya == null or not is_same(ya, _c_ya) or ya.size() != _c_ya_n:  # solo se revisan los logros que faltan (§EX)
		_c_ya = ya
		_c_ya_n = ya.size()
		_c_falta.clear()
		for i in range(_c_ids.size()):
			if not ya.has(_c_ids[i]):
				_c_falta.append(i)
	var tipos := _c_tipo
	var vals := _c_val
	var ind := e.indicadores
	for i in _c_falta:
		var id := _c_ids[i]
		var t := tipos[i]
		var ok := false
		if t == 2:  # = _cumple_i(i, e) en línea para los dos tipos más comunes (indicador mínimo y semanas de gobierno)
			ok = float(ind.get(_c_arg[i], 0.0)) >= float(vals[i])
		elif t == 4:
			ok = e.turno_actual >= int(vals[i])
		else:
			ok = _cumple_i(i, e)
		if ok and not ya.has(id) and not d.has(id):
			if d.is_empty():
				d = ya.duplicate()
			d[id] = _m.eventos.semana_abs()
			nuevos.append(id)
	if not nuevos.is_empty():
		e.extra["logros"] = d
	return nuevos


var _c_n := -1  # condiciones del catálogo leídas una vez en arrays (§EX): id, tipo (índice en TIPOS), campo o indicador y valor
var _c_ids := PackedStringArray()
var _c_tipo := PackedInt32Array()
var _c_arg := PackedStringArray()
var _c_val: Array = []
var _c_ya: Variant = null  # diccionario de logros con que se armó _c_falta (y su tamaño): mientras sea el mismo, los ya desbloqueados no se revisan
var _c_ya_n := 0
var _c_falta := PackedInt32Array()
const TIPOS := ["promesas_todas", "promesas_frac", "ind_min", "conteo_min", "semanas_gobierno"]


func _compilar(cat: Array) -> void:
	_c_n = cat.size()
	_c_ids.clear()
	_c_tipo.clear()
	_c_arg.clear()
	_c_val.clear()
	for l in cat:
		var cond: Dictionary = l["condicion"]
		_c_ids.append(String(l["id"]))
		_c_tipo.append(TIPOS.find(String(cond["tipo"])))
		_c_arg.append(String(cond.get("ind", cond.get("campo", ""))))
		_c_val.append(cond.get("valor", null))


func _cumple_i(i: int, e: EstadoSimulacion) -> bool:
	## = _cumple(condición i del catálogo, e), sin leer la condición ni comparar su tipo como texto.
	match _c_tipo[i]:
		0:
			return not e.promesas_campana.is_empty() and _pendientes(e) == 0
		1:
			if e.promesas_campana.is_empty():
				return false
			return float(e.promesas_campana.size() - _pendientes(e)) / float(e.promesas_campana.size()) >= float(_c_val[i])
		2:
			return float(e.indicadores.get(_c_arg[i], 0.0)) >= float(_c_val[i])
		3:
			return (e.get(_c_arg[i]) as Array).size() >= int(_c_val[i])
		4:
			return e.turno_actual >= int(_c_val[i])
	return false


func amanecer() -> void:
	## Paso 1 (gobierno): revisa logros y aplica el bono semanal, después del piso y de la luna de miel.
	var _m: MotorTurno = _ref.get_ref()  # una sola resolución de la referencia débil por llamada (§EX)
	if _m.estado.etapa != "gobierno" or _cfg().is_empty():
		return
	var nuevos := revisar()
	var b := bono_semanal()
	if unico():  # el bono de cada logro nuevo, una sola vez (revisar() no desbloquea nada con trucos)
		for id in nuevos:
			b += bono_de(id)
	if b > 0.0:
		_m.fx.sumar_ind("aprobacion", b, String(_cfg()["texto_motivo"]))
