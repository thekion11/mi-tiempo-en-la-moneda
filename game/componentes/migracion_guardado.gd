class_name MigracionGuardado
extends RefCounted
## §R9 (revisión del 22-dic-2026, «Guardado y continuidad»): una versión nueva del juego con otros datos (otra huella) ya no descarta la
## partida en curso. Antes, cada actualización con cartas o eventos nuevos borraba la partida a medias de quien la tenía. Ahora:
## 1. se guarda una copia del archivo tal cual en `user://guardado_version_anterior.json` (nada se pierde aunque algo salga mal);
## 2. el historial se reproduce con los datos nuevos (Partida.migrar): las decisiones que ya no aplican (una carta que no llegó a la mano,
##    un evento que ya no sale) quedan fuera y se cuentan;
## 3. la partida se vuelve a guardar con la huella actual y sigue como cualquier otra, con un aviso que dice qué se conservó.
## Solo un guardado con la forma válida (ValidarGuardado) se migra; uno dañado se descarta como siempre.

const RUTA_ANTERIOR := "user://guardado_version_anterior.json"


static func aplica(g: Variant, huella_actual: String) -> bool:
	## true si `g` es un guardado sano de otra versión de los datos (el único caso que se migra).
	return g is Dictionary and (g as Dictionary).has("semilla") and (g as Dictionary).has("entradas") \
			and (g as Dictionary).get("huella_datos") is String and String(g["huella_datos"]) != huella_actual and ValidarGuardado.guardado_valido(g)


static func aviso(total: int, perdidas: int) -> String:
	## Texto para el jugador (con tr): todo conservado o cuántas decisiones quedaron fuera.
	if perdidas <= 0:
		return TranslationServer.translate("El juego se actualizó y tu partida se adaptó a la nueva versión: sigue donde la dejaste.")
	return TranslationServer.translate("El juego se actualizó: tu partida sigue, pero %d de tus %d decisiones ya no aplican con el contenido nuevo y quedaron fuera. Tu archivo anterior quedó guardado aparte.") % [perdidas, total]


static func continuar(main: Node, g: Variant) -> bool:
	## Intenta seguir la partida de otra versión. true si `main` quedó con la partida migrada en pantalla; false si no aplica.
	if not aplica(g, String(main.get("_huella_datos"))):
		return false
	var ruta := String(main.get("RUTA_GUARDADO"))
	DirAccess.copy_absolute(ProjectSettings.globalize_path(ruta), ProjectSettings.globalize_path(RUTA_ANTERIOR))
	var r := Partida.migrar(main.get("datos"), g)
	if r.is_empty():
		return false
	var anterior: MotorTurno = main.get("motor")
	main.set("motor", r["motor"])
	DirAccess.remove_absolute(ProjectSettings.globalize_path(String(main.get("RUTA_CACHE"))))  # la instantánea era de los datos viejos
	main.call("guardar")
	UrbanoBase.reiniciar(); VozEscrita.olvidar()
	main.call("mostrar_dia")
	if anterior != null:
		anterior.cerrar.call_deferred()
	main.call_deferred("_avisar_atras", aviso(int(r["total"]), (r["perdidas"] as Array).size()))
	return true
