class_name MigracionGuardado
extends RefCounted
## §R9 (revisión del 22-dic-2026, «Guardado y continuidad»): una versión nueva del juego con otros datos (otra huella) ya no descarta la
## partida en curso. Antes, cada actualización con cartas o eventos nuevos borraba la partida a medias de quien la tenía. Ahora:
## 1. se guarda una copia del archivo tal cual en `user://guardado_version_anterior.json` (nada se pierde aunque algo salga mal);
## 2. el historial se reproduce con los datos nuevos (Partida.migrar): las decisiones que ya no aplican (una carta que no llegó a la mano,
##    un evento que ya no sale) quedan fuera y se cuentan;
## 3. la partida se vuelve a guardar con la huella actual y sigue como cualquier otra, con un aviso que dice qué se conservó.
## §R9b (29-dic-2026, guardados de 0.9.5): si con los datos nuevos la elección presidencial sale distinta (perdía la primera vuelta que
## había ganado), se mantiene el resultado del guardado (Partida.migrar) y el aviso lo dice: quien gobernaba sigue gobernando.
## Solo un guardado con la forma válida (ValidarGuardado) se migra; uno dañado se descarta como siempre.

const RUTA_ANTERIOR := "user://guardado_version_anterior.json"


static func aplica(g: Variant, huella_actual: String) -> bool:
	## true si `g` es un guardado sano de otra versión de los datos (el único caso que se migra).
	return g is Dictionary and (g as Dictionary).has("semilla") and (g as Dictionary).has("entradas") \
			and (g as Dictionary).get("huella_datos") is String and String(g["huella_datos"]) != huella_actual and ValidarGuardado.guardado_valido(g)


static func aviso(total: int, perdidas: int, fijadas: int = 0, semana_gobierno: int = 0) -> String:
	## Texto para el jugador (con tr): todo conservado o cuántas decisiones quedaron fuera. Con `fijadas` > 0 (§R9b) dice además que la
	## elección presidencial habría salido distinta con el contenido nuevo y que se mantuvo su resultado; `semana_gobierno` > 0 si gobierna.
	if fijadas > 0:  # lo esencial primero (sin día a la vista va en un aviso de dos líneas); el texto entero queda en el registro
		var t: String = TranslationServer.translate("El juego se actualizó y tu partida sigue: se mantuvo el resultado de tu elección y sigues gobernando (semana %d).") % semana_gobierno \
				if semana_gobierno > 0 else TranslationServer.translate("El juego se actualizó y tu partida sigue: se mantuvo el resultado de tu elección.")
		t += " " + TranslationServer.translate("Con el contenido nuevo, la elección presidencial habría salido distinta.")
		if perdidas > 0:
			t += " " + TranslationServer.translate("%d de tus %d decisiones ya no aplican con el contenido nuevo y quedaron fuera.") % [perdidas, total]
		return t + " " + TranslationServer.translate("Tu archivo anterior quedó guardado aparte.")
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
	var m: MotorTurno = r["motor"]
	var semana: int = m.estado.turno_actual if m.estado.etapa == "gobierno" else 0
	var txt := aviso(int(r["total"]), (r["perdidas"] as Array).size(), int(r.get("fijadas", 0)), semana)
	var dia: Variant = main.get("_pantalla")
	if dia is PantallaDia:  # M1 (revisión 0.10.0): en teléfono el aviso de dos líneas en y=112 tapaba el título de la hoja y se cortaba
		HistorialAvisos.anotar(txt)  # el aviso entero lo dice la asistente, encima de la hoja de evento, y queda en el registro de la semana
		var capa: Control = (dia as PantallaDia)._capa
		var abrir := func() -> void:
			if is_instance_valid(capa) and capa.is_inside_tree():
				DialogoPersonaje.abrir(capa, [Elenco.linea("asistente", txt)])
		abrir.call_deferred()
	else:  # sin día a la vista (gabinete por nombrar, fin): el aviso de siempre
		main.call_deferred("_avisar_atras", txt)
	return true
