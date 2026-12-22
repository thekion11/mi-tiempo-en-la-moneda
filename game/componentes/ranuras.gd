class_name Ranuras
extends RefCounted
## Ranuras de guardado (decisión 11 del 7-dic-2026): tres partidas independientes. La ranura 1 usa los nombres de
## siempre (guardado.json, .bak, .cache), así que el guardado que ya tenía el jugador ES la ranura 1 sin mover ni
## copiar nada: la migración no puede perderlo. Las ranuras 2 y 3 usan guardado_2.* y guardado_3.*.
## Cambiar de ranura vale desde el menú: la partida en curso sigue guardándose donde se abrió (Main.mostrar_menu).

const CANTIDAD := 3


## Ruta del archivo `ext` («json», «bak» o «cache») de la ranura `n`.
static func archivo(n: int, ext: String, prefijo: String = "user://") -> String:
	return prefijo + ("guardado.%s" % ext if n <= 1 else "guardado_%d.%s" % [n, ext])


static func guardado(n: int) -> String:
	return archivo(n, "json")


static func respaldo(n: int) -> String:
	return archivo(n, "bak")


static func cache(n: int) -> String:
	return archivo(n, "cache")


## Resumen de una ranura para la pantalla de Opciones: «Vacía» o el partido y las semanas jugadas.
static func resumen(n: int) -> String:
	var ruta := guardado(n)
	if not FileAccess.file_exists(ruta):
		return Idioma.t("Vacía")
	var g: Variant = JSON.parse_string(FileAccess.get_file_as_string(ruta))
	if not (g is Dictionary) or not (g.get("entradas") is Array):
		return Idioma.t("Guardado dañado")
	var semanas := 0
	for e in g["entradas"]:
		if e is Dictionary and String(e.get("tipo", "")) == "cerrar":
			semanas += 1
	var partido: Variant = g.get("partido")
	var sigla := String(partido.get("sigla", "")) if partido is Dictionary else ""
	return "%s · %d %s" % [sigla if sigla != "" else Idioma.t("Partida"), semanas, Idioma.t("semana" if semanas == 1 else "semanas")]
