class_name FilaIdioma
extends RefCounted
## Selector de idioma de Ajustes (Español / English). El título va en los dos idiomas y los nombres de cada idioma en su
## propia lengua, para que lo encuentre quien no lee el idioma que está puesto.

const TITULO := "Idioma / Language"


## Fila con un botón por idioma; `al_cambiar` se llama después de aplicar y guardar el idioma nuevo.
static func crear(al_cambiar: Callable) -> VBoxContainer:
	var col := FilasOpciones.selector(TITULO, Idioma.NOMBRES, Idioma.indice(), func(i: int) -> void:
		if Idioma.CODIGOS[i] == Idioma.actual:
			return
		Ajustes.idioma = Idioma.CODIGOS[i]
		Ajustes.guardar()
		Idioma.aplicar(Ajustes.idioma)
		Feedback.sonar("toque")
		al_cambiar.call())
	col.name = "FilaIdioma"
	col.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED  # «Español» y «English» nunca se traducen
	return col


static func rehacer(principal: Node) -> void:
	## Tras cambiar el idioma, la pantalla de abajo se vuelve a armar (el menú, o el día sin repetir los eventos), porque
	## los textos armados con formato no se traducen solos.
	if principal == null:
		return
	if principal.get("motor") == null and principal.has_method("mostrar_menu"):
		principal.mostrar_menu.call_deferred()
	elif principal.get("_pantalla") is PantallaDia and principal.has_method("mostrar_dia"):
		principal.mostrar_dia.call_deferred(false)
