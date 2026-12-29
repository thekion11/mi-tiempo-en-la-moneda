class_name MotorMundo
extends RefCounted
## El mundo (docs/DECISIONES.md §CX; pedido del usuario: «poder ver todos los demas paises, visitas de estado como misiones»). Relación de
## Chile con cada Estado Miembro de la ONU (catálogo real en data/mundo.json; las cifras de relación son ilustrativas, de 0 a 100) y visitas
## de Estado: una misión con un objetivo (abrir mercados, acuerdo de cooperación o gesto político) que puede resultar o no según la relación.
## Cifras en data/leyes.json › mundo. Azar propio (semilla, semana, país y objetivo). Estado: estado.extra["mundo"] = {rel, ultima, visitas}.

var catalogo: Dictionary = {}  # data/mundo.json (lo entrega Partida.armar)
var _ref: WeakRef  # referencia débil: evita el ciclo RefCounted motor <-> módulo
var _azar := RandomNumberGenerator.new()
var _por_iso: Dictionary = {}
var m: MotorTurno:
	get:
		return _ref.get_ref() as MotorTurno


func _init(p_motor: MotorTurno) -> void:
	_ref = weakref(p_motor)


var _cfg_c: Dictionary = {}  # caché de la sección de leyes (los datos no se reemplazan durante la partida; solo se ajustan en su lugar)


func _cfg() -> Dictionary:
	if _cfg_c.is_empty():
		_cfg_c = (_ref.get_ref() as MotorTurno).catalogo_leyes["mundo"]
	return _cfg_c


func _st() -> Dictionary:
	## Estado del mundo (solo lectura: se escribe al actuar).
	return (_ref.get_ref() as MotorTurno).estado.extra.get("mundo", {"rel": {}, "ultima": -1000, "visitas": 0})


func pais(iso: String) -> Dictionary:
	## Ficha del catálogo ({iso, nombre, nombre_oficial, continente, subregion, grupo_onu}) o {} si no existe.
	if _por_iso.is_empty():
		for p in catalogo.get("paises", []):
			_por_iso[String(p["iso"])] = p
	return _por_iso.get(iso, {})


func relacion(iso: String, extra: float = 0.0) -> float:
	## Relación de Chile con el país (0 a 100, ilustrativa): la inicial, más los eventos con vecinos ya ocurridos, más lo ganado o perdido en visitas. `extra`: cuánto quedaría si se moviera esos puntos.
	var p := pais(iso)
	if p.is_empty():
		return 0.0
	var base := relacion_base(iso)
	return clampf((_ref.get_ref() as MotorTurno).eventos.relacion_exterior(iso, base) + float(_st()["rel"].get(iso, 0.0)) + extra, 0.0, 100.0)


func relacion_base(iso: String) -> float:
	## La relación de siempre con el país, sin lo que pasó en la partida (0 si el país no está, como relacion).
	var cfg := _cfg()
	return 0.0 if pais(iso).is_empty() else float(cfg["relaciones_iniciales"].get(iso, cfg["relacion_base_grupo"][String(pais(iso)["grupo_onu"])]))


func tramo(valor: float) -> String:
	## Texto del tramo de relación («Aliado cercano», «Relación fría»…).
	for t in _cfg()["tramos_relacion"]:
		if valor >= float(t["desde"]):
			return String(t["texto"])
	return ""


func paises(continente: String = "") -> Array[Dictionary]:
	## Todos los países menos Chile (o los de un continente), con su relación: [{iso, nombre, continente, subregion, grupo_onu, relacion}].
	var lista: Array[Dictionary] = []
	for p in catalogo.get("paises", []):
		if String(p["iso"]) != "CHL" and (continente == "" or String(p["continente"]) == continente):
			var f: Dictionary = p.duplicate()
			f["relacion"] = relacion(String(p["iso"]))
			lista.append(f)
	return lista


func _objetivo(id: String) -> Dictionary:
	for o in _cfg()["visita"]["objetivos"]:
		if String(o["id"]) == id:
			return o
	return {}


func prob_exito(iso: String, objetivo: String) -> float:
	## Probabilidad de que la visita cumpla su objetivo: sube con la relación. 0 si el país o el objetivo no existen.
	var o := _objetivo(objetivo)
	if o.is_empty() or pais(iso).is_empty():
		return 0.0
	var v: Dictionary = _cfg()["visita"]
	return clampf(float(o["exito_base"]) + float(o["exito_por_relacion"]) * (relacion(iso) - float(_cfg()["relacion_neutral"])), float(v["exito_min"]), float(v["exito_max"]))


func semanas_para_visita() -> int:
	## Semanas que faltan para poder hacer otra visita de Estado (0 = ya se puede).
	var pasadas := (_ref.get_ref() as MotorTurno).eventos.semana_abs() - int(_st()["ultima"])
	return 0 if pasadas < 0 else maxi(0, int(_cfg()["visita"]["semanas_entre_visitas"]) - pasadas)  # si el contador de semanas retrocediera, la espera se da por cumplida


func verificar_visita(iso: String, objetivo: String) -> Dictionary:
	## ¿Se puede hacer esta visita ahora? {ok, costo, costo_capital, prob} o {ok:false, razon}.
	var e := (_ref.get_ref() as MotorTurno).estado
	var v: Dictionary = _cfg()["visita"]
	if e.etapa != "gobierno":
		return {"ok": false, "razon": "mundo_fuera_de_etapa"}
	if iso == "CHL" or pais(iso).is_empty() or _objetivo(objetivo).is_empty():
		return {"ok": false, "razon": "mundo_opcion_invalida"}
	if semanas_para_visita() > 0:
		return {"ok": false, "razon": "mundo_muy_pronto"}
	if e.pa_actual < int(v["costo_movimientos"]):
		return {"ok": false, "razon": "pa_insuficiente", "costo": int(v["costo_movimientos"])}
	if e.ind("capital") < float(v["costo_capital"]):
		return {"ok": false, "razon": "mundo_sin_capital"}
	return {"ok": true, "costo": int(v["costo_movimientos"]), "costo_capital": float(v["costo_capital"]), "prob": prob_exito(iso, objetivo)}


func visitar(iso: String, objetivo: String) -> Dictionary:
	## Visita de Estado: gasta movimientos y capital; según la relación cumple o no su objetivo, aplica sus efectos y mueve la relación.
	## Se registra en el guardado. {ok, exito, efectos, relacion, texto} o {ok:false, razon} sin cambiar nada.
	var _m: MotorTurno = _ref.get_ref()  # una sola resolución de la referencia débil por llamada (§EX)
	var v := verificar_visita(iso, objetivo)
	if not bool(v["ok"]):
		return v
	var e := _m.estado
	var o := _objetivo(objetivo)
	e.registrar_entrada("ext", {"modulo": "mundo", "accion": "visita", "a": iso, "b": objetivo})
	_azar.seed = Huella.fnv32("%d:%d:mundo:%s:%s" % [e.semilla, _m.eventos.semana_abs(), iso, objetivo])
	var exito := _azar.randf() < float(v["prob"])
	e.pa_actual -= int(v["costo"])
	_m.fx.sumar_ind("capital", -float(v["costo_capital"]))
	var st: Dictionary = _st().duplicate(true)
	st["rel"][iso] = float(st["rel"].get(iso, 0.0)) + float(o["relacion_exito" if exito else "relacion_fracaso"])
	var tope := float(_m.catalogo_leyes["limites_indicadores"]["max"])
	st["rel"][iso] = clampf(float(st["rel"][iso]), -tope, tope)  # la relación guardada no crece sin fin
	st["ultima"] = _m.eventos.semana_abs()
	st["visitas"] = int(st["visitas"]) + 1
	var hist: Array = st.get("hist", {}).get(iso, []).filter(func(w: int) -> bool: return _m.eventos.semana_abs() - w < int(_cfg()["visita"]["ventana_repetida"]))  # revisión 16-dic (A16)
	var factor := pow(float(_cfg()["visita"].get("rendimiento_repetida", 1.0)), float(hist.size())) if exito else 1.0  # volver al mismo país rinde cada vez menos
	hist.append(_m.eventos.semana_abs())
	if not st.has("hist"):
		st["hist"] = {}
	st["hist"][iso] = hist
	e.extra["mundo"] = st
	var hechos: Array = []
	for ef in o["exito" if exito else "fracaso"]:
		var e2 := {"ind": ef["ind"], "delta": float(ef["delta"]) * factor}
		if String(ef["ind"]) == "aprobacion":
			e2["alcance"] = "nacional"
		_m.fx.aplicar_efecto(e2, 1.0, "")
		hechos.append({"ind": ef["ind"], "delta": float(e2["delta"])})
	e.registrar_accion("visita_estado", {"pais": iso, "objetivo": objetivo, "exito": exito})
	return {"ok": true, "exito": exito, "efectos": hechos, "relacion": relacion(iso), "ficha": pais(iso), "plantilla": String(o["texto_exito" if exito else "texto_fracaso"]), "texto": String(o["texto_exito" if exito else "texto_fracaso"]).replace("{pais}", String(pais(iso).get("nombre_oficial", pais(iso)["nombre"])))}


func sumar_relacion(iso: String, delta: float) -> void:
	## Mueve la relación con un país (lo usan las gestiones de diplomacia); ignora países que no existen.
	if pais(iso).is_empty():
		return
	var st: Dictionary = _st().duplicate(true)
	st["rel"][iso] = float(st["rel"].get(iso, 0.0)) + delta
	(_ref.get_ref() as MotorTurno).estado.extra["mundo"] = st


func jugar_exterior(idx: int, iso: String) -> Dictionary:
	## §EE (dueño, 8-dic-2026: «3 a»): carta de relaciones exteriores arrastrada sobre un país del mapa: se juega como siempre y su
	## efecto en la relación va a ese país. Solo cartas con «exterior». La entrada «destino» va DESPUÉS de la jugada en el guardado.
	var _m: MotorTurno = _ref.get_ref()  # una sola resolución de la referencia débil por llamada (§EX)
	var e := _m.estado
	if idx < 0 or idx >= e.mano.size() or not (e.mano[idx] as Dictionary).has("exterior"):
		return {"ok": false, "razon": "mundo_carta_no_exterior"}
	if iso == "CHL" or pais(iso).is_empty():
		return {"ok": false, "razon": "mundo_opcion_invalida"}
	var id := String(e.mano[idx]["id"])
	var res := _m.jugar_carta(idx)
	if bool(res.get("ok", false)):
		e.registrar_entrada("ext", {"modulo": "mundo", "accion": "destino", "a": iso, "b": id})
		_destino(iso, id)
		res["pais"] = iso
	return res


func _destino(iso: String, id: String) -> void:
	## Marca el país en la última jugada de esa carta (registro de acciones), que lee MotorEventos.gestiones_exteriores.
	var _m: MotorTurno = _ref.get_ref()  # una sola resolución de la referencia débil por llamada (§EX)
	var reg := _m.estado.registro_acciones
	for i in range(reg.size() - 1, -1, -1):
		if String(reg[i]["tipo"]) == "carta" and String(reg[i]["detalle"]["id"]) == id:
			reg[i]["detalle"]["pais"] = iso
			_m.eventos.gest.invalidar()  # cambió el país de una carta ya registrada: las gestiones exteriores se rehacen
			return


func reproducir(ent: Dictionary) -> void:
	## Replay de una entrada «ext» del módulo mundo.
	if String(ent["accion"]) == "visita":
		visitar(String(ent["a"]), String(ent["b"]))
	elif String(ent["accion"]) == "destino":
		_destino(String(ent["a"]), String(ent["b"]))
