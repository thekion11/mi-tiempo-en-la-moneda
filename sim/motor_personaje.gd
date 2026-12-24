class_name MotorPersonaje
extends RefCounted
## Personaje del jugador (sistemas v3, A; dueño, 4-dic-2026: «a′: y que sea mas profundo»). V3-15: `partido.personaje` con biografía por
## 3 etapas cuya combinación es la trayectoria, que propone la habilidad de PR-16 (el jugador puede cambiarla; los bonos nunca se apilan:
## una sola habilidad activa). V3-16: 2 a 3 rasgos con pro y contra (al menos uno con costo); los mods de etapas y rasgos son fracciones
## que se aplican una vez al empezar cada gobierno sobre el valor del indicador, con tope ±tope_mod_indicador por indicador. Estilo de
## liderazgo (base de V3-19): deltas semanales en gobierno; se cambia una vez por gobierno pagando capital (entrada «ext», módulo
## «personaje»). Sin `partido.personaje` (guardados viejos) no hace nada: la UI ve la trayectoria derivada de la habilidad.
## V3-17: esqueletos en el clóset sorteados con azar propio (Huella.fnv32 de la semilla) que pueden salir a la luz cada semana de gobierno;
## la reputación modula el daño. V3-18: 3 figuras ficticias con vínculo −100..100 que cambia con el estilo, los gestos (entrada «ext»
## accion «relacion») y el pasado; al cruzar ±umbral dan su evento una vez por gobierno. V3-19: el estilo cambia la lealtad de los
## ministros (presupuesto), el apoyo del Congreso (MotorLegal), la mesa de la oposición (oposicion_mesa) y el tono de la prensa.
## Estado: estado.extra["personaje"] = {aplicado: ciclo, estilo: S, cambio: ciclo[, revelados: [id], rel: {id: delta}, gatillo: {clave: ciclo},
## gesto: semana]} (las claves opcionales se crean solo al ocurrir algo). Cifras en data/leyes.json › personaje.

const INDICADORES := ["aprobacion", "capital", "cohesion", "fiscal"]
const ETAPAS := ["formacion", "oficio", "politica"]

var _ref: WeakRef
var _azar := RandomNumberGenerator.new()
var _eventos: Array[Dictionary] = []  # eventos de la semana (pasado, relaciones, prensa), los entrega eventos_semana()
var m: MotorTurno:
	get:
		return _ref.get_ref() as MotorTurno


func _init(p_motor: MotorTurno) -> void:
	_ref = weakref(p_motor)


static func habilidad_propuesta(etapas: Dictionary, cfg: Dictionary, cfg_hab: Dictionary) -> String:
	## Habilidad que propone la trayectoria: la que más puntos suman las 3 etapas (empate: el orden de leyes.json › habilidades).
	var mejor := String(cfg_hab["defecto"])
	var max_p := 0
	for h in cfg_hab["opciones"]:
		var p := 0
		for et in ETAPAS:
			var op: Dictionary = cfg["etapas"][et].get(String(etapas.get(et, "")), {})
			p += int(op.get("habilidad", {}).get(h, 0))
		if p > max_p:
			max_p = p
			mejor = String(h)
	return mejor


static func trayectoria_de(habilidad: String, cfg: Dictionary) -> Dictionary:
	## Etapas por defecto de una habilidad (migración de guardados viejos y «personaje rápido»).
	var t: Dictionary = cfg["trayectorias"]
	return (t.get(habilidad, t.values()[0]) as Dictionary).duplicate()


static func validar(pj: Dictionary, cfg: Dictionary) -> Dictionary:
	## ¿Es válido el personaje? {ok} o {ok:false, razon}: etapas conocidas, 2 a 3 rasgos distintos y conocidos, estilo conocido.
	for et in ETAPAS:
		if not cfg["etapas"][et].has(String(pj.get("etapas", {}).get(et, ""))):
			return {"ok": false, "razon": "personaje_etapa"}
	var r: Array = pj.get("rasgos", [])
	var unicos := {}
	for id in r:
		if not cfg["rasgos"].has(String(id)):
			return {"ok": false, "razon": "personaje_rasgo"}
		unicos[String(id)] = true
	if unicos.size() != r.size() or r.size() < int(cfg["rasgos_min"]) or r.size() > int(cfg["rasgos_max"]):
		return {"ok": false, "razon": "personaje_rasgos_cantidad"}
	if not cfg["estilos"].has(String(pj.get("estilo", ""))):
		return {"ok": false, "razon": "personaje_estilo"}
	return {"ok": true}


static func crear(partido: Dictionary, pj: Dictionary, leyes: Dictionary) -> Dictionary:
	## Fija partido.personaje (nombre acortado, etapas, rasgos, estilo) si es válido; la habilidad queda la del partido. {ok} o {ok:false, razon}.
	var cfg: Dictionary = leyes["personaje"]
	var v := validar(pj, cfg)
	if not bool(v["ok"]):
		return v
	partido["personaje"] = {"nombre": MotorCartas.limpiar_nombre(String(pj.get("nombre", "")), int(cfg["largo_nombre_max"])),
		"etapas": (pj["etapas"] as Dictionary).duplicate(), "rasgos": (pj["rasgos"] as Array).duplicate(), "estilo": String(pj["estilo"])}
	for k in ["pasado", "relaciones"]:  # opcionales (V3-17/18): sin ellos se sortean con la semilla
		if pj.has(k):
			partido["personaje"][k] = pj[k].duplicate()
	return {"ok": true}


static func cambiar_habilidad(partido: Dictionary, nueva: String, cfg_hab: Dictionary) -> void:
	## Cambia la habilidad del partido quitando el bono de la anterior antes de sumar el de la nueva (nunca se apilan).
	var vieja: Dictionary = cfg_hab["opciones"].get(String(partido.get("habilidad", "")), {})
	var ind: Dictionary = partido["indicadores_iniciales"]
	for k in INDICADORES:
		if vieja.has(k):
			ind[k] = float(ind[k]) - float(vieja[k])
	GeneradorPartido.aplicar_habilidad(partido, nueva, String(partido.get("color_emblema", "")), cfg_hab)


static func mods(pj: Dictionary, cfg: Dictionary, factor_contra: float = 1.0) -> Dictionary:
	## Suma de mods de etapas y rasgos (pro y contra × factor_contra: rasgos maduros, V3-23) por indicador, acotada a ±tope_mod_indicador.
	var tot := {}
	var fuentes: Array = []
	for et in ETAPAS:
		fuentes.append(cfg["etapas"][et].get(String(pj.get("etapas", {}).get(et, "")), {}).get("mods", {}))
	for id in pj.get("rasgos", []):
		var r: Dictionary = cfg["rasgos"].get(String(id), {})
		fuentes.append(r.get("pro", {}))
		var contra := {}
		for k in r.get("contra", {}):
			contra[k] = float(r["contra"][k]) * factor_contra
		fuentes.append(contra)
	for f in fuentes:
		for k in f:
			tot[k] = float(tot.get(k, 0.0)) + float(f[k])
	var tope := float(cfg["tope_mod_indicador"])
	for k in tot:
		tot[k] = clampf(float(tot[k]), -tope, tope)
	return tot


var _cfg_c: Dictionary = {}  # caché de la sección de leyes (los datos no se reemplazan durante la partida; solo se ajustan en su lugar)


func _cfg() -> Dictionary:
	if _cfg_c.is_empty():
		_cfg_c = (_ref.get_ref() as MotorTurno).catalogo_leyes.get("personaje", {})
	return _cfg_c


func personaje() -> Dictionary:
	## Personaje de la partida; sin uno guardado, el derivado de la habilidad (solo lectura, sin efectos).
	var _m: MotorTurno = _ref.get_ref()  # una sola resolución de la referencia débil por llamada (§EX)
	var pj: Dictionary = _m.estado.partido.get("personaje", {})
	if not pj.is_empty() or _cfg().is_empty():
		return pj
	var hab := String(_m.estado.partido.get("habilidad", _m.catalogo_leyes["habilidades"]["defecto"]))
	return {"nombre": "", "etapas": trayectoria_de(hab, _cfg()), "rasgos": [], "estilo": String(_cfg()["estilo_defecto"]), "derivado": true}


func activo() -> bool:
	## ¿La partida tiene personaje propio (con efectos)?
	return not _cfg().is_empty() and not ((_ref.get_ref() as MotorTurno).estado.partido.get("personaje", {}) as Dictionary).is_empty()


func _st() -> Dictionary:
	var _m: MotorTurno = _ref.get_ref()  # una sola resolución de la referencia débil por llamada (§EX)
	if not _m.estado.extra.has("personaje"):
		_m.estado.extra["personaje"] = {"aplicado": 0, "estilo": String(_m.estado.partido["personaje"]["estilo"]), "cambio": 0}
	return _m.estado.extra["personaje"]


func fijar_estilo(nuevo: String) -> void:
	## Fija el estilo vigente sin costo (lo usa EvolucionPersonaje entre gobiernos, que cobra experiencia).
	_st()["estilo"] = nuevo


func estilo() -> String:
	## Estilo de liderazgo vigente (el elegido o el último cambio).
	return String(_st()["estilo"]) if activo() else String(personaje().get("estilo", ""))


func amanecer() -> void:
	## Gobierno: al empezar cada gobierno aplica los mods de biografía y rasgos; cada semana, los del estilo.
	var _m: MotorTurno = _ref.get_ref()  # una sola resolución de la referencia débil por llamada (§EX)
	if not activo() or _m.estado.etapa != "gobierno":
		return
	var st := _st()
	var c := _cfg()
	if int(st["aplicado"]) != _m.estado.ciclo:
		if int(st["aplicado"]) == 0:  # puntos de creación de los esqueletos: una sola vez, en el primer gobierno
			_m.fx.sumar_ind("capital", float(c["pasado"]["capital_por_esqueleto"]) * float(pasado().size()), String(c["texto_motivo_pasado"]))
		st["aplicado"] = _m.estado.ciclo
		var md := mods(_m.estado.partido["personaje"], c, _m.mod.evolucion.factor_contra())
		for k in md:
			_m.fx.sumar_ind(String(k), _m.estado.ind(String(k)) * float(md[k]), String(c["texto_motivo"]))
	var sem: Dictionary = c["estilos"][String(st["estilo"])]["semanal"]
	for k in sem:
		_m.fx.sumar_ind(String(k), float(sem[k]), String(c["texto_motivo_estilo"]))
	_semana_pasado()
	_semana_relaciones()
	_semana_prensa()


func verificar_cambio(nuevo: String) -> Dictionary:
	## ¿Se puede cambiar al estilo `nuevo`? Una vez por gobierno, con capital suficiente.
	var _m: MotorTurno = _ref.get_ref()  # una sola resolución de la referencia débil por llamada (§EX)
	if not activo() or _m.estado.etapa != "gobierno":
		return {"ok": false, "razon": "personaje_sin_gobierno"}
	if not _cfg()["estilos"].has(nuevo) or nuevo == estilo():
		return {"ok": false, "razon": "personaje_estilo"}
	if int(_st()["cambio"]) == _m.estado.ciclo:
		return {"ok": false, "razon": "personaje_estilo_usado"}
	if _m.estado.ind("capital") < float(_cfg()["costo_cambio_estilo"]):
		return {"ok": false, "razon": "personaje_sin_capital"}
	return {"ok": true}


func cambiar_estilo(nuevo: String) -> Dictionary:
	## Cambia el estilo de liderazgo pagando capital; se registra como entrada «ext». {ok} o {ok:false, razon} sin cambiar nada.
	var v := verificar_cambio(nuevo)
	if not bool(v["ok"]):
		return v
	(_ref.get_ref() as MotorTurno).estado.registrar_entrada("ext", {"modulo": "personaje", "accion": "estilo", "a": nuevo, "b": ""})
	_aplicar_cambio(nuevo)
	return {"ok": true}


func _aplicar_cambio(nuevo: String) -> void:
	var _m: MotorTurno = _ref.get_ref()  # una sola resolución de la referencia débil por llamada (§EX)
	var st := _st()
	st["estilo"] = nuevo
	st["cambio"] = _m.estado.ciclo
	_m.fx.sumar_ind("capital", -float(_cfg()["costo_cambio_estilo"]), String(_cfg()["texto_motivo_estilo"]))
	_m.estado.registrar_accion("personaje_estilo", {"estilo": nuevo})


func reproducir(ent: Dictionary) -> void:
	## Replay de un cambio de estilo o de un gesto con una figura.
	if String(ent["accion"]) == "estilo" and bool(verificar_cambio(String(ent["a"]))["ok"]):
		_aplicar_cambio(String(ent["a"]))
	elif String(ent["accion"]) == "relacion" and bool(verificar_gesto(String(ent["a"]), String(ent["b"]))["ok"]):
		_aplicar_gesto(String(ent["a"]), String(ent["b"]))



# ---------------------------------------------------------------- V3-19: reacciones al estilo
func reaccion(clave: String) -> float:
	## Reacción de los actores a tu estilo (ministros_lealtad, congreso, oposicion_mesa); 0 sin personaje propio. No crea estado.
	var _m: MotorTurno = _ref.get_ref()  # una sola resolución de la referencia débil por llamada (§EX)
	if not activo():
		return 0.0
	var est := String(_m.estado.extra.get("personaje", {}).get("estilo", _m.estado.partido["personaje"]["estilo"]))
	return float(_cfg()["estilos"].get(est, {}).get(clave, 0.0))


static func apoyo_congreso(estado: EstadoSimulacion, leyes: Dictionary) -> float:
	## Apoyo extra (o menos) del Congreso por tu estilo de liderazgo, gobernando con personaje propio; 0 en otro caso.
	var pj: Dictionary = estado.partido.get("personaje", {})
	if pj.is_empty() or estado.etapa != "gobierno" or not leyes.has("personaje"):
		return 0.0
	var est := String(estado.extra.get("personaje", {}).get("estilo", pj.get("estilo", "")))
	return float(leyes["personaje"]["estilos"].get(est, {}).get("congreso", 0.0))


func _semana_prensa() -> void:
	var _m: MotorTurno = _ref.get_ref()  # una sola resolución de la referencia débil por llamada (§EX)
	var c := _cfg()
	var sem := _m.eventos.semana_abs()
	if sem % int(c["prensa_cada_semanas"]) != 0:
		return
	var pr: Dictionary = c["estilos"][estilo()]["prensa"]
	_m.fx.sumar_ind("aprobacion", float(pr["aprobacion"]), String(c["texto_motivo_prensa"]))
	_eventos.append(_evento("pj_prensa_%d" % sem, String(pr["titular"]), String(c["estilos"][estilo()]["reaccion"]), true))


func _evento(id: String, titulo: String, desc: String, menor: bool) -> Dictionary:
	return {"id": id, "titulo": titulo, "descripcion": desc, "hora": String(_cfg()["hora_evento"]), "votacion": null, "efectos": [], "menor": menor}


func eventos_semana() -> Array[Dictionary]:
	## Eventos de la semana del personaje (esqueletos, relaciones, prensa) para la lista de MotorEventos; los entrega una vez.
	var r := _eventos.duplicate()
	_eventos.clear()
	return r


func _aplicar(efectos: Dictionary, motivo: String) -> void:
	var _m: MotorTurno = _ref.get_ref()  # una sola resolución de la referencia débil por llamada (§EX)
	for k in efectos:
		_m.fx.sumar_ind(String(k), float(efectos[k]), motivo)


# ---------------------------------------------------------------- V3-17: pasado y reputación
func _sorteo(clave: String, ids: Array, n: int) -> Array:
	var _m: MotorTurno = _ref.get_ref()  # una sola resolución de la referencia débil por llamada (§EX)
	var orden := ids.duplicate()
	orden.sort()
	_azar.seed = Huella.fnv32("%d:pj:%s" % [_m.estado.semilla, clave])
	for i in range(orden.size() - 1, 0, -1):
		var j := _azar.randi_range(0, i)
		var t: Variant = orden[i]
		orden[i] = orden[j]
		orden[j] = t
	return orden.slice(0, n)


func pasado() -> Array:
	## Esqueletos en el clóset: los de partido.personaje.pasado o, si no se eligieron, los sorteados con la semilla (0 a max_esqueletos).
	var _m: MotorTurno = _ref.get_ref()  # una sola resolución de la referencia débil por llamada (§EX)
	if not activo():
		return []
	var pj: Dictionary = _m.estado.partido["personaje"]
	if pj.has("pasado"):
		return pj["pasado"]
	var c: Dictionary = _cfg()["pasado"]
	_azar.seed = Huella.fnv32("%d:pj:n_pasado" % _m.estado.semilla)
	return _sorteo("pasado", c["esqueletos"].keys(), _azar.randi_range(0, int(c["max_esqueletos"])))


func revelados() -> Array:
	## Esqueletos que ya salieron a la luz.
	return (_ref.get_ref() as MotorTurno).estado.extra.get("personaje", {}).get("revelados", [])


func reputacion() -> float:
	## Reputación 0 (quemado) a 100 (limpio): parte de reputacion_ini, baja por cada esqueleto y más por cada uno revelado.
	var c: Dictionary = _cfg().get("pasado", {})
	if c.is_empty():
		return 0.0
	var ini := float((_ref.get_ref() as MotorTurno).estado.partido.get("personaje", {}).get("reputacion_ini", c["reputacion_ini"]))  # §R15c: la de la carrera
	return clampf(ini - float(c["reputacion_por_esqueleto"]) * pasado().size()
			- float(c["reputacion_por_revelado"]) * revelados().size(), 0.0, 100.0)


func _semana_pasado() -> void:
	var _m: MotorTurno = _ref.get_ref()  # una sola resolución de la referencia débil por llamada (§EX)
	var c: Dictionary = _cfg()["pasado"]
	var sem := _m.eventos.semana_abs()
	for id in pasado():
		if revelados().has(id):
			continue
		var e := esqueleto(String(id))
		_azar.seed = Huella.fnv32("%d:%d:pj:esq:%s" % [_m.estado.semilla, sem, id])
		if _azar.randf() >= float(e["prob_semana"]):
			continue
		var dano := float(c["dano_aprobacion"]) * (2.0 - reputacion() / 100.0)  # buena reputación amortigua
		var st := _st()
		if not st.has("revelados"):
			st["revelados"] = []
		(st["revelados"] as Array).append(String(id))
		var motivo := String(_cfg()["texto_motivo_pasado"])
		_m.fx.sumar_ind("aprobacion", -dano, motivo)
		_aplicar(e["efectos"], motivo)
		for f in c["rel_al_revelar"]:
			_mover(String(f), float(c["rel_al_revelar"][f]))
		_eventos.append(_evento("pj_esq_%s" % id, String(e["titulo"]), String(e["descripcion"]), false))


func esqueleto(id: String) -> Dictionary:
	## Ficha de un esqueleto: la de leyes.json o, si llegó desde el modo carrera (§R15c), la escrita en partido.personaje.pasado_def.
	var pj: Dictionary = (_ref.get_ref() as MotorTurno).estado.partido.get("personaje", {})
	return pj.get("pasado_def", {}).get(id, _cfg()["pasado"]["esqueletos"].get(id, {}))


func figura(id: String) -> Dictionary:
	## Ficha de una figura del entorno; si llegó desde el modo carrera (§R15c) lleva el nombre y el papel de tu contacto o tu rival.
	var f: Dictionary = (_cfg()["relaciones"]["figuras"].get(id, {}) as Dictionary).duplicate(true)
	var pj: Dictionary = (_ref.get_ref() as MotorTurno).estado.partido.get("personaje", {})
	var nuevo := String(pj.get("nombres", {}).get(id, ""))
	if nuevo != "" and not f.is_empty():
		var viejo := String(f["nombre"])
		f["nombre"] = nuevo
		for lado in ["aliado", "enemigo"]:
			for k in ["titulo", "descripcion"]:
				f[lado][k] = String(f[lado][k]).replace(viejo, nuevo)
	f["papel"] = String(pj.get("papeles", {}).get(id, f.get("papel", "")))
	return f


# ---------------------------------------------------------------- V3-18: relaciones con figuras ficticias
func figuras() -> Array:
	## Las figuras ficticias de tu personaje (ids): las de partido.personaje.relaciones o las sorteadas con la semilla.
	if not activo():
		return []
	var pj: Dictionary = (_ref.get_ref() as MotorTurno).estado.partido["personaje"]
	if pj.has("relaciones"):
		return (pj["relaciones"] as Dictionary).keys()
	var c: Dictionary = _cfg()["relaciones"]
	return _sorteo("relaciones", c["figuras"].keys(), int(c["cantidad"]))


func relacion(id: String) -> float:
	## Vínculo con una figura (−100..100): valor inicial más lo que movieron el estilo, los gestos y el pasado.
	var _m: MotorTurno = _ref.get_ref()  # una sola resolución de la referencia débil por llamada (§EX)
	var c: Dictionary = _cfg()["relaciones"]
	var ini := float(_m.estado.partido["personaje"].get("relaciones", {}).get(id, c["figuras"][id]["ini"]))
	var d := float(_m.estado.extra.get("personaje", {}).get("rel", {}).get(id, 0.0))
	return clampf(ini + d, float(c["rango_min"]), float(c["rango_max"]))


func _mover(id: String, delta: float) -> void:
	var _m: MotorTurno = _ref.get_ref()  # una sola resolución de la referencia débil por llamada (§EX)
	if not figuras().has(id) or delta == 0.0:
		return
	var st := _st()
	if not st.has("rel"):
		st["rel"] = {}
	var c: Dictionary = _cfg()["relaciones"]
	var antes := relacion(id)
	var nuevo := clampf(antes + delta, float(c["rango_min"]), float(c["rango_max"]))
	st["rel"][id] = float(st["rel"].get(id, 0.0)) + nuevo - antes  # acotado: el vínculo no se acumula fuera del rango
	var u := float(c["umbral"])
	for lado in [["aliado", nuevo >= u and antes < u], ["enemigo", nuevo <= -u and antes > -u]]:
		var clave := "%s:%s" % [id, lado[0]]
		if not bool(lado[1]) or int(st.get("gatillo", {}).get(clave, -1)) == _m.estado.ciclo:
			continue
		if not st.has("gatillo"):
			st["gatillo"] = {}
		st["gatillo"][clave] = _m.estado.ciclo
		var ev: Dictionary = figura(id)[lado[0]]
		_aplicar(ev["efectos"], String(_cfg()["texto_motivo_relacion"]))
		_eventos.append(_evento("pj_rel_%s" % clave.replace(":", "_"), String(ev["titulo"]), String(ev["descripcion"]), false))


func _semana_relaciones() -> void:
	var c: Dictionary = _cfg()["relaciones"]
	for id in figuras():
		_mover(String(id), float(c["figuras"][id]["por_estilo"].get(estilo(), 0.0)))


func verificar_gesto(id: String, tipo: String) -> Dictionary:
	## ¿Se puede hacer un gesto («acercar» cuesta capital, «enfrentar» da cohesión) con esa figura? Uno por semana, gobernando.
	var _m: MotorTurno = _ref.get_ref()  # una sola resolución de la referencia débil por llamada (§EX)
	if not activo() or _m.estado.etapa != "gobierno":
		return {"ok": false, "razon": "personaje_sin_gobierno"}
	if not figuras().has(id) or not tipo in ["acercar", "enfrentar"]:
		return {"ok": false, "razon": "personaje_figura"}
	if int(_m.estado.extra.get("personaje", {}).get("gesto", -1)) == _m.eventos.semana_abs():
		return {"ok": false, "razon": "personaje_gesto_usado"}
	if tipo == "acercar" and _m.estado.ind("capital") < float(_cfg()["relaciones"]["gesto_costo_capital"]):
		return {"ok": false, "razon": "personaje_gesto_sin_capital"}
	return {"ok": true}


func gesto(id: String, tipo: String) -> Dictionary:
	## Gesto con una figura (entrada «ext», accion «relacion»): mueve el vínculo y puede gatillar su evento. {ok} o {ok:false, razon}.
	var v := verificar_gesto(id, tipo)
	if not bool(v["ok"]):
		return v
	(_ref.get_ref() as MotorTurno).estado.registrar_entrada("ext", {"modulo": "personaje", "accion": "relacion", "a": id, "b": tipo})
	_aplicar_gesto(id, tipo)
	return {"ok": true}


func _aplicar_gesto(id: String, tipo: String) -> void:
	var _m: MotorTurno = _ref.get_ref()  # una sola resolución de la referencia débil por llamada (§EX)
	var c: Dictionary = _cfg()["relaciones"]
	var motivo := String(_cfg()["texto_motivo_relacion"])
	_st()["gesto"] = _m.eventos.semana_abs()
	if tipo == "acercar":
		_m.fx.sumar_ind("capital", -float(c["gesto_costo_capital"]), motivo)
	else:
		_m.fx.sumar_ind("cohesion", float(c["enfrentar_cohesion"]), motivo)
	_mover(id, float(c["gesto_" + tipo]))
	_m.estado.registrar_accion("personaje_relacion", {"figura": id, "gesto": tipo})
