class_name FaccionesPartido
extends RefCounted
## Facciones de tu partido (ronda 16, 22-dic-2026; dueño: «tambien profunidzar en mecanicas»). Tu bancada ya no vota en bloque: tus
## diputados y senadores se reparten en tres facciones (doctrinaria, pragmática y territorial), cada una con su líder ficticio, su peso
## en escaños y una lealtad 0..100 que cada semana de gobierno se mueve con lo que haces:
## - doctrinaria: las cartas de las categorías del núcleo de tu ideología (izquierda o derecha según tu eje económico) la suben y las del
##   núcleo contrario la bajan; le molestan los socios de coalición lejanos y lo que hagas con el Banco Central (presión o ancla).
## - pragmática: leyes aprobadas y aprobación alta la suben; leyes rechazadas, aprobación baja y ministerios cedidos a socios la bajan.
## - territorial: giras regionales, obras inauguradas y cartas regionales (descentralización, obras, transportes, vivienda) la suben.
## Bajo `umbral_discolos`, parte de sus escaños se vuelven díscolos: dejan de contarse como tuyos en el Congreso (MotorLegal._bases y
## composicion) y pasan a ser votos que hay que ganar como los demás. Bajo `quiebre.umbral` por `semanas_bajo` semanas, la facción rompe:
## todos sus escaños son díscolos por `duracion` semanas, cae la cohesión y es noticia (prensa y rival).
## Decisiones (entradas «ext», módulo «facc»): escuchar (movimientos), un cargo para su líder (capital; celos en las otras), disciplinar
## (cohesión; menos díscolos unas semanas a costa de lealtad) y reconciliar tras un quiebre (capital). Cada facción pide algo cada tanto
## (demanda con plazo): cumplirla sube su lealtad y dejarla vencer la baja.
## Estado: estado.extra["facc"] = {ciclo, cur, d: [díscolos diputados, senadores], f: [{l, bajo, q, esc, car, dis, temor, dem, ok, mal}]}.
## Sin azar. Cifras en leyes.json › facciones; textos en lineas_personajes.json › facciones.

const MODULO := "facc"
const CLAVE := "facc"
const IDS := ["doctrinaria", "pragmatica", "territorial"]
const ACCIONES := ["escuchar", "cargo", "disciplinar", "reconciliar"]
const _NADA := {}

var _ref: WeakRef


func _init(p_motor: MotorTurno) -> void:
	_ref = weakref(p_motor)


func cfg() -> Dictionary:
	## Sección leyes.json › facciones ({} si no existe: el módulo queda apagado).
	return (_ref.get_ref() as MotorTurno).catalogo_leyes.get("facciones", _NADA)


func activo() -> bool:
	## ¿Hay facciones en esta partida? Solo en gobierno, con el módulo encendido y escaños propios en un Congreso que funcione (en una época sin Congreso, como la Colonia o el régimen militar, no hay bancada que se divida).
	var _m: MotorTurno = _ref.get_ref()
	var c := cfg()
	if c.is_empty() or not bool(c.get("activo", false)) or _m.estado.etapa != "gobierno" or EscenarioCamaras.sin_congreso(_m.catalogo_leyes):
		return false
	var s := escanos_propios(_m.estado, _m.catalogo_leyes)
	return s[0] + s[1] > 0


static func escanos_propios(e: EstadoSimulacion, leyes: Dictionary) -> PackedInt32Array:
	## Escaños de tu propio partido [diputados, senadores], sin los socios del pacto ni de la coalición.
	var electo: Dictionary = e.extra.get("congreso", _NADA)
	if not electo.is_empty():
		return PackedInt32Array([int(electo["diputados"]), int(electo["senadores"])])
	var h: Dictionary = leyes["hemiciclo"]
	var sen := int(e.partido.get("escanos_propios", leyes["congreso"]["escanos_propios_defecto"]))
	return PackedInt32Array([roundi(float(sen) * float(h["total_diputados"]) / float(h["total_senadores"])), sen])


static func discolos(e: EstadoSimulacion, camara: int) -> int:
	## Díscolos de tu bancada en una cámara (0 diputados, 1 senadores) que hoy no se cuentan como tuyos (MotorLegal); 0 fuera del gobierno.
	var st: Dictionary = e.extra.get(CLAVE, _NADA)
	if st.is_empty() or e.etapa != "gobierno" or int(st["ciclo"]) != e.ciclo:
		return 0
	return int(st["d"][camara])


func estado() -> Dictionary:
	## Estado del módulo (solo lectura: {} si aún no empezó).
	return (_ref.get_ref() as MotorTurno).estado.extra.get(CLAVE, _NADA)


func _st() -> Dictionary:
	var _m: MotorTurno = _ref.get_ref()
	var e := _m.estado
	var st: Dictionary = e.extra.get(CLAVE, _NADA)
	if st.is_empty() or int(st["ciclo"]) != e.ciclo:  # gobierno nuevo: todas parten con la lealtad inicial
		var fs: Array = []
		for _i in range(IDS.size()):
			fs.append({"l": float(cfg()["lealtad_inicial"]), "bajo": 0, "q": 0, "esc": -1000, "car": -1000, "dis": -1000, "temor": 0, "dem": {}, "ok": 0, "mal": 0})
		st = {"ciclo": e.ciclo, "cur": e.registro_acciones.size(), "d": [0, 0], "f": fs}
		e.extra[CLAVE] = st
	return st


func lado() -> String:
	## Núcleo ideológico de tu partido para la facción doctrinaria: «izquierda» (eje económico < 0) o «derecha».
	return "izquierda" if float((_ref.get_ref() as MotorTurno).estado.partido.get("eje_eco", 0.0)) < 0.0 else "derecha"


func gustos(i: int) -> Dictionary:
	## Categorías de cartas que suben ({gusta}) o bajan ({disgusta}) la lealtad de la facción `i`.
	var c := cfg()
	match IDS[i]:
		"doctrinaria":
			return c["categorias"][lado()]
		"territorial":
			return c["categorias"]["territorial"]
	return c["categorias"]["pragmatica"]


func escanos(i: int) -> PackedInt32Array:
	## Escaños de la facción `i` [diputados, senadores] (su peso sobre tus escaños propios; la última se queda con el resto).
	var _m: MotorTurno = _ref.get_ref()
	return _escanos_de(i, escanos_propios(_m.estado, _m.catalogo_leyes), cfg()["pesos"])


static func _escanos_de(i: int, s: PackedInt32Array, w: Array) -> PackedInt32Array:
	var res := PackedInt32Array([0, 0])
	for k in range(2):
		var a := roundi(float(s[k]) * float(w[0]))
		var b := mini(s[k] - a, roundi(float(s[k]) * float(w[1])))
		res[k] = a if i == 0 else (b if i == 1 else maxi(0, s[k] - a - b))
	return res


func discolos_de(i: int) -> PackedInt32Array:
	## Díscolos de la facción `i` hoy [diputados, senadores]: crecen a medida que su lealtad baja del umbral (todos si rompió).
	var st := estado()
	if st.is_empty():
		return PackedInt32Array([0, 0])
	return _discolos(st["f"][i], cfg(), escanos(i), (_ref.get_ref() as MotorTurno).eventos.semana_abs())


static func _discolos(f: Dictionary, c: Dictionary, e: PackedInt32Array, sem: int) -> PackedInt32Array:
	if int(f["q"]) > sem:
		return e
	var u := float(c["umbral_discolos"])
	var frac := clampf((u - float(f["l"])) / u, 0.0, 1.0) * float(c["fraccion_max_discolos"])
	if int(f["temor"]) > sem:
		frac *= float(c["acciones"]["disciplinar"]["factor_temor"])
	return PackedInt32Array([roundi(float(e[0]) * frac), roundi(float(e[1]) * frac)])


func _recalcular(st: Dictionary, s: PackedInt32Array = PackedInt32Array(), sem: int = -1) -> void:
	## = discolos_de de las tres facciones, sumados (la configuración, los escaños propios `s` y la semana `sem` se leen una vez; los da
	## amanecer si ya los tiene). Mismas cuentas que _escanos_de y _discolos, sin armar un arreglo por facción.
	var _m: MotorTurno = _ref.get_ref()
	var c := cfg()
	if s.is_empty():
		s = escanos_propios(_m.estado, _m.catalogo_leyes)
	if sem < 0:
		sem = _m.eventos.semana_abs()
	var w: Array = c["pesos"]
	var u := float(c["umbral_discolos"])
	var fmax := float(c["fraccion_max_discolos"])
	var ftemor := float(c["acciones"]["disciplinar"]["factor_temor"])
	var w0 := float(w[0])
	var w1 := float(w[1])
	var sd := s[0]  # diputados y senadores propios; a y b: los de las dos primeras facciones (= _escanos_de)
	var ss := s[1]
	var ad := roundi(float(sd) * w0)
	var bd := mini(sd - ad, roundi(float(sd) * w1))
	var a_s := roundi(float(ss) * w0)
	var bs := mini(ss - a_s, roundi(float(ss) * w1))
	var fs: Array = st["f"]
	var dd := 0
	var ds := 0
	for i in range(IDS.size()):
		var f: Dictionary = fs[i]
		var ed := ad if i == 0 else (bd if i == 1 else maxi(0, sd - ad - bd))
		var es := a_s if i == 0 else (bs if i == 1 else maxi(0, ss - a_s - bs))
		if int(f["q"]) > sem:
			dd += ed
			ds += es
			continue
		var frac := clampf((u - float(f["l"])) / u, 0.0, 1.0) * fmax
		if int(f["temor"]) > sem:
			frac *= ftemor
		dd += roundi(float(ed) * frac)
		ds += roundi(float(es) * frac)
	st["d"] = [dd, ds]


func lista() -> Array[Dictionary]:
	## Para la interfaz: [{id, l, escanos, discolos, quiebre, temor, dem, gusta, disgusta, puede: {accion: razon}}] (solo lectura).
	var res: Array[Dictionary] = []
	var st := estado()
	if st.is_empty():
		return res
	var sem := (_ref.get_ref() as MotorTurno).eventos.semana_abs()
	for i in range(IDS.size()):
		var f: Dictionary = st["f"][i]
		var g := gustos(i)
		var puede := {}
		for a in ACCIONES:
			puede[a] = String(verificar(IDS[i], a).get("razon", ""))
		res.append({"id": IDS[i], "l": float(f["l"]), "escanos": escanos(i), "discolos": discolos_de(i), "quiebre": maxi(0, int(f["q"]) - sem),
			"temor": maxi(0, int(f["temor"]) - sem), "dem": f["dem"], "gusta": g.get("gusta", []), "disgusta": g.get("disgusta", []), "puede": puede})
	return res


func total_discolos() -> PackedInt32Array:
	## Díscolos de toda tu bancada [diputados, senadores] (lo que hoy resta MotorLegal).
	var st := estado()
	return PackedInt32Array([int(st["d"][0]), int(st["d"][1])]) if not st.is_empty() else PackedInt32Array([0, 0])


# ---------------------------------------------------------------- decisiones
func verificar(id: String, accion: String) -> Dictionary:
	## ¿Se puede hacer `accion` con la facción `id` ahora? {ok, razon}.
	var _m: MotorTurno = _ref.get_ref()
	var i := IDS.find(id)
	if not activo() or i < 0 or not ACCIONES.has(accion):
		return {"ok": false, "razon": "faccion_no_disponible"}
	var st := estado()
	if st.is_empty() or int(st["ciclo"]) != _m.estado.ciclo:
		return {"ok": false, "razon": "faccion_no_disponible"}
	var f: Dictionary = st["f"][i]
	var a: Dictionary = cfg()["acciones"][accion]
	var sem := _m.eventos.semana_abs()
	var rota := int(f["q"]) > sem
	if accion == "reconciliar":
		if not rota:
			return {"ok": false, "razon": "faccion_sin_quiebre"}
	elif rota:
		return {"ok": false, "razon": "faccion_rota"}
	var ult := {"escuchar": "esc", "cargo": "car", "disciplinar": "dis"}
	if ult.has(accion) and sem - int(f[ult[accion]]) < int(a["enfriamiento"]):
		return {"ok": false, "razon": "faccion_reciente", "semanas": int(a["enfriamiento"]) - (sem - int(f[ult[accion]]))}
	if int(a.get("movimientos", 0)) > _m.estado.pa_actual:
		return {"ok": false, "razon": "pa_insuficiente"}
	if float(a.get("capital", 0.0)) > _m.estado.ind("capital"):
		return {"ok": false, "razon": "capital_insuficiente"}
	return {"ok": true}


func decidir(id: String, accion: String) -> Dictionary:
	## Escuchar, dar un cargo, disciplinar o reconciliar (entrada «ext»). {ok, razon, lealtad}.
	var v := verificar(id, accion)
	if not bool(v["ok"]):
		return v
	(_ref.get_ref() as MotorTurno).estado.registrar_entrada("ext", {"modulo": MODULO, "accion": accion, "a": id, "b": ""})
	return _aplicar(IDS.find(id), accion)


func reproducir(ent: Dictionary) -> void:
	## Replay de una entrada «ext» del módulo.
	if bool(verificar(String(ent["a"]), String(ent["accion"]))["ok"]):
		_aplicar(IDS.find(String(ent["a"])), String(ent["accion"]))


func _aplicar(i: int, accion: String) -> Dictionary:
	var _m: MotorTurno = _ref.get_ref()
	var st := _st()
	var f: Dictionary = st["f"][i]
	var a: Dictionary = cfg()["acciones"][accion]
	var sem := _m.eventos.semana_abs()
	var causa := String(cfg()["texto_motivo"])
	_m.estado.pa_actual -= int(a.get("movimientos", 0))
	if a.has("capital"):
		_m.fx.sumar_ind("capital", -float(a["capital"]), causa)
	if a.has("cohesion"):
		_m.fx.sumar_ind("cohesion", float(a["cohesion"]), causa)
	match accion:
		"escuchar":
			f["esc"] = sem
			_lealtad(f, float(a["lealtad"]))
		"cargo":
			f["car"] = sem
			_lealtad(f, float(a["lealtad"]))
			for j in range(IDS.size()):
				if j != i:
					_lealtad(st["f"][j], float(a["celos"]))
		"disciplinar":
			f["dis"] = sem
			f["temor"] = sem + int(a["semanas_temor"])
			_lealtad(f, float(a["lealtad"]))
		"reconciliar":
			f["q"] = 0
			f["bajo"] = 0
			f["l"] = float(a["lealtad"])
	_recalcular(st)
	_m.estado.registrar_accion("faccion", {"fase": accion, "f": IDS[i], "l": roundi(float(f["l"]))}, true)
	return {"ok": true, "lealtad": float(f["l"])}


static func _lealtad(f: Dictionary, delta: float) -> void:
	f["l"] = clampf(float(f["l"]) + delta, 0.0, 100.0)


# ---------------------------------------------------------------- semana
func amanecer() -> void:
	## Cada semana de gobierno: lee lo nuevo del registro, mueve la lealtad de cada facción, revisa demandas y quiebres y recalcula los díscolos.
	var _m: MotorTurno = _ref.get_ref()  # = activo() y la semana mínima, con la configuración y los escaños leídos una vez
	var c := cfg()
	var e := _m.estado
	if c.is_empty() or not bool(c.get("activo", false)) or e.etapa != "gobierno" or EscenarioCamaras.sin_congreso(_m.catalogo_leyes):
		return
	var s := escanos_propios(e, _m.catalogo_leyes)
	if s[0] + s[1] <= 0 or e.turno_actual < int(c["semana_minima"]):
		return
	var st := _st()
	var sem := e.dias_carrera / e.dias_por_turno + e.turno_actual  # = semana_abs()
	var d0 := 0.0  # cambio de lealtad de la doctrinaria, la pragmática y la territorial
	var d1 := 0.0
	var d2 := 0.0
	var hechos := _leer(_m, st)
	var ef: Dictionary = c["efectos"]
	var cats: Dictionary = hechos["cats"]
	if not cats.is_empty():
		var cg: Dictionary = c["categorias"]  # = gustos(i) de cada facción
		d0 = _por_cartas(cg[lado()], cats, ef)
		d1 = _por_cartas(cg["pragmatica"], cats, ef)
		d2 = _por_cartas(cg["territorial"], cats, ef)
	d1 += float(ef["ley_aprobada"]) * float(hechos["aprobadas"]) + float(ef["ley_rechazada"]) * float(hechos["rechazadas"])
	d1 += clampf((e.ind("aprobacion") - EquilibrioAprobacion.umbral(_m.catalogo_leyes, ef["aprobacion_rel"])) * float(ef["aprobacion_por_punto"]), -float(ef["aprobacion_tope"]), float(ef["aprobacion_tope"]))
	d2 += float(ef["gira_semana"]) * float(hechos["gira"]) + float(ef["obra_terminada"]) * float(hechos["obras"])
	var lejanos := 0
	var cedidos := 0
	var co := _m.coalicion
	var lejana := float(ef["afinidad_lejana"])
	for pid in e.coalicion:
		var cc: Dictionary = e.coalicion[pid]
		if cc.get("propio", false) or not co.partidos.has(pid):
			continue
		cedidos += (cc["ministros"] as Array).size()
		if co.afinidad(String(pid)) < lejana:
			lejanos += 1
	d0 += float(ef["socio_lejano"]) * float(lejanos) + float(hechos["bc_doctrina"])
	d1 += float(ef["cuota_socio"]) * float(cedidos)
	var tope := float(ef["tope_semana"])
	var q: Dictionary = c["quiebre"]
	var base := float(c["base"])
	var rev := float(c["reversion"])
	var umbral := float(q["umbral"])
	var dm: Dictionary = c["demandas"]
	var fs: Array = st["f"]
	for i in range(IDS.size()):
		var f: Dictionary = fs[i]
		var l := float(f["l"])
		var d := clampf(d0 if i == 0 else (d1 if i == 1 else d2), -tope, tope) + (base - l) * rev
		l = clampf(l + (d + _demanda(_m, i, f, hechos, sem, dm)), 0.0, 100.0)  # = _lealtad (la demanda no toca la lealtad: solo la devuelve)
		var roto := int(f["q"])
		if roto > 0 and roto <= sem:  # el quiebre terminó: vuelve con una lealtad baja
			f["q"] = 0
			roto = 0
			l = float(q["lealtad_tras"])
		f["l"] = l
		if roto == 0:
			f["bajo"] = int(f["bajo"]) + 1 if l < umbral else 0
			if int(f["bajo"]) >= int(q["semanas_bajo"]):
				_quebrar(_m, i, f, sem)
	_recalcular(st, s, sem)


static func _por_cartas(g: Dictionary, cats: Dictionary, ef: Dictionary) -> float:
	## Lo que mueven las cartas de la semana (`cats`: categoría -> cuántas) a una facción con esos gustos.
	var gusta: Array = g["gusta"]
	var disgusta: Variant = g.get("disgusta")
	var d := 0.0
	for cat in cats:
		if gusta.has(cat):
			d += float(ef["carta_gusta"]) * float(cats[cat])
		elif disgusta != null and (disgusta as Array).has(cat):
			d += float(ef["carta_disgusta"]) * float(cats[cat])
	return d


func _leer(_m: MotorTurno, st: Dictionary) -> Dictionary:
	## Lo nuevo del registro desde la lectura anterior: cartas por categoría, leyes aprobadas y rechazadas, semanas de gira, obras y Banco Central.
	var reg := _m.estado.registro_acciones
	var desde := int(st["cur"])
	if desde > reg.size():
		desde = 0
	st["cur"] = reg.size()
	var ix := _m.mod.reg_idx.al_dia(reg)
	var cats := {}
	var si := 0
	var no := 0
	var gira := 0
	var obras := 0
	var bcd := 0.0
	var pos: Array = ix.de("carta")
	if not pos.is_empty() and pos[-1] >= desde:  # sin nada nuevo de ese tipo (lo común) no se busca desde dónde leer
		var cpi := _m._cartas_por_id
		for k in range(IndiceRegistro.desde_pos(pos, desde), pos.size()):
			var cat := String(cpi.get(String(reg[pos[k]]["detalle"]["id"]), _NADA).get("categoria", ""))
			cats[cat] = int(cats.get(cat, 0)) + 1
	pos = ix.de("votacion")
	if not pos.is_empty() and pos[-1] >= desde:
		for k in range(IndiceRegistro.desde_pos(pos, desde), pos.size()):
			if bool(reg[pos[k]]["detalle"].get("aprobada", false)): si += 1
			else: no += 1
	pos = ix.de("gira")
	if not pos.is_empty() and pos[-1] >= desde:
		for k in range(IndiceRegistro.desde_pos(pos, desde), pos.size()):
			if String(reg[pos[k]]["detalle"].get("fase", "")) == "semana": gira += 1
	pos = ix.de("obra_terminada")
	if not pos.is_empty() and pos[-1] >= desde:
		obras = pos.size() - IndiceRegistro.desde_pos(pos, desde)
	pos = ix.de("banco_central")
	if not pos.is_empty() and pos[-1] >= desde:
		var bc: Dictionary = cfg()["banco_central"]
		for k in range(IndiceRegistro.desde_pos(pos, desde), pos.size()):
			var acc := String(reg[pos[k]]["detalle"].get("fase", "")) + "_" + lado()
			if bc.has(acc): bcd += float(bc[acc])
	return {"cats": cats, "aprobadas": si, "rechazadas": no, "gira": gira, "obras": obras, "bc_doctrina": bcd}


func _demanda(_m: MotorTurno, i: int, f: Dictionary, h: Dictionary, sem: int, dm: Dictionary) -> float:
	## Revisa la demanda abierta de la facción (cumplida o vencida) y, si le toca, abre otra. Devuelve el cambio de lealtad.
	var dem: Dictionary = f["dem"]
	if not dem.is_empty():
		var hecho := false
		match String(dem["t"]):
			"carta":
				hecho = int(h["cats"].get(String(dem["cat"]), 0)) > 0
			"ley":
				hecho = int(h["aprobadas"]) > 0
			"region":
				hecho = int(h["gira"]) + int(h["obras"]) > 0
		if hecho or sem > int(dem["hasta"]):
			f["dem"] = {}
			f["ok" if hecho else "mal"] = int(f["ok" if hecho else "mal"]) + 1
			_m.estado.registrar_accion("faccion", {"fase": "demanda_cumplida" if hecho else "demanda_vencida", "f": IDS[i], "t": dem["t"]}, true)
			return float(dm["cumplida"] if hecho else dm["vencida"])
		return 0.0
	if int(f["q"]) > sem or (sem + int(dm["desfase"]) * i) % int(dm["cada"]) != 0:
		return 0.0
	var tipo := "carta" if IDS[i] == "doctrinaria" else ("ley" if IDS[i] == "pragmatica" else "region")
	var nueva := {"t": tipo, "desde": sem, "hasta": sem + int(dm["plazo"])}
	if tipo == "carta":
		var g: Array = gustos(i)["gusta"]
		nueva["cat"] = String(g[(sem / int(dm["cada"])) % g.size()])
	f["dem"] = nueva
	_m.estado.registrar_accion("faccion", {"fase": "demanda", "f": IDS[i], "t": tipo, "cat": nueva.get("cat", "")}, true)
	return 0.0


func _quebrar(_m: MotorTurno, i: int, f: Dictionary, sem: int) -> void:
	## La facción rompe: todos sus escaños son díscolos por un tiempo, cae la cohesión y la satisfacción de tu partido; es noticia.
	var q: Dictionary = cfg()["quiebre"]
	f["q"] = sem + int(q["duracion"])
	f["bajo"] = 0
	f["dem"] = {}
	f["temor"] = 0
	_m.fx.sumar_ind("cohesion", float(q["cohesion"]), String(cfg()["texto_motivo"]))
	for pid in _m.estado.coalicion:
		if bool(_m.estado.coalicion[pid].get("propio", false)):
			_m.estado.coalicion[pid]["satisfaccion"] = clampf(float(_m.estado.coalicion[pid]["satisfaccion"]) + float(q["satisfaccion"]), 0.0, 100.0)
	_m.estado.registrar_accion("faccion", {"fase": "quiebre", "f": IDS[i], "prensa": "ruptura_coalicion", "ref": nombre(i, true)}, true)


func nombre(i: int, es: bool = false) -> String:
	## Nombre de la facción `i` (texto de data/lineas_personajes.json › facciones › nombres; `es`: el original, para el registro).
	return String((FichasPersonajes.lineas_es() if es else FichasPersonajes.lineas()).get("facciones", _NADA).get("nombres", _NADA).get(IDS[i], IDS[i]))


func lider(i: int) -> Dictionary:
	## Líder ficticio de la facción `i`: {nombre, genero}, sorteado con la semilla en leyes.json › facciones › lideres (la misma persona toda la carrera). Son de hoy: en una época anterior a 1990 (FinEpoca.antigua) el ala va sin nombre («»).
	var x: Variant = cfg()["lideres"][lado()][i]  # una partida de antes trae ahí a la persona de siempre (DatosAntes)
	return (x if x is Dictionary else x[Huella.fnv32("%d:lider:%s" % [(_ref.get_ref() as MotorTurno).estado.semilla, IDS[i]]) % (x as Array).size() if ReglasGuardado.rige((_ref.get_ref() as MotorTurno).estado, ReglasGuardado.GABINETE) else 0]).merged({"nombre": ""} if FinEpoca.antigua((_ref.get_ref() as MotorTurno)) else {}, true)
