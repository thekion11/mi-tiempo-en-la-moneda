class_name HabilidadMaestria
extends RefCounted
## §R14 (dueño, 23-dic-2026: «poder hacer qe el persoanje pueda ser maxiado si lo hacen bien y se esfuezan mucho haciendo que tengan bonos
## sobre humanos» y «las habiliades del perosanje tendra una oculta para sacar el tope»). Dos piezas del árbol de habilidades:
## 1. La habilidad oculta (puntos_habilidad › oculta): se ve como «???» con cuántas señales se cumplen; la primera semana de gobierno en que
##    se cumplen todas sus condiciones a la vez se revela para siempre (estado.extra.habilidad.revelada = semana) con un aviso breve.
## 2. Los poderes (nodos con «poder»): acciones nuevas de gobierno que cuestan movimientos, aplican efectos grandes (indicadores, movimientos,
##    economía, reglas por unas semanas) y vuelven tras su recarga. Cada uso es una entrada «ext» del módulo habilidad (accion «poder»).
## Condiciones (también para req_cond de los nodos): nodos_min, ramas_nivel (nivel, valor), carrera_tramo (tramo, valor), gobiernos_min,
## logros_min, brillo_min e ind_min (ind, valor). No usa el RNG.

const RAMAS_PRINCIPALES := ["negociacion", "comunicacion", "gestion", "hacienda"]
const _VACIO := {}

var _ref: WeakRef
var m: MotorTurno:
	get:
		return _ref.get_ref() as MotorTurno
var _avisos: Array[Dictionary] = []


func _init(p_motor: MotorTurno) -> void:
	_ref = weakref(p_motor)


func _cfg() -> Dictionary:
	return (_ref.get_ref() as MotorTurno).catalogo_leyes.get("puntos_habilidad", _VACIO)


func _ext() -> Dictionary:
	return (_ref.get_ref() as MotorTurno).estado.extra.get("habilidad", _VACIO)


func _rw() -> Dictionary:
	var _m: MotorTurno = _ref.get_ref()
	if not _m.estado.extra.has("habilidad"):
		_m.estado.extra["habilidad"] = {"nodos": [], "hitos": {}}
	return _m.estado.extra["habilidad"]


# ---------------------------------------------------------------- condiciones
func cumple(cond: Dictionary) -> bool:
	## ¿Se cumple ahora una condición de la habilidad oculta o de un req_cond?
	var _m: MotorTurno = _ref.get_ref()
	var v := float(cond.get("valor", 0))
	match String(cond["tipo"]):
		"nodos_min":
			return _m.mod.habilidad.comprados().size() >= int(v)
		"ramas_nivel":
			return ramas_con_nivel(int(cond["nivel"])) >= int(v)
		"carrera_tramo":
			var n := 0
			for c in _m.estado.carrera:
				if String(LegadoCarrera.tramo(c, _m.catalogo_leyes["legado_carrera"]).get("id", "")) == String(cond["tramo"]):
					n += 1
			return n >= int(v)
		"gobiernos_min":
			return _m.estado.carrera.filter(func(c: Dictionary) -> bool: return String(c["resultado"]) == "fin_mandato").size() >= int(v)
		"logros_min":
			return _m.mod.logros.desbloqueados().size() >= int(v)
		"brillo_min":
			return _m.mod.habilidad.brillo_actual() >= int(v)
		"ind_min":
			return _m.estado.etapa == "gobierno" and _m.estado.ind(String(cond["ind"])) >= v
	return false


func ramas_con_nivel(nivel: int) -> int:
	## Ramas principales (negociación, comunicación, gestión, hacienda) con algún nodo comprado de ese nivel o más.
	var nodos: Dictionary = _cfg().get("nodos", _VACIO)
	var ramas := {}
	for id in (_ref.get_ref() as MotorTurno).mod.habilidad.comprados():
		var n: Dictionary = nodos.get(id, _VACIO)
		if RAMAS_PRINCIPALES.has(String(n.get("rama", ""))) and int(n.get("nivel", 1)) >= nivel:
			ramas[String(n["rama"])] = true
	return ramas.size()


# ---------------------------------------------------------------- habilidad oculta
func revelada() -> bool:
	## ¿Ya se reveló la habilidad oculta en esta carrera?
	return _ext().has("revelada")


func senales() -> Dictionary:
	## {cumplidas, total}: cuántas condiciones de la habilidad oculta se cumplen ahora (la interfaz muestra solo la cuenta, no cuáles).
	var conds: Array = _cfg().get("oculta", _VACIO).get("condiciones", [])
	var n := 0
	for c in conds:
		if cumple(c):
			n += 1
	return {"cumplidas": n, "total": conds.size()}


func amanecer() -> void:
	## Cada semana de gobierno (desde MotorHabilidades.amanecer): revela la habilidad oculta si se cumplen todas sus condiciones.
	_avisos.clear()  # eventos_semana entrega una copia: vaciar basta (sin armar un arreglo nuevo cada semana)
	var _m: MotorTurno = _ref.get_ref()
	var oc: Dictionary = _m.catalogo_leyes.get("puntos_habilidad", _VACIO).get("oculta", _VACIO)  # = _cfg().get("oculta")
	if oc.is_empty() or (_m.estado.extra.get("habilidad", _VACIO) as Dictionary).has("revelada") or _m.estado.etapa != "gobierno" \
			or _m.mod.trucos.con_trucos():  # = revelada(), resuelto aquí (§R12-R14 rendimiento)
		return
	for c in oc.get("condiciones", []):  # = senales() completa, pero corta en la primera que falta (cumple no cambia nada; §R12-R14 rendimiento)
		if not cumple(c):
			return
	_rw()["revelada"] = _m.eventos.semana_abs()
	_m.estado.registrar_accion("habilidad", {"accion": "revelada", "id": String(oc["id"])}, true)
	_avisos.append({"id": "hab_oculta_%d" % _m.eventos.semana_abs(), "titulo": String(oc["titulo_aviso"]), "descripcion": String(oc["texto_aviso"]),
			"hora": "08:00", "votacion": null, "efectos": [], "menor": true})


func eventos_semana() -> Array[Dictionary]:
	## Aviso breve de la semana en que se reveló la habilidad oculta (sin decisión; no gasta fichas del ritmo).
	var res: Array[Dictionary] = []
	res.assign(_avisos)
	_avisos = []
	return res


# ---------------------------------------------------------------- poderes
func poderes() -> Array[Dictionary]:
	## Poderes de los nodos comprados: [{id (del nodo), nombre, texto, costo, recarga, semanas (para volver), activo (semanas de efecto que quedan)}].
	var res: Array[Dictionary] = []
	var nodos: Dictionary = _cfg().get("nodos", _VACIO)
	for id in (_ref.get_ref() as MotorTurno).mod.habilidad.comprados():
		var p: Dictionary = nodos.get(id, _VACIO).get("poder", _VACIO)
		if not p.is_empty():
			res.append({"id": String(id), "nombre": String(p["nombre"]), "texto": String(p["texto"]), "costo": int(p["costo_movimientos"]),
					"recarga": int(p["recarga"]), "semanas": recarga_restante(String(id)), "activo": _restante(_ext().get("temp", _VACIO), String(id))})
	return res


func _restante(d: Dictionary, id: String) -> int:
	return maxi(0, int(d.get(id, 0)) - (_ref.get_ref() as MotorTurno).eventos.semana_abs())


func recarga_restante(id: String) -> int:
	## Semanas que faltan para volver a usar el poder del nodo `id` (0 = listo).
	return _restante(_ext().get("recarga", _VACIO), id)


func verificar_poder(id: String) -> Dictionary:
	## ¿Se puede usar ahora el poder del nodo `id`? {ok, costo} o {ok:false, razon}.
	var _m: MotorTurno = _ref.get_ref()
	var p: Dictionary = _cfg().get("nodos", _VACIO).get(id, _VACIO).get("poder", _VACIO)
	if p.is_empty() or not _m.mod.habilidad.comprados().has(id):
		return {"ok": false, "razon": "hab_poder_invalido"}
	if _m.estado.etapa != "gobierno":
		return {"ok": false, "razon": "hab_poder_solo_gobierno"}
	if recarga_restante(id) > 0:
		return {"ok": false, "razon": "hab_poder_recargando", "semanas": recarga_restante(id)}
	if _m.estado.pa_actual < int(p["costo_movimientos"]):
		return {"ok": false, "razon": "pa_insuficiente", "costo": int(p["costo_movimientos"])}
	return {"ok": true, "costo": int(p["costo_movimientos"])}


func usar_poder(id: String) -> Dictionary:
	## Usa el poder del nodo `id`: cobra movimientos, aplica sus efectos y lo deja en recarga. {ok} o {ok:false, razon} sin cambiar nada.
	var v := verificar_poder(id)
	if not bool(v["ok"]):
		return v
	(_ref.get_ref() as MotorTurno).estado.registrar_entrada("ext", {"modulo": "habilidad", "accion": "poder", "a": id, "b": ""})
	_usar(id)
	return v


func _usar(id: String) -> void:
	var _m: MotorTurno = _ref.get_ref()
	var p: Dictionary = _cfg()["nodos"][id]["poder"]
	var motivo := String(_cfg()["poderes"]["texto_motivo"])
	var ahora := _m.eventos.semana_abs()
	_m.estado.pa_actual -= int(p["costo_movimientos"])
	for ef in p.get("efectos", []):
		var e2 := {"ind": ef["ind"], "delta": float(ef["delta"])}
		if String(ef["ind"]) == "aprobacion":
			e2["alcance"] = "nacional"
		_m.fx.aplicar_efecto(e2, 1.0, "")
		_m.fx.anotar(String(ef["ind"]), motivo, float(ef["delta"]))
	_m.estado.pa_actual += int(p.get("movimientos", 0))
	if not (p.get("economia", _VACIO) as Dictionary).is_empty():
		_m.economia.ajustar(p["economia"])
	var x := _rw()
	if p.has("temporal"):
		(x.get_or_add("temp", {}) as Dictionary)[id] = ahora + int(p["temporal"]["semanas"])
	var rec: Dictionary = x.get_or_add("recarga", {})
	if bool(p.get("recarga_todo", false)):
		rec.clear()
	rec[id] = ahora + int(p["recarga"])
	_m.estado.registrar_accion("habilidad", {"accion": "poder", "id": id})


func reglas_temporales() -> Array:
	## Reglas de los poderes que siguen en efecto (para ReglasVigentes): [{clave: valor}].
	var res: Array = []
	var t: Dictionary = _ext().get("temp", _VACIO)
	if t.is_empty():
		return res
	var nodos: Dictionary = _cfg().get("nodos", _VACIO)
	for id in t:
		if _restante(t, String(id)) > 0 and nodos.has(id):
			res.append(nodos[id]["poder"]["temporal"]["reglas"])
	return res


func firma_temporales() -> Array:
	## Ids de los poderes con reglas en efecto (para la caché de ReglasVigentes).
	var res: Array = []
	var t: Dictionary = _ext().get("temp", _VACIO)
	for id in t:
		if _restante(t, String(id)) > 0:
			res.append(id)
	return res


func reproducir(ent: Dictionary) -> void:
	## Replay de una entrada «ext» (módulo habilidad, accion «poder»).
	if bool(verificar_poder(String(ent["a"]))["ok"]):
		_usar(String(ent["a"]))
