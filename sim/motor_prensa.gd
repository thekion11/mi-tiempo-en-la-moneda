class_name MotorPrensa
extends RefCounted
## Prensa (dueño, 14-dic-2026: «Encuestas y prensa: titulares semanales que reaccionan a tus decisiones, con medios de distinta línea
## editorial»). Cada amanecer de gobierno sale una edición con lo que pasó la semana anterior: los hechos (HechosPrensa: leyes, vetos,
## escándalos, crisis, obras, impuestos, cartas…, más el cambio de aprobación, de la economía y la caja), ordenados por su peso. Cada medio
## (leyes.json › prensa › medios) elige el hecho que más le interesa y lo enmarca según su postura hacia el gobierno: sesgo propio + afinidad
## ideológica con tu partido + relación con su periodista del elenco ampliado (estado.extra["personajes"]) + simpatía por la categoría. Así
## el mismo hecho sale «a favor», «neutral» o «en contra» según quién lo cuente. Cada `columna_cada` semanas un periodista firma una columna.
## Los medios hostiles con mala relación amplifican las malas noticias: restan un poco de aprobación, con tope semanal. Después publican las
## encuestadoras (Encuestadoras). Sin azar del motor: lo que varía sale de Huella.fnv32 de la semilla y la semana; el replay da lo mismo.
## Estado: estado.extra["prensa"] = {cursor, ciclo, foto: {apr, fiscal, eco: {id: x}}, cats: [{categoría: n} por semana], ediciones: [{semana,
## turno, ciclo, hechos, posturas: {medio: x}, columna, efecto}]}; los titulares se derivan de cada edición (titulares()).
## Los textos (titulares, columnas, nombres) los arma TextosPrensa desde data/prensa.json: aquí solo quedan claves y referencias.

var _ref: WeakRef
var encuestas: Encuestadoras
var m: MotorTurno:
	get:
		return _ref.get_ref() as MotorTurno


func _init(p_motor: MotorTurno) -> void:
	_ref = weakref(p_motor)
	encuestas = Encuestadoras.new(p_motor)


var _cfg_c: Dictionary = {}


func cfg() -> Dictionary:
	## Sección leyes.json › prensa ({} si no existe: la prensa queda apagada).
	if _cfg_c.is_empty():
		_cfg_c = (_ref.get_ref() as MotorTurno).catalogo_leyes.get("prensa", {})
	return _cfg_c


func activa() -> bool:
	## ¿Hay prensa? (sección encendida en leyes.json y etapa de gobierno).
	var c := cfg()
	return not c.is_empty() and bool(c["activo"]) and (_ref.get_ref() as MotorTurno).estado.etapa == "gobierno"


func _st() -> Dictionary:
	var e := (_ref.get_ref() as MotorTurno).estado
	if not e.extra.has("prensa"):
		e.extra["prensa"] = {"cursor": 0, "ciclo": 0, "foto": {}, "cats": [], "ediciones": []}
	return e.extra["prensa"]


func ediciones() -> Array:
	## Ediciones publicadas, de la más antigua a la más reciente (solo lectura): [{semana, turno, ciclo, hechos, posturas, columna, efecto}].
	return (_ref.get_ref() as MotorTurno).estado.extra.get("prensa", {}).get("ediciones", [])


func ultima() -> Dictionary:
	## Edición más reciente ({} si aún no hay).
	var ed := ediciones()
	return ed.back() if not ed.is_empty() else {}


func medio(id: String) -> Dictionary:
	## Ficha numérica de un medio (leyes.json › prensa › medios); {} si no existe.
	for x in cfg().get("medios", []):
		if String(x["id"]) == id:
			return x
	return {}


func relacion(personaje: String) -> float:
	## Relación del periodista con el jugador (0 a 100); la neutra si no hay profundidad de personajes o el medio no tiene periodista.
	var _m: MotorTurno = _ref.get_ref()
	if personaje == "" or not _m.mod.profundidad.activo():
		return float(cfg()["relacion_neutra"])
	return _m.mod.profundidad.relacion(personaje)


var _af: Dictionary = {}  # medio -> sesgo + peso × afinidad ideológica con tu partido (caché; no es estado)
var _rel := 0.0  # relación con el periodista leída en la última postura()
var _rels: Dictionary = {}  # medio -> relación con su periodista en la edición recién armada (la usa _influir)
var _af_de: Variant = null


func postura(md: Dictionary) -> float:
	## Postura del medio hacia el gobierno (negativa = hostil): sesgo + afinidad ideológica con tu partido + relación con su periodista.
	var c := cfg()
	var p := _sesgo_afinidad(md)
	var per := String(md.get("personaje", ""))
	_rel = float(c["relacion_neutra"])
	if per != "":
		_rel = _relacion_viva(per)
		p += float(c["peso_relacion"]) * (_rel - float(c["relacion_neutra"])) / float(c["relacion_neutra"])
	return p


func _sesgo_afinidad(md: Dictionary) -> float:
	## Sesgo + peso × afinidad ideológica del medio con tu partido (solo cambia con el partido: se calcula una vez por medio).
	var _m: MotorTurno = _ref.get_ref()
	if not is_same(_af_de, _m.estado.partido):
		_af_de = _m.estado.partido
		_af = {}
	var pv: Variant = _af.get(md["id"])
	if pv == null:
		var af := FichasPersonajes.afinidad({"eco": md["eco"], "inst": md["inst"]}, _m.estado.partido, float(_m.catalogo_leyes["gabinete"]["identidad"]["distancia_max"]))
		pv = float(md["sesgo"]) + float(cfg()["peso_afinidad"]) * (af * 2.0 - 1.0)
		_af[md["id"]] = pv
	return pv


func _relacion_viva(per: String) -> float:
	## = relacion(per), en línea: el estado vivo del periodista si ya existe; la neutra sin profundidad de personajes.
	var prof := (_ref.get_ref() as MotorTurno).mod.profundidad
	if not prof.activo():
		return float(cfg()["relacion_neutra"])
	var stv: Variant = prof._todos().get(per)
	return float((stv as Dictionary).get("relacion", 0.0)) if stv != null else prof.relacion(per)


func tono(md: Dictionary, h: Dictionary, p: float) -> String:
	## Encuadre de un hecho en un medio: «favorable», «neutral» u «hostil» (valencia del hecho + postura + simpatía por su categoría).
	var c := cfg()
	var s := float(c["hechos"][h["tipo"]]["valencia"]) + p + float(md["simpatias"].get(String(h["cat"]), 0.0))
	if s >= float(c["umbral_favorable"]):
		return "favorable"
	if s <= float(c["umbral_hostil"]):
		return "hostil"
	return "neutral"


func amanecer() -> void:
	## Edición de la semana, influencia de la prensa hostil y encuestas. Una sola vez por semana de gobierno.
	var _m: MotorTurno = _ref.get_ref()
	if not activa():
		return
	var st := _st()
	var sem := _m.eventos.semana_abs()
	var eds: Array = st["ediciones"]
	if not eds.is_empty() and int(eds.back()["semana"]) == sem:
		return
	if not _nat_visto:  # ruta nativa (sim/nativo.gd): se decide una vez por motor
		_nat_visto = true
		_nat = Nativo.crear("NucleoPrensa")
		if _nat != null and not _configurar_nativo():
			_nat = null  # datos que la ruta nativa no conoce: sigue la de GDScript
	if _nat != null:
		_amanecer_nativo(st, sem)
		return
	var reg_n := _m.estado.registro_acciones.size()
	if int(st["cursor"]) > reg_n:
		st["cursor"] = 0  # el registro se reinició (periodo nuevo)
	var cats := {}
	var hechos: Array[Dictionary] = []
	var f := _foto()  # la situación de hoy: se compara con la de la semana pasada y queda guardada para la próxima
	if int(st["ciclo"]) != _m.estado.ciclo:
		st["ciclo"] = _m.estado.ciclo
		st["cats"] = []
		hechos.append(HechosPrensa._hecho("asume", "@asume"))
	else:
		hechos = HechosPrensa.leer(_m, int(st["cursor"]), cats)
		_hechos_foto(hechos, st["foto"], f)
	st["cursor"] = reg_n
	var lc: Array = st["cats"]
	lc.append(cats)
	while lc.size() > int(_m.catalogo_leyes["prensa"]["temas_semanas_cartas"]):
		lc.pop_front()
	var ed := _edicion(sem, hechos)
	eds.append(ed)
	while eds.size() > int(cfg()["historial_ediciones"]):
		eds.pop_front()
	_influir(ed)
	st["foto"] = f
	encuestas.publicar(sem)


var _nat: Object = null  # NucleoPrensa (C++) o null: ruta GDScript
var _nat_visto := false
var _nat_pv := PackedFloat64Array()
var _nat_pv_de: Variant = null
var _nat_pers: Array[String] = []  # periodista de cada medio, en el orden de leyes.json ("" = sin periodista)
const _NADA := {}


func _configurar_nativo() -> bool:
	## Pasa a C++ la configuración (leyes.json › prensa), los indicadores económicos que existen y sus valores iniciales (una vez).
	## Falso si los datos traen algo que la ruta nativa no sabe tratar (entonces se usa la de GDScript).
	var _m: MotorTurno = _ref.get_ref()
	var ids: Array = []
	for id in cfg()["economia"]:
		if _m.economia.tiene(String(id)):
			ids.append(id)
	var ini := {}
	for ind in _m.catalogo_leyes["economia"]["indicadores"]:
		ini[String(ind["id"])] = float(ind["inicial"])
	if not bool(_nat.configurar(cfg(), ids, ini, _m.catalogo_leyes)):
		return false
	for md in cfg()["medios"]:
		_nat_pers.append(String(md.get("personaje", "")))
	encuestas.nat = _nat
	return true


func _amanecer_nativo(st: Dictionary, sem: int) -> void:
	## = el resto de amanecer() en C++ (NucleoPrensa.amanecer): mismos hechos, edición, influencia y encuestas, con el mismo resultado.
	var _m: MotorTurno = _ref.get_ref()
	var c := cfg()
	if not is_same(_nat_pv_de, _m.estado.partido):
		_nat_pv_de = _m.estado.partido
		_nat_pv = PackedFloat64Array()
		for md in c["medios"]:
			_nat_pv.append(_sesgo_afinidad(md))
	var neutra := float(c["relacion_neutra"])
	var rels := PackedFloat64Array()
	var prof := _m.mod.profundidad
	var activo := prof.activo()  # = _relacion_viva() de cada periodista, en una pasada
	var todos: Dictionary = prof._todos() if activo else _NADA
	for per: String in _nat_pers:
		if per == "" or not activo:
			rels.append(neutra)
		else:
			var stv: Variant = todos.get(per)
			rels.append(float((stv as Dictionary).get("relacion", 0.0)) if stv != null else prof.relacion(per))
	var mundo := _m.mod.mundo
	if mundo._por_iso.is_empty():
		mundo.pais("")  # arma su índice por código (solo caché)
	var e := _m.estado
	var tot: float = _nat.amanecer(st, e.registro_acciones, sem, e.turno_actual, e.ciclo, e.semilla, e.indicadores, _m.economia.valores(), _nat_pv, rels,
		[_m._cartas_por_id, _m.catalogo_ministros, _m.coalicion.partidos, _m.eventos._por_id, mundo._por_iso])
	if tot > 0.0:
		_m.fx.sumar_ind("aprobacion", -tot, String(c["influencia"]["texto_motivo"]))
	encuestas.publicar(sem)


func _foto() -> Dictionary:
	var _m: MotorTurno = _ref.get_ref()
	var eco := {}
	var vals := _m.economia.valores()  # = economia.valor(id), leídos del mismo diccionario
	for id in cfg()["economia"]:
		if _m.economia.tiene(String(id)):
			eco[id] = float(vals.get(String(id), 0.0))
	return {"apr": _m.estado.ind("aprobacion"), "fiscal": _m.estado.ind("fiscal"), "eco": eco}


func _hechos_foto(hechos: Array[Dictionary], f: Dictionary, hoy: Dictionary) -> void:
	## Hechos que salen de comparar con la semana anterior: aprobación, economía y caja fiscal.
	if f.is_empty():
		return
	var c := cfg()
	var d := float(hoy["apr"]) - float(f["apr"])
	if absf(d) >= float(c["aprobacion_cambio_min"]):
		hechos.append(HechosPrensa._hecho("aprobacion_sube" if d > 0.0 else "aprobacion_baja", "@aprobacion", "", snappedf(absf(d), 0.1)))
	var mejor := {}
	for id in hoy["eco"]:
		if not f["eco"].has(id):
			continue
		var v := float(hoy["eco"][id])
		var dv := v - float(f["eco"][id])
		if absf(dv) >= float(c["economia"][id]["umbral"]) and (mejor.is_empty() or absf(dv) > float(mejor["d"])):
			var bueno := (dv > 0.0) == bool(c["economia"][id]["bueno_si_sube"])
			mejor = {"d": absf(dv), "h": HechosPrensa._hecho("economia_buena" if bueno else "economia_mala", "@" + String(id), "", snappedf(v, 0.1))}
	if not mejor.is_empty():
		hechos.append(mejor["h"])
	var u := float(c["sin_caja_umbral"])
	if float(hoy["fiscal"]) < u and float(f["fiscal"]) >= u:
		hechos.append(HechosPrensa._hecho("sin_caja", "@sin_caja", "", snappedf(float(hoy["fiscal"]), 0.1)))


func _edicion(sem: int, todos: Array[Dictionary]) -> Dictionary:
	## Edición de la semana: los hechos de más peso y la postura de cada medio (con la relación de hoy con su periodista). Los titulares
	## no se guardan: se derivan de esto con titulares() (por costo: cada operación cuenta en el turno).
	var _m: MotorTurno = _ref.get_ref()
	var c := cfg()
	var pesos: Dictionary = c["hechos"]
	var k := int(c["hechos_por_edicion"])
	var hechos: Array = []  # los k de más peso, a igual peso en el orden de llegada (= ordenar por peso y luego por índice, y cortar)
	var ws := PackedFloat64Array()
	for i in range(todos.size()):
		var w := float(pesos[todos[i]["tipo"]]["peso"])
		var j := hechos.size()
		while j > 0 and ws[j - 1] < w:
			j -= 1
		if j >= k:
			continue
		hechos.insert(j, todos[i])
		ws.insert(j, w)
		if hechos.size() > k:
			hechos.resize(k)
			ws.resize(k)
	if hechos.is_empty():
		hechos.append(HechosPrensa._hecho("tranquila", "@tranquila"))
	var posturas := {}
	_rels = {}
	for md in c["medios"]:
		posturas[md["id"]] = snappedf(postura(md), 0.01)
		_rels[md["id"]] = _rel
	return {"semana": sem, "turno": _m.estado.turno_actual, "ciclo": _m.estado.ciclo, "hechos": hechos, "posturas": posturas, "columna": _columna(sem, hechos), "efecto": 0.0}


func eleccion(md: Dictionary, hechos: Array) -> int:
	## Índice del hecho que el medio pone en su titular: el de más peso × interés del medio por el tipo y por la categoría.
	var pesos: Dictionary = cfg()["hechos"]
	var it: Dictionary = md["interes"]
	var mejor := 0
	var puntos := -1.0
	for k in range(hechos.size()):
		var h: Dictionary = hechos[k]
		var pts := float(pesos[h["tipo"]]["peso"]) * float(it.get(h["tipo"], 1.0)) * float(it.get("cat:" + String(h["cat"]), 1.0))
		if pts > puntos:
			puntos = pts
			mejor = k
	return mejor


var _tits_de: Dictionary = {}  # caché de titulares() por edición (no es estado: se rehace igual)


func titulares(ed: Dictionary) -> Array:
	## Titulares de una edición, uno por medio en el orden de leyes.json: [{medio, hecho, tipo, ref, cat, cifra, tono, postura, h}].
	var _m: MotorTurno = _ref.get_ref()
	var clave := "%d:%d" % [int(ed["ciclo"]), int(ed["semana"])]
	if _tits_de.has(clave) and is_same(_tits_de[clave][0], ed):
		return _tits_de[clave][1]
	var tits: Array = []
	for md in cfg()["medios"]:
		var k := eleccion(md, ed["hechos"])
		var hm: Dictionary = ed["hechos"][k]
		var p := float(ed["posturas"].get(md["id"], 0.0))
		tits.append({"medio": String(md["id"]), "hecho": k, "tipo": hm["tipo"], "ref": hm["ref"], "cat": hm["cat"], "cifra": hm["cifra"],
			"tono": tono(md, hm, p), "postura": p, "h": Huella.fnv32("%d:%d:%s:prensa" % [_m.estado.semilla, int(ed["semana"]), md["id"]])})
	if _tits_de.size() > 16:
		_tits_de.clear()
	_tits_de[clave] = [ed, tits]
	return tits


func _columna(sem: int, hechos: Array) -> Dictionary:
	## Columna de opinión cada `columna_cada` semanas, firmada por el periodista de un medio (rotan), sobre el tema que más se repitió.
	var _m: MotorTurno = _ref.get_ref()
	var c := cfg()
	var cada := int(c["columna_cada"])
	if cada <= 0 or sem % cada != 0:
		return {}
	var con: Array = (c["medios"] as Array).filter(func(x: Dictionary) -> bool: return String(x.get("personaje", "")) != "")
	if con.is_empty():
		return {}
	var md: Dictionary = con[(sem / cada) % con.size()]
	var cuenta := {}
	var lista: Array = hechos.duplicate()
	for ed in ediciones().slice(maxi(0, ediciones().size() - cada + 1)):
		lista.append_array(ed["hechos"])
	var tema := "tranquila"
	var mejor := 0.0
	for h in lista:
		var t := String(h["tipo"])
		if t == "tranquila":
			continue
		cuenta[t] = int(cuenta.get(t, 0)) + 1
		var pts := float(cuenta[t]) * float(c["hechos"][t]["peso"])
		if pts > mejor:
			mejor = pts
			tema = t
	var p := postura(md)
	var u := float(c["columna_umbral"])
	return {"medio": String(md["id"]), "autor": String(md["personaje"]), "tema": tema, "tono": "favorable" if p >= u else ("hostil" if p <= -u else "neutral"),
		"h": Huella.fnv32("%d:%d:columna" % [_m.estado.semilla, sem])}


func _influir(ed: Dictionary) -> void:
	## Los medios hostiles con mala relación amplifican las malas noticias de la semana: resta pequeña de aprobación con tope semanal.
	## Solo se arma el titular de los medios que pueden amplificar (postura bajo el umbral y periodista con mala relación).
	var _m: MotorTurno = _ref.get_ref()
	var c := cfg()
	var inf: Dictionary = c["influencia"]
	var total := 0.0
	for md in c["medios"]:
		var p := float(ed["posturas"][md["id"]])
		if p > float(inf["umbral_postura"]):
			continue
		if String(md.get("personaje", "")) != "":
			var rv: Variant = _rels.get(md["id"])  # la de la edición recién armada (sin evaluar relacion() si ya está)
			if float(rv if rv != null else relacion(String(md["personaje"]))) >= float(inf["umbral_relacion"]):
				continue
		var hm: Dictionary = ed["hechos"][eleccion(md, ed["hechos"])]
		if float(c["hechos"][hm["tipo"]]["valencia"]) < 0.0 and tono(md, hm, p) == "hostil":
			total += float(inf["por_titular"]) * float(md["alcance"])
	total = minf(total, float(inf["tope_semana"]))
	if total > 0.0:
		ed["efecto"] = -snappedf(total, 0.01)
		_m.fx.sumar_ind("aprobacion", -total, String(inf["texto_motivo"]))
