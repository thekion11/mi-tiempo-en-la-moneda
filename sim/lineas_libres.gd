class_name LineasLibres
extends RefCounted
## Construcción libre de líneas de transporte en Gran Santiago (dueño, 27-dic-2026: «si yo por ejemplo llevo 5 lineas, puedo constuir
## mas¿ hay un sistema de construcion libre con sus analisis»): el jugador elige el modo, pone las estaciones y aprueba, cuando quiera y sin
## tope de líneas; también puede ampliar una suya ya abierta. Limitan la caja, el capital político, los movimientos, las obras que ya lleva
## (cada una encarece y alarga las siguientes) y la demanda ya atendida. Reglas en docs/DECISIONES.md (27-dic-2026); cifras en
## data/lineas_libres.json; el análisis, en AnalisisLinea. Solo en el presente: las épocas históricas tienen sus propias obras.
## Se guarda como entrada «ext» del módulo «lineas» (accion «aprobar», a = plan compacto en JSON, b = nombres en JSON).
## Un plan es {modo, ritmo, est: PackedVector2Array[, linea: id de la que se amplía, desde: «ini» o «fin», dec: {decisión: opción}]}.

const MODULO := "lineas"
const FINO := 10000.0  # las posiciones se guardan como enteros de 1/10000 del plano (unos 2 m)
const _NADA := {}
static var _mapa: AnalisisLinea  # se arma una vez por juego de datos: guarda los recorridos ya buscados

var _ref: WeakRef


func _init(p_motor: MotorTurno) -> void:
	_ref = weakref(p_motor)


func cfg() -> Dictionary:
	## data/lineas_libres.json ({} si no está: el módulo queda apagado).
	return (_ref.get_ref() as MotorTurno).catalogo_leyes.get("lineas_libres", _NADA)


func activo() -> bool:
	## ¿Se puede construir libremente en esta partida? No en las épocas históricas ni sin el mapa de Santiago.
	var _m: MotorTurno = _ref.get_ref()
	return bool(cfg().get("activo", false)) and not _m.grafo.demanda().is_empty() and not _m.mod.ruta.historico()


func mapa() -> AnalisisLinea:
	## El analizador de recorridos, compartido entre partidas con los mismos datos.
	var _m: MotorTurno = _ref.get_ref()
	if _mapa == null or not is_same(_mapa.cfg, cfg()) or not is_same(_mapa.geo, _m.grafo.demanda()):
		_mapa = AnalisisLinea.new(_m.grafo, cfg())
	return _mapa


# ---------------------------------------------------------------- líneas del jugador
func modo_de(ln: Dictionary) -> String:
	## Modo de una línea del jugador: el elegido en las libres, el de su variante en las del Comité («» si no es de Gran Santiago).
	return String(ln["modo"]) if ln.has("modo") else String(cfg().get("modo_de_propuesta", _NADA).get(String(ln["prop"]), _NADA).get(String(ln.get("base", ln["variante"])), ""))


func modo_comite(prop: String, variante: String) -> String:
	## Con qué tipo de línea se construye una variante del Comité, también las que siguen fuera del plano de Santiago.
	var c := cfg()
	return String(c.get("modo_de_propuesta", _NADA).get(prop, _NADA).get(variante, c.get("modo_fuera_del_plano", _NADA).get(prop, _NADA).get(variante, "tren")))


func trazado_comite(prop: String, variante: String, estaciones: Array) -> Array:
	## El recorrido de una línea del Comité por esas estaciones (ids del grafo), dibujado igual que una línea propia: por las calles y con las curvas de
	## su tipo. Con las estaciones de la variante da su mismo trazado.
	var g: GrafoTrazado = (_ref.get_ref() as MotorTurno).grafo
	var ps := PackedVector2Array()
	for id in estaciones:
		if g.pos.has(id):
			ps.append(g.pos[id])
	var res: Array = []
	for q in _pares(mapa().recorrido(ps, modo_comite(prop, variante))["pts"]) if ps.size() > 1 else []:
		if res.is_empty() or res[-1] != q:  # al redondear, dos puntos de una curva pueden quedar en el mismo lugar
			res.append(q)
	return res


func propias() -> Array:
	## Las líneas del jugador dentro de Gran Santiago, con su modo, como las lee AnalisisLinea.red.
	var res: Array = []
	for ln in (_ref.get_ref() as MotorTurno).estado.lineas_jugador:
		var mo := modo_de(ln)
		if mo != "" and not (ln["estaciones"] as Array).is_empty():
			res.append(ln if ln.has("modo") else (ln as Dictionary).merged({"modo": mo}))
	return res


func linea(id: String) -> Dictionary:
	## La línea propia de Gran Santiago con ese id; {} si no hay.
	for ln in propias():
		if String(ln["id"]) == id:
			return ln
	return {}


func ampliables() -> Array:
	## Líneas propias ya abiertas y sin otra ampliación en obras: las que se pueden extender desde una punta.
	return propias().filter(func(ln: Dictionary) -> bool: return String(ln["estado"]) == "operativa" and (ln.get("ampliaciones", []) as Array).is_empty())


func en_obras() -> int:
	## Líneas y ampliaciones propias en construcción ahora.
	var n := 0
	for ln in (_ref.get_ref() as MotorTurno).estado.lineas_jugador:
		n += (1 if String(ln["estado"]) == "en_construccion" else 0) + (ln.get("ampliaciones", []) as Array).size()
	return n


static func obras_aparte(e: EstadoSimulacion) -> int:
	## Obras de líneas libres en curso. No ocupan los equipos de obras del Estado (dinamica.max_obras_concurrentes): las llevan las empresas de
	## transporte, y su propio recargo por obras a la vez está en `obras`.
	var n := 0
	if not _hay(e):
		return n
	for o in e.obras_en_curso:
		n += 1 if String(o.get("propuesta", "")).begins_with("libre_") else 0
	return n


static func _hay(e: EstadoSimulacion) -> bool:
	## ¿Hay alguna línea trazada a mano? Casi nunca: evita recorrer todas las obras varias veces por semana.
	for ln in e.lineas_jugador:
		if ln.has("libre"):
			return true
	return false


static func obras_menores(e: EstadoSimulacion, desde: int) -> int:
	## Obras de líneas libres terminadas (desde ese lugar de la lista) que no suman al puntaje ni a los logros: las chicas se juntan hasta
	## completar cuenta_musd, para que una línea troceada no valga por muchas obras.
	if not _hay(e):
		return 0
	var n := 0
	var suma := 0.0
	for i in range(desde, e.obras_terminadas.size()):
		if e.obras_terminadas[i].has("cuenta"):
			n += 1
			suma += float(e.obras_terminadas[i]["cuenta"])
	return n - floori(suma)


static func son_de_metro(e: EstadoSimulacion) -> int:
	## Líneas del jugador que cuentan como de Metro para finales y logros: las del Comité y las libres de metro o en viaducto ya abiertas.
	var n := 0
	for ln in e.lineas_jugador:
		n += 0 if ln.has("modo") and not (bool(ln.get("es_metro", false)) and String(ln["estado"]) == "operativa") else 1
	return n


# ---------------------------------------------------------------- plan
static func ajustar(p: Vector2) -> Vector2:
	## Posición como se guarda: dentro del plano y en enteros de 1/10000, para que el JSON no la altere.
	var q := p.clamp(Vector2.ZERO, Vector2.ONE)
	return Vector2(roundf(q.x * FINO), roundf(q.y * FINO)) / FINO


func plan_limpio(plan: Dictionary) -> Dictionary:
	## El plan con las posiciones como se guardan y, si amplía una línea, con su punta como primera estación. {} si no se entiende.
	var c := cfg()
	var pide: PackedVector2Array = plan.get("est", PackedVector2Array())
	var est := PackedVector2Array()
	var modo := String(plan.get("modo", ""))
	var id := String(plan.get("linea", ""))
	var desde := "ini" if String(plan.get("desde", "fin")) == "ini" else "fin"
	if id != "":
		var ln := linea(id)
		if ln.is_empty():
			return {}
		modo = modo_de(ln)
		var suyas := AnalisisLinea.puntos_de(ln["estaciones"])
		est.append(suyas[0] if desde == "ini" else suyas[suyas.size() - 1])
	if not (c["modos"] as Dictionary).has(modo) or pide.size() > int(c["reglas"]["max_estaciones"]):
		return {}
	for p in pide:
		est.append(ajustar(p))
	var ritmo := String(plan.get("ritmo", ""))
	var rit: Dictionary = c["ritmos"][0]
	for r in c["ritmos"]:
		if String(r["id"]) == ritmo:
			rit = r
	return {"modo": modo, "ritmo": String(rit["id"]), "est": est, "linea": id, "desde": desde, "dec": DecisionesLinea.limpias(self, plan.get("dec"), modo)}


func _ritmo(id: String) -> Dictionary:
	for r in cfg()["ritmos"]:
		if String(r["id"]) == id:
			return r
	return cfg()["ritmos"][0]


func estudiar(plan: Dictionary) -> Dictionary:
	## Análisis completo antes de aprobar: lo de AnalisisLinea.analizar más ritmo, recargo por obras simultáneas, puntos de la caja, riesgo,
	## capital, aprobación prometida, nota y observaciones. {} si el plan no tiene al menos dos estaciones.
	var p := plan_limpio(plan) if activo() else {}
	return {} if p.is_empty() or (p["est"] as PackedVector2Array).size() < 2 else _estudiar(p)


func _estudiar(p: Dictionary) -> Dictionary:
	var c := cfg()
	var mapa_ := mapa()
	var a := mapa_.analizar(p["est"], p["modo"], mapa_.red(propias()), p["linea"])
	var rit := _ritmo(p["ritmo"])
	var ob: Dictionary = c["obras"]
	var extra := maxi(0, en_obras() + 1 - int(ob["sin_recargo"]))
	a["obras_extra"] = extra
	a["costo"] = float(a["costo"]) * float(rit["costo"]) * (1.0 + float(ob["costo_extra"]) * extra)
	a["plazo"] = float(a["plazo"]) * float(rit["plazo"]) * (1.0 + float(ob["plazo_extra"]) * extra)
	a["ritmo"] = p["ritmo"]
	a["linea"] = p["linea"]
	a["est"] = p["est"]
	if String(p["linea"]) != "":  # los andenes de la línea que se amplía ya están hechos
		mapa_.caben(a, float(a["cap_hora"]) * DecisionesLinea.cupo(self, linea(p["linea"]).get("dec", _NADA)))
	DecisionesLinea.aplicar(self, a, p["dec"])
	a["dias"] = roundi(float(a["plazo"]) * float(c["dias_anio"]) * float((_ref.get_ref() as MotorTurno).catalogo_leyes["obras"].get("ritmo", 1.0)))  # el plazo es de calendario: las obras avanzan `ritmo` días por día
	a["fiscal"] = float(a["costo"]) / float(c["reglas"]["musd_por_punto"]) * float(a["caja"])
	var rz: Dictionary = c["rechazo"]
	a["riesgo"] = float(c["modos"][p["modo"]]["riesgo"]) + float(rit["riesgo"]) + float(a["dec_riesgo"]) + minf(float(rz["tope_riesgo"]), float(a["expropiaciones"]) * float(rz["riesgo_por_expropiacion"]))
	a["capital"] = maxf(0.0, float(rz["capital"][a["rechazo"]]) + float(a["dec_capital"]))
	var ap: Dictionary = c["aprobacion"]
	var cansancio := maxf(float(ap["piso"]), pow(float(ap["por_linea_previa"]), _previas()))
	a["cansancio"] = cansancio
	a["aprobacion"] = float(ap["tope"]) * (1.0 - exp(-float(a["viajes"]) / float(ap["viajes_escala"]))) * cansancio * float(a["dec_aprobacion"])
	_llega(a, String(c["region"]))
	a.merge(mapa_.juicio(a))
	return a


func _llega(a: Dictionary, region: String) -> void:
	## Lo que de verdad sube la aprobación al abrir, con la aprobación de hoy (MotorEfectos.aplicar_efecto): en la región y en el país.
	var _m: MotorTurno = _ref.get_ref()
	var rinde := maxf(_m.fx._piso, 1.0 - _m.estado.ind("aprobacion") / _m.fx._rend)
	var peso := float(_m.regiones.pesos.get(region, 1.0))
	a["sube_region"] = float(a["aprobacion"]) * rinde
	a["sube_pais"] = float(a["sube_region"]) * (peso + _m.fx._derrame * (1.0 - peso))


func _repetida(p: Dictionary, a: Dictionary) -> bool:
	## ¿Va casi entera pegada a una línea del mismo tipo que ya existe? Metro y viaducto son el mismo tipo; las reales son de Metro.
	var con := String(a["superpuesta_con"])
	if con == "" or float(a["superpuesta_una"]) < float(cfg()["reglas"]["repetida"]):
		return false
	var suya := linea(con)
	var otro := "metro" if suya.is_empty() else modo_de(suya)
	var metro: Array = cfg()["ids_metro"]
	return otro == String(p["modo"]) or (metro.has(otro) and metro.has(p["modo"]))


func _previas() -> int:
	## Líneas y ampliaciones aprobadas en este periodo: cada inauguración nueva entusiasma menos.
	var e := (_ref.get_ref() as MotorTurno).estado
	return int(e.extra.get("lineas", _NADA).get(str(e.ciclo), 0))


func verificar(plan: Dictionary) -> Dictionary:
	## ¿Se puede aprobar el plan ahora? {ok, razon, …}; si se puede, trae en `estudio` el análisis y en `plan` el plan limpio.
	var _m: MotorTurno = _ref.get_ref()
	var e := _m.estado
	if not activo() or e.etapa != "gobierno":
		return {"ok": false, "razon": "linea_no_disponible"}
	var p := plan_limpio(plan)
	var c := cfg()
	if p.is_empty():
		return {"ok": false, "razon": "linea_invalida"}
	if p["linea"] != "" and not ampliables().any(func(ln: Dictionary) -> bool: return String(ln["id"]) == p["linea"]):
		return {"ok": false, "razon": "linea_no_ampliable"}
	var est: PackedVector2Array = p["est"]
	if est.size() < (int(c["reglas"]["min_estaciones"]) if p["linea"] == "" else 2):
		return {"ok": false, "razon": "linea_pocas_estaciones"}
	for i in range(est.size()):
		for j in range(i):
			if mapa().metros(est[i], est[j]) < float(c["reglas"]["min_distancia_m"]):
				return {"ok": false, "razon": "linea_estaciones_juntas", "i": j, "j": i}
	if e.pa_actual < int(c["costo_mov"]):
		return {"ok": false, "razon": "linea_sin_movimientos", "costo": int(c["costo_mov"])}
	var a := _estudiar(p)
	if p["linea"] == "" and float(a["km"]) < float(c["modos"][p["modo"]]["min_km"]):
		return {"ok": false, "razon": "linea_corta", "km": c["modos"][p["modo"]]["min_km"], "estudio": a}
	if mapa().sube_cerro(a):
		return {"ok": false, "razon": "linea_cerro", "m": a["cerro_m"], "i": a["en_cerro"], "estudio": a}
	if _repetida(p, a):
		return {"ok": false, "razon": "linea_repetida", "linea": a["superpuesta_con"], "estudio": a}
	if float(e.indicadores.get("capital", 0.0)) < float(a["capital"]):
		return {"ok": false, "razon": "linea_sin_capital", "costo": a["capital"], "estudio": a}
	var sin_caja := _m.legal.presupuesto([{"ind": "fiscal", "delta": -float(a["fiscal"])}], e)
	if not sin_caja.is_empty():
		return _m.legal.sin_version(sin_caja).merged({"estudio": a})
	return {"ok": true, "razon": "", "estudio": a, "plan": p}


# ---------------------------------------------------------------- aprobar
func aprobar(plan: Dictionary, nombres: Dictionary = {}) -> Dictionary:
	## Aprueba la línea (o la ampliación) y abre su obra: {ok, razon, linea, dias, estudio}. Queda en el guardado como entrada «ext».
	var v := verificar(plan)
	if not bool(v["ok"]):
		return v
	var nom := LineasJugador.nombres_limpios(nombres)
	(_ref.get_ref() as MotorTurno).estado.registrar_entrada("ext", {"modulo": MODULO, "accion": "aprobar", "a": _compacto(v["plan"]), "b": JSON.stringify(nom)})
	return _aplicar(v["plan"], v["estudio"], nom)


func reproducir(ent: Dictionary) -> void:
	## Replay de una línea aprobada.
	if String(ent["accion"]) != "aprobar":
		return
	var v := verificar(_abierto(String(ent["a"])))
	if bool(v["ok"]):
		var nom: Variant = _leer(String(ent["b"]))
		_aplicar(v["plan"], v["estudio"], LineasJugador.nombres_limpios(nom if nom is Dictionary else {}))


static func _leer(texto: String) -> Variant:
	## JSON sin avisos de error en la consola: null si está malo.
	var j := JSON.new()
	return j.data if texto != "" and j.parse(texto) == OK else null


func _compacto(p: Dictionary) -> String:
	## Plan → JSON corto con enteros, para que el guardado no pierda decimales. En una ampliación no va la punta existente.
	var e: Array[int] = []
	for i in range(0 if p["linea"] == "" else 1, (p["est"] as PackedVector2Array).size()):
		e.append(roundi(p["est"][i].x * FINO))
		e.append(roundi(p["est"][i].y * FINO))
	var d := {"m": p["modo"], "r": p["ritmo"], "e": e}
	if p["linea"] != "":
		d.merge({"x": p["linea"], "d": p["desde"]})
	if not (p["dec"] as Dictionary).is_empty():
		d["o"] = p["dec"]
	return JSON.stringify(d)


func _abierto(texto: String) -> Dictionary:
	## JSON corto → plan. Tolera un guardado tocado a mano: lo que no calza queda como plan vacío y se rechaza.
	var d: Variant = _leer(texto)
	if not d is Dictionary or not (d as Dictionary).get("e") is Array:
		return {}
	var est := PackedVector2Array()
	var e: Array = d["e"]
	for i in range(0, e.size() - 1, 2):
		if not (e[i] is float or e[i] is int) or not (e[i + 1] is float or e[i + 1] is int):
			return {}
		est.append(Vector2(float(e[i]), float(e[i + 1])) / FINO)
	return {"modo": str(d.get("m", "")), "ritmo": str(d.get("r", "")), "est": est, "linea": str(d.get("x", "")), "desde": str(d.get("d", "fin")), "dec": d.get("o", {})}


func _aplicar(p: Dictionary, a: Dictionary, nombres: Dictionary) -> Dictionary:
	var _m: MotorTurno = _ref.get_ref()
	var e := _m.estado
	var c := cfg()
	var mo: Dictionary = c["modos"][p["modo"]]
	var prop := "libre_" + String(p["modo"])
	e.pa_actual -= int(c["costo_mov"])
	if not e.extra.has("lineas"):
		e.extra["lineas"] = {}
	e.extra["lineas"][str(e.ciclo)] = _previas() + 1
	var amplia := String(p["linea"]) != ""
	var id := String(p["linea"]) if amplia else "P%d" % (e.lineas_jugador.size() + 1)
	var puntos := _pares(a["pts"])
	var est := _pares(p["est"])
	var ln := {}
	if amplia:
		for x in e.lineas_jugador:
			if String(x["id"]) == id:
				ln = x
		ln["ampliaciones"] = [{"desde": p["desde"], "trazado": puntos, "estaciones": est.slice(1), "dia_aprobacion": e.dia_actual,
				"nombres_estaciones": _nombres(nombres, est.size() - 1, (ln["estaciones"] as Array).size()), "km": a["km"], "hab": a["hab"], "viajes": a["viajes"], "musd": a["costo"], "casas": a["expropiaciones"],
				"gente": _m.mod.metro.gente_para(prop, float(a["viajes"]))}]
	else:
		var propio := String(nombres.get("linea", ""))
		ln = {"id": id, "nombre": propio if propio != "" else String(c["textos"]["linea"]).format({"id": id}), "nombre_propio": propio != "",
				"prop": prop, "variante": "A", "trazado": puntos, "estaciones": est, "nombres_estaciones": _nombres(nombres, est.size(), 0),
				"estado": "en_construccion", "dia_aprobacion": e.dia_actual, "libre": true, "modo": p["modo"],
				"es_metro": (c["ids_metro"] as Array).has(p["modo"]), "km": a["km"], "hab": a["hab"], "viajes": a["viajes"], "musd": a["costo"], "casas": a["expropiaciones"], "dec": p["dec"]}
		e.lineas_jugador.append(ln)
		_m.mod.metro.al_aprobar(ln, {"id": "A", "poblacion_miles": _m.mod.metro.gente_para(prop, float(a["viajes"]))})
	_m.fx.causa_en_curso = String(ln["nombre"])
	for ef in [{"ind": "fiscal", "delta": -float(a["fiscal"])}, {"ind": "riesgo_ejecucion", "delta": a["riesgo"]}, {"ind": "capital", "delta": -float(a["capital"])}]:
		_m.fx.aplicar_efecto(ef, 1.0, "")
	_m.fx.causa_en_curso = ""
	DecisionesLinea.anotar(e, self, id, p, a)
	var dias := int(a["dias"])
	var extra := {"propuesta": prop, "variante": "A", "linea": id, "cuenta": minf(1.0, float(a["costo"]) / float(c["obras"]["cuenta_musd"]))}
	if amplia:
		extra["ampliacion"] = true
		extra["km"] = a["km"]
		extra["desde"] = p["desde"]
		extra["estaciones"] = (ln["ampliaciones"][0]["nombres_estaciones"] as Array).duplicate()
	var obra := _m.obras.iniciar(e, String(c["textos"]["ampliacion"] if amplia else mo["obra"]).format({"linea": ln["nombre"]}), dias, String(c["region"]), "", [{"ind": "aprobacion", "delta": a["aprobacion"]}], extra)
	InstitucionesNuevas.al_aprobar_linea(_m, _m.mod.nom, obra)
	e.registrar_accion("linea_libre", {"linea": id, "modo": p["modo"], "km": a["km"], "costo": a["costo"], "ampliacion": amplia})
	return {"ok": true, "razon": "", "linea": id, "dias": dias, "costo": int(c["costo_mov"]), "estudio": a}


static func _pares(ps: PackedVector2Array) -> Array:
	var res: Array = []
	for q in ps:
		res.append([roundf(q.x * FINO) / FINO, roundf(q.y * FINO) / FINO])
	return res


static func _nombres(nombres: Dictionary, n: int, desde: int) -> Array:
	var dados: Array = nombres.get("estaciones", [])
	var res: Array = []
	for i in range(n):
		var x := String(dados[i]) if i < dados.size() else ""
		res.append(x if x != "" else "Estación %d" % (desde + i + 1))
	return res


static func unir_ampliacion(e: EstadoSimulacion, obra: Dictionary) -> void:
	## Al terminar la obra de una ampliación, sus estaciones y su recorrido pasan a ser parte de la línea (sim/motor_obras.gd).
	for ln in e.lineas_jugador:
		if String(ln["id"]) != String(obra["linea"]):
			continue
		for am in ln.get("ampliaciones", []):
			for k in ["trazado", "estaciones", "nombres_estaciones"]:
				var nuevos: Array = am[k]
				if k == "trazado":
					var cabo: Array = ln[k][0] if String(am["desde"]) == "ini" else ln[k][(ln[k] as Array).size() - 1]
					if cabo == nuevos[0]:
						nuevos = nuevos.slice(1)  # si el recorrido de la línea sigue más allá de su última estación, se vuelve a ella
				if String(am["desde"]) == "ini":
					nuevos = nuevos.duplicate()
					nuevos.reverse()
					ln[k] = nuevos + (ln[k] as Array)
				else:
					ln[k] = (ln[k] as Array) + nuevos
			RedMetro.crecer(e, String(ln["id"]), float(am["gente"]), float(am["km"]))
			if String(am["desde"]) == "ini":  # las estaciones que ya estaban se corren: lo elegido y lo hallado en cada una va con ella
				ln["corrido"] = int(ln.get("corrido", 0)) + (am["estaciones"] as Array).size()
				EstacionesIdentidad.correr(e, String(ln["id"]), (am["estaciones"] as Array).size())
				ImprevistosObra.correr(e, String(ln["id"]), (am["estaciones"] as Array).size())
			for k in ["km", "hab", "viajes", "musd", "casas"]:
				if ln.has(k):
					ln[k] = float(ln[k]) + float(am[k])
		ln.erase("ampliaciones")
