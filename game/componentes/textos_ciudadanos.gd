class_name TextosCiudadanos
extends RefCounted
## Frases de las cartas a La Moneda (§VC): qué dice cada respuesta posible, qué pasó y cómo se resume. Solo arma texto con los datos de
## VozCiudadana; no decide nada.

const PALABRA := {"baja": "Ya nadie te cree la fecha.", "media": "Te escuchan, pero anotan.", "alta": "Si lo dices tú, se espera sentado."}
const AREAS := {"medioambiente": "medio ambiente", "obras": "obras públicas", "transportes": "transportes", "salud": "salud", "energia": "energía", "educacion": "educación",
		"seguridad": "seguridad", "economia": "economía"}
const RECHAZO := {"concejo": "El concejo municipal votó por otro nombre.", "metro": "El directorio de Metro prefirió otro nombre.", "ministerio": "El ministerio dejó el nombre del plano."}
const DECIDE := {"concejo": "Tú propones y decide el concejo municipal.", "metro": "Tú propones y decide el directorio de Metro.", "ministerio": "Decide tu ministerio: casi siempre te hará caso."}


static func _d(m: MotorTurno, x: Dictionary) -> Dictionary:
	return m.mod.ciudadanos.ficha(String(x["t"]), String(x["id"]))


static func medio(d: Dictionary) -> String:
	## Nombre del medio que pregunta.
	return TextosPrensa.nombre_medio(String(d["medio"]))


static func color_medio(m: MotorTurno, d: Dictionary) -> Color:
	## El color del micrófono de quien pregunta.
	return PortadaMedio.acento(String(m.mod.prensa.medio(String(d["medio"])).get("estilo", ""))) if d.has("medio") else DibujoCarta.ROJO


static func region(m: MotorTurno, id: String) -> String:
	return Idioma.t(NombreRegion.de_id(m.regiones.catalogo, id, true))


static func categoria(id: String) -> String:
	return Idioma.t(String(AREAS.get(id, id)))


static func quedan(n: int) -> String:
	return Idioma.t("Última semana para responder") if n <= 1 else Idioma.t("Quedan %d semanas para responder") % n


static func con_nombre(t: String) -> String:
	## Texto traducido con tu apellido donde los datos dicen {jugador}.
	var partes := Animo.nombre_jugador().split(" ", false)
	return Idioma.t(t).replace("{jugador}", partes[partes.size() - 1] if not partes.is_empty() else Idioma.t("en Ejercicio"))


static func aviso(x: Dictionary) -> String:
	## Línea de la asistente para algo que espera respuesta.
	var d: Dictionary = x["datos"]
	if String(x["t"]) == "contingencias":
		return Idioma.t("%s quiere saber qué opinas: «%s».") % [medio(d), Idioma.t(String(d["titulo"]))]
	if int(x["quedan"]) <= 1:
		return Idioma.t("Vence la carta de %s, de %s.") % [Idioma.t(String(d["firma"])), d["comuna"]]
	return Idioma.t("Llegó una carta de %s: %s.") % [d["comuna"], Idioma.t(String(d["firma"]))]


static func efectos(m: MotorTurno, d: Dictionary, ef: Dictionary) -> Array:
	## Los efectos de una respuesta como fichas de CartaOpcion: hacia dónde va la región, el país, la caja, tu capital y cada sector.
	var res: Array = []
	for par in [["regional", ""], ["nacional", "El país"], ["fiscal", "Fiscal"], ["capital", "Capital"]]:
		var v := float(ef.get(par[0], 0.0))
		if v != 0.0:
			res.append({"ind": region(m, String(d["region"])) if String(par[0]) == "regional" else String(par[1]), "delta": signf(v) * (3.0 if absf(v) >= 1.2 else 1.0)})
	for sec in ef.get("sectores", {}):
		var v := float(ef["sectores"][sec])
		res.append({"ind": SectoresCadena.nombre(m, String(sec)), "delta": signf(v) * (3.0 if absf(v) >= 1.5 else 1.0)})
	return res


static func opciones(m: MotorTurno, x: Dictionary) -> Array[Dictionary]:
	## Las respuestas posibles de una carta abierta: [{accion, b, texto, efectos, nota?, riesgo?}].
	var d: Dictionary = x["datos"]
	var r: Dictionary = m.mod.ciudadanos.cfg()["reglas"]
	var res: Array[Dictionary] = []
	var pon := func(accion: String, b: String, texto: String, ef: Dictionary, nota: String = "", riesgo: bool = false) -> void:
		var o := {"accion": accion, "b": b, "texto": texto, "efectos": efectos(m, d, ef)}
		if nota != "":
			o["nota"] = nota
		if riesgo:
			o["riesgo"] = true
		res.append(o)
	match String(x["t"]):
		"concretas":
			var ex: Dictionary = r["exigencias"]
			pon.call("resolver", "", Idioma.t("Resolver ahora"), ex["resolver"]["efectos"], Idioma.t("1 movimiento y algo de caja."))
			pon.call("comprometer", "", Idioma.t("Comprometerte"), ex["comprometer"]["efectos"], Idioma.t("Gratis hoy. Tienes %d semanas para jugar una carta de %s, nacional o dirigida a esa región; si no, se nota.") % [int(ex["comprometer"]["plazo_semanas"]), categoria(String(d["categoria"]))])
			pon.call("derivar", "", Idioma.t("Derivar al municipio"), {}, Idioma.t("Bien si le toca al municipio. Mal si te tocaba a ti."), true)
			pon.call("explicar", "", Idioma.t("Decir que no, y por qué"), ex["explicar"]["efectos"], Idioma.t("Cuesta un poco, pero tu palabra sube."))
		"ambiguas":
			if not bool(x["av"]):
				pon.call("averiguar", "", Idioma.t("Averiguar primero"), {}, Idioma.t("1 movimiento. Te cuentan lo que la carta no dice."))
			for k in (d["opciones"] as Array).size():
				var nota := "" if bool(x["av"]) else Idioma.t("Sin averiguar, puede faltar una parte de la historia.")
				pon.call("elegir", str(k), Idioma.t(String(d["opciones"][k]["texto"])), d["opciones"][k]["efectos"], nota, not bool(x["av"]))
		"nombres":
			for k in (d["opciones"] as Array).size():
				pon.call("nombrar", str(k), con_nombre(String(d["opciones"][k]["texto"])), d["opciones"][k]["efectos"], Idioma.t(String(d["opciones"][k]["propone"])))
			pon.call("votar", "", Idioma.t("Que voten los vecinos"), r["nombres"]["votar"]["efectos"], Idioma.t("1 movimiento. Gana el nombre con más apoyo en la zona, y se respeta."))
		_:
			for p in ["favor", "contra", "matiz"]:
				var ef: Dictionary = (d["posturas"][p]["efectos"] as Dictionary).duplicate(true)
				var juez: bool = String(d["tipo"]) == "tribunales" and p != "matiz"
				if juez:
					ef["capital"] = float(ef.get("capital", 0.0)) + float(r["contingencias"]["tribunales_opinar"]["efectos"]["capital"])
				pon.call("opinar", p, Idioma.t(String(d["posturas"][p]["texto"])), ef, Idioma.t("El caso está en tribunales.") if juez else "", juez)
			pon.call("opinar", "no_corresponde", Idioma.t("«No me corresponde opinar»"), r["contingencias"]["no_corresponde"][d["tipo"]]["efectos"], Idioma.t("Prudente si el caso está en tribunales. En lo demás, suena a evasiva."))
	return res


static func resultado(m: MotorTurno, x: Dictionary, res: Dictionary) -> Array[String]:
	## Las frases que siguen a tu respuesta.
	var d: Dictionary = x["datos"]
	var out: Array[String] = [resumen(m, {"t": x["t"], "id": x["id"], "r": res["r"], "k": res["k"], "nombre": res["nombre"]}, false)]
	if bool(res["ciegas"]):
		out.append(Idioma.t("Decidiste sin preguntar, y faltaba una parte de la historia.") + " " + Idioma.t(String(d["fondo"])))
	if bool(res.get("cambio", false)):
		out.append(Idioma.t("La vez anterior dijiste lo contrario. Alguien guardó el video."))
	return out


static func resumen(m: MotorTurno, h: Dictionary, de_quien: bool = true) -> String:
	## Qué pasó con una carta u opinión (entrada del historial); con `de_quien`, empieza por la comuna o el tema.
	var d := _d(m, h)
	var firma := Idioma.t(String(d.get("firma", "")))
	var k := int(h["k"])
	var t := ""
	match String(h["r"]):
		"resolver", "cumplido":
			t = Idioma.t(String(d["cumplido"]))
		"comprometer":
			t = Idioma.t("%s guardó tu respuesta. Tienes %d semanas para cumplir.") % [firma, int(m.mod.ciudadanos.cfg()["reglas"]["exigencias"]["comprometer"]["plazo_semanas"])]
		"incumplido":
			t = Idioma.t("%s volvió a escribir. Esta vez, con copia a la prensa.") % firma
		"derivar_bien":
			t = Idioma.t("El municipio respondió. Le tocaba y lo hizo.")
		"derivar_mal":
			t = Idioma.t("El municipio devolvió la carta: «Esto le toca a La Moneda».")
		"explicar":
			t = Idioma.t("A %s no le gustó. Pero dice que al menos le contestaron.") % firma
		"silencio":
			t = Idioma.t("Nadie respondió, y todos se dieron cuenta.") if String(h["t"]) == "contingencias" else Idioma.t("Nadie respondió. %s se lo contó a toda la cuadra.") % firma
		"rechazado":
			t = Idioma.t(String(RECHAZO[d["decide"]]))
		"elegir":
			t = Idioma.t(String(d["opciones"][k]["remate"]))
		"nombrar", "votar":
			t = Idioma.t(String(d["opciones"][k]["remate"])) if k >= 0 else Idioma.t("El letrero nuevo ya está puesto.")
			var n := String(h.get("nombre", ""))
			if k >= 0:
				n = con_nombre(String(d["opciones"][k]["texto"]))
			if n != "":
				t = Idioma.t("«%s». %s") % [n, t]
		"coherente":
			t = Idioma.t("Dijiste %s y cumpliste. Alguien se tomó el trabajo de notarlo.") % Idioma.t(String(d["posturas"]["favor"]["texto"]))
		"contradiccion":
			t = Idioma.t("Hace %d semanas dijiste %s Hoy hiciste lo contrario. El video ya tiene música.") % [k, Idioma.t(String(d["posturas"]["contra"]["texto"]))]
		"cambio":
			t = Idioma.t("Reconociste que cambiaste de opinión. Los titulares duran un día.")
		"no_corresponde":
			t = Idioma.t("Dijiste que no te corresponde opinar.")
		_:
			t = Idioma.t("Dijiste %s") % Idioma.t(String(d["posturas"][h["r"]]["texto"]))
	return t if not de_quien else "%s: %s" % [Idioma.t(String(d["titulo"])) if d.has("titulo") else String(d["comuna"]), t]


static func lugar(m: MotorTurno, x: Dictionary) -> String:
	## Un lugar con el nombre que quedó: «Maipú, estación de Metro: «La Feria»».
	var d := m.mod.ciudadanos.ficha("nombres", String(x["id"]))
	return Idioma.t("%s, %s: «%s»") % [d["comuna"], Idioma.t(String(d["lugar"])), nombre_puesto(m, String(x["id"]), int(x["k"]), String(x["nombre"]))]


static func nombre_puesto(m: MotorTurno, id: String, k: int, propio: String) -> String:
	## El nombre que quedó en un lugar: el de la lista o el que escribió el jugador.
	return con_nombre(String(m.mod.ciudadanos.ficha("nombres", id)["opciones"][k]["texto"])) if k >= 0 else propio


static func nombre_de_obra(m: MotorTurno, obra: Dictionary) -> String:
	## El nombre que quedó para el lugar que esta obra levanta (cartas ciudadanas, «nombres»): la primera obra de una de las familias del
	## lugar (data/voz_ciudadana.json › nombres › familias) que se terminó en su región desde que se nombró. "" si no le toca ninguno.
	var reg := String(obra.get("region", ""))
	if reg == "" or not m.mod.ciudadanos.activo():
		return ""
	var e := m.estado
	var base := e.dias_carrera / e.dias_por_turno  # el registro cuenta semanas del periodo; los nombres, semanas de la carrera
	var por_id := {}
	for o in e.obras_terminadas:
		por_id[String(o["id"])] = o
	for x in VozCiudadanaLectura.nombres(m, reg):
		var fams: Array = m.mod.ciudadanos.ficha("nombres", String(x["id"])).get("familias", [])
		if not fams.has(FamiliaObra.de(obra, m)):
			continue
		for i in m.mod.reg_idx.posiciones(e.registro_acciones, "obra_terminada"):
			var a: Dictionary = e.registro_acciones[i]
			var o: Dictionary = por_id.get(String(a["detalle"].get("obra", "")), {})
			if base + int(a["turno"]) < int(x["sem"]) or o.is_empty() or String(o.get("region", "")) != reg or not fams.has(FamiliaObra.de(o, m)):
				continue
			if String(o["id"]) == String(obra.get("id", "")):
				return nombre_puesto(m, String(x["id"]), int(x["k"]), String(x["nombre"]))
			break  # el nombre ya lo lleva otra obra
	return ""
