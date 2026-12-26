class_name CarreraGobierno
extends RefCounted
## Gobiernos ficticios y cargos por nombramiento del modo «Carrera desde cero» (§R15 fase 3, docs/DISENO_CARRERA_POLITICA.md §9).
## Cada elección presidencial de la carrera elige a un presidente ficticio de un bloque (los de data/coalicion.json › alias_bloque).
## Al asumir y en el ajuste de mitad de periodo arma su equipo: si tu perfil le sirve (partido y bloque, red, reputación, títulos,
## cargos, contactos), te ofrece una subsecretaría o un ministerio (art. 32 n.º 7 de la Constitución: los nombra y remueve a su
## voluntad). Aceptar te obliga a dejar tu cargo electo y tu trabajo. En el cargo: agenda legislativa del ministerio, respaldo del
## Presidente, interpelación en la Cámara (art. 52 n.º 1 letra b) y salida por baja confianza, ajuste de gabinete o crisis. Azar sin
## estado (Huella.fnv32); cifras ilustrativas en data/carrera_vida.json › gobierno.

const CARGOS := ["subsecretario", "ministro"]


static func _h(v: CarreraVida, clave: String) -> float:
	return float(Huella.fnv32("%d|%s" % [v.semilla, clave])) / CarreraVida.ESCALA_AZAR


static func ciclo(v: CarreraVida, t: int = -1) -> int:
	## Índice del gobierno ficticio que gobierna en el semestre `t` (−1: el que ya estaba cuando cumpliste 18).
	var cal: Dictionary = v.cat["calendario"]["presidencial"]
	return floori(float(v.anio(t) - int(cal["desfase"]) - 1) / float(cal["cada_anios"]))


static func inicio(v: CarreraVida, k: int) -> int:
	## Semestre en que asume el gobierno `k` (el primero del año siguiente a su elección).
	var cal: Dictionary = v.cat["calendario"]["presidencial"]
	return (int(cal["desfase"]) + int(cal["cada_anios"]) * k + 1) * int(v.cat["semestres_por_anio"])


static func fin(v: CarreraVida, k: int) -> int:
	## Último semestre del gobierno `k`.
	return inicio(v, k + 1) - 1


static func bloque(v: CarreraVida, k: int) -> String:
	## Bloque del gobierno `k`: cada elección sigue el mismo o cambia (data › gobierno › cambio_bloque), con pesos por bloque.
	var g: Dictionary = v.cat["gobierno"]
	var prev := ""
	for i in range(-1, k + 1):
		if CarreraMoneda.bloque_fijo(v, i) != "":  # §R23: el gobierno que te sucede al dejar La Moneda es del sector que dijo el fin
			prev = CarreraMoneda.bloque_fijo(v, i)
			continue
		if prev != "" and _h(v, "gob_sigue%d" % i) >= float(g["cambio_bloque"]):
			continue
		var opciones: Array = (g["bloques"] as Array).filter(func(b: Dictionary) -> bool: return String(b["id"]) != prev)
		var total := 0.0
		for b in opciones:
			total += float(b["peso"])
		var x := _h(v, "gob_bloque%d" % i) * total
		for b in opciones:
			x -= float(b["peso"])
			prev = String(b["id"])
			if x < 0.0:
				break
	return prev


static func presidente(v: CarreraVida) -> Dictionary:
	## {nombre, bloque, partido, k}: presidente ficticio del gobierno de hoy.
	return presidente_de(v, ciclo(v))


static func presidente_de(v: CarreraVida, k: int) -> Dictionary:
	## {nombre, bloque, partido, k}: presidente ficticio del gobierno `k`; su partido es el más grande del bloque.
	var bl := bloque(v, k)
	var mejor := ""
	var esc := -1
	for id in v.partidos:
		var info := v.info_partido(String(id))
		if String(info.get("alias_bloque", "")) == bl and int(info.get("escanos_camara", 0)) > esc:
			esc = int(info["escanos_camara"])
			mejor = String(id)
	return {"nombre": CarreraRed.nombre_persona(v, "presidente%d" % k), "bloque": bl, "partido": mejor, "k": k}


static func afinidad(v: CarreraVida) -> String:
	## «mismo» si militas en un partido del bloque de gobierno de hoy, «otro» si en uno de otro bloque, «independiente» si no.
	var p := String(v.st["partido"])
	var bl := String(v.info_partido(p).get("alias_bloque", "")) if p != "" else ""
	if bl == "":
		return "independiente"
	return "mismo" if bl == bloque(v, ciclo(v)) else "otro"


static func aprobacion(v: CarreraVida, t: int = -1) -> float:
	## Aprobación ilustrativa del gobierno de turno: parte alta y se desgasta, con ruido por semestre.
	t = int(v.st["t"]) if t < 0 else t
	var a: Dictionary = v.cat["gobierno"]["aprobacion"]
	var x := float(a["inicio"]) + float(a["por_semestre"]) * (t - inicio(v, ciclo(v, t))) + (_h(v, "gob_ap%d" % t) - 0.5) * float(a["ruido"])
	return clampf(x, float(a["min"]), float(a["max"]))


static func puntaje(v: CarreraVida) -> float:
	## Qué tanto le sirves al gobierno de turno (0 a 100 aprox.): reputación, red, partido y bloque, títulos, cargos y contactos.
	var p: Dictionary = v.cat["gobierno"]["puntaje"]
	var x := float(p["por_reputacion"]) * float(v.st["reputacion"]) + float(p["por_red"]) * float(v.st["red"])
	x += float(p["por_apoyo"]) * float(v.st["apoyo_partido"]) + float(p[{"mismo": "mismo_bloque", "otro": "otro_bloque"}.get(afinidad(v), "independiente")])
	x += float(p["por_cargo"]) * mini((v.st["cargos"] as Array).size(), int(p["tope_cargos"]))
	if v.nivel_titulo() == "profesional":
		x += float(p["titulo_profesional"])
	if v.tiene_titulo_de("magister_politicas"):
		x += float(p["magister"])
	for par in [["operador", "por_vinculo_operador"], ["mentor", "por_vinculo_mentor"]]:
		x += float(CarreraRed.contacto(v, String(par[0])).get("vinculo", 0.0)) * float(p[par[1]])
	if (v.st["flags"] as Array).has("discolo"):
		x += float(p["discolo"])
	x += float(p["por_lastre"]) * CarreraRed.lastre(v)
	if String(v.st.get("partido_cargo", "")) != "":
		x += float(p["lider"])
	if (v.st["cargos"] as Array).any(func(c: Dictionary) -> bool: return CARGOS.has(String(c["cargo"])) or String(c["cargo"]) == "jefe_servicio"):
		x += float(p["ex_gobierno"])
	return x


static func cartera(v: CarreraVida, k: int) -> String:
	## Ministerio que te ofrecerían: el que más calza con tus títulos y tu comisión (empate: azar fijo de este gobierno).
	var mios: Array = (v.st["titulos"] as Array).map(func(ti: Dictionary) -> String: return String(ti["carrera"]))
	mios.append(String(v.st["mandato"].get("comision", "")))
	var mejor := ""
	var max_p := -1.0
	for c in v.cat["gobierno"]["carteras"]:
		var p := _h(v, "cartera%d%s" % [k, c["id"]]) * float(v.cat["gobierno"]["desempate_cartera"])
		for a in c["afin"]:
			p += 1.0 if mios.has(String(a)) else 0.0
		if p > max_p:
			max_p = p
			mejor = String(c["id"])
	return mejor


static func ficha_cartera(v: CarreraVida, id: String) -> Dictionary:
	## Ficha de un ministerio del catálogo ({} si no existe).
	for c in v.cat["gobierno"]["carteras"]:
		if String(c["id"]) == id:
			return c
	return {}


static func al_iniciar_semestre(v: CarreraVida) -> void:
	## Al empezar el semestre: gestión del cargo (respaldo, salida, interpelación) y, al asumir o en el ajuste, la oferta del gobierno.
	if v.terminada():
		return
	var t := int(v.st["t"])
	var k := ciclo(v)
	var ajuste := t == inicio(v, k) + int(v.cat["gobierno"]["ajuste_semestres"])
	if CARGOS.has(String(v.st["cargo"])):
		_semestre_cargo(v, ajuste)
	if (t == inicio(v, k) or ajuste) and (v.st["candidatura"] as Dictionary).is_empty():
		_ofrecer(v, k)


static func _ofrecer(v: CarreraVida, k: int) -> void:
	var actual := String(v.st["cargo"])
	if actual == "ministro" or v.edad() < int(v.cat["cargos"]["subsecretario"]["edad_min"]):
		return
	var x := puntaje(v) + (v.azar("gob_puntaje") - 0.5) * float(v.cat["gobierno"]["puntaje"]["ruido"])
	var of: Dictionary = v.cat["gobierno"]["oferta"]
	var cargo := ""
	if x >= float(of["ministro"]["umbral"]) and v.edad() >= int(v.cat["cargos"]["ministro"]["edad_min"]) and v.azar("gob_oferta") < float(of["ministro"]["prob"]):
		cargo = "ministro"
	elif actual != "subsecretario" and x >= float(of["subsecretario"]["umbral"]) and v.azar("gob_oferta_sub") < float(of["subsecretario"]["prob"]):
		cargo = "subsecretario"
	if cargo != "":
		var car := String(v.st["mandato"].get("cartera", "")) if actual == "subsecretario" else cartera(v, k)
		v.st["oferta"] = {"cargo": cargo, "cartera": car, "k": k}


static func responder(v: CarreraVida, respuesta: String) -> Dictionary:
	## Acepta o rechaza la oferta del gobierno. Aceptar: dejas tu cargo electo (art. 58 y 59 para parlamentarios) y tu trabajo.
	var of: Dictionary = v.st["oferta"]
	if of.is_empty():
		return {"ok": false, "razon": "sin_oferta"}
	if not respuesta in ["aceptar", "rechazar"]:
		return {"ok": false, "razon": "respuesta_invalida"}
	var g: Dictionary = v.cat["gobierno"]
	var pres := presidente_de(v, int(of["k"]))
	v.st["oferta"] = {}
	v.anotar("v_nombramiento", {"respuesta": respuesta})
	if respuesta == "rechazar":
		if String(v.st["partido"]) != "":
			v.aplicar(g["rechazar"])
		v.cronica("rechaza_nombramiento", String(of["cargo"]), String(of["cartera"]), {"presidente": String(pres["nombre"])})
		return {"ok": true}
	if String(v.st["cargo"]) != "" and String(v.st["cargo"]) != "subsecretario":
		v.cronica("renuncia_cargo", String(v.st["cargo"]), "")
	dejar_cargo(v)
	if String(v.st["trabajo"]) != "":
		v.cronica("renuncia", String(v.st["trabajo"]), "")
		v.st["trabajo"] = ""
	v.st["cargo"] = String(of["cargo"])
	v.st["cargo_hasta"] = fin(v, int(of["k"]))
	v.st["terminos"] = 1
	v.st["gestion"] = 0.0
	v.st["cargos"].append({"cargo": String(of["cargo"]), "t": int(v.st["t"])})
	v.st["mandato"] = {"cartera": String(of["cartera"]), "agenda": 0.0, "respaldo": float(g["respaldo_inicial"]), "k": int(of["k"]), "negocio": -1}
	v.aplicar(g["aceptar"])
	v.cronica("nombramiento", String(of["cargo"]), String(of["cartera"]), {"presidente": String(pres["nombre"])})
	return {"ok": true}


static func dejar_cargo(v: CarreraVida) -> void:
	## Deja el cargo actual (sin crónica): queda como ex cargo (inhabilidades) y, si fiscalizaba un sector, corre la de la Ley 18.575.
	var c := String(v.st["cargo"])
	if c == "":
		return
	CarreraPrivado.al_dejar_cargo(v)
	v.st["ex_cargo"] = {"cargo": c, "hasta": int(v.st["t"])}
	v.st["cargo"] = ""
	v.st["terminos"] = 0
	v.st["mandato"] = {}
	v.st["votacion"] = ""
	v.st["interpelacion"] = ""


static func _semestre_cargo(v: CarreraVida, ajuste: bool) -> void:
	var g: Dictionary = v.cat["gobierno"]
	var m: Dictionary = v.st["mandato"]
	m["respaldo"] = clampf(float(m["respaldo"]) - float(g["respaldo_decae"]), 0.0, 100.0)
	var s: Dictionary = g["salida"]
	var motivo := ""
	if float(m["respaldo"]) < float(s["umbral_respaldo"]) and v.azar("gob_salida") < float(s["prob_bajo_umbral"]):
		motivo = "respaldo"
	elif ajuste and float(m["respaldo"]) < float(s["umbral_ajuste"]) and v.azar("gob_ajuste") < float(s["prob_ajuste"]):
		motivo = "ajuste"
	elif aprobacion(v) < float(s["aprob_crisis"]) and float(m["respaldo"]) < float(s["respaldo_crisis"]) and v.azar("gob_crisis") < float(s["prob_crisis"]):
		motivo = "crisis"
	if motivo != "":
		salir(v, motivo)
		return
	if String(v.st["cargo"]) == "ministro":
		var ip: Dictionary = g["interpelacion"]
		var p := float(ip["prob"]) + maxf(float(ip["centro_gestion"]) - float(v.st["gestion"]), 0.0) * float(ip["por_gestion_baja"])
		if int(m.get("negocio", -1)) == int(v.st["t"]) - 1:
			p += float(ip["negociar"])
		if v.azar("gob_interpelacion") < p:
			v.st["interpelacion"] = String(m["cartera"])


static func salir(v: CarreraVida, motivo: String) -> void:
	## El Presidente te pide la renuncia (baja confianza, ajuste de gabinete o crisis): dejas el cargo con costo de reputación.
	var c := String(v.st["cargo"])
	var car := String(v.st["mandato"].get("cartera", v.st["mandato"].get("servicio", "")))
	v.aplicar(v.cat["gobierno"]["salida"]["efectos"])
	dejar_cargo(v)
	v.cronica("salida_gobierno", c, motivo, {"cartera": car})


static func foco(v: CarreraVida, m: Dictionary, tipo: String) -> void:
	## Consecuencias del foco del semestre en un ministerio o subsecretaría: agenda, respaldo del Presidente o negociación.
	var g: Dictionary = v.cat["gobierno"]
	match tipo:
		"agenda":
			var a: Dictionary = g["agenda"]
			m["agenda"] = float(m["agenda"]) + float(a[String(v.st["cargo"])])
			if float(m["agenda"]) >= float(a["meta"]):
				m["agenda"] = 0.0
				v.aplicar(a["efectos"])
				v.st["leyes"].append({"cartera": String(m["cartera"]), "t": int(v.st["t"])})
				v.cronica("ley_ministerio", String(m["cartera"]), String(v.st["cargo"]))
		"respaldo":
			m["respaldo"] = clampf(float(m["respaldo"]) + float(g["respaldo_foco"]), 0.0, 100.0)
		"congreso":
			m["negocio"] = int(v.st["t"])


static func resultado_interpelacion(v: CarreraVida, opcion: String) -> bool:
	## ¿Esa respuesta sale bien? Depende de tu gestión o tu reputación y del azar fijo de este semestre.
	var o: Dictionary = v.cat["gobierno"]["interpelacion"]["opciones"][opcion]
	var x := float(o["base"]) + float(o["por_gestion"]) * float(v.st["gestion"]) + float(o["por_reputacion"]) * float(v.st["reputacion"])
	return x + (v.azar("interpelacion_" + opcion) - 0.5) * float(o["ruido"]) >= 0.0


static func interpelar(v: CarreraVida, opcion: String) -> Dictionary:
	## Respuesta a la interpelación: aplica el resultado (reputación, partido y respaldo del Presidente) y lo anota en la historia.
	if String(v.st["interpelacion"]) == "":
		return {"ok": false, "razon": "sin_interpelacion"}
	var ops: Dictionary = v.cat["gobierno"]["interpelacion"]["opciones"]
	if not ops.has(opcion):
		return {"ok": false, "razon": "respuesta_invalida"}
	var bien := resultado_interpelacion(v, opcion)
	var ef: Dictionary = (ops[opcion]["bien" if bien else "mal"] as Dictionary).duplicate()
	var m: Dictionary = v.st["mandato"]
	if ef.has("respaldo") and m.has("respaldo"):
		m["respaldo"] = clampf(float(m["respaldo"]) + float(ef["respaldo"]), 0.0, 100.0)
	ef.erase("respaldo")
	v.aplicar(ef)
	v.st["interpelacion"] = ""
	v.cronica("interpelacion", opcion, "bien" if bien else "mal", {"cartera": String(m.get("cartera", ""))})
	v.anotar("v_interpelacion", {"respuesta": opcion})
	return {"ok": true, "bien": bien}
