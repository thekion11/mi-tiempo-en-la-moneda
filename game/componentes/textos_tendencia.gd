class_name TextosTendencia
extends RefCounted
## Textos de la tendencia del día (data/prensa.json › tendencia): la etiqueta (#…) armada con lo que originó la tendencia, de dónde
## nació, el nombre y la explicación de cada respuesta, la reacción de cada periodista y cómo terminó la de la semana pasada. Solo
## presentación: TendenciaRedes guarda claves y referencias. La plantilla se elige con el hash de la semana (se lee igual cada vez).

const _NADA := {}
const _VACIAS := ["de", "del", "la", "el", "los", "las", "y", "en", "a", "para", "por", "con", "un", "una", "al", "e", "o", "ministerio", "ministra", "ministro", "región", "regional"]


static func datos() -> Dictionary:
	## data/prensa.json › tendencia ({} si falta).
	return TextosPrensa.datos().get("tendencia", _NADA)


static func ref(r: String) -> String:
	## Texto legible de la referencia (claves «@…» de la tendencia o de la prensa; el resto, tal cual).
	if r.begins_with("@"):
		var t := String(datos().get("refs", _NADA).get(r, ""))
		return t if t != "" else TextosPrensa.ref(r)
	return Idioma.ref(r)  # la «ref» del estado va en español: se traduce al mostrarla


static func camello(s: String, max_palabras: int = 3) -> String:
	## «Reforma de pensiones» -> «ReformaPensiones»: palabras con mayúscula inicial, sin las vacías, sin signos, hasta `max_palabras`.
	var out := ""
	var n := 0
	for w in s.replace("«", " ").replace("»", " ").replace(",", " ").replace(".", " ").replace(":", " ").replace("-", " ").replace("'", " ").split(" ", false):
		var p := String(w)
		if _VACIAS.has(p.to_lower()) or n >= max_palabras:
			continue
		out += p.left(1).to_upper() + p.substr(1)
		n += 1
	return out


static func etiqueta(t: Dictionary) -> String:
	## Etiqueta de la tendencia («#No…», «#ChileYPerú»…).
	var tp: Dictionary = datos().get("tipos", _NADA).get(String(t.get("tipo", "")), _NADA)
	var lista: Array = tp.get("etiquetas", ["#LaMoneda"])
	var s := String(lista[int(t.get("h", 0)) % lista.size()])
	var r := ref(String(t.get("ref", "")))
	return s.replace("{ref}", camello(r) if r != "" else "LaMoneda")


static func origen(t: Dictionary) -> String:
	## De dónde nació la tendencia (una frase).
	var tp: Dictionary = datos().get("tipos", _NADA).get(String(t.get("tipo", "")), _NADA)
	return String(tp.get("origen", "")).replace("{ref}", ref(String(t.get("ref", ""))))


static func clase(c: String) -> String:
	return String(datos().get("clases", _NADA).get(c, c))


static func respuesta(id: String) -> String:
	## Nombre de una respuesta («Pedir disculpas»).
	return String(datos().get("respuestas", _NADA).get(id, _NADA).get("texto", id))


static func respuesta_desc(id: String) -> String:
	return String(datos().get("respuestas", _NADA).get(id, _NADA).get("descripcion", ""))


static func reaccion(tono: String, h: int) -> String:
	## Lo que dice un periodista según su tono («favorable», «neutral», «hostil» o «sin_respuesta»).
	var l: Array = datos().get("reacciones", _NADA).get(tono, [""])
	return String(l[h % l.size()])


static func resultado(ant: Dictionary, efectos_txt: String) -> String:
	## Cómo terminó la tendencia de la semana pasada.
	var r: Dictionary = datos().get("resultado", _NADA)
	var k := "apagada"
	if bool(ant.get("viral", false)):
		var suma := 0.0
		for ef in ant.get("efectos", []):
			suma += float(ef["delta"]) if String(ef["ind"]) != "tension" else -float(ef["delta"])
		k = "viral_favor" if suma > 0.0 else "viral"
	return String(r.get(k, "")).replace("{etiqueta}", etiqueta(ant)).replace("{efectos}", efectos_txt)
