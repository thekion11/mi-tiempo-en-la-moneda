class_name ReporteFallo
extends RefCounted
## «Reportar un fallo» (idea 10 del dueño, 15-dic-2026): arma un reporte corto (versión, plataforma, etapa, semana, indicadores
## clave, semilla y huella; nada personal: ni nombres del partido o del personaje, ni rutas de archivos), lo copia al
## portapapeles y abre la página de comentarios del juego en itch.io, donde el jugador lo pega. No se envía nada solo.

## Página del juego en itch.io (docs/ITCH_PAGINA.md › Project URL). La página se crea a mano: hasta que se publique puede abrir
## en borrador. «#comments» lleva a la sección de comentarios de la página (si no existe, se abre la página igual).
const URL_ITCH := "https://thekion11.itch.io/mi-tiempo-en-la-moneda"
const URL_COMENTARIOS := URL_ITCH + "#comments"
const INDICADORES := [["aprobacion", "aprobación"], ["capital", "capital"], ["cohesion", "cohesión"], ["fiscal", "caja"], ["riesgo_ejecucion", "riesgo"]]
const ETAPAS := {"previa": "etapa previa", "campana": "campaña", "gobierno": "gobierno", "oposicion": "oposición", "fin_mandato": "fin del mandato", "crisis": "gobierno caído", "derrota_electoral": "derrota electoral"}

static var _ultimo: Dictionary = {}  # resumen de la última partida abierta: el menú (y Ajustes desde el menú) lo usa al reportar


static func recordar(motor: MotorTurno) -> void:
	## Guarda el resumen de la partida que se cierra (al volver al menú), para que un reporte hecho desde el menú lo incluya.
	if motor != null:
		_ultimo = resumen(motor)


static func resumen(motor: MotorTurno) -> Dictionary:
	## Lo que va en el reporte sobre la partida: etapa, semana, periodo, indicadores clave redondeados, dificultad, duración,
	## desafío, semilla, huella corta, cantidad de decisiones y si tiene trucos.
	var est := motor.estado
	var ind := {}
	for par in INDICADORES:
		ind[par[0]] = snappedf(est.ind(String(par[0])), 0.1)
	var d: Variant = est.partido.get("desafio")
	return {"etapa": est.etapa, "semana": est.turno_actual, "ciclo": est.ciclo, "indicadores": ind,
		"dificultad": String(est.partido.get("dificultad", "normal")), "duracion": String(est.partido.get("duracion", "completa")),
		"desafio": String((d as Dictionary).get("semana", "")) if d is Dictionary else "", "semilla": est.semilla,
		"huella": est.calcular_huella().substr(0, 16), "decisiones": est.entradas.size(), "trucos": motor.mod.trucos.con_trucos()}


static func version() -> String:
	## Versión del juego según data/version.json («0.9.5 (81d5777)»); «?» si falta el archivo.
	var v: Variant = Datos.leer_json("res://data/version.json") if FileAccess.file_exists("res://data/version.json") else null
	if not (v is Dictionary):
		return "?"
	return "%s (%s)" % [String(v.get("version", "?")), String(v.get("commit", "?"))]


static func plataforma() -> String:
	## Sistema, motor, renderizador y tamaño de ventana (sin modelo del aparato ni nombre de usuario).
	var tam := DisplayServer.window_get_size() if DisplayServer.get_name() != "headless" else Vector2i.ZERO
	return Idioma.t("%s · Godot %s · %s · ventana %dx%d") % [OS.get_name(), String(Engine.get_version_info().get("string", "?")),
		String(ProjectSettings.get_setting("rendering/renderer/rendering_method", "?")), tam.x, tam.y]


static func texto(motor: MotorTurno) -> String:
	## Reporte listo para pegar. Con `motor` usa la partida abierta; sin él, la última que se cerró en esta sesión (si la hay).
	var r := resumen(motor) if motor != null else _ultimo
	var lineas: Array[String] = [Idioma.t("Reporte de fallo · Mis Años en La Moneda"), Idioma.t("Versión: ") + version(), Idioma.t("Plataforma: ") + plataforma()]
	if r.is_empty():
		lineas.append(Idioma.t("Partida: no había una partida abierta en esta sesión."))
	else:
		lineas.append(Idioma.t("Etapa: %s · semana %d · periodo %d") % [Idioma.t(String(ETAPAS.get(String(r["etapa"]), r["etapa"]))), int(r["semana"]), int(r["ciclo"])])
		var partes: Array[String] = []
		for par in INDICADORES:
			partes.append("%s %s" % [par[1], Tema.dec(float(r["indicadores"][par[0]]))])
		lineas.append(Idioma.t("Indicadores: ") + ", ".join(partes))
		lineas.append(Idioma.t("Dificultad: %s · duración: %s%s") % [String(r["dificultad"]), String(r["duracion"]), (Idioma.t(" · desafío ") + String(r["desafio"])) if String(r["desafio"]) != "" else ""])
		lineas.append(Idioma.t("Semilla: %d · huella: %s · decisiones: %d%s") % [int(r["semilla"]), String(r["huella"]), int(r["decisiones"]), Idioma.t(" · con trucos") if bool(r["trucos"]) else ""])
	lineas.append(Idioma.t("Qué pasó (escríbelo aquí): "))
	return "\n".join(lineas)


static func copiar(t: String) -> void:
	## Copia al portapapeles; en la versión web usa además la API del navegador (el portapapeles de Godot no siempre llega allí).
	DisplayServer.clipboard_set(t)
	if OS.has_feature("web"):
		JavaScriptBridge.eval("navigator.clipboard && navigator.clipboard.writeText(%s)" % JSON.stringify(t), true)  # i18n: no


static func abrir(url: String) -> void:
	## Abre una página en el navegador; en la versión web, en una pestaña nueva (el juego sigue abierto).
	if OS.has_feature("web"):
		JavaScriptBridge.eval("window.open(%s, '_blank')" % JSON.stringify(url), true)  # i18n: no
	elif DisplayServer.get_name() != "headless":
		OS.shell_open(url)


static func enviar(motor: MotorTurno, avisar: Callable) -> String:
	## Copia el reporte, abre los comentarios de itch.io y avisa al jugador. Devuelve el texto copiado.
	var t := texto(motor)
	copiar(t)
	abrir(URL_COMENTARIOS)
	Feedback.sonar("toque")
	avisar.call(Idioma.t("Reporte copiado. Se abrió la página del juego en itch.io: pégalo en los comentarios y cuenta qué pasó."))
	return t


static func filas(avisar: Callable, motor_de: Callable) -> VBoxContainer:
	## Ajustes: explicación y botón «Reportar un fallo». `motor_de` devuelve la partida abierta (o null).
	var v := FilasUI.col(8)
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	v.add_child(Tema.etiqueta(Idioma.t("¿Encontraste un fallo? El botón copia un reporte corto (versión, semana e indicadores de tu partida, sin datos personales) y abre la página del juego en itch.io para que lo pegues en los comentarios."), 11, Tema.TEXTO_SUAVE))
	var b := Tema.boton(Idioma.t("Reportar un fallo"), Tema.PANEL, Tema.TEXTO, 14, 52)
	b.name = "ReportarFallo"
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b.pressed.connect(func() -> void: enviar(motor_de.call(), avisar))
	v.add_child(b)
	return v
