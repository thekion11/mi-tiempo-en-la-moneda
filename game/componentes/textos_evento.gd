class_name TextosEvento
extends RefCounted
## Descripción de un evento en el idioma en uso. El motor agrega al final la cuenta regresiva o la ventana de oportunidad, así que el texto
## completo no calza con su traducción: se separa, se traduce cada parte y se vuelve a unir. Solo presentación.

const COLAS := [["plazo", "Cuenta regresiva: %d semanas para resolverla antes de que escale. Si la resuelves esta semana, rinde más."],
	["ventana", "Ventana de oportunidad: %d semanas."]]


static func descripcion(ev: Dictionary) -> String:
	var t := String(ev["descripcion"])
	var fin := ""
	for c: Array in COLAS:
		if ev.has(String(c[0])):
			var cola := " " + String(c[1]) % int(ev[String(c[0])])
			if t.contains(cola):
				t = t.replace(cola, "")
				fin += " " + Idioma.t(String(c[1])) % int(ev[String(c[0])])
	return Idioma.t(t) + fin


static func sublineas(ev: Dictionary) -> Array[String]:
	## Bajo el título de un evento: la crisis larga a la que pertenece con su capítulo y cuánto dura o tarda su efecto (DuracionEfecto).
	var res: Array[String] = []
	if ev.has("crisis"):
		res.append(Idioma.t("%s · capítulo %d") % [Idioma.t(String(ev["crisis"]["nombre"])), int(ev["crisis"]["capitulo"])])
	if String(ev.get("duracion", "")) != "":
		res.append(String(ev["duracion"]))
	return res
