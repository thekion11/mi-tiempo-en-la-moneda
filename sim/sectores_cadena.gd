class_name SectoresCadena
extends RefCounted
## Sectores de la sociedad para la cadena nacional y los debates (dueño, 14-dic-2026: «discursos donde eliges el tono y eso mueve
## aprobación y tu relación con cada sector»). Un sector es un grupo del elenco ampliado (sindicatos, gremios, oposición, prensa, tu
## partido, iglesias y sociedad civil, alcaldes, estudiantes, academia) y su relación contigo es el promedio de la relación de sus
## personajes (ProfundidadPersonajes, estado.extra["personajes"]): no hay estado propio. Un cambio de un sector se reparte entre sus
## personajes como hechos «a favor» o «en contra» (leyes.json › cadena_debates › sectores), con los multiplicadores de su rasgo, y queda en
## su memoria con la referencia del discurso. Solo lectura y escritura sobre el estado: sin azar.


static func cfg(m: MotorTurno) -> Dictionary:
	## leyes.json › cadena_debates › sectores ({} si no hay sección).
	return Dictionary(m.catalogo_leyes.get("cadena_debates", {})).get("sectores", {})


static func lista(m: MotorTurno) -> Array:
	## Ids de los sectores en el orden de los datos.
	return cfg(m).get("lista", [])


static func nombre(m: MotorTurno, sector: String) -> String:
	## Nombre legible de un sector («Sindicatos», «Tu partido»…).
	return String(cfg(m).get("nombres", {}).get(sector, sector))


static func miembros(sector: String) -> Array[String]:
	## Ids de los personajes del elenco ampliado de ese grupo, en el orden del archivo.
	var res: Array[String] = []
	for p in FichasPersonajes.ampliado():
		if String(p.get("grupo", "")) == sector:
			res.append(String(p["id"]))
	return res


static func relacion(m: MotorTurno, sector: String) -> float:
	## Relación del sector contigo (0 a 100): promedio de la de sus personajes (relacion_neutra si el sector no tiene personajes).
	var ids := miembros(sector)
	if ids.is_empty():
		return float(cfg(m).get("relacion_neutra", 0.0))
	var s := 0.0
	for id in ids:
		s += m.mod.profundidad.relacion(id)
	return s / float(ids.size())


static func relaciones(m: MotorTurno) -> Dictionary:
	## {sector: relación} de todos los sectores de la lista.
	var res := {}
	for s in lista(m):
		res[String(s)] = relacion(m, String(s))
	return res


static func sumar(acc: Dictionary, sectores: Dictionary, escala: float = 1.0) -> void:
	## Suma a `acc` los cambios por sector de un tono, un tema o un resultado.
	for k in sectores:
		acc[k] = float(acc.get(k, 0.0)) + float(sectores[k]) * escala


static func aplicar(m: MotorTurno, acc: Dictionary, ref: String) -> Array[Dictionary]:
	## Reparte los cambios por sector entre sus personajes (hechos de ProfundidadPersonajes) y devuelve, de mayor a menor cambio,
	## [{sector, nombre, delta, antes, despues}] de los sectores que cambiaron. Solo en gobierno (antes el elenco aún no te trata).
	var res: Array[Dictionary] = []
	var c := cfg(m)
	if c.is_empty() or m.estado.etapa != "gobierno" or not m.mod.profundidad.activo():
		return res
	var unidad := float(c["relacion_por_hecho"])
	for s in lista(m):
		var d := float(acc.get(s, 0.0))
		if absf(d) < float(c["minimo"]):
			continue
		var antes := relacion(m, String(s))
		var tipo := String(c["hecho_a_favor"] if d > 0.0 else c["hecho_en_contra"])
		for id in miembros(String(s)):
			m.mod.profundidad.hechos(id, [[tipo, absf(d) / unidad, ref]])
		res.append({"sector": String(s), "nombre": nombre(m, String(s)), "delta": d, "antes": antes, "despues": relacion(m, String(s))})
	res.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return absf(float(a["delta"])) > absf(float(b["delta"])) or (absf(float(a["delta"])) == absf(float(b["delta"])) and String(a["sector"]) < String(b["sector"])))
	return res


static var _grupos: Dictionary = {}  # sector -> ids de sus personajes (el elenco no cambia en la sesión)


static func mover(m: MotorTurno, sectores: Dictionary, ref: String) -> void:
	## Como `aplicar`, sin calcular la relación de antes y después: para lo que pasa casi todas las semanas (cartas ciudadanas, §VC). Las señales
	## del país se leen una sola vez para todos.
	var c := cfg(m)
	if c.is_empty() or m.estado.etapa != "gobierno" or not m.mod.profundidad.activo():
		return
	var pr := m.mod.profundidad
	pr._senales(m)
	for s in sectores:
		var d := float(sectores[s])
		if not _grupos.has(s):
			_grupos[s] = miembros(String(s))
		var hecho := [[String(c["hecho_a_favor"] if d > 0.0 else c["hecho_en_contra"]), absf(d) / float(c["relacion_por_hecho"]), ref]]
		for id in _grupos[s]:
			var st := pr.estado_de(id, true)
			if not st.is_empty() and pr.aplicar(st, hecho, true):
				st["animo"] = pr.animo_de(st, id)


static func reacciones(m: MotorTurno, cambios: Array[Dictionary], sal: String) -> Array[Dictionary]:
	## Hasta reacciones_max personajes que reaccionan en voz alta (el de cada sector que más cambió, alternando a favor y en contra):
	## [{id, nombre, cargo, grupo, texto, emocion}]. La línea sale de su banco «apoyo» o «critica», elegida con la semilla y `sal`.
	var res: Array[Dictionary] = []
	var c := cfg(m)
	var n := int(c.get("reacciones_max", 0))
	var favor: Array = cambios.filter(func(x: Dictionary) -> bool: return float(x["delta"]) > 0.0)
	var contra: Array = cambios.filter(func(x: Dictionary) -> bool: return float(x["delta"]) < 0.0)
	var orden: Array = []
	for i in range(maxi(favor.size(), contra.size())):
		if i < favor.size():
			orden.append(favor[i])
		if i < contra.size():
			orden.append(contra[i])
	for x in orden:
		if res.size() >= n:
			break
		var ids := miembros(String(x["sector"]))
		if ids.is_empty():
			continue
		var pid := ids[Huella.fnv32("%d:reaccion:%s:%s" % [m.estado.semilla, sal, x["sector"]]) % ids.size()]
		var p := m.mod.agendas.personaje(pid)
		var bien := float(x["delta"]) > 0.0
		var texto := m.mod.agendas.linea(pid, "apoyo" if bien else "critica", sal)
		if p.is_empty() or texto == "":
			continue
		res.append({"id": pid, "nombre": String(p["nombre"]), "cargo": String(p["rol"]), "grupo": String(p["grupo"]), "texto": texto,
			"emocion": "contento" if bien else "molesto"})
	return res
