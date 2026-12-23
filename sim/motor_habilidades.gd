class_name MotorHabilidades
extends RefCounted
## Puntos de habilidad (sistemas v3, C; docs/DISENO_SISTEMAS_V3.md §C; pedido del usuario del 4-dic-2026: «puntso de habilidades»).
## Los puntos salen del legado de la carrera: cada gobierno cerrado da puntos según su tramo (LegadoCarrera.tramo) y, dentro del gobierno,
## cada umbral de promesas de campaña cumplidas es un hito que da un punto (con tope por mandato). Se gastan en un árbol de 4 ramas × 4
## niveles más el nodo «Ciencia» (gancho del 2º cupo de tecnologías). Los nodos dan modificadores pequeños sobre la dinámica semanal.
## Estado: estado.extra["habilidad"] = {nodos: [ids comprados], hitos: {ciclo: n}}; se crea solo al comprar o al alcanzar un hito.
## Los puntos ganados no se guardan: se recalculan de estado.carrera + hitos. Cada compra u «olvidar» es una entrada «ext» (módulo «habilidad»).
## Cifras en data/leyes.json › puntos_habilidad.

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


func _ext() -> Dictionary:
	return (_ref.get_ref() as MotorTurno).estado.extra.get("habilidad", {"nodos": [], "hitos": {}})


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
		return puntos_semestres()
	var cumplidas := 0  # = total - promesas_pendientes().size(), sin armar el arreglo (§EX)
	for p in _m.estado.promesas_campana:
		if bool(p.get("cumplida", false)):
			cumplidas += 1
	var prop := float(cumplidas) / float(total)
	var n := 0
	for u in c["umbrales_hito"]:
		if prop >= float(u):
			n += int(c["por_hito"])
	return mini(n, int(c["tope_hitos_mandato"])) + puntos_semestres()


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
	## Total de puntos ganados en la carrera (legado + hitos).
	return puntos_legado() + puntos_hitos()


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
	## porcentuales se acotan a ±tope_mod_indicador; los cupos se suman enteros.
	var c := _cfg()
	var suma := 0.0
	for id in comprados():
		suma += float(c["nodos"][id]["mods"].get(clave, 0.0))
	if clave.begins_with("cupos_"):
		return suma
	return clampf(suma, -float(c["tope_mod_indicador"]), float(c["tope_mod_indicador"]))


func verificar(id: String) -> Dictionary:
	## ¿Se puede comprar el nodo `id`? {ok} o {ok:false, razon}.
	var _m: MotorTurno = _ref.get_ref()  # una sola resolución de la referencia débil por llamada (§EX)
	var c := _cfg()
	if c.is_empty() or not c["nodos"].has(id):
		return {"ok": false, "razon": "hab_invalida"}
	if comprados().has(id):
		return {"ok": false, "razon": "hab_ya_comprada"}
	for r in c["nodos"][id]["req"]:
		if not comprados().has(String(r)):
			return {"ok": false, "razon": "hab_sin_requisito"}
	for ex in c.get("excluyentes", []):  # §R12: el nivel avanzado de una rama cierra el de su rival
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
	(_ref.get_ref() as MotorTurno).estado.registrar_accion("habilidad", {"accion": "comprar", "id": id})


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
	(_ref.get_ref() as MotorTurno).estado.registrar_accion("habilidad", {"accion": "olvidar", "id": ""})


func arbol() -> Array[Dictionary]:
	## Salida para la UI: nodos con {id, rama, nombre, texto, costo, comprado, motivo} (motivo "" = se puede comprar).
	var res: Array[Dictionary] = []
	var c := _cfg()
	if c.is_empty():
		return res
	for id in c["nodos"]:
		var n: Dictionary = c["nodos"][id]
		var comp := comprados().has(id)
		res.append({"id": id, "rama": String(n["rama"]), "nombre": String(n["nombre"]), "texto": String(n["texto"]), "costo": int(n["costo"]), "exp_min": int(n.get("exp_min", 0)),
				"comprado": comp, "motivo": "" if comp else String(verificar(id).get("razon", ""))})
	return res


func amanecer() -> void:
	## Cada semana de gobierno: anota los hitos nuevos del mandato y aplica los modificadores de los nodos sobre la dinámica semanal.
	var _m: MotorTurno = _ref.get_ref()  # una sola resolución de la referencia débil por llamada (§EX)
	var c := _cfg()
	if c.is_empty() or _m.estado.etapa != "gobierno":
		return
	var h := hitos_actuales()
	var clave := str(_m.estado.ciclo)
	var x: Dictionary = _m.estado.extra.get("habilidad", {"nodos": [], "hitos": {}})  # = _ext(), resuelto una vez
	if h > int(x["hitos"].get(clave, 0)):
		x = _asegurar()
		x["hitos"][clave] = h
		_m.estado.registrar_accion("habilidad", {"accion": "hito", "id": clave})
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


func reproducir(ent: Dictionary) -> void:
	## Replay de una entrada «ext» del módulo habilidad.
	if String(ent["accion"]) == "comprar" and bool(verificar(String(ent["a"]))["ok"]):
		_comprar(String(ent["a"]))
	elif String(ent["accion"]) == "olvidar" and bool(verificar_olvidar()["ok"]):
		_olvidar()
