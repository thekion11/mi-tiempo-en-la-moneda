class_name EmpresasEpisodios
extends RefCounted
## Episodios de las empresas del Estado (r12, dueño 16-dic-2026: «las empresas del estado son practicamente puros numeros, sin
## profundidad y sin estetica»; docs/DECISIONES.md §R12-EMP). Una huelga (tras recortar personal) o un escándalo de gestión (gerente
## operador) abren un episodio en la empresa, que el jugador resuelve con una de tres opciones de data/leyes.json › empresas_estado ›
## episodios: caja, aprobación nacional, aprobación en las regiones donde opera la empresa, capital, dotación y perfil del gerente.
## Sin respuesta en `plazo_semanas`, se aplica «ignorar». Un episodio por empresa a la vez.
## También reparte el empleo regional (empleo_regional): expandir y contratar suman en las regiones de la empresa, recortar resta.
## Estado en estado.extra["empresas_epi"] = {id: {t, desde}}; resolver es una entrada «ext» (módulo empresas, accion «episodio»,
## a = id, b = opción) que valida y ejecuta MotorEmpresas. Sin azar propio: los episodios nacen del azar ya sembrado de MotorEmpresas.

var _ref: WeakRef


func _init(p_motor: MotorTurno) -> void:
	_ref = weakref(p_motor)


func cfg() -> Dictionary:
	## Configuración de los episodios ({} si los datos no la traen).
	return (_ref.get_ref() as MotorTurno).catalogo_leyes.get("empresas_estado", {}).get("episodios", {})


func abiertos() -> Dictionary:
	## Solo salida: {id: {t, desde}} de los episodios sin resolver (copia).
	return ((_ref.get_ref() as MotorTurno).estado.extra.get("empresas_epi", {}) as Dictionary).duplicate(true)


func de(id: String) -> Dictionary:
	## Episodio abierto de una empresa ({} si no tiene).
	return ((_ref.get_ref() as MotorTurno).estado.extra.get("empresas_epi", {}) as Dictionary).get(id, {}).duplicate()


func vence(id: String) -> int:
	## Semana en que el episodio abierto de la empresa se aplica solo como «ignorar» (-1 si no hay episodio).
	var ep := de(id)
	if ep.is_empty():
		return -1
	return int(ep["desde"]) + int(cfg().get("plazo_semanas", 0))


func abrir(id: String, tipo: String) -> void:
	## Abre un episodio `tipo` en la empresa si los datos lo traen y no tiene otro abierto.
	var _m: MotorTurno = _ref.get_ref()
	if not (cfg().get("tipos", {}) as Dictionary).has(tipo):
		return
	if not _m.estado.extra.has("empresas_epi"):
		_m.estado.extra["empresas_epi"] = {}
	var st: Dictionary = _m.estado.extra["empresas_epi"]
	if st.has(id):
		return
	st[id] = {"t": tipo, "desde": _m.estado.turno_actual}
	_m.estado.registrar_accion("empresa", {"accion": "episodio_" + tipo, "id": id, "b": ""})


func verificar(id: String, opcion: String) -> Dictionary:
	## ¿Se puede resolver el episodio de la empresa `id` con `opcion`? {ok} o {ok:false, razon}.
	var _m: MotorTurno = _ref.get_ref()
	var ep := de(id)
	if ep.is_empty():
		return {"ok": false, "razon": "empresa_sin_episodio"}
	var op: Variant = cfg()["tipos"][String(ep["t"])]["opciones"].get(opcion)
	if not op is Dictionary:
		return {"ok": false, "razon": "empresa_parametro"}
	if float(op["costo_fiscal"]) > 0.0 and _m.estado.ind("fiscal") < float(op["costo_fiscal"]):
		return {"ok": false, "razon": "empresa_sin_caja"}
	return {"ok": true}


func resolver(id: String, opcion: String) -> String:
	## Aplica la opción elegida (ya verificada), cierra el episodio y devuelve su texto.
	var _m: MotorTurno = _ref.get_ref()
	var ep := de(id)
	var op: Dictionary = cfg()["tipos"][String(ep["t"])]["opciones"][opcion]
	_aplicar(id, op)
	(_m.estado.extra["empresas_epi"] as Dictionary).erase(id)
	_m.estado.registrar_accion("empresa", {"accion": "resuelto", "id": id, "b": opcion})
	return String(op["texto"])


func amanecer() -> void:
	## Los episodios vencidos se aplican como «ignorar» (en orden de id, determinista).
	var _m: MotorTurno = _ref.get_ref()
	var st: Dictionary = _m.estado.extra.get("empresas_epi", {})
	if st.is_empty():
		return
	var ids: Array = st.keys()
	ids.sort()
	for id in ids:
		if _m.estado.turno_actual < vence(String(id)):
			continue
		var ign: Dictionary = cfg()["tipos"][String(st[id]["t"])]["ignorar"]
		_aplicar(String(id), ign)
		st.erase(id)
		_m.estado.registrar_accion("empresa", {"accion": "ignorado", "id": String(id), "b": ""})


func empleo(id: String, clave: String) -> void:
	## Aprobación por empleo en las regiones de la empresa (empleo_regional › clave), repartida entre ellas.
	var v := float((_ref.get_ref() as MotorTurno).catalogo_leyes.get("empresas_estado", {}).get("empleo_regional", {}).get(clave, 0.0))
	regional(id, v)


func regional(id: String, v: float) -> void:
	## Suma `v` de aprobación repartida entre las regiones donde opera la empresa (nada si no tiene foco regional).
	var _m: MotorTurno = _ref.get_ref()
	var regs: Array = _m.mod.empresas.buscar(id).get("regiones", [])
	if is_zero_approx(v) or regs.is_empty():
		return
	for r in regs:
		_m.fx.delta_aprobacion(v / float(regs.size()), String(r))


func _aplicar(id: String, op: Dictionary) -> void:
	var _m: MotorTurno = _ref.get_ref()
	var me: MotorEmpresas = _m.mod.empresas
	var motivo := String(me._acc().get("texto_motivo", ""))
	if float(op.get("costo_fiscal", 0.0)) > 0.0:
		_m.fx.sumar_ind("fiscal", -float(op["costo_fiscal"]), motivo)
	if not is_zero_approx(float(op.get("capital", 0.0))):
		_m.fx.sumar_ind("capital", float(op["capital"]), motivo)
	if not is_zero_approx(float(op.get("aprobacion", 0.0))):
		_m.fx.delta_aprobacion(float(op["aprobacion"]), "")
	regional(id, float(op.get("regional", 0.0)))
	var cambia_dot := not is_zero_approx(float(op.get("dot", 0.0)))
	if cambia_dot or op.has("gerente"):
		var s := me.estado_de(id)
		var dot: Dictionary = me._acc()["dotacion"]
		if cambia_dot:
			s["dot"] = clampf(float(s["dot"]) + float(op["dot"]), float(dot["min"]), float(dot["max"]))
		if op.has("gerente"):
			s["gerente"] = String(op["gerente"])
		me._guardar(id, s)
