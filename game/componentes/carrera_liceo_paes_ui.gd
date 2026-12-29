class_name CarreraLiceoPaesUI
extends RefCounted
## Centro de estudiantes y PAES de la «Carrera desde el liceo» (§R24): elección (rol, propuesta, gesto y resultado con barra de votos)
## y la PAES (electiva, una prueba por hoja con su avance «2 de 3», «Resolver según tu preparación» y, al final, los tres puntajes, el
## de postulación y las siete carreras con «Te alcanza» o «Te faltan N puntos»). Solo presentación (sim/carrera_liceo_paes.gd).


static func saltar(v: CarreraVida, id: String, paes: bool) -> Dictionary:
	## «Que responda otra persona» (−1); en la PAES, «Resolver según tu preparación» deja todas las que quedan a tu preparación.
	if not paes:
		return CarreraLiceoPaes.responder(v, id, -1)
	var r := {}
	for q in (v.st["liceo"]["paes"]["preguntas"] as Array).duplicate():
		if not (v.st["liceo"]["paes"]["resp"] as Dictionary).has(q):
			r = CarreraLiceoPaes.responder(v, String(q), -1)
	return r


# --- centro de estudiantes ---------------------------------------------------------------------------------------------------

static func ceal(p: PantallaCarrera) -> Array:
	var v := p.vida
	var L: Dictionary = v.st["liceo"]
	var rival := CarreraRed.nombre_persona(v, "rival")
	var hijos: Array = [Tema.etiqueta(CarreraLiceoUI.tx("ceal.titulo", v), 17, Tema.ORO, true)]
	if not (L["ceal"] as Dictionary).is_empty():
		return hijos + resultado(v, L["ceal"], rival)
	hijos.append(Tema.etiqueta(CarreraLiceoUI.tx("ceal.texto", v).replace("{rival}", rival), 13, Tema.TEXTO))
	if CarreraLiceo.pendiente(v) != "ceal":
		hijos.append(Tema.etiqueta(Idioma.t("Primero resuelve lo de este semestre y responde la pregunta en clase."), 12, Tema.TEXTO_SUAVE))
		return hijos
	var sel: Dictionary = p.ceal_sel
	for rol in CarreraLiceoPaes.ROLES:
		var clave := {"postular": "ceal.postular", "apoyar": "ceal.apoyar", "pasar": "ceal.pasar"}[rol] as String
		var accion := func() -> void:
			p.ceal_sel = {"rol": "postular", "propuesta": "", "gesto": ""}
			p.redibujar()
		if rol != "postular":
			accion = p.hacer.bind(func() -> Dictionary: return CarreraLiceoPaes.ceal(v, rol, "", ""))
		var b := CarreraLiceoUI.opcion([CarreraLiceoUI.tx(clave, v)], true, accion, Tema.ORO if String(sel.get("rol", "")) == rol else Tema.TEXTO)
		b.name = "Ceal_%s" % rol
		hijos.append(b)
	if String(sel.get("rol", "")) != "postular":
		return hijos
	var k: Dictionary = v.cat_liceo["ceal"]
	hijos.append(Tema.etiqueta(CarreraLiceoUI.tx("ceal.propuesta", v), 14, Tema.TEXTO, true))
	for pr in k["propuestas"]:
		var b := CarreraLiceoUI.opcion([CarreraLiceoUI.tx("ceal.prop." + pr, v), CarreraLiceoUI.tx("ceal.prop.%s.texto" % pr, v)], true, func() -> void:
			p.ceal_sel["propuesta"] = String(pr)
			p.redibujar(), Tema.ORO if String(sel.get("propuesta", "")) == pr else Tema.TEXTO)
		b.name = "Propuesta_%s" % pr
		hijos.append(b)
	hijos.append(Tema.etiqueta(CarreraLiceoUI.tx("ceal.gesto", v), 14, Tema.TEXTO, true))
	for g in k["gestos"]:
		var lineas := [CarreraLiceoUI.tx("ceal.gesto." + g, v).replace("{rival}", rival)]
		if not (k["gestos"][g].get("efectos", {}) as Dictionary).is_empty():
			lineas.append(CarreraLiceoUI.efectos(v, k["gestos"][g]["efectos"]))
		var b := CarreraLiceoUI.opcion(lineas, true, func() -> void:
			p.ceal_sel["gesto"] = String(g)
			p.redibujar(), Tema.ORO if String(sel.get("gesto", "")) == g else Tema.TEXTO)
		b.name = "Gesto_%s" % g
		hijos.append(b)
	var listo := String(sel.get("propuesta", "")) != "" and String(sel.get("gesto", "")) != ""
	if listo:
		hijos.append(Tema.etiqueta(CarreraTextos.tr_f("En los pasillos te dan cerca de %d %% de los votos.", [roundi(CarreraLiceoPaes.estimado(v, String(sel["propuesta"]), String(sel["gesto"])))]), 13, Tema.CREMA))
	var ir := Tema.boton(Idioma.t("Ir a la votación"), Tema.ORO if listo else Tema.PANEL, Tema.TINTA if listo else Tema.TEXTO_SUAVE, 15, 52)
	ir.name = "CealVotar"
	ir.disabled = not listo
	ir.pressed.connect(p.hacer.bind(func() -> Dictionary:
		var r := CarreraLiceoPaes.ceal(v, "postular", String(sel.get("propuesta", "")), String(sel.get("gesto", "")))
		if bool(r.get("ok", false)):
			p.ceal_sel = {}
		return r))
	hijos.append(ir)
	return hijos


static func resultado(v: CarreraVida, c: Dictionary, rival: String) -> Array:
	## Resultado: barra de votos (si encabezaste una lista) y lo que te dijo tu rival.
	var hijos: Array = []
	if String(c["rol"]) != "postular":
		hijos.append(Tema.etiqueta(CarreraLiceoUI.tx("ceal.cronica_apoya" if String(c["rol"]) == "apoyar" else "ceal.cronica_vota", v), 13, Tema.TEXTO))
		return hijos
	var votos := float(c["votos"])
	var gano := bool(c["gano"])
	var t := CarreraLiceoUI.tx("ceal.gana" if gano else "ceal.pierde", v).replace("{rival}", rival).replace("{votos}", CarreraTextos.votos(votos))
	hijos.append(Tema.etiqueta(t, 13, Tema.SUBE if gano else Tema.CREMA, true))
	var barra := FilasUI.chip_barra(votos, Tema.SUBE if gano else Tema.BAJA)
	barra.name = "BarraVotos"
	barra.custom_minimum_size.y = 14
	hijos.append(barra)
	return hijos


# --- PAES --------------------------------------------------------------------------------------------------------------------

const NOMBRES := {"lectora": "paes.lectora", "m1": "paes.m1"}


static func nombre_prueba(v: CarreraVida, prueba: String) -> String:
	if prueba == "electiva":
		return CarreraLiceoUI.tx("paes." + String(v.st["liceo"]["paes"].get("electiva", "historia")), v)
	return CarreraLiceoUI.tx(String(NOMBRES[prueba]), v)


static func paes(p: PantallaCarrera) -> Array:
	var v := p.vida
	var paes: Dictionary = v.st["liceo"]["paes"]
	var hijos: Array = [Tema.etiqueta(CarreraLiceoUI.tx("paes.titulo", v), 17, Tema.ORO, true)]
	if paes.has("postulacion"):
		return hijos + puntajes(p)
	if not paes.has("preguntas"):
		hijos.append(Tema.etiqueta(CarreraLiceoUI.tx("paes.texto", v), 13, Tema.TEXTO))
		if CarreraLiceo.pendiente(v) != "paes":
			hijos.append(Tema.etiqueta(Idioma.t("Primero resuelve lo que te pasó este semestre."), 12, Tema.TEXTO_SUAVE))
			return hijos
		hijos.append(Tema.etiqueta(CarreraLiceoUI.tx("paes.electiva", v), 14, Tema.TEXTO, true))
		for e in CarreraLiceoPaes.ELECTIVAS:
			var b := CarreraLiceoUI.opcion([CarreraLiceoUI.tx("paes." + e, v)], true, p.hacer.bind(func() -> Dictionary: return CarreraLiceoPaes.rendir(v, e)))
			b.name = "Electiva_%s" % e
			hijos.append(b)
		return hijos
	var u: Dictionary = v.st["liceo"]["ultima"]
	if (paes["preguntas"] as Array).has(String(u.get("id", ""))) and int(u["idx"]) >= 0:
		hijos.append_array(CarreraLiceoUI.explicacion(v, p.datos))
	for id in paes["preguntas"]:
		if (paes["resp"] as Dictionary).has(id):
			continue
		var prueba := CarreraLiceoPaes.prueba_de(v, String(id))
		var de_prueba: Array = (paes["preguntas"] as Array).filter(func(q: String) -> bool: return CarreraLiceoPaes.prueba_de(v, q) == prueba)
		var titulo := "%s · %s" % [nombre_prueba(v, prueba), CarreraTextos.tr_f("%d de %d", [de_prueba.find(id) + 1, de_prueba.size()])]
		return hijos + CarreraLiceoUI.pregunta(p, String(id), titulo)
	return hijos


static func puntajes(p: PantallaCarrera) -> Array:
	## Los tres puntajes, el de postulación y las siete carreras con su corte.
	var v := p.vida
	var paes: Dictionary = v.st["liceo"]["paes"]
	var hijos: Array = [Tema.etiqueta(CarreraLiceoUI.tx("paes.resultado", v), 14, Tema.TEXTO, true)]
	for k in CarreraLiceoPaes.PRUEBAS:
		var h := HBoxContainer.new()
		var et := Tema.etiqueta(nombre_prueba(v, k), 13, Tema.CREMA)
		et.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		h.add_child(et)
		h.add_child(Tema.etiqueta_corta(str(int(paes["pruebas"][k])), 15, Tema.ORO, true))
		hijos.append(h)
	var post := Tema.etiqueta(CarreraLiceoUI.tx("paes.postulacion", v).replace("{puntaje}", str(int(paes["postulacion"]))), 16, Tema.ORO, true)
	post.name = "PaesPostulacion"
	hijos.append(post)
	if not CarreraLiceoPaes.minimo_ok(v):
		hijos.append(Tema.etiqueta(CarreraLiceoUI.tx("paes.minimo", v), 12, Tema.BAJA_TEXTO))
	for c in v.cat_liceo["paes"]["cortes"]:
		var falta := CarreraLiceoPaes.falta_corte(v, String(c))
		var ok := falta == 0 and CarreraLiceoPaes.minimo_ok(v)
		var h := HBoxContainer.new()
		h.add_theme_constant_override("separation", 6)
		h.add_child(Icono.crear("star", Tema.SUBE, 16.0, true) if ok else Icono.crear("dot", Tema.TEXTO_SUAVE, 16.0))
		var et := Tema.etiqueta(CarreraTextos.nombre_carrera(v, String(c)), 12, Tema.TEXTO)
		et.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		h.add_child(et)
		var estado := CarreraLiceoUI.tx("paes.alcanza", v) if ok else (CarreraLiceoUI.tx("paes.no_alcanza", v).replace("{n}", str(falta)) if falta > 0 else Idioma.t("Falta el mínimo"))
		h.add_child(Tema.etiqueta_corta(estado, 12, Tema.SUBE if ok else Tema.TEXTO_SUAVE, true))
		hijos.append(h)
	hijos.append(Tema.etiqueta(CarreraLiceoUI.tx("paes.puertas", v), 12, Tema.TEXTO_SUAVE))
	hijos.append(FilasUI.nota(CarreraLiceoUI.tx("paes.nota", v)))
	hijos.append(CarreraLiceoUI.fuentes(p.datos, v.cat_liceo["paes"]["fuentes"]))
	return hijos
