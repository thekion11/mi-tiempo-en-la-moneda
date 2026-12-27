class_name TextosLinea
extends RefCounted
## Frases del análisis de una línea trazada por el jugador: la recomendación en una frase, los avisos y los nombres de líneas y comunas.


static func nombre_de(id: String) -> String:
	## «la Línea 4A» para una real, «tu línea P3» para una del jugador.
	return Idioma.t("tu línea %s") % id if id.begins_with("P") else Idioma.t("la Línea %s") % id.trim_prefix("L")


static func miles_de(n: float) -> String:
	## Gente redondeada a miles: «184 mil», «1,2 millones» o «menos de mil».
	if n >= 999500.0:
		return Idioma.t("%s millones") % Tema.dec(n / 1000000.0, 1)
	return Idioma.t("menos de mil") if n < 1000.0 else Idioma.t("%s mil") % Tema.miles(roundi(n / 1000.0))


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
			return Idioma.t("Buena línea: acerca el transporte a %s que hoy no lo tienen cerca.") % personas(float(o["hab"]))
		"cara":
			return Idioma.t("Sale cara: US$ %s por cada viaje diario. Llévala por zonas con más gente o elige un modo más barato.") % Tema.miles(roundi(float(o["usd"]) / 100.0) * 100)
		"regular":
			return Idioma.t("Sirve, pero cada viaje diario cuesta US$ %s: con más gente cerca rinde mejor.") % Tema.miles(roundi(float(o["usd"]) / 100.0) * 100)
		"superpuesta":
			return Idioma.t("El %d %% va junto a %s: llévala a una zona sin Metro.") % [roundi(float(o["pct"]) * 100.0), nombre_de(String(o["linea"]))]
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


static func aprobada(motor: MotorTurno, r: Dictionary) -> String:
	## Aviso al aprobar: qué línea y cuántas semanas de obra.
	var semanas := ceili(float(r["dias"]) / float(maxi(1, motor.estado.dias_por_turno)))
	return Idioma.t("Línea %s aprobada: %s de construcción.") % [String(r["linea"]), Tema.cuantos(semanas, "semana", "semanas")]
