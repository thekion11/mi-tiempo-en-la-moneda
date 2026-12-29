class_name NombresEstacion
extends RefCounted
## Sugerencias de nombre para las estaciones de una línea nueva a partir de lo que hay cerca (lugares conocidos y estaciones reales
## de Metro): «Parque Bicentenario», «Matta Oriente»… Solo mira datos del mapa; el jugador puede cambiar cualquier nombre.

const M_ANCHO := 26003.0
const M_ALTO := 21128.0
const RADIO_LUGAR_M := 900.0
const RADIO_ESTACION_M := 2600.0


static func _metros(a: Array, b: Array) -> float:
	return Vector2((float(a[0]) - float(b[0])) * M_ANCHO, (float(a[1]) - float(b[1])) * M_ALTO).length()


static func _cardinal(desde: Array, hasta: Array) -> String:
	var dx := (float(hasta[0]) - float(desde[0])) * M_ANCHO
	var dy := (float(hasta[1]) - float(desde[1])) * M_ALTO  # el plano crece hacia el sur
	if absf(dx) >= absf(dy):
		return Idioma.t("Oriente") if dx > 0.0 else Idioma.t("Poniente")
	return Idioma.t("Sur") if dy > 0.0 else Idioma.t("Norte")


static func candidatos(p: Array) -> Array[String]:
	## Nombres para una estación en `p` (x, y en el plano 0..1), del que más le calza al que menos: los lugares cercanos y después las estaciones
	## reales de alrededor, con su punto cardinal («Matta Oriente»). Ninguno es el de una estación real.
	var d := UrbanoBase.datos()
	var reales := {}
	for e in d.get("estaciones", []):
		reales[String(e["n"])] = true
	var res: Array[String] = []
	for x in [["lugares", RADIO_LUGAR_M], ["estaciones", RADIO_ESTACION_M]]:
		var cerca: Array = []
		for l in d.get(x[0], []):
			var m := _metros(p, l["p"])
			if m < float(x[1]):
				cerca.append([m, String(l["n"]) if x[0] == "lugares" else "%s %s" % [l["n"], _cardinal(l["p"], p)]])
		cerca.sort_custom(func(a: Array, b: Array) -> bool: return float(a[0]) < float(b[0]))
		for c in cerca:
			if not reales.has(c[1]) and not res.has(c[1]):
				res.append(c[1])
	return res


static func en_letrero(t: String, tope: int = 26) -> String:
	## El nombre en las letras que caben, sin cortar palabras: se quitan del principio y se conserva el punto cardinal («Hernando de
	## Magallanes Poniente» queda «Magallanes Poniente»).
	var palabras := t.split(" ", false)
	var quito := false
	while palabras.size() > 1 and " ".join(palabras).length() > tope:
		palabras.remove_at(0)
		quito = true
	while quito and palabras.size() > 1 and palabras[0] in ["de", "del", "la", "las", "los", "el", "y"]:
		palabras.remove_at(0)
	return " ".join(palabras).left(tope)


static func sugerir(posiciones: Array) -> Array[String]:
	## Un nombre por posición, sin repetir dentro de la línea y sin coincidir con una estación real.
	var res: Array[String] = []
	for k in range(posiciones.size()):
		var c := candidatos(posiciones[k])
		if c.is_empty():
			c.append(Idioma.t("Estación %d") % (k + 1))
		var nombre := ""
		for x in c:
			if nombre == "" and not res.has(en_letrero(x)):
				nombre = en_letrero(x)
		var n := 2
		while nombre == "" or res.has(nombre):
			nombre = "%s %d" % [en_letrero(c[0], 23), n]
			n += 1
		res.append(nombre)
	return res
