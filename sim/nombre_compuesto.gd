class_name NombreCompuesto
extends RefCounted
## Nombres armados con « · » (la obra de una propuesta es «título · variante», sim/motor_cartas.gd): como un todo no tienen traducción
## registrada, así que se traduce cada parte y se vuelven a unir. Solo presentación; en español (o sin idioma) el nombre queda igual.

const SEPARADOR := " · "


static func traducir(nombre: String) -> String:
	## El nombre en el idioma de la interfaz: entero si tiene traducción; si no, parte por parte (la que no tiene, tal cual).
	## Así el nombre que escribió el jugador no cambia y la variante de la propuesta sí se traduce.
	if nombre == "":
		return nombre
	var entero := String(TranslationServer.translate(nombre))
	if entero != nombre or not nombre.contains(SEPARADOR):
		return entero
	var partes := nombre.split(SEPARADOR)
	for i in range(partes.size()):
		partes[i] = String(TranslationServer.translate(partes[i]))
	return SEPARADOR.join(partes)



static func de_obra(obra: Dictionary, lineas: Array) -> String:
	## El nombre de una obra para mostrar. Si es la obra de una línea del jugador con nombre propio («Esperanza · <variante>»),
	## el nombre que escribió queda tal cual (aunque coincida con una palabra o un título del catálogo) y solo se traduce la variante.
	## Sin línea o sin nombre propio, como `traducir`.
	var nombre := String(obra.get("nombre", ""))
	var id_linea := String(obra.get("linea", ""))
	if id_linea != "" and nombre != "":
		for lj in lineas:
			if String(lj.get("id", "")) != id_linea:
				continue
			var propio := String(lj.get("nombre", "")) + SEPARADOR
			if bool(lj.get("nombre_propio", false)) and nombre.begins_with(propio):
				return propio + traducir(nombre.substr(propio.length()))
			break
	return traducir(nombre)
