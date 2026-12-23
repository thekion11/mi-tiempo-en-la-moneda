class_name NombresPartido
extends RefCounted
## Nombres de los partidos de la coalición dentro de los textos (editor de escenarios, 22-dic-2026: un escenario puede renombrar
## partidos). Los textos de datos no escriben la sigla ni el nombre de un partido: usan las marcas {sigla} y {partido}, relativas al
## partido de quien habla (p. ej. figuras_entorno.json › «coalicion:<id>» › bio: «Preside el {sigla} ({partido})…»). Se llenan al
## mostrar, con el catálogo vivo de la partida (MotorCoalicion.partidos, que un escenario puede traer cambiado). Si el catálogo no
## tiene ese partido se usan los valores originales de data/coalicion.json, así nunca se ve una marca suelta. Solo texto: no cambia
## la partida ni la huella.
## Orden con el inglés: la interfaz traduce el texto con marcas (la capa data/i18n/en trae las mismas marcas) y después lo llena;
## un texto que sim/ ya llenó en español se traduce con TraduccionPlantillas, que reconoce la plantilla con marcas.

const RUTA := "res://data/coalicion.json"
const MARCAS: Array[String] = ["{sigla}", "{partido}"]

static var _original: Dictionary = {}  # id -> partido de data/coalicion.json (respaldo)
static var _leido := false


static func original() -> Dictionary:
	## Partidos de data/coalicion.json por id, tal como están en el disco ({} si falta el archivo). Respaldo de resolver().
	if not _leido:
		_leido = true
		if FileAccess.file_exists(RUTA):
			var d: Variant = JSON.parse_string(FileAccess.get_file_as_string(RUTA))
			if d is Array:
				for p in d:
					if p is Dictionary and String(p.get("id", "")) != "":
						_original[String(p["id"])] = p
	return _original


static func tiene_marcas(texto: String) -> bool:
	## ¿El texto trae {sigla} o {partido}?
	return texto.contains("{") and (texto.contains(MARCAS[0]) or texto.contains(MARCAS[1]))


static func resolver(texto: String, partido_id: String, catalogo: Dictionary) -> String:
	## Llena {sigla} y {partido} con la sigla y el nombre de `partido_id` en `catalogo` (id -> partido, p. ej. motor.coalicion.partidos).
	## Lo que falte en el catálogo sale de data/coalicion.json; sin ninguno de los dos, la sigla y el nombre se suplen entre sí y, al
	## final, con el id. El resto del texto (y otras marcas) queda igual.
	if not tiene_marcas(texto):
		return texto
	var p: Dictionary = catalogo.get(partido_id, {})
	var o: Dictionary = original().get(partido_id, {})
	var sigla := String(p.get("sigla", ""))
	var nombre := String(p.get("nombre", ""))
	if sigla == "":
		sigla = String(o.get("sigla", ""))
	if nombre == "":
		nombre = String(o.get("nombre", ""))
	if sigla == "":
		sigla = nombre if nombre != "" else partido_id
	if nombre == "":
		nombre = sigla
	return texto.replace(MARCAS[0], sigla).replace(MARCAS[1], nombre)


static func resolver_todo(valor: Variant, partido_id: String, catalogo: Dictionary) -> Variant:
	## resolver() aplicado a cada texto de un valor (textos, listas y diccionarios anidados); devuelve una copia y no toca el original.
	if valor is String:
		return resolver(valor, partido_id, catalogo)
	if valor is Array:
		var a: Array = []
		for x in valor:
			a.append(resolver_todo(x, partido_id, catalogo))
		return a
	if valor is Dictionary:
		var d := {}
		for k in valor:
			d[k] = resolver_todo(valor[k], partido_id, catalogo)
		return d
	return valor


static func figura(f: Dictionary, catalogo: Dictionary) -> Dictionary:
	## Copia de una figura (o de su ficha) con sus textos llenados según su campo «partido»; la misma figura si no tiene partido.
	var pid := String(f.get("partido", ""))
	if pid == "":
		return f
	return resolver_todo(f, pid, catalogo)
