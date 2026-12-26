class_name CarreraPartido
extends RefCounted
## Liderazgo en el partido y partido propio del modo «Carrera desde cero» (§R15 fase 3). Elección interna cada dos años en el segundo
## semestre (según los estatutos; Ley 18.603): vicepresidencia y presidencia, con antigüedad y apoyo mínimos; ganar sube tu apoyo y
## baja lo que necesitas para que te nominen, y la presidencia suma votos a tu lista. Partido propio: con edad, red, reputación y
## ahorros eliges nombre, sigla y orientación y juntas firmas semestre a semestre hasta inscribirlo en el Servel; desde ahí lo
## presides y su peso en las listas crece con tu reputación y tus logros. Cifras ilustrativas en data/carrera_vida.json.


static func inscrito(v: CarreraVida) -> bool:
	## ¿Tu partido propio ya está inscrito?
	return bool(v.st["partido_propio"].get("inscrito", false))


static func fundando(v: CarreraVida) -> bool:
	## ¿Estás juntando firmas para tu partido?
	return not (v.st["partido_propio"] as Dictionary).is_empty() and not inscrito(v)


static func ficha(v: CarreraVida) -> Dictionary:
	## Ficha de tu partido propio con el formato de data/coalicion.json (ideología, escaños ilustrativos y región fuerte).
	var pp: Dictionary = v.st["partido_propio"]
	if pp.is_empty():
		return {}
	var k: Dictionary = v.cat["partido_propio"]
	var esc := float(k["escanos_base"]) + float(k["escanos_por_reputacion"]) * float(v.st["reputacion"])
	esc += float(k["escanos_por_ley"]) * (v.st["leyes"] as Array).size() + float(k["escanos_por_cargo"]) * (v.st["cargos"] as Array).size()
	return {"id": "propio", "nombre": String(pp["nombre"]), "sigla": String(pp["sigla"]), "alias_bloque": "",
		"ideologia": (k["orientaciones"][String(pp["orientacion"])]["ideologia"] as Dictionary).duplicate(),
		"escanos_camara": int(minf(esc, float(k["tope_escanos"]))), "region_fuerte": v.region()}


static func al_afiliar(v: CarreraVida) -> void:
	## Al cambiar de partido: la antigüedad parte de cero y pierdes tus cargos partidarios.
	v.st["militancia_t"] = int(v.st["t"])
	v.st["partido_cargo"] = ""
	if String(v.st["partido"]) == "propio":  # vuelves a tu propio partido: lo presides de nuevo
		v.st["apoyo_partido"] = 100.0
		v.st["partido_cargo"] = "presidencia"
		v.st["partido_cargo_hasta"] = 1 << 30


static func interna_abierta(v: CarreraVida) -> bool:
	## ¿Este semestre hay elección interna en los partidos? (Segundo semestre, cada dos años.)
	var k: Dictionary = v.cat["partido_interno"]
	return v.semestre_anio() == 1 and posmod(v.anio() - int(k["desfase"]), int(k["cada_anios"])) == 0


static func requisitos(v: CarreraVida, cargo: String) -> Dictionary:
	## {ok, razon}: ¿puede competir hoy por ese cargo de su partido?
	var k: Dictionary = v.cat["partido_interno"]
	var r := ""
	if v.cerrada() != "":
		r = v.cerrada()
	elif not (k["cargos"] as Dictionary).has(cargo):
		r = "cargo_partido_invalido"
	elif String(v.st["partido"]) == "" or String(v.st["partido"]) == "propio":
		r = "sin_militancia"
	elif not interna_abierta(v):
		r = "fuera_de_plazo_interno"
	elif (String(v.st["partido_cargo"]) == cargo and int(v.st["t"]) < int(v.st["partido_cargo_hasta"])) or int(v.st["interna_t"]) == int(v.st["t"]):
		r = "ya_en_cargo_partido"
	elif (int(v.st["t"]) - int(v.st["militancia_t"])) / int(v.cat["semestres_por_anio"]) < int(k["cargos"][cargo]["antiguedad"]):
		r = "sin_antiguedad"
	elif float(v.st["apoyo_partido"]) < float(k["cargos"][cargo]["apoyo_min"]):
		r = "sin_apoyo_partido"
	return {"ok": r == "", "razon": r}


static func competir(v: CarreraVida, cargo: String) -> Dictionary:
	## Elección interna: votan los militantes (tu apoyo, tu red, tu reputación, un operador cercano y haber sido de la directiva).
	var req := requisitos(v, cargo)
	if not bool(req["ok"]):
		return req
	var k: Dictionary = v.cat["partido_interno"]
	var e: Dictionary = k["eleccion"]
	var x := float(e["base"]) + float(e["por_apoyo"]) * float(v.st["apoyo_partido"]) + float(e["por_red"]) * float(v.st["red"])
	x += float(e["por_reputacion"]) * float(v.st["reputacion"]) + float(e["operador"]) * float(CarreraRed.contacto(v, "operador").get("vinculo", 0.0)) / 100.0
	x += float(e["directiva_previa"]) if String(v.st["partido_cargo"]) == "directiva" else 0.0
	x = snappedf(clampf(x + (v.azar("interna_" + cargo) - 0.5) * float(e["ruido"]), 0.0, 100.0), 0.1)
	var gano := x >= float(e["meta"])
	v.st["interna_t"] = int(v.st["t"])
	if gano:
		v.st["partido_cargo"] = cargo
		v.st["partido_cargo_hasta"] = int(v.st["t"]) + int(k["periodo_semestres"])
		v.aplicar(k["cargos"][cargo]["efectos"])
		if cargo == "presidencia" or String(v.st["hitos"].get("lider", "")) == "":
			v.st["hitos"]["lider"] = cargo
	else:
		v.aplicar(k["perder"])
	v.cronica("interna_gana" if gano else "interna_pierde", cargo, str(x))
	v.anotar("v_interna", {"cargo": cargo})
	return {"ok": true, "gano": gano, "votos": x}


static func requisitos_fundar(v: CarreraVida) -> String:
	## Razón por la que aún no puede fundar su partido ("" si puede).
	var k: Dictionary = v.cat["partido_propio"]
	if v.cerrada() != "":
		return v.cerrada()
	if not (v.st["partido_propio"] as Dictionary).is_empty():
		return "ya_fundando"
	if v.edad() < int(k["edad_min"]) or float(v.st["red"]) < float(k["red_min"]) or float(v.st["reputacion"]) < float(k["reputacion_min"]) or float(v.st["ahorros"]) < float(k["costo"]):
		return "sin_requisitos_fundar"
	return ""


static func fundar(v: CarreraVida, nombre: String, sigla: String, orientacion: String) -> Dictionary:
	## Empieza a juntar firmas para tu partido (nombre, sigla y orientación tuyos); se inscribe al llegar a la meta de firmas.
	var r := requisitos_fundar(v)
	var k: Dictionary = v.cat["partido_propio"]
	var n := nombre.strip_edges().left(int(k["largo_nombre"]))
	var s := sigla.strip_edges().to_upper().left(int(k["largo_sigla"]))
	if r == "" and (n == "" or s == ""):
		r = "nombre_invalido"
	if r == "" and not (k["orientaciones"] as Dictionary).has(orientacion):
		r = "orientacion_invalida"
	if r != "":
		return {"ok": false, "razon": r}
	v.aplicar({"ahorros": -float(k["costo"])})
	v.st["partido_propio"] = {"nombre": n, "sigla": s, "orientacion": orientacion, "firmas": 0.0, "inscrito": false}
	v.cronica("fundando", n, s)
	v.anotar("v_fundar", {"nombre": nombre, "sigla": sigla, "orientacion": orientacion})
	return {"ok": true}


static func al_cerrar(v: CarreraVida, foco: String) -> void:
	## Cierre del semestre: firmas para tu partido (con tu red y, si es tu foco, mucho más) y piso de apoyo de la presidencia.
	var pc := String(v.st["partido_cargo"])
	if pc != "":
		var c: Dictionary = v.cat["partido_interno"]["cargos"].get(pc, {})
		v.st["apoyo_partido"] = maxf(float(v.st["apoyo_partido"]), float(c.get("piso_apoyo", 0.0)))
	if not fundando(v):
		return
	var k: Dictionary = v.cat["partido_propio"]
	var pp: Dictionary = v.st["partido_propio"]
	pp["firmas"] = float(pp["firmas"]) + float(k["firmas_por_red"]) * float(v.st["red"]) + (float(k["firmas_foco"]) if foco == "firmas" else 0.0)
	if float(pp["firmas"]) >= float(k["meta_firmas"]):
		pp["inscrito"] = true
		v.st["partido"] = "propio"
		v.st["apoyo_partido"] = 100.0
		v.st["militancia_t"] = int(v.st["t"])
		v.st["partido_cargo"] = "presidencia"
		v.st["partido_cargo_hasta"] = 1 << 30
		v.st["hitos"]["lider"] = "presidencia"
		v.st["hitos"]["fundador"] = true
		v.cronica("partido_inscrito", String(pp["nombre"]), String(pp["sigla"]))


static func al_iniciar_semestre(v: CarreraVida) -> void:
	## El cargo partidario dura hasta la siguiente elección interna: si no lo vuelves a ganar, lo pierdes.
	if String(v.st["partido_cargo"]) != "" and int(v.st["t"]) > int(v.st["partido_cargo_hasta"]):
		v.cronica("fin_cargo_partido", String(v.st["partido_cargo"]), "")
		v.st["partido_cargo"] = ""


static func nominacion(v: CarreraVida) -> float:
	## Cuánto baja el apoyo que necesitas para que tu partido te nomine por tu cargo en la directiva.
	return float(v.cat["partido_interno"]["cargos"].get(String(v.st["partido_cargo"]), {}).get("nominacion", 0.0))


static func bono_lista(v: CarreraVida) -> float:
	## Votos que suma a tu lista presidir tu partido.
	return float(v.cat["partido_interno"]["cargos"].get(String(v.st["partido_cargo"]), {}).get("lista", 0.0))
