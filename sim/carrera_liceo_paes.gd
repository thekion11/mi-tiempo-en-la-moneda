class_name CarreraLiceoPaes
extends RefCounted
## Preguntas, centro de estudiantes y PAES de la «Carrera desde el liceo» (§R24, data/carrera_liceo.json): pregunta en clase por semestre
## (a lo más dos por área, para que queden en la PAES; ninguna se repite en una vida), elección del centro de estudiantes contra tu futuro
## rival de generación, la PAES (Lectora, Matemática 1 y una electiva, tres preguntas cada una; saltar resuelve según tu preparación),
## el puntaje para postular y, ya con 18, la PAES como requisito de la universidad (mínimo, corte de la carrera y vigencia) y el foco
## «Preparar la PAES otra vez». Puntajes y cortes ilustrativos; la escala de 100 a 1.000 y el mínimo de 458 son los reales.

const PRUEBAS := ["lectora", "m1", "electiva"]
const ELECTIVAS := {"historia": ["historia", "ciudadania"], "ciencias": ["ciencias"]}
const ROLES := ["postular", "apoyar", "pasar"]


static func pregunta(v: CarreraVida, id: String) -> Dictionary:
	## Ficha de una pregunta ({} si no existe).
	return Datos.por_id(v.cat_liceo["preguntas"], id)


static func _usos(uso: String) -> Array:
	return [uso, "ambas"]


static func _sacar(v: CarreraVida, areas: Array, uso: String, clave: String, excluir: Array = []) -> String:
	## Una pregunta no usada de esas áreas y ese uso, elegida con el azar del semestre ("" si no queda ninguna).
	var L: Dictionary = v.st["liceo"]
	var eleg: Array = []
	for q in v.cat_liceo["preguntas"]:
		var area := String(q["area"])
		if not areas.has(area) or not _usos(uso).has(String(q["uso"])) or q.has("lectura"):
			continue
		if (L["preguntas"] as Array).has(String(q["id"])) or excluir.has(String(q["id"])):
			continue
		if uso == "clase" and int(L["areas"].get(area, 0)) >= int(v.cat_liceo["clase_max_por_area"]):
			continue
		eleg.append(String(q["id"]))
	if eleg.is_empty():
		return ""
	return String(eleg[mini(int(CarreraLiceo.azar(v, clave) * eleg.size()), eleg.size() - 1)])


static func sortear_clase(v: CarreraVida) -> String:
	## La pregunta en clase del semestre (de matemática, historia, ciencias o ciudadanía); queda usada para el resto de la vida.
	var areas: Array = ["matematica", "historia", "ciencias", "ciudadania"]
	var id := _sacar(v, areas, "clase", "pregunta")
	if id != "":
		var L: Dictionary = v.st["liceo"]
		L["preguntas"].append(id)
		var area := String(pregunta(v, id)["area"])
		L["areas"][area] = int(L["areas"].get(area, 0)) + 1
	return id


static func responder(v: CarreraVida, id: String, idx: int) -> Dictionary:
	## Responde la pregunta en clase o una de la PAES con la opción `idx` (−1: que responda otra persona / resolver según tu preparación).
	if not CarreraLiceo.en_liceo(v):
		return {"ok": false, "razon": "sin_decision"}
	var L: Dictionary = v.st["liceo"]
	var q := pregunta(v, id)
	if q.is_empty() or idx < -1 or idx >= (q["opciones"] as Array).size():
		return {"ok": false, "razon": "opcion_invalida"}
	var paes: Dictionary = L["paes"]
	if id == String(L["pregunta"]):
		var n: Dictionary = v.cat_liceo["notas"]
		L["extra"] = float(L["extra"]) + (float(n["saltar"]) if idx < 0 else (float(n["correcta"]) if idx == int(q["correcta"]) else float(n["incorrecta"])))
		L["pregunta"] = ""
	elif (paes.get("preguntas", []) as Array).has(id) and not (paes["resp"] as Dictionary).has(id):
		paes["resp"][id] = idx
		if (paes["resp"] as Dictionary).size() >= (paes["preguntas"] as Array).size():
			_resolver(v)
	else:
		return {"ok": false, "razon": "sin_decision"}
	L["ultima"] = {"id": id, "idx": idx, "sem": int(L["sem"])}
	v.anotar("v_liceo_respuesta", {"pregunta": id, "idx": idx})
	return {"ok": true}


# --- centro de estudiantes ---------------------------------------------------------------------------------------------

static func fuerza(v: CarreraVida, propuesta: String, gesto: String) -> float:
	## Fuerza de tu lista: base + Voz + Barrio + lo que suma tu propuesta + lo que suma el último día de campaña.
	var k: Dictionary = v.cat_liceo["ceal"]
	var f := float(k["base"]) + float(k["por_voz"]) * CarreraLiceo.cualidad(v, "voz") + float(k["por_barrio"]) * CarreraLiceo.cualidad(v, "barrio")
	var p: Dictionary = k["propuestas"].get(propuesta, {})
	f += float(p.get("puntos", 0.0))
	for c in [["por_barrio_sobre", "barrio"], ["por_caracter_sobre", "caracter"]]:
		if p.has(c[0]) and CarreraLiceo.cualidad(v, String(c[1])) > float(p[c[0]][0]):
			f += float(p[c[0]][1])
	var g: Dictionary = k["gestos"].get(gesto, {})
	f += float(g.get("puntos", 0.0))
	if g.has("puntos_por_voz_sobre"):
		f += float(g["puntos_por_voz_sobre"][1]) if CarreraLiceo.cualidad(v, "voz") > float(g["puntos_por_voz_sobre"][0]) else float(g["si_no"])
	return f


static func votos(v: CarreraVida, diferencia: float) -> float:
	## Porcentaje de votos que se muestra: 50 + 0,8 × diferencia de fuerza, entre 12 y 88.
	var c: Dictionary = v.cat_liceo["ceal"]["votos"]
	return clampf(float(c["centro"]) + float(c["por_diferencia"]) * diferencia, float(c["min"]), float(c["max"]))


static func estimado(v: CarreraVida, propuesta: String, gesto: String) -> float:
	## Lo que dicen los pasillos antes de votar: tus votos contra un rival promedio.
	return votos(v, fuerza(v, propuesta, gesto) - float(v.cat_liceo["ceal"]["rival"]))


static func ceal(v: CarreraVida, rol: String, propuesta: String, gesto: String) -> Dictionary:
	## Elección del centro de estudiantes: encabezas una lista (con propuesta y gesto), apoyas a otra o solo votas.
	var L: Dictionary = v.st["liceo"]
	var k: Dictionary = v.cat_liceo["ceal"]
	if CarreraLiceo.pendiente(v) != "ceal" or String(L["evento"]) != "" or String(L["pregunta"]) != "":
		return {"ok": false, "razon": "sin_decision"}
	if not ROLES.has(rol) or (rol == "postular" and not ((k["propuestas"] as Dictionary).has(propuesta) and (k["gestos"] as Dictionary).has(gesto))):
		return {"ok": false, "razon": "opcion_invalida"}
	if rol != "postular":
		propuesta = ""
		gesto = ""
	var res := {"rol": rol, "propuesta": propuesta, "gesto": gesto}
	if rol == "postular":
		CarreraLiceo.sumar(v, k["gestos"][gesto].get("efectos", {}))
		var rival := float(k["rival"]) + (CarreraLiceo.azar(v, "ceal") - 0.5) * 2.0 * float(k["ruido"])
		var f := fuerza(v, propuesta, gesto)
		res["votos"] = snappedf(votos(v, f - rival), 0.1)
		res["gano"] = f > rival
		var r: Dictionary = k["gana"] if bool(res["gano"]) else k["pierde"]
		CarreraLiceo.sumar(v, _numeros(r))
		if bool(res["gano"]):
			CarreraLiceo.sumar(v, k["propuestas"][propuesta].get("despues", {}))
		if not (v.st["flags"] as Array).has(String(r["flag"])):
			v.st["flags"].append(String(r["flag"]))
	else:
		CarreraLiceo.sumar(v, k["apoya" if rol == "apoyar" else "vota"])
	L["ceal"] = res
	var tipo: String = {"postular": "gana" if bool(res.get("gano", false)) else "pierde", "apoyar": "apoya"}.get(rol, "vota")
	CarreraLiceo.cronica(v, "liceo_ceal", tipo, str(res.get("votos", 0.0)), rol == "postular")
	v.anotar("v_liceo_ceal", {"rol": rol, "propuesta": propuesta, "gesto": gesto})
	return {"ok": true}


static func _numeros(d: Dictionary) -> Dictionary:
	var out := {}
	for k in d:
		if d[k] is float or d[k] is int:
			out[k] = d[k]
	return out


# --- PAES ----------------------------------------------------------------------------------------------------------------

static func rendir(v: CarreraVida, electiva: String) -> Dictionary:
	## Empieza la PAES con su electiva («historia» o «ciencias»): un texto de Lectora con sus tres preguntas, tres de Matemática 1 y tres de la electiva.
	var L: Dictionary = v.st["liceo"]
	if CarreraLiceo.pendiente(v) != "paes" or (L["paes"] as Dictionary).has("preguntas"):
		return {"ok": false, "razon": "sin_decision"}
	if not ELECTIVAS.has(electiva):
		return {"ok": false, "razon": "opcion_invalida"}
	var n := int(v.cat_liceo["paes"]["preguntas_por_prueba"])
	var lecturas: Array = (v.cat_liceo["lecturas"] as Dictionary).keys()
	lecturas.sort()
	var lec := String(lecturas[mini(int(CarreraLiceo.azar(v, "lectura") * lecturas.size()), lecturas.size() - 1)])
	var ids: Array = []
	for q in v.cat_liceo["preguntas"]:
		if String(q.get("lectura", "")) == lec and ids.size() < n:
			ids.append(String(q["id"]))
	for p in [["m1", ["matematica"]], ["electiva", ELECTIVAS[electiva]]]:
		for i in n:
			var id := _sacar(v, p[1], "paes", "%s|%d" % [p[0], i], ids)
			if id != "":
				ids.append(id)
	L["preguntas"].append_array(ids)
	L["paes"] = {"electiva": electiva, "lectura": lec, "preguntas": ids, "resp": {}}
	v.anotar("v_paes", {"electiva": electiva})
	return {"ok": true}


static func prueba_de(v: CarreraVida, id: String) -> String:
	## A qué prueba de la PAES pertenece una pregunta (lectora, m1 o electiva).
	var q := pregunta(v, id)
	return "lectora" if q.has("lectura") else ("m1" if String(q.get("area", "")) == "matematica" else "electiva")


static func preparacion(v: CarreraVida) -> float:
	## Preparación para la PAES (0,10 a 1): notas, Estudio, preuniversitario (hasta dos semestres) y tipo de liceo.
	var k: Dictionary = v.cat_liceo["paes"]
	var pr: Dictionary = k["preparacion"]
	var L: Dictionary = v.st["liceo"]
	var n: Dictionary = v.cat_liceo["notas"]
	var x := float(pr["notas"]) * (CarreraLiceo.promedio(v) - float(n["aprobar"])) / (float(n["maxima"]) - float(n["aprobar"]))
	x += float(pr["estudio"]) * CarreraLiceo.cualidad(v, "estudio") / float(v.cat_liceo["cualidades"]["max"])
	x += float(pr["preu"]) * mini(int(L["preu"]), int(pr["preu_max"])) + float(v.cat_liceo["tipos"].get(String(L["tipo"]), {}).get("paes", 0.0))
	return clampf(x, float(k["suelo"]), float(pr["tope"]))


static func puntaje(v: CarreraVida, aciertos: float, prep: float) -> int:
	## Puntaje de una prueba: 100 + 900 × (0,42 × aciertos/3 + 0,58 × preparación), de 100 a 1.000.
	var k: Dictionary = v.cat_liceo["paes"]
	var x := float(k["min"]) + (float(k["max"]) - float(k["min"])) * (float(k["peso_aciertos"]) * aciertos / float(k["preguntas_por_prueba"]) + float(k["peso_preparacion"]) * prep)
	return roundi(clampf(x, float(k["min"]), float(k["max"])))


static func nem(v: CarreraVida) -> float:
	## Tus notas en la escala de postulación: 4,0 vale 458 y 7,0 vale 1.000.
	var p: Dictionary = v.cat_liceo["paes"]["postulacion"]
	var t := (CarreraLiceo.promedio(v) - float(p["nota_min"])) / (float(v.cat_liceo["notas"]["maxima"]) - float(p["nota_min"]))
	return clampf(lerpf(float(p["nem_min"]), float(p["nem_max"]), t), float(p["nem_min"]), float(p["nem_max"]))


static func _postulacion(v: CarreraVida, pruebas: Dictionary) -> int:
	var p: Dictionary = v.cat_liceo["paes"]["postulacion"]
	var s := 0.0
	for k in PRUEBAS:
		s += float(pruebas[k])
	return roundi(float(p["notas"]) * nem(v) + float(p["paes"]) * s / PRUEBAS.size())


static func _resolver(v: CarreraVida) -> void:
	## Con las nueve respuestas: aciertos por prueba (saltar vale tu preparación, con algo de azar), puntajes y puntaje para postular.
	var paes: Dictionary = v.st["liceo"]["paes"]
	var prep := preparacion(v)
	var ac := {"lectora": 0.0, "m1": 0.0, "electiva": 0.0}
	for id in paes["preguntas"]:
		var idx := int(paes["resp"][id])
		var x := 0.0
		if idx < 0:
			x = clampf(prep + (CarreraLiceo.azar(v, "saltar|" + String(id)) - 0.5) * float(v.cat_liceo["paes"]["ruido_saltar"]), 0.0, 1.0)
		elif idx == int(pregunta(v, String(id))["correcta"]):
			x = 1.0
		ac[prueba_de(v, String(id))] = float(ac[prueba_de(v, String(id))]) + x
	var pruebas := {}
	for k in PRUEBAS:
		pruebas[k] = puntaje(v, float(ac[k]), prep)
	paes["prep"] = prep
	paes["aciertos"] = ac
	paes["pruebas"] = pruebas
	paes["nem"] = roundi(nem(v))
	paes["postulacion"] = _postulacion(v, pruebas)
	paes["t"] = 0
	paes["intentos"] = 1
	CarreraLiceo.cronica(v, "liceo_paes", str(int(paes["postulacion"])), "")


# --- con 18 años: la universidad ---------------------------------------------------------------------------------------------

static func minimo_ok(v: CarreraVida) -> bool:
	## ¿Alcanza para postular a una universidad? Promedio de 458 entre Lectora y Matemática 1, o promedio de notas de 6,5 o más.
	var paes: Dictionary = v.st["liceo"]["paes"]
	if not paes.has("pruebas"):
		return false
	var k: Dictionary = v.cat_liceo["paes"]
	return (float(paes["pruebas"]["lectora"]) + float(paes["pruebas"]["m1"])) / 2.0 >= float(k["minimo_universidad"]) or CarreraLiceo.promedio(v) >= float(k["notas_excepcion"])


static func falta_corte(v: CarreraVida, carrera: String) -> int:
	## Puntos que faltan para el corte de esa carrera (0 si alcanza o si no tiene corte).
	var c: Dictionary = v.cat_liceo["paes"]["cortes"]
	return maxi(int(c.get(carrera, 0)) - int(v.st["liceo"]["paes"].get("postulacion", 0)), 0)


static func vigente(v: CarreraVida) -> bool:
	## ¿El puntaje sigue vigente? Dura cuatro semestres desde que lo rendiste.
	var paes: Dictionary = v.st["liceo"]["paes"]
	return paes.has("postulacion") and int(v.st["t"]) - int(paes["t"]) < int(v.cat_liceo["paes"]["vigencia_semestres"])


static func requisito_estudiar(v: CarreraVida, carrera: String, institucion: String) -> String:
	## Razón por la que la PAES no deja entrar a esa carrera en la universidad ("" si puede, o si la vida empezó a los 18).
	if not CarreraLiceo.desde_liceo(v) or CarreraLiceo.en_liceo(v) or institucion != "universidad":
		return ""
	if not vigente(v):
		return "paes_faltante"
	if not minimo_ok(v):
		return "paes_minimo"
	return "paes_corte" if falta_corte(v, carrera) > 0 else ""


static func focos_adulto(v: CarreraVida, base: Dictionary) -> Dictionary:
	## Con 18 o más, si la vida empezó en el liceo y no estás estudiando: el foco «Preparar la PAES otra vez».
	var seg: Dictionary = v.cat_liceo.get("paes", {}).get("segunda", {}) if CarreraLiceo.desde_liceo(v) else {}
	if seg.is_empty() or CarreraLiceo.en_liceo(v) or v.estudiando() or int(v.st["t"]) < int(seg["desde_t"]):
		return base
	var out := base.duplicate()
	var tx: Dictionary = v.cat_liceo["textos"]
	out[String(seg["foco"])] = {"nombre": tx["paes.otra_vez"], "texto": tx["paes.otra_vez.texto"], "efectos": seg["efectos"], "rasgo": ""}
	return out


static func al_cerrar_adulto(v: CarreraVida, foco: String) -> void:
	## Al cerrar un semestre con «Preparar la PAES otra vez»: la rindes de nuevo (según tu preparación) y te quedas con el mejor puntaje.
	if not CarreraLiceo.desde_liceo(v) or CarreraLiceo.en_liceo(v) or foco != String(v.cat_liceo["paes"]["segunda"]["foco"]):
		return
	var paes: Dictionary = v.st["liceo"]["paes"]
	var k: Dictionary = v.cat_liceo["paes"]
	var prep := clampf(float(paes.get("prep", k["suelo"])) + float(k["segunda"]["preparacion"]) * int(paes.get("intentos", 1)), float(k["suelo"]), float(k["preparacion"]["tope"]))
	var pruebas := {}
	for p in PRUEBAS:
		var ac := clampf(prep + (v.azar("paes|" + p) - 0.5) * float(k["ruido_saltar"]), 0.0, 1.0) * float(k["preguntas_por_prueba"])
		pruebas[p] = puntaje(v, ac, prep)
	var nueva := _postulacion(v, pruebas)
	paes["intentos"] = int(paes.get("intentos", 1)) + 1
	paes["t"] = int(v.st["t"]) + 1
	if nueva > int(paes.get("postulacion", 0)):
		paes["mejorada"] = paes.has("postulacion")
		paes["pruebas"] = pruebas
		paes["postulacion"] = nueva
	v.cronica("paes_otra_vez", str(nueva), str(int(paes["postulacion"])))
