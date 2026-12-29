class_name TextosPrensa
extends RefCounted
## Textos de la prensa y las encuestas (data/prensa.json): nombre y línea de cada medio, titulares por estilo, hecho y tono, columnas y
## nombres de encuestadoras y temas. Solo presentación (no entra en la huella): MotorPrensa guarda claves y referencias, y aquí se arma el
## texto. La plantilla se elige con el hash de la edición, así el mismo titular se lee igual cada vez que se abre.

const RUTA := "res://data/prensa.json"
const _NADA := {}
const SEP_LISTA := "|"  # separa los nombres de una «ref» que es una lista (las regiones de una gira)

static var _datos: Dictionary = {}
static var _datos_es: Dictionary = {}  # el original en español (IdiomaDatos cambia _datos por su copia traducida)


static func datos() -> Dictionary:
	## Contenido de data/prensa.json ({} si falta).
	if _datos.is_empty() and FileAccess.file_exists(RUTA):
		var d: Variant = JSON.parse_string(FileAccess.get_file_as_string(RUTA))
		if d is Dictionary:
			_datos = d
	return _datos


static func datos_es() -> Dictionary:
	## data/prensa.json en español, sin la copia traducida: para textos que entran al estado de la partida (no cambian con el idioma).
	if _datos_es.is_empty() and FileAccess.file_exists(RUTA):
		var d: Variant = JSON.parse_string(FileAccess.get_file_as_string(RUTA))
		if d is Dictionary:
			_datos_es = d
	return _datos_es


static func medio(id: String) -> Dictionary:
	## {nombre, linea, tipo, descripcion} del medio.
	return datos().get("medios", _NADA).get(id, _NADA)


static func nombre_medio(id: String) -> String:
	## Nombre del medio («El Vocero Nacional»).
	return String(medio(id).get("nombre", id))


static func tono(t: String) -> String:
	## «A favor», «Neutral» o «En contra».
	return String(datos().get("tonos", _NADA).get(t, t))


static func ref(r: String) -> String:
	## Texto de una referencia: tal cual, el de data/prensa.json › refs si es una clave «@…», o una lista «A|B|C» unida como «A, B y C»
	## («A, B and C» en inglés).
	if r.begins_with("@"):
		return String(datos().get("refs", _NADA).get(r.substr(1), ""))
	return lista(Array(r.split(SEP_LISTA))) if SEP_LISTA in r else r


static func lista(partes: Array) -> String:
	## «A», «A y B», «A, B y C» («and» en inglés): el último nombre va con la conjunción, los demás con coma.
	if partes.size() <= 1:
		return "".join(partes)
	return ", ".join(partes.slice(0, partes.size() - 1)) + (" and " if RelatoDesenlace.ingles() else " y ") + String(partes[partes.size() - 1])


static func cifra(x: float, r: String = "") -> String:
	## Número con coma decimal (punto en inglés; un decimal si no es entero) y la unidad del indicador si la tiene.
	var s := str(int(x)) if is_equal_approx(x, roundf(x)) else String.num(x, 1).replace(".", "." if RelatoDesenlace.ingles() else ",")
	var u := String(datos().get("unidades", _NADA).get(r.substr(1), "")) if r.begins_with("@") else ""
	return s if u == "" else s + " " + u


static func _mayuscula(s: String) -> String:
	if s.begins_with("¡") and s.length() > 1:
		return "¡" + s.substr(1, 1).to_upper() + s.substr(2)
	return s.left(1).to_upper() + s.substr(1) if s != "" else s


static func _plantilla(estilo: String, tipo: String, t: String) -> Array:
	var tit: Dictionary = datos().get("titulares", _NADA)
	var l: Variant = tit.get(estilo, _NADA).get(tipo, _NADA).get(t)
	if l == null:
		l = tit.get("base", _NADA).get(tipo, _NADA).get(t, [])
	return l


static func titular(t: Dictionary, estilo: String) -> String:
	## Titular de un medio: plantilla de su estilo (o la base) para el hecho y el tono, con la referencia y la cifra puestas.
	var lista := _plantilla(estilo, String(t["tipo"]), String(t["tono"]))
	if lista.is_empty():
		return ref(String(t["ref"]))
	var s := String(lista[int(t["h"]) % lista.size()])
	var r := String(t["ref"])
	var rt := ref(r)
	var i := s.find("{ref}")
	if i > 0 and not r.begins_with("@") and (datos().get("citar", []) as Array).has(String(t["tipo"])) and not s.substr(i - 2, 2) in [": ", "! "]:
		rt = "«%s»" % rt  # título de una ley o de un evento en medio de la frase: entre comillas, como en la prensa
	s = s.replace("{ref}", rt).replace("{cifra}", cifra(float(t.get("cifra", 0.0)), r))
	s = s.replace("{cat}", String(datos().get("categorias", _NADA).get(String(t.get("cat", "")), "")))
	return _mayuscula(TextoEs.contraer(s))


static func columna(c: Dictionary) -> Dictionary:
	## {titulo, cuerpo, tema} de una columna de opinión (vacío si no hay).
	if c.is_empty():
		return {}
	var col: Dictionary = datos().get("columnas", _NADA)
	var tema := String(col.get("temas", _NADA).get(String(c["tema"]), "la agenda del gobierno"))
	var tits: Array = col.get("titulo", _NADA).get(String(c["tono"]), [""])
	var cuerpos: Array = col.get("cuerpo", _NADA).get(String(c["tono"]), [""])
	var h := int(c["h"])
	return {"titulo": _mayuscula(TextoEs.contraer(String(tits[h % tits.size()]).replace("{tema}", tema))),
		"cuerpo": _mayuscula(TextoEs.contraer(String(cuerpos[(h / 7) % cuerpos.size()]).replace("{tema}", tema))), "tema": tema}  # «de el gabinete» -> «del gabinete»


static func encuestadora(id: String) -> Dictionary:
	## {nombre, metodo} de la encuestadora.
	return datos().get("encuestadoras", _NADA).get(id, _NADA)


static func tema(id: String) -> String:
	## Nombre del tema de las encuestas («Seguridad»).
	return String(datos().get("temas", _NADA).get(id, id))


static func cadencia(n: int) -> String:
	## «semanal», «quincenal» o «mensual».
	return String(datos().get("cadencias", _NADA).get(str(n), "cada %d semanas" % n))


static func tema_original(id: String) -> String:
	## Nombre del tema en el español de data/prensa.json, aunque el juego esté en otro idioma (lo que se guarda en el estado no cambia con el idioma).
	return String(datos_es().get("temas", _NADA).get(id, id))
