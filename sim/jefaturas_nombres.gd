class_name JefaturasNombres
extends RefCounted
## Nombres ficticios de quienes nombras por perfil en Jefaturas (repaso 29-dic-2026 del punto 9): leyes.json › instituciones › quina ›
## nombres_perfil, [{nombre, fem}]. El nombre se elige al aprobarse el nombramiento y queda en estado.extra["jefes"][cargo] (nombre, fem):
## parte del índice fnv32(semilla:cargo:semana) y avanza mientras el nombre ya ocupe otro cargo (por perfil o por la quina) o sea el de
## quien deja ese mismo cargo, así una misma persona no encabeza dos instituciones. Con fem, el cargo va en femenino (cargo_f). Sin azar.


static func lista(m: MotorTurno) -> Array:
	## La lista de nombres ([] si los datos no la traen).
	return m.catalogo_leyes["instituciones"]["quina"].get("nombres_perfil", [])


static func ocupados(m: MotorTurno) -> Dictionary:
	## Nombres que hoy tienen un cargo: los guardados por Jefaturas (también quien está en el cargo que se va a llenar) y los de la quina.
	var r := {}
	var js: Dictionary = m.estado.extra.get("jefes", {})
	for k in js:
		if js[k] is Dictionary and (js[k] as Dictionary).has("nombre"):
			r[String(js[k]["nombre"])] = true
	if m.mod != null and m.mod.nom != null:
		for j in (m.mod.nom.leer().get("jefes", {}) as Dictionary).values():
			r[String(j.get("nombre", ""))] = true
	return r


static func elegir(m: MotorTurno, cid: String, sem: int) -> Dictionary:
	## {nombre, fem} para quien se nombra en `cid` la semana `sem` ({} sin lista): el primero libre desde el índice de la huella.
	var ns := lista(m)
	if ns.is_empty():
		return {}
	var usados := ocupados(m)
	var i0 := Huella.fnv32("%d:%s:%d" % [m.estado.semilla, cid, sem]) % ns.size()
	var x: Dictionary = ns[i0]
	for k in ns.size():
		var y: Dictionary = ns[(i0 + k) % ns.size()]
		if not usados.has(String(y["nombre"])):
			x = y
			break
	return {"nombre": String(x["nombre"]), "fem": bool(x.get("fem", false))}


static func de(m: MotorTurno, cid: String) -> Dictionary:
	## {nombre, fem} de quien nombraste por perfil en `cid` ({} si nadie). Un estado anterior a este repaso, sin nombre: se elige como al nombrar.
	var j: Variant = m.estado.extra.get("jefes", {}).get(cid, {})
	if not (j is Dictionary) or (j as Dictionary).is_empty():
		return {}
	if (j as Dictionary).has("nombre"):
		return {"nombre": String(j["nombre"]), "fem": bool(j.get("fem", false))}
	return elegir(m, cid, int(j["sem"]))


static func cargo(c: Dictionary, fem: bool) -> String:
	## El cargo como se nombra a la persona: «Contralora General de la República» si es mujer y el cargo trae su forma femenina.
	return String(c.get("cargo_f", c["cargo"])) if fem else String(c["cargo"])
