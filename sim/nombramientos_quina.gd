class_name NombramientosQuina
extends RefCounted
## Arma la quina de una vacante (§IN; Nombramientos.quina): las personas ficticias del cupo (carrera judicial, abogados externos o
## fiscales) que no fueron rechazadas en esta vacante ni ocupan ya un cargo, en un orden sorteado con el azar propio de la vacante (la
## misma quina cada vez que se mira); en el cupo de carrera un lugar es del más antiguo; con la reforma de nombramientos, por mérito;
## y marca a quien pide la bancada a la que prometiste el próximo nombre. Solo lectura.

const _NADA := {}
const _VACIA: Array = []


static func de(_m: MotorTurno, nom: Nombramientos, v: Dictionary) -> Array[Dictionary]:
	## Las cinco personas de la quina de una vacante, en orden: copias de la ficha con «antiguedad_sello», «visto» (su sombra se conoce),
	## «propuesto», «gestiones» y «bancada» (la que lo pide por una promesa). Sin el rechazado ni quien ya ocupa un cargo.
	var c := nom.cfg()
	var d := nom.datos_vac(v)
	var s := nom.leer()
	var fuera: Array = d.get("fuera", _VACIA) + s.get("usados", _VACIA)
	var pool: Array = []
	for x in c["candidatos"]:
		if String(x["origen"]) == String(v["cupo"]) and not fuera.has(String(x["id"])):
			pool.append(x)
	if pool.size() < int(c["tam_quina"]):  # carrera muy larga: vuelven quienes no ocupan hoy un cargo
		var hoy: Array = (s.get("jefes", _NADA) as Dictionary).values().map(func(j: Dictionary) -> String: return String(j["id"]))
		for x in c["candidatos"]:
			if String(x["origen"]) == String(v["cupo"]) and not pool.has(x) and not d.get("fuera", _VACIA).has(String(x["id"])) and not hoy.has(String(x["id"])):
				pool.append(x)
	var azar := RandomNumberGenerator.new()
	azar.seed = Huella.fnv32("%d:%s:quina" % [_m.estado.semilla, String(v["clave"])])
	for i in range(pool.size() - 1, 0, -1):  # Fisher-Yates con el azar propio de la vacante
		var k := azar.randi_range(0, i)
		var t: Variant = pool[i]
		pool[i] = pool[k]
		pool[k] = t
	var orden: Array = []
	if String(v["cupo"]) == "judicial":  # un cupo es del ministro de Corte de Apelaciones más antiguo
		for x in pool:
			if bool(x["antiguedad"]):
				orden.append(x)
				break
	for x in pool:
		if orden.size() < int(c["tam_quina"]) and not orden.has(x) and not bool(x["antiguedad"]):
			orden.append(x)
	for x in pool:
		if orden.size() < int(c["tam_quina"]) and not orden.has(x):
			orden.append(x)
	if nom.reforma():  # el nuevo sistema ordena la lista por mérito
		orden.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return int(a["merito"]) > int(b["merito"]) or (int(a["merito"]) == int(b["merito"]) and String(a["id"]) < String(b["id"])))
	var pb := _bancada_promesa(nom, v)
	var res: Array[Dictionary] = []
	for x in orden:
		var f: Dictionary = x.duplicate(true)
		var cid := String(x["id"])
		f["antiguedad_sello"] = bool(x["antiguedad"]) and String(v["cupo"]) == "judicial"
		f["visto"] = d.get("visto", _VACIA).has(cid)
		f["propuesto"] = String(d.get("prop", "")) == cid
		f["gestiones"] = (d.get("ges", _NADA) as Dictionary).get(cid, []).duplicate()
		f["perfil"] = nom.perfil_de(x)
		res.append(f)
	if pb != "" and not res.is_empty():
		var mejor := 0
		var mv := NombramientosSenado.inclinacion(_m, pb, res[0])
		for i in res.size():
			var iv := NombramientosSenado.inclinacion(_m, pb, res[i])
			if iv > mv:
				mv = iv
				mejor = i
		res[mejor]["bancada"] = pb
	return res


static func _bancada_promesa(nom: Nombramientos, v: Dictionary) -> String:
	## La bancada a la que prometiste el próximo nombre, si la promesa es anterior a esta vacante.
	var p: Dictionary = nom.leer().get("prom", _NADA)
	return String(p["b"]) if not p.is_empty() and int(p["sem"]) < int(v["ini"]) else ""
