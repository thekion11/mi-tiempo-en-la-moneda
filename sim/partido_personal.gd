class_name PartidoPersonal
extends RefCounted
## Organigrama y primeros empleados del partido (dueño, 16-dic-2026, docs/DECISIONES.md §R12-estructura: «no se puede organizar la estcutyra y
## decidir los primeros empelados en base a curruculum»). Amplía los cargos de §ER (sim/partido_estructura.gd):
## - Organigrama: cada cargo depende de una jefatura (presidencia, secretaría general o jefatura de campaña); en la semana del partido el
##   jugador crea los cargos opcionales (jefatura de campaña, coordinación territorial), los suprime si están vacíos y cambia de quién
##   depende cada uno (sin ciclos). Cada semana de la etapa previa y la campaña: un cargo ocupado cuya jefatura está vacante rinde la mitad
##   de su efecto semanal y resta cohesión; una jefatura con más de tramo_max cargos directos resta cohesión.
## - Currículum: cada figura de cargos › figuras_partido trae edad, estudios, trayectoria, fortalezas, riesgos y pretensión. Rinde
##   x multiplicador_oficio en su oficio, x multiplicador_fortaleza en sus fortalezas; la pretensión se paga en capital al contratarla y
##   su riesgo es la probabilidad semanal de un escándalo (una vez por persona; tirada FNV por semilla, semana y persona: sin RNG).
## Cifras ilustrativas en data/leyes.json › partido_estructura › cargos (organigrama, escandalo, puestos.*.semanal).
## Estado: estado.extra["partido_personal"] = {ciclo, creados: [puesto], depende: {puesto: jefatura}, escandalos: {figura: semana}}; se
## crea con la primera decisión o el primer escándalo (las partidas sin ellos no cambian de huella). Las decisiones son entradas «ext» del
## módulo «personal» (accion crear | suprimir | depende, a = puesto, b = jefatura). La contratación sigue siendo partido_org «cargo».

const MODULO := "personal"
const _NADA := {}

var _ref: WeakRef


func _init(p_motor: MotorTurno) -> void:
	_ref = weakref(p_motor)


func _cc() -> Dictionary:
	return (_ref.get_ref() as MotorTurno).mod.partido.cfg().get("cargos", _NADA)


func _org() -> Dictionary:
	return _cc().get("organigrama", _NADA)


func _st() -> Dictionary:
	var _m: MotorTurno = _ref.get_ref()
	var st: Dictionary = _m.estado.extra.get("partido_personal", _NADA)
	return st if int(st.get("ciclo", -1)) == _m.estado.ciclo else _NADA


func _st_rw() -> Dictionary:
	var _m: MotorTurno = _ref.get_ref()
	if _st().is_empty():
		_m.estado.extra["partido_personal"] = {"ciclo": _m.estado.ciclo, "creados": [], "depende": {}, "escandalos": {}}
	return _m.estado.extra["partido_personal"]


func activo() -> bool:
	## ¿Hay organigrama en los datos y partido estructurado en este periodo?
	return not _org().is_empty() and (_ref.get_ref() as MotorTurno).mod.partido.activa()


func existe(puesto: String) -> bool:
	## ¿El cargo existe en el organigrama? Los no opcionales siempre; los opcionales si el jugador los creó.
	var p: Dictionary = _cc().get("puestos", _NADA).get(puesto, _NADA)
	if p.is_empty():
		return false
	return not bool(p.get("opcional", false)) or (_st().get("creados", []) as Array).has(puesto)


func puestos() -> Array[String]:
	## Cargos que existen hoy, en el orden de los datos.
	var r: Array[String] = []
	for k in _cc().get("puestos", _NADA):
		if existe(String(k)):
			r.append(String(k))
	return r


func opcionales() -> Array[String]:
	## Cargos opcionales que aún no existen (se pueden crear en la semana del partido).
	var r: Array[String] = []
	for k in _cc().get("puestos", _NADA):
		if bool(_cc()["puestos"][k].get("opcional", false)) and not existe(String(k)):
			r.append(String(k))
	return r


func jefe(puesto: String) -> String:
	## Jefatura de la que depende el cargo («» para la raíz).
	var d: Dictionary = _st().get("depende", _NADA)
	return String(d[puesto]) if d.has(puesto) else String(_cc().get("puestos", _NADA).get(puesto, _NADA).get("depende_de", ""))


func directos(jefatura: String) -> Array[String]:
	## Cargos existentes que dependen directamente de `jefatura`.
	var r: Array[String] = []
	for p in puestos():
		if jefe(p) == jefatura:
			r.append(p)
	return r


func opciones_jefe(puesto: String) -> Array[String]:
	## Jefaturas existentes de las que `puesto` puede depender sin formar un ciclo (vacío para la raíz).
	var r: Array[String] = []
	if jefe(puesto) == "":
		return r
	for j in _org().get("jefaturas", []):
		var jj := String(j)
		if jj != puesto and existe(jj) and not _debajo(jj, puesto):
			r.append(jj)
	return r


func _debajo(a: String, b: String) -> bool:
	## ¿`a` está bajo `b` en la cadena de mando?
	var x := jefe(a)
	var tope := 8  # profundidad máxima de la cadena de mando (algoritmo: corta un ciclo de datos corruptos)
	while x != "" and tope > 0:
		if x == b:
			return true
		x = jefe(x)
		tope -= 1
	return false


func rinde(puesto: String, figura_id: String) -> float:
	## Multiplicador del efecto de la figura en el cargo: oficio > fortaleza > 1.
	var f: Dictionary = (_ref.get_ref() as MotorTurno).mod.partido.figuras_partido().get(figura_id, _NADA)
	if String(f.get("oficio", "")) == puesto:
		return float(_cc().get("multiplicador_oficio", 1.0))
	return float(_cc().get("multiplicador_fortaleza", 1.0)) if (f.get("fortalezas", []) as Array).has(puesto) else 1.0


func pretension(figura_id: String) -> float:
	## Capital que cuesta contratar a la figura.
	return float((_ref.get_ref() as MotorTurno).mod.partido.figuras_partido().get(figura_id, _NADA).get("pretension", 0.0))


func nivel_riesgo(figura_id: String) -> String:
	## «bajo», «medio» o «alto» según su probabilidad semanal de escándalo.
	var r := float((_ref.get_ref() as MotorTurno).mod.partido.figuras_partido().get(figura_id, _NADA).get("riesgo", 0.0))
	var e: Dictionary = _cc().get("escandalo", _NADA)
	return "alto" if r >= float(e.get("umbral_alto", 1.0)) else ("medio" if r >= float(e.get("umbral_medio", 1.0)) else "bajo")


func escandalo(figura_id: String) -> int:
	## Semana absoluta del escándalo de la figura (−1 si no hubo).
	return int(_st().get("escandalos", _NADA).get(figura_id, -1))


func sin_jefatura(puesto: String) -> bool:
	## ¿El cargo depende de una jefatura vacante?
	var j := jefe(puesto)
	return j != "" and (_ref.get_ref() as MotorTurno).mod.partido.cargo(j).is_empty()


func sobre_tramo(jefatura: String) -> bool:
	## ¿La jefatura tiene más cargos directos de los que conviene?
	return directos(jefatura).size() > int(_org().get("tramo_max", 1000))


func verificar(accion: String, puesto: String, jefatura: String = "") -> Dictionary:
	## {ok} o {ok: false, razon}: solo en la semana del partido; crear un opcional, suprimir uno vacío sin dependientes o cambiar su jefatura.
	var _m: MotorTurno = _ref.get_ref()
	if not activo() or not _m.mod.previa.es_semana_partido():
		return {"ok": false, "razon": "fuera_semana_partido"}
	var p: Dictionary = _cc().get("puestos", _NADA).get(puesto, _NADA)
	if p.is_empty():
		return {"ok": false, "razon": "opcion_invalida"}
	if accion == "crear":
		return {"ok": true} if bool(p.get("opcional", false)) and not existe(puesto) else {"ok": false, "razon": "opcion_invalida"}
	if not existe(puesto):
		return {"ok": false, "razon": "cargo_no_creado"}
	if accion == "suprimir":
		if not bool(p.get("opcional", false)):
			return {"ok": false, "razon": "opcion_invalida"}
		if not _m.mod.partido.cargo(puesto).is_empty():
			return {"ok": false, "razon": "cargo_ocupado"}
		return {"ok": false, "razon": "cargo_con_dependientes"} if not directos(puesto).is_empty() else {"ok": true}
	if accion == "depende":
		return {"ok": true} if opciones_jefe(puesto).has(jefatura) and jefatura != jefe(puesto) else {"ok": false, "razon": "organigrama_ciclo"}
	return {"ok": false, "razon": "opcion_invalida"}


func actuar(accion: String, puesto: String, jefatura: String = "") -> Dictionary:
	## Crea, suprime o cambia la jefatura de un cargo. Sin costo; se registra la entrada «ext» del módulo «personal».
	var v := verificar(accion, puesto, jefatura)
	if not bool(v["ok"]):
		return v
	(_ref.get_ref() as MotorTurno).estado.registrar_entrada("ext", {"modulo": MODULO, "accion": accion, "a": puesto, "b": jefatura})
	_aplicar(accion, puesto, jefatura)
	return {"ok": true}


func reproducir(ent: Dictionary) -> void:
	## Replay de una decisión del organigrama.
	if bool(verificar(String(ent["accion"]), String(ent["a"]), String(ent["b"]))["ok"]):
		_aplicar(String(ent["accion"]), String(ent["a"]), String(ent["b"]))


func _aplicar(accion: String, puesto: String, jefatura: String) -> void:
	var st := _st_rw()
	if accion == "crear":
		(st["creados"] as Array).append(puesto)
	elif accion == "suprimir":
		(st["creados"] as Array).erase(puesto)
		(st["depende"] as Dictionary).erase(puesto)
	else:
		st["depende"][puesto] = jefatura
	(_ref.get_ref() as MotorTurno).estado.registrar_accion("partido_personal", {"accion": accion, "puesto": puesto, "jefatura": jefatura})


func al_contratar(figura_id: String) -> void:
	## Lo llama PartidoEstructura al asignar un cargo: cobra la pretensión en capital.
	var p := pretension(figura_id)
	if p > 0.0:
		(_ref.get_ref() as MotorTurno).fx.sumar_ind("capital", -p, "Pretensión de " + String((_ref.get_ref() as MotorTurno).mod.partido.figuras_partido()[figura_id]["nombre"]))


func efecto_semanal() -> Dictionary:
	## Lo que el organigrama hará al cerrar la semana, sin aplicarlo: {aprobacion, militantes, cohesion}.
	var po := (_ref.get_ref() as MotorTurno).mod.partido
	var org := _org()
	var r := {"aprobacion": 0.0, "militantes": 0.0, "cohesion": 0.0}
	if not activo():
		return r
	for p in puestos():
		var ocupan := po.cargo(p)
		if p in org.get("jefaturas", []) and sobre_tramo(p):
			r["cohesion"] += float(org.get("cohesion_tramo", 0.0))
		if ocupan.is_empty():
			continue
		var sj := sin_jefatura(p)
		if sj:
			r["cohesion"] += float(org.get("cohesion_sin_jefatura", 0.0))
		var k := float(org.get("factor_sin_jefatura", 1.0)) if sj else 1.0
		var sem: Dictionary = _cc()["puestos"][p].get("semanal", _NADA)
		for id in ocupan:
			for ind in ["aprobacion", "militantes"]:
				r[ind] += float(sem.get(ind, 0.0)) * rinde(p, String(id)) * k
	return r


func semana() -> void:
	## Cierre de semana de la etapa previa o de la campaña (hasta la elección parlamentaria): efectos semanales de los cargos según el
	## organigrama, penalidades de cohesión y tiradas de escándalo de las personas contratadas.
	var _m: MotorTurno = _ref.get_ref()
	var po := _m.mod.partido
	if not activo() or float(po.vista()["fondos"]) >= 0.0:
		return
	var ef := efecto_semanal()
	if float(ef["aprobacion"]) != 0.0:
		_m.fx.sumar_ind("aprobacion", float(ef["aprobacion"]), "Jefatura de campaña del partido")
	if float(ef["militantes"]) != 0.0:
		po.sumar_militantes(float(ef["militantes"]))
	if float(ef["cohesion"]) != 0.0:
		_m.fx.sumar_ind("cohesion", float(ef["cohesion"]), "Organigrama del partido")
	var figs := po.figuras_partido()
	var esc: Dictionary = _cc().get("escandalo", _NADA)
	var sabs := _m.eventos.semana_abs()
	for p in puestos():
		for id in po.cargo(p):
			var fid := String(id)
			var riesgo := float(figs.get(fid, _NADA).get("riesgo", 0.0))
			if riesgo <= 0.0 or escandalo(fid) >= 0:
				continue
			var tiro := float(Huella.fnv32("esc:%d:%d:%d:%s" % [_m.estado.semilla, _m.estado.ciclo, sabs, fid]) % 10000) / 10000.0
			if tiro < riesgo:
				_st_rw()["escandalos"][fid] = sabs
				var motivo := "Escándalo en el partido: " + String(figs[fid]["nombre"])
				_m.fx.sumar_ind("aprobacion", float(esc.get("aprobacion", 0.0)), motivo)
				_m.fx.sumar_ind("cohesion", float(esc.get("cohesion", 0.0)), motivo)
				_m.estado.registrar_accion("escandalo_partido", {"figura": fid, "puesto": p})


func vista() -> Array[Dictionary]:
	## Organigrama para la interfaz en orden de árbol (raíz primero): [{puesto, nivel, jefe, ocupan, sin_jefatura, sobre_tramo, directos}].
	var r: Array[Dictionary] = []
	for p in puestos():
		if jefe(p) == "" or not existe(jefe(p)):
			_rama(p, 0, r)
	return r


func _rama(p: String, nivel: int, r: Array[Dictionary]) -> void:
	if nivel > 8:
		return
	r.append({"puesto": p, "nivel": nivel, "jefe": jefe(p), "ocupan": (_ref.get_ref() as MotorTurno).mod.partido.cargo(p), "sin_jefatura": sin_jefatura(p), "sobre_tramo": sobre_tramo(p), "directos": directos(p).size()})
	for h in directos(p):
		_rama(h, nivel + 1, r)


func candidatos(puesto: String) -> Array[String]:
	## Figuras sin cargo, ordenadas para comparar en ese cargo: mejor rendimiento primero y, a igualdad, menor pretensión.
	var po := (_ref.get_ref() as MotorTurno).mod.partido
	var r: Array[String] = []
	for k in po.figuras_partido():
		if po.cargo_de(String(k)) == "":
			r.append(String(k))
	r.sort_custom(func(a: String, b: String) -> bool:
		var ra := rinde(puesto, a)
		var rb := rinde(puesto, b)
		if ra != rb:
			return ra > rb
		return pretension(a) < pretension(b) if pretension(a) != pretension(b) else a < b)
	return r
