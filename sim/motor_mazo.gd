class_name MotorMazo
extends DisponibilidadMazo
## Mazo y mano continua (DISENO_V2 §3): la mano se rellena al instante y solo reparte cartas disponibles (gabinete, ventanas, eventos, metas).
## La disponibilidad sale de la base DisponibilidadMazo (lo fijo de cada carta precalculado y la respuesta por clase guardada); se consulta en línea.

var _ref: WeakRef  # referencia débil: evita el ciclo RefCounted motor <-> módulo
var _oc_sem := 0  # prefijo de _omitir_caja (semilla, ciclo y turno) ya pasado por el FNV
var _oc_ciclo := 0
var _oc_turno := 0
var _oc_h := -1
var _gasto: Dictionary = {}  # id -> [efectos, ¿es gasto?, bytes] (caché de _omitir_caja; se vacía con las secciones; no es estado de la partida)
var _rec_lim := 0  # #154: semana mínima de una anotación vigente (lo fija _recientes; no es estado de la partida)
var _nv := MazoNativo.new()  # ruta nativa de robar, refiltrar_mano y descartar_fin_semana (NucleoMazo, C++), si la hay
var m: MotorTurno:
	get:
		return _ref.get_ref() as MotorTurno


func _init(p_motor: MotorTurno) -> void:
	_ref = weakref(p_motor)


func robar(n: int) -> void:
	## Roba cartas disponibles hasta completar la mano, rearmando el mazo desde el descarte si hace falta.
	var _m: MotorTurno = _ref.get_ref()  # una sola resolución de la referencia débil por llamada (cada acceso a `m` cuesta ~0,5 us)
	if not is_same(_m.catalogo_leyes, _cl):
		_secciones(_m)
	if _nv.listo(self, _m):  # ruta nativa (NucleoMazo, sim/mazo_nativo.gd): mismo resultado, en C++
		_nv.robar(self, _m, n)
		return
	var e := _m.estado
	if e.mano.size() >= n:  # mano llena: no se roba nada (no hace falta preparar la disponibilidad)
		_asegurar_disenadas_m(_m)
		return
	_preparar_disp(_m, e)  # robar no cambia la disponibilidad: gabinete, año y fiscal se leen una vez
	_robar(_m, n)


func _robar(_m: MotorTurno, n: int) -> void:
	## robar con las secciones de leyes al día y la disponibilidad ya preparada (refiltrar_mano la prepara una vez para ambos).
	var e := _m.estado
	var mano := e.mano
	var mazo := e.mazo
	var descarte := e.descarte
	var intentos := mazo.size() + descarte.size() + _m.catalogo_cartas.size()  # tope: si nada está disponible, no se cuelga
	var por_id: Dictionary = _m._cartas_por_id
	var sin_caja := not _sc.is_empty() and e.etapa == "gobierno" and float(e.indicadores.get("fiscal", 0.0)) < _sc_umbral  # §FB: gasto sin caja
	var crean := _crean
	var rv: Variant = e.extra.get("mano_rec")  # #154: descartadas al cerrar una semana reciente (id -> semana); = _recientes_m, en línea
	var rec: Dictionary = rv if rv != null else _VACIO
	var lim := 0
	if not rec.is_empty():
		lim = e.dias_carrera / e.dias_por_turno + e.turno_actual - _rec_k  # = semana_abs() - semanas_sin_repetir
		if int(rec.get("_sem", -1)) < lim:
			rec = _VACIO
	_rec_lim = lim
	var hay_rec := not rec.is_empty()
	var ej: Dictionary = e.cartas_ejecutadas
	var aplazadas := _aplazadas  # arreglo reutilizado (se vacía en cada robo; sin armar uno nuevo por carta jugada)
	if not aplazadas.is_empty():
		aplazadas.clear()
	var rep_con_aplazadas := false  # ya se rearmó el mazo con cartas aplazadas: otra vuelta no trae nada nuevo
	var agotado := false  # sin cartas que reponer: como antes, no se rehace la composición de la mano
	while mano.size() < n and intentos > 0:
		intentos -= 1
		if mazo.is_empty():
			if rep_con_aplazadas or not _reponer(_m):
				agotado = not rep_con_aplazadas
				break
			rep_con_aplazadas = not aplazadas.is_empty()
		var id: String = mazo.pop_back()
		if ej.has(id):
			continue  # carta única ya ejecutada: sale del mazo
		var carta: Dictionary = por_id[id]
		var v: Variant = _dix.get(id)  # = _disp(carta), en línea (DisponibilidadMazo)
		var ok: bool
		if v == null or not is_same(carta, _dcart[v]):
			ok = _disp(carta)
		else:
			var b := _km[_dk[v]]
			ok = (b == 2 or (b == 0 and _clase(_dk[v]) == 2)) and (_dr[v] < 0 or _rara(_dr[v]))
		if not ok or (crean.has(id) and _m.mod.empresas.prop.carta_repetida(id)) \
				or (sin_caja and _omitir_caja(_m, e, carta, id)):  # §FB: empresa repetida o gasto sin caja
			descarte.append(id)  # no disponible ahora: vuelve al descarte y se reevalúa en la próxima reposición
			continue
		if hay_rec and rec.has(id) and int(rec[id]) >= lim:
			descarte.append(id)  # #154: recién descartada; vuelve solo si no queda otra (abajo)
			if not aplazadas.has(id):
				aplazadas.append(id)
			continue
		mano.append(carta)
	for id in aplazadas:  # nunca queda la mano corta: si faltan cartas, entran las aplazadas en el orden en que salieron
		if mano.size() >= n:
			break
		descarte.erase(id)
		mazo.erase(id)
		mano.append(por_id[id])
	if agotado:
		return
	var n_dis := 0  # = _asegurar_disenadas_m, en línea con la disponibilidad ya preparada (se roba tras cada carta jugada)
	for c in mano:
		var r: Variant = _desr.get(c["id"])
		if not (r if r != null else _m.cartas.es_real(c)):
			n_dis += 1
			if n_dis >= _min_dis:
				return
	if n_dis < _min_dis:
		_completar_disenadas(n_dis, _min_dis)


const _VACIO := {}  # diccionario vacío de solo lectura (evita armar uno en cada robo)
var _aplazadas: Array[String] = []
var _rec_k := 0  # leyes › mano › semanas_sin_repetir
var _min_dis := 0  # leyes › mano › min_disenadas
var _tamano := 0  # leyes › mano › tamano
var _desc_k := 0  # leyes › mano › descartes_por_turno
var _sc_min := 0.0  # leyes › mano › sin_caja: costo_minimo, prob_omitir y umbral
var _sc_prob := 0.0
var _sc_umbral := 0.0
var _cl: Dictionary = {}  # catálogo de leyes con que se leyeron las secciones de abajo (se guardan las referencias, no los valores)
var _lm: Dictionary = {}  # leyes › mano
var _sc: Dictionary = {}  # leyes › mano › sin_caja ({} si no está)
var _crean: Dictionary = {}  # leyes › empresas_estado › propiedad › cartas_crean ({} si no está)


func _secciones(_m: MotorTurno) -> void:
	_cl = _m.catalogo_leyes
	_lm = _cl["mano"]
	_sc = _lm.get("sin_caja", {})
	_rec_k = int(_lm.get("semanas_sin_repetir", 0))
	_min_dis = int(_lm.get("min_disenadas", 0))
	_tamano = int(_lm["tamano"])
	_desc_k = int(_lm.get("descartes_por_turno", 0))
	_gasto = {}  # caché de _omitir_caja por sin_caja
	_sc_min = float(_sc["costo_minimo"]) if not _sc.is_empty() else 0.0
	_sc_prob = float(_sc["prob_omitir"]) if not _sc.is_empty() else 0.0
	_sc_umbral = float(_sc["umbral"]) if not _sc.is_empty() else 0.0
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


func descartar_fin_semana() -> void:
	## Cierre de turno: las cartas más antiguas sin jugar van al descarte (leyes.json › mano.descartes_por_turno) para que la mano no se atasque;
	## quedan anotadas con su semana para no volver a la mano la semana siguiente (#154, mano.semanas_sin_repetir).
	var _m: MotorTurno = _ref.get_ref()
	if not is_same(_m.catalogo_leyes, _cl):
		_secciones(_m)
	if _nv.listo(self, _m):  # ruta nativa (sim/mazo_nativo.gd)
		_nv.nat.descartar(_m.estado)
		return
	var e := _m.estado
	var mano := e.mano
	var n := mini(_desc_k, mano.size())
	var anotar := _rec_k > 0
	var rec: Dictionary = e.extra.get("mano_rec", {}) if anotar else _VACIO
	var sem := e.dias_carrera / e.dias_por_turno + e.turno_actual  # = eventos.semana_abs()
	if anotar and not rec.is_empty():  # poda: la semana que viene solo cuentan las de las últimas semanas_sin_repetir semanas
		var lim := sem + 1 - _rec_k
		for id in rec.keys():
			if id != "_sem" and int(rec[id]) < lim:
				rec.erase(id)
	for _i in range(n):
		var id := String(mano.pop_front()["id"])
		e.descarte.append(id)
		if anotar:
			rec[id] = sem
	if anotar and n > 0:
		rec["_sem"] = sem  # semana de la anotación más reciente
		e.extra["mano_rec"] = rec


func _omitir_caja(_m: MotorTurno, est: EstadoSimulacion, carta: Dictionary, cid: String) -> bool:
	## Sin caja (§FB): una carta de gasto se omite con prob_omitir, con un sorteo propio por carta y semana.
	var efs: Variant = carta["efectos"]
	var g: Variant = _gasto.get(cid)  # [efectos, ¿es gasto?, bytes de "id:sin_caja"]: vale mientras la carta tenga el mismo arreglo de efectos
	if g == null or not is_same(g[0], efs):
		g = [efs, not (_m.legal.costo_fiscal_carta(carta) < _sc_min), (cid + ":sin_caja").to_utf8_buffer()]
		_gasto[cid] = g
	if not g[1]:
		return false
	if est.semilla != _oc_sem or est.ciclo != _oc_ciclo or est.turno_actual != _oc_turno or _oc_h < 0:  # prefijo de la semana (§FB: sorteo propio por carta y semana)
		_oc_sem = est.semilla
		_oc_ciclo = est.ciclo
		_oc_turno = est.turno_actual
		_oc_h = Huella.fnv32("%d:%d:%d:" % [est.semilla, est.ciclo, est.turno_actual])
	var h := _oc_h  # = Huella.fnv32_mas(_oc_h, cid + ":sin_caja") = fnv32("semilla:ciclo:turno:id:sin_caja"), con los bytes ya convertidos
	for b: int in g[2]:
		h = ((h ^ b) * 16777619) & 0xFFFFFFFF
	return float(h % 1000) / 1000.0 < _sc_prob


func _asegurar_disenadas_m(_m: MotorTurno) -> void:
	## Composición de la mano (Fase B): al menos `mano.min_disenadas` cartas diseñadas a mano (no generadas de proyectos reales).
	## Si faltan, una carta real de la mano vuelve al fondo del mazo y entra una diseñada disponible.
	var e := _m.estado
	if not is_same(_m.catalogo_leyes, _cl):
		_secciones(_m)
	var minimo := _min_dis  # leyes › mano › min_disenadas (leído con las secciones)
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
	_preparar_disp(_m, e)  # puede revisar muchas cartas del mazo: la disponibilidad se prepara una vez
	_completar_disenadas(n_dis, minimo)


func _completar_disenadas(n_dis: int, minimo: int) -> void:
	var _m: MotorTurno = _ref.get_ref()  # una sola resolución de la referencia débil por llamada (cada acceso a `m` cuesta ~0,5 us)
	var e := _m.estado
	var esr: Dictionary = _m.indices.es_real  # el mazo es casi todo de cartas reales: se descartan con una consulta al índice (§EX)
	var por_id: Dictionary = _m._cartas_por_id
	var ej: Dictionary = e.cartas_ejecutadas
	while n_dis < minimo:  # la disponibilidad la preparó _asegurar_disenadas_m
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
			if (r == null and _m.cartas.es_real(c)) or not _disp(c):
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
	var _m: MotorTurno = _ref.get_ref()
	_preparar_disp(_m, _m.estado)
	return _reponer(_m)


func _reponer(_m: MotorTurno) -> bool:
	## reponer con la disponibilidad ya preparada (el robo la prepara antes de su recorrido; reponer no cambia el estado que la decide).
	var e := _m.estado
	var mazo := e.mazo
	var descarte := e.descarte
	var presentes := {}  # mano, mazo y descarte de antes: las diseñadas que no están en ninguno entran nuevas
	for c in e.mano:
		presentes[String(c["id"])] = true
	for id in mazo:
		presentes[id] = true
	var restos: Array[String] = []
	var por_id: Dictionary = _m._cartas_por_id
	for id in descarte:
		presentes[id] = true
		var carta: Dictionary = por_id[id]
		var v: Variant = _dix.get(id)  # = _disp(carta), en línea (DisponibilidadMazo)
		var ok: bool
		if v == null or not is_same(carta, _dcart[v]):
			ok = _disp(carta)
		else:
			var b := _km[_dk[v]]
			ok = (b == 2 or (b == 0 and _clase(_dk[v]) == 2)) and (_dr[v] < 0 or _rara(_dr[v]))
		if ok:
			mazo.append(id)
		else:
			restos.append(id)
	descarte.assign(restos)
	var ejec: Dictionary = e.cartas_ejecutadas
	var ix := _m.indices
	var nr := ix.no_reales  # = cartas.no_reales(): cartas nuevas que nunca entraron al mazo (filtradas antes, p. ej. por gabinete)
	var nr_ids := ix.nr_ids
	var nr_d := ix.nr_d  # su posición en d_* (-1 si otra carta del catálogo repite su id)
	var desde := mazo.size()
	for i in range(nr.size()):
		var id := nr_ids[i]
		if presentes.has(id) or ejec.has(id):
			continue
		var v := nr_d[i]
		var ok: bool
		if v < 0:
			ok = _disp(nr[i])
		else:
			var b := _km[_dk[v]]
			ok = (b == 2 or (b == 0 and _clase(_dk[v]) == 2)) and (_dr[v] < 0 or _rara(_dr[v]))
		if ok:
			mazo.append(id)
	for i in range(desde, mazo.size()):  # con las diseñadas recién sumadas, presentes = las apartadas de reales_para_mazo
		presentes[mazo[i]] = true
	mazo.append_array(_m.cartas.reales_para_mazo(presentes))
	var rng := _m.rng
	for i in range(mazo.size() - 1, 0, -1):  # Fisher-Yates con la semilla de la partida
		var j := rng.randi_range(0, i)
		var tmp: String = mazo[i]
		mazo[i] = mazo[j]
		mazo[j] = tmp
	return not mazo.is_empty()


func refiltrar_mano() -> void:
	## Tras cambiar el gabinete, el año, un evento o el fiscal: las cartas que dejaron de estar disponibles vuelven al descarte y entran otras.
	var _m: MotorTurno = _ref.get_ref()  # una sola resolución de la referencia débil por llamada (cada acceso a `m` cuesta ~0,5 us)
	var e := _m.estado
	if not is_same(_m.catalogo_leyes, _cl):
		_secciones(_m)
	if _nv.listo(self, _m):  # ruta nativa (sim/mazo_nativo.gd)
		_nv.refiltrar(self, _m)
		return
	_preparar_disp(_m, e)  # la disponibilidad no cambia mientras se revisa la mano y se roba: se lee una vez
	var mano := e.mano
	var quedan: Array[Dictionary]  # la mano se rearma solo si sale alguna carta (si no, queda el mismo arreglo con las mismas cartas)
	var cae := false
	for i in range(mano.size()):
		var c: Dictionary = mano[i]
		var v: Variant = _dix.get(c.get("id"))  # = _disp(c), en línea (DisponibilidadMazo)
		var ok: bool
		if v == null or not is_same(c, _dcart[v]):
			ok = _disp(c)
		else:
			var b := _km[_dk[v]]
			ok = (b == 2 or (b == 0 and _clase(_dk[v]) == 2)) and (_dr[v] < 0 or _rara(_dr[v]))
		if ok:
			if cae:
				quedan.append(c)
			continue
		if not cae:
			cae = true
			quedan = []
			for j in range(i):
				quedan.append(mano[j])
		e.descarte.append(String(c["id"]))
	if cae:
		e.mano = quedan
	if e.mano.size() < _tamano:
		_robar(_m, _tamano)
	else:  # = robar(tamano) con la mano llena: _asegurar_disenadas_m, en línea con la disponibilidad ya preparada
		var n_dis := 0
		for c in e.mano:
			var r: Variant = _desr.get(c["id"])
			if not (r if r != null else _m.cartas.es_real(c)):
				n_dis += 1
				if n_dis >= _min_dis:
					return
		if n_dis < _min_dis:
			_completar_disenadas(n_dis, _min_dis)


func incorporar(ids: Array) -> Array[String]:
	## Desbloqueo (meta, evento o ventana): las cartas disponibles pasan al tope del mazo para robarse pronto.
	if ids.is_empty():
		var vacio: Array[String] = []
		return vacio
	var _m: MotorTurno = _ref.get_ref()  # una sola resolución de la referencia débil por llamada (cada acceso a `m` cuesta ~0,5 us)
	if nativo_listo(_m):  # ruta nativa (sim/mazo_nativo.gd): mismo resultado, en C++
		var r: Array[String] = []
		r.assign(_nv.nat.incorporar(_m.estado, _nv, ids))
		return r
	_preparar_disp(_m, _m.estado)  # incorporar no cambia la disponibilidad: se lee una vez (§EX)
	return _incorporar(_m, ids)


func _incorporar(_m: MotorTurno, ids: Array) -> Array[String]:  # incorporar con la disponibilidad ya preparada
	var e := _m.estado
	var nuevas: Array[String] = []
	var por_id := _m._cartas_por_id
	for id in ids:
		var sid := String(id)
		if not por_id.has(sid) or e.cartas_ejecutadas.has(sid) or not _disp(por_id[sid]):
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
	return nuevas


func nativo_listo(_m: MotorTurno) -> bool:
	## ¿Va el mazo de este motor por la ruta nativa? (con las secciones de leyes al día)
	if not is_same(_m.catalogo_leyes, _cl):
		_secciones(_m)
	return _nv.listo(self, _m)


func por_hecho(evt: Dictionary) -> String:
	## §FB: un hecho del gobierno trae su respuesta: la primera carta disponible del mazo con una categoría ligada al hecho sube al tope
	## (MazoAuxiliar). Devuelve el id de la carta ("" si no hay).
	return _aux.por_hecho(self, _ref.get_ref(), evt)


var _aux := MazoAuxiliar.new()  # por_hecho (con sus cachés) y reposicion, sin referencia al motor


func ids_con_disponibilidad(clave: String, valor: Variant, solo_no_reales: bool = false) -> Array[String]:
	## Cartas ligadas a una condición (evento, año...): índice precalculado con los datos (antes recorría las ~2.000 cartas por cada evento).
	var _m: MotorTurno = _ref.get_ref()  # una sola resolución de la referencia débil por llamada (§EX)
	return _m.indices.ids_con(clave, valor, solo_no_reales)


func reposicion() -> Array[String]:
	## DISENO_V2 §12: si la mano quedó vacía y quedan movimientos, entran más cartas disponibles (MazoAuxiliar.reposicion).
	return _aux.reposicion(self, _ref.get_ref())
