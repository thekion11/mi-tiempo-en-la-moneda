class_name CarreraTextos
extends RefCounted
## Textos de la pantalla del modo «Carrera desde cero» (§R15): historia redactada desde los hechos de CarreraVida (plantilla por tipo),
## razones de rechazo, montos y nombres del catálogo. Solo presentación: la simulación guarda ids, no frases.


static func region(datos: Dictionary, id: String) -> String:
	for r in datos["regiones"]:
		if String(r["id"]) == id:
			return NombreRegion.largo(String(r["nombre"]))
	return id


static func partido(datos: Dictionary, id: String, v: CarreraVida = null) -> String:
	## «SIGLA · Nombre» del partido ficticio (o de tu partido propio, con la vida), o «Independiente».
	if id == "":
		return Idioma.t("Independiente")
	if id == "propio" and v != null and not (v.st["partido_propio"] as Dictionary).is_empty():
		return "%s · %s" % [String(v.st["partido_propio"]["sigla"]), String(v.st["partido_propio"]["nombre"])]
	for p in datos["coalicion"]:
		if String(p["id"]) == id:
			return "%s · %s" % [String(p["sigla"]), Idioma.t(String(p["nombre"]))]
	return id


static func plata(m: float) -> String:
	## Millones de pesos ilustrativos con coma decimal: «$2,6 M».
	return "$%s M" % Tema.dec(m, 1)


static func votos(x: float) -> String:
	## Porcentaje de votos con un decimal: «12,4 %».
	return "%s %%" % Tema.dec(x, 1)


static func razon(v: CarreraVida, id: String) -> String:
	return Idioma.t(String(v.cat["razones"].get(id, id)))


static func nombre_carrera(v: CarreraVida, id: String) -> String:
	return Idioma.t(String(v.carrera(id).get("nombre", id)))


static func nombre_institucion(v: CarreraVida, id: String) -> String:
	return Idioma.t(String(v.cat["instituciones"].get(id, {}).get("nombre", id)))


static func nombre_cargo(v: CarreraVida, id: String) -> String:
	return Idioma.t(String(v.cat["cargos"].get(id, {}).get("nombre", id)))


static func semestre(v: CarreraVida) -> String:
	## «24 años · primer semestre» (el año de la carrera no se muestra: la edad dice lo mismo).
	return tr_f("%d años · %s", [v.edad(), Idioma.t("primer semestre") if v.semestre_anio() == 0 else Idioma.t("segundo semestre")])


static func tr_f(plantilla: String, args: Array) -> String:
	return Idioma.t(plantilla) % args


static func rellenar(texto: String, nombres: Dictionary) -> String:
	## Reemplaza {mentor}, {empresario}, {periodista}, {dirigente}, {operador}, {academico}, {rival} y los de tu familia ({pareja}, {hijo}, {madre}) por los nombres ficticios.
	for k in nombres:
		texto = texto.replace("{%s}" % k, String(nombres[k]))
	return texto


static func con_familia(v: CarreraVida, n: Dictionary) -> Dictionary:
	## Los nombres de un hecho más los de tu familia ({pareja}, {hijo}, {madre}), que no cambian en toda la vida.
	return n.merged(CarreraFamilia.nombres(v))


static func evento_txt(v: CarreraVida, id: String, campo: String) -> String:
	## Título o texto de un evento, traducido y con los nombres de tus contactos y tu rival.
	return rellenar(Idioma.t(String(v.evento(id)[campo])), con_familia(v, CarreraEventos.nombres(v)))


static func ley_nombre(v: CarreraVida, id: String) -> String:
	return Idioma.t(String(CarreraMandato.ley(v, id).get("titulo", id)))


static func comision(v: CarreraVida, id: String) -> String:
	return Idioma.t(String(v.cat["congreso"]["comisiones"].get(id, {}).get("nombre", id)))


static func proyecto_nombre(v: CarreraVida, id: String) -> String:
	return Idioma.t(String(CarreraMandato.proyecto(v, id).get("nombre", id)))


static func tipo_contacto(v: CarreraVida, tipo: String) -> String:
	return Idioma.t(String(v.cat["contactos"]["tipos"].get(tipo, {}).get("nombre", tipo)))


static func voto_txt(voto: String) -> String:
	return Idioma.t({"a_favor": "A favor", "en_contra": "En contra", "abstencion": "Abstención"}.get(voto, voto))


static func edad_hecho(v: CarreraVida, h: Dictionary) -> int:
	## Edad en que pasó un hecho: la que guardó el liceo («e», §R24) o la del semestre.
	return int(h["e"]) if h.has("e") else v.edad(int(h["t"]))


static func linea_historia(v: CarreraVida, datos: Dictionary, h: Dictionary) -> String:
	## Un hecho de la historia redactado, con la edad delante.
	var a := String(h["a"])
	var b := String(h["b"])
	var txt := ""
	if String(h["k"]).begins_with("liceo_") or String(h["k"]) == "paes_otra_vez":  # §R24
		return tr_f("%d años · %s", [edad_hecho(v, h), CarreraLiceoUI.linea(v, h)])
	match String(h["k"]):
		"inicio":
			txt = tr_f("Empezaste tu vida adulta en %s. %s.", [region(datos, a), Idioma.t(String(v.cat["origenes"].get(b, {}).get("nombre", b)))])
		"matricula":
			txt = tr_f("Entraste a estudiar %s en un %s.", [nombre_carrera(v, a), nombre_institucion(v, b).to_lower()])
		"titulo":
			txt = tr_f("Te titulaste de %s.", [nombre_carrera(v, a)])
		"abandono":
			txt = tr_f("Dejaste %s tras reprobar demasiados semestres.", [nombre_carrera(v, a)])
		"trabajo":
			txt = tr_f("Empezaste a trabajar: %s.", [Idioma.t(String(v.trabajo(a).get("nombre", a)))])
		"renuncia":
			txt = tr_f("Dejaste tu trabajo: %s.", [Idioma.t(String(v.trabajo(a).get("nombre", a)))])
		"afiliacion":
			txt = Idioma.t("Quedaste como independiente.") if a == "" else tr_f("Te afiliaste a %s.", [partido(datos, a, v)])
		"evento":
			txt = rellenar(Idioma.t(String(v.evento(a)["opciones"][int(b)]["cronica"])), con_familia(v, h.get("n", {})))
		"polemica":
			txt = Idioma.t("Una polémica en redes te pasó la cuenta.")
		"candidatura":
			txt = tr_f("Inscribiste tu candidatura a %s.", [nombre_cargo(v, a).to_lower()])
		"gana":
			if CarreraPolitica.modo(v, a) == "lista":
				txt = tr_f("Ganaste un escaño de %s; tu lista sacó %s.", [nombre_cargo(v, a).to_lower(), votos(float(b))])
			else:
				txt = tr_f("Ganaste la elección a %s con %s de los votos.", [nombre_cargo(v, a).to_lower(), votos(float(b))])
		"pierde":
			if CarreraPolitica.modo(v, a) == "lista":
				txt = tr_f("Tu lista sacó %s, pero no te alcanzó para un escaño de %s.", [votos(float(b)), nombre_cargo(v, a).to_lower()])
			else:
				txt = tr_f("Perdiste la elección a %s con %s de los votos.", [nombre_cargo(v, a).to_lower(), votos(float(b))])
		"fin_cargo":
			txt = tr_f("Terminaste tu periodo como %s.", [nombre_cargo(v, a).to_lower()])
		"presidencia":
			txt = Idioma.t("Inscribiste tu candidatura a la Presidencia de la República.")
		"retiro":
			txt = Idioma.t("Te retiraste de la vida pública.")
		_:
			txt = CarreraHistoria.linea(v, datos, String(h["k"]), a, b)
	return tr_f("%d años · %s", [v.edad(int(h["t"])), txt])


static func efectos(ef: Dictionary) -> String:
	## «Reputación +3 · Red −1 · Ahorros −$0,5 M»: resumen corto de los efectos de una opción.
	var nombres := {"reputacion": "Reputación", "red": "Red", "bienestar": "Bienestar", "apoyo_partido": "Apoyo del partido", "gestion": "Gestión", "ahorros": "Ahorros", "deuda": "Deuda"}
	var partes: PackedStringArray = []
	for k in ["reputacion", "red", "apoyo_partido", "gestion", "bienestar", "ahorros", "deuda"]:
		if ef.has(k) and not is_zero_approx(float(ef[k])):
			var x := float(ef[k])
			var val := ("%s%s" % ["+" if x > 0.0 else "−", plata(absf(x))]) if k in ["ahorros", "deuda"] else Tema.dec_signo(x, 0)
			partes.append("%s %s" % [Idioma.t(String(nombres[k])), val])
	return " · ".join(partes)
