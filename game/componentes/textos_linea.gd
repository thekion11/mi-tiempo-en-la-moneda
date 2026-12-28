class_name TextosLinea
extends RefCounted
## Frases del análisis de una línea trazada por el jugador: la recomendación en una frase, los avisos y los nombres de líneas y comunas.


static func nombre_de(id: String) -> String:
	## «la Línea 4A» para una real (con su apertura si aún no abre), «tu línea P3» para una del jugador.
	if id.begins_with("P"):
		return Idioma.t("tu línea %s") % id
	var abre := apertura(id)
	return Idioma.t("la Línea %s") % id.trim_prefix("L") + ("" if abre == "" else Idioma.t(" (abre en %s)") % abre)


static func propia(ln: Dictionary) -> String:
	## Nombre de una línea del jugador: el que él escribió va tal cual, sin traducir.
	return String(ln["nombre"]) if bool(ln.get("nombre_propio", false)) else Idioma.t(String(ln["nombre"]))


static func apertura(id: String) -> String:
	## Año en que abre una línea real todavía en obras a la fecha de la partida; "" si ya funciona o es del jugador.
	for x in UrbanoBase.datos().get("metro", []):
		if String(x["id"]) == id and not UrbanoBase.abierta(x):
			return String(UrbanoBase.aperturas.get(id, x["apertura_fecha"])).left(4)  # «Acelerar» la adelanta
	return ""


static func junto_a(a: Dictionary) -> String:
	## Con qué líneas se repite: una sola, o varias con la principal.
	var con := nombre_de(String(a["superpuesta_con"]))
	return con if float(a["superpuesta_una"]) >= 0.9 * float(a["superpuesta"]) else Idioma.t("otras líneas, sobre todo %s") % con


static func miles_de(n: float) -> String:
	## Gente redondeada a miles: «184 mil», «1,2 millones» o «menos de mil».
	if n >= 999500.0:
		return Idioma.t("%s millones") % Tema.dec(n / 1000000.0, 1)
	if n < 1500.0:
		return Idioma.t("menos de mil") if n < 1000.0 else Idioma.t("mil")
	return Idioma.t("%s mil") % Tema.miles(roundi(n / 1000.0))


static func personas(n: float) -> String:
	return (Idioma.t("%s de personas") if n >= 999500.0 else Idioma.t("%s personas")) % miles_de(n)


static func estacion(i: int, a: Dictionary) -> int:
	## Número con que el mapa muestra la estación i del análisis: al ampliar, la 0 es la punta que ya existía.
	return i + 1 if String(a.get("linea", "")) == "" else i


static func par(i: int, a: Dictionary) -> String:
	## Las dos estaciones de un tramo: «las estaciones 2 y 3» o «la punta actual y la estación 1».
	if estacion(i, a) == 0:
		return Idioma.t("la punta actual y la estación 1")
	return Idioma.t("las estaciones %d y %d") % [estacion(i, a), estacion(i, a) + 1]


static func observacion(o: Dictionary, a: Dictionary) -> String:
	## Una observación de AnalisisLinea.juicio en una frase que dice qué pasa y qué hacer.
	match String(o["clave"]):
		"buena":
			return Idioma.t("Buena línea: acerca el transporte a %s que no lo tenían cerca.") % personas(float(o["hab"]))
		"cara":
			return Idioma.t("Sale cara: US$ %s por cada viaje diario. Llévala por zonas con más gente o elige un modo más barato.") % Tema.miles(roundi(float(o["usd"]) / 100.0) * 100)
		"regular":
			return Idioma.t("Sirve, pero cada viaje diario cuesta US$ %s: con más gente cerca rinde mejor.") % Tema.miles(roundi(float(o["usd"]) / 100.0) * 100)
		"poca_nueva":
			return Idioma.t("Solo el %d %% de la gente cercana no tenía estación: llévala por las zonas más rojas del mapa.") % roundi(float(o["pct"]) * 100.0)
		"vuelta":
			return Idioma.t("La línea se devuelve en la estación %d: ponlas en orden, siempre hacia adelante.") % estacion(int(o["i"]), a)
		"superpuesta":
			return Idioma.t("El %d %% va junto a %s: llévala a una zona sin Metro.") % [roundi(float(o["pct"]) * 100.0), junto_a(a)]
		"cerro":
			if int(a["en_cerro"]) >= 0:
				return Idioma.t("La estación %d queda en un cerro, lejos de toda calle: ponla en otra parte o cambia a Metro.") % estacion(int(a["en_cerro"]), a)
			return Idioma.t("Cruza un cerro por arriba: rodéalo o usa Metro, que pasa por debajo.")
		"cerca":
			return Idioma.t("Entre %s hay solo %s m: separa una o quítala.") % [par(int(o["i"]), a), Tema.miles(roundi(float(o["m"]) / 10.0) * 10)]
		"lejos":
			return Idioma.t("Entre %s hay %s km: agrega una al medio.") % [par(int(o["i"]), a), Tema.dec(float(o["m"]) / 1000.0, 1)]
		"casi_combina":
			return Idioma.t("La estación %d quedó a %s m de %s: acércala para combinar.") % [estacion(int(o["i"]), a), Tema.miles(roundi(float(o["m"]) / 10.0) * 10), String(o["n"])]
		"sin_combinacion":
			return Idioma.t("No combina con ninguna línea: acerca una estación a otra que ya exista.")
		"rechazo":
			return Idioma.t("Pide %d expropiaciones y los vecinos se opondrán: prueba por avenidas o bajo tierra.") % int(o["n"])
	return ""


static func plazo(anios: float) -> String:
	return Idioma.t("%s años") % Tema.dec(anios, 1)


static func rechazo(nivel: String) -> String:
	return Idioma.t({"Bajo": "bajo", "Medio": "medio", "Alto": "alto"}.get(nivel, nivel))


static func situacion(l: LineasLibres) -> String:
	## Cuántas líneas lleva el jugador y cuántas están en obras, para la entrada a la pantalla.
	var n := l.propias().size()
	if n == 0:
		return Idioma.t("Elige el tipo, pon las estaciones en el mapa y mira su análisis antes de aprobarla. No hay tope de líneas.")
	return Idioma.t("Llevas %s y %d en obras. No hay tope: limitan la caja, el capital y las obras a la vez.") % [Tema.cuantos(n, "línea", "líneas"), l.en_obras()]


static func obra(motor: MotorTurno, a: Dictionary) -> Dictionary:
	## Cuándo abriría de verdad si se aprueba hoy, al ritmo de las obras y con sus retrasos probables: {semanas, fecha, anios, tramo_semanas,
	## tramo_fecha («» si abre de una vez), en_mandato, tramo_en_mandato}. Es la misma cuenta que muestra después la ficha de la obra.
	var ob: Dictionary = motor.obras.leyes["obras"]
	var o := {"region": String(motor.mod.lineas.cfg()["region"]), "dias_totales": int(a["dias"]), "dias_avanzados": 0}
	var p := ObrasVista.prob_semana(motor, o)
	var riesgo := minf(0.95, p + float(a["riesgo"]) * float(ob["prob_retraso_por_riesgo"]))  # aprobarla ya sube el riesgo
	var rit := ObrasVista.ritmo(motor, o) * (1.0 - riesgo) / maxf(0.05, 1.0 - p)
	var sem := maxi(1, ceili(float(a["dias"]) / rit))
	var h: Dictionary = motor.catalogo_leyes["hemiciclo"]
	var quedan := int(h["duracion_mandato_dias"]) / maxi(1, int(h["dias_por_turno"])) - motor.estado.turno_actual
	var r := {"semanas": sem, "anios": sem * 7.0 / 365.0, "fecha": _fecha(motor, sem), "tramo_fecha": "", "tramo_semanas": 0, "en_mandato": sem <= quedan, "tramo_en_mandato": false}
	var tr: Dictionary = ob.get("tramos", {})
	if (tr.get("propuestas", []) as Array).has("libre_" + String(a["modo"])):
		r["tramo_semanas"] = ceili(float(tr["umbral"]) * float(a["dias"]) / rit)
		r["tramo_fecha"] = _fecha(motor, r["tramo_semanas"])
		r["tramo_en_mandato"] = int(r["tramo_semanas"]) <= quedan
	return r


static func _fecha(motor: MotorTurno, semanas: int) -> String:
	## «mar 2029», dentro de esas semanas.
	var hoy := Hitos.inicio_semana(motor)
	if hoy == "":
		return ""
	var iso := Time.get_date_string_from_unix_time(int(Time.get_unix_time_from_datetime_string(hoy.substr(0, 10) + "T00:00:00")) + semanas * 7 * Hitos.DIA)
	return Hitos.fecha_corta(iso).split(" ", true, 1)[1]


static func cuando(motor: MotorTurno, a: Dictionary) -> String:
	## Cuándo abre, en una frase, y si alcanza en este mandato.
	var o := obra(motor, a)
	if String(o["tramo_fecha"]) != "" and not bool(o["en_mandato"]):
		return Idioma.t("El primer tramo abriría hacia %s%s; completa, hacia %s, después de tu mandato.") % [o["tramo_fecha"], "" if bool(o["tramo_en_mandato"]) else Idioma.t(" (también después)"), o["fecha"]]
	if String(o["tramo_fecha"]) != "":
		return Idioma.t("El primer tramo abriría hacia %s y completa hacia %s, en tu mandato.") % [o["tramo_fecha"], o["fecha"]]
	return (Idioma.t("Abriría hacia %s, en tu mandato.") if bool(o["en_mandato"]) else Idioma.t("Abriría hacia %s, después de tu mandato.")) % o["fecha"]


static func aprobada(motor: MotorTurno, r: Dictionary) -> String:
	## Aviso al aprobar: qué línea y cuánto falta, con la misma estimación que muestra la ficha de su obra.
	var o: Dictionary = motor.estado.obras_en_curso[motor.estado.obras_en_curso.size() - 1]
	var est := ObrasVista.estimacion(motor, o)
	return (Idioma.t("Ampliación de %s aprobada: abre en unas %s.") if o.has("ampliacion") else Idioma.t("Línea %s aprobada: abre en unas %s.")) % [String(r["linea"]), Tema.cuantos(int(est["semanas"]), "semana", "semanas")]
