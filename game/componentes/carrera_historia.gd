class_name CarreraHistoria
extends RefCounted
## «Tu historia» del modo «Carrera desde cero» (§R15 fase 2): redacción de los hechos nuevos (contactos, rival, mudanzas, primarias,
## segunda vuelta, votos en sala, leyes propias, obras), resumen de la vida y capítulos por edad. Solo presentación: la simulación
## guarda ids y la interfaz los cuenta.

const CAPITULOS := [[0, 17, "Antes de los 18"], [18, 24, "Los años de formación"], [25, 34, "Los primeros pasos"], [35, 44, "La madurez política"], [45, 54, "La trayectoria"], [55, 200, "El legado"]]


static func linea(v: CarreraVida, datos: Dictionary, k: String, a: String, b: String) -> String:
	## Hechos de la fase 2 (los de la fase 1 los redacta CarreraTextos.linea_historia).
	match k:
		"contacto":
			return CarreraTextos.tr_f("Conociste a %s (%s), que se sumó a tu red.", [b, CarreraTextos.tipo_contacto(v, a).to_lower()])
		"contacto_pierde":
			return CarreraTextos.tr_f("Perdiste el contacto con %s (%s).", [b, CarreraTextos.tipo_contacto(v, a).to_lower()])
		"mudanza":
			return CarreraTextos.tr_f("Te mudaste de %s a %s.", [CarreraTextos.region(datos, b), CarreraTextos.region(datos, a)])
		"rival":
			var reencuentro := CarreraLiceoUI.reencuentro(v, a)  # §R24: el rival del centro de estudiantes vuelve
			return CarreraTextos.tr_f("Apareció tu rival de generación: %s, de %s.", [a, CarreraTextos.partido(datos, b)]) + ("" if reencuentro == "" else " " + reencuentro)
		"duelo_gana":
			return CarreraTextos.tr_f("Le ganaste a %s en la elección por la %s.", [a, CarreraTextos.nombre_cargo(v, b).to_lower()])
		"duelo_pierde":
			return CarreraTextos.tr_f("%s te ganó en la elección por la %s.", [a, CarreraTextos.nombre_cargo(v, b).to_lower()])
		"primaria_gana":
			return CarreraTextos.tr_f("Ganaste la primaria de tu partido para la %s con %s.", [CarreraTextos.nombre_cargo(v, a).to_lower(), CarreraTextos.votos(float(b))])
		"primaria_pierde":
			return CarreraTextos.tr_f("Perdiste la primaria de tu partido para la %s con %s.", [CarreraTextos.nombre_cargo(v, a).to_lower(), CarreraTextos.votos(float(b))])
		"segunda_vuelta":
			return CarreraTextos.tr_f("Pasaste a segunda vuelta por la %s con %s en la primera.", [CarreraTextos.nombre_cargo(v, a).to_lower(), CarreraTextos.votos(float(b))])
		"ley_propia":
			return CarreraTextos.tr_f("Tu moción en la comisión de %s se convirtió en ley.", [CarreraTextos.comision(v, a)]) if a != "" else Idioma.t("Tu moción se convirtió en ley.")
		"obra":
			return CarreraTextos.tr_f("Inauguraste el proyecto %s.", [CarreraTextos.proyecto_nombre(v, a).to_lower()])
		"proyecto":
			return CarreraTextos.tr_f("Pusiste en marcha el proyecto %s.", [CarreraTextos.proyecto_nombre(v, a).to_lower()])
		"comision":
			return CarreraTextos.tr_f("Entraste a la comisión de %s.", [CarreraTextos.comision(v, a)])
		"voto":
			return CarreraTextos.tr_f("Votaste %s: %s.", [CarreraTextos.voto_txt(b).to_lower(), CarreraTextos.ley_nombre(v, a)])
		"renuncia_cargo":
			return CarreraTextos.tr_f("Renunciaste a la %s.", [CarreraTextos.nombre_cargo(v, a).to_lower()])
		"moneda_asume":  # §R23
			return Idioma.t("Asumiste la Presidencia de la República.")
		"moneda_sale":
			if a == "caida":
				return Idioma.t("Tu gobierno no llegó al final y dejaste La Moneda. Gobierna el otro sector.")
			return Idioma.t("Terminaste tu mandato y dejaste La Moneda. Tu sector sigue gobernando.") if b == "propio" else Idioma.t("Terminaste tu mandato y dejaste La Moneda. Gobierna el otro sector.")
	return CarreraHistoria3.linea(v, k, a, b)


static func capitulo(edad: int) -> String:
	## Título del capítulo de la historia al que pertenece esa edad.
	for c in CAPITULOS:
		if edad >= int(c[0]) and edad <= int(c[1]):
			return Idioma.t(String(c[2]))
	return ""


static func resumen(v: CarreraVida, datos: Dictionary) -> Array[String]:
	## Líneas del resumen de la vida que abre «Tu historia».
	var l: Array[String] = []
	l.append(CarreraTextos.tr_f("%d años, en %s.", [v.edad(), CarreraTextos.region(datos, v.region())]))
	var titulos: Array = (v.st["titulos"] as Array).map(func(t: Dictionary) -> String: return CarreraTextos.nombre_carrera(v, String(t["carrera"])))
	l.append(CarreraTextos.tr_f("Títulos: %s.", [", ".join(titulos) if not titulos.is_empty() else Idioma.t("ninguno")]))
	var cargos: Array = (v.st["cargos"] as Array).map(func(c: Dictionary) -> String: return CarreraTextos.nombre_cargo(v, String(c["cargo"])).to_lower())
	l.append(CarreraTextos.tr_f("Cargos: %s.", [", ".join(cargos) if not cargos.is_empty() else Idioma.t("ninguno todavía")]))
	l.append(CarreraTextos.tr_f("Leyes propias: %d · obras inauguradas: %d · votos en sala: %d.", [(v.st["leyes"] as Array).size(), (v.st["obras"] as Array).size(), (v.st["votos"] as Array).size()]))
	l.append(CarreraTextos.tr_f("Contactos: %d · decisiones difíciles: %d.", [(v.st["contactos"] as Array).size(), (v.st["vistos"] as Array).size()]))
	var r: Dictionary = v.st["rival"]
	if not r.is_empty():
		l.append(CarreraTextos.tr_f("Tu rival, %s: %d duelos, ganaste %d.", [String(r["nombre"]), int(r["duelos"]), int(r["ganados"])]))
	l.append_array(CarreraHistoria3.resumen(v))
	return l
