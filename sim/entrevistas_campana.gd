class_name EntrevistasCampana
extends RefCounted
## §R11 (revisión del 22-dic-2026): entrevistas de campaña con variedad y consecuencia. En ciertas semanas de la primera vuelta llega
## una entrevista: un medio (matinal, diario, radio regional, podcast, noticiero, transmisión en vivo) y un tema (pensiones, seguridad,
## un dicho antiguo, el rival, costo de la vida, regiones, financiamiento, agua), elegidos con la semilla y la campaña sin repetir tema.
## Cada respuesta tiene un estilo que el medio premia o castiga, y algunas son apuestas que pueden volverse en contra. Lo que dejan son
## puntos de voto hasta la elección (huella). Cifras en data/leyes.json › entrevistas_campana. Funciones puras sobre el motor: las usa
## CampanaDecisiones, que maneja la decisión pendiente, el guardado (entrada «ext» del módulo «cmpd») y el replay.

const TIPO := "entrevista"


static func cfg(m: MotorTurno) -> Dictionary:
	## Sección entrevistas_campana de leyes.json ({} si no está: no hay entrevistas).
	return m.catalogo_leyes.get("entrevistas_campana", {})


static func toca(m: MotorTurno, hechos: Dictionary) -> bool:
	## ¿Corresponde una entrevista esta semana (o quedó una atrasada)? Solo en la primera vuelta de la campaña.
	var c := cfg(m)
	if c.is_empty() or m.estado.etapa != "campana" or m.estado.ronda_electoral != 1:
		return false
	for s in c["semanas"]:
		if m.estado.turno_actual >= int(s) and not hechos.has(_clave(m, int(s))):
			return true
	return false


static func _clave(m: MotorTurno, semana: int) -> String:
	return "entrevista_%d_%d" % [m.estado.ciclo, semana]


static func pendiente_nueva(m: MotorTurno, hechos: Dictionary, desde: int) -> Dictionary:
	## Arma la entrevista que toca y la marca en `hechos`: {tipo, region:"", desde, id:"", medio, tema}. El tema no se repite en la campaña.
	var c := cfg(m)
	var sem := 0
	for s in c["semanas"]:
		if m.estado.turno_actual >= int(s) and not hechos.has(_clave(m, int(s))):
			sem = int(s)
			break
	hechos[_clave(m, sem)] = true
	var usados: Array = []
	for k in hechos:
		if String(k).begins_with("tema_%d_" % m.estado.ciclo):
			usados.append(String(k).trim_prefix("tema_%d_" % m.estado.ciclo))
	var temas: Array = (c["temas"] as Array).filter(func(t: Dictionary) -> bool: return not usados.has(String(t["id"])))
	if temas.is_empty():
		temas = c["temas"]
	var h := Huella.fnv32("%d:%d:%d:entrevista" % [m.estado.semilla, m.estado.ciclo, sem])
	var tema: Dictionary = temas[h % temas.size()]
	var medio: Dictionary = c["medios"][(h / 7) % (c["medios"] as Array).size()]
	hechos["tema_%d_%s" % [m.estado.ciclo, String(tema["id"])]] = true
	return {"tipo": TIPO, "region": "", "desde": desde, "id": "", "medio": String(medio["id"]), "tema": String(tema["id"])}


static func opciones(m: MotorTurno, p: Dictionary) -> Array:
	## Respuestas de la entrevista pendiente con su huella ajustada al medio (premio o castigo al estilo) y su riesgo: lo que resuelve
	## CampanaDecisiones._resolver ({texto, efectos, huella[, riesgo, huella_mal], vista}).
	var c := cfg(m)
	var medio := Datos.por_id(c["medios"], String(p.get("medio", "")))
	var tema := Datos.por_id(c["temas"], String(p.get("tema", "")))
	var res: Array = []
	for o in tema.get("opciones", []):
		var hu := float(o["huella"])
		if hu > 0.0:
			hu *= float((medio.get("estilos", {}) as Dictionary).get(String(o["estilo"]), 1.0))
		var r := {"texto": String(o["texto"]), "efectos": (o["efectos"] as Array).duplicate(true), "huella": snappedf(hu, 0.01)}
		if o.has("riesgo"):
			r["riesgo_inverso"] = clampf(float(o["riesgo"]) * float(medio.get("riesgo", 1.0)), 0.0, 1.0)
			r["huella_mal"] = float(o["huella_mal"])
		var vista: Array = (o["efectos"] as Array).duplicate(true)
		vista.append({"ind": "aprobacion", "delta": hu})  # en pantalla, lo que deja para la elección se ve como aprobación (flechas, sin cifras)
		r["vista"] = vista
		res.append(r)
	return res


static func evento(m: MotorTurno, p: Dictionary, rival: String) -> Dictionary:
	## Título (el medio y lo que premia) y descripción (la pregunta, con el nombre del rival si va); las opciones las arma quien llama.
	var c := cfg(m)
	return {"titulo": String(Datos.por_id(c["medios"], String(p["medio"])).get("titulo", "")),
			"descripcion": String(Datos.por_id(c["temas"], String(p["tema"])).get("pregunta", "")).replace("{rival}", rival)}
