class_name TextoEs
extends RefCounted
## Arreglos de redacción de los textos que sim/ arma llenando plantillas (R1-contenido, 22-dic-2026): «de el terremoto» -> «del terremoto»,
## «a el Maule» -> «al Maule». Solo el artículo en minúscula: el que va con mayúscula es parte de un nombre propio («de El Salvador»,
## «a El Productor del Festival») y la norma no lo contrae.


static func contraer(t: String) -> String:
	## Contracciones del español en un texto ya armado. Idempotente.
	if not (t.contains("e el ") or t.contains("a el ")):  # todo lo que se contrae contiene una de las dos
		return t
	var r := t.replace(" de el ", " del ").replace(" a el ", " al ").replace("(de el ", "(del ").replace("(a el ", "(al ")
	for par in [["De el ", "Del "], ["de el ", "del "], ["A el ", "Al "]]:
		if r.begins_with(par[0]):
			return par[1] + r.substr(String(par[0]).length())
	return r


static func contraer_evento(e: Dictionary) -> void:
	## Aplica `contraer` al título y a la descripción de un evento de la semana (solo si cambian).
	for k in ["titulo", "descripcion"]:
		var v: Variant = e.get(k)
		if v is String and (v.contains("e el ") or v.contains("a el ")):  # = la salida rápida de contraer(), sin llamarla
			var c := contraer(v)
			if c != v:
				e[k] = c


const _DEBILES: Array[String] = ["de", "del", "la", "el", "los", "las", "y", "e", "o", "u", "en", "a", "al", "para", "por", "con", "un", "una", "que", "su", "sus"]


static func recortar(t: String, n: int) -> String:
	## `t` en a lo más `n` letras: corta en el último espacio (nunca a mitad de palabra), sin dejar al final una preposición, un artículo
	## ni puntuación suelta, y marca el corte con «…». Si no hay espacio antes de `n`, corta la palabra.
	if t.length() <= n:
		return t
	var corte := t.left(n - 1)
	var i := corte.rfind(" ")
	if i > 0:
		corte = corte.left(i)
	var palabras := corte.split(" ")
	while palabras.size() > 1 and _DEBILES.has(palabras[palabras.size() - 1].to_lower()):
		palabras.remove_at(palabras.size() - 1)
	return " ".join(palabras).rstrip(" ,.;:-(«") + "…"
