class_name Idioma
extends RefCounted
## Idioma de la interfaz (Español / English). Solo presentación: nada de aquí entra en sim/, en el guardado ni en la huella.
##
## - Textos de la interfaz: catálogo gettext `game/i18n/en.po` (msgid = texto en español), cargado por project.godot
##   (internationalization/locale/translations). Las etiquetas y botones se traducen solos (auto_translate de Godot);
##   los textos armados con formato usan `tr("… %s …") % x` (o `Idioma.t()` en funciones estáticas).
## - Textos de data/: capa paralela `data/i18n/en/<archivo>.json` por id y campo (IdiomaDatos), que se registra como una
##   Translation más; lo que falta cae al español.
## - Partida nueva: se elige por el idioma del sistema; luego manda lo guardado en Ajustes.

const CODIGOS: Array[String] = ["es", "en"]
const NOMBRES: Array[String] = ["Español", "English"]  # cada idioma con su propio nombre: nunca se traducen
const CERCANOS_AL_ESPANOL: Array[String] = ["es", "pt", "ca", "gl", "it"]  # quien lee estos idiomas entiende mejor el original

static var actual: String = "es"


static func por_defecto(idioma_so: String, headless: bool) -> String:
	## Idioma de la primera vez: el del sistema si es inglés u otro lejano del español; español si es cercano.
	## Las pruebas headless parten siempre en español (el equipo de CI suele estar en inglés).
	if headless:
		return "es"
	return "es" if idioma_so.to_lower().left(2) in CERCANOS_AL_ESPANOL else "en"


static func aplicar(codigo: String) -> void:
	## Cambia el idioma de toda la interfaz. Las etiquetas con texto fijo se traducen al instante; lo armado con formato se
	## vuelve a armar al reabrir la pantalla (PantallaAjustes la reabre junto con el menú o el día).
	actual = codigo if codigo in CODIGOS else "es"
	IdiomaDatos.cargar(actual)  # en español solo devuelve los textos de presentación originales (prensa, finales, voz escrita…)
	TranslationServer.set_locale(actual)


static func ingles() -> bool:
	return actual == "en"


static func t(texto: String) -> String:
	## `tr()` para funciones estáticas (donde no hay objeto). Sin traducción devuelve el texto tal cual.
	return String(TranslationServer.translate(texto))


static func obra(nombre: String) -> String:
	## Nombre de una obra. Las del Comité son «proyecto · variante» y cada parte tiene su propia traducción.
	var r := t(nombre)
	return " · ".join(Array(nombre.split(" · ")).map(func(p: String) -> String: return t(p))) if r == nombre and nombre.contains(" · ") else r


static func ref(texto: String) -> String:
	## Traduce la «ref» que el estado guarda en español. Si va en minúscula dentro de la frase (el tema «seguridad» del foco de la
	## semana) y no tiene traducción tal cual, prueba con mayúscula inicial y devuelve la traducción también en minúscula.
	var r := t(texto)
	if r != texto or texto == "" or texto.left(1) == texto.left(1).to_upper():
		return r
	var m := t(texto.left(1).to_upper() + texto.substr(1))
	return texto if m == texto.left(1).to_upper() + texto.substr(1) else m.left(1).to_lower() + m.substr(1)


static func indice() -> int:
	return maxi(0, CODIGOS.find(actual))
