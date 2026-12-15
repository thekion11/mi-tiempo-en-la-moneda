class_name DelegadosPresidenciales
extends RefCounted
## Delegados presidenciales regionales (dueño, 15-dic-2026: «faltarán personajes»; art. 115 bis CPR, Ley 20.990: los nombra y remueve
## libremente el Presidente). Cada región tiene uno, del elenco ampliado (grupo «delegados», ficticios: data/elenco_ampliado.json), con
## ficha viva en ProfundidadPersonajes; hay seis de reemplazo sin región. Tú los nombras y cambias desde la ficha de la región (cuesta
## capital y tiene espera por región). En cada pase de las voces regionales (VozRegional._pase) la calidad del delegado mueve la
## aprobación de su región y la velocidad de sus obras (se suma a la cooperación de la gobernación), un delegado polémico enfría la
## relación con un gobernador de la oposición y uno conciliador la mejora; si su región se enfría, empuja su agenda de refuerzo
## (AgendasElenco.empujar). Cifras en data/leyes.json › delegados. Estado: estado.extra["delegados"] = {d: {región: id}, c: {región:
## semana del último cambio}}; sin estado se usa el delegado inicial de cada región. El nombramiento es una entrada «ext» del módulo
## «deleg» (accion «nombrar», a = región, b = id). Sin RNG.

var _ref: WeakRef
var iniciales: Dictionary = {}  # región -> id del delegado al empezar el gobierno
var todos: PackedStringArray = PackedStringArray()  # ids de todos los delegados del elenco (en ejercicio y de reemplazo), en orden del archivo
const _NADA := {}


func _init(p_motor: MotorTurno) -> void:
	_ref = weakref(p_motor)


func cfg() -> Dictionary:
	## Sección leyes.json › delegados ({} si no existe: el módulo queda apagado).
	return (_ref.get_ref() as MotorTurno).catalogo_leyes.get("delegados", _NADA)


func cargar(personajes: Array) -> void:
	## Lee los delegados del elenco ampliado (grupo «delegados»).
	iniciales.clear()
	todos = PackedStringArray()
	for p in personajes:
		if String(p.get("grupo", "")) == "delegados":
			todos.append(String(p["id"]))
			if String(p.get("region", "")) != "":
				iniciales[String(p["region"])] = String(p["id"])


func activo() -> bool:
	## ¿Hay delegados en los datos y sección activa en leyes.json?
	return not iniciales.is_empty() and bool(cfg().get("activo", false))


func _st() -> Dictionary:
	return (_ref.get_ref() as MotorTurno).estado.extra.get("delegados", _NADA)


func delegado(region: String) -> String:
	## Id del delegado en ejercicio en la región ("" si no hay).
	return String(_st().get("d", _NADA).get(region, iniciales.get(region, "")))


func region_de(id: String) -> String:
	## Región donde ejerce hoy el delegado `id` ("" si no está en ejercicio).
	for r in iniciales:
		if delegado(String(r)) == id:
			return String(r)
	return ""


func candidatos(region: String) -> Array[String]:
	## Quienes puedes nombrar en la región: los delegados que no ejercen hoy en ninguna región (en el orden del elenco).
	var res: Array[String] = []
	if not iniciales.has(region):
		return res
	for id in todos:
		if region_de(id) == "":
			res.append(id)
	return res


func espera(region: String) -> int:
	## Semanas que faltan para poder cambiar otra vez al delegado de la región (0 = ya se puede).
	var _m: MotorTurno = _ref.get_ref()
	var c: Variant = _st().get("c", _NADA).get(region)
	return 0 if c == null else maxi(0, int(c) + int(cfg()["semanas_entre_cambios"]) - _m.eventos.semana_abs())


func verificar(region: String, id: String) -> Dictionary:
	## ¿Se puede nombrar a `id` en `region` ahora? {ok, razon}.
	var _m: MotorTurno = _ref.get_ref()
	if not activo() or _m.estado.etapa != "gobierno":
		return {"ok": false, "razon": "delegado_solo_gobierno"}
	if not iniciales.has(region) or not candidatos(region).has(id):
		return {"ok": false, "razon": "delegado_invalido"}
	if espera(region) > 0:
		return {"ok": false, "razon": "delegado_espera"}
	if _m.estado.ind("capital") < float(cfg()["costo_capital"]):
		return {"ok": false, "razon": "delegado_sin_capital"}
	return {"ok": true, "razon": ""}


func nombrar(region: String, id: String) -> Dictionary:
	## Nombras a `id` delegado presidencial de `region` (remueves al que estaba). Se guarda como entrada «ext».
	var v := verificar(region, id)
	if not bool(v["ok"]):
		return v
	(_ref.get_ref() as MotorTurno).estado.registrar_entrada("ext", {"modulo": "deleg", "accion": "nombrar", "a": region, "b": id})
	return _aplicar(region, id)


func reproducir(ent: Dictionary) -> void:
	## Replay de un nombramiento.
	if String(ent["accion"]) == "nombrar" and bool(verificar(String(ent["a"]), String(ent["b"]))["ok"]):
		_aplicar(String(ent["a"]), String(ent["b"]))


func _aplicar(region: String, id: String) -> Dictionary:
	var _m: MotorTurno = _ref.get_ref()
	var e := _m.estado
	if not e.extra.has("delegados"):
		e.extra["delegados"] = {"d": {}, "c": {}}
	var s: Dictionary = e.extra["delegados"]
	var sale := delegado(region)
	s["d"][region] = id
	s["c"][region] = _m.eventos.semana_abs()
	_m.fx.causa_en_curso = "el cambio de delegación presidencial"
	_m.fx.sumar_ind("capital", -float(cfg()["costo_capital"]), "el cambio de delegación presidencial")
	_m.fx.causa_en_curso = ""
	var prof := _m.mod.profundidad
	if prof.activo():
		if sale != "":
			prof.hecho(sale, "abandono", region)
		prof.hecho(id, "respaldo", region)
	e.registrar_accion("delegado", {"region": region, "entra": id, "sale": sale}, true)
	return {"ok": true, "razon": "", "sale": sale, "entra": id}


func calidad(id: String) -> float:
	## Calidad del delegado (−1 a 1): competencia y lealtad vivas respecto de `centro` (50), con los pesos de leyes.json › delegados.
	var _m: MotorTurno = _ref.get_ref()
	var st := _m.mod.profundidad.estado_de(id) if _m.mod.profundidad.activo() else FichasPersonajes.base(_m, id)
	if st.is_empty():
		return 0.0
	var c := cfg()
	var k := float(c["centro"])
	return clampf((float(st["competencia"]) - k) / k * float(c["peso_competencia"]) + (float(st["lealtad"]) - k) / k * float(c["peso_lealtad"]), -1.0, 1.0)


func pase(s_voz: Dictionary) -> void:
	## Lo llama VozRegional al final de su pase (gobierno): aprobación regional, cooperación con las obras, fricción o puente con el
	## gobernador de la oposición y el pedido de refuerzo si la región se enfría.
	## Rendimiento (dueño, 15-dic-2026: «baja a 1.7 ms y con eso estamos»): las cifras de leyes.json, el delegado de cada región, el
	## gobernador y la calidad (= calidad(id)) se leen en línea, y la ficha viva del delegado se busca una vez por región (la calidad y el
	## rasgo salen de la misma; nada la cambia entre ambas lecturas). Mismas operaciones en el mismo orden: mismo resultado.
	var _m: MotorTurno = _ref.get_ref()
	if not activo():
		return
	var c := cfg()
	var voz := _m.mod.voz
	var n := voz.ids.size()
	var deltas := PackedFloat64Array()
	deltas.resize(n)
	var hay := false
	var coop: Dictionary = s_voz["coop"]
	var aprob := _m.regiones.aprobaciones(_m.estado)
	var fr: Array = c["rasgos_friccion"]
	var pu: Array = c["rasgos_puente"]
	var prof := _m.mod.profundidad
	var vivo := prof.activo()
	var dd: Dictionary = _st().get("d", _NADA)
	var k := float(c["centro"])
	var p_comp := float(c["peso_competencia"])
	var p_leal := float(c["peso_lealtad"])
	var ak := float(c["aprobacion_k"])
	var a_min := float(c["aprobacion_min"])
	var ck := float(c["coop_k"])
	var gis: Variant = voz.st().get("gi")
	var e := _m.estado
	var base := String(e.partido.get("partido_base", ""))
	for i in range(n):
		var rid := voz.ids[i]
		var id := String(dd.get(rid, iniciales.get(rid, "")))  # = delegado(rid)
		if id == "":
			continue
		var st := prof.estado_de(id) if vivo else FichasPersonajes.base(_m, id)
		var q := 0.0 if st.is_empty() else clampf((float(st["competencia"]) - k) / k * p_comp + (float(st["lealtad"]) - k) / k * p_leal, -1.0, 1.0)
		var da := ak * q
		if absf(da) >= a_min:
			deltas[i] = da
			hay = true
		coop[rid] = float(coop.get(rid, 0.0)) + ck * q
		var gs: Array = voz.gob[i]  # = voz.gobernador(i)
		var g: Dictionary = gs[clampi(int(gis[i]) if gis != null else 0, 0, gs.size() - 1)]
		var pg := String(g.get("partido", ""))
		if not (pg != "" and (e.coalicion.has(pg) or pg == base)):  # = not voz.aliado(pg)
			var rasgo := String(st.get("rasgo", "")) if vivo else ""
			var dr := float(c["friccion"]) if fr.has(rasgo) else (float(c["puente"]) if pu.has(rasgo) else 0.0)
			if dr != 0.0:
				s_voz["g"][i] = clampf(float(s_voz["g"][i]) + dr, 0.0, 100.0)
		if aprob[i] < float(c["refuerzo_aprobacion"]):
			_m.mod.agendas.empujar(id, "refuerzo_regional", int(c["refuerzo_puntos"]))
	if hay:
		_m.regiones.aplicar_por_region(_m.estado, deltas)


func vista(region: String) -> Dictionary:
	## Solo salida, para la ficha de la región: {delegado: {id, nombre, rol, retrato, perfil_cargo, animo, relacion, lealtad, competencia,
	## rasgo, calidad}, candidatos: [igual, sin ánimo], espera, costo, puede}; {} si la región no tiene delegado o el módulo está apagado.
	var _m: MotorTurno = _ref.get_ref()
	var id := delegado(region)
	if id == "" or not activo():
		return {}
	var cands: Array = []
	for c in candidatos(region):
		cands.append(_ficha(c))
	return {"delegado": _ficha(id), "candidatos": cands, "espera": espera(region), "costo": float(cfg()["costo_capital"]),
		"puede": _m.estado.etapa == "gobierno"}


func _ficha(id: String) -> Dictionary:
	var _m: MotorTurno = _ref.get_ref()
	var p := _m.mod.agendas.personaje(id)
	var prof := _m.mod.profundidad
	var f := prof.ficha(id) if prof.activo() else FichasPersonajes.base(_m, id)
	return {"id": id, "nombre": String(p.get("nombre", id)), "rol": String(p.get("rol", "")), "retrato": p.get("retrato", {}),
		"perfil_cargo": String(p.get("perfil_cargo", "")), "animo": String(f.get("animo", "neutral")), "relacion": float(f.get("relacion", 0.0)),
		"lealtad": float(f.get("lealtad", 0.0)), "competencia": float(f.get("competencia", 0.0)), "rasgo": String(f.get("rasgo", "")), "calidad": calidad(id)}
