class_name EncuestasTextos
extends RefCounted
## §R10 (evaluación del 22-dic-2026, «Redes y encuestas: 56/100»): voz de las encuestadoras y de la prensa ante sus cifras.
## Cada encuestadora ficticia trae quién la encarga, su sesgo conocido (calza con su efecto de casa) y su fama; cada tema, su
## pregunta; y cada medio lee la última encuesta según su estilo. Textos en data/encuestas_textos.json (fuera de la huella).

const RUTA := "res://data/encuestas_textos.json"
const QUIETO := 0.05  # bajo este cambio (en puntos) la lectura es «sin cambios»

static var _datos: Dictionary = {}


static func datos() -> Dictionary:
	if _datos.is_empty():
		var d: Variant = Datos.leer_json(RUTA) if FileAccess.file_exists(RUTA) else null
		_datos = d if d is Dictionary else {"encuestadoras": {}, "preguntas": {}, "lecturas": {}}
	return _datos


static func ficha(id: String) -> Array[String]:
	## Líneas de la tarjeta: quién la encarga, su sesgo y su fama (vacío si no hay ficha).
	var f: Dictionary = (datos()["encuestadoras"] as Dictionary).get(id, {})
	var res: Array[String] = []
	if f.is_empty():
		return res
	res.append(Idioma.t("Quién la encarga: %s") % Idioma.t(String(f["encarga"])))
	res.append(Idioma.t("Sesgo conocido: %s") % Idioma.t(String(f["sesgo"])))
	res.append(Idioma.t(String(f["fama"])))
	return res


static func lecturas(motor: MotorTurno) -> Control:
	## Tarjeta «Cómo lee la prensa» la encuesta más reciente y la pregunta de cada tema; null sin encuestas.
	var enc := motor.mod.prensa.encuestas
	var pub: Array = enc.publicadas()
	if pub.is_empty():
		return null
	var x: Dictionary = pub[pub.size() - 1]
	var serie: Array = enc.de(String(x["enc"]))
	var d := float(x["aprob"]) - (float(serie[serie.size() - 2]["aprob"]) if serie.size() > 1 else float(x["aprob"]))
	var dir := "igual" if absf(d) < QUIETO else ("sube" if d > 0.0 else "baja")
	var v := FilasUI.col(6)
	v.add_child(Tema.etiqueta(Idioma.t("CÓMO LEE LA PRENSA LA ÚLTIMA ENCUESTA (%s)") % String(TextosPrensa.encuestadora(String(x["enc"])).get("nombre", "")).to_upper(), 10, Tema.ORO, true))
	var lect: Dictionary = datos()["lecturas"]
	for m in motor.catalogo_leyes["prensa"]["medios"]:
		var t := String((lect.get(String(m["estilo"]), {}) as Dictionary).get(dir, ""))
		if t != "":
			v.add_child(Tema.etiqueta("%s: «%s»" % [TextosPrensa.nombre_medio(String(m["id"])), Idioma.t(t)], 11, Tema.TEXTO_SUAVE, false, 600))
	var preg: Dictionary = datos()["preguntas"]
	if not preg.is_empty():
		v.add_child(Tema.etiqueta(Idioma.t("LAS PREGUNTAS"), 10, Tema.ORO, true))
		for k in preg:
			v.add_child(Tema.etiqueta("%s: %s" % [Idioma.t("Aprobación") if k == "aprobacion" else TextosPrensa.tema(String(k)), Idioma.t(String(preg[k]))], 11, Tema.TEXTO_SUAVE, false, 600))
	return FilasUI.tarjeta(v)
