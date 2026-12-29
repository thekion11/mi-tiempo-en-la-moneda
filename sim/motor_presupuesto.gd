class_name MotorPresupuesto
extends RefCounted
## Presupuesto extra a un ministerio (PR-18 mínimo, pedido del usuario del 27-nov-2026): el jugador le asigna fiscal (y algo de capital) por una temporada y el
## ministerio ejecuta más rápido los proyectos de su sector, con prioridad en las propuestas que el jugador marcó, PERO con autonomía: la fracción que va a
## tus prioridades depende de su lealtad, su afinidad ideológica y su competencia; el resto la usa en su propia agenda y puede traer conflictos.
## Todos los números en data/leyes.json › presupuesto_ministerial. Estado: estado.presupuesto = {activos: {slot: {...}}, gasto: {"ciclo:anio": fiscal}, libre: {slot: turno}}.

var _ref: WeakRef  # referencia débil: evita el ciclo RefCounted motor <-> módulo
var m: MotorTurno:
	get:
		return _ref.get_ref() as MotorTurno


func _init(p_motor: MotorTurno) -> void:
	_ref = weakref(p_motor)


var _cfg_c: Dictionary = {}  # caché de la sección de leyes (los datos no se reemplazan durante la partida; solo se ajustan en su lugar)


func _cfg() -> Dictionary:
	if _cfg_c.is_empty():
		_cfg_c = (_ref.get_ref() as MotorTurno).catalogo_leyes["presupuesto_ministerial"]
	return _cfg_c


func _activos() -> Dictionary:
	return (_ref.get_ref() as MotorTurno).estado.presupuesto.get("activos", {})


func _clave_anio() -> String:
	var _m: MotorTurno = _ref.get_ref()  # una sola resolución de la referencia débil por llamada (§EX)
	return "%d:%d" % [_m.estado.ciclo, _m.gabinete.anio_gobierno()]


func gastado_anio() -> float:
	## Fiscal ya comprometido en extras este año de gobierno (se compara con el tope anual de la regla fiscal).
	return float((_ref.get_ref() as MotorTurno).estado.presupuesto.get("gasto", {}).get(_clave_anio(), 0.0))


func semanas_libre(slot: String) -> int:
	## Semanas que faltan para poder volver a asignar extra a ese ministerio (0 si puede).
	var _m: MotorTurno = _ref.get_ref()  # una sola resolución de la referencia débil por llamada (§EX)
	return maxi(0, int(_m.estado.presupuesto.get("libre", {}).get(slot, 0)) - _m.estado.turno_actual)


func fraccion_alineada(slot: String) -> float:
	## Fracción esperada del extra que el ministro dedica a TUS prioridades: lealtad, afinidad ideológica y competencia, acotada.
	var _m: MotorTurno = _ref.get_ref()  # una sola resolución de la referencia débil por llamada (§EX)
	var id := _m.gabinete.de_ministerio(slot)
	if id == "":
		return 0.0
	var a: Dictionary = _cfg()["autonomia"]
	var lealtad := clampf((_m.eventos.relacion_actor(slot) + _m.mod.consultas.lealtad(slot) + _m.mod.personaje.reaccion("ministros_lealtad")) / 100.0, 0.0, 1.0)
	var comp := clampf(float(_m.catalogo_ministros[id]["bono_ejecucion"]) / float(a["competencia_ref"]), 0.0, 1.0)
	var f := float(a["peso_lealtad"]) * lealtad + float(a["peso_afinidad"]) * _m.gabinete.afinidad(id) + float(a["peso_competencia"]) * comp
	return clampf(f, float(a["fraccion_min"]), float(a["fraccion_max"]))


var _memo_sectores: Variant = null  # solo mientras corre panel(): ministerio -> proyectos (el estado no cambia entre ministros)


func _sector(slot: String) -> Array[Dictionary]:
	## Proyectos tuyos del sector de ese ministerio: obras en curso, leyes en trámite y promesas de campaña pendientes (las cartas que lleva su titular).
	var por := _sectores() if _memo_sectores == null else _memo_sectores as Dictionary
	var res: Array[Dictionary] = []
	res.assign(por.get(slot, []))
	return res


func _sectores() -> Dictionary:
	## Todos los ministerios de una pasada: cada proyecto va al ministerio de su titular (antes se recorría todo por cada ministerio y nivel).
	var _m: MotorTurno = _ref.get_ref()  # una sola resolución de la referencia débil por llamada (§EX)
	var por := {}
	var e := _m.estado
	var vistos := {}
	var fuentes := [["obra", e.obras_en_curso], ["ley", e.proyectos_ley], ["ley", e.agenda]]  # también las leyes presentadas por la agenda legislativa
	for par in fuentes:
		for x in par[1]:
			var cid := String(x["carta_id"])
			var sl := _slot_de_carta(cid) if cid != "" else ""
			if sl != "" and not vistos.has(cid):
				vistos[cid] = true
				if not por.has(sl):
					por[sl] = []
				por[sl].append({"carta_id": cid, "titulo": _titulo(cid, x), "tipo": String(par[0])})
	var invest := _m.mod.tecnologias.para_presupuesto() if _m.mod != null else {}  # n.º 40: las investigaciones en curso son proyectos de Ciencia
	for slot in invest:
		if not por.has(slot):
			por[slot] = []
		(por[slot] as Array).append_array(invest[slot])
	for p in e.promesas_pendientes():
		var cid := String(p["carta_id"])
		var sl := _slot_de_carta(cid)
		if sl != "" and not vistos.has(cid):
			vistos[cid] = true
			if not por.has(sl):
				por[sl] = []
			por[sl].append({"carta_id": cid, "titulo": String(p.get("titulo", cid)), "tipo": "promesa"})
	return por


func _slot_de_carta(carta_id: String) -> String:
	var _m: MotorTurno = _ref.get_ref()  # una sola resolución de la referencia débil por llamada (§EX)
	var c: Dictionary = _m._cartas_por_id.get(carta_id, {})
	if c.is_empty():
		return ""
	var tit := _m.gabinete.titular(String(c["categoria"]))
	return _m.gabinete.slot_de(tit) if tit != "" else ""


func _titulo(cid: String, x: Dictionary) -> String:
	var c: Dictionary = (_ref.get_ref() as MotorTurno)._cartas_por_id.get(cid, {})
	return String(c.get("titulo", x.get("nombre", cid)))


func _es_del_sector(carta_id: String, slot: String) -> bool:
	var _m: MotorTurno = _ref.get_ref()  # una sola resolución de la referencia débil por llamada (§EX)
	var c: Dictionary = _m._cartas_por_id.get(carta_id, {})
	if c.is_empty():
		return false
	var tit := _m.gabinete.titular(String(c["categoria"]))
	return tit != "" and _m.gabinete.slot_de(tit) == slot


func _prioritarios(slot: String, a: Dictionary) -> Array:
	## Ids de las propuestas prioritarias: las que marcaste (y siguen vivas) o, si no marcaste ninguna o ya terminaron todas, las primeras del
	## sector hasta el máximo.
	var vivos: Array = _sector(slot).map(func(x: Dictionary) -> String: return String(x["carta_id"]))
	var elegidas: Array = (a["prio"] as Array).filter(func(id: String) -> bool: return vivos.has(id))
	if not elegidas.is_empty() or not (a["prio"] as Array).is_empty() and not ReglasGuardado.rige((_ref.get_ref() as MotorTurno).estado, ReglasGuardado.GABINETE):
		return elegidas
	return vivos.slice(0, int(_cfg()["max_prioridades"]))


func _efecto(nivel: String, f: float) -> Dictionary:
	## Efecto semanal esperado del extra: días de avance de obras y de trámite de leyes (a prioridades y a su agenda propia) y baja de riesgo de ejecución.
	var ef: Dictionary = _cfg()["efecto_semanal"]
	var k := float(_cfg()["niveles"][nivel]["intensidad"])
	return {"dias_obra_prioridad": roundi(float(ef["dias_obra"]) * k * f), "dias_obra_propia": roundi(float(ef["dias_obra"]) * k * (1.0 - f)),
			"dias_ley_prioridad": roundi(float(ef["dias_ley"]) * k * f), "dias_ley_propia": roundi(float(ef["dias_ley"]) * k * (1.0 - f)),
			"riesgo_ejecucion": -float(ef["riesgo_ejecucion"]) * k * f}


func _verificar(slot: String, nivel: String, prio: Array) -> Dictionary:
	## Todas las comprobaciones sin cambiar nada; si falla: {ok:false, razon, mensaje, alternativa} (nunca un «no» seco).
	var _m: MotorTurno = _ref.get_ref()
	var c := _cfg()
	var e := _m.estado
	if e.etapa != "gobierno":
		return {"ok": false, "razon": "solo_en_gobierno", "mensaje": "El presupuesto extra a ministerios solo existe en el gobierno.", "alternativa": "Gana la elección para disponer del presupuesto."}
	if not c["niveles"].has(nivel):
		return {"ok": false, "razon": "nivel_desconocido", "mensaje": "Ese nivel de presupuesto no existe.", "alternativa": "Elige pequeño, medio o grande."}
	if _m.gabinete.de_ministerio(slot) == "":
		return {"ok": false, "razon": "ministerio_vacio", "mensaje": "Ese ministerio no tiene ministro.", "alternativa": "Nombra a un ministro en el gabinete primero."}
	if _activos().has(slot):
		return {"ok": false, "razon": "ya_activo", "mensaje": "Ese ministerio ya tiene presupuesto extra en curso.", "alternativa": "Espera a que termine la temporada."}
	var espera := semanas_libre(slot)
	if espera > 0:
		return {"ok": false, "razon": "enfriamiento_presupuesto", "mensaje": "Ese ministerio acaba de ejecutar un extra y debe rendir cuentas.", "alternativa": "Podrás darle otro en una semana." if espera == 1 else "Podrás darle otro en %d semanas." % espera, "semanas": espera}
	if _activos().size() >= int(c["max_simultaneos"]):
		return {"ok": false, "razon": "max_simultaneos", "mensaje": "Ya hay %d ministerios con presupuesto extra: más sería descontrol." % int(c["max_simultaneos"]), "alternativa": "Espera a que termine la temporada de alguno."}
	var items := _sector(slot)
	if items.is_empty():
		return {"ok": false, "razon": "sin_proyectos", "mensaje": "Ese ministerio no tiene proyectos tuyos en marcha: el dinero no tendría en qué usarse.", "alternativa": "Lanza una obra, una ley o una promesa de su sector y vuelve."}
	var vivos: Array = items.map(func(x: Dictionary) -> String: return String(x["carta_id"]))
	if prio.size() > int(c["max_prioridades"]) or not prio.all(func(id: String) -> bool: return vivos.has(id)):
		return {"ok": false, "razon": "prioridad_invalida", "mensaje": "Solo puedes priorizar hasta %d proyectos de ese sector." % int(c["max_prioridades"]), "alternativa": "Elige entre los proyectos del sector que aparecen en la ficha."}
	var n: Dictionary = c["niveles"][nivel]
	var fiscal := float(n["fiscal"])
	if gastado_anio() + fiscal > float(c["tope_anual_fiscal"]):
		var viable := _nivel_viable(slot)
		return {"ok": false, "razon": "tope_anual", "mensaje": "La regla fiscal limita los extras a %d puntos de fiscal por año y ya llevas %d." % [roundi(float(c["tope_anual_fiscal"])), roundi(gastado_anio())],
				"alternativa": ("Con un nivel «%s» sí alcanza." % viable) if viable != "" else "Espera al próximo año de gobierno.", "nivel_viable": viable}
	if e.ind("fiscal") - fiscal < float(c["piso_fiscal"]):
		var viable2 := _nivel_viable(slot)
		return {"ok": false, "razon": "piso_fiscal", "mensaje": "Las arcas no resisten: el fiscal quedaría bajo %d." % roundi(float(c["piso_fiscal"])),
				"alternativa": ("Con un nivel «%s» sí alcanza." % viable2) if viable2 != "" else "Recupera el fiscal antes de gastar más.", "nivel_viable": viable2}
	if e.ind("capital") < float(n["capital"]):
		return {"ok": false, "razon": "capital_insuficiente", "mensaje": "Te faltan %d puntos de capital político para negociar el extra." % ceili(float(n["capital"]) - e.ind("capital")), "alternativa": "Recupera capital o elige un nivel menor."}
	return {"ok": true}


func _nivel_barato() -> String:
	## El nivel de menor costo en fiscal (el que mejor explica por qué no se puede asignar nada).
	var mejor := ""
	for id in _cfg()["niveles"].keys():
		if mejor == "" or float(_cfg()["niveles"][id]["fiscal"]) < float(_cfg()["niveles"][mejor]["fiscal"]):
			mejor = String(id)
	return mejor


func _nivel_viable(_slot: String) -> String:
	## El nivel más alto que sí cabría hoy (fiscal, tope anual y capital); '' si ninguno.
	var _m: MotorTurno = _ref.get_ref()  # una sola resolución de la referencia débil por llamada (§EX)
	var c := _cfg()
	var mejor := ""
	var mejor_k := -1.0
	for id in c["niveles"].keys():
		var n: Dictionary = c["niveles"][id]
		if gastado_anio() + float(n["fiscal"]) <= float(c["tope_anual_fiscal"]) and _m.estado.ind("fiscal") - float(n["fiscal"]) >= float(c["piso_fiscal"]) \
				and _m.estado.ind("capital") >= float(n["capital"]) and float(n["intensidad"]) > mejor_k:
			mejor = String(id)
			mejor_k = float(n["intensidad"])
	return mejor


func niveles_posibles(slot: String) -> Array[String]:
	## Niveles de extra que se podrían asignar hoy a ese ministerio (de menor a mayor costo en fiscal); vacío si ninguno.
	var ord: Array = _cfg()["niveles"].keys()
	ord.sort_custom(func(a: String, b: String) -> bool: return float(_cfg()["niveles"][a]["fiscal"]) < float(_cfg()["niveles"][b]["fiscal"]))
	var res: Array[String] = []
	for id in ord:
		if bool(_verificar(slot, String(id), [])["ok"]):
			res.append(String(id))
	return res


func panel() -> Dictionary:
	## Solo lectura para la pestaña Gabinete: topes globales y, por ministerio con ministro, extra asignado, fracción alineada esperada, riesgo y efecto semanal.
	var _m: MotorTurno = _ref.get_ref()  # una sola resolución de la referencia débil por llamada (§EX)
	var c := _cfg()
	var filas: Array[Dictionary] = []
	var e := _m.estado
	var ids: Array = e.gabinete.duplicate()
	_memo_sectores = _sectores()  # panel() no cambia nada: los proyectos por ministerio se agrupan una vez
	for id in ids:
		var slot := _m.gabinete.slot_de(id)
		var mi: Dictionary = _m.catalogo_ministros[id]
		var act: Dictionary = _activos().get(slot, {})
		var f := fraccion_alineada(slot)
		var niv := String(act.get("nivel", "medio"))
		var items := _sector(slot)
		var posibles := niveles_posibles(slot)
		var v := _verificar(slot, String(posibles[0]) if not posibles.is_empty() else _nivel_barato(), [])
		filas.append({"slot": slot, "ministro_id": String(id), "alias": String(mi.get("alias", id)), "cartera": String(mi.get("cartera", slot)), "sector": String(mi["categoria_afin"]),
				"activo": not act.is_empty(), "nivel": String(act.get("nivel", "")), "semanas_restantes": maxi(0, int(act.get("hasta", 0)) - e.turno_actual) if not act.is_empty() else 0,
				"fraccion_alineada": f, "lealtad": _m.eventos.relacion_actor(slot), "afinidad": _m.gabinete.afinidad(id), "competencia": clampf(float(mi["bono_ejecucion"]) / float(c["autonomia"]["competencia_ref"]), 0.0, 1.0),
				"riesgo_desvio": (1.0 - f) * float(c["desvio"]["prob_base"]), "efecto_semanal": _efecto(niv, f),
				"prioridades": _prioritarios(slot, act) if not act.is_empty() else [], "candidatos": items, "puede_asignar": bool(v["ok"]), "niveles_posibles": posibles,
				"razon": String(v.get("razon", "")), "mensaje": String(v.get("mensaje", "")), "alternativa": String(v.get("alternativa", "")), "libre_en": semanas_libre(slot)})
	_memo_sectores = null
	return {"niveles": c["niveles"].duplicate(true), "tope_anual": float(c["tope_anual_fiscal"]), "gastado_anio": gastado_anio(), "piso_fiscal": float(c["piso_fiscal"]),
			"simultaneos": _activos().size(), "max_simultaneos": int(c["max_simultaneos"]), "max_prioridades": int(c["max_prioridades"]), "duracion_semanas": int(c["duracion_semanas"]),
			"fiscal": e.ind("fiscal"), "ministerios": filas}


func asignar(slot: String, nivel: String, prioridades: Array = []) -> Dictionary:
	## Asigna presupuesto extra a un ministerio por una temporada. prioridades: ids de cartas (obras, leyes o promesas de su sector; vacío = automático).
	var _m: MotorTurno = _ref.get_ref()  # una sola resolución de la referencia débil por llamada (§EX)
	var v := _verificar(slot, nivel, prioridades)
	if not bool(v["ok"]):
		return v
	var e := _m.estado
	var c := _cfg()
	var n: Dictionary = c["niveles"][nivel]
	e.registrar_entrada("presupuesto", {"accion": "asignar", "slot": slot, "nivel": nivel, "prio": prioridades.duplicate()})
	_m.fx.sumar_ind("fiscal", -float(n["fiscal"]), "presupuesto extra a un ministerio")
	if float(n["capital"]) > 0.0:
		_m.fx.sumar_ind("capital", -float(n["capital"]), "negociar el presupuesto extra")
	var p: Dictionary = e.presupuesto
	var act: Dictionary = p.get("activos", {})
	act[slot] = {"nivel": nivel, "desde": e.turno_actual, "hasta": e.turno_actual + int(c["duracion_semanas"]), "prio": prioridades.duplicate()}
	p["activos"] = act
	var gasto: Dictionary = p.get("gasto", {})
	gasto[_clave_anio()] = gastado_anio() + float(n["fiscal"])
	p["gasto"] = gasto
	e.presupuesto = p
	e.registrar_accion("presupuesto_asignado", {"slot": slot, "nivel": nivel})
	return {"ok": true, "slot": slot, "nivel": nivel, "fraccion_alineada": fraccion_alineada(slot), "hasta": int(act[slot]["hasta"])}


func fijar_prioridades(slot: String, prioridades: Array) -> Dictionary:
	## Cambia las prioridades de un ministerio con extra en curso (mismo máximo).
	var act := _activos()
	if not act.has(slot):
		return {"ok": false, "razon": "sin_extra_activo", "mensaje": "Ese ministerio no tiene presupuesto extra en curso.", "alternativa": "Asígnale uno primero."}
	var vivos: Array = _sector(slot).map(func(x: Dictionary) -> String: return String(x["carta_id"]))
	if prioridades.size() > int(_cfg()["max_prioridades"]) or not prioridades.all(func(id: String) -> bool: return vivos.has(id)):
		return {"ok": false, "razon": "prioridad_invalida", "mensaje": "Solo puedes priorizar hasta %d proyectos de ese sector." % int(_cfg()["max_prioridades"]), "alternativa": "Elige entre los proyectos del sector que aparecen en la ficha."}
	(_ref.get_ref() as MotorTurno).estado.registrar_entrada("presupuesto", {"accion": "prioridades", "slot": slot, "nivel": "", "prio": prioridades.duplicate()})
	act[slot]["prio"] = prioridades.duplicate()
	return {"ok": true}


func amanecer() -> void:
	## Cada semana de gobierno: cada ministerio con extra acelera obras y leyes de su sector (más las prioritarias, menos su agenda propia) y baja el riesgo de ejecución;
	## con probabilidad (1 - fracción alineada) hay un incidente (pide más, discrepa, filtra, desvía o renuncia). Al terminar la temporada queda en enfriamiento.
	var _m: MotorTurno = _ref.get_ref()  # una sola resolución de la referencia débil por llamada (§EX)
	var e := _m.estado
	_m.mod.ley_presupuestos.amanecer()  # meta de balance de la Ley de Presupuestos del año anterior (sistemas v3, G)
	if e.etapa != "gobierno" or _activos().is_empty():
		return
	var c := _cfg()
	var slots: Array = _activos().keys()
	slots.sort()
	for slot in slots:
		var act: Dictionary = _activos()[slot]
		if e.turno_actual >= int(act["hasta"]) or _m.gabinete.de_ministerio(String(slot)) == "":
			_terminar(String(slot))
			continue
		var f := fraccion_alineada(String(slot))
		var ef := _efecto(String(act["nivel"]), f)
		var prio := _prioritarios(String(slot), act)
		for obra in e.obras_en_curso:
			if _es_del_sector(String(obra["carta_id"]), String(slot)):
				var d: int = int(ef["dias_obra_prioridad"]) if prio.has(String(obra["carta_id"])) else int(ef["dias_obra_propia"])
				obra["dias_avanzados"] = mini(int(obra["dias_totales"]), int(obra["dias_avanzados"]) + d)
				obra["fase"] = MotorObras.fase_de(obra)  # la etapa que se ve es la de esos días, no la de la semana siguiente
		for p in e.proyectos_ley:
			if _es_del_sector(String(p["carta_id"]), String(slot)):
				var dl: int = int(ef["dias_ley_prioridad"]) if prio.has(String(p["carta_id"])) else int(ef["dias_ley_propia"])
				p["dia_votacion"] = maxi(e.dia_actual, int(p["dia_votacion"]) - dl)
		for p in e.agenda:  # las leyes de la agenda avanzan por etapas: el presupuesto adelanta el fin de la etapa en curso
			if String(p["etapa"]) != "" and _es_del_sector(String(p["carta_id"]), String(slot)):
				var da: int = int(ef["dias_ley_prioridad"]) if prio.has(String(p["carta_id"])) else int(ef["dias_ley_propia"])
				p["dia_etapa_fin"] = maxi(e.dia_actual, int(p["dia_etapa_fin"]) - da)
		for x in _m.mod.tecnologias.para_presupuesto().get(String(slot), []):  # n.º 40: el extra a Ciencia acelera sus investigaciones
			_m.mod.tecnologias.anotar_extra(String(x["tec"]), float(ef["dias_obra_prioridad"] if prio.has(String(x["carta_id"])) else ef["dias_obra_propia"]))
		_m.fx.sumar_ind("riesgo_ejecucion", float(ef["riesgo_ejecucion"]), "presupuesto extra bien dirigido")
		if _m.rng.randf() < (1.0 - f) * float(c["desvio"]["prob_base"]):
			_incidente(String(slot), f)


func dias_investigacion(tec: String) -> float:
	## Días por semana que hoy le suma el presupuesto extra a una investigación en curso, antes del tope (0 si Ciencia no tiene extra).
	var inv: Dictionary = (_ref.get_ref() as MotorTurno).mod.tecnologias.para_presupuesto()
	for slot in inv:
		for x in inv[slot]:
			if String(x["tec"]) == tec and _activos().has(slot):
				var act: Dictionary = _activos()[slot]
				if (_ref.get_ref() as MotorTurno).estado.turno_actual + 1 >= int(act["hasta"]):
					return 0.0  # al empezar la próxima semana la temporada ya terminó
				var ef := _efecto(String(act["nivel"]), fraccion_alineada(String(slot)))
				return float(ef["dias_obra_prioridad"] if _prioritarios(String(slot), act).has(String(x["carta_id"])) else ef["dias_obra_propia"])
	return 0.0


func dias_investigacion_nivel(slot: String, nivel: String) -> float:
	## Días por semana que un refuerzo de ese nivel le sumaría hoy a una investigación priorizada, ya con su tope (para elegir antes de pagar).
	return minf(float(_efecto(nivel, fraccion_alineada(slot))["dias_obra_prioridad"]), (_ref.get_ref() as MotorTurno).mod.tecnologias.tope_impulso())


func _incidente(slot: String, f: float) -> void:
	## El ministro usa parte del extra en su propia agenda y eso trae un incidente (pesos y efectos en data; la renuncia solo si la fracción alineada es muy baja).
	var _m: MotorTurno = _ref.get_ref()
	var d: Dictionary = _cfg()["desvio"]
	var opciones: Array = (d["eventos"] as Array).filter(func(x: Dictionary) -> bool: return not x.has("fraccion_max") or f <= float(x["fraccion_max"]))
	var total := 0.0
	for x in opciones:
		total += float(x["peso"])
	var r := _m.rng.randf() * total
	var elegido: Dictionary = opciones[opciones.size() - 1]
	for x in opciones:
		r -= float(x["peso"])
		if r <= 0.0:
			elegido = x
			break
	for ef in elegido["efectos"]:
		_m.fx.aplicar_efecto(ef, 1.0, "")
	_m.estado.registrar_accion("presupuesto_incidente", {"slot": slot, "evento": String(elegido["id"])})
	if bool(elegido.get("renuncia", false)):
		_m.gabinete.revisar_renuncia(slot, true)
		_terminar(slot)


func _terminar(slot: String) -> void:
	var _m: MotorTurno = _ref.get_ref()  # una sola resolución de la referencia débil por llamada (§EX)
	var p: Dictionary = _m.estado.presupuesto
	var act: Dictionary = p.get("activos", {})
	act.erase(slot)
	p["activos"] = act
	var libre: Dictionary = p.get("libre", {})
	libre[slot] = _m.estado.turno_actual + int(_cfg()["enfriamiento_semanas"])
	p["libre"] = libre
	_m.estado.presupuesto = p
	_m.estado.registrar_accion("presupuesto_terminado", {"slot": slot})
