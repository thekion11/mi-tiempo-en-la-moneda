class_name NombresEstacion
extends RefCounted
## Sugerencias de nombre para las estaciones de una línea nueva a partir de lo que hay cerca (lugares conocidos y estaciones reales
## de Metro): «Parque Bicentenario», «Matta Oriente», o el de la estación con que combina… Solo mira datos del mapa; el jugador
## puede cambiar cualquier nombre.

const M_ANCHO := 26003.0
const M_ALTO := 21128.0
const RADIO_LUGAR_M := 900.0
const RADIO_ESTACION_M := 2600.0
const COMBINA_M := 300.0  # una estación nueva a menos de esto de una existente es combinación y toma su nombre (pasillo de combinación)
const RADIO_COMUNA_LEJOS_M := 15000.0  # sin comuna a menos de RADIO_COMUNA_M: la más cercana hasta esta distancia
const RADIO_COMUNA_M := 3500.0  # sin lugar ni estación cerca, el nombre de la comuna si su centro queda a menos de esto
const LARGO_MAX := 22  # largo de un nombre sugerido, antes del número que lo desambigua
const LARGO_COMBINACION := 26  # el nombre de una estación existente no se corta (el juego guarda hasta 26)
const ARTICULOS := ["de", "del", "la", "las", "los", "el", "y"]


static func metros(a: Array, b: Array) -> float:
	## Distancia en metros entre dos puntos del plano 0..1 del mapa de Santiago.
	return Vector2((float(a[0]) - float(b[0])) * M_ANCHO, (float(a[1]) - float(b[1])) * M_ALTO).length()


static func _cardinal(desde: Array, hasta: Array) -> String:
	var dx := (float(hasta[0]) - float(desde[0])) * M_ANCHO
	var dy := (float(hasta[1]) - float(desde[1])) * M_ALTO  # el plano crece hacia el sur
	if absf(dx) >= absf(dy):
		return Idioma.t("Oriente") if dx > 0.0 else Idioma.t("Poniente")
	return Idioma.t("Sur") if dy > 0.0 else Idioma.t("Norte")


static func sugerir(posiciones: Array) -> Array[String]:
	## Un nombre por posición (x, y en el plano 0..1), sin repetir dentro de la línea. Como en el Metro, una estación a menos de
	## COMBINA_M de una existente es una combinación y lleva su nombre (Baquedano, Plaza de Armas). Si no, el lugar conocido más
	## cercano (que no sea el nombre de otra estación), la estación más cercana con su punto cardinal («Las Rejas Poniente») o la
	## comuna; si no hay nada, «Estación N».
	var d := UrbanoBase.datos()
	var reales := {}
	for e in d.get("estaciones", []):
		reales[String(e["n"])] = true
	var res: Array[String] = []
	var usados := {}
	for k in range(posiciones.size()):
		var p: Array = posiciones[k]
		var base := ""
		var comb := combina_con(p)
		if not comb.is_empty():
			base = String(comb[0]["n"])
		if base == "":
			base = _lugar(p, d, reales)
		if base == "":
			var mejor_s := RADIO_ESTACION_M
			for e in d.get("estaciones", []):
				var ds := metros(p, e["p"])
				var punto := _cardinal(e["p"], p)
				var corto := acortar(String(e["n"]), LARGO_MAX - punto.length() - 1)  # se acorta el nombre, no el punto
				var cand := "%s %s" % [corto, punto]
				var entero := (" " + String(e["n"])).ends_with(" " + corto)  # en palabras enteras: nunca «Latinoamerican Oriente»
				entero = entero and not corto.get_slice(" ", corto.get_slice_count(" ") - 1) in ["Norte", "Sur", "Oriente", "Poniente"]  # ni «Campus Oriente Oriente»
				if ds < mejor_s and entero and not reales.has(cand):  # «Ñuble Poniente» ya es otra estación: no se repite lejos de ella
					mejor_s = ds
					base = cand
		for radio in [RADIO_COMUNA_M, RADIO_COMUNA_LEJOS_M]:  # la comuna con su rumbo («Pudahuel Norponiente»); lejos, la más cercana
			var c := _comuna_y_centro(p, radio) if base == "" else []
			if not c.is_empty():
				var con_punto := "%s %s" % [c[0], _cardinal8(c[1], p)]
				if con_punto.length() > LARGO_MAX:  # el rumbo de 4 direcciones solo si el de 8 no cabe («Cerro Navia Norte»)
					con_punto = "%s %s" % [c[0], _cardinal(c[1], p)]
				if not reales.has(con_punto) and con_punto.length() <= LARGO_MAX:
					base = con_punto  # si ya está en la línea, lleva número abajo («Pudahuel Poniente 2»)
				elif not reales.has(String(c[0])) and not usados.has(String(c[0])):
					base = String(c[0])
		if base == "":
			base = Idioma.t("Estación %d") % (k + 1)
		base = acortar(base, LARGO_COMBINACION) if not comb.is_empty() else base.left(LARGO_MAX)  # una combinación, en palabras enteras
		var nombre := base
		var n := 2
		while usados.has(nombre):
			nombre = "%s %d" % [base, n]
			n += 1
		usados[nombre] = true
		res.append(nombre)
	return res


static func combina_con(p: Array) -> Array:
	## Estaciones existentes (abiertas o futuras, del mapa) a menos de COMBINA_M de p, de la más cercana a la más lejana:
	## [{n, l: Array de líneas, p, m}]. Las mismas que la inauguración dibuja como combinación.
	var res: Array = []
	for e in UrbanoBase.datos().get("estaciones", []):
		var m := metros(p, e["p"])
		if m < COMBINA_M:
			res.append({"n": String(e["n"]), "l": e.get("l", []), "p": e["p"], "m": m})
	res.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return float(a["m"]) < float(b["m"]))
	return res


static func candidatos(p: Array) -> Array[String]:
	## Todos los nombres que le calzan a una estación en `p`, del mejor al peor: los lugares cercanos, las estaciones reales de alrededor con su
	## punto cardinal y su comuna. Ninguno es el de una estación real. Para quien prefiere otro nombre antes que numerar el primero.
	var d := UrbanoBase.datos()
	var reales := {}
	for e in d.get("estaciones", []):
		reales[String(e["n"])] = true
	var res: Array[String] = []
	for x in [["lugares", RADIO_LUGAR_M], ["estaciones", RADIO_ESTACION_M]]:
		var cerca: Array = []
		for l in d.get(x[0], []):
			var m := metros(p, l["p"])
			if m < float(x[1]):
				cerca.append([m, String(l["n"]) if x[0] == "lugares" else "%s %s" % [l["n"], _cardinal(l["p"], p)]])
		cerca.sort_custom(func(a: Array, b: Array) -> bool: return float(a[0]) < float(b[0]))
		for c in cerca:
			if not reales.has(c[1]) and not res.has(c[1]):
				res.append(c[1])
	var com := _comuna_y_centro(p, RADIO_COMUNA_LEJOS_M)
	if not com.is_empty():
		res.append("%s %s" % [com[0], _cardinal8(com[1], p)])
	return res


static func acortar(nombre: String, largo: int) -> String:
	## «Hernando de Magallanes» en 12 letras: «Magallanes» (se quitan palabras del principio, no se corta una palabra).
	var palabras := nombre.split(" ", false)
	var quitadas := 0
	while palabras.size() > 1 and " ".join(palabras).length() > largo:
		palabras.remove_at(0)
		quitadas += 1
	while quitadas > 0 and palabras.size() > 1 and ARTICULOS.has(palabras[0].to_lower()):
		palabras.remove_at(0)  # sin dejar un «de» o «la» suelto al principio («La Florida» entera sí lo conserva)
	return " ".join(palabras).left(largo)


static func _lugar(p: Array, d: Dictionary, reales: Dictionary) -> String:
	var mejor := RADIO_LUGAR_M
	var res := ""
	for l in d.get("lugares", []):
		var m := metros(p, l["p"])
		if m < mejor and not reales.has(String(l["n"])):
			mejor = m
			res = String(l["n"])
	return res


static func _comuna_y_centro(p: Array, radio: float) -> Array:
	## [nombre, centro en el plano] de la comuna más cercana, si su centro queda a menos de `radio` metros; si no, [].
	var bb: Array = UrbanoBase.datos().get("bbox", [-70.8, -33.57, -70.52, -33.38])
	var mejor := radio
	var res: Array = []
	for c in RecorridoTrazado.COMUNAS:
		var q := [(float(c[2]) - float(bb[0])) / (float(bb[2]) - float(bb[0])), (float(bb[3]) - float(c[1])) / (float(bb[3]) - float(bb[1]))]
		var m := metros(p, q)
		if m < mejor:
			mejor = m
			res = [String(c[0]), q]
	return res


static func _cardinal8(desde: Array, hasta: Array) -> String:
	## Uno de ocho rumbos (Norte, Nororiente, Oriente…) de `desde` a `hasta`.
	var ang := atan2((float(hasta[1]) - float(desde[1])) * M_ALTO, (float(hasta[0]) - float(desde[0])) * M_ANCHO)  # y crece hacia el sur
	var rumbos := ["Oriente", "Suroriente", "Sur", "Surponiente", "Poniente", "Norponiente", "Norte", "Nororiente"]
	return Idioma.t(rumbos[posmod(roundi(ang / (PI / 4.0)), 8)])
