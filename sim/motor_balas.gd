class_name MotorBalas
extends RefCounted
## Balas de plata (PR-17): reserva aparte de la mano con recursos extraordinarios de un solo uso por mandato (urgencia, veto, DFL, plebiscito,
## excepción, insistencia, nombramiento). Cuestan capital político, tienen condiciones de disponibilidad por tipo y un riesgo propio.
## Catálogo, topes, costos y riesgos en data/leyes.json › balas_plata. Estado: estado.balas = {usadas: {id: [ciclo, turno]}}.

var _ref: WeakRef  # referencia débil: evita el ciclo RefCounted motor <-> módulo
var m: MotorTurno:
	get:
		return _ref.get_ref() as MotorTurno


func _init(p_motor: MotorTurno) -> void:
	_ref = weakref(p_motor)


var _cfg_c: Dictionary = {}  # caché de la sección de leyes (los datos no se reemplazan durante la partida; solo se ajustan en su lugar)


func _cfg() -> Dictionary:
	if _cfg_c.is_empty():
		_cfg_c = (_ref.get_ref() as MotorTurno).catalogo_leyes["balas_plata"]
	return _cfg_c


func definicion(id: String) -> Dictionary:
	## Definición de una bala del catálogo; {} si no existe.
	for b in _cfg()["catalogo"]:
		if String(b["id"]) == id:
			return b
	return {}


func _usadas_del_ciclo() -> Dictionary:
	## id -> turno de las balas usadas en el periodo actual (cada periodo de gobierno tiene su propia reserva).
	var _m: MotorTurno = _ref.get_ref()  # una sola resolución de la referencia débil por llamada (§EX)
	var res := {}
	var todas: Dictionary = _m.estado.balas.get("usadas", {})
	for id in todas.keys():
		if int(todas[id][0]) == _m.estado.ciclo:
			res[id] = int(todas[id][1])
	return res


func usos_habilitados() -> int:
	## Balas que se pueden haber usado hasta ahora: las iniciales, y todo el cupo desde el año `anio_uso_extra`.
	var c := _cfg()
	var extra := int((_ref.get_ref() as MotorTurno).mod.reglas.suma("usos_balas"))  # §R8: nodo «Cercanía en terreno»
	return extra + (int(c["usos_max"]) if (_ref.get_ref() as MotorTurno).gabinete.anio_gobierno() >= int(c["anio_uso_extra"]) else int(c["usos_iniciales"]))


func usos_restantes() -> int:
	## Balas que aún puedes usar ahora (habilitadas menos usadas).
	return maxi(0, usos_habilitados() - _usadas_del_ciclo().size())


func semanas_de_espera() -> int:
	## Semanas que faltan para poder usar otra bala (0 si no hay enfriamiento).
	var _m: MotorTurno = _ref.get_ref()  # una sola resolución de la referencia débil por llamada (§EX)
	var ultimo := 0
	var hay := false
	for t in _usadas_del_ciclo().values():
		ultimo = maxi(ultimo, int(t))
		hay = true
	return maxi(0, ultimo + int(_cfg()["enfriamiento_semanas"]) - _m.estado.turno_actual) if hay else 0


func _proyectos() -> Array[Dictionary]:
	## Proyectos de ley en trámite por las dos vías (cartas de la mano y agenda legislativa): {fuente, pos, p}. El índice de la lista es el `idx` de los objetivos.
	var _m: MotorTurno = _ref.get_ref()  # una sola resolución de la referencia débil por llamada (§EX)
	var res: Array[Dictionary] = []
	for i in range(_m.estado.proyectos_ley.size()):
		res.append({"fuente": "ley", "pos": i, "p": _m.estado.proyectos_ley[i]})
	for j in range(_m.estado.agenda.size()):
		res.append({"fuente": "agenda", "pos": j, "p": _m.estado.agenda[j]})
	return res


func objetivos(def: Dictionary) -> Array[Dictionary]:
	## Proyectos de ley en trámite sobre los que la bala puede actuar ({idx, carta_id, titulo, tipo_ley, dias, fuente}); vacío si la bala no necesita objetivo.
	var _m: MotorTurno = _ref.get_ref()  # una sola resolución de la referencia débil por llamada (§EX)
	var res: Array[Dictionary] = []
	var accion := String(def["accion"])
	if (accion != "adelantar_votacion" and accion != "saltar_congreso") or _m.legal.sin_congreso():  # decreto ley (§FD): nada que adelantar
		return res
	var e := _m.estado
	var vedados: Array = def.get("tipos_vedados", [])
	var todos := _proyectos()
	for i in range(todos.size()):
		var p: Dictionary = todos[i]["p"]
		if vedados.has(String(p["tipo_ley"])):
			continue  # materia vedada por la Constitución para el DFL
		var dias: int
		if todos[i]["fuente"] == "ley":
			dias = int(p["dia_votacion"]) - e.dia_actual
			if accion == "adelantar_votacion" and int(p["dia_votacion"]) < e.dia_actual + e.dias_por_turno:
				continue  # ya se vota esta semana: la urgencia no cambia nada
		else:
			dias = int(p["dia_etapa_fin"]) - e.dia_actual
			if accion == "adelantar_votacion" and (p["urgencia"] == "inmediata" or not (MotorAgenda.ETAPAS_VOTO.has(p["etapa"]) or p["etapa"] == "comision_mixta")):
				continue  # ya está en discusión inmediata o en una etapa sin votación que acelerar
		var carta: Dictionary = _m._cartas_por_id.get(String(p["carta_id"]), {})
		res.append({"idx": i, "carta_id": String(p["carta_id"]), "titulo": String(carta.get("titulo", p["carta_id"])), "tipo_ley": String(p["tipo_ley"]),
				"dias": maxi(0, dias), "fuente": String(todos[i]["fuente"])})
	return res


func _cumple(cond: Dictionary, def: Dictionary) -> bool:
	var _m: MotorTurno = _ref.get_ref()
	var e := _m.estado
	match String(cond["tipo"]):
		"proyecto_en_tramite":
			return not objetivos(def).is_empty()
		"anio_min":
			return _m.gabinete.anio_gobierno() >= int(cond["valor"])
		"indicador_min":
			return e.ind(String(cond["ind"])) >= float(cond["valor"])
		"indicador_max":
			return e.ind(String(cond["ind"])) <= float(cond["valor"])
		"evento_reciente":
			for id in cond["ids"]:
				if e.eventos_ocurridos.has(String(id)) and _m.eventos.semana_abs() - int(e.eventos_ocurridos[String(id)]) <= int(_cfg()["semanas_reciente"]):
					return true
			return false
		"mocion_pendiente":  # §R8: hay una moción del Congreso esperando tu firma (veto)
			return not _m.mod.veto.pendiente().is_empty()
		"crisis_en_curso":  # §R8: sala de crisis abierta o con ecos que todavía cuestan
			var sala: Dictionary = e.extra.get("sala", {})
			return not (sala.get("act", {}) as Dictionary).is_empty() or not (sala.get("eco", []) as Array).is_empty()
		"oposicion_mayoritaria":
			for camara in [true, false]:
				var c := _m.legal.composicion(e, camara)
				if int(c["oposicion"]) * 2 > int(c["total"]):
					return true
			return false
		"ministros_firman":
			return _ministros_sin_firma(float(cond["relacion_min"])).is_empty()
		"alguna":
			return (cond["condiciones"] as Array).any(func(c: Dictionary) -> bool: return _cumple(c, def))
	return false


func _ministros_sin_firma(minimo: float) -> Array[String]:
	## Alias de los ministros del gabinete cuya relación contigo está bajo el mínimo (no firmarían un decreto de insistencia).
	var _m: MotorTurno = _ref.get_ref()  # una sola resolución de la referencia débil por llamada (§EX)
	var res: Array[String] = []
	for id in _m.estado.gabinete:
		if _m.eventos.relacion_actor(_m.gabinete.slot_de(id)) < minimo:
			res.append(String(_m.catalogo_ministros[id].get("alias", id)))
	return res


func riesgo_estimado(def: Dictionary) -> float:
	## Probabilidad (0 a 1) de que la bala salga mal ahora: base + peso x (centro - indicador), acotada.
	var r: Dictionary = def["riesgo"]
	var p := float(r["prob_base"]) + float(r["peso"]) * (float(r["centro"]) - (_ref.get_ref() as MotorTurno).estado.ind(String(r["ind"]))) \
			+ (_ref.get_ref() as MotorTurno).mod.reglas.suma("riesgo_" + String(def["id"]))  # §R8: reformas que cambian el riesgo de una facultad
	return clampf(p, float(r["min"]), float(r["max"]))


func _verificar(def: Dictionary, objetivo: int, reducida: bool) -> Dictionary:
	## Todas las comprobaciones sin cambiar nada; si algo falla devuelve {ok:false, razon, mensaje, alternativa} (nunca un «no» seco).
	var e := (_ref.get_ref() as MotorTurno).estado
	var c := _cfg()
	if e.etapa != "gobierno":
		return {"ok": false, "razon": "solo_en_gobierno", "mensaje": "Las facultades presidenciales son del gobierno.", "alternativa": "Gana la elección para tener acceso a la reserva."}
	if (_ref.get_ref() as MotorTurno).mod.reglas.lista("balas_vedadas").has(String(def["id"])):  # §R8: una reforma renunció a esta facultad
		return {"ok": false, "razon": "bala_vedada", "mensaje": "Una reforma vigente renunció a esta facultad.", "alternativa": "Usa otra facultad de la reserva."}
	if _usadas_del_ciclo().has(String(def["id"])):
		return {"ok": false, "razon": "ya_usada", "mensaje": "Esa facultad ya se usó en este mandato.", "alternativa": "Elige otra de la reserva."}
	if usos_restantes() <= 0:
		var extra: String = "En el año %d se habilita el resto de la reserva." % int(c["anio_uso_extra"]) if usos_habilitados() < int(c["usos_max"]) else "Se usaron todas las facultades del mandato."
		return {"ok": false, "razon": "sin_usos", "mensaje": "No te quedan facultades disponibles por ahora.", "alternativa": extra}
	var espera := semanas_de_espera()
	if espera > 0:
		return {"ok": false, "razon": "enfriamiento", "mensaje": "Usaste una facultad hace poco: el país necesita respirar.", "alternativa": "Podrás usar otra en una semana." if espera == 1 else "Podrás usar otra en %d semanas." % espera, "semanas": espera}
	for cond in def["requiere"]:
		if not _cumple(cond, def):
			if String(cond["tipo"]) == "proyecto_en_tramite" and _proyectos().any(func(o: Dictionary) -> bool: return not (def.get("tipos_vedados", []) as Array).has(String(o["p"]["tipo_ley"]))):  # hay proyectos de materia permitida, pero ninguno admite esta bala (ya van con inmediata o se votan esta semana)
				return {"ok": false, "razon": "condicion", "condicion": "proyecto_en_tramite", "mensaje": "Tus proyectos en trámite ya van con discusión inmediata, se votan esta semana o no admiten esta facultad.", "alternativa": "Presenta otro proyecto por la agenda legislativa o espera a que se resuelvan estos."}
			var msg := String(cond["falla"])
			if String(cond["tipo"]) == "ministros_firman":
				msg += " (%s)" % ", ".join(_ministros_sin_firma(float(cond["relacion_min"])))
			return {"ok": false, "razon": "condicion", "condicion": String(cond["tipo"]), "mensaje": msg, "alternativa": String(cond["alternativa"])}
	var objs := objetivos(def)
	if objetivo >= 0 and not objs.any(func(o: Dictionary) -> bool: return int(o["idx"]) == objetivo):
		return {"ok": false, "razon": "objetivo_invalido", "mensaje": "Ese proyecto no sirve para esta facultad.", "alternativa": "Elige uno de los proyectos válidos o deja que se escoja solo."}
	var costo := float(def["costo_capital"])
	var capital := e.ind("capital")
	if capital < costo:
		var ratio := capital / costo
		var viable := {"ratio": ratio, "costo_capital": capital}
		if ratio < float(c["ratio_reducida_min"]):
			return {"ok": false, "razon": "capital_insuficiente", "mensaje": "Te faltan %d puntos de capital político." % ceili(costo - capital), "alternativa": "Recupera capital (cumple promesas, negocia) hasta tener al menos %d." % ceili(costo * float(c["ratio_reducida_min"])), "viable": {}}
		if not reducida:
			return {"ok": false, "razon": "capital_insuficiente", "mensaje": "Te faltan %d puntos de capital: no alcanza para la versión completa." % ceili(costo - capital), "alternativa": "Puedes usar una versión reducida al %d %% de sus efectos." % roundi(ratio * 100.0), "viable": viable}
		return {"ok": true, "escala": ratio, "costo": capital, "objetivos": objs}
	return {"ok": true, "escala": 1.0, "costo": costo, "objetivos": objs}


func baul() -> Dictionary:
	## Solo lectura para la interfaz: reserva, usos, enfriamiento y, por bala, costo, riesgo, condición cumplida o no y por qué.
	var usadas := _usadas_del_ciclo()
	var items: Array[Dictionary] = []
	for def in _cfg()["catalogo"]:
		var v := _verificar(def, -1, false)
		var viable: bool = bool(v["ok"]) or (String(v.get("razon", "")) == "capital_insuficiente" and not (v["viable"] as Dictionary).is_empty())
		items.append({"id": String(def["id"]), "titulo": String(def["titulo"]), "texto": String(def["texto"]), "costo_capital": float(def["costo_capital"]),
				"riesgo_estimado": riesgo_estimado(def), "riesgo_texto": String(def["riesgo"]["texto"]), "efectos": def["efectos"].duplicate(true),
				"usada": usadas.has(String(def["id"])), "turno_uso": int(usadas.get(String(def["id"]), 0)),
				"disponible": bool(v["ok"]), "viable_reducida": viable and not bool(v["ok"]),
				"razon": String(v.get("razon", "")), "mensaje": String(v.get("mensaje", "")), "alternativa": String(v.get("alternativa", "")),
				"objetivos": objetivos(def), "salio_mal": _salio_mal(String(def["id"]), int(usadas.get(String(def["id"]), 0)))})
	return {"usos_max": int(_cfg()["usos_max"]), "usos_habilitados": usos_habilitados(), "usos_restantes": usos_restantes(),
			"semanas_espera": semanas_de_espera(), "items": items}


func usar(id: String, objetivo: int = -1, reducida: bool = false) -> Dictionary:
	## Usa una bala de la reserva. objetivo: índice en estado.proyectos_ley (-1 = el proyecto más lejano de votarse). reducida: acepta la versión con menos
	## capital. Devuelve {ok, ...resultado} o {ok:false, razon, mensaje, alternativa}. Una sola tirada de azar (el riesgo).
	var _m: MotorTurno = _ref.get_ref()  # una sola resolución de la referencia débil por llamada (§EX)
	var e := _m.estado
	var def := definicion(id)
	if def.is_empty():
		return {"ok": false, "razon": "bala_desconocida", "mensaje": "Esa facultad no existe.", "alternativa": "Elige una de la reserva."}
	var v := _verificar(def, objetivo, reducida)
	if not bool(v["ok"]):
		return v
	e.registrar_entrada("bala", {"id": id, "objetivo": objetivo, "reducida": reducida})
	var escala := float(v["escala"])
	var elegido := -1
	var objs: Array = v["objetivos"]
	if not objs.is_empty():
		elegido = objetivo
		if elegido < 0:
			var mejor: Dictionary = objs[0]
			for o in objs:
				if int(o["dias"]) > int(mejor["dias"]):
					mejor = o
			elegido = int(mejor["idx"])
	var prob := riesgo_estimado(def)
	var mal := _m.rng.randf() < prob
	_m.fx.sumar_ind("capital", -float(v["costo"]), "facultad: " + String(def["titulo"]))
	var resultado := {"ok": true, "id": id, "titulo": String(def["titulo"]), "salio_mal": mal, "riesgo": prob, "escala": escala, "costo_capital": float(v["costo"]), "objetivo": elegido}
	var anula: bool = mal and bool(def["riesgo"]["anula_efectos"])
	match String(def["accion"]):
		"adelantar_votacion":
			var t: Dictionary = _proyectos()[elegido]
			if t["fuente"] == "ley":
				e.proyectos_ley[int(t["pos"])]["dia_votacion"] = e.dia_actual
			else:
				_m.agenda.poner_en_discusion_inmediata(String(t["p"]["carta_id"]))  # la agenda legislativa pone el plazo de la discusión inmediata
			if not mal:  # §R8: «salvar una ley clave»: el Ejecutivo empeña su peso y suma votos al proyecto (como los negociados con las bancadas)
				var neg: Dictionary = (t["p"] as Dictionary).get_or_add("neg", {"camara": 0, "senado": 0, "por": {}, "ofertas": [], "cambio": false})
				for k in def.get("bono_votos", {}):
					neg[k] = int(neg.get(k, 0)) + roundi(float(def["bono_votos"][k]) * escala)
		"saltar_congreso":
			var t2: Dictionary = _proyectos()[elegido]
			var p: Dictionary = t2["p"]
			if t2["fuente"] == "ley":
				e.proyectos_ley.remove_at(int(t2["pos"]))
			else:
				e.agenda.remove_at(int(t2["pos"]))
			if not mal:
				_m.cartas._ejecutar_carta(_m._cartas_por_id[String(p["carta_id"])], float(p["escala"]), String(p["region"]))
			else:
				_m.agenda.liberar_rechazada(String(p["carta_id"]))  # el decreto fallido no quema la ley
		"anular_pendiente_negativo":
			resultado["anulado"] = _anular_pendiente_negativo()
			if not mal and not _m.mod.veto.pendiente().is_empty():  # §R8: veto blindado a la moción del escritorio (no hay insistencia posible)
				resultado["veto"] = _m.mod.veto.vetar_blindado()
		"frenar_crisis":  # §R8: el estado de excepción corta los ecos de la crisis y lo peor que venía programado
			if not mal:
				resultado["ecos"] = _m.mod.sistemas.frenar_crisis()
				resultado["anulado"] = _anular_pendiente_negativo()
		"blindar_tc":  # §R8: autoridad afín en el Tribunal Constitucional: el TC falla más a tu favor el resto del mandato
			if not mal:
				_m.mod.sistemas.blindar_tc()
	if not anula:
		for ef in def["efectos"]:
			_m.fx.aplicar_efecto(ef, escala, "")
	if mal:
		resultado["texto_riesgo"] = String(def["riesgo"]["texto"])
		for ef in def["riesgo"]["efectos"]:
			_m.fx.aplicar_efecto(ef, 1.0, "")
	var usadas: Dictionary = e.balas.get("usadas", {})
	usadas[id] = [e.ciclo, e.turno_actual]
	e.balas["usadas"] = usadas
	e.registrar_accion("bala", {"id": id, "mal": mal, "objetivo": elegido, "escala": escala})
	return resultado


func _anular_pendiente_negativo() -> String:
	## Quita de las consecuencias programadas la de efecto neto más negativo; devuelve su origen ('' si no había).
	var _m: MotorTurno = _ref.get_ref()  # una sola resolución de la referencia débil por llamada (§EX)
	var peor := -1
	var peor_suma := 0.0
	var lista := _m.estado.pendientes
	for i in range(lista.size()):
		if String(lista[i].get("tipo", "")) != "efecto":
			continue
		var suma := 0.0
		for ef in lista[i].get("efectos", []):
			suma += float(ef["delta"])
		if suma < peor_suma:
			peor_suma = suma
			peor = i
	if peor < 0:
		return ""
	var origen := String(lista[peor].get("origen", ""))
	lista.remove_at(peor)
	return origen


func _salio_mal(id: String, turno: int) -> bool:
	## Resultado del último uso de la bala en esa semana (registro de acciones), para el historial del baúl.
	var _m: MotorTurno = _ref.get_ref()  # una sola resolución de la referencia débil por llamada (§EX)
	for i in range(_m.estado.registro_acciones.size() - 1, -1, -1):
		var a: Dictionary = _m.estado.registro_acciones[i]
		if String(a["tipo"]) == "bala" and String(a["detalle"]["id"]) == id and int(a["turno"]) == turno:
			return bool(a["detalle"]["mal"])
	return false
