class_name TextosLinea
extends RefCounted
## Frases del análisis de una línea trazada por el jugador: la recomendación en una frase, los avisos y los nombres de líneas y comunas.

## Por qué no se puede aprobar un trazado (LineasLibres.verificar › razon); Razones.texto las busca aquí.
const RAZONES := {
	"linea_no_disponible": "Las líneas se construyen gobernando y en el presente: vuelve cuando estés en La Moneda.",
	"linea_invalida": "Ese trazado no se entiende: borra las estaciones y vuelve a ponerlas.",
	"linea_no_ampliable": "Esa línea aún está en obras: espera a que abra para ampliarla.",
	"linea_pocas_estaciones": "Una línea nueva lleva al menos tres estaciones: toca el mapa donde va la siguiente.",
	"linea_estaciones_juntas": "Hay dos estaciones a menos de 300 m: deja una o sepáralas.",
	"reto_tipo": "Este reto no permite ese tipo de línea: elige otro.",
	"reto_sale": "Una punta tiene que quedar en la primera comuna: empieza ahí.",
	"reto_llega": "Falta llegar a la otra comuna: sigue poniendo estaciones.",
	"reto_caro": "Te pasas del presupuesto: usa menos estaciones o elige un tipo más barato.",
	"linea_sin_movimientos": "No te quedan movimientos para aprobarla esta semana: termina la semana y vuelve, tu trazado te espera aquí.",
	"linea_sin_capital": "No te alcanza el capital político para aprobarla: baja las expropiaciones o termina la semana y junta más.",
	"linea_corta": "Es muy corta para su tipo: sigue poniendo estaciones para alargarla.",
	"linea_cerro": "Cruza un cerro por arriba: rodéalo o usa Metro, que pasa por debajo.",
	"linea_repetida": "Es casi el mismo recorrido de una línea que ya existe: elige otra zona o amplía esa línea.",
}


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
		"cara" when String(a["modo"]) == "buses":  # no hay un tipo más barato que ofrecer
			return Idioma.t("Sale cara: US$ %s por cada viaje diario. Llévala por zonas con más gente.") % Tema.miles(roundi(float(o["usd"]) / 100.0) * 100)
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
			return cerro(int(a["en_cerro"]), a)
		"cerca":
			return Idioma.t("Entre %s hay solo %s m: separa una o quítala.") % [par(int(o["i"]), a), Tema.miles(roundi(float(o["m"]) / 10.0) * 10)]
		"lejos":
			return Idioma.t("Entre %s hay %s km: agrega una al medio.") % [par(int(o["i"]), a), Tema.dec(float(o["m"]) / 1000.0, 1)]
		"pierde":
			if float(o["im"]) <= 700.0:
				return Idioma.t("La estación %d quedó a %s m de %s: ponla ahí y combina con %s.") % [estacion(int(o["i"]), a), Tema.miles(roundi(float(o["im"]) / 10.0) * 10), String(o["n"]), lista(o["l"])]
			return Idioma.t("Pasa a %s m de %s y no para: con una estación ahí combina con %s.") % [Tema.miles(roundi(float(o["m"]) / 10.0) * 10), String(o["n"]), lista(o["l"])]
		"curva":
			return Idioma.t("Dobla muy cerrado cerca de la estación %d: ahí el recorrido frena.") % estacion(maxi(int(o["i"]), 1 if String(a.get("linea", "")) != "" else 0), a)
		"cuesta":
			return Idioma.t("Sube %s km de cuesta fuerte para este tipo: cuesta más. Rodéala o elige otro.") % Tema.dec(float(o["m"]) / 1000.0, 1)
		"llena":
			return Idioma.t("Se llena: caben %s viajes al día y la querrían %s. Elige un tipo con más capacidad.") % [TextosLinea.miles_de(float(o["caben"])), TextosLinea.miles_de(float(o["quieren"]))]
		"sin_combinacion":
			return Idioma.t("No combina con ninguna línea: acerca una estación a otra que ya exista.")
		"rechazo":
			return Idioma.t("Pide %d expropiaciones y los vecinos se opondrán: prueba por avenidas o bajo tierra.") % int(o["n"])
	return ""


static func plazo(anios: float) -> String:
	return Idioma.t("%s años") % Tema.dec(anios, 1)


static func cerro(i: int, a: Dictionary) -> String:
	## Qué hacer con un cerro en el camino. En una ampliación no se ofrece Metro: sigue con el tipo de su línea.
	var sola := String(a.get("linea", "")) != ""
	if i >= 0:
		return Idioma.t("La estación %d queda en un cerro, lejos de toda calle: ponla en otra parte.") % estacion(i, a)
	return Idioma.t("Cruza un cerro por arriba: rodéalo.") if sola else Idioma.t("Cruza un cerro por arriba: rodéalo o usa Metro, que pasa por debajo.")


static func lista(ids: Array) -> String:
	## «la Línea 1 y la Línea 4», para decir con qué combina.
	var n: Array = ids.map(func(x: Variant) -> String: return nombre_de(String(x)))
	return String(n[0]) if n.size() == 1 else Idioma.t("%s y %s") % [", ".join(n.slice(0, -1)), n[n.size() - 1]]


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
	return apertura_obra(motor, int(a["dias"]), String(motor.mod.lineas.cfg()["region"]), float(a["riesgo"]), "libre_" + String(a["modo"]))


static func apertura_obra(motor: MotorTurno, dias: int, region: String, sube_riesgo: float, propuesta: String) -> Dictionary:
	## La cuenta de `obra` para cualquier línea: también las variantes del Comité.
	var ob: Dictionary = motor.obras.leyes["obras"]
	var o := {"region": region, "dias_totales": dias, "dias_avanzados": 0, "propuesta": propuesta}
	var tr: Dictionary = ob.get("tramos", {})
	var con_tramo := motor.obras.por_tramos(motor.estado).has(propuesta)
	var hitos := ObrasVista.semanas_hasta(motor, o, [float(tr["umbral"]) * float(dias) if con_tramo else 0.0, float(dias)], sube_riesgo)  # aprobarla ya sube el riesgo
	var sem := maxi(1, hitos[1])
	var quedan := motor.turnos_mandato() - motor.estado.turno_actual
	var r := {"semanas": sem, "anios": sem * 7.0 / 365.0, "fecha": _fecha(motor, sem), "tramo_fecha": "", "tramo_semanas": 0, "a_la_vez": 0, "en_mandato": sem <= quedan, "tramo_en_mandato": false}
	var juntas := motor.estado.obras_en_curso.filter(func(x: Dictionary) -> bool: return not ObrasVista.aparte(x)).size() + 1
	if not ObrasVista.aparte(o) and juntas > int(motor.catalogo_leyes["dinamica"]["max_obras_concurrentes"]) + motor.mod.construccion.obras_extra():
		r["a_la_vez"] = juntas
	if con_tramo:
		r["tramo_semanas"] = hitos[0]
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
	return cuando_abre(obra(motor, a))


static func cuando_abre(o: Dictionary) -> String:
	## La misma frase, desde la cuenta de `obra` o de `apertura_obra`, y si con ella se juntan más obras que equipos.
	return _cuando(o) + ("" if int(o.get("a_la_vez", 0)) == 0 else Idioma.t(" Con esta serían %d obras a la vez: faltan equipos y todas se atrasan.") % int(o["a_la_vez"])) + Idioma.t(" Un imprevisto puede sumar semanas.")


static func _cuando(o: Dictionary) -> String:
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


static func globo(a: Dictionary, i: int, antes: float, cerca := 0.0, cambio := "") -> String:
	## Lo que se lee junto al dedo al arrastrar la estación i: con qué combina o a cuánto queda de sus vecinas, y cómo cambia la nota (o `cambio`, si lo que importa es
	## otra cosa).
	var donde := ""
	for c in a["combinaciones"]:
		if int(c["i"]) == i:
			donde = "%s · %s" % [String(c["n"]), " ".join(c["l"])]
	var kms: PackedFloat32Array = a["km_tramos"]
	if donde == "":
		var d: Array[String] = []
		for k in [i - 1, i]:
			if k >= 0 and k < kms.size():
				d.append(Idioma.t("%s m") % Tema.miles(roundi(kms[k] * 100.0) * 10))
		donde = Idioma.t("Queda a %s") % Idioma.t(" y ").join(d)
	var cambia := float(a["nota"]) - antes
	if cerca > 0.0:
		donde += "\n" + Idioma.t("%s personas cerca") % miles_de(cerca)
	return donde + "\n" + (cambio if cambio != "" else Idioma.t("Nota %s") % Tema.dec(float(a["nota"]), 1) + ("" if absf(cambia) < 0.05 else " (%s)" % Tema.dec_signo(cambia, 1)))


static func por_que_no(p: PantallaLinea) -> String:
	## Por qué no se puede aprobar lo que está en pantalla; vacío si se puede.
	if p.veredicto.is_empty() or bool(p.veredicto["ok"]):
		return ""
	match String(p.veredicto["razon"]):
		"linea_pocas_estaciones":
			var faltan := (int(p.l.cfg()["reglas"]["min_estaciones"]) if p.linea == "" else 1) - p.mapa.est.size()
			return Idioma.t("Falta poner %s.") % Tema.cuantos(maxi(1, faltan), "estación", "estaciones")
		"linea_corta":
			return Idioma.t("Muy corta para este tipo: una línea nueva tiene al menos %d km.") % int(p.veredicto["km"])
		"linea_cerro":
			return cerro(int(p.veredicto["i"]), p.estudio)
		"linea_repetida":
			return Idioma.t("Es casi el mismo recorrido de %s: llévala por otra zona o amplía la que ya existe.") % nombre_de(String(p.veredicto["linea"]))
		"linea_sin_capital":
			return Idioma.t("Aprobarla pide %d de capital político y no te alcanza: júntalo o baja las expropiaciones.") % int(p.veredicto["costo"])
	return Razones.texto(p.veredicto)
