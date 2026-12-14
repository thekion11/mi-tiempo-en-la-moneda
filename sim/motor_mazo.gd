class_name MotorMazo
extends RefCounted
## Mazo y mano continua (DISENO_V2 §3): la mano se rellena al instante y solo reparte cartas disponibles (gabinete, ventanas, eventos, metas).

var _ref: WeakRef  # referencia débil: evita el ciclo RefCounted motor <-> módulo
var _oc_sem := 0  # prefijo de _omitir_caja (semilla, ciclo y turno) ya pasado por el FNV
var _oc_ciclo := 0
var _oc_turno := 0
var _oc_h := -1
var _rec_lim := 0  # #154: semana mínima de una anotación vigente (lo fija _recientes; no es estado de la partida)
var m: MotorTurno:
	get:
		return _ref.get_ref() as MotorTurno


func _init(p_motor: MotorTurno) -> void:
	_ref = weakref(p_motor)


func robar(n: int) -> void:
	## Roba cartas disponibles hasta completar la mano, rearmando el mazo desde el descarte si hace falta.
	var _m: MotorTurno = _ref.get_ref()  # una sola resolución de la referencia débil por llamada (cada acceso a `m` cuesta ~0,5 us)
	var e := _m.estado
	if not is_same(_m.catalogo_leyes, _cl):
		_secciones(_m)
	if e.mano.size() >= n:  # mano llena: no se roba nada (no hace falta preparar la disponibilidad)
		_asegurar_disenadas_m(_m)
		return
	var intentos := e.mazo.size() + e.descarte.size() + _m.catalogo_cartas.size()  # tope: si nada está disponible, no se cuelga
	var por_id: Dictionary = _m._cartas_por_id
	var gab := _m.gabinete
	gab.abrir_contexto_m(_m)  # robar no cambia la disponibilidad: categorías, año y fiscal se calculan una vez
	var sc: Dictionary = _sc
	var sin_caja: Dictionary = sc if not sc.is_empty() and e.etapa == "gobierno" and float(e.indicadores.get("fiscal", 0.0)) < float(sc["umbral"]) else _VACIO
	var crean := _crean
	var rec := _recientes_m(_m)  # #154: descartadas al cerrar una semana reciente (id -> semana), {} si no hay
	var hay_rec := not rec.is_empty()
	var lim := _rec_lim
	var ej: Dictionary = e.cartas_ejecutadas
	var aplazadas := _aplazadas  # arreglo reutilizado (se vacía en cada robo; sin armar uno nuevo por carta jugada)
	aplazadas.clear()
	var rep_con_aplazadas := false  # ya se rearmó el mazo con cartas aplazadas: otra vuelta no trae nada nuevo
	var agotado := false  # sin cartas que reponer: como antes, no se rehace la composición de la mano
	while e.mano.size() < n and intentos > 0:
		intentos -= 1
		if e.mazo.is_empty():
			if rep_con_aplazadas or not reponer():
				agotado = not rep_con_aplazadas
				break
			rep_con_aplazadas = not aplazadas.is_empty()
		var id: String = e.mazo.pop_back()
		if ej.has(id):
			continue  # carta única ya ejecutada: sale del mazo
		var carta: Dictionary = por_id[id]
		if not gab.disponible(carta) or (crean.has(id) and _m.mod.empresas.prop.carta_repetida(id)) \
				or (not sin_caja.is_empty() and _omitir_caja(_m, carta, sin_caja, id)):  # = _omitir, en línea (§FB)
			e.descarte.append(id)  # no disponible ahora: vuelve al descarte y se reevalúa en la próxima reposición
			continue
		if hay_rec and rec.has(id) and int(rec[id]) >= lim:  # = _es_reciente
			e.descarte.append(id)  # #154: recién descartada; vuelve solo si no queda otra (abajo)
			if not aplazadas.has(id):
				aplazadas.append(id)
			continue
		e.mano.append(carta)
	for id in aplazadas:  # nunca queda la mano corta: si faltan cartas, entran las aplazadas en el orden en que salieron
		if e.mano.size() >= n:
			break
		e.descarte.erase(id)
		e.mazo.erase(id)
		e.mano.append(por_id[id])
	gab.cerrar_contexto()
	if not agotado:
		_asegurar_disenadas_m(_m)


const _VACIO := {}  # diccionario vacío de solo lectura (evita armar uno en cada robo)
var _aplazadas: Array[String] = []
var _cl: Dictionary = {}  # catálogo de leyes con que se leyeron las secciones de abajo (se guardan las referencias, no los valores)
var _lm: Dictionary = {}  # leyes › mano
var _sc: Dictionary = {}  # leyes › mano › sin_caja ({} si no está)
var _crean: Dictionary = {}  # leyes › empresas_estado › propiedad › cartas_crean ({} si no está)


func _secciones(_m: MotorTurno) -> void:
	_cl = _m.catalogo_leyes
	_lm = _cl["mano"]
	_sc = _lm.get("sin_caja", {})
	_crean = _cl.get("empresas_estado", {}).get("propiedad", {}).get("cartas_crean", {})


func _recientes() -> Dictionary:
	## #154: cartas descartadas al cerrar una de las últimas `mano.semanas_sin_repetir` semanas (id -> semana absoluta, más "_sem": la última);
	## {} si ninguna sigue vigente. Deja en `_rec_lim` la semana mínima vigente (usar con es_reciente). Se poda al cerrar cada semana.
	return _recientes_m((_ref.get_ref() as MotorTurno))


func _recientes_m(_m: MotorTurno) -> Dictionary:
	var est := _m.estado
	var rv: Variant = est.extra.get("mano_rec")
	if rv == null or (rv as Dictionary).is_empty():
		_rec_lim = 0
		return _VACIO
	var rec: Dictionary = rv
	if not is_same(_m.catalogo_leyes, _cl):
		_secciones(_m)
	_rec_lim = est.dias_carrera / est.dias_por_turno + est.turno_actual - int(_lm.get("semanas_sin_repetir", 0))  # = semana_abs(); _lm = leyes › mano
	return _VACIO if int(rec.get("_sem", -1)) < _rec_lim else rec


func _es_reciente(rec: Dictionary, id: String) -> bool:
	return rec.has(id) and int(rec[id]) >= _rec_lim


func descartar_fin_semana() -> void:
	## Cierre de turno: las cartas más antiguas sin jugar van al descarte (leyes.json › mano.descartes_por_turno) para que la mano no se atasque;
	## quedan anotadas con su semana para no volver a la mano la semana siguiente (#154, mano.semanas_sin_repetir).
	var _m: MotorTurno = _ref.get_ref()
	var e := _m.estado
	var lm: Dictionary = _m.catalogo_leyes["mano"]
	var n := mini(int(lm.get("descartes_por_turno", 0)), e.mano.size())
	var anotar := int(lm.get("semanas_sin_repetir", 0)) > 0
	var rec: Dictionary = e.extra.get("mano_rec", {}) if anotar else {}
	var sem := _m.eventos.semana_abs()
	if anotar:  # poda: la semana que viene solo cuentan las de las últimas semanas_sin_repetir semanas
		var lim := sem + 1 - int(lm["semanas_sin_repetir"])
		for id in rec.keys():
			if id != "_sem" and int(rec[id]) < lim:
				rec.erase(id)
	for _i in range(n):
		var id := String(e.mano.pop_front()["id"])
		e.descarte.append(id)
		if anotar:
			rec[id] = sem
	if anotar and n > 0:
		rec["_sem"] = sem  # semana de la anotación más reciente
		e.extra["mano_rec"] = rec


func _omitir(carta: Dictionary, sin_caja: Dictionary, crean: Dictionary) -> bool:
	## §FB: una ley que crea una empresa que ya existe no se reparte; sin caja, las cartas de gasto se reparten menos (sorteo propio por carta y semana).
	## `crean`: empresas_estado › propiedad › cartas_crean, leído una vez por robo.
	var _m: MotorTurno = _ref.get_ref()
	var cid := String(carta["id"])
	if crean.has(cid) and _m.mod.empresas.prop.carta_repetida(cid):
		return true
	return not sin_caja.is_empty() and _omitir_caja(_m, carta, sin_caja, cid)


func _omitir_caja(_m: MotorTurno, carta: Dictionary, sin_caja: Dictionary, cid: String) -> bool:
	## Sin caja (§FB): una carta de gasto se omite con prob_omitir, con un sorteo propio por carta y semana.
	if _m.legal.costo_fiscal_carta(carta) < float(sin_caja["costo_minimo"]):
		return false
	var est := _m.estado
	if est.semilla != _oc_sem or est.ciclo != _oc_ciclo or est.turno_actual != _oc_turno or _oc_h < 0:  # prefijo de la semana (§FB: sorteo propio por carta y semana)
		_oc_sem = est.semilla
		_oc_ciclo = est.ciclo
		_oc_turno = est.turno_actual
		_oc_h = Huella.fnv32("%d:%d:%d:" % [est.semilla, est.ciclo, est.turno_actual])
	var h := Huella.fnv32_mas(_oc_h, cid + ":sin_caja")  # = fnv32("semilla:ciclo:turno:id:sin_caja")
	return float(h % 1000) / 1000.0 < float(sin_caja["prob_omitir"])


func _asegurar_disenadas() -> void:
	_asegurar_disenadas_m((_ref.get_ref() as MotorTurno))


func _asegurar_disenadas_m(_m: MotorTurno) -> void:
	## Composición de la mano (Fase B): al menos `mano.min_disenadas` cartas diseñadas a mano (no generadas de proyectos reales).
	## Si faltan, una carta real de la mano vuelve al fondo del mazo y entra una diseñada disponible.
	var e := _m.estado
	if not is_same(_m.catalogo_leyes, _cl):
		_secciones(_m)
	var minimo := int(_lm.get("min_disenadas", 0))  # _lm = leyes › mano (la sección, leída en su lugar)
	var n_dis := 0
	var esr: Dictionary = _m.indices.es_real
	for c in e.mano:
		var r: Variant = esr.get(c["id"])  # una consulta al índice; null = carta suelta fuera del catálogo
		if not (r if r != null else _m.cartas.es_real(c)):
			n_dis += 1
			if n_dis >= minimo:
				return  # ya alcanza el mínimo: no hace falta contar el resto (§EX)
	if n_dis >= minimo:
		return
	_m.gabinete.abrir_contexto_m(_m)  # puede revisar muchas cartas del mazo: el contexto de disponibilidad se calcula una vez
	_completar_disenadas(n_dis, minimo)
	_m.gabinete.cerrar_contexto()


func _completar_disenadas(n_dis: int, minimo: int) -> void:
	var _m: MotorTurno = _ref.get_ref()  # una sola resolución de la referencia débil por llamada (cada acceso a `m` cuesta ~0,5 us)
	var e := _m.estado
	var esr: Dictionary = _m.indices.es_real  # el mazo es casi todo de cartas reales: se descartan con una consulta al índice (§EX)
	var por_id: Dictionary = _m._cartas_por_id
	var ej: Dictionary = e.cartas_ejecutadas
	while n_dis < minimo:
		var ir := -1  # primero la carta real de la mano (barato): sin ella no hay cambio y el mazo no se recorre
		for j in range(e.mano.size() - 1, -1, -1):
			if _m.cartas.es_real(e.mano[j]):
				ir = j
				break
		if ir < 0:
			return
		var ia := -1
		var mazo: Array[String] = e.mazo
		for i in range(mazo.size() - 1, -1, -1):
			var id := mazo[i]
			var r: Variant = esr.get(id)
			if (r != null and r) or ej.has(id):
				continue
			var c: Dictionary = por_id[id]
			if (r == null and _m.cartas.es_real(c)) or not _m.gabinete.disponible(c):
				continue
			ia = i
			break
		if ia < 0:
			return
		var real: Dictionary = e.mano[ir]
		e.mano[ir] = por_id[mazo[ia]]
		mazo.remove_at(ia)
		mazo.insert(0, String(real["id"]))
		n_dis += 1


func reponer() -> bool:
	## Devuelve al mazo las cartas del descarte que vuelven a estar disponibles; true si pudo reponer.
	var _m: MotorTurno = _ref.get_ref()  # una sola resolución de la referencia débil por llamada (cada acceso a `m` cuesta ~0,5 us)
	var e := _m.estado
	var presentes := {}
	for c in e.mano:
		presentes[String(c["id"])] = true
	var restos: Array[String] = []
	var gab := _m.gabinete
	var por_id: Dictionary = _m._cartas_por_id
	var mazo := e.mazo
	gab.abrir_contexto()
	var ix := _m.indices
	var cat_ok := PackedByteArray()  # una carta sin condiciones propias está disponible si circula su categoría: se calcula una vez por categoría (§EX)
	for cat in ix.cats:
		cat_ok.append(1 if gab.categoria_circula(cat) else 0)
	var info: Dictionary = ix.info
	for id in e.descarte:
		var inf: Variant = info.get(id)
		if (gab.disponible(por_id[id]) if inf == null or int(inf) & 1 else cat_ok[int(inf) >> 1] == 1):
			mazo.append(id)
		else:
			restos.append(id)
	e.descarte.assign(restos)
	for id in mazo:
		presentes[id] = true
	for id in e.descarte:
		presentes[id] = true
	var ejec: Dictionary = e.cartas_ejecutadas
	var nr := ix.no_reales  # = cartas.no_reales(): cartas nuevas que nunca entraron al mazo (filtradas antes, p. ej. por gabinete)
	for i in range(nr.size()):
		var id := ix.nr_ids[i]
		if not presentes.has(id) and not ejec.has(id) and (gab.disponible(nr[i]) if ix.nr_info[i] & 1 else cat_ok[ix.nr_info[i] >> 1] == 1):
			mazo.append(id)
	gab.cerrar_contexto()
	e.mazo.append_array(_m.cartas.reales_para_mazo())
	var rng := _m.rng
	for i in range(mazo.size() - 1, 0, -1):  # Fisher-Yates con la semilla de la partida
		var j := rng.randi_range(0, i)
		var tmp: String = mazo[i]
		mazo[i] = mazo[j]
		mazo[j] = tmp
	return not e.mazo.is_empty()


func refiltrar_mano() -> void:
	var _m: MotorTurno = _ref.get_ref()  # una sola resolución de la referencia débil por llamada (cada acceso a `m` cuesta ~0,5 us)
	## Tras cambiar el gabinete: las cartas que dejaron de estar disponibles vuelven al descarte y entran otras.
	var e := _m.estado
	var quedan: Array[Dictionary] = []
	var gab := _m.gabinete
	gab.abrir_contexto_m(_m)  # la disponibilidad no cambia mientras se revisa la mano y se roba: se calcula una vez
	for c in e.mano:
		if gab.disponible(c):
			quedan.append(c)
		else:
			e.descarte.append(String(c["id"]))
	e.mano = quedan
	robar(int(_m.catalogo_leyes["mano"]["tamano"]))
	gab.cerrar_contexto()


func incorporar(ids: Array) -> Array[String]:
	var _m: MotorTurno = _ref.get_ref()  # una sola resolución de la referencia débil por llamada (cada acceso a `m` cuesta ~0,5 us)
	## Desbloqueo (meta, evento o ventana): las cartas disponibles pasan al tope del mazo para robarse pronto.
	var e := _m.estado
	var nuevas: Array[String] = []
	if ids.is_empty():
		return nuevas
	var gab := _m.gabinete
	var por_id := _m._cartas_por_id
	gab.abrir_contexto_m(_m)  # incorporar no cambia la disponibilidad: categorías, año y fiscal se calculan una vez (§EX)
	for id in ids:
		var sid := String(id)
		if not por_id.has(sid) or e.cartas_ejecutadas.has(sid) or not gab.disponible(por_id[sid]):
			continue
		var en_mano := false
		for c in e.mano:  # = e.mano.any(...), sin armar una función por carta
			if c["id"] == sid:
				en_mano = true
				break
		if en_mano:
			continue
		e.mazo.erase(sid)
		e.descarte.erase(sid)
		e.mazo.append(sid)
		nuevas.append(sid)
	gab.cerrar_contexto()
	return nuevas


func por_hecho(evt: Dictionary) -> String:
	## §FB: un hecho del gobierno trae su respuesta: la primera carta disponible del mazo con una categoría ligada al hecho (leyes.json ›
	## hechos_cartas) sube al tope. Devuelve el id de la carta ("" si no hay). Determinista: recorre el mazo en su orden.
	var _m: MotorTurno = _ref.get_ref()
	var cfg: Dictionary = _m.catalogo_leyes.get("hechos_cartas", {})
	if cfg.is_empty() or _m.estado.etapa != "gobierno":
		return ""
	var eid := String(evt["id"])
	var cats: Array = _cats_hecho(cfg, eid)
	if cats.is_empty():
		return ""
	var gab := _m.gabinete
	gab.abrir_contexto_m(_m)
	var elegida := ""
	var mazo := _m.estado.mazo
	var por_id := _m._cartas_por_id
	var ix := _m.indices
	var info: Dictionary = ix.info if por_id.size() == ix.n else _VACIO  # sin cartas sueltas, la categoría de cada carta del catálogo sale del índice
	var ok := _cats_ok(ix, eid, cats)
	for i in range(mazo.size() - 1, -1, -1):  # el tope del mazo es el final del arreglo
		var cid := String(mazo[i])
		var inf: Variant = info.get(cid)
		if inf != null and ok[int(inf) >> 1] == 0:
			continue  # su categoría no responde a este hecho (= not cats.has(categoría))
		var c: Variant = por_id.get(cid, null)
		if c != null and (inf != null or cats.has(String(c["categoria"]))) and gab.disponible(c):
			elegida = cid
			break
	gab.cerrar_contexto()
	if elegida == "" or int(cfg.get("max_por_evento", 1)) <= 0:
		return ""
	incorporar([elegida])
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


func ids_con_disponibilidad(clave: String, valor: Variant, solo_no_reales: bool = false) -> Array[String]:
	## Cartas ligadas a una condición (evento, año...): índice precalculado con los datos (antes recorría las ~2.000 cartas por cada evento).
	var _m: MotorTurno = _ref.get_ref()  # una sola resolución de la referencia débil por llamada (§EX)
	var res: Array[String] = []
	for c in _m.indices.disp.get(clave, {}).get(IndicesCartas.clave(valor), []):
		if not (solo_no_reales and _m.cartas.es_real(c)):
			res.append(String(c["id"]))
	return res


func reposicion() -> Array[String]:
	var _m: MotorTurno = _ref.get_ref()  # una sola resolución de la referencia débil por llamada (cada acceso a `m` cuesta ~0,5 us)
	## DISENO_V2 §12: si la mano quedó vacía y quedan movimientos, entran más cartas disponibles (incluidas las que
	## el sorteo del mazo dejó fuera). Registra la acción `reposicion` con los ids nuevos para que la UI la anime.
	var e := _m.estado
	var nuevas: Array[String] = []
	if not e.mano.is_empty() or (e.pa_actual <= 0 and e.delegadas_turno >= int(_m.catalogo_leyes["delegacion"]["max_por_turno"])):
		return nuevas
	var cand: Array[String] = []
	_m.gabinete.abrir_contexto()
	for c in _m.catalogo_cartas:
		var id: String = c["id"]
		if not e.cartas_ejecutadas.has(id) and _m.gabinete.disponible(c):
			cand.append(id)
	_m.gabinete.cerrar_contexto()
	for i in range(cand.size() - 1, 0, -1):
		var j := _m.rng.randi_range(0, i)
		var tmp := cand[i]
		cand[i] = cand[j]
		cand[j] = tmp
	var rec := _recientes()
	if not rec.is_empty():  # #154: las recién descartadas van al final, en su orden (entran solo si no alcanzan las demás); el sorteo no cambia
		var tarde: Array[String] = []
		var antes: Array[String] = []
		for id in cand:
			(tarde if _es_reciente(rec, id) else antes).append(id)
		antes.append_array(tarde)
		cand = antes
	for id in cand.slice(0, int(_m.catalogo_leyes["mano"]["reposicion_cartas"])):
		e.mazo.erase(id)
		e.descarte.erase(id)
		e.mano.append(_m._cartas_por_id[id])
		nuevas.append(id)
	if not nuevas.is_empty():
		e.registrar_accion("reposicion", {"ids": nuevas})
	return nuevas
