class_name Metricas
extends Node
## Métricas anónimas de prueba (dueño, 8-dic-2026, docs/DECISIONES.md §DY: «3 si»). APAGADAS por defecto: solo se anotan
## si el jugador marca Opciones › «Métricas de prueba». Se guardan en user://metricas_prueba.json, en el teléfono: sin
## red, sin nombre, sin semilla ni datos personales. Por sesión: duración, semana y etapa alcanzadas, pantallas abiertas,
## cartas jugadas, cómo terminó (derrota o fin de mandato) y en qué pantalla se dejó el juego. Solo lee la partida:
## no toca el motor, el guardado ni la huella. Opciones › «Copiar métricas» las pasa al portapapeles para enviarlas.

const RUTA := "user://metricas_prueba.json"
const MAX_SESIONES := 60
const TIPOS_CARTA := ["jugar", "presentar", "canje_promesa"]  # entradas del guardado que son una carta jugada
const MAX_DIAS := 60  # días distintos de juego que se recuerdan para la retención

static var ruta := RUTA  # las pruebas usan otra
var _main: Node = null
var _t0 := 0
var _s: Dictionary = {}  # sesión en curso


static func iniciar(main: Node) -> Metricas:
	## Main la agrega al arrancar; mira las pantallas que entran como hijas de Main y lee main.motor (solo lectura).
	var m := Metricas.new()
	m.name = "Metricas"
	m._main = main
	main.add_child(m)
	main.child_entered_tree.connect(m._al_entrar)
	return m


func _ready() -> void:
	_t0 = Time.get_ticks_msec()
	_s = {"fecha": Time.get_date_string_from_system(), "duracion_s": 0, "pantallas": {}, "ultima_pantalla": "", "etapa": "",
		"semana_max": 0, "cartas_jugadas": 0, "fin": ""}


func _al_entrar(n: Node) -> void:
	if not n is Control or n.get_script() == null:
		return
	var nombre := String((n.get_script() as Script).get_global_name())
	if not nombre.begins_with("Pantalla"):
		return
	var p: Dictionary = _s["pantallas"]
	p[nombre] = int(p.get(nombre, 0)) + 1
	_s["ultima_pantalla"] = nombre
	anotar()


func _leer_partida() -> void:
	var motor: Variant = _main.get("motor") if _main != null else null
	if not motor is MotorTurno:
		return
	var e: EstadoSimulacion = (motor as MotorTurno).estado
	_s["etapa"] = e.etapa
	_s["semana_max"] = maxi(int(_s["semana_max"]), e.turno_actual)
	_s["cartas_jugadas"] = e.entradas.filter(func(x: Dictionary) -> bool: return TIPOS_CARTA.has(String(x.get("tipo", "")))).size()
	if e.resultado_final is Dictionary and not (e.resultado_final as Dictionary).is_empty():
		_s["fin"] = str((e.resultado_final as Dictionary).get("motivo", e.etapa))


func anotar() -> void:
	## Escribe la sesión en curso (la reemplaza si ya estaba). Nada si el jugador no activó las métricas.
	if not Ajustes.leer("metricas"):
		return
	_leer_partida()
	_s["duracion_s"] = int((Time.get_ticks_msec() - _t0) / 1000.0)
	var d := leer()
	var ses: Array = d["sesiones"]
	if not has_meta("indice"):
		ses.append(_s)
		set_meta("indice", ses.size() - 1)
	ses[mini(int(get_meta("indice")), ses.size() - 1)] = _s
	if ses.size() > MAX_SESIONES:
		ses = ses.slice(ses.size() - MAX_SESIONES)
		set_meta("indice", ses.size() - 1)
	d["sesiones"] = ses
	d["retencion"] = retencion(d.get("retencion", {}), String(_s["fecha"]))
	var f := FileAccess.open(ruta, FileAccess.WRITE)
	if f != null:
		f.store_string(JSON.stringify(d, "\t"))


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_PAUSED or what == NOTIFICATION_WM_CLOSE_REQUEST or what == NOTIFICATION_EXIT_TREE:
		anotar()  # al salir o pasar a segundo plano queda anotada la última pantalla (dónde se dejó el juego)


static func retencion(r: Variant, hoy: String) -> Dictionary:
	## Retención D1/D7 solo local (§EE, dueño 8-dic-2026: «5 a»): primer día con métricas y días distintos jugados; d1 / d7 dicen si
	## se volvió a jugar 1 y 7 días después del primero (null mientras no llega ese día). Nada sale del teléfono.
	var dias: Array = (r as Dictionary).get("dias", []) if r is Dictionary else []
	if hoy != "" and not dias.has(hoy):
		dias.append(hoy)
	dias.sort()
	if dias.size() > MAX_DIAS:
		dias = dias.slice(dias.size() - MAX_DIAS)
	var primero := String((r as Dictionary).get("primer_dia", "")) if r is Dictionary else ""
	if primero == "" and not dias.is_empty():
		primero = String(dias[0])
	var res := {"primer_dia": primero, "dias": dias, "d1": null, "d7": null}
	if primero == "":
		return res
	var base := Time.get_unix_time_from_datetime_string(primero + "T00:00:00")
	var ultimo := Time.get_unix_time_from_datetime_string(String(dias[-1]) + "T00:00:00")
	for n in [1, 7]:
		var dia := Time.get_date_string_from_unix_time(base + n * 86400)
		if dias.has(dia):
			res["d%d" % n] = true
		elif ultimo > base + n * 86400 or (hoy != "" and hoy > dia):
			res["d%d" % n] = false
	return res


static func leer() -> Dictionary:
	var v: Variant = JSON.parse_string(FileAccess.get_file_as_string(ruta)) if FileAccess.file_exists(ruta) else null
	if v is Dictionary and (v as Dictionary).get("sesiones") is Array:
		return v
	return {"formato": 1, "nota": Idioma.t("Métricas anónimas de prueba: solo en este teléfono, sin datos personales."), "sesiones": []}


static func texto() -> String:
	## Contenido para copiar y enviar (el archivo tal cual), o un aviso si todavía no hay nada.
	return FileAccess.get_file_as_string(ruta) if FileAccess.file_exists(ruta) else ""


static func borrar() -> void:
	if FileAccess.file_exists(ruta):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(ruta))
	RegistroPrueba.borrar()  # el informe de prueba va unido a estas métricas (§DY)


static func filas(avisar: Callable) -> VBoxContainer:
	## Opciones: explicación y botones «Copiar métricas» y «Borrar métricas» (el interruptor va con los demás).
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 8)
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	v.add_child(Tema.etiqueta("Métricas de prueba: si las activas, el juego anota en este teléfono cuánto dura cada sesión, hasta qué semana llegas, qué pantallas abres, cuántas cartas juegas, dónde dejas o pierdes la partida y si vuelves a jugar al día siguiente y a la semana (retención D1 y D7). No se envía nada por internet ni guarda tu nombre: tú decides si copias el archivo y lo mandas.", 11, Tema.TEXTO_SUAVE))
	var arch := Tema.etiqueta(Idioma.t("Archivo: ") + ProjectSettings.globalize_path(ruta), 11, Tema.TEXTO_SUAVE)
	arch.autowrap_mode = TextServer.AUTOWRAP_ARBITRARY  # ruta sin espacios: se corta en cualquier letra para no ensanchar Opciones
	arch.custom_minimum_size.x = 0.0
	v.add_child(arch)
	var fila := HBoxContainer.new()
	fila.add_theme_constant_override("separation", 8)
	var copiar := Tema.boton("Copiar métricas", Tema.PANEL, Tema.TEXTO, 14, 52)
	copiar.pressed.connect(func() -> void:
		var t := texto()
		DisplayServer.clipboard_set(t)
		avisar.call(Idioma.t("Métricas copiadas: pégalas en un mensaje para enviarlas.") if t != "" else Idioma.t("Aún no hay métricas: actívalas y juega un rato.")))
	var borrar_b := Tema.boton("Borrar métricas", Tema.PANEL, Tema.TEXTO, 14, 52)
	borrar_b.pressed.connect(func() -> void:
		borrar()
		avisar.call(Idioma.t("Métricas borradas.")))
	for b in [copiar, borrar_b]:
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.custom_minimum_size.x = 0.0
		fila.add_child(b)
	v.add_child(fila)
	return v
