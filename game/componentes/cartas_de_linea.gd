class_name CartasDeLinea
extends RefCounted
## Qué dice cada carta al construir una línea: los tipos, el proyecto que se va armando, los consejos y las decisiones. Traduce los datos de
## LineasLibres, MejorasLinea y DecisionesLinea a título, frase y fichas; no decide nada.

const ARTE := "res://game/arte/lineas/%s.jpg"
const CORTOS := {"metro": "Metro", "viaducto": "Viaducto", "tranvia": "Tranvía", "tren": "Tren", "buses": "Buses"}
const TIPOS := {
	"metro": "Va bajo tierra: casi no bota casas y pasa por debajo de los cerros. Es el más caro y el que más demora.",
	"viaducto": "El mismo tren, pero en altura. Cuesta casi la mitad y pide casas por donde pasa.",
	"tranvia": "Va por la calle, dobla cerrado y para seguido. Es barato y lento.",
	"tren": "Rápido y para ir lejos. Necesita curvas amplias y estaciones separadas.",
	"buses": "El más barato y el primero en abrir. Caben menos y no llega tan rápido.",
}
const DIBUJOS := {"combinar": "con_combinar", "mover": "con_mover", "agregar": "ampliar", "quitar": "con_quitar", "ordenar": "con_mover", "ritmo": "ritmo_normal"}
const RAZONES := {
	"costo": "Rinde más por lo que cuesta: la nota queda en %s.", "repetida": "Ya no corre pegada a otra línea: la nota queda en %s.",
	"vecinos": "Pide menos casas: la nota queda en %s.", "vuelta": "La línea ya no se devuelve: la nota queda en %s.",
	"distancia": "Las estaciones quedan mejor separadas: la nota queda en %s.", "combina": "Combina mejor: la nota queda en %s.",
	"curvas": "Ya no dobla tan cerrado: la nota queda en %s.", "poca_nueva": "Llega a más gente sin Metro: la nota queda en %s.",
	"cerro": "Ya no cruza el cerro: la nota queda en %s.", "": "En conjunto queda mejor: la nota queda en %s.",
}
const RUMBOS := ["al norte", "al nororiente", "al oriente", "al suroriente", "al sur", "al surponiente", "al poniente", "al norponiente"]


static func corto(modo: String) -> String:
	return Idioma.t(String(CORTOS[modo]))


static func tipos(l: LineasLibres, color: Color) -> Array:
	## Una carta por tipo de línea, y la de ampliar si ya hay alguna propia abierta.
	var res: Array = []
	for id in l.cfg()["modos"]:
		var mo: Dictionary = l.cfg()["modos"][id]
		res.append({"id": id, "titulo": corto(id), "dibujo": ARTE % ("modo_" + String(id)), "color": color,
				"fichas": [[Idioma.t("US$ %s M/km") % Tema.dec(float(mo["costo_km"]), 0 if float(mo["costo_km"]) >= 10.0 else 1), 0], [Idioma.t("%s mil pers./h") % Tema.dec(float(mo["cap_hora"]) / 1000.0, 0), 0]]})
	if not l.ampliables().is_empty():
		res.append({"id": "ampliar", "titulo": Idioma.t("Ampliar una mía"), "dibujo": ARTE % "ampliar", "color": color, "fichas": [[Tema.cuantos(l.ampliables().size(), "línea", "líneas"), 0]]})
	return res


static func mias(l: LineasLibres) -> Array:
	## Una carta por línea propia que se puede ampliar.
	return l.ampliables().map(func(ln: Dictionary) -> Dictionary:
		var id := String(ln["id"])
		return {"id": "l:" + id, "titulo": TextosLinea.propia(ln), "dibujo": ARTE % ("modo_" + l.modo_de(ln)), "gema": id, "gema_color": ColoresLinea.de(id), "color": ColoresLinea.de(id),
				"fichas": [[corto(l.modo_de(ln)), 0], [Tema.cuantos((ln["estaciones"] as Array).size(), "estación", "estaciones"), 0]]})


static func tono(nota: float) -> Color:
	## Color de la gema de una nota de 1 a 7.
	return Tema.SUBE if nota >= 5.0 else (Tema.ORO if nota >= 4.0 else Tema.BAJA)


static func proyecto(a: Dictionary, nombre: String, color: Color) -> Dictionary:
	## La carta del proyecto mientras se traza.
	return {"id": "proyecto", "titulo": nombre, "dibujo": ARTE % ("modo_" + String(a["modo"])), "cinta": Idioma.t("PROYECTO"), "color": color,
			"gema": Tema.dec(float(a["nota"]), 1), "gema_color": tono(float(a["nota"])),
			"fichas": [[Idioma.t("US$ %s M") % Tema.miles(roundi(float(a["costo"]))), 0], [Idioma.t("%s viajes/día") % Tema.miles(roundi(float(a["viajes"]) / 100.0) * 100), 0]]}


static func consejo(c: Dictionary, a: Dictionary, k: int) -> Dictionary:
	## La carta de un cambio que mejora la línea (MejorasLinea.mejores).
	var clave := String(c["clave"])
	var fichas: Array = []
	var plata := roundi(float(c["costo"]) - float(a["costo"]))
	var gente := roundi((float(c["viajes"]) - float(a["viajes"])) / 100.0) * 100
	if gente != 0:
		fichas.append([Idioma.t("%s viajes") % ((("+" if gente > 0 else "−")) + Tema.miles(absi(gente))), signi(gente)])
	if plata != 0:
		fichas.append(["%sUS$ %s M" % ["+" if plata > 0 else "−", Tema.miles(absi(plata))], -signi(plata)])
	var sube := float(c["sube"])
	return {"id": "c%d" % k, "titulo": titulo_consejo(c, a), "dibujo": ARTE % ("modo_" + String(c["modo"]) if clave == "tipo" else String(DIBUJOS[clave])),
			"color": Color("#1F7A5C"), "cinta": Idioma.t("CONSEJO"), "gema": Tema.dec_signo(sube, 1) if sube >= 0.05 else "OK", "gema_color": Tema.SUBE, "fichas": fichas}


static func titulo_consejo(c: Dictionary, a: Dictionary) -> String:
	match String(c["clave"]):
		"combinar": return Idioma.t("Combina en %s") % String(c["n"])
		"mover": return Idioma.t("Corre la estación %d") % (int(c["i"]) + 1)
		"agregar": return Idioma.t("Agrega una estación")
		"quitar": return Idioma.t("Quita la estación %d") % (int(c["i"]) + 1)
		"ordenar": return Idioma.t("Ordena las estaciones")
		"tipo": return Idioma.t("Hazla en %s") % corto(String(c["modo"])).to_lower()
	return Idioma.t("Vuelve al ritmo normal") if a.size() > 0 else ""


static func frase_consejo(c: Dictionary, _a: Dictionary) -> String:
	## Qué hace la carta elegida y por qué sube la nota, en dos frases cortas.
	var que := ""
	match String(c["clave"]):
		"combinar":
			que = Idioma.t("Corre la estación %d a %s y combina con %s.") % [int(c["i"]) + 1, String(c["n"]), TextosLinea.lista(c["l"])] if bool(c["mueve"]) else Idioma.t("Para en %s, por donde ya pasas, y combina con %s.") % [String(c["n"]), TextosLinea.lista(c["l"])]
			return que + " " + Idioma.t("La nota queda en %s.") % Tema.dec(float(c["nota"]), 1)
		"mover": que = Idioma.t("La corre unos %d m %s.") % [int(c["m"]), Idioma.t(String(RUMBOS[int(c["rumbo"])]))]
		"agregar": que = Idioma.t("Entre la %d y la %d hay un hueco muy largo.") % [int(c["i"]), int(c["i"]) + 1] if int(c["i"]) > 0 else Idioma.t("Entre la punta y la 1 hay un hueco muy largo.")
		"ordenar": que = Idioma.t("Las mismas estaciones, en otro orden.")
		"tipo": que = Idioma.t("El mismo recorrido, por US$ %s millones.") % Tema.miles(roundi(float(c["costo"])))
	if bool(c["abre"]):
		return (que + " " + Idioma.t("Con esto ya se puede aprobar.")).strip_edges()
	return (que + " " + Idioma.t(String(RAZONES[String(c["por"])])) % Tema.dec(float(c["nota"]), 1)).strip_edges()


# ---------------------------------------------------------------- decisiones
static func decision_ritmo(l: LineasLibres) -> Dictionary:
	## El ritmo de la obra, contado como una decisión más.
	return {"id": "ritmo", "titulo": Idioma.t("A qué ritmo se construye"), "texto": Idioma.t("Una obra lenta la inaugura otro. Una apurada sale cara."), "datos": {},
			"opciones": l.cfg()["ritmos"].map(func(r: Dictionary) -> Dictionary:
				return {"id": r["id"], "texto": Idioma.t(String(r["nombre"])), "ventaja": Idioma.t("Sin apuro"), "nota": Idioma.t("Un turno al día. Cuesta lo justo y falla menos.") if float(r["plazo"]) >= 1.0 else Idioma.t("Tres turnos, también de noche. Más caro y con más riesgo.")})}


static func cuotas(l: LineasLibres, a: Dictionary, o: Dictionary) -> String:
	## «12 cuotas de 0,15»: lo que queda debiendo una concesión, en puntos de caja.
	var lu: Dictionary = o["luego"]
	return Idioma.t("%d cuotas de %s") % [int(lu["veces"]), Tema.dec(DecisionesLinea.cuota(l, a, lu), 2)]


static func texto_decision(d: Dictionary, texto: String) -> String:
	## Rellena los datos del trazado en el título, la frase o la nota de una decisión.
	var x: Dictionary = d["datos"]
	var semanas := 0
	var veces := 0
	var recargo := 0.0
	for o in d["opciones"]:
		semanas = maxi(semanas, int(o.get("luego", {}).get("semanas", 0)))
		veces = maxi(veces, int(o.get("luego", {}).get("veces", 0)))
		recargo = maxf(recargo, float(o.get("luego", {}).get("recargo", 1.0)) - 1.0)
	return Idioma.t(texto).format({"n": Tema.miles(int(x.get("n", 0))), "comuna": String(x.get("comuna", "")), "costo": Tema.miles(roundi(float(x.get("costo", 0.0)))),
			"lineas": TextosLinea.lista(x["lineas"]) if x.has("lineas") else "", "semanas": semanas, "cuotas": veces, "recargo": roundi(recargo * 100.0)})


static func opcion(l: LineasLibres, d: Dictionary, o: Dictionary, base: Dictionary, con: Dictionary) -> Dictionary:
	## Una opción de una decisión, como carta: su dibujo, lo que dice y lo que cambia contra la de siempre.
	var id := String(d["id"])
	var fichas := fichas_opcion(base, con)
	if String(o.get("luego", {}).get("clave", "")) == "cuota":
		fichas = fichas.slice(0, 2) + [[cuotas(l, con, o), -1]]
	if fichas.is_empty():
		fichas = [[Idioma.t(String(o.get("ventaja", o.get("corto", "")))), 0]]
	var arte := "buses_%s" % o["id"] if id == "trenes" and String(base["modo"]) == "buses" else "%s_%s" % [id, o["id"]]
	return {"id": o["id"], "titulo": texto_decision(d, String(o["texto"])), "dibujo": ARTE % arte, "color": Tema.PANEL, "fichas": fichas}


static func fichas_opcion(base: Dictionary, con: Dictionary) -> Array:
	## Qué cambia de verdad al elegir esa opción, contra la de siempre: [[texto, 1 bueno · -1 malo]], las tres que más pesan.
	var res: Array = []  # [peso, texto, tono]
	var caja := float(con["fiscal"]) - float(base["fiscal"])
	var plata := roundi(float(con["costo"]) - float(base["costo"]))
	if absf(caja / maxf(0.001, float(base["fiscal"])) - plata / maxf(1.0, float(base["costo"]))) > 0.1:  # cambia quién paga hoy, no solo cuánto cuesta
		res.append([9.0, Idioma.t("Caja hoy %s") % Tema.dec_signo(-caja, 1), -signi(roundi(caja * 100.0))])
	elif plata != 0:
		res.append([8.0, "%sUS$ %s M" % ["+" if plata > 0 else "−", Tema.miles(absi(plata))], -signi(plata)])
	var gente := roundi((float(con["viajes"]) - float(base["viajes"])) / 100.0) * 100
	if gente != 0:
		res.append([absf(gente) / float(base["viajes"]) / 0.04, Idioma.t("%s viajes") % ((("+" if gente > 0 else "−")) + Tema.miles(absi(gente))), signi(gente)])
	var casas := int(con["expropiaciones"]) - int(base["expropiaciones"])
	if casas != 0:
		res.append([absf(casas) / 8.0, Idioma.t("%s casas") % (("+" if casas > 0 else "−") + str(absi(casas))), -signi(casas)])
	var cupo := float(con["cap_hora"]) / maxf(1.0, float(base["cap_hora"])) - 1.0
	if absf(cupo) >= 0.01:
		res.append([absf(cupo) / 0.1, Idioma.t("Caben %s %%") % Tema.dec_signo(cupo * 100.0, 0), 1 if cupo > 0.0 else -1])
	var cap := float(con["capital"]) - float(base["capital"])
	if absf(cap) >= 0.5:
		res.append([absf(cap) / 0.4, Idioma.t("Capital %s") % Tema.dec_signo(-cap, 0), 1 if cap < 0.0 else -1])
	var apr := float(con["aprobacion"]) / maxf(0.01, float(base["aprobacion"])) - float(con["viajes"]) / maxf(1.0, float(base["viajes"]))
	if absf(apr) >= 0.02:
		res.append([absf(apr) / 0.04, Idioma.t("Aprobación %s") % ("↑" if apr > 0.0 else "↓"), 1 if apr > 0.0 else -1])
	var meses := roundi((float(con["plazo"]) - float(base["plazo"])) * 12.0)
	if meses != 0:
		res.append([absf(meses) / 2.0, "%s%d %s" % ["+" if meses > 0 else "−", absi(meses), Idioma.t("mes") if absi(meses) == 1 else Idioma.t("meses")], -signi(meses)])
	var riesgo := float(con["riesgo"]) - float(base["riesgo"])
	if absf(riesgo) >= 0.5:
		res.append([absf(riesgo), Idioma.t("Riesgo %s") % ("↑" if riesgo > 0.0 else "↓"), 1 if riesgo < 0.0 else -1])
	while res.size() > 3:
		var menos := 0
		for k in range(1, res.size()):
			if float(res[k][0]) < float(res[menos][0]):
				menos = k
		res.remove_at(menos)
	return res.map(func(x: Array) -> Array: return [x[1], x[2]])
