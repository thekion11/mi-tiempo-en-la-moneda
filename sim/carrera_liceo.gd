class_name CarreraLiceo
extends RefCounted
## «Carrera desde el liceo» (§R24, diseño de Mario del 23-dic-2026, «la carrera politica debe empezar incluso siendo menor de edad y que
## deciciones al estilo bet life te den puntajes y un pasado, poder responder preguntas, garduarte, dar la paes»): etapa previa optativa
## del modo «Carrera desde cero». Empiezas a los 14 con tres escenas de infancia y ocho semestres de liceo (situación con tres opciones,
## pregunta en clase y foco), la elección del centro de estudiantes y la PAES (CarreraLiceoPaes), la graduación y, a los 18, la Carrera
## de siempre con lo que llevas (cuatro puntajes convertidos y marcas que abren ecos de adulto). Es una etapa previa, no edades negativas:
## `st.t` sigue en 0 al cumplir 18; el liceo vive en `st.liceo` y `st.etapa`. Azar propio con Huella.fnv32 (`semilla|liceo|sem|clave`),
## porque CarreraVida.azar usa `st.t`, que aquí no avanza. Cifras y textos en data/carrera_liceo.json (ilustrativos; personas ficticias).

const CUALIDADES := ["estudio", "voz", "barrio", "caracter"]
const GRADUACION := ["discurso", "gracias", "foto"]


static func iniciar(v: CarreraVida, cat_liceo: Dictionary) -> void:
	## Vida que parte a los 14: estado del liceo con las cualidades de partida (más las del origen familiar); el tipo de liceo se elige después.
	v.cat_liceo = cat_liceo if not cat_liceo.is_empty() else Datos.leer_json("res://data/carrera_liceo.json")
	var k: Dictionary = v.cat_liceo
	v.inicio["desde"] = "liceo"
	var cual := {}
	for c in CUALIDADES:
		cual[c] = float(k["cualidades"]["inicio"][c]) + float(k["origenes"].get(String(v.inicio["origen"]), {}).get(c, 0.0))
	v.st["bienestar"] = float(k["cualidades"]["bienestar"])
	v.st["etapa"] = "liceo"
	v.st["liceo"] = {"tipo": "", "fase": "tipo", "inf": 0, "sem": 0, "cual": cual, "notas": [], "extra": 0.0, "preu": 0, "vistos": [],
		"preguntas": [], "areas": {}, "evento": "", "pregunta": "", "ultima": {}, "ceal": {}, "paes": {}, "focos": {}, "grad": -1}


static func desde_liceo(v: CarreraVida) -> bool:
	## ¿La vida empezó en el liceo (aunque ya tenga 18)?
	return v.st.has("liceo")


static func en_liceo(v: CarreraVida) -> bool:
	## ¿La vida está todavía en la etapa del liceo (menor de 18)?
	return String(v.st.get("etapa", "")) == "liceo"


static func azar(v: CarreraVida, clave: String) -> float:
	## Número en [0, 1) fijo para esta semilla, este semestre del liceo y esta clave.
	return float(Huella.fnv32("%d|liceo|%d|%s" % [v.semilla, int(v.st["liceo"]["sem"]), clave])) / CarreraVida.ESCALA_AZAR


static func curso(v: CarreraVida) -> int:
	## Curso de enseñanza media (1 a 4).
	return mini(int(v.st["liceo"]["sem"]), int(v.cat_liceo["semestres"]) - 1) / int(v.cat["semestres_por_anio"]) + 1


static func edad(v: CarreraVida) -> int:
	## Edad durante el liceo (14 a 17; la infancia tiene la edad de su escena).
	var L: Dictionary = v.st["liceo"]
	if String(L["fase"]) == "infancia":
		return int(v.cat_liceo["infancia"][int(L["inf"])]["cuando"]["edad"])
	return int(v.cat_liceo["edad_inicio"]) + mini(int(L["sem"]), int(v.cat_liceo["semestres"]) - 1) / int(v.cat["semestres_por_anio"])


static func cualidad(v: CarreraVida, c: String) -> float:
	## Valor actual de una cualidad (estudio, voz, barrio o carácter), 0..100.
	return float(v.st["liceo"]["cual"][c])


static func sumar(v: CarreraVida, ef: Dictionary) -> void:
	## Efectos del liceo: cualidades con el freno suave (desde 70 lo que ganas vale la mitad), nota del semestre, bienestar y ahorros.
	var cfg: Dictionary = v.cat_liceo["cualidades"]
	var L: Dictionary = v.st["liceo"]
	var resto := {}
	for k in ef:
		var x := float(ef[k])
		if CUALIDADES.has(String(k)):
			var cur := float(L["cual"][k])
			if x > 0.0:
				var bajo := clampf(float(cfg["suave_desde"]) - cur, 0.0, x)
				x = bajo + (x - bajo) * float(cfg["suave_factor"])
			L["cual"][k] = clampf(cur + x, float(cfg["min"]), float(cfg["max"]))
		elif String(k) == "nota":
			L["extra"] = float(L["extra"]) + x
		else:
			resto[k] = x
	if not resto.is_empty():
		v.aplicar(resto)


static func cronica(v: CarreraVida, k: String, a: String, b: String, marca: bool = false) -> void:
	## Hecho del liceo en «Tu historia», con su edad («e»): el capítulo «Antes de los 18».
	var h := {"t": 0, "k": k, "a": a, "b": b, "e": edad(v)}
	if marca:
		h["m"] = true
	v.st["historia"].append(h)


static func pendiente(v: CarreraVida) -> String:
	## Lo que falta decidir antes de cerrar el semestre: tipo, infancia, evento, pregunta, ceal, paes o graduacion ("" si nada).
	var L: Dictionary = v.st["liceo"]
	var fase := String(L["fase"])
	if fase != "semestre":
		return fase if fase != "fin" else ""
	if String(L["evento"]) != "":
		return "evento"
	if String(L["pregunta"]) != "":
		return "pregunta"
	if int(L["sem"]) == int(v.cat_liceo["ceal"]["semestre"]) and (L["ceal"] as Dictionary).is_empty():
		return "ceal"
	if int(L["sem"]) == int(v.cat_liceo["paes"]["semestre"]) and not (L["paes"] as Dictionary).has("postulacion"):
		return "paes"
	return ""


static func _no(r: String) -> Dictionary:
	return {"ok": false, "razon": r}


static func _razon_pendiente(p: String) -> String:
	return "pregunta_pendiente" if p == "pregunta" or p == "paes" else "decision_pendiente"


# --- acciones ----------------------------------------------------------------------------------------------------------

static func elegir_tipo(v: CarreraVida, tipo: String) -> Dictionary:
	## Tipo de liceo («ch» científico-humanista o «tp» técnico-profesional); abre la primera escena de la infancia.
	if not en_liceo(v) or String(v.st["liceo"]["fase"]) != "tipo":
		return _no("sin_decision")
	if not (v.cat_liceo["tipos"] as Dictionary).has(tipo):
		return _no("opcion_invalida")
	v.st["liceo"]["tipo"] = tipo
	v.st["liceo"]["fase"] = "infancia"
	v.anotar("v_liceo_inicio", {"tipo_liceo": tipo})  # «tipo» es la clave del tipo de entrada
	return {"ok": true}


static func escena(v: CarreraVida) -> Dictionary:
	## La escena pendiente: una de la infancia o la situación del semestre ({} si no hay).
	var L: Dictionary = v.st["liceo"]
	if String(L["fase"]) == "infancia":
		return v.cat_liceo["infancia"][int(L["inf"])]
	return Datos.por_id(v.cat_liceo["eventos"], String(L["evento"])) if String(L["evento"]) != "" else {}


static func decidir(v: CarreraVida, id: String, idx: int) -> Dictionary:
	## Elige la opción `idx` de la escena de infancia o de la situación del semestre: efectos, marca y crónica.
	var e := escena(v)
	if not en_liceo(v) or e.is_empty() or String(e["id"]) != id:
		return _no("sin_decision")
	if idx < 0 or idx >= (e["opciones"] as Array).size():
		return _no("opcion_invalida")
	var o: Dictionary = e["opciones"][idx]
	var L: Dictionary = v.st["liceo"]
	var infancia := String(L["fase"]) == "infancia"
	sumar(v, o["efectos"])
	if o.has("flag") and not (v.st["flags"] as Array).has(String(o["flag"])):
		v.st["flags"].append(String(o["flag"]))
	cronica(v, "liceo_inf" if infancia else "liceo_ev", id, str(idx), o.has("flag"))
	v.anotar("v_liceo_decision", {"evento": id, "idx": idx})
	if infancia:
		L["inf"] = int(L["inf"]) + 1
		if int(L["inf"]) >= (v.cat_liceo["infancia"] as Array).size():
			L["fase"] = "semestre"
			_abrir_semestre(v)
	else:
		L["evento"] = ""
	return {"ok": true}


static func focos(v: CarreraVida) -> Dictionary:
	## Focos del semestre en el liceo (el preuniversitario, desde su curso mínimo).
	var out := {}
	for k in v.cat_liceo["focos"]:
		if curso(v) >= int(v.cat_liceo["focos"][k].get("curso_min", 0)):
			out[k] = v.cat_liceo["focos"][k]
	return out


static func cerrar_semestre(v: CarreraVida, foco: String) -> Dictionary:
	## Cierra el semestre con su foco: efectos, nota del semestre (libreta), reforzamiento de verano y el semestre siguiente o la graduación.
	if not en_liceo(v):
		return _no("sin_decision")
	var p := pendiente(v)
	if p != "":
		return _no(_razon_pendiente(p))
	var fv := focos(v)
	if not fv.has(foco):
		return _no("foco_invalido")
	var f: Dictionary = fv[foco]
	var L: Dictionary = v.st["liceo"]
	sumar(v, f["efectos"])
	L["preu"] = int(L["preu"]) + int(f.get("preu", 0))
	if String(f.get("rasgo", "")) != "":
		L["focos"][String(f["rasgo"])] = int(L["focos"].get(String(f["rasgo"]), 0)) + 1
	var n: Dictionary = v.cat_liceo["notas"]
	var nota := float(n["base"]) + float(n["por_estudio"]) * (cualidad(v, "estudio") - float(n["centro"])) + float(L["extra"])
	nota += (float(n["foco_estudiar"]) if foco == "estudiar" else 0.0) + (azar(v, "nota") - 0.5) * float(n["ruido"])
	if float(v.st["bienestar"]) < float(v.cat["bienestar_bajo"]):
		nota += float(n["bienestar_bajo"])
	L["notas"].append(snappedf(clampf(nota, float(n["minima"]), float(n["maxima"])), 0.1))
	L["extra"] = 0.0
	var spa := int(v.cat["semestres_por_anio"])
	if (L["notas"] as Array).size() % spa == 0 and _promedio((L["notas"] as Array).slice(-spa)) < float(n["aprobar"]):
		sumar(v, v.cat_liceo["reforzamiento"])
		cronica(v, "liceo_refuerzo", str(curso(v)), "")
	v.anotar("v_liceo_semestre", {"foco": foco})
	L["sem"] = int(L["sem"]) + 1
	if int(L["sem"]) >= int(v.cat_liceo["semestres"]):
		L["fase"] = "graduacion"
	else:
		_abrir_semestre(v)
	return {"ok": true}


static func _abrir_semestre(v: CarreraVida) -> void:
	## Sortea la situación del semestre y, si corresponde, la pregunta en clase.
	var L: Dictionary = v.st["liceo"]
	var eleg: Array = []
	for e in v.cat_liceo["eventos"]:
		var c: Dictionary = e["cuando"]
		if (L["vistos"] as Array).has(String(e["id"])) or curso(v) < int(c.get("curso_min", 0)) or curso(v) > int(c.get("curso_max", int(v.cat_liceo["semestres"]))):
			continue
		if cualidad(v, "estudio") < float(c.get("estudio_min", 0.0)):
			continue
		eleg.append(String(e["id"]))
	if not eleg.is_empty():
		L["evento"] = String(eleg[mini(int(azar(v, "evento") * eleg.size()), eleg.size() - 1)])
		L["vistos"].append(L["evento"])
	if not (v.cat_liceo["clase_sin_pregunta"] as Array).has(int(L["sem"])):
		L["pregunta"] = CarreraLiceoPaes.sortear_clase(v)


static func _promedio(notas: Array) -> float:
	if notas.is_empty():
		return 0.0
	var s := 0.0
	for x in notas:
		s += float(x)
	return snappedf(s / notas.size(), 0.1)


static func promedio(v: CarreraVida) -> float:
	## Promedio de notas del liceo (con un decimal; 0 si aún no hay notas).
	return _promedio(v.st["liceo"]["notas"])


static func graduar(v: CarreraVida, idx: int) -> Dictionary:
	## La graduación (cómo la cierras: discurso, gracias o foto) y el paso a los 18: conversiones, focos, contactos y la Carrera de siempre.
	if not en_liceo(v) or String(v.st["liceo"]["fase"]) != "graduacion":
		return _no("sin_decision")
	if idx < 0 or idx >= GRADUACION.size():
		return _no("opcion_invalida")
	var L: Dictionary = v.st["liceo"]
	L["grad"] = idx
	cronica(v, "liceo_grad", GRADUACION[idx], "")
	L["fase"] = "fin"
	var a: Dictionary = v.cat_liceo["a_los_18"]
	var llevas := conversiones(v)
	v.aplicar({"reputacion": llevas["reputacion"], "red": llevas["red"], "ahorros": llevas["ahorros"]})
	v.st["bienestar"] = clampf(float(v.st["bienestar"]), float(a["bienestar"]["min"]), float(a["bienestar"]["max"]))
	v.st["aguante"] = float(llevas["aguante"])
	L["nota_estudios"] = float(llevas["nota_estudios"])
	for r in L["focos"]:
		var n := roundi(int(L["focos"][r]) * float(a["focos_factor"]))
		if n > 0:
			v.st["focos"][r] = int(v.st["focos"].get(r, 0)) + n
	v.st["etapa"] = "adulto"
	v.cronica("inicio", String(v.inicio["region"]), String(v.inicio["origen"]))
	if bool(L["ceal"].get("gano", false)):
		CarreraRed.agregar(v, String(v.cat_liceo["ceal"]["gana"]["contacto_a_los_18"]))
	v.anotar("v_graduar", {"idx": idx})
	return {"ok": true}


static func conversiones(v: CarreraVida) -> Dictionary:
	## Lo que te llevas a los 18 desde tus cuatro puntajes (reputación, red, ahorros, nota en la educación superior y aguante).
	var a: Dictionary = v.cat_liceo["a_los_18"]
	var out := {}
	for k in ["reputacion", "red", "nota_estudios"]:
		var c: Dictionary = a[k]
		out[k] = clampf((cualidad(v, String(c["de"])) - float(c["centro"])) * float(c["por"]), float(c["min"]), float(c["max"]))
	var ag: Dictionary = a["aguante"]
	out["aguante"] = clampf((cualidad(v, String(ag["de"])) - float(ag["desde"])) * float(ag["por"]), 0.0, float(ag["max"]))
	out["ahorros"] = float(v.cat_liceo["tipos"].get(String(v.st["liceo"]["tipo"]), {}).get("ahorros", 0.0))
	return out


# --- enganches con la vida adulta (no cambian nada en una vida que empezó a los 18) -------------------------------------

static func nota_adulta(v: CarreraVida, inst: Dictionary) -> float:
	## Ajuste de las notas de la educación superior que dejó el liceo (Estudio; liceo técnico en carreras técnicas).
	if not desde_liceo(v) or en_liceo(v):
		return 0.0
	var L: Dictionary = v.st["liceo"]
	var x := float(L.get("nota_estudios", 0.0))
	if String(inst.get("nivel", "")) == "tecnico":
		x += float(v.cat_liceo["tipos"].get(String(L["tipo"]), {}).get("nota_tecnica", 0.0))
	return x


static func al_afiliar(v: CarreraVida) -> void:
	## Si estuviste en una juventud política, tu primera afiliación parte con apoyo del partido.
	if not desde_liceo(v) or String(v.st["partido"]) == "" or bool(v.st["liceo"].get("afiliado", false)):
		return
	v.st["liceo"]["afiliado"] = true
	if (v.st["flags"] as Array).has("liceo_juventud"):
		v.st["apoyo_partido"] = float(v.cat_liceo["a_los_18"]["juventud"]["apoyo_al_afiliarse"])


static func al_resumen(v: CarreraVida, r: Dictionary) -> void:
	## Claves del resumen de la vida para los logros del liceo (solo si la vida empezó en el liceo).
	if not desde_liceo(v):
		return
	var L: Dictionary = v.st["liceo"]
	var flags: Array = v.st["flags"]
	r["desde_liceo"] = true
	r["liceo_ceal"] = flags.has(String(v.cat_liceo["ceal"]["gana"]["flag"]))
	r["liceo_ceal_postulo"] = String(L["ceal"].get("rol", "")) == "postular"
	r["paes"] = int(L["paes"].get("postulacion", 0))
	r["paes_mejorada"] = bool(L["paes"].get("mejorada", false))
	r["flags"] = flags.duplicate()
