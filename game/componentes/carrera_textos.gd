class_name CarreraTextos
extends RefCounted
## Textos de la pantalla del modo «Carrera desde cero» (§R15): historia redactada desde los hechos de CarreraVida (plantilla por tipo),
## razones de rechazo, montos y nombres del catálogo. Solo presentación: la simulación guarda ids, no frases.

static var _cargos_en: Dictionary = {}  # id -> nombre del cargo en inglés (data/i18n/en/carrera_vida.json)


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
	## En inglés se lee por ruta en la capa (cargos.<id>.nombre), no por el texto en español: «Gobernación regional» o
	## «Presidencia de la República» también están en en.po con otro sentido (la oficina, la institución) y ese ganaría.
	var en := _cargo_en(id) if Idioma.ingles() else ""
	return en if en != "" else Idioma.t(String(v.cat["cargos"].get(id, {}).get("nombre", id)))


static func cargo_frase(v: CarreraVida, id: String) -> String:
	## El cargo dentro de una frase («Ejerces la alcaldía», «You serve as president of the Republic»): en español todo en
	## minúscula; en inglés solo la inicial, para no achicar nombres propios.
	var n := nombre_cargo(v, id)
	return n.left(1).to_lower() + n.substr(1) if Idioma.ingles() else n.to_lower()


static func _cargo_en(id: String) -> String:
	if _cargos_en.is_empty():
		var capa: Variant = Datos.leer_json("res://data/i18n/en/carrera_vida.json")
		var t: Dictionary = capa.get("textos", {}) if capa is Dictionary else {}
		for k: String in t:
			if k.begins_with("cargos.") and k.ends_with(".nombre") and k.get_slice_count(".") == 3:
				_cargos_en[k.get_slice(".", 1)] = String(t[k])
	return String(_cargos_en.get(id, ""))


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
			txt = tr_f("Inscribiste tu candidatura a la %s.", [cargo_frase(v, a)])
		"gana":
			if CarreraPolitica.modo(v, a) == "lista":
				txt = tr_f("Ganaste una %s; tu lista sacó %s.", [cargo_frase(v, a), votos(float(b))])
			else:
				txt = tr_f("Ganaste la elección por la %s con %s de los votos.", [cargo_frase(v, a), votos(float(b))])
		"pierde":
			if CarreraPolitica.modo(v, a) == "lista":
				txt = tr_f("Tu lista sacó %s, pero no te alcanzó para una %s.", [votos(float(b)), cargo_frase(v, a)])
			else:
				txt = tr_f("Perdiste la elección por la %s con %s de los votos.", [cargo_frase(v, a), votos(float(b))])
		"fin_cargo":
			txt = tr_f("Terminaste tu periodo en la %s.", [cargo_frase(v, a)])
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
