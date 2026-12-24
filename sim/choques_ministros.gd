class_name ChoquesMinistros
extends RefCounted
## Gabinete vivo (dueño, 16-dic-2026, «Súmalas todas»: «que los ministros renuncien o se peleen entre ellos según tu aprobación, para que
## el gabinete se sienta vivo»). Cifras en leyes.json › choques_ministros; textos en data/lineas_personajes.json › choques.
## 1. Presión: cada `presion › cada_semanas` semanas de gobierno con la aprobación bajo `presion › umbral_rel` (sobre el equilibrio), cada ministro recibe
##    el hecho «aprobacion_baja» (personajes_profundidad › hechos) por cada punto bajo el umbral (con tope) y por cada semana: su lealtad y su
##    relación contigo bajan, más los ambiciosos y polémicos que los leales. Así los arcos de renuncia y traición de ArcosPersonajes llegan cuando el gobierno se hunde.
## 2. Choques: desde `primera_semana` y pasada la separación, un sorteo por semana sin otro evento de pantalla (abrir_semana, antes de lo opcional del cupo y con una ficha; más probable con la aprobación baja y con más partidos de
##    la coalición en el gabinete) abre un choque entre dos ministros: Hacienda contra una cartera de gasto (presupuesto), Interior contra
##    la Segegob (vocería), dos ambiciosos (ambición) o dos de partidos distintos (coalición). Es «duro» con la aprobación muy baja o, algo
##    menos baja, entre partidos distintos: lo malo pesa `duro › mult` veces más y lo bueno rinde menos.
## 3. Respuesta (un aviso con sus caras y cinco cartas): respaldar a uno (el otro pierde lealtad, su partido se molesta y, si es duro y su
##    lealtad queda baja, renuncia de un portazo), mediar (capital), sacar a los dos (asumen los mejores candidatos) o dejarlo pasar (lo que
##    pasa si vence el plazo: los dos quedan resentidos y, si es duro, cuenta como golpe para la crisis de gabinete).
## Cada respuesta es una entrada «ext» (módulo «choques»). Estado: estado.extra["choques"] = {pend: {id, a, b, slot_a, slot_b, tipo, duro,
## vence}, ult, ciclo, n, espera (sorteo ganado esperando una semana libre)}. Sorteos sin el RNG del motor (mezcla de la semilla y la semana).

const MODULO := "choques"
const OPCIONES := ["respaldar_a", "respaldar_b", "mediar", "sacar", "pasar"]
const TIPOS := ["presupuesto", "voceria", "ambicion", "coalicion"]
const CUPO := "choque"  # cuota propia en el cupo de eventos (RitmoEventos.hay_lugar; director_eventos › cupo_compartido › cuotas)
const _NADA := {}

var _ref: WeakRef
var _eventos: Array[Dictionary] = []


func _init(p_motor: MotorTurno) -> void:
	_ref = weakref(p_motor)


func cfg() -> Dictionary:
	## Sección leyes.json › choques_ministros ({} si no existe: el módulo queda apagado).
	return (_ref.get_ref() as MotorTurno).catalogo_leyes.get("choques_ministros", _NADA)


func estado() -> Dictionary:
	## Estado del módulo (solo lectura: si aún no existe, uno vacío que no se guarda).
	var e: Dictionary = (_ref.get_ref() as MotorTurno).estado.extra.get(MODULO, _NADA)
	return e if not e.is_empty() else {"pend": {}, "ult": -1000, "ciclo": 0, "n": 0}


func _st() -> Dictionary:
	var e := (_ref.get_ref() as MotorTurno).estado
	if not e.extra.has(MODULO):
		e.extra[MODULO] = estado()
	return e.extra[MODULO]


func pendiente() -> Dictionary:
	## Choque abierto esperando tu respuesta: {id, a, b, slot_a, slot_b, tipo, duro, vence} o {}.
	return estado()["pend"]


# ---------------------------------------------------------------- amanecer
func amanecer() -> void:
	## Cada semana de gobierno: presión de la aprobación baja sobre los ministros y vencimiento del choque abierto (se deja pasar). El sorteo
	## de uno nuevo va después del cupo de eventos (abrir_semana).
	var _m: MotorTurno = _ref.get_ref()
	var c := cfg()
	if c.is_empty() or _m.estado.etapa != "gobierno":
		return
	var st := _st()
	if int(st["ciclo"]) != _m.estado.ciclo:  # gobierno nuevo: el choque del anterior no sigue
		st["pend"] = {}
		st["ult"] = -1000
		st["ciclo"] = _m.estado.ciclo
		st["espera"] = false
	var sem := _m.eventos.semana_abs()
	_presion(_m, c)
	var pend: Dictionary = st["pend"]
	if not pend.is_empty():
		if not (_m.estado.gabinete.has(String(pend["a"])) and _m.estado.gabinete.has(String(pend["b"]))):
			st["pend"] = {}  # uno de los dos ya salió (renuncia, cambio de gabinete): el choque se disuelve
			_m.estado.registrar_accion("choque_ministros", {"fase": "disuelto", "tipo": pend["tipo"]}, true)
		elif sem >= int(pend["vence"]):
			_resolver(OPCIONES.find("pasar"))


func abrir_semana(ocurridos: Array) -> Array[Dictionary]:
	## Paso 2 del turno de gobierno, antes de lo opcional del cupo del ritmo (sim/ritmo_eventos.gd): sortea un choque nuevo; si sale en una
	## semana que ya tiene otro evento de pantalla, espera (estado «espera») a la próxima semana libre. Desde R14-equilibrio usa el mismo
	## presupuesto que el resto: sin pasarse de su cuota «choque» del cupo y gastando una ficha (así no suma eventos por fuera); con la
	## aprobación sobre su umbral espera además a tener la ficha, como lo opcional. En esa semana el cupo ya no abre lo opcional.
	var _m: MotorTurno = _ref.get_ref()
	var c := cfg()
	var nada: Array[Dictionary] = []
	if c.is_empty() or _m.estado.etapa != "gobierno":
		return nada
	var st := estado()
	if not (st["pend"] as Dictionary).is_empty():
		return nada
	var sem := _m.eventos.semana_abs()
	if _m.estado.turno_actual < int(c["primera_semana"]) or sem - int(st["ult"]) < int(c["separacion_semanas"]):
		return nada
	var espera := bool(st.get("espera", false))
	var u := 0.0 if espera else azar(_m, sem, 1)
	if not espera and u >= _cota(_m, c["prob"]):  # la cota (sin armar los partidos del gabinete) basta la mayoría de las semanas
		return nada
	var bajo := _m.estado.ind("aprobacion") < EquilibrioAprobacion.umbral(_m.catalogo_leyes, c["prob"]["umbral_rel"])  # con la aprobación baja no espera ficha (sí la gasta)
	if not _m.mod.crisis_gab.cambio().is_empty() or not _m.eventos.ritmo.hay_lugar(CUPO):
		return nada  # con un cambio de gabinete en curso nadie se pelea en público, ni con otro conflicto abierto o la cuota de conflictos al día (ritmo)
	if not espera and u >= probabilidad():
		return nada
	if RitmoEventos.pantallas(ocurridos) > 0:
		_st()["espera"] = true  # el sorteo salió pero la semana ya tiene otro evento: el choque estalla la próxima semana libre
		return nada
	var par := elegir_par(sem)
	_st()["espera"] = false
	if par.is_empty():
		return nada
	_abrir(_m, c, _st(), par, sem)
	var evs := eventos_semana()
	_m.eventos.ritmo.contar(CUPO, RitmoEventos.pantallas(evs))  # su cuota del cupo y sus fichas, como los conflictos (R14-equilibrio)
	return evs


func _presion(_m: MotorTurno, c: Dictionary) -> void:
	## Aprobación bajo el umbral: el hecho «aprobacion_baja» a cada ministro, una vez por punto bajo el umbral (con tope) y por semana del
	## intervalo, sin memoria.
	var pr: Dictionary = c["presion"]
	var cada := int(pr["cada_semanas"])
	if _m.estado.turno_actual < int(pr["solo_desde_semana"]) or _m.estado.turno_actual % cada != 0:
		return
	var bajo := minf(EquilibrioAprobacion.umbral(_m.catalogo_leyes, pr["umbral_rel"]) - _m.estado.ind("aprobacion"), float(pr["tope_puntos"]))
	if bajo <= 0.0 or not _m.mod.profundidad.activo():
		return
	var prof := _m.mod.profundidad  # = hecho(id, "aprobacion_baja", "", false, veces) por ministro, con la configuración y las señales leídas una vez
	if prof.cfg().is_empty():
		return
	var lista := [["aprobacion_baja", bajo * float(cada), ""]]
	var senales := false
	for id in _m.estado.gabinete:
		var stv: Variant = prof._todos().get(id)
		var st: Dictionary = stv if stv != null else prof.estado_de(String(id), true)
		if st.is_empty() or not prof.aplicar(st, lista, false):
			continue
		prof._tocados[id] = true
		if not prof._en_lote:
			if not senales:
				prof._senales(_m)
				senales = true
			st["animo"] = prof.animo_de(st, String(id))


func probabilidad() -> float:
	## Probabilidad de que se abra un choque esta semana: base, más por cada punto de aprobación bajo el umbral, por más partidos en el
	## gabinete (con tope) y con tope total.
	var _m: MotorTurno = _ref.get_ref()
	var p: Dictionary = cfg().get("prob", _NADA)
	if p.is_empty():
		return 0.0
	var r := float(p["base"]) + float(p["por_punto_bajo"]) * maxf(0.0, EquilibrioAprobacion.umbral(_m.catalogo_leyes, p["umbral_rel"]) - _m.estado.ind("aprobacion"))
	r *= minf(1.0 + float(p["por_partido_extra"]) * float(maxi(0, partidos_en_gabinete() - 1)), float(p["tope_partidos"]))
	return clampf(r, 0.0, float(p["tope"]))


static func _cota(_m: MotorTurno, p: Dictionary) -> float:
	# Cota superior de probabilidad() sin recorrer el gabinete: el factor de partidos nunca pasa de tope_partidos.
	var r := float(p["base"]) + float(p["por_punto_bajo"]) * maxf(0.0, EquilibrioAprobacion.umbral(_m.catalogo_leyes, p["umbral_rel"]) - _m.estado.ind("aprobacion"))
	return minf(r * maxf(1.0, float(p["tope_partidos"])), float(p["tope"]))


func partido_de(id: String) -> String:
	## Partido de un ministro del gabinete: el aliado dueño de la cuota de su ministerio; si no, el de su ficha («independiente» o "").
	return String(_partidos().get(id, ""))


func _partidos() -> Dictionary:
	## id -> partido de cada ministro del gabinete (se arma en cada llamada: las cuotas y el gabinete cambian durante la semana).
	var _m: MotorTurno = _ref.get_ref()
	var cuota := {}  # ministerio -> aliado dueño de su cuota
	for pid in _m.estado.coalicion:
		for slot in _m.estado.coalicion[pid].get("ministros", []):
			if not cuota.has(slot):
				cuota[slot] = String(pid)
	var cm := _m.catalogo_ministros
	var res := {}
	for id in _m.estado.gabinete:
		var mi: Dictionary = cm.get(id, _NADA)
		res[id] = String(cuota.get(String(mi.get("ministerio", id)), mi.get("partido", "")))
	return res


static func _con_partido(p: String) -> bool:
	return p != "" and p != "independiente"


func partidos_en_gabinete() -> int:
	## Partidos distintos con ministros en el gabinete (sin contar independientes).
	var vistos := {}
	var pm := _partidos()
	for id in pm:
		if _con_partido(String(pm[id])):
			vistos[pm[id]] = true
	return vistos.size()


func distintos(a: String, b: String, pm: Dictionary = {}) -> bool:
	## ¿Los dos ministros responden a partidos distintos? (`pm`: el mapa de _partidos() si ya se armó)
	if pm.is_empty():
		pm = _partidos()
	var pa := String(pm.get(a, ""))
	var pb := String(pm.get(b, ""))
	return _con_partido(pa) and _con_partido(pb) and pa != pb


func es_duro(a: String, b: String) -> bool:
	## Choque duro: aprobación bajo `umbral_duro(false)`, o bajo `umbral_duro(true)` si son de partidos distintos.
	var ap := (_ref.get_ref() as MotorTurno).estado.ind("aprobacion")
	return ap < umbral_duro(false) or (distintos(a, b) and ap < umbral_duro(true))


func umbral_duro(partidos: bool) -> float:
	## Aprobación bajo la que un choque es duro (`duro › rel` o `rel_partidos`: puntos bajo el equilibrio, EquilibrioAprobacion).
	var d: Dictionary = cfg()["duro"]
	return EquilibrioAprobacion.umbral((_ref.get_ref() as MotorTurno).catalogo_leyes, d["rel_partidos" if partidos else "rel"])


func azar(_m: MotorTurno, sem: int, sal: int) -> float:
	## Sorteo determinista 0..1 de la semilla, la semana y `sal` (Huella.mezcla32; sin tocar el RNG del motor).
	var x: int = (0x5BD1E995 ^ (_m.estado.semilla * 0x9E3779B1) ^ (sem * 0x85EBCA6B) ^ (sal * 0xC2B2AE35)) & 0xFFFFFFFF
	return float(Huella.mezcla32(x) % 10000) / 10000.0


# ---------------------------------------------------------------- pareja
func _puntaje(a: String, b: String, pm: Dictionary) -> float:
	## Cuánto se prestan para pelear: ambición media menos la relación media contigo, y un bono si son de partidos distintos.
	var pr := (_ref.get_ref() as MotorTurno).mod.profundidad
	var sa := pr.estado_de(a)
	var sb := pr.estado_de(b)
	if sa.is_empty() or sb.is_empty():
		return 0.0
	var s := (float(sa["ambicion"]) + float(sb["ambicion"]) - float(sa["relacion"]) - float(sb["relacion"])) * 0.5
	return s + (float(cfg()["tipos"]["coalicion"]["puntaje_partidos"]) if distintos(a, b, pm) else 0.0)


func candidatos() -> Dictionary:
	## La pareja de cada tipo de choque posible ahora: {tipo: [a, b]} (solo los tipos que tienen pareja).
	var _m: MotorTurno = _ref.get_ref()
	var t: Dictionary = cfg()["tipos"]
	var gab := _m.estado.gabinete
	var pr := _m.mod.profundidad
	var pm := _partidos()
	var res := {}
	var hac := _m.gabinete.de_ministerio(String(t["presupuesto"]["a"]))
	if hac != "":
		var mejor := ""
		var mejor_p := -INF
		for slot in t["presupuesto"]["rivales"]:
			var b := _m.gabinete.de_ministerio(String(slot))
			if b != "" and b != hac and _puntaje(hac, b, pm) > mejor_p:
				mejor_p = _puntaje(hac, b, pm)
				mejor = b
		if mejor != "":
			res["presupuesto"] = [hac, mejor]
	var vi := _m.gabinete.de_ministerio(String(t["voceria"]["a"]))
	var vs := _m.gabinete.de_ministerio(String(t["voceria"]["b"]))
	if vi != "" and vs != "" and vi != vs:
		res["voceria"] = [vi, vs]
	var amb: Array = []  # [ambición, id] de los ministros con ambición alta
	for id in gab:
		var a := float(pr.estado_de(String(id)).get("ambicion", 0.0))
		if a >= float(t["ambicion"]["ambicion_min"]):
			amb.append([a, String(id)])
	amb.sort_custom(func(x: Array, y: Array) -> bool: return float(x[0]) > float(y[0]) or (float(x[0]) == float(y[0]) and String(x[1]) < String(y[1])))
	if amb.size() >= 2:
		res["ambicion"] = [String(amb[0][1]), String(amb[1][1])]
	var mejor_c := []
	var mejor_d := -INF
	var n := gab.size()  # coalición: la pareja de partidos distintos más lejana en ideología (y con más ganas de pelear); valores leídos una vez
	var ideo := PackedFloat64Array()
	var ganas := PackedFloat64Array()  # ambición menos relación: el _puntaje de una pareja es la media de las dos (más el bono)
	var par: Array[String] = []
	for id in gab:
		var v := pr.estado_de(String(id))
		ideo.append(float(v.get("ideologia", 0.0)))
		ganas.append(float(v.get("ambicion", 0.0)) - float(v.get("relacion", 0.0)) if not v.is_empty() else 0.0)
		par.append(String(pm.get(id, "")))
	var peso := float(t["coalicion"]["peso_puntaje"])
	for i in range(n):
		if not _con_partido(par[i]):
			continue
		for j in range(i + 1, n):
			if par[j] == par[i] or not _con_partido(par[j]):
				continue
			var d := absf(ideo[i] - ideo[j]) + (ganas[i] + ganas[j]) * 0.5 * peso  # el bono de partidos distintos es igual para todas
			if d > mejor_d:
				mejor_d = d
				mejor_c = [String(gab[i]), String(gab[j])]
	if not mejor_c.is_empty():
		res["coalicion"] = mejor_c
	return res


func elegir_par(sem: int) -> Dictionary:
	## Tipo y pareja del choque de esta semana (sorteo ponderado por `tipos › peso`, más si la pareja es de partidos distintos): {tipo, a, b}
	## o {} si no hay pareja posible.
	var _m: MotorTurno = _ref.get_ref()
	var t: Dictionary = cfg()["tipos"]
	var cand := candidatos()
	var pm := _partidos()
	var total := 0.0
	var pesos: Array = []
	for tipo in TIPOS:
		var w := 0.0
		if cand.has(tipo):
			w = float(t[tipo]["peso"]) * (float(t["coalicion"]["bono_partidos"]) if distintos(cand[tipo][0], cand[tipo][1], pm) else 1.0)
		pesos.append(w)
		total += w
	if total <= 0.0:
		return {}
	var u := azar(_m, sem, 2) * total
	for i in range(TIPOS.size()):
		u -= float(pesos[i])
		if u < 0.0 and float(pesos[i]) > 0.0:
			return {"tipo": TIPOS[i], "a": String(cand[TIPOS[i]][0]), "b": String(cand[TIPOS[i]][1])}
	for i in range(TIPOS.size() - 1, -1, -1):  # redondeo: el último con peso
		if float(pesos[i]) > 0.0:
			return {"tipo": TIPOS[i], "a": String(cand[TIPOS[i]][0]), "b": String(cand[TIPOS[i]][1])}
	return {}


# ---------------------------------------------------------------- abrir, opciones y respuesta
func efectos_opcion(opcion: String, duro: bool) -> Array:
	## Efectos en los indicadores de una opción («respaldar_a», «respaldar_b», «mediar», «sacar», «pasar»): si el choque es duro, lo malo
	## pesa `duro › mult` veces más y lo bueno rinde lo mismo dividido.
	var c := cfg()
	var clave := "respaldar" if opcion.begins_with("respaldar") else opcion
	var o: Dictionary = c["opciones"][clave]
	var efs: Array = (o["efectos"] as Array).duplicate(true)
	if clave == "sacar":
		efs.append({"ind": "aprobacion", "delta": float(o["aprobacion_duro"] if duro else o["aprobacion_leve"])})
	if duro:
		var k := float(c["duro"]["mult"])
		for ef in efs:
			ef["delta"] = snappedf(float(ef["delta"]) * (k if float(ef["delta"]) < 0.0 else 1.0 / k), 0.01)
	return efs


func _abrir(_m: MotorTurno, c: Dictionary, st: Dictionary, par: Dictionary, sem: int) -> void:
	var a := String(par["a"])
	var b := String(par["b"])
	var duro := es_duro(a, b)
	var id := "chq_%d" % sem
	st["pend"] = {"id": id, "a": a, "b": b, "slot_a": _m.gabinete.slot_de(a), "slot_b": _m.gabinete.slot_de(b), "tipo": String(par["tipo"]),
		"duro": duro, "vence": sem + int(c["plazo_semanas"])}
	st["ult"] = sem
	st["n"] = int(st["n"]) + 1
	for x in [a, b]:
		var v := _m.mod.profundidad.estado_de(x, true)
		if not v.is_empty():
			v["animo"] = "molesto"
	_m.estado.registrar_accion("choque_ministros", {"fase": "abre", "tipo": String(par["tipo"]), "a": a, "b": b, "duro": duro}, true)
	_eventos.append(ChoquesTextos.evento(_m, self, st["pend"]))


func eventos_semana() -> Array[Dictionary]:
	## Avisos de la semana (choque abierto, portazos y salidas); se entregan una vez.
	var r := _eventos.duplicate()
	_eventos.clear()
	return r


func decidir(evento_id: String, idx: int) -> Dictionary:
	## Tu respuesta al choque abierto (índice en OPCIONES): aplica la opción y la registra (entrada «ext»). Mismo formato que MotorEventos.decidir.
	var pend := pendiente()
	if pend.is_empty() or String(pend["id"]) != evento_id:
		return {"ok": false, "razon": "evento_sin_decision"}
	if idx < 0 or idx >= OPCIONES.size():
		return {"ok": false, "razon": "opcion_invalida"}
	(_ref.get_ref() as MotorTurno).estado.registrar_entrada("ext", {"modulo": MODULO, "accion": "decidir", "a": evento_id, "b": str(idx)})
	return _resolver(idx)


func reproducir(ent: Dictionary) -> void:
	## Replay de una respuesta a un choque.
	var pend := pendiente()
	if String(ent["accion"]) == "decidir" and not pend.is_empty() and String(pend["id"]) == String(ent["a"]) and int(ent["b"]) < OPCIONES.size():
		_resolver(int(ent["b"]))


func _resolver(idx: int) -> Dictionary:
	var _m: MotorTurno = _ref.get_ref()
	var c := cfg()
	var st := _st()
	var pend: Dictionary = st["pend"]
	st["pend"] = {}
	var a := String(pend["a"])
	var b := String(pend["b"])
	var duro := bool(pend["duro"])
	var op := String(OPCIONES[clampi(idx, 0, OPCIONES.size() - 1)])
	var pr := _m.mod.profundidad
	var na := String(pr.ficha(a).get("nombre", a))
	var nb := String(pr.ficha(b).get("nombre", b))
	var efs := efectos_opcion(op, duro)
	_m.fx.causa_en_curso = "tu decisión en el choque de %s y %s" % [na, nb]
	for ef in efs:
		_m.fx.aplicar_efecto(ef, 1.0, "")
	_m.fx.causa_en_curso = ""
	var mult := float(c["duro"]["mult"]) if duro else 1.0
	var renuncia := {}
	match op:
		"respaldar_a", "respaldar_b":
			var gana := a if op == "respaldar_a" else b
			var pierde := b if op == "respaldar_a" else a
			pr.hecho(gana, "choque_ganado", nb if gana == a else na)
			pr.hecho(pierde, "choque_perdido", na if gana == a else nb)
			_satisfaccion(_m, pierde, float(c["opciones"]["respaldar"]["satisfaccion_perdedor"]) * mult)
			if duro and float(pr.estado_de(pierde).get("lealtad", 100.0)) <= float(c["opciones"]["respaldar"]["portazo_lealtad"]):
				renuncia = _sacar(_m, pierde, false)
				if not renuncia.is_empty():
					_eventos.append(ChoquesTextos.portazo(_m, pierde, String(pend["slot_a"] if pierde == a else pend["slot_b"]), renuncia))
		"mediar":
			pr.hecho(a, "choque_mediado", nb)
			pr.hecho(b, "choque_mediado", na)
			_satisfaccion(_m, a, float(c["opciones"]["mediar"]["satisfaccion"]) / mult)
			_satisfaccion(_m, b, float(c["opciones"]["mediar"]["satisfaccion"]) / mult)
		"sacar":
			_satisfaccion(_m, a, float(c["opciones"]["sacar"]["satisfaccion"]) * mult)
			_satisfaccion(_m, b, float(c["opciones"]["sacar"]["satisfaccion"]) * mult)
			renuncia = _sacar(_m, a, true)
			var r2 := _sacar(_m, b, true)
			if renuncia.is_empty():
				renuncia = r2
			_eventos.append(ChoquesTextos.sacados(_m, pend, na, nb))
		"pasar":
			pr.hecho(a, "choque_ignorado", nb)
			pr.hecho(b, "choque_ignorado", na)
			if duro:
				_m.estado.registrar_accion("choque_sin_respuesta", {"a": a, "b": b}, true)  # golpe para la crisis de gabinete
	_m.estado.registrar_accion("choque_ministros", {"fase": "cierra", "opcion": op, "tipo": pend["tipo"], "a": a, "b": b, "duro": duro}, true)
	if not renuncia.is_empty():
		_m.mazo.refiltrar_mano()
	return {"ok": true, "renuncia": renuncia, "efectos": efs, "salio_mal": false, "efectos_riesgo": [], "futuro": 0, "congreso": false, "rapida": []}


func _satisfaccion(_m: MotorTurno, id: String, delta: float) -> void:
	## Cambia la satisfacción del aliado de la coalición al que responde el ministro (no la de tu propio partido).
	var pid := partido_de(id)
	if _m.estado.coalicion.has(pid) and not bool(_m.estado.coalicion[pid].get("propio", false)):
		_m.estado.coalicion[pid]["satisfaccion"] = clampf(float(_m.estado.coalicion[pid]["satisfaccion"]) + delta, 0.0, 100.0)


func _sacar(_m: MotorTurno, id: String, despedido: bool) -> Dictionary:
	## Sale del gabinete (renuncia de un portazo o lo sacas tú): asume el mejor candidato restante (MotorGabinete.revisar_renuncia).
	if not _m.estado.gabinete.has(id):
		return {}
	_m.mod.profundidad.salida(id, despedido)
	return _m.gabinete.revisar_renuncia(_m.gabinete.slot_de(id), true)
