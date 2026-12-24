class_name IndicesVista
extends RefCounted
## Lectura de los indicadores para el apartado «Indicadores» y el informe del legado (docs/INDICES_SOCIALES.md): secciones del panel con
## solo lo visible, definición de cada indicador (de la economía, de los índices sociales o de los cuatro de arriba), serie desde el inicio
## del mandato y resumen de un gobierno. Solo lee el estado: no cambia la partida.
## En un gobierno de época (MotorIndices.epoca) no se muestran los índices sociales y, de la economía, solo los que el escenario siembra con
## una cifra de su época (EscenarioEconomia: hoy la inflación): sin dato de la época, no se muestra.


static func _eco_defs(m: MotorTurno) -> Dictionary:
	var out := {}
	for ind in m.catalogo_leyes["economia"]["indicadores"]:
		if not out.has(String(ind["id"])):
			out[String(ind["id"])] = ind
	return out


static func definicion(m: MotorTurno, id: String) -> Dictionary:
	## {nombre, unidad, decimales, bueno_si_sube, tipo}: tipo "nucleo", "economia" o "social"; {} si el id no existe.
	var cfg: Dictionary = m.catalogo_leyes.get("indices_sociales", {})
	if cfg.is_empty():
		return {}
	var d: Dictionary = {}
	var tipo := ""
	if (cfg["nucleo"] as Dictionary).has(id):
		d = cfg["nucleo"][id]
		tipo = "nucleo"
	else:
		var eco := _eco_defs(m)
		if eco.has(id):
			d = eco[id]
			tipo = "economia"
		else:
			for ind in cfg["indices"]:
				if String(ind["id"]) == id:
					d = ind
					tipo = "social"
	if d.is_empty():
		return {}
	return {"nombre": String(d["nombre"]), "unidad": String(d.get("unidad", "")), "decimales": int(d.get("decimales", 1)), "bueno_si_sube": bool(d.get("bueno_si_sube", true)), "tipo": tipo}


static func sembrados(m: MotorTurno) -> Dictionary:
	## Indicadores de la economía con cifra de la época que trae el escenario ({id: true}). Los de `sin_empuje` (data/epocas/indice.json ›
	## escenario.economia, §C5-7) no cuentan: el escenario los siembra en la media del juego, sin cifra de la época.
	var esc: Variant = m.estado.partido.get("escenario")
	if not (esc is Dictionary) or not ((esc as Dictionary).get("economia") is Dictionary):
		return {}
	var ind: Variant = esc["economia"].get("indicadores")
	var sin: Array = Epoca.indice().get("escenario", {}).get("economia", {}).get("sin_empuje", [])
	var out := {}
	if ind is Dictionary:
		for k in ind:
			if not sin.has(String(k)):
				out[String(k)] = true
	return out


static func secciones(m: MotorTurno) -> Array:
	## Secciones del panel con sus ids visibles: [{id, nombre, texto, ids}], sin las que quedan vacías.
	var cfg: Dictionary = m.catalogo_leyes.get("indices_sociales", {})
	if cfg.is_empty():
		return []
	var mi := m.mod.indices
	var ep := mi.epoca()
	var sem := sembrados(m) if ep else {}
	var eco := _eco_defs(m)
	var out: Array = []
	for s in cfg["panel"]:
		var ids: Array = []
		for id in s["ids"]:
			var tipo := "nucleo" if (cfg["nucleo"] as Dictionary).has(id) else ("economia" if eco.has(id) else "social")
			if tipo == "nucleo" or (tipo == "economia" and (not ep or sem.has(id))) or (tipo == "social" and mi.activo()):
				ids.append(String(id))
		if not ids.is_empty():
			out.append({"id": String(s["id"]), "nombre": String(s["nombre"]), "texto": String(s.get("texto", "")), "ids": ids})
	return out


static func visibles(m: MotorTurno) -> Array:
	## Ids de todos los indicadores que el apartado muestra en esta partida, en el orden de sus secciones.
	var out: Array = []
	for s in secciones(m):
		out.append_array(s["ids"])
	return out


static func serie(m: MotorTurno, id: String) -> PackedVector2Array:
	## Puntos (semana del mandato, valor) desde el inicio del gobierno en curso hasta hoy. La economía usa su serie trimestral; los índices
	## y los cuatro de arriba, la de MotorIndices (cada semanas_serie semanas).
	var mi := m.mod.indices
	var out := PackedVector2Array()
	var f := mi.foto()
	var ini: Dictionary = m.estado.extra.get(MotorIndices.CLAVE, {}).get("inicio", {})
	if ini.is_empty():
		ini = f
	var v_ini: Dictionary = ini["v"]
	var tipo := String(definicion(m, id).get("tipo", ""))
	if v_ini.has(id):
		out.append(Vector2(0.0, float(v_ini[id])))
	if tipo == "economia":
		var s0 := int(ini["sem_eco"])
		for p in m.estado.economia.get("serie", []):
			if int(p["semana"]) > s0 and (p["valores"] as Dictionary).has(id):
				out.append(Vector2(float(int(p["semana"]) - s0), float(p["valores"][id])))
		out.append(Vector2(float(int(f["sem_eco"]) - s0), float(f["v"].get(id, 0.0))))
	else:
		var s0 := int(ini["sem"])
		for p in m.estado.extra.get(MotorIndices.CLAVE, {}).get("serie", []):
			if int(p["s"]) > s0 and (p["v"] as Dictionary).has(id):
				out.append(Vector2(float(int(p["s"]) - s0), float(p["v"][id])))
		out.append(Vector2(float(int(f["sem"]) - s0), float(f["v"].get(id, 0.0))))
	return out


static func _redondeo(x: float, dec: int) -> float:
	return snappedf(x, pow(10.0, -dec))


static func resumen(m: MotorTurno, mi: MotorIndices, n: int) -> Dictionary:
	## Ver MotorIndices.resumen_mandato.
	var st: Dictionary = m.estado.extra.get(MotorIndices.CLAVE, {})
	var ini: Dictionary = {}
	var fin: Dictionary = {}
	var cerrado := n >= 0
	if cerrado:
		var previos: Array = st.get("previos", [])
		if n >= previos.size():
			return {}
		ini = previos[n]["inicio"]
		fin = previos[n]["fin"]
	else:
		fin = mi.foto()
		ini = st.get("inicio", {})
		if ini.is_empty():
			ini = fin
	var filas: Array = []
	var vi: Dictionary = ini["v"]
	var vf: Dictionary = fin["v"]
	for s in secciones(m):
		for id in s["ids"]:
			if not vi.has(id) or not vf.has(id):
				continue
			var d := definicion(m, id)
			var dec := int(d["decimales"])
			var cambio := _redondeo(float(vf[id]), dec) - _redondeo(float(vi[id]), dec)
			var mejora := 0 if absf(cambio) < pow(10.0, -dec) * 0.5 else (1 if (cambio > 0.0) == bool(d["bueno_si_sube"]) else -1)
			filas.append({"id": id, "seccion": s["id"], "nombre": d["nombre"], "unidad": d["unidad"], "decimales": dec, "bueno_si_sube": d["bueno_si_sube"],
					"inicio": float(vi[id]), "fin": float(vf[id]), "cambio": cambio, "mejora": mejora})
	return {"inicio": vi, "fin": vf, "semanas": int(fin["sem"]) - int(ini["sem"]), "cerrado": cerrado, "filas": filas}
