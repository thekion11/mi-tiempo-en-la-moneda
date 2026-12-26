class_name CarreraPrivado
extends RefCounted
## Vida laboral del modo «Carrera desde cero» (§R15 fase 3): ascensos en tu trabajo (jefatura y gerencia, o su par en lo público y
## lo social), tu emprendimiento (crecer invirtiendo tus ahorros, crisis y venta), experiencia profesional (la pide la Alta Dirección
## Pública) y puertas giratorias: quien dejó un cargo que fiscalizaba un sector no puede trabajar para empresas fiscalizadas por su
## organismo hasta seis meses después (Ley 18.575, art. 56; en el juego, un semestre); después es legal, pero cuesta reputación y deja
## una marca que puede volver. El lobby (Ley 20.730) también deja marca. Cifras ilustrativas en data/carrera_vida.json.


static func requisito(v: CarreraVida, w: Dictionary) -> String:
	## Razón propia de la fase 3 por la que no puede tomar ese trabajo ("" si puede): puerta giratoria, red mínima o cargo previo.
	if bool(w.get("puerta", false)):
		var ex: Dictionary = v.st["ex_regula"]
		if ex.is_empty():
			return "sin_sector_regulado"
		if int(v.st["t"]) <= int(ex["hasta"]) + int(v.cat["puertas"]["inhabilidad_semestres"]):
			return "inhabilidad_post_cargo"
	if float(v.st["red"]) < float(w.get("red_min", 0.0)):
		return "sin_red"
	if bool(w.get("ex_autoridad", false)) and (v.st["cargos"] as Array).is_empty():
		return "requiere_cargo_previo"
	return ""


static func al_tomar(v: CarreraVida, id: String) -> void:
	## Al cambiar de trabajo: el ascenso parte de cero, el emprendimiento se cierra si lo dejas, y una puerta giratoria o el lobby
	## cuestan reputación y dejan su marca.
	var antes := String(v.st["trabajo"])
	if antes == "emprender" and int(v.st["empresa"]) > 0:
		v.cronica("empresa_cierra", str(int(v.st["empresa"])), "")
		v.st["empresa"] = 0
	v.st["empleo"] = {"nivel": 0, "sem": 0}
	if id == "":
		return
	var w := v.trabajo(id)
	var p: Dictionary = v.cat["puertas"]
	var flags: Array = v.st["flags"]
	if bool(w.get("puerta", false)):
		v.aplicar({"reputacion": float(p["reputacion"])})
		if not flags.has(String(p["flag"])):
			flags.append(String(p["flag"]))
		v.st["hitos"]["puerta"] = true
		v.cronica("puerta", String(v.st["ex_regula"]["sector"]), "")
	elif bool(w.get("lobby", false)):
		v.aplicar({"reputacion": float(p["lobby_reputacion"])})
		if not flags.has(String(p["lobby_flag"])):
			flags.append(String(p["lobby_flag"]))


static func al_dejar_cargo(v: CarreraVida) -> void:
	## Al dejar un cargo que fiscaliza un sector (un ministerio o un servicio): corre la inhabilidad de la puerta giratoria.
	var m: Dictionary = v.st["mandato"]
	var sector := ""
	if m.has("cartera"):
		sector = String(CarreraGobierno.ficha_cartera(v, String(m["cartera"])).get("regula", ""))
	elif m.has("servicio"):
		sector = String(CarreraAdp.servicio(v, String(m["servicio"])).get("regula", ""))
	if sector != "":
		v.st["ex_regula"] = {"sector": sector, "hasta": int(v.st["t"])}


static func nivel_nombre(v: CarreraVida) -> String:
	## Nombre de tu nivel en el trabajo actual («Gerencia», «Jefatura de división»…; "" si es el inicial o no hay ascensos).
	var w := v.trabajo(String(v.st["trabajo"]))
	if w.is_empty():
		return ""
	var n := int(v.st["empleo"].get("nivel", 0))
	return String(v.cat["ascensos"]["nombres"].get(String(w["sector"]), [""])[n]) if n > 0 else ""


static func al_cerrar(v: CarreraVida, foco: String) -> void:
	## Cierre del semestre: experiencia, ascenso y sueldo extra por nivel, y lo que rinde tu empresa.
	var id := String(v.st["trabajo"])
	var w := v.trabajo(id)
	if String(v.st["cargo"]) != "" or (not w.is_empty() and String(w["requiere"]) == "profesional" and v.nivel_titulo() == "profesional"):
		v.st["exp"] = int(v.st["exp"]) + 1
	if w.is_empty():
		return
	var a: Dictionary = v.cat["ascensos"]
	if id == "emprender":
		var n: Dictionary = v.cat["empresa"]["niveles"][int(v.st["empresa"])]
		v.aplicar({"ahorros": float(w["sueldo"]) * (float(n["sueldo"]) - 1.0)})
		return
	if (a["sin_ascenso"] as Array).has(id):
		return
	var e: Dictionary = v.st["empleo"]
	e["sem"] = int(e["sem"]) + 1
	var nivel := int(e["nivel"])
	if nivel + 1 < (a["semestres"] as Array).size() and int(e["sem"]) >= int(a["semestres"][nivel + 1]):  # semestres en el nivel actual
		var p := float(a["prob"]) + float(a["por_reputacion"]) * float(v.st["reputacion"]) + float(a["foco"].get(foco, 0.0))
		p += float(a["titulo_profesional"]) if v.nivel_titulo() == "profesional" else 0.0
		if v.azar("ascenso") < p:
			nivel += 1
			e["nivel"] = nivel
			e["sem"] = 0
			v.st["hitos"]["laboral"] = maxi(int(v.st["hitos"].get("laboral", 0)), nivel)
			v.cronica("ascenso", id, str(nivel))
	if nivel > 0:
		v.aplicar({"ahorros": float(w["sueldo"]) * (float(a["sueldo"][nivel]) - 1.0), "red": float(a["red"][nivel]), "reputacion": float(a["reputacion"][nivel])})


static func empresa(v: CarreraVida, accion: String) -> Dictionary:
	## Tu emprendimiento: «crecer» (inviertes tus ahorros; puede salir bien o mal) o «vender» (cobras su valor y dejas de emprender).
	if v.cerrada() != "":
		return {"ok": false, "razon": v.cerrada()}
	if String(v.st["trabajo"]) != "emprender":
		return {"ok": false, "razon": "sin_empresa"}
	var k: Dictionary = v.cat["empresa"]
	var niveles: Array = k["niveles"]
	var n := int(v.st["empresa"])
	match accion:
		"crecer":
			if n + 1 >= niveles.size():
				return {"ok": false, "razon": "empresa_tope"}
			var costo := float(niveles[n]["crecer"])
			if float(v.st["ahorros"]) < costo:
				return {"ok": false, "razon": "sin_ahorros"}
			v.aplicar({"ahorros": -costo})
			var p := float(k["prob_crecer"]) + float(k["por_reputacion"]) * float(v.st["reputacion"]) + float(k["por_red"]) * float(v.st["red"])
			var ok := v.azar("empresa_crecer%d" % n) < p
			if ok:
				v.st["empresa"] = n + 1
				v.st["hitos"]["empresa"] = maxi(int(v.st["hitos"].get("empresa", 0)), n + 1)
			v.cronica("empresa_crece" if ok else "empresa_falla", str(n + 1), "")
		"vender":
			if n < 1:
				return {"ok": false, "razon": "no_vendible"}
			v.aplicar({"ahorros": float(niveles[n]["valor"])})
			v.aplicar(k["efectos_vender"])
			v.cronica("empresa_vende", str(n), "")
			v.st["empresa"] = 0
			v.st["trabajo"] = ""
			v.st["empleo"] = {"nivel": 0, "sem": 0}
		_:
			return {"ok": false, "razon": "accion_invalida"}
	v.anotar("v_empresa", {"accion": accion})
	return {"ok": true}
