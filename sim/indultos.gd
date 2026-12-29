class_name Indultos
extends RefCounted
## Indultos contados como novelas cortas y ambiguas (24-dic-2026; tarea del dueño en el canal mis-anos; docs/DECISIONES.md §IN). Cada unos
## meses Justicia te deja una carpeta: cuatro páginas sobre una persona condenada, lo que nadie sabe y tres salidas. El juego nunca dice si
## acertaste: el epílogo llega semanas después y se puede leer de dos maneras, y no hay una verdad oculta que se sortee.
##
## No es un evento de pantalla ni gasta fichas del ritmo: la carpeta espera en el Despacho `plazo_semanas`; si no respondes queda «en estudio»
## y cuesta un poco. Los límites son los de la ley 18.050: la ficha dice si la vía es normal, si se discute, solo por decreto fundado (su costo ya está en los
## efectos) o improcedente. Si concedes, el trámite (que es confidencial) puede filtrarse. Dos respuestas abren una segunda carpeta.
## Datos: data/indultos.json (leyes › indultos). Decisión: entrada «ext» (módulo «indultos»). Azar propio (semilla + semana): no gasta m.rng.
## Estado: estado.extra["indultos"] = {c: ciclo, off: no aplica, prox: semana del próximo, act: {id, seg, sem, vence}, esp: [{sem, id, seg, op}],
## v: {id: semana en que llegó, en toda la carrera}, h: [{id, seg, op, sem, fil, fin}]}.

const MODULO := "indultos"
const _NADA := {}

var _ref: WeakRef


func _init(p_motor: MotorTurno) -> void:
	_ref = weakref(p_motor)


func cfg() -> Dictionary:
	## data/indultos.json, dentro de leyes ({} si no existe: el módulo queda apagado).
	return (_ref.get_ref() as MotorTurno).catalogo_leyes.get(MODULO, _NADA)


func estado() -> Dictionary:
	## Estado del módulo (solo lectura; {} si todavía no hay).
	return (_ref.get_ref() as MotorTurno).estado.extra.get(MODULO, _NADA)


func activo() -> bool:
	## ¿Llegan carpetas en esta partida? (en gobierno y con las leyes de hoy: no en los gobiernos de época)
	var s := estado()
	return (_ref.get_ref() as MotorTurno).estado.etapa == "gobierno" and not s.is_empty() and not bool(s["off"])


func azar(sal: String) -> float:
	## Azar propio de 0 a 1 con la semilla y `sal`.
	return float(Huella.fnv32("%d:%s:%s" % [(_ref.get_ref() as MotorTurno).estado.semilla, MODULO, sal]) % 10000) / 10000.0


func ficha(id: String, segunda: bool) -> Dictionary:
	## Los datos de una carpeta (caso o segunda decisión).
	return cfg()["segundas" if segunda else "casos"][id]


func abierta() -> Dictionary:
	## La carpeta que espera respuesta: {id, seg, sem, vence, quedan, datos} o {} si no hay.
	if not activo() or (estado()["act"] as Dictionary).is_empty():
		return {}
	var a: Dictionary = (estado()["act"] as Dictionary).duplicate()
	a["quedan"] = int(a["vence"]) - (_ref.get_ref() as MotorTurno).eventos.semana_abs()
	a["datos"] = ficha(String(a["id"]), bool(a["seg"]))
	return a


func cerradas() -> Array[Dictionary]:
	## Las carpetas ya respondidas, de la más nueva a la más antigua: [{id, seg, op, sem, fil, fin, datos}]. `op` -1: quedó en estudio.
	var res: Array[Dictionary] = []
	for i in range((estado().get("h", []) as Array).size() - 1, -1, -1):
		var x: Dictionary = (estado()["h"][i] as Dictionary).duplicate()
		x["datos"] = ficha(String(x["id"]), bool(x["seg"]))
		res.append(x)
	return res


func sin_cerrar() -> Array[Dictionary]:
	## Las carpetas que el fin del gobierno dejó a medias, para el informe final: [{id, seg, titulo, tipo, texto}].
	## Registro del 29-dic, punto 48. Tipo «epilogo»: el final no alcanzó a llegar (`texto` es el epílogo, que se cuenta sin aplicar sus
	## efectos); «vuelve»: la segunda carpeta no alcanzó a llegar; «escritorio»: la carpeta seguía sin respuesta. El próximo gobierno no hereda
	## nada de esto (`_nuevo`).
	var res: Array[Dictionary] = []
	var s := estado()
	if s.is_empty() or bool(s["off"]):
		return res
	for x in s["esp"]:
		var f := ficha(String(x["id"]), bool(x["seg"]))
		var o: Dictionary = f["opciones"][int(x["op"])]
		res.append({"id": x["id"], "seg": x["seg"], "titulo": String(f["titulo"]), "tipo": "vuelve" if o.has("sigue") else "epilogo", "texto": String(o.get("despues", ""))})
	var a: Dictionary = s["act"]
	if not a.is_empty():
		res.append({"id": a["id"], "seg": a["seg"], "titulo": String(ficha(String(a["id"]), bool(a["seg"]))["titulo"]), "tipo": "escritorio", "texto": ""})
	return res


# ---------------------------------------------------------------- semana
func amanecer() -> void:
	## Cada semana de gobierno: vence la carpeta abierta, llegan los epílogos y, si toca, una carpeta nueva. Casi siempre son tres comparaciones.
	var _m: MotorTurno = _ref.get_ref()
	var c := cfg()
	if c.is_empty() or _m.estado.etapa != "gobierno":
		return
	var sem := _m.eventos.semana_abs()
	var s: Dictionary = _m.estado.extra.get(MODULO, _NADA)
	if s.is_empty() or int(s["c"]) != _m.estado.ciclo:
		s = _nuevo(_m, c, s, sem)
	if bool(s["off"]):
		return
	var act: Dictionary = s["act"]
	if not act.is_empty() and sem >= int(act["vence"]):
		_cerrar(_m, s, -1)
	if not (s["esp"] as Array).is_empty():
		_esperas(_m, s, sem)
	if sem >= int(s["prox"]) and (s["act"] as Dictionary).is_empty():
		_llega(_m, c, s, sem)


func _nuevo(_m: MotorTurno, c: Dictionary, viejo: Dictionary, sem: int) -> Dictionary:
	## Estado del gobierno que empieza: lo pendiente del anterior no sigue; los casos ya vistos no se repiten en la carrera.
	var r: Dictionary = c["reglas"]
	var s := {"c": _m.estado.ciclo, "off": not bool(r["activo"]) or EscenarioCalendario.otro_tiempo(_m.estado.partido.get("escenario")),
		"prox": sem + int(r["primera_semana"]) - 1 + roundi(azar("inicio:%d" % _m.estado.ciclo) * float(r["azar_semanas"])),
		"act": {}, "esp": [], "v": viejo.get("v", {}), "h": []}
	_m.estado.extra[MODULO] = s
	return s


func _esperas(_m: MotorTurno, s: Dictionary, sem: int) -> void:
	for x in (s["esp"] as Array).duplicate():
		if int(x["sem"]) > sem:
			continue
		var o: Dictionary = ficha(String(x["id"]), bool(x["seg"]))["opciones"][int(x["op"])]
		if o.has("sigue"):
			if not (s["act"] as Dictionary).is_empty():
				continue  # espera a que se cierre la carpeta abierta
			(s["esp"] as Array).erase(x)
			_terminar(s, x)
			_abrir(_m, s, String(o["sigue"]), true, sem)
			continue
		(s["esp"] as Array).erase(x)
		_terminar(s, x)
		_efectos(_m, o["efectos_despues"])
		_m.estado.registrar_accion("indulto", {"fase": "epilogo", "id": x["id"], "seg": x["seg"], "op": x["op"]}, true)


static func _terminar(s: Dictionary, x: Dictionary) -> void:
	for h in s["h"]:
		if String(h["id"]) == String(x["id"]) and bool(h["seg"]) == bool(x["seg"]):
			h["fin"] = true


func _llega(_m: MotorTurno, c: Dictionary, s: Dictionary, sem: int) -> void:
	var r: Dictionary = c["reglas"]
	var t := _m.estado.turno_actual
	var fin := int(_m.catalogo_leyes["hemiciclo"]["duracion_mandato_dias"]) / int(_m.catalogo_leyes["hemiciclo"]["dias_por_turno"])
	s["prox"] = sem + int(r["separacion_semanas"]) + roundi(azar("sep:%d" % sem) * float(r["azar_semanas"]))
	if t > fin - int(r["cierre_semanas"]) or _eliminado(_m, r):
		return
	var libres: Array[String] = []
	for id in c["casos"]:
		if not (s["v"] as Dictionary).has(id) and t >= int(c["casos"][id]["desde"]):
			libres.append(String(id))
	if not libres.is_empty():
		_abrir(_m, s, libres[int(azar("caso:%d" % sem) * float(libres.size()))], false, sem)


func _eliminado(_m: MotorTurno, r: Dictionary) -> bool:
	## ¿Aprobaste la reforma que elimina el indulto?
	var reg := _m.estado.registro_acciones
	for k in _m.mod.reg_idx.posiciones(reg, "votacion"):
		var d: Dictionary = reg[k]["detalle"]
		if bool(d.get("aprobada", false)) and (r["cartas_que_lo_eliminan"] as Array).has(String(d.get("carta", ""))):
			return true
	return false


func _abrir(_m: MotorTurno, s: Dictionary, id: String, segunda: bool, sem: int) -> void:
	s["act"] = {"id": id, "seg": segunda, "sem": sem, "vence": sem + int(cfg()["reglas"]["plazo_semanas"])}
	if not segunda:
		s["v"][id] = sem
	_m.estado.registrar_accion("indulto", {"fase": "llega", "id": id, "seg": segunda}, true)


func _efectos(_m: MotorTurno, efs: Array) -> void:
	_m.fx.causa_en_curso = String(cfg()["reglas"]["texto_motivo"])
	for ef in efs:
		_m.fx.aplicar_efecto(ef, 1.0, "")
	_m.fx.causa_en_curso = ""


# ---------------------------------------------------------------- decisión
func decidir(op: int) -> Dictionary:
	## Tu respuesta a la carpeta abierta: {ok, ahora, efectos, filtrada, semanas, sigue} o {ok: false, razon}.
	var a := abierta()
	if a.is_empty():
		return {"ok": false, "razon": "indulto_sin_carpeta"}
	if op < 0 or op >= (a["datos"]["opciones"] as Array).size():
		return {"ok": false, "razon": "opcion_invalida"}
	var _m: MotorTurno = _ref.get_ref()
	_m.estado.registrar_entrada("ext", {"modulo": MODULO, "accion": "decidir", "a": String(a["id"]), "b": str(op)})
	return _cerrar(_m, estado(), op)


func reproducir(ent: Dictionary) -> void:
	## Replay de una respuesta.
	var a := abierta()
	if String(ent["accion"]) == "decidir" and not a.is_empty() and String(a["id"]) == String(ent["a"]) and String(ent["b"]).is_valid_int() \
			and int(ent["b"]) >= 0 and int(ent["b"]) < (a["datos"]["opciones"] as Array).size():
		_cerrar(_ref.get_ref() as MotorTurno, estado(), int(ent["b"]))


func _cerrar(_m: MotorTurno, s: Dictionary, op: int) -> Dictionary:
	## Cierra la carpeta con la opción `op` (-1: venció el plazo y queda en estudio).
	var a: Dictionary = s["act"]
	var r: Dictionary = cfg()["reglas"]
	var sem := _m.eventos.semana_abs()
	s["act"] = {}
	var res := {"ok": true, "ahora": "", "efectos": r["sin_respuesta"]["efectos"], "filtrada": false, "semanas": 0, "sigue": false}
	if op >= 0:
		var o: Dictionary = ficha(String(a["id"]), bool(a["seg"]))["opciones"][op]
		res.merge({"ahora": String(o.get("ahora", "")), "efectos": o["efectos"], "semanas": int(o["semanas"]), "sigue": o.has("sigue"),
			"filtrada": bool(o.get("concede", false)) and azar("filtra:%s:%d" % [a["id"], sem]) < float(r["filtracion"]["prob"])}, true)
		(s["esp"] as Array).append({"sem": sem + int(o["semanas"]), "id": a["id"], "seg": a["seg"], "op": op})
	_efectos(_m, res["efectos"])
	if bool(res["filtrada"]):
		_efectos(_m, r["filtracion"]["efectos"])
	(s["h"] as Array).append({"id": a["id"], "seg": a["seg"], "op": op, "sem": sem, "fil": res["filtrada"], "fin": op < 0})
	_m.estado.registrar_accion("indulto", {"fase": "decide", "id": a["id"], "seg": a["seg"], "op": op, "filtrada": res["filtrada"]}, true)
	return res


var _leidos := {}  # epílogos ya vistos en esta sesión (fuera del guardado)


func _noticias() -> Array[String]:
	## Epílogos que llegaron en las últimas semanas (así una partida que se carga no vuelve a avisar de los antiguos).
	var res: Array[String] = []
	if not activo():
		return res
	var ahora := (_ref.get_ref() as MotorTurno).eventos.semana_abs()
	for x in estado()["h"]:
		if int(x["op"]) >= 0 and bool(x["fin"]):
			var o: Dictionary = ficha(String(x["id"]), bool(x["seg"]))["opciones"][int(x["op"])]
			if o.has("despues") and ahora - int(x["sem"]) - int(o["semanas"]) <= int(cfg()["reglas"]["plazo_semanas"]):
				res.append("%s:%s" % [x["id"], x["seg"]])
	return res


func leer() -> void:
	## La persona abrió las carpetas cerradas: los epílogos dejan de contar como nuevos. Solo presentación (no cambia la partida ni el replay).
	for k in _noticias():
		_leidos[k] = true


func sin_leer() -> int:
	## Epílogos que llegaron y la persona todavía no abre.
	return _noticias().filter(func(k: String) -> bool: return not _leidos.has(k)).size()
