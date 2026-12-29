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
