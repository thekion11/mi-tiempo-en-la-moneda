class_name BitacoraLegado
extends RefCounted
## Informe del legado (dueño, 24-dic-2026: «a detalle tu legado, la vision y herencia cultural, social, economica»): lo que el informe
## de fin de gobierno necesita y la partida no guardaba. Cada `legado_informe.cada_semanas` semanas de gobierno anota una foto de los
## indicadores del estado (aprobación, capital, cohesión, caja, viviendas) en estado.extra["bitacora_legado"]; los económicos, sociales y
## de educación ya tienen su serie en estado.economia.serie (MotorEconomia). Al cerrar el gobierno ActaLegado.armar llama a `informe`,
## que junta para cada indicador su valor al asumir y al entregar, su serie y qué decisiones lo movieron, más la visión del gobierno y lo
## que aprobó por área (económica, social, cultural e institucional, legado_informe.areas). Solo lee el estado: los efectos que
## atribuye son los declarados por las cartas jugadas (sus `efectos` y, para la economía, economia › cartas por categoría) y los de los
## eventos del periodo (economia › eventos); no son una simulación aparte.
##
## Índices nuevos (hilo del editor, sociales y culturales): si se agregan a leyes.json › economia › indicadores con su `grupo`, entran
## solos a la serie, al informe y a sus motores. Los que vivan en estado.extra["indices_sociales"] ({id: valor}) entran a la foto y se
## muestran si leyes.json › indices_sociales › indicadores trae su definición con la misma forma ({id, nombre, unidad, grupo,
## bueno_si_sube}); su área sale de legado_informe.area_por_grupo.
##
## estado.extra["bitacora_legado"] = {ciclo, desde (semana absoluta al asumir), eco0 (semana de la economía al asumir), e0 (valores económicos al
## asumir), p: [{s (semana de gobierno), v: {id: x}}]}.


static func _cfg(m: MotorTurno) -> Dictionary:
	return m.catalogo_leyes["legado_informe"]


static func foto(m: MotorTurno) -> Dictionary:
	## Valores de hoy de los indicadores del estado que el informe sigue (y de los índices sociales que estén en el estado).
	var v := {}
	for d in _cfg(m)["estado"]:
		var id := String(d["id"])
		v[id] = m.estado.ind(id)
	var soc: Dictionary = m.estado.extra.get("indices_sociales", {})
	for k in soc.keys():
		v[k] = float(soc[k])
	return v


static func amanecer(m: MotorTurno) -> void:
	## Cada semana de gobierno: al asumir abre la bitácora del periodo; cada `cada_semanas` anota una foto.
	var e := m.estado
	if e.etapa != "gobierno":
		return
	var b: Dictionary = e.extra.get("bitacora_legado", {})
	if int(b.get("ciclo", -1)) != e.ciclo:
		b = {"ciclo": e.ciclo, "desde": m.eventos.semana_abs(), "eco0": int(e.economia.get("semana", 0)), "e0": m.economia.valores().duplicate(), "p": []}
		e.extra["bitacora_legado"] = b
	var p: Array = b["p"]
	if p.is_empty() or e.turno_actual - int(p.back()["s"]) >= int(_cfg(m)["cada_semanas"]):
		p.append({"s": e.turno_actual, "v": foto(m)})


static func _defs(m: MotorTurno) -> Array:
	## Definición de cada indicador del informe: {id, nombre, unidad, bueno_si_sube, area, origen ("estado" | "economia" | "social")}.
	var res: Array = []
	for d in _cfg(m)["estado"]:
		res.append({"id": String(d["id"]), "nombre": String(d["nombre"]), "unidad": String(d["unidad"]), "bueno_si_sube": d.get("bueno_si_sube"),
				"area": String(d["area"]), "origen": "estado"})
	var grupos: Dictionary = _cfg(m)["area_por_grupo"]
	for d in m.catalogo_leyes["economia"]["indicadores"]:
		res.append({"id": String(d["id"]), "nombre": String(d["nombre"]), "unidad": String(d["unidad"]), "bueno_si_sube": d.get("bueno_si_sube"),
				"area": String(grupos.get(String(d["grupo"]), "economica")), "origen": "economia"})
	var areas: Dictionary = _cfg(m).get("area_social", {})  # índices sociales (docs/INDICES_SOCIALES.md): su valor en vivo entra a la foto
	for d in m.catalogo_leyes.get("indices_sociales", {}).get("indices", []):
		res.append({"id": String(d["id"]), "nombre": String(d["nombre"]), "unidad": String(d["unidad"]), "bueno_si_sube": d.get("bueno_si_sube"),
				"area": String(areas.get(String(d["id"]), "social")), "origen": "social"})
	return res


static func _series(m: MotorTurno, b: Dictionary) -> Dictionary:
	## {id: [valores en orden]} del periodo: fotos del estado más la serie económica desde que asumiste, y el valor de hoy al final.
	var res := {}
	for f in b.get("p", []):
		for k in (f["v"] as Dictionary).keys():
			(res.get_or_add(k, []) as Array).append(float(f["v"][k]))
	var hoy := foto(m)
	for k in hoy.keys():
		(res.get_or_add(k, []) as Array).append(float(hoy[k]))
	if m.estado.economia.has("serie"):
		var e0: Dictionary = b.get("e0", {})
		for k in e0.keys():
			res[k] = [float(e0[k])]  # el valor al asumir
		var eco0 := int(b.get("eco0", 0))
		for pt in m.estado.economia["serie"]:
			if int(pt["semana"]) <= eco0:
				continue
			for k in (pt["valores"] as Dictionary).keys():
				(res.get_or_add(k, []) as Array).append(float(pt["valores"][k]))
		var vals := m.economia.valores()
		for k in vals.keys():
			(res.get_or_add(k, []) as Array).append(float(vals[k]))
	return res


static func _motores(m: MotorTurno, b: Dictionary) -> Dictionary:
	## {indicador: {origen: delta}} sumando los efectos declarados de las cartas jugadas en el periodo y de los eventos del periodo; en
	## res["#veces"] = {origen: veces que se jugó o pasó}.
	var res := {}
	var veces: Dictionary = {}
	var por_cat: Dictionary = m.catalogo_leyes["economia"]["cartas"]
	var reg := m.estado.registro_acciones
	for i in range(Desenlaces.desde_periodo(reg), reg.size()):
		var a: Dictionary = reg[i]
		if String(a["tipo"]) != "carta" or String(a["etapa"]) != "gobierno" or not m._cartas_por_id.has(String(a["detalle"]["id"])):
			continue
		var c: Dictionary = m._cartas_por_id[String(a["detalle"]["id"])]
		var k := "carta:" + String(c["id"])
		veces[k] = int(veces.get(k, 0)) + 1
		for ef in c.get("efectos", []):
			if ef is Dictionary and ef.has("ind") and (ef["delta"] is float or ef["delta"] is int):
				var d: Dictionary = res.get_or_add(String(ef["ind"]), {})
				d[k] = float(d.get(k, 0.0)) + float(ef["delta"])
		var cat: Dictionary = por_cat.get(String(c.get("categoria", "")), {})
		for ind in cat.keys():
			var d2: Dictionary = res.get_or_add(String(ind), {})
			d2[k] = float(d2.get(k, 0.0)) + float(cat[ind])
		var rq: Variant = c.get("requisitos", null)  # índices sociales: lo que deja su categoría (una ley pesa más), como en MotorEconomia
		var es_ley: bool = rq is Dictionary and (rq as Dictionary).get("ley", null) != null
		for ef in m.mod.indices.efectos_carta(String(c.get("categoria", "")), es_ley, String(c.get("area", "")), float(c.get("area_peso", 1.0))):
			var d4: Dictionary = res.get_or_add(String(ef["ind"]), {})
			d4[k] = float(d4.get(k, 0.0)) + float(ef["delta"])
	var por_evt: Dictionary = m.catalogo_leyes["economia"]["eventos"]
	var desde := int(b.get("desde", 0))
	for id in por_evt.keys():
		if m.estado.eventos_ocurridos.has(id) and int(m.estado.eventos_ocurridos[id]) >= desde:
			for ind in (por_evt[id] as Dictionary).keys():
				var d3: Dictionary = res.get_or_add(String(ind), {})
				d3["evento:" + String(id)] = float(por_evt[id][ind])
				veces["evento:" + String(id)] = 1
	var isoc: Dictionary = m.catalogo_leyes.get("indices_sociales", {})
	if m.mod.indices.activo() and not isoc.is_empty():  # eventos que empujan los índices sociales: por familia (desastres) o por id
		var fam: Dictionary = isoc["familias_evento"]
		var por_id: Dictionary = isoc["eventos"]
		for ev in m.catalogo_eventos:
			var id := String(ev["id"])
			if not m.estado.eventos_ocurridos.has(id) or int(m.estado.eventos_ocurridos[id]) < desde:
				continue
			for fuente: Dictionary in [fam.get(String(ev.get("familia", "")), {}), por_id.get(id, {})]:
				for ind in fuente.keys():
					var d5: Dictionary = res.get_or_add(String(ind), {})
					d5["evento:" + id] = float(d5.get("evento:" + id, 0.0)) + float(fuente[ind])
					veces["evento:" + id] = 1
	res["#veces"] = veces
	return res


static func _top(d: Dictionary, veces: Dictionary, n: int, signo: float) -> Array:
	## Los `n` orígenes de mayor |delta| con ese signo (+1 los que suben, -1 los que bajan): [{origen, delta, veces}] (empate por nombre,
	## para que sea estable). delta es la suma de los efectos declarados, no lo que de verdad movió (eso depende del resto de la semana):
	## sirve para ordenar y para el signo. Se dan los dos lados para que una caída no se explique solo con lo que subió.
	var filas: Array = []
	for k in d.keys():
		if float(d[k]) * signo > 0.0:
			filas.append({"origen": String(k), "delta": float(d[k]), "veces": int(veces.get(k, 1))})
	filas.sort_custom(func(x, y): return absf(x["delta"]) > absf(y["delta"]) or (absf(x["delta"]) == absf(y["delta"]) and x["origen"] < y["origen"]))
	return filas.slice(0, n)


static func informe(m: MotorTurno) -> Dictionary:
	## {indices: [{id, nombre, unidad, area, bueno_si_sube, inicio, fin, serie, suben y bajan: [{origen, delta, veces}]}], areas: {area: [ids de carta]},
	##  vision: {partido, promesas, cumplidas, leyes, reformas}}. Solo lo que la partida tiene: un indicador sin serie no aparece.
	var b: Dictionary = m.estado.extra.get("bitacora_legado", {})
	if int(b.get("ciclo", -1)) != m.estado.ciclo:
		b = {}
	var cfg := _cfg(m)
	var series := _series(m, b)
	var mot := _motores(m, b)
	var filas: Array = []
	var ini_soc: Dictionary = (m.estado.extra.get(MotorIndices.CLAVE, {}) as Dictionary).get("inicio", {})  # la foto de MotorIndices al asumir
	var v_ini: Dictionary = ini_soc.get("v", {}) if int(ini_soc.get("ciclo", -1)) == m.estado.ciclo else {}
	for d in _defs(m):
		var s: Array = series.get(d["id"], [])
		if s.is_empty():
			continue
		if d["origen"] == "social" and v_ini.has(d["id"]):  # el mismo punto de partida que el apartado «Indicadores»
			s = [float(v_ini[d["id"]])] + s
		var f: Dictionary = d.duplicate()
		f["inicio"] = float(s[0])
		f["fin"] = float(s.back())
		f["serie"] = s
		f["suben"] = _top(mot.get(d["id"], {}), mot["#veces"], int(cfg["max_motores"]), 1.0)
		f["bajan"] = _top(mot.get(d["id"], {}), mot["#veces"], int(cfg["max_motores"]), -1.0)
		filas.append(f)
	var leyes := Desenlaces.leyes_del_periodo(m)
	var areas := {}
	var cat_area: Dictionary = cfg["area_por_categoria"]
	for id in leyes:
		var a := String(cat_area.get(String(m._cartas_por_id[id].get("categoria", "")), "institucional"))
		(areas.get_or_add(a, []) as Array).append(id)
	var cumplidas := 0
	for p in m.estado.promesas_campana:
		cumplidas += 1 if bool(p.get("cumplida", false)) else 0
	return {"indices": filas, "areas": areas, "vision": {"partido": String(m.estado.partido.get("nombre", "")),
			"promesas": m.estado.promesas_campana.size(), "cumplidas": cumplidas, "leyes": leyes.size(),
			"reformas": (m.estado.extra.get("inst", {}) as Dictionary).get("vigentes", {}).size()}}
