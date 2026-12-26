class_name CarreraRed
extends RefCounted
## Red de contactos, reputación que se desgasta, residencia y rival del modo «Carrera desde cero» (§R15 fase 2,
## docs/DISENO_CARRERA_POLITICA.md). Los contactos son personas ficticias con nombre (data › personas) y un vínculo de 0 a 100 que
## baja si no se cultiva; cada tipo suma votos en ciertas elecciones (data › contactos › tipos). El rival nace con tu primera
## candidatura, compite contigo cada vez que postulas y su fuerza cambia con cada duelo. La residencia en la región cuenta para
## los requisitos legales (dos años) y el arraigo suma votos. Funciones estáticas sobre una CarreraVida; azar con Huella.fnv32.


static func nombre_persona(v: CarreraVida, clave: String) -> String:
	## Nombre ficticio fijo para esta semilla y esta clave (lista de nombres × lista de apellidos).
	var p: Dictionary = v.cat["personas"]
	var n: Array = p["nombres"]
	var a: Array = p["apellidos"]
	var h := Huella.fnv32("%d|persona|%s" % [v.semilla, clave])
	return "%s %s" % [String(n[h % n.size()]), String(a[(h / n.size()) % a.size()])]


static func tipo_al_azar(v: CarreraVida, clave: String) -> String:
	## Un tipo de contacto elegido con el azar del semestre (orden alfabético de data › contactos › tipos).
	var tipos: Array = (v.cat["contactos"]["tipos"] as Dictionary).keys()
	tipos.sort()
	return String(tipos[mini(int(v.azar(clave) * tipos.size()), tipos.size() - 1)])


static func agregar(v: CarreraVida, tipo: String) -> Dictionary:
	## Suma un contacto con nombre («*» = tipo al azar). Con la libreta llena se pierde el de menor vínculo.
	var cfg: Dictionary = v.cat["contactos"]
	if tipo == "*":
		tipo = tipo_al_azar(v, "tipo_contacto")
	if not (cfg["tipos"] as Dictionary).has(tipo):
		return {}
	var lista: Array = v.st["contactos"]
	if lista.size() >= int(cfg["max"]):
		var peor := 0
		for i in range(lista.size()):
			if float(lista[i]["vinculo"]) < float(lista[peor]["vinculo"]):
				peor = i
		v.cronica("contacto_pierde", String(lista[peor]["tipo"]), String(lista[peor]["nombre"]))
		lista.remove_at(peor)
	v.st["contactos_n"] = int(v.st["contactos_n"]) + 1
	var c := {"tipo": tipo, "nombre": nombre_persona(v, "c%d" % int(v.st["contactos_n"])), "vinculo": float(cfg["vinculo_inicial"]), "t": int(v.st["t"])}
	lista.append(c)
	v.cronica("contacto", tipo, String(c["nombre"]))
	return c


static func contacto(v: CarreraVida, tipo: String) -> Dictionary:
	## El contacto de ese tipo con más vínculo ({} si no hay).
	var mejor: Dictionary = {}
	for c in v.st["contactos"]:
		if String(c["tipo"]) == tipo and (mejor.is_empty() or float(c["vinculo"]) > float(mejor["vinculo"])):
			mejor = c
	return mejor


static func quitar(v: CarreraVida, tipo: String) -> void:
	## Pierde el contacto más cercano de ese tipo (queda en la historia).
	var c := contacto(v, tipo)
	if not c.is_empty():
		v.cronica("contacto_pierde", tipo, String(c["nombre"]))
		(v.st["contactos"] as Array).erase(c)


static func cambiar_vinculo(v: CarreraVida, tipo: String, delta: float) -> void:
	## Sube o baja el vínculo con el contacto más cercano de ese tipo (0..100).
	var c := contacto(v, tipo)
	if not c.is_empty():
		c["vinculo"] = clampf(float(c["vinculo"]) + delta, 0.0, 100.0)


static func al_semestre(v: CarreraVida, foco: String, f: Dictionary) -> void:
	## Cierre del semestre: desgaste de reputación, red y apoyo; vínculos que bajan (o suben si cultivas); contactos nuevos por
	## el foco o el trabajo; el rival se fortalece.
	var dg: Dictionary = v.cat["desgaste"]
	var piso := float(dg["reputacion_piso"])
	if float(v.st["reputacion"]) > piso:
		v.st["reputacion"] = float(v.st["reputacion"]) - (float(v.st["reputacion"]) - piso) * float(dg["reputacion"])
	v.st["red"] = float(v.st["red"]) * (1.0 - float(dg["red"]))
	v.st["apoyo_partido"] = float(v.st["apoyo_partido"]) * (1.0 - float(dg["apoyo_partido"]))
	var cfg: Dictionary = v.cat["contactos"]
	var cultiva := foco == String(cfg["foco_cultivar"])
	for c in (v.st["contactos"] as Array).duplicate():
		c["vinculo"] = clampf(float(c["vinculo"]) - float(cfg["decae"]) + (float(cfg["cultivar"]) if cultiva else 0.0), 0.0, 100.0)
		if float(c["vinculo"]) <= 0.0:
			v.cronica("contacto_pierde", String(c["tipo"]), String(c["nombre"]))
			(v.st["contactos"] as Array).erase(c)
	if String(f.get("contacto", "")) != "" and v.azar("contacto_foco") < float(cfg["prob_nuevo_foco"]):
		agregar(v, String(f["contacto"]))
	var w := String(v.st["trabajo"])
	if w != "" and String(v.trabajo(w).get("contacto", "")) != "" and v.azar("contacto_trabajo") < float(cfg["prob_nuevo_trabajo"]):
		agregar(v, String(v.trabajo(w)["contacto"]))
	var r: Dictionary = v.st["rival"]
	if not r.is_empty():
		r["fuerza"] = minf(float(r["fuerza"]) + float(v.cat["rival"]["crece"]), float(v.cat["rival"]["tope"]))


static func bono(v: CarreraVida, cargo: String) -> float:
	## Votos extra (puntos porcentuales) en una elección a ese cargo: contactos (con tope) + arraigo − lastres del pasado.
	var total := 0.0
	for d in detalle(v, cargo):
		total += float(d["valor"])
	var x := minf(total, float(v.cat["contactos"]["tope_bono"]))
	if cargo != "presidente":
		x += arraigo(v)
	return x - lastre(v)


static func detalle(v: CarreraVida, cargo: String) -> Array:
	## [{nombre, tipo, valor}] de lo que aporta cada contacto en una elección a ese cargo (sin el tope).
	var tipos: Dictionary = v.cat["contactos"]["tipos"]
	var out: Array = []
	for c in v.st["contactos"]:
		var b: Dictionary = tipos[String(c["tipo"])]["bono"]
		var val := float(b.get(cargo, b.get("*", 0.0))) * float(c["vinculo"]) / 100.0
		if val > 0.0:
			out.append({"nombre": String(c["nombre"]), "tipo": String(c["tipo"]), "valor": snappedf(val, 0.1)})
	return out


static func lastre(v: CarreraVida) -> float:
	## Votos que restan las marcas del pasado que siguen abiertas (aporte irregular, nepotismo…).
	var x := 0.0
	var l: Dictionary = v.cat["lastres"]
	for fl in v.st["flags"]:
		if l.has(String(fl)) and String(fl) != "nota":
			x += float(l[String(fl)])
	return x


static func anios_residencia(v: CarreraVida, t: int = -1) -> float:
	## Años viviendo en la región actual al semestre `t` (por defecto, el actual).
	return float((int(v.st["t"]) if t < 0 else t) - int(v.st["residencia_t"])) / float(v.cat["semestres_por_anio"])


static func arraigo(v: CarreraVida) -> float:
	## Votos que da llevar años en la región (con tope).
	var r: Dictionary = v.cat["residencia"]
	return minf(anios_residencia(v) * float(r["arraigo_por_anio"]), float(r["arraigo_tope"]))


static func residencia_ok(v: CarreraVida, t_eleccion: int) -> bool:
	## ¿Tendrá los años de residencia que pide la ley el día de la elección?
	return anios_residencia(v, t_eleccion) >= float(v.cat["residencia"]["anios_requisito"])


static func mudarse(v: CarreraVida, region: String, distrito: int = 0) -> Dictionary:
	## Cambio de región de residencia: cuesta plata y bienestar, conserva parte de la red, pierde los contactos locales y el
	## trabajo, y el plazo de residencia parte de cero. `distrito` (opcional) elige tu distrito en la región nueva; dentro de tu
	## misma región, cambiarte de distrito cuesta menos y no reinicia la residencia ni te hace perder contactos ni trabajo.
	var r := ""
	var ds: Array = CarreraListas.distritos(v, region).map(func(d: Array) -> int: return int(d[0]))
	if v.cerrada() != "":
		r = v.cerrada()
	elif not (v.cat["core_escanos"] as Dictionary).has(region):
		r = "region_invalida"
	elif distrito != 0 and not ds.has(distrito):
		r = "distrito_invalido"
	elif region == v.region() and (distrito == 0 or distrito == int(CarreraListas.distrito(v)[0])):
		r = "sin_cambio"
	elif String(v.st["cargo"]) != "":
		r = "cargo_te_ata"
	elif not (v.st["candidatura"] as Dictionary).is_empty():
		r = "ya_candidato"
	if r != "":
		return {"ok": false, "razon": r}
	var cfg: Dictionary = v.cat["residencia"]
	var antes := v.region()
	if region == antes:  # cambio de distrito dentro de tu región
		v.aplicar({"ahorros": -float(cfg["costo"]) * 0.5, "bienestar": float(cfg["bienestar"]) * 0.5})
		v.cronica("cambio_distrito", str(distrito), str(int(CarreraListas.distrito(v)[0])))
		v.st["distrito"] = distrito
		v.anotar("v_mudarse", {"region": region, "distrito": distrito})
		return {"ok": true}
	v.aplicar({"ahorros": -float(cfg["costo"]), "bienestar": float(cfg["bienestar"])})
	v.st["red"] = float(v.st["red"]) * float(cfg["red_conserva"])
	for c in (v.st["contactos"] as Array).duplicate():
		if bool(v.cat["contactos"]["tipos"][String(c["tipo"])]["local"]):
			v.cronica("contacto_pierde", String(c["tipo"]), String(c["nombre"]))
			(v.st["contactos"] as Array).erase(c)
	if String(v.st["trabajo"]) != "":
		v.cronica("renuncia", String(v.st["trabajo"]), "")
		v.st["trabajo"] = ""
	v.st["region"] = region
	v.st["distrito"] = distrito
	v.st["residencia_t"] = int(v.st["t"])
	if not (v.st["flags"] as Array).has("mudado"):
		v.st["flags"].append("mudado")
	v.cronica("mudanza", region, antes)
	v.anotar("v_mudarse", {"region": region, "distrito": distrito})
	return {"ok": true}


# --- rival ---------------------------------------------------------------------------------------------------------

static func crear_rival(v: CarreraVida) -> void:
	## Con tu primera candidatura aparece un rival de tu generación, de otro partido ficticio.
	if not (v.st["rival"] as Dictionary).is_empty() or v.edad() < int(v.cat["rival"]["edad_min"]):
		return
	var otros: Array = v.partidos.filter(func(p: String) -> bool: return p != String(v.st["partido"]))
	var partido := "" if otros.is_empty() else String(otros[Huella.fnv32("%d|rival_partido" % v.semilla) % otros.size()])
	v.st["rival"] = {"nombre": nombre_persona(v, "rival"), "partido": partido, "fuerza": float(v.cat["rival"]["fuerza_inicial"]), "cargo": "", "duelos": 0, "ganados": 0}
	v.cronica("rival", String(v.st["rival"]["nombre"]), partido)


static func presion(v: CarreraVida, modo: String) -> float:
	## Votos que el rival le resta a tu elección (o le suma al rival), según su fuerza y el tipo de elección.
	var r: Dictionary = v.st["rival"]
	if r.is_empty():
		return 0.0
	var k: Dictionary = v.cat["rival"]
	return (float(r["fuerza"]) - float(k["centro"])) * float(k.get("por_fuerza_" + modo, 0.0))


static func duelo(v: CarreraVida, gano: bool, cargo: String) -> void:
	## Después de una elección en que compitió el rival: su fuerza baja si le ganaste y sube si te ganó (y se queda con el cargo).
	var r: Dictionary = v.st["rival"]
	if r.is_empty():
		return
	var k: Dictionary = v.cat["rival"]
	r["fuerza"] = clampf(float(r["fuerza"]) + (float(k["derrota"]) if gano else float(k["victoria"])), 0.0, float(k["tope"]))
	r["duelos"] = int(r["duelos"]) + 1
	if gano:
		r["ganados"] = int(r["ganados"]) + 1
	else:
		r["cargo"] = cargo
	v.cronica("duelo_gana" if gano else "duelo_pierde", String(r["nombre"]), cargo)


static func ajustar_rival(v: CarreraVida, delta: float) -> void:
	## Cambia la fuerza del rival (decisiones de eventos).
	var r: Dictionary = v.st["rival"]
	if not r.is_empty():
		r["fuerza"] = clampf(float(r["fuerza"]) + delta, 0.0, float(v.cat["rival"]["tope"]))
