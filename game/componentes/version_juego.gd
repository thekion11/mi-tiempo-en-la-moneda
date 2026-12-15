class_name VersionJuego
extends RefCounted
## Número de versión visible (lista de cambios para el Fondo Audiovisual, punto 1: build de evaluación con versión a la vista). La fuente
## única es `application/config/version` de project.godot; tools/check_version.py exige que export_presets.cfg (Android y Windows) y
## data/version.json digan lo mismo. Se muestra en el pie del menú y al final de Ajustes.


## Versión del proyecto («0.9.5»), o «?» si falta.
static func numero() -> String:
	var v := String(ProjectSettings.get_setting("application/config/version", ""))
	return v if v != "" else "?"


## Rótulo para la pantalla: «Versión 0.9.5».
static func texto() -> String:
	return Idioma.t("Versión %s") % numero()


## Etiqueta pequeña con la versión (letra 10, color suave), con nombre fijo para las pruebas.
static func etiqueta() -> Label:
	var l := Tema.etiqueta_corta(texto(), 10, Tema.TEXTO_SUAVE)
	l.name = "VersionJuego"
	return l
