class_name AvisosAsesores
extends RefCounted
## Asesores que avisan (P07-04, dueño 7-dic-2026): cada semana tus asesores contratados revisan los proyectos que creaste y no has
## terminado (obras con retrasos y leyes de tu agenda que van lentas) y te dicen qué hacer, con un tope de avisos por semana.
## Solo lectura: no cambia el estado ni el guardado. Cifras en data/leyes.json › asesores_aviso.

var _ref: WeakRef
var m: MotorTurno:
	get:
		return _ref.get_ref() as MotorTurno


func _init(p_motor: MotorTurno) -> void:
	_ref = weakref(p_motor)


func _titulo(carta_id: String) -> String:
	var _m: MotorTurno = _ref.get_ref()  # una sola resolución de la referencia débil por llamada (§EX)
	for c in _m.catalogo_cartas:
		if String(c["id"]) == carta_id:
			return String(c["titulo"])
	return carta_id


func _asesor(i: int) -> String:
	var _m: MotorTurno = _ref.get_ref()  # una sola resolución de la referencia débil por llamada (§EX)
	var a := _m.estado.asesores
	var id := a[posmod(i + _m.estado.turno_actual, a.size())]
	return String(_m.equipo.asesores.get(id, {}).get("nombre", id))


func pendientes() -> Array[Dictionary]:
	## Todos los proyectos propios que merecen aviso, el más urgente primero: [{tipo, texto, accion, idx|carta_id, peso}].
	var _m: MotorTurno = _ref.get_ref()
	var cfg: Dictionary = _m.catalogo_leyes.get("asesores_aviso", {})
	var res: Array[Dictionary] = []
	if cfg.is_empty() or _m.estado.etapa != "gobierno":
		return res
	var e := _m.estado
	for i in range(e.obras_en_curso.size()):
		var o: Dictionary = e.obras_en_curso[i]
		var r := int(o.get("retrasos", 0))
		if r >= int(cfg["retrasos_aviso"]) and int(o.get("pausa", 0)) <= 0:
			res.append({"tipo": "obra", "idx": i, "peso": float(r), "texto": "%s lleva %s y va en la fase %d de 5. Acelérala con un movimiento interno («Acelerar»)." % [String(o["nombre"]), ("1 retraso" if r == 1 else "%d retrasos" % r), MotorObras.fase_de(o)]})
	for p in e.agenda:
		var faltan := int(p["dia_etapa_fin"]) - e.dia_actual
		if faltan >= int(cfg["dias_restantes_aviso"]) and String(p["urgencia"]) == String(cfg["urgencia_base"]):
			res.append({"tipo": "ley", "carta_id": String(p["carta_id"]), "peso": float(faltan) / float(e.dias_por_turno), "texto": "%s sigue en %s por %d días más. Si lo necesitas antes, súbele la urgencia en la pestaña «Congreso»." % [_titulo(String(p["carta_id"])), String(p["etapa"]).replace("_", " "), faltan]})
	res.sort_custom(func(x: Dictionary, y: Dictionary) -> bool: return float(x["peso"]) > float(y["peso"]))
	var cupos := _m.mod.adp.cupos_restantes()  # después de las obras y leyes atrasadas
	if cupos > 0:
		res.append({"tipo": "adp", "peso": float(cupos), "texto": "Te quedan %d nombramientos directos de jefes de servicio y %d semanas para usarlos. Hazlo en «Gabinete» › «Nombramientos»." % [cupos, _m.mod.adp.semanas_restantes()]})
	return res


func de_la_semana() -> Array[Dictionary]:
	## Avisos de esta semana (hasta el tope), cada uno con el asesor que lo da: [{asesor, texto, tipo, ...}]. Vacío sin asesores.
	var _m: MotorTurno = _ref.get_ref()  # una sola resolución de la referencia débil por llamada (§EX)
	var res: Array[Dictionary] = []
	if _m.estado.asesores.is_empty():
		return res
	var todos := pendientes()
	for i in range(mini(todos.size(), int(_m.catalogo_leyes["asesores_aviso"]["tope_semana"]))):
		var a: Dictionary = todos[i].duplicate()
		a["asesor"] = _asesor(i)
		res.append(a)
	return res
