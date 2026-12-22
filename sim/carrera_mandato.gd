class_name CarreraMandato
extends RefCounted
## Lo que pasa mientras ejerces un cargo del modo «Carrera desde cero» (§R15 fase 2): en el Congreso, una votación en sala cada
## semestre (con tu bancada, en contra o abstención: el partido y la opinión pública te lo cobran distinto), tu comisión y tu
## moción propia que puede llegar a ser ley; en el gobierno regional, el apoyo del consejo y tu proyecto emblemático, que se
## inaugura cuando completa su avance. El estado vive en `st.mandato`; las cifras, en data/carrera_vida.json › congreso y
## gobierno_regional. Todo con el azar sin estado de CarreraVida.

const CONGRESO := ["diputado", "senador"]


static func iniciar(v: CarreraVida, cargo: String) -> void:
	## Estado nuevo del mandato al asumir un cargo (comisión y moción en el Congreso; consejo y proyecto en el gobierno regional).
	if CONGRESO.has(cargo):
		v.st["mandato"] = {"comision": "", "mocion": 0.0}
	elif cargo == "gobernador":
		v.st["mandato"] = {"proyecto": "", "avance": 0.0, "consejo": float(v.cat["gobierno_regional"]["consejo_inicial"])}
	else:
		v.st["mandato"] = {}


static func en_congreso(v: CarreraVida) -> bool:
	## ¿Ejerce de diputado o senador?
	return CONGRESO.has(String(v.st["cargo"]))


static func foco(v: CarreraVida, f: Dictionary) -> void:
	## Consecuencias propias del foco del semestre (moción, proyecto regional, consejo); el consejo regional se enfría solo.
	var m: Dictionary = v.st["mandato"]
	if String(v.st["cargo"]) == "gobernador":
		var g: Dictionary = v.cat["gobierno_regional"]
		m["consejo"] = clampf(float(m["consejo"]) - float(g["consejo_decae"]), 0.0, 100.0)
	match String(f.get("mandato", "")):
		"mocion":
			_mocion(v, m)
		"proyecto":
			_proyecto(v, m)
		"consejo":
			m["consejo"] = clampf(float(m["consejo"]) + float(v.cat["gobierno_regional"]["consejo_foco"]), 0.0, 100.0)
		"agenda", "respaldo", "congreso":
			CarreraGobierno.foco(v, m, String(f["mandato"]))
		"convenio", "convenio_medio":
			CarreraAdp.foco(v, m, String(f["mandato"]))


static func _mocion(v: CarreraVida, m: Dictionary) -> void:
	var k: Dictionary = v.cat["congreso"]["mocion"]
	m["mocion"] = float(m["mocion"]) + float(k["avance"]) + (float(k["avance_comision"]) if String(m["comision"]) != "" else 0.0)
	if float(m["mocion"]) >= float(k["meta"]):
		m["mocion"] = 0.0
		v.aplicar(k["efectos"])
		v.st["leyes"].append({"comision": String(m["comision"]), "t": int(v.st["t"])})
		v.cronica("ley_propia", String(m["comision"]), String(v.st["cargo"]))


static func _proyecto(v: CarreraVida, m: Dictionary) -> void:
	var p := proyecto(v, String(m["proyecto"]))
	if p.is_empty():
		return
	var g: Dictionary = v.cat["gobierno_regional"]
	m["avance"] = float(m["avance"]) + float(g["avance_foco"]) + float(m["consejo"]) * float(g["avance_por_consejo"])
	if float(m["avance"]) >= float(p["avance"]):
		v.aplicar(p["efectos"])
		v.st["obras"].append(String(p["id"]))
		v.cronica("obra", String(p["id"]), v.region())
		m["proyecto"] = ""
		m["avance"] = 0.0


static func proyecto(v: CarreraVida, id: String) -> Dictionary:
	## Ficha de un proyecto regional ({} si no existe).
	for p in v.cat["gobierno_regional"]["proyectos"]:
		if String(p["id"]) == id:
			return p
	return {}


static func al_iniciar_semestre(v: CarreraVida) -> void:
	## En el Congreso, cada semestre llega a la sala un proyecto que hay que votar (primero los que aún no votaste).
	if not en_congreso(v) or v.terminada():
		return
	var votadas: Array = (v.st["votos"] as Array).map(func(x: Dictionary) -> String: return String(x["ley"]))
	var todas: Array = v.cat["congreso"]["votaciones"]
	var pendientes: Array = todas.filter(func(x: Dictionary) -> bool: return not votadas.has(String(x["id"])))
	if pendientes.is_empty():
		pendientes = todas
	v.st["votacion"] = String(pendientes[mini(int(v.azar("ley") * pendientes.size()), pendientes.size() - 1)]["id"])


static func ley(v: CarreraVida, id: String) -> Dictionary:
	## Ficha de una votación de sala ({} si no existe).
	for x in v.cat["congreso"]["votaciones"]:
		if String(x["id"]) == id:
			return x
	return {}


static func bancada(v: CarreraVida, id: String) -> String:
	## Cómo vota la bancada de tu partido ficticio («a_favor» o «en_contra»; "" si eres independiente o no hay ficha del partido).
	var info := v.info_partido(String(v.st["partido"]))
	var l := ley(v, id)
	if info.is_empty() or l.is_empty():
		return ""
	return "a_favor" if float(info["ideologia"].get(String(l["eje"]), 0.0)) * float(l["signo"]) >= 0.0 else "en_contra"


static func efectos_voto(v: CarreraVida, id: String, voto: String) -> Dictionary:
	## Lo que cuesta o rinde cada voto: apoyo del partido (seguir o no a la bancada), reputación (según lo popular del proyecto)
	## y gestión si el proyecto es de tu comisión.
	var k: Dictionary = v.cat["congreso"]["voto"]
	var l := ley(v, id)
	var ef := {}
	var b := bancada(v, id)
	if b != "":
		ef["apoyo_partido"] = float(k["bancada_a_favor"]) if voto == b else (float(k["abstencion_partido"]) if voto == "abstencion" else float(k["bancada_en_contra"]))
	var opinion := (float(l["popular"]) - 0.5) * 2.0
	if voto != "abstencion":
		ef["reputacion"] = opinion * float(k["reputacion_popular"]) * (1.0 if voto == "a_favor" else -1.0)
	if String(v.st["mandato"].get("comision", "")) == String(l["tema"]):
		ef["gestion"] = float(k["comision_gestion"])
	return ef


static func votar(v: CarreraVida, id: String, voto: String) -> Dictionary:
	## Vota el proyecto que está en sala. Votar contra tu bancada más de una vez te marca como díscolo (la bancada lo recuerda).
	if String(v.st["votacion"]) == "" or id != String(v.st["votacion"]):
		return {"ok": false, "razon": "sin_votacion"}
	if not (v.cat["congreso"]["votos_opciones"] as Array).has(voto):
		return {"ok": false, "razon": "voto_invalido"}
	var b := bancada(v, id)
	v.aplicar(efectos_voto(v, id, voto))
	if b != "" and voto != b and voto != "abstencion":
		v.st["discolo_n"] = int(v.st["discolo_n"]) + 1
		if int(v.st["discolo_n"]) >= int(v.cat["congreso"]["voto"]["discolo_umbral"]) and not (v.st["flags"] as Array).has("discolo"):
			v.st["flags"].append("discolo")
	v.st["votos"].append({"ley": id, "voto": voto, "bancada": b, "t": int(v.st["t"])})
	v.st["votacion"] = ""
	v.cronica("voto", id, voto)
	v.anotar("v_votar", {"ley": id, "voto": voto})
	return {"ok": true}


static func elegir_comision(v: CarreraVida, id: String) -> Dictionary:
	## Integra una comisión del Congreso (cambiarla reinicia tu moción).
	if not en_congreso(v):
		return {"ok": false, "razon": "no_aplica_cargo"}
	if not (v.cat["congreso"]["comisiones"] as Dictionary).has(id):
		return {"ok": false, "razon": "comision_invalida"}
	if String(v.st["mandato"]["comision"]) == id:
		return {"ok": false, "razon": "sin_cambio"}
	v.st["mandato"]["comision"] = id
	v.st["mandato"]["mocion"] = 0.0
	v.cronica("comision", id, String(v.st["cargo"]))
	v.anotar("v_comision", {"id": id})
	return {"ok": true}


static func elegir_proyecto(v: CarreraVida, id: String) -> Dictionary:
	## Elige el proyecto regional emblemático (cambiarlo pierde el avance).
	if String(v.st["cargo"]) != "gobernador":
		return {"ok": false, "razon": "no_aplica_cargo"}
	if proyecto(v, id).is_empty() or (v.st["obras"] as Array).has(id):
		return {"ok": false, "razon": "proyecto_invalido"}
	if String(v.st["mandato"]["proyecto"]) == id:
		return {"ok": false, "razon": "sin_cambio"}
	v.st["mandato"]["proyecto"] = id
	v.st["mandato"]["avance"] = 0.0
	v.cronica("proyecto", id, v.region())
	v.anotar("v_proyecto", {"id": id})
	return {"ok": true}
