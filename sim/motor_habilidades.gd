class_name MotorHabilidades
extends RefCounted
## Puntos de habilidad (sistemas v3, C; docs/DISENO_SISTEMAS_V3.md §C; pedido del usuario del 4-dic-2026: «puntso de habilidades»).
## Los puntos salen del legado de la carrera: cada gobierno cerrado da puntos según su tramo (LegadoCarrera.tramo) y, dentro del gobierno,
## cada umbral de promesas de campaña cumplidas es un hito que da un punto (con tope por mandato). Se gastan en un árbol de 4 ramas × 4
## niveles más el nodo «Ciencia» (gancho del 2º cupo de tecnologías). Los nodos dan modificadores pequeños sobre la dinámica semanal.
## Estado: estado.extra["habilidad"] = {nodos: [ids comprados], hitos: {ciclo: n}}; se crea solo al comprar o al alcanzar un hito.
## Los puntos ganados no se guardan: se recalculan de estado.carrera + hitos. Cada compra u «olvidar» es una entrada «ext» (módulo «habilidad»).
## Cifras en data/leyes.json › puntos_habilidad.
## §R14 (dueño, 23-dic-2026: «el arbol de habiliades ... merecen mas profunidad, poder hacer qe el persoanje pueda ser maxiado»): nivel 5 de
## maestría con poderes, sinergias, requisitos de carrera (req_cond), Prócer (sin_exclusion, tope_extra), habilidad oculta (HabilidadMaestria)
## y puntos por semestre brillante. Gancho para el modo carrera (PR #264): fijar_externos(fuente, n) suma puntos de otra fuente.

var _ref: WeakRef
var m: MotorTurno:
	get:
		return _ref.get_ref() as MotorTurno


func _init(p_motor: MotorTurno) -> void:
	_ref = weakref(p_motor)


var _cfg_c: Dictionary = {}  # caché de la sección de leyes (los datos no se reemplazan durante la partida; solo se ajustan en su lugar)


func _cfg() -> Dictionary:
	if _cfg_c.is_empty():
		_cfg_c = (_ref.get_ref() as MotorTurno).catalogo_leyes.get("puntos_habilidad", {})
	return _cfg_c


const _SIN_EXT := {"nodos": [], "hitos": {}}  # = estado.extra.habilidad antes de la primera compra o hito (solo lectura: _asegurar crea el propio)


func _ext() -> Dictionary:
	return (_ref.get_ref() as MotorTurno).estado.extra.get("habilidad", _SIN_EXT)  # sin armar un diccionario nuevo en cada llamada (§R12-R14 rendimiento)


func _asegurar() -> Dictionary:
	var _m: MotorTurno = _ref.get_ref()  # una sola resolución de la referencia débil por llamada (§EX)
	if not _m.estado.extra.has("habilidad"):
		_m.estado.extra["habilidad"] = {"nodos": [], "hitos": {}}
	return _m.estado.extra["habilidad"]


func comprados() -> Array:
	## Ids de los nodos comprados, en el orden en que se compraron.
	return _ext()["nodos"]


func puntos_legado() -> int:
	## Puntos que dejan los gobiernos cerrados de la carrera (tramo de legado × mult_puntos de la dificultad, hacia abajo).
	var _m: MotorTurno = _ref.get_ref()  # una sola resolución de la referencia débil por llamada (§EX)
	var c := _cfg()
	if c.is_empty():
		return 0
	var suma := 0
	for entrada in _m.estado.carrera:
		var t := LegadoCarrera.tramo(entrada, _m.catalogo_leyes["legado_carrera"])
		if not t.is_empty():
			suma += int(c["por_tramo"].get(String(t["id"]), 0))
	var nivel := String(_m.estado.partido.get("dificultad", _m.catalogo_leyes["dificultad"]["defecto"]))
	return floori(suma * float(c["mult_puntos"].get(nivel, 1.0)))


func hitos_actuales() -> int:
	## Hitos del gobierno en curso: umbrales de promesas de campaña cumplidas ya alcanzados (con tope por mandato).
	var _m: MotorTurno = _ref.get_ref()  # una sola resolución de la referencia débil por llamada (§EX)
	var c := _cfg()
	var total := _m.estado.promesas_campana.size()
	if c.is_empty() or _m.estado.etapa != "gobierno":
		return 0
	if total == 0:
		return _semestres_y_brillo(_m, c)
	var cumplidas := 0  # = total - promesas_pendientes().size(), sin armar el arreglo (§EX)
	for p in _m.estado.promesas_campana:
		if p.get("cumplida", false):
			cumplidas += 1
	var prop := float(cumplidas) / float(total)
	var n := 0
	for u in c["umbrales_hito"]:
		if prop >= float(u):
			n += int(c["por_hito"])
	return mini(n, int(c["tope_hitos_mandato"])) + _semestres_y_brillo(_m, c)


func _semestres_y_brillo(_m: MotorTurno, c: Dictionary) -> int:
	## = puntos_semestres() + puntos_brillo() en gobierno, sin resolver de nuevo el motor ni la configuración (§R12-R14 rendimiento).
	var n := 0
	if c.has("semanas_semestre"):
		n = mini(_m.estado.turno_actual / int(c["semanas_semestre"]), int(c["tope_semestres_mandato"])) * int(c["por_semestre"])
	var sb: Dictionary = c.get("semestre_brillante", _VACIO)
	if not sb.is_empty():
		var br: Array = _m.estado.extra.get("habilidad", _SIN_EXT).get("brillo", _VACIO).get(str(_m.estado.ciclo), _VACIA)
		n += mini(br.size(), int(sb["tope_mandato"])) * int(sb["por_semestre"])
	return n


func puntos_semestres() -> int:
	## §R8: puntos por semestre de gobierno cumplido (por_semestre cada semanas_semestre semanas, con tope por mandato).
	var _m: MotorTurno = _ref.get_ref()
	var c := _cfg()
	if not c.has("semanas_semestre") or _m.estado.etapa != "gobierno":
		return 0
	return mini(_m.estado.turno_actual / int(c["semanas_semestre"]), int(c["tope_semestres_mandato"])) * int(c["por_semestre"])


func puntos_hitos() -> int:
	## Puntos por hitos de todos los gobiernos (los cerrados quedan anotados en estado.extra).
	var suma := 0
	var h: Dictionary = _ext()["hitos"]
	for k in h:
		suma += int(h[k])
	return suma


func puntos_ganados() -> int:
	## Total de puntos ganados en la carrera (legado + hitos + puntos de otras fuentes, §R14).
	return puntos_legado() + puntos_hitos() + puntos_externos()


func puntos_externos(fuente: String = "") -> int:
	## §R14, gancho para el modo carrera (PR #264): puntos que otra parte del juego fijó con fijar_externos (con `fuente`, solo los suyos).
	var suma := 0
	var ex: Dictionary = _ext().get("externos", _VACIO)
	if fuente != "":
		return int(ex.get(fuente, 0))
	for k in ex:
		suma += int(ex[k])
	return suma


func fijar_externos(fuente: String, n: int) -> void:
	## §R14: fija (no suma) los puntos que da una fuente externa al árbol, p. ej. fijar_externos("carrera", 3). Idempotente: el replay puede
	## volver a llamarlo con el mismo valor. El llamador debe ser determinista (se reproduce con su propia entrada).
	(_asegurar() as Dictionary).get_or_add("externos", {})[fuente] = n


const _VACIO := {}
const _VACIA: Array = []


func brillo_actual() -> int:
	## §R14: semestres de este gobierno que cerraron con la aprobación sobre semestre_brillante.umbral_aprobacion.
	var _m: MotorTurno = _ref.get_ref()
	return (_ext().get("brillo", _VACIO).get(str(_m.estado.ciclo), []) as Array).size()


func puntos_brillo() -> int:
	## §R14: puntos por semestres brillantes del gobierno en curso (por_semestre cada uno, hasta tope_mandato).
	var sb: Dictionary = _cfg().get("semestre_brillante", _VACIO)
	if sb.is_empty():
		return 0
	return mini(brillo_actual(), int(sb["tope_mandato"])) * int(sb["por_semestre"])


func puntos_gastados() -> int:
	## Suma del costo de los nodos comprados.
	var suma := 0
	for id in comprados():
		suma += int(_cfg()["nodos"][id]["costo"])
	return suma


func disponibles() -> int:
	## Puntos que puedes gastar ahora.
	return puntos_ganados() - puntos_gastados()


func mod(clave: String) -> float:
	## Modificador total de una clave (p. ej. "cohesion_desgaste", "cupos_tecnologia") sumando los nodos comprados. Las claves
	## porcentuales se acotan a ±(tope_mod_indicador + tope_extra de Prócer y Leyenda, §R14); los cupos se suman enteros.
	var c := _cfg()
	var suma := suma_mod(clave)
	if clave.begins_with("cupos_"):
		return suma
	var tope := float(c["tope_mod_indicador"]) + suma_mod("tope_extra")
	return clampf(suma, -tope, tope)


func suma_mod(clave: String) -> float:
	## Suma sin tope de una clave de mods de los nodos comprados (§R14: tope_extra, sin_exclusion, logros_sin_tope).
	var c := _cfg()
	var suma := 0.0
	for id in comprados():
		suma += float(c["nodos"][id]["mods"].get(clave, 0.0))
	return suma


func verificar(id: String) -> Dictionary:
	## ¿Se puede comprar el nodo `id`? {ok} o {ok:false, razon}.
	var _m: MotorTurno = _ref.get_ref()  # una sola resolución de la referencia débil por llamada (§EX)
	var c := _cfg()
	if c.is_empty() or not c["nodos"].has(id):
		return {"ok": false, "razon": "hab_invalida"}
	if comprados().has(id):
		return {"ok": false, "razon": "hab_ya_comprada"}
	if bool(c["nodos"][id].get("oculto", false)) and not _m.mod.maestria.revelada():  # §R14: la habilidad oculta
		return {"ok": false, "razon": "hab_oculta"}
	for r in c["nodos"][id]["req"]:
		if not comprados().has(String(r)):
			return {"ok": false, "razon": "hab_sin_requisito"}
	for cond in c["nodos"][id].get("req_cond", []):  # §R14: requisitos de carrera (p. ej. dos ramas hasta el nivel 4)
		if not _m.mod.maestria.cumple(cond):
			return {"ok": false, "razon": "hab_sin_carrera"}
	for ex in c.get("excluyentes", []) if suma_mod("sin_exclusion") <= 0.0 else []:  # §R12: el nivel avanzado de una rama cierra el de su rival (§R14: Prócer lo abre)
		for lado in [["a", "b"], ["b", "a"]]:
			if (ex[lado[0]] as Array).has(id) and (ex[lado[1]] as Array).any(func(x: Variant) -> bool: return comprados().has(String(x))):
				return {"ok": false, "razon": "hab_excluida"}
	if _m.mod.evolucion.experiencia() < int(c["nodos"][id].get("exp_min", 0)):  # nodos de personaje (V3-23)
		return {"ok": false, "razon": "hab_sin_experiencia"}
	if disponibles() < int(c["nodos"][id]["costo"]):
		return {"ok": false, "razon": "hab_sin_puntos"}
	return {"ok": true}


func comprar(id: String) -> Dictionary:
	## Compra el nodo `id`. {ok} o {ok:false, razon} sin cambiar nada.
	var v := verificar(id)
	if not bool(v["ok"]):
		return v
	(_ref.get_ref() as MotorTurno).estado.registrar_entrada("ext", {"modulo": "habilidad", "accion": "comprar", "a": id, "b": ""})
	_comprar(id)
	return {"ok": true}


func _comprar(id: String) -> void:
	(_asegurar()["nodos"] as Array).append(id)
	_invalidar_reglas()
	(_ref.get_ref() as MotorTurno).estado.registrar_accion("habilidad", {"accion": "comprar", "id": id})


func _invalidar_reglas() -> void:
	var _m: MotorTurno = _ref.get_ref()
	if _m.mod != null and _m.mod.reglas != null:
		_m.mod.reglas.invalidar()


func verificar_olvidar() -> Dictionary:
	## ¿Se puede «olvidar» (devolver todos los puntos)? Solo entre gobiernos.
	if (_ref.get_ref() as MotorTurno).estado.etapa == "gobierno":
		return {"ok": false, "razon": "hab_olvidar_en_gobierno"}
	if comprados().is_empty():
		return {"ok": false, "razon": "hab_nada_que_olvidar"}
	return {"ok": true}


func olvidar() -> Dictionary:
	## Devuelve todos los puntos gastados. {ok} o {ok:false, razon}.
	var v := verificar_olvidar()
	if not bool(v["ok"]):
		return v
	(_ref.get_ref() as MotorTurno).estado.registrar_entrada("ext", {"modulo": "habilidad", "accion": "olvidar", "a": "", "b": ""})
	_olvidar()
	return {"ok": true}


func _olvidar() -> void:
	(_asegurar()["nodos"] as Array).clear()
	_invalidar_reglas()
	(_ref.get_ref() as MotorTurno).estado.registrar_accion("habilidad", {"accion": "olvidar", "id": ""})


func arbol() -> Array[Dictionary]:
	## Salida para la UI: nodos con {id, rama, nivel, nombre, texto, costo, exp_min, comprado, motivo (""= se puede comprar), oculto (sin revelar:
	## nombre «???» y texto de pista), faltan (nombres de los requisitos que faltan), abre (nombres de los nodos que lo piden), poder (nombre o "")}.
	var res: Array[Dictionary] = []
	var c := _cfg()
	if c.is_empty():
		return res
	var mae := (_ref.get_ref() as MotorTurno).mod.maestria
	var oc: Dictionary = c.get("oculta", _VACIO)
	for id in c["nodos"]:
		var n: Dictionary = c["nodos"][id]
		var comp := comprados().has(id)
		var tapado := bool(n.get("oculto", false)) and not mae.revelada()
		var faltan: Array[String] = []
		for r in n["req"]:
			if not comprados().has(String(r)):
				faltan.append(String(c["nodos"][r]["nombre"]))
		var abre: Array[String] = []
		for id2 in c["nodos"]:
			if (c["nodos"][id2]["req"] as Array).has(id) and not bool(c["nodos"][id2].get("oculto", false)):
				abre.append(String(c["nodos"][id2]["nombre"]))
		res.append({"id": id, "rama": String(n["rama"]), "nivel": int(n.get("nivel", 1)), "costo": int(n["costo"]), "exp_min": int(n.get("exp_min", 0)),
				"nombre": String(oc.get("nombre_oculto", "?")) if tapado else String(n["nombre"]), "texto": String(oc.get("pista", "")) if tapado else String(n["texto"]),
				"oculto": tapado, "comprado": comp, "motivo": "" if comp else String(verificar(id).get("razon", "")), "faltan": faltan, "abre": abre,
				"poder": "" if tapado or not n.has("poder") else String(n["poder"]["nombre"])})
	return res


func maximo() -> Dictionary:
	## §R14: cuánto falta para el personaje maximizado: {nodos, total, puntos_faltan} (puntos que cuestan los nodos sin comprar).
	var c := _cfg()
	var falta := 0
	for id in c.get("nodos", _VACIO):
		if not comprados().has(id):
			falta += int(c["nodos"][id]["costo"])
	return {"nodos": comprados().size(), "total": (c.get("nodos", _VACIO) as Dictionary).size(), "puntos_faltan": falta}


func amanecer() -> void:
	## Cada semana de gobierno: anota los hitos nuevos del mandato y aplica los modificadores de los nodos sobre la dinámica semanal.
	var _m: MotorTurno = _ref.get_ref()  # una sola resolución de la referencia débil por llamada (§EX)
	var c := _cfg()
	if c.is_empty() or _m.estado.etapa != "gobierno":
		return
	if _m.estado.turno_actual > 0 and not (c.get("semestre_brillante", _VACIO) as Dictionary).is_empty() and _m.estado.turno_actual % int(c["semanas_semestre"]) == 0:
		_brillo(c)  # solo al cerrar un semestre (las demás semanas _brillo no hace nada)
	var h := hitos_actuales()
	var clave := str(_m.estado.ciclo)
	var x: Dictionary = _m.estado.extra.get("habilidad", _SIN_EXT)  # = _ext(), resuelto una vez
	if h > int(x["hitos"].get(clave, 0)):
		x = _asegurar()
		x["hitos"][clave] = h
		_m.estado.registrar_accion("habilidad", {"accion": "hito", "id": clave})
	_m.mod.maestria.amanecer()
	if (x["nodos"] as Array).is_empty():
		return
	var d: Dictionary = _m.catalogo_leyes["dinamica"]
	var motivo := String(c["texto_motivo"])
	var coh := mod("cohesion_desgaste")
	if coh != 0.0:  # regen_cohesion_semanal es negativo (desgaste): un mod negativo lo reduce
		_m.fx.sumar_ind("cohesion", float(d["regen_cohesion_semanal"]) * coh, motivo)
	var apr := mod("aprobacion_desgaste")
	if apr != 0.0:
		_m.fx.delta_aprobacion(-float(d["desgaste_aprobacion_semanal"]) * apr, "")  # mod negativo = menos desgaste: devuelve parte del desgaste (revisión 16-dic: antes restaba)
	var cap := mod("capital_regen")
	if cap != 0.0:
		_m.fx.sumar_ind("capital", float(d["regen_capital_semanal"]) * cap, motivo)
	var fs := mod("fiscal_semanal")  # Fondo soberano y Regla de superávit (§DU): caja fija por semana
	if fs != 0.0:
		_m.fx.sumar_ind("fiscal", fs, motivo)
	var fis := mod("fiscal_regen")
	if fis != 0.0:
		_m.fx.sumar_ind("fiscal", float(d["regen_fiscal_semanal"]) * fis, motivo)


func _brillo(c: Dictionary) -> void:
	## §R14: al cerrar cada semestre de gobierno con la aprobación sobre el umbral, lo anota (una vez por semestre) en extra.habilidad.brillo.
	var _m: MotorTurno = _ref.get_ref()
	var sb: Dictionary = c.get("semestre_brillante", _VACIO)
	var t := _m.estado.turno_actual
	if sb.is_empty() or t <= 0 or t % int(c["semanas_semestre"]) != 0 or _m.estado.ind("aprobacion") < float(sb["umbral_aprobacion"]):
		return
	var b: Dictionary = (_asegurar() as Dictionary).get_or_add("brillo", {})
	var lista: Array = b.get_or_add(str(_m.estado.ciclo), [])
	var sem := t / int(c["semanas_semestre"])
	if not lista.has(sem):
		lista.append(sem)


func reproducir(ent: Dictionary) -> void:
	## Replay de una entrada «ext» del módulo habilidad.
	if String(ent["accion"]) == "poder":  # §R14
		(_ref.get_ref() as MotorTurno).mod.maestria.reproducir(ent)
	elif String(ent["accion"]) == "comprar" and bool(verificar(String(ent["a"]))["ok"]):
		_comprar(String(ent["a"]))
	elif String(ent["accion"]) == "olvidar" and bool(verificar_olvidar()["ok"]):
		_olvidar()
