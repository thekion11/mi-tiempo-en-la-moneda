class_name ColaEmpresas
extends RefCounted
## Cola de decisiones por empresa del Estado (§FB, dueño 12-dic-2026: «poder poner en la cola las mejoras o modificaciones en las empresas del estado»).
## Cada empresa admite una decisión por semana (MotorEmpresas); con la cola el jugador deja anotadas las siguientes y el motor las ejecuta
## solas, una por empresa y por semana, al amanecer, cuando ya se pueden (caja, obra en curso, topes). Si una espera más de espera_max_semanas, se descarta.
## Encolar y quitar son entradas «ext» del guardado (módulo empresas); la ejecución automática es determinista y no se registra como entrada.
## Estado en estado.extra["cola_empresas"] = {id: [{accion, b, desde}]}.

var _ref: WeakRef
var m: MotorTurno:
	get:
		return _ref.get_ref() as MotorTurno
var ultimos: Array[String] = []  # textos de lo ejecutado o descartado en el último amanecer (solo salida para la UI)


func _init(p_motor: MotorTurno) -> void:
	_ref = weakref(p_motor)


func cfg() -> Dictionary:
	## Configuración de la cola ({} si los datos no la traen).
	return (_ref.get_ref() as MotorTurno).catalogo_leyes.get("empresas_estado", {}).get("cola", {})


func _st() -> Dictionary:
	var e := (_ref.get_ref() as MotorTurno).estado
	if not e.extra.has("cola_empresas"):
		e.extra["cola_empresas"] = {}
	return e.extra["cola_empresas"]


func cola_de(id: String) -> Array:
	## Decisiones en espera de una empresa, en orden ([] si no hay).
	return (_st().get(id, []) as Array).duplicate(true)


func total() -> int:
	## Decisiones en espera en todas las empresas.
	var n := 0
	for id in _st():
		n += (_st()[id] as Array).size()
	return n


func verificar_encolar(id: String, accion: String, _b: String) -> Dictionary:
	## ¿Se puede poner `accion` (con parámetro `b`) en la cola de la empresa `id`? {ok} o {ok:false, razon}.
	var c := cfg()
	var _m: MotorTurno = _ref.get_ref()
	if c.is_empty() or not (accion in c["acciones"]):
		return {"ok": false, "razon": "empresa_parametro"}
	if _m.estado.etapa != "gobierno":
		return {"ok": false, "razon": "empresa_sin_gobierno"}
	var e: Dictionary = _m.mod.empresas.buscar(id)
	if e.is_empty():
		return {"ok": false, "razon": "empresa_invalida"}
	if String(e["control"]) != "total":
		return {"ok": false, "razon": "empresa_parcial"}
	if (_st().get(id, []) as Array).size() >= int(c["max_por_empresa"]):
		return {"ok": false, "razon": "cola_llena"}
	return {"ok": true}


func encolar(id: String, accion: String, b: String = "") -> Dictionary:
	## Anota una decisión en la cola de la empresa y la registra en el guardado. {ok, texto} o {ok:false, razon}.
	var v := verificar_encolar(id, accion, b)
	if not bool(v["ok"]):
		return v
	(_ref.get_ref() as MotorTurno).estado.registrar_entrada("ext", {"modulo": "empresas", "accion": "encolar", "a": id, "b": accion + "|" + b})
	return {"ok": true, "texto": _poner(id, accion, b)}


func quitar(id: String, k: int) -> Dictionary:
	## Saca de la cola la decisión número `k` (desde 0) de la empresa; se registra en el guardado.
	var q: Array = _st().get(id, [])
	if k < 0 or k >= q.size():
		return {"ok": false, "razon": "empresa_parametro"}
	(_ref.get_ref() as MotorTurno).estado.registrar_entrada("ext", {"modulo": "empresas", "accion": "desencolar", "a": id, "b": str(k)})
	_sacar(id, k)
	return {"ok": true, "texto": "Decisión quitada de la cola."}


func reproducir(ent: Dictionary) -> bool:
	## Replay de «encolar» y «desencolar»; true si la entrada era de la cola.
	var acc := String(ent["accion"])
	if acc == "encolar":
		var partes := String(ent["b"]).split("|")
		if bool(verificar_encolar(String(ent["a"]), partes[0], partes[1] if partes.size() > 1 else "")["ok"]):
			_poner(String(ent["a"]), partes[0], partes[1] if partes.size() > 1 else "")
		return true
	if acc == "desencolar":
		_sacar(String(ent["a"]), int(ent["b"]))
		return true
	return false


func _poner(id: String, accion: String, b: String) -> String:
	var st := _st()
	if not st.has(id):
		st[id] = []
	(st[id] as Array).append({"accion": accion, "b": b, "desde": (_ref.get_ref() as MotorTurno).estado.turno_actual})
	return "En cola: %s (%d en espera)." % [nombre_accion(accion, b), (st[id] as Array).size()]


func _sacar(id: String, k: int) -> void:
	var st := _st()
	var q: Array = st.get(id, [])
	if k >= 0 and k < q.size():
		q.remove_at(k)
	if q.is_empty():
		st.erase(id)


func amanecer() -> void:
	## Al amanecer de cada semana de gobierno: ejecuta la primera decisión de cada cola si ya se puede; descarta las que esperaron demasiado.
	ultimos.clear()
	var _m: MotorTurno = _ref.get_ref()
	var c := cfg()
	if c.is_empty() or _m.estado.etapa != "gobierno" or _st().is_empty():
		return
	var me: MotorEmpresas = _m.mod.empresas
	var ids := _st().keys()
	ids.sort()
	for id in ids:
		var q: Array = _st()[id]
		var d: Dictionary = q[0]
		var nombre := String(me.buscar(String(id)).get("nombre", id))
		if bool(me.verificar(String(d["accion"]), String(id), String(d["b"]))["ok"]):
			var t := me.ejecutar_desde_cola(String(d["accion"]), String(id), String(d["b"]))
			_sacar(String(id), 0)
			ultimos.append("%s: %s" % [nombre, t])
		elif _m.estado.turno_actual - int(d["desde"]) > int(c["espera_max_semanas"]):
			_sacar(String(id), 0)
			ultimos.append("%s: se descartó «%s», esperó más de %d semanas sin poder hacerse." % [nombre, nombre_accion(String(d["accion"]), String(d["b"])), int(c["espera_max_semanas"])])


static func nombre_accion(accion: String, b: String) -> String:
	## Nombre corto de una decisión para la cola.
	match accion:
		"potenciar":
			return "aporte de capital"
		"modernizar":
			return "modernización"
		"expandir":
			return "expansión"
		"tarifa":
			return "tarifa al alza" if b == "subir" else "tarifa a la baja"
		"dotacion":
			return "más dotación" if b == "mas" else "menos dotación"
		"retiro":
			return "retiro de utilidades al %s %%" % b
		"nombrar":
			return "nuevo gerente"
	return accion
