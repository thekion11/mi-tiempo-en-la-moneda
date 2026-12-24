class_name TextosEpoca
extends RefCounted
## Textos de los modos de época que arma sim/ en español (§FD; docs/EPOCAS.md «Modos»): lo que vino después en la historia real
## (`historia_siguiente`, EpocaModos.historia_siguiente) y el rival genérico de «Enfrentar al presidente real» (`rival.nombre` cuando el
## nombre real no es utilizable). Viajan como texto dentro del escenario, así que aquí se reconocen por su plantilla, como ErroresEscenario,
## y se traducen con game/i18n/en.po. Las plantillas son las de tools/epocas_neutros.json › escenario.modos (indice.json) con {x} cambiado
## por %s o %d: si cambian allá, cambian aquí (tests/test_epocas_modos_revision.gd traduce el texto de los 79 gobiernos y lo revisa).
## Solo presentación: no lee data/epocas, así una partida reproducida o importada se ve igual.

## «historia» e «historia_salto», solas o con «historia_otra_epoca» al final.
const PLANTILLAS: Array[String] = [
	"En la historia real, después vino %s: %s.",
	"En la historia real, después vino %s: %s. Con ese gobierno empezó otra época: %s.",
	"En esta colección, lo siguiente es %s; entre medio hubo otros gobernantes.",
	"En esta colección, lo siguiente es %s; entre medio hubo otros gobernantes. Con ese gobierno empezó otra época: %s.",
]
## «siguiente» y «siguiente_sin_nombre»; el resto de las piezas (cómo llegó, el título de la época, «historia_en_curso» y el rival
## genérico) se traduce entero con en.po.
const PIEZAS: Array[String] = ["el gobierno de %s, desde %d", "la presidencia %s"]


static func historia(t: String) -> String:
	## Lo que vino después, en el idioma de la interfaz (en español, tal cual; un texto que no calza con ninguna plantilla, también).
	return ErroresEscenario.traducir(t, PLANTILLAS, PIEZAS)


static func nombre(n: String) -> String:
	## Nombre del rival o del gobernante para ponerlo dentro de una frase: el rival genérico («la candidatura que ganó la elección real»)
	## se traduce; un nombre propio queda igual.
	return Idioma.t(n)


static func titulo(n: String) -> String:
	## El mismo nombre como encabezado (quién habla en un debate): con mayúscula inicial.
	var t := nombre(n)
	return t.left(1).to_upper() + t.substr(1)


static func corto(n: String) -> String:
	## Nombre corto (AgendasElenco.nombre_corto, sin el segundo apellido) para un nombre propio; una descripción (empieza con minúscula,
	## como el rival genérico) va entera, porque quitarle la última palabra la deja sin sentido.
	if n != "" and n.left(1) != n.left(1).to_upper():
		return nombre(n)
	return AgendasElenco.nombre_corto(n)


static func fuente(f: String) -> String:
	## Fuente de un texto de época en el idioma de la interfaz. Las de cartas, ramas, medidor y finales están enteras en la capa
	## (data/i18n/en/epocas_*.json); la de un evento de época se arma «{institucion}: {titulo}» (sim/epoca_eventos.gd): se traduce la
	## institución y el título del documento queda en su idioma original, como se cita.
	var t := Idioma.t(f)
	if t != f or not f.contains(": "):
		return t
	var i := f.find(": ")
	return Idioma.t(f.left(i)) + f.substr(i)
