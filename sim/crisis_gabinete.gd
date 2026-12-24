class_name CrisisGabinete
extends RefCounted
## Gabinete en crisis (dueño, 14-dic-2026: «cambios de gabinete con entrevistas a candidatos, cada uno con fortalezas y riesgos»).
## 1. Crisis: cada amanecer de gobierno (desde crisis_gabinete › primera_semana y pasado el enfriamiento) se abre una si la aprobación cae
##    bajo `aprobacion_bajo`, si en `golpes_ventana_semanas` hubo `golpes_minimo` escándalos, renuncias o arcos de escándalo, renuncia o
##    traición, o si la elección de mitad de mandato salió «castigo». Mientras dura presiona cada semana; si vence sin cambio, se paga
##    `ignorada`. El jugador también puede abrir un cambio cuando quiera (sin crisis no hay bono de aprobación).
## 2. Cambio: eliges hasta `max_carteras` ministerios; cada uno trae una terna (EntrevistasGabinete.terna); a cada candidato le haces
##    hasta dos preguntas, que revelan parte de su ficha, y eliges a uno por ministerio.
## 3. Confirmar: asumen los elegidos (como en MotorRemocion, el mismo ministerio y exclusiva confianza; se anota «remocion_ministro», así
##    la profundidad de personajes hace que los aliados del que sale lo recuerden). Cuesta capital por cartera; la aprobación sube si había
##    crisis (o baja un poco si fue por gusto, y más con muchos cambios); la cohesión se mueve con la afinidad de los que entran frente a los
##    que salen; el aliado dueño de la cuota de un ministerio cambia su satisfacción; los nuevos tienen luna de miel; los que salen, según su
##    ficha, se pasan a la oposición o critican desde afuera unas semanas.
## Cada acción es una entrada «ext» (módulo «crisis_gab»). Estado: estado.extra["crisis_gab"] = {crisis: {motivo, desde, vence}, cambio:
## {slots, ternas, preguntas, elegidos}, ult, cursor, golpes: [semana], intermedias, ciclo, elenco: {id: ministerio}, luna: {id: fin},
## salientes: {id: {tipo, hasta, nombre, cargo}}}. Sin azar.

const MODULO := "crisis_gab"
const _NADA := {}

var _ref: WeakRef
var _eventos: Array[Dictionary] = []


func _init(p_motor: MotorTurno) -> void:
	_ref = weakref(p_motor)


func cfg() -> Dictionary:
	## Sección leyes.json › crisis_gabinete ({} si no existe).
	return EntrevistasGabinete.cfg((_ref.get_ref() as MotorTurno))


func estado() -> Dictionary:
	## Estado del módulo (solo lectura: si aún no existe, uno vacío que no se guarda).
	var e: Dictionary = (_ref.get_ref() as MotorTurno).estado.extra.get(MODULO, _NADA)
	return e if not e.is_empty() else _vacio()


func _vacio() -> Dictionary:
	return {"crisis": {}, "cambio": {}, "ult": -1000, "cursor": 0, "golpes": [], "intermedias": "", "ciclo": 0, "elenco": {}, "luna": {}, "salientes": {}}


func _st() -> Dictionary:
	var e := (_ref.get_ref() as MotorTurno).estado
	if not e.extra.has(MODULO):
		e.extra[MODULO] = _vacio()
	return e.extra[MODULO]


func crisis() -> Dictionary:
	## Crisis abierta: {motivo (aprobacion|escandalos|intermedias), desde, vence} o {}.
	return estado()["crisis"]


func cambio() -> Dictionary:
	## Cambio de gabinete en curso: {slots, ternas: {slot: [ids]}, preguntas: {id: [pregunta]}, elegidos: {slot: id}} o {}.
	return estado()["cambio"]


# ---------------------------------------------------------------- acciones del jugador
func verificar(accion: String, a: String, b: String) -> Dictionary:
	## ¿Se puede? accion «abrir» (a = ministerios separados por coma), «preguntar» (a = «ministerio|candidato», b = pregunta), «elegir»
	## (a = ministerio, b = candidato o "" para quitar), «confirmar» o «cancelar». {ok} o {ok:false, razon}.
	var _m: MotorTurno = _ref.get_ref()
	var c := cfg()
	if c.is_empty() or _m.estado.etapa != "gobierno" or _m.estado.turno_actual < 2:
		return {"ok": false, "razon": "crisis_fuera_de_etapa"}
	var cb := cambio()
	if accion == "abrir":
		if not cb.is_empty():
			return {"ok": false, "razon": "crisis_en_curso"}
		var slots := a.split(",", false)
		if slots.is_empty() or slots.size() > int(c["max_carteras"]):
			return {"ok": false, "razon": "crisis_carteras_invalidas"}
		var vistos := {}
		for s in slots:
			if vistos.has(s) or _m.gabinete.de_ministerio(s) == "" or EntrevistasGabinete.terna(_m, s).is_empty():
				return {"ok": false, "razon": "crisis_carteras_invalidas"}
			vistos[s] = true
		return {"ok": true}
	if cb.is_empty():
		return {"ok": false, "razon": "crisis_sin_cambio"}
	if accion == "preguntar":
		var p := a.split("|")
		if p.size() != 2 or not (cb["ternas"] as Dictionary).has(p[0]) or not (cb["ternas"][p[0]] as Array).has(p[1]):
			return {"ok": false, "razon": "crisis_candidato_invalido"}
		if not EntrevistasGabinete.PREGUNTAS.has(b):
			return {"ok": false, "razon": "crisis_pregunta_invalida"}
		var hechas: Array = cb["preguntas"].get(p[1], [])
		if hechas.has(b) or hechas.size() >= int(c["entrevista"]["preguntas_por_candidato"]):
			return {"ok": false, "razon": "crisis_sin_preguntas"}
		return {"ok": true}
	if accion == "elegir":
		if not (cb["ternas"] as Dictionary).has(a) or (b != "" and not (cb["ternas"][a] as Array).has(b)):
			return {"ok": false, "razon": "crisis_candidato_invalido"}
		return {"ok": true}
	if accion == "confirmar":
		var n := (cb["elegidos"] as Dictionary).size()
		if n == 0:
			return {"ok": false, "razon": "crisis_sin_elegidos"}
		if _m.estado.ind("capital") < float(c["capital_minimo_por_cartera"]) * float(n):
			return {"ok": false, "razon": "crisis_sin_capital"}
		return {"ok": true}
	if accion == "cancelar":
		return {"ok": true}
	return {"ok": false, "razon": "crisis_accion_invalida"}


func abrir(slots: Array) -> Dictionary:
	## Abre un cambio de gabinete con esos ministerios (ids de cargo, p. ej. «min_hacienda»): arma la terna de cada uno.
	return _actuar("abrir", ",".join(slots.map(func(x: Variant) -> String: return String(x))), "")


func preguntar(slot: String, candidato: String, pregunta: String) -> Dictionary:
	## Hace una pregunta (prioridades, lealtad, experiencia o polemicas) a un candidato de la terna; devuelve además la respuesta.
	var r := _actuar("preguntar", "%s|%s" % [slot, candidato], pregunta)
	if bool(r["ok"]):
		r["respuesta"] = EntrevistasGabinete.responder((_ref.get_ref() as MotorTurno), slot, candidato, pregunta)
	return r


func elegir(slot: String, candidato: String) -> Dictionary:
	## Elige al candidato de la terna para ese ministerio ("" deja al ministro actual).
	return _actuar("elegir", slot, candidato)


func confirmar() -> Dictionary:
	## Asumen los elegidos y se aplican las consecuencias: {ok, cambios: [{slot, sale, entra, reaccion}], aprobacion, cohesion}.
	return _actuar("confirmar", "", "")


func cancelar() -> Dictionary:
	## Cierra el cambio en curso sin nombrar a nadie (la crisis, si hay, sigue corriendo).
	return _actuar("cancelar", "", "")


func _actuar(accion: String, a: String, b: String) -> Dictionary:
	var v := verificar(accion, a, b)
	if not bool(v["ok"]):
		return v
	(_ref.get_ref() as MotorTurno).estado.registrar_entrada("ext", {"modulo": MODULO, "accion": accion, "a": a, "b": b})
	return _ejecutar(accion, a, b)


func reproducir(ent: Dictionary) -> void:
	## Replay de una entrada «ext» del módulo crisis_gab.
	var accion := String(ent["accion"])
	if bool(verificar(accion, String(ent["a"]), String(ent["b"]))["ok"]):
		_ejecutar(accion, String(ent["a"]), String(ent["b"]))


func _ejecutar(accion: String, a: String, b: String) -> Dictionary:
	var _m: MotorTurno = _ref.get_ref()
	var st := _st()
	match accion:
		"abrir":
			var ternas := {}
			for s in a.split(",", false):
				ternas[s] = EntrevistasGabinete.terna(_m, s)
			st["cambio"] = {"slots": Array(a.split(",", false)), "ternas": ternas, "preguntas": {}, "elegidos": {}, "desde": _m.eventos.semana_abs()}
			_m.estado.registrar_accion("cambio_gabinete_abierto", {"slots": st["cambio"]["slots"].duplicate()}, true)
		"preguntar":
			var p := a.split("|")
			var pr: Dictionary = st["cambio"]["preguntas"]
			if not pr.has(p[1]):
				pr[p[1]] = []
			(pr[p[1]] as Array).append(b)
		"elegir":
			if b == "":
				(st["cambio"]["elegidos"] as Dictionary).erase(a)
			else:
				st["cambio"]["elegidos"][a] = b
		"cancelar":
			st["cambio"] = {}
		"confirmar":
			return ConsecuenciasGabinete.aplicar(_m, self, st)
	return {"ok": true}


# ---------------------------------------------------------------- amanecer
func amanecer() -> void:
	## Cada semana de gobierno: lee escándalos y renuncias nuevos, abre o vence la crisis, aplica su presión, la luna de miel de los
	## ministros nuevos y lo que restan desde afuera los que salieron.
	var _m: MotorTurno = _ref.get_ref()
	var c := cfg()
	if c.is_empty() or _m.estado.etapa != "gobierno":
		return
	var st := _st()
	if int(st["ciclo"]) != _m.estado.ciclo:  # gobierno nuevo: la crisis y los cambios del anterior no siguen
		var elenco: Dictionary = st["elenco"]
		st.merge(_vacio(), true)
		st["elenco"] = elenco
		st["ciclo"] = _m.estado.ciclo
		st["cursor"] = _m.estado.registro_acciones.size()  # lo del periodo anterior (o de la campaña) no cuenta como golpe
	EntrevistasGabinete.reinyectar(_m)
	var sem := _m.eventos.semana_abs()
	_leer_golpes(_m, st, sem, c["detonantes"])
	var cr: Dictionary = st["crisis"]
	var motivo := _detonante(_m, st, sem, c)  # cada semana: una derrota de mitad de mandato se anota aunque ya haya crisis
	if cr.is_empty():
		if motivo != "":
			_abrir_crisis(_m, st, sem, motivo)
	elif sem >= int(cr["vence"]):
		_ignorada(_m, st, sem)
	else:
		for k in c["presion_semanal"]:
			_m.fx.sumar_ind(String(k), float(c["presion_semanal"][k]), "crisis de gabinete")
	ConsecuenciasGabinete.semana(_m, st, sem)


var _golpes: Dictionary = {}  # tipos de acción que cuentan como golpe (caché de leyes.json; no es estado)
var _golpes_de: Variant = null


func _leer_golpes(_m: MotorTurno, st: Dictionary, sem: int, d: Dictionary) -> void:
	var reg := _m.estado.registro_acciones
	var desde := int(st["cursor"])
	if desde > reg.size():
		desde = 0
	st["cursor"] = reg.size()
	var golpes: Array = st["golpes"]
	if not is_same(_golpes_de, d["golpes"]):
		_golpes_de = d["golpes"]
		_golpes = {}
		for g in d["golpes"]:
			_golpes[String(g)] = true
	var idx := _m.mod.reg_idx.al_dia(reg)  # solo las acciones de los tipos que cuentan (IndiceRegistro); todas suman la misma semana: el orden no importa
	for t in _golpes:
		var pos := idx.de(t)
		if pos.is_empty() or int(pos[-1]) < desde:
			continue  # nada nuevo de este tipo (lo común)
		for _j in range(IndiceRegistro.desde_pos(pos, desde), pos.size()):
			golpes.append(sem)
	if not _golpes.has("personaje_arco"):
		var pa := idx.de("personaje_arco")
		for j in range(IndiceRegistro.desde_pos(pa, desde), pa.size()):
			var x: Dictionary = reg[pa[j]]
			if String(x["detalle"].get("fase", "")) == "abre" and (d["arcos"] as Array).has(String(x["detalle"].get("arco", ""))):
				golpes.append(sem)
	var ventana := int(d["golpes_ventana_semanas"])
	while not golpes.is_empty() and sem - int(golpes[0]) > ventana:
		golpes.pop_front()


func _detonante(_m: MotorTurno, st: Dictionary, sem: int, c: Dictionary) -> String:
	## Motivo para abrir una crisis ahora ("" si no toca). La derrota en la elección de mitad de mandato se anota aunque no abra.
	var d: Dictionary = c["detonantes"]
	var inter := ""
	var im: Dictionary = _m.estado.intermedias
	if not im.is_empty() and im.has("veredicto") and String(st["intermedias"]) != str(_m.estado.ciclo):
		st["intermedias"] = str(_m.estado.ciclo)  # una por gobierno: la segunda vuelta de gobernadores no abre otra
		if (d["intermedias"] as Array).has(String(im["veredicto"])):
			inter = "intermedias"
	if _m.estado.turno_actual < int(c["primera_semana"]) or not (st["cambio"] as Dictionary).is_empty():
		return ""
	if inter != "":
		return inter  # una derrota de mitad de mandato abre la crisis aunque no haya pasado el enfriamiento
	if sem - int(st["ult"]) < int(c["enfriamiento_semanas"]):
		return ""
	if _m.estado.ind("aprobacion") < float(d["aprobacion_bajo"]):
		return "aprobacion"
	if (st["golpes"] as Array).size() >= int(d["golpes_minimo"]):
		return "escandalos"
	return ""


func _abrir_crisis(_m: MotorTurno, st: Dictionary, sem: int, motivo: String) -> void:
	var plazo := int(cfg()["plazo_semanas"])
	st["crisis"] = {"motivo": motivo, "desde": sem, "vence": sem + plazo}
	st["golpes"] = []
	_m.estado.registrar_accion("crisis_gabinete", {"motivo": motivo, "fase": "abre"}, true)
	var t: Dictionary = FichasPersonajes.lineas().get("entrevista", _NADA).get("crisis", _NADA)
	var tm: Dictionary = t.get(motivo, _NADA)
	var ev := {"id": "crisis_gab_%d" % sem, "titulo": String(tm.get("titulo", "Crisis de gabinete")),
		"titulo_es": String(FichasPersonajes.lineas_es().get("entrevista", _NADA).get("crisis", _NADA).get(motivo, _NADA).get("titulo", "Crisis de gabinete")),
		"descripcion": String(tm.get("descripcion", "")).replace("{semanas}", "%d %s" % [plazo, "semana" if plazo == 1 else "semanas"]),
		"hora": "09:30", "votacion": null, "efectos": [], "menor": false, "crisis_gabinete": motivo}
	var pj := _vocero(_m)
	if not pj.is_empty():
		ev["personaje"] = pj
		ev["linea"] = String(t.get("linea", ""))
	_eventos.append(ev)


func _vocero(_m: MotorTurno) -> Dictionary:
	## Quien pide el cambio en el aviso: la primera figura del partido en el elenco ampliado que no está en el gabinete ({} si no hay).
	for p in FichasPersonajes.ampliado():
		if String(p.get("grupo", "")) == "partido" and not _m.estado.gabinete.has(String(p["id"])):
			return {"id": String(p["id"]), "nombre": String(p.get("nombre", "")), "rol": String(p.get("rol", "")), "grupo": "partido", "retrato": p.get("retrato", {})}
	return {}


func _ignorada(_m: MotorTurno, st: Dictionary, sem: int) -> void:
	var c := cfg()
	for k in c["ignorada"]:
		_m.fx.sumar_ind(String(k), float(c["ignorada"][k]), "crisis de gabinete sin respuesta")
	st["crisis"] = {}
	st["ult"] = sem
	_m.estado.registrar_accion("crisis_gabinete", {"fase": "ignorada"}, true)
	var t: Dictionary = FichasPersonajes.lineas().get("entrevista", _NADA).get("crisis", _NADA).get("ignorada", _NADA)
	var efs: Array = []
	for k in c["ignorada"]:
		efs.append({"ind": String(k), "delta": float(c["ignorada"][k])})
	var t_es: Dictionary = FichasPersonajes.lineas_es().get("entrevista", _NADA).get("crisis", _NADA).get("ignorada", _NADA)
	_eventos.append({"id": "crisis_gab_fin_%d" % sem, "titulo": String(t.get("titulo", "Crisis de gabinete")), "titulo_es": String(t_es.get("titulo", "Crisis de gabinete")),
		"descripcion": String(t.get("descripcion", "")),
		"hora": "09:30", "votacion": null, "efectos": efs, "menor": true})  # ritmo (ronda 14): la crisis que pasó sin cambios es un aviso breve, como el cierre de una movilización


func cerrar_crisis(sem: int) -> void:
	## La cierra un cambio confirmado (lo llama ConsecuenciasGabinete): empieza el enfriamiento.
	var st := _st()
	st["crisis"] = {}
	st["ult"] = sem


func anunciar(ev: Dictionary) -> void:
	## Suma un aviso a los de la próxima entrega (lo usa ConsecuenciasGabinete para los que salen).
	_eventos.append(ev)


func eventos_semana() -> Array[Dictionary]:
	## Avisos de la semana (crisis abierta o vencida, ministros que salieron y se pasan a la oposición o critican); se entregan una vez.
	var r := _eventos.duplicate()
	_eventos.clear()
	return r


# ---------------------------------------------------------------- vistas
func entrevista(slot: String, candidato: String) -> Array[Dictionary]:
	## Respuestas ya dadas por el candidato en el cambio en curso (en el orden en que se preguntaron).
	var res: Array[Dictionary] = []
	var cb := cambio()
	if cb.is_empty():
		return res
	for p in cb["preguntas"].get(candidato, []):
		res.append(EntrevistasGabinete.responder((_ref.get_ref() as MotorTurno), slot, candidato, String(p)))
	return res


func quedan_preguntas(candidato: String) -> int:
	## Preguntas que aún se le pueden hacer a ese candidato en el cambio en curso.
	return maxi(0, int(cfg().get("entrevista", _NADA).get("preguntas_por_candidato", 0)) - (cambio().get("preguntas", _NADA).get(candidato, []) as Array).size())


func semanas_restantes() -> int:
	## Semanas que quedan de la crisis abierta (-1 si no hay).
	var cr := crisis()
	return int(cr["vence"]) - (_ref.get_ref() as MotorTurno).eventos.semana_abs() if not cr.is_empty() else -1


func previa() -> Dictionary:
	## Lo que costaría confirmar ahora el cambio en curso: {n, capital, aprobacion, cohesion} (sin aplicar nada).
	return ConsecuenciasGabinete.previa((_ref.get_ref() as MotorTurno), self, estado())
