class_name CarreraEventos
extends RefCounted
## Eventos de vida del modo «Carrera desde cero» (§R15): sorteo del semestre entre los que cumplen su condición y decisión con
## consecuencias que dejan huella. Las marcas (flags) que dejan unas decisiones abren otros eventos años después (la foto que
## pediste borrar vuelve, el aporte sin boleta llega a la fiscalía, el pariente contratado llega a Contraloría…); otras opciones
## suman o quitan contactos con nombre, cambian el vínculo con ellos o la fuerza del rival. Cada decisión queda en «Tu historia».


static func sortear(v: CarreraVida) -> void:
	## Con la probabilidad del semestre, deja pendiente un evento no visto cuya condición se cumple.
	if v.terminada() or v.azar("evento") >= float(v.cat["evento_prob"]):
		return
	var elegibles: Array = []
	for e in v.cat["eventos"]:
		if int(e.get("reglas", 1)) <= CarreraFamilia.reglas(v) and not (v.st["vistos"] as Array).has(String(e["id"])) and cumple(v, e["cuando"]):
			elegibles.append(String(e["id"]))
	if elegibles.is_empty():
		return
	var id := String(elegibles[mini(int(v.azar("cual") * elegibles.size()), elegibles.size() - 1)])
	v.st["pendiente"] = id
	v.st["vistos"].append(id)


static func cumple(v: CarreraVida, c: Dictionary) -> bool:
	## ¿El personaje cumple la condición `cuando` de un evento?
	var st: Dictionary = v.st
	var flags: Array = st["flags"]
	if c.has("estudiando") and bool(c["estudiando"]) != v.estudiando():
		return false
	if c.has("trabajando") and bool(c["trabajando"]) != (String(st["trabajo"]) != ""):
		return false
	if c.has("militante") and bool(c["militante"]) != (String(st["partido"]) != ""):
		return false
	if c.has("titulado") and bool(c["titulado"]) != not (st["titulos"] as Array).is_empty():
		return false
	if (c.has("edad_min") and v.edad() < int(c["edad_min"])) or (c.has("edad_max") and v.edad() > int(c["edad_max"])):
		return false
	if (c.has("cargo") and String(c["cargo"]) != String(st["cargo"])) or (c.has("cargo_en") and not (c["cargo_en"] as Array).has(String(st["cargo"]))):
		return false
	if c.has("reputacion_min") and float(st["reputacion"]) < float(c["reputacion_min"]):
		return false
	if (c.has("bienestar_max") and float(st["bienestar"]) > float(c["bienestar_max"])) or (c.has("ahorros_min") and float(st["ahorros"]) < float(c["ahorros_min"])):
		return false
	if (c.has("con_contacto") and CarreraRed.contacto(v, String(c["con_contacto"])).is_empty()) or (c.has("sin_contacto") and not CarreraRed.contacto(v, String(c["sin_contacto"])).is_empty()):
		return false
	if c.has("con_rival") and bool(c["con_rival"]) == (st["rival"] as Dictionary).is_empty():
		return false
	if c.has("mudado") and bool(c["mudado"]) != flags.has("mudado"):
		return false
	if c.has("flag") and not flags.has(String(c["flag"])):
		return false
	if (c.has("empresa_min") and (String(st["trabajo"]) != "emprender" or int(st["empresa"]) < int(c["empresa_min"]))) or (c.has("trabajo") and String(st["trabajo"]) != String(c["trabajo"])):
		return false
	if (c.has("partido_cargo") and String(st["partido_cargo"]) != String(c["partido_cargo"])) or (c.has("partido_propio") and bool(c["partido_propio"]) != (String(st["partido"]) == "propio")):
		return false
	if c.has("hijo_edad_min") and not CarreraFamilia.cumple(v, c):
		return false
	if c.has("cargos_min") and (st["cargos"] as Array).size() < int(c["cargos_min"]):
		return false
	return not (c.has("sin_flag") and flags.has(String(c["sin_flag"])))


static func nombres(v: CarreraVida) -> Dictionary:
	## Nombres para rellenar los textos con {mentor}, {empresario}, {periodista}, {dirigente}, {operador}, {academico} y {rival}.
	var out := {}
	var proximo := CarreraRed.nombre_persona(v, "c%d" % (int(v.st["contactos_n"]) + 1))  # quien llegaría si la decisión suma un contacto
	for t in v.cat["contactos"]["tipos"]:
		var c := CarreraRed.contacto(v, String(t))
		out[String(t)] = proximo if c.is_empty() else String(c["nombre"])
	if not (v.st["rival"] as Dictionary).is_empty():
		out["rival"] = String(v.st["rival"]["nombre"])
	return out


static func decidir(v: CarreraVida, id_evento: String, idx: int) -> Dictionary:
	## Resuelve el evento pendiente con la opción `idx`: efectos, marcas, contactos, rival y una línea en la historia.
	if String(v.st["pendiente"]) == "" or id_evento != String(v.st["pendiente"]):
		return {"ok": false, "razon": "sin_decision"}
	var ops: Array = v.evento(id_evento)["opciones"]
	if idx < 0 or idx >= ops.size():
		return {"ok": false, "razon": "opcion_invalida"}
	var o: Dictionary = ops[idx]
	var ef: Dictionary = (o["efectos"] as Dictionary).duplicate()
	if ef.has("reputacion") and float(ef["reputacion"]) < 0.0:
		if bool(o.get("escudo_reduce", false)) and bool(v.st["escudo"]):
			ef["reputacion"] = float(ef["reputacion"]) * 0.5  # ordenar las cuentas (foco del alcalde) amortigua el golpe
		var p := CarreraRed.contacto(v, "periodista")
		if not p.is_empty():  # un periodista cercano ayuda a contar tu versión
			ef["reputacion"] = float(ef["reputacion"]) * (1.0 - float(v.cat["contactos"]["tipos"]["periodista"]["escudo"]) * float(p["vinculo"]) / 100.0)
	var nom := nombres(v)  # antes de perder un contacto: la historia lo nombra
	v.aplicar(ef)
	var flags: Array = v.st["flags"]
	if o.has("flag") and not flags.has(String(o["flag"])):
		flags.append(String(o["flag"]))
	if o.has("quita_flag"):
		flags.erase(String(o["quita_flag"]))
	if o.has("familia"):
		CarreraFamilia.al_decidir(v, String(o["familia"]), int(v.st["t"]))
	if bool(o.get("pierde_trabajo", false)):
		v.st["trabajo"] = ""
	if bool(o.get("deja_partido", false)):
		v.st["partido"] = ""
		v.st["apoyo_partido"] = 0.0
	for t in o.get("vinculo", {}):
		CarreraRed.cambiar_vinculo(v, String(t), float(o["vinculo"][t]))
	if o.has("rival"):
		CarreraRed.ajustar_rival(v, float(o["rival"]))
	for k in o.get("mandato", {}):  # avance del proyecto, respaldo del Presidente o cumplimiento del convenio, si el cargo los tiene
		if (v.st["mandato"] as Dictionary).has(k):
			var x := maxf(float(v.st["mandato"][k]) + float(o["mandato"][k]), 0.0)
			v.st["mandato"][k] = x if k == "avance" else minf(x, 100.0)
	if o.has("empresa"):
		v.st["empresa"] = clampi(int(v.st["empresa"]) + int(o["empresa"]), 0, (v.cat["empresa"]["niveles"] as Array).size() - 1)
	if bool(o.get("renuncia_cargo", false)) and String(v.st["cargo"]) != "":
		v.cronica("renuncia_cargo", String(v.st["cargo"]), "")
		CarreraGobierno.dejar_cargo(v)
	v.st["pendiente"] = ""
	v.cronica("evento", id_evento, str(idx), nom)
	if o.has("quita_contacto"):
		CarreraRed.quitar(v, String(o["quita_contacto"]))
	if o.has("contacto"):
		CarreraRed.agregar(v, String(o["contacto"]))
	if bool(o.get("retira", false)):
		CarreraGobierno.dejar_cargo(v)
		v.st["fin"] = "retiro"
	v.anotar("v_decision", {"evento": id_evento, "idx": idx})
	return {"ok": true}
