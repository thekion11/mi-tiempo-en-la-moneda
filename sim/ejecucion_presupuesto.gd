class_name EjecucionPresupuesto
extends RefCounted
## Consecuencias del reparto de la Ley de Presupuestos (idea 2 del dueño, 15-dic-2026: «el presupuesto anual repartido entre ministerios, con
## efecto en el ánimo de los ministros y las regiones»). Al votarse la ley (DebatePresupuestos._votar):
## 1. Ministros: cada partida a debate › consecuencias › umbral_puntos o más de su base deja un hecho en los ministros de sus ministerios
##    (presupuesto_alza o presupuesto_recorte de personajes_profundidad › hechos, una vez por cada «paso»); Hacienda anota marco_excedido si el
##    reparto quedó sobre el marco fiscal.
## 2. Regiones: cada gobernador (y, a la mitad, sus alcaldes) cambia su relación con el gobierno según cuánto pesan en su región las partidas que
##    subiste o bajaste (partidas › regiones: «todas» y los perfiles productivos de data/regiones_voz.json); si el cambio es grande, lo declara.
## 3. Año de ejecución: desde el 1 de enero en que rige la ley y por deriva_semanas, cada deriva_cada_semanas semanas cada punto sobre o bajo la
##    base mueve los indicadores económicos de su sector (partidas › deriva_por_punto: listas de espera, SIMCE, homicidios, pobreza…).
## Estado: estado.extra["lpe"] = {anio, desde, hasta, eco: {indicador: delta por pase}} (se reemplaza con cada ley). Sin azar.

var _ref: WeakRef


func _init(p_motor: MotorTurno) -> void:
	_ref = weakref(p_motor)


func _cfg() -> Dictionary:
	return (_ref.get_ref() as MotorTurno).catalogo_leyes["ley_presupuestos"]["debate"]


func vigente() -> Dictionary:
	## Ejecución del presupuesto en curso o por empezar: {anio, desde, hasta, eco} o {} si no hay.
	return (_ref.get_ref() as MotorTurno).estado.extra.get("lpe", {})


func aplicar_ley(anio: int, r: Dictionary) -> Dictionary:
	## Aplica las consecuencias del reparto final `r` (con los recortes del Congreso ya descontados) y deja programada la ejecución del año.
	## Devuelve {ministros: {id: puntos}, gobernadores: {id: delta}, hacienda: puntos sobre el marco} y lo anota en el registro.
	var _m: MotorTurno = _ref.get_ref()
	var c := _cfg()
	var cs: Dictionary = c.get("consecuencias", {})
	var res := {"ministros": {}, "gobernadores": {}, "hacienda": 0}
	if cs.is_empty():
		return res
	var paso := float(c["paso"])
	var prof := _m.mod.profundidad
	var deltas := {}
	var eco := {}
	for id in c["orden"]:
		var p: Dictionary = c["partidas"][id]
		var dl := int(r["reparto"][id]) - int(p["base"])
		deltas[id] = dl
		for ind in p.get("deriva_por_punto", {}):
			eco[ind] = float(eco.get(ind, 0.0)) + float(p["deriva_por_punto"][ind]) * float(dl)
		if absi(dl) < int(cs["umbral_puntos"]):
			continue
		for mi in p["ministerios_peso"]:
			var mid := _m.gabinete.de_ministerio(String(mi))
			if mid == "" or res["ministros"].has(mid):
				continue
			res["ministros"][mid] = dl
			prof.hecho(mid, "presupuesto_alza" if dl > 0 else "presupuesto_recorte", String(p["nombre"]), true, absf(float(dl)) / paso)
	_m.mod.vitrina.presupuesto(c["partidas"], deltas)  # entrada 4: la partida que financia Deporte, Ciencia o Culturas mueve su nivel
	var exceso := int(r.get("exceso", 0))
	if exceso > 0:
		var hac := _m.gabinete.de_ministerio("min_hacienda")
		if hac != "":
			prof.hecho(hac, "marco_excedido", "el marco fiscal", true, float(exceso) / paso)
		res["hacienda"] = exceso
	_regiones(c, cs, deltas, res)
	var desde := _m.eventos.semana_abs() + _m.mod.ley_presupuestos.semanas_hasta_vigencia(anio)
	_m.estado.extra["lpe"] = {"anio": anio, "desde": desde, "hasta": desde + int(cs["deriva_semanas"]), "eco": eco}
	_m.estado.registrar_accion("presupuesto_consecuencias", {"anio": anio, "ministros": res["ministros"], "gobernadores": res["gobernadores"], "hacienda": exceso,
		"recortes": r.get("recortes", {})}, true)
	return res


func _regiones(c: Dictionary, cs: Dictionary, deltas: Dictionary, res: Dictionary) -> void:
	## Relación de gobernadores y alcaldes según el peso de cada partida en su región; declaración si el cambio es grande.
	var _m: MotorTurno = _ref.get_ref()
	var voz := _m.mod.voz
	var s := voz.st()
	if s.is_empty() or voz.ids.is_empty():
		return
	var k := float(cs["gobernador_por_punto"])
	var tope := float(cs["relacion_max_por_ley"])
	var n := voz.ids.size()
	var ahora := _m.eventos.semana_abs()
	for i in range(n):
		var perfil: Array = voz.datos["regiones"].get(voz.ids[i], {}).get("perfil", [])
		var d := 0.0
		for id in deltas:
			var w: Dictionary = c["partidas"][id].get("regiones", {})
			var peso := float(w.get("todas", 0.0))
			for tag in perfil:
				peso += float(w.get(tag, 0.0))
			d += float(deltas[id]) * peso * k
		d = clampf(d, -tope, tope)
		if is_zero_approx(d):
			continue
		s["g"][i] = clampf(float(s["g"][i]) + d, 0.0, 100.0)
		for j in range(2):
			s["a"][2 * i + j] = clampf(float(s["a"][2 * i + j]) + d * float(cs["alcalde_mult"]), 0.0, 100.0)
		var gid := String(voz.gobernador(i)["id"])
		res["gobernadores"][gid] = d
		if absf(d) >= float(cs["declaracion_min"]):
			s["rd"][i] = s["g"][i]
			voz.eventos.anotar(s, i, gid, "apoyo" if d > 0.0 else "critica", ahora)


func amanecer() -> void:
	## Paso semanal (gobierno): durante el año de vigencia, cada deriva_cada_semanas semanas, empuja los indicadores de cada sector.
	var _m: MotorTurno = _ref.get_ref()
	var v: Variant = _m.estado.extra.get("lpe")
	if v == null:
		return
	var sem := _m.eventos.semana_abs()
	if sem < int(v["desde"]) or sem >= int(v["hasta"]) or (sem - int(v["desde"])) % int(_cfg()["consecuencias"]["deriva_cada_semanas"]) != 0:
		return
	_m.economia.ajustar(v["eco"])
