class_name NocheTextos
extends RefCounted
## Textos de La Moneda de noche (NocheMoneda) para la interfaz: quién aparece (familia, jefe de gabinete o ministro, con su cara), la
## escena con sus marcadores llenos, lo que anticipa cada respuesta, lo que contesta el personaje, la información que trae y las
## secuelas. Sale de data/lineas_personajes.json › noche (en el idioma del juego: FichasPersonajes.lineas). Solo presentación.
## Si la partida viene de la Carrera, la familia es la de esa vida (NocheFamilia): su nombre, su papel («Tu hija», «Tu amigo de siempre»)
## y una cara propia según su género y su edad.

const _NADA := {}
## Caras de la familia de siempre (personajes ficticios; RostroRasgos `retrato`).
const RETRATOS := {
	"pareja": {"retrato": {"fem": true, "pelo": "ondulado castaño", "edad": "adulta", "ropa": "sueter"}},
	"hijo": {"retrato": {"fem": false, "pelo": "despeinado negro", "edad": "joven", "ropa": "sueter"}},
	"madre": {"retrato": {"fem": true, "pelo": "tomate canoso", "edad": "mayor", "lentes": "redondos"}},
}
const EDAD_ADULTA := 18  # hasta esta edad, la hija o el hijo que viene de la Carrera lleva cara de niña, niño o adolescente (solo dibujo)


static func _l() -> Dictionary:
	return FichasPersonajes.lineas().get("noche", _NADA)


static func nombre_rol(m: MotorTurno, rol: String) -> String:
	## Nombre de un miembro de la familia o del jefe de gabinete («Andrea»). "" si esa persona no existe en esta partida.
	if rol == "asesor":
		return String(Elenco.de("jefe_gabinete")["nombre"]).get_slice(" ", 0)
	if NocheFamilia.de(m).is_empty():
		return String(_l().get("nombres", _NADA).get(rol, ""))
	return String(NocheFamilia.persona(m, rol).get("nombre", ""))


static func papel(m: MotorTurno, rol: String) -> String:
	## «Tu pareja», «Tu hijo» o «Tu hija», «Tu madre», «Tu amiga de siempre», «Jefe de Gabinete».
	var fem := bool(NocheFamilia.persona(m, rol).get("fem", false))
	var k := rol
	if rol == "hijo" and fem:
		k = "hija"
	elif rol == "amistad":
		k = "amiga" if fem else "amigo"
	return String(_l().get("papeles", _NADA).get(k, ""))


static func _retrato(m: MotorTurno, rol: String) -> Dictionary:
	## Pistas de la cara de un familiar: la de siempre o, si viene de la Carrera, según su género y su edad de hoy.
	var p := NocheFamilia.persona(m, rol)
	if p.is_empty():
		return RETRATOS.get(rol, _NADA)
	var r := {"fem": bool(p["fem"]), "ropa": "sueter", "accesorio": ""}
	match rol:
		"madre":
			r.merge({"edad": "mayor", "canas": true})
		"hijo":
			var edad := NocheFamilia.edad_hijo(m, m.eventos.semana_abs(), m.mod.noche.cfg())
			if edad < EDAD_ADULTA:
				r.merge({"edad": "joven", "barba": "no", "lentes": "", "forma": "mofletuda", "ojos": "grandes", "nariz": "boton", "cejas": "finas"})
			else:
				r["edad"] = edad
			var pa := NocheFamilia.persona(m, "pareja")
			if not pa.is_empty():  # se parecen: el mismo tono de piel que tu pareja
				r["piel"] = RostroRasgos.calcular("noche_pareja_" + String(pa["nombre"]), _retrato(m, "pareja"), 0)["piel"]
		_:
			r["edad"] = "adulta"
	return {"retrato": r}


static func persona(m: MotorTurno, pj: String) -> Dictionary:
	## Quién es el protagonista: {tipo (familia|asesor|ministro), id, nombre, cargo, rol, pistas}.
	if NocheFamilia.ORDEN.has(pj):
		var nom := nombre_rol(m, pj)
		return {"tipo": "familia", "id": "noche_" + pj if NocheFamilia.de(m).is_empty() else "noche_%s_%s" % [pj, nom], "nombre": nom,
			"cargo": papel(m, pj), "rol": "", "pistas": _retrato(m, pj)}
	if pj == "asesor":
		var f := Elenco.de("jefe_gabinete")
		return {"tipo": "asesor", "id": "", "nombre": String(f["nombre"]), "cargo": papel(m, "asesor"), "rol": "jefe_gabinete", "pistas": {}}
	var fi := m.mod.profundidad.ficha(pj)
	var slot := m.gabinete.slot_de(pj)
	var cart := String(m.catalogo_ministros.get(slot, _NADA).get("cartera", fi.get("cargo", "")))
	return {"tipo": "ministro", "id": pj, "nombre": String(fi.get("nombre", pj)), "cargo": Idioma.t(cart), "rol": LineasPersonajes.rol_de(fi), "pistas": {}}


static func cara(m: MotorTurno, pj: String, escala: int, encuadre: String) -> PersonajePixel:
	## Retrato de pixel del protagonista (los ministros con su ánimo de la partida).
	var p := persona(m, pj)
	var c := FichaPersonaje.cara(String(p["id"]), String(p["nombre"]), String(p["rol"]), escala, encuadre, p["pistas"])
	if String(p["tipo"]) == "familia":
		var x := m.mod.noche.cercania(pj)
		var u: Dictionary = m.mod.noche.cfg().get("familia", _NADA)
		c.emocion("contento" if x >= float(u.get("cerca", 75.0)) else ("preocupado" if x <= float(u.get("lejos", 25.0)) + 15.0 else "neutral"))
	elif String(p["tipo"]) == "asesor":
		c.emocion("preocupado" if m.mod.noche.confianza() <= float(m.mod.noche.cfg()["asesor"]["bajo"]) + 10.0 else "neutral")
	return c


static func _vals(m: MotorTurno, pj: String) -> Dictionary:
	var p := persona(m, pj)
	var v := {"pareja": nombre_rol(m, "pareja"), "hijo": nombre_rol(m, "hijo"), "madre": nombre_rol(m, "madre"), "asesor": nombre_rol(m, "asesor"),
		"nombre": p["nombre"], "cargo": p["cargo"], "familiar": p["nombre"] if String(p["tipo"]) == "familia" else ""}
	var nm := m.mod.nemesis
	v["rival"] = String(nm.ficha()["nombre"]) if nm.activo() else Idioma.t("tu rival")
	return v


static func llenar(t: String, v: Dictionary) -> String:
	for k in v:
		t = t.replace("{%s}" % String(k), String(v[k]))
	return t


static func escena(m: MotorTurno, esc: String, pj: String) -> Dictionary:
	## {titulo, texto, ops: [texto], pistas: [[texto, color]]} con los nombres de la partida.
	var e: Dictionary = _l().get("escenas", _NADA).get(esc, _NADA)
	var v := _vals(m, pj)
	var ops: Array[String] = []
	for o in e.get("op", []):
		ops.append(llenar(String(o), v))
	var pistas: Array = []
	var cfg_ops: Array = m.mod.noche.escena(esc).get("op", [])
	for o in cfg_ops:
		pistas.append(pista(m, o, pj))
	return {"titulo": llenar(String(e.get("titulo", esc)), v), "texto": llenar(String(e.get("texto", "")), v), "ops": ops, "pistas": pistas}


static func respuesta(m: MotorTurno, esc: String, idx: int, pj: String, info: Dictionary) -> String:
	## Lo que contesta el personaje (con la información que trajo, si la hay).
	var e: Dictionary = _l().get("escenas", _NADA).get(esc, _NADA)
	var res: Array = e.get("res", [])
	var v := _vals(m, pj)
	v["info"] = info_texto(m, info)
	return llenar(String(res[idx]) if idx < res.size() else "", v)


static func pista(m: MotorTurno, op: Dictionary, pj: String) -> String:
	## Qué anticipa una respuesta, en pocas palabras («Acerca a Andrea · Te desvela · Se recordará»).
	var t: Array[String] = []
	if op.has("cerca"):
		t.append((Idioma.t("Acerca a %s") if float(op["cerca"]) > 0.0 else Idioma.t("Aleja a %s")) % nombre_rol(m, pj))
	if op.has("hecho"):
		var h: Dictionary = m.catalogo_leyes["personajes_profundidad"]["hechos"].get(String(op["hecho"]), _NADA)
		var l := float(h.get("lealtad", 0.0))
		t.append(Idioma.t("Sube su lealtad") if l > 0.0 else (Idioma.t("Baja su lealtad") if l < 0.0 else Idioma.t("Su lealtad no cambia")))
		if float(h.get("ambicion", 0.0)) > 0.0:
			t.append(Idioma.t("Alimenta su ambición"))
	if op.has("conf"):
		t.append(Idioma.t("Más confianza del jefe de gabinete") if float(op["conf"]) > 0.0 else Idioma.t("Menos confianza del jefe de gabinete"))
	if bool(op.get("asesor_fuera", false)):
		t.append(Idioma.t("Se va unas semanas"))
	if op.has("info"):
		t.append(Idioma.t("Te cuenta algo"))
	if op.has("desvelo"):
		t.append(Idioma.t("Te desvela") if float(op["desvelo"]) > 0.0 else Idioma.t("Descansas"))
	if op.has("capital"):
		t.append(Idioma.t("Capital %s") % Tema.dec_signo(float(op["capital"])))
	if op.has("aprob"):
		t.append(Idioma.t("Aprobación %s") % Tema.dec_signo(float(op["aprob"])))
	if bool(op.get("sale", false)):
		t.append(Idioma.t("Deja el gabinete"))
	if op.has("secuela") or op.has("sigue"):
		t.append(Idioma.t("Se recordará"))
	return " · ".join(t)


static func info_texto(m: MotorTurno, info: Dictionary) -> String:
	## La información en una frase («Quien más duda de ti es …»); "" si no hay.
	if info.is_empty():
		return ""
	var l := _l()
	var k := String(info["k"])
	var v := {"v": str(info.get("v", "")), "tema": TextosPrensa.tema(String(info.get("tema", ""))).to_lower()}
	if info.has("id") and k in ["lealtad_baja", "filtrador"]:
		var p := persona(m, String(info["id"]))
		v["nombre"] = p["nombre"]
		v["cargo"] = p["cargo"]
	if k == "rival":
		v["rival"] = String(m.mod.nemesis.ficha()["nombre"])
		v["nivel"] = String(l.get("niveles", _NADA).get(String(info.get("nivel", "")), ""))
	if k == "faccion":
		v["faccion"] = m.mod.facc.nombre(int(info["i"]))
	return llenar(String(l.get("info", _NADA).get(k, "")), v)


static func secuela(m: MotorTurno, x: Dictionary) -> String:
	## Texto de una secuela resuelta ({k, pj}).
	var pj := String(x.get("pj", ""))
	return llenar(String(_l().get("secuelas", _NADA).get(String(x["k"]), "")), {"nombre": persona(m, pj)["nombre"] if pj != "" else ""})


static func linea_asistente(m: MotorTurno) -> Dictionary:
	## Una línea para la asistente de la semana: la secuela que se resolvió hoy o quién te busca esta noche ({} si nada).
	var n := m.mod.noche
	if not n.activo():
		return {}
	var sec := n.secuelas_semana()
	if not sec.is_empty():
		return Elenco.linea("jefe_gabinete", secuela(m, sec[-1]))
	var of := n.oferta()
	if of.is_empty():
		return {}
	return Elenco.linea("jefe_gabinete", Idioma.t("Esta noche te busca %s. Toca la pastilla «Noche» del mapa: es opcional.") % persona(m, String(of["pj"]))["nombre"])
