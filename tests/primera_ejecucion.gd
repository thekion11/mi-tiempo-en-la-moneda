extends SceneTree
## Primera ejecución con instalación limpia (informe, no prueba del CI; cola 5 de la coordinadora): sin guardado, sin
## «última configuración» y sin tutorial visto, recorre menú → afiliación → test → fundación → gabinete → día con
## tutorial → primera carta jugada pulsando los botones reales. Cuenta toques, estima segundos (lectura a 4 palabras/s
## más 1 s por toque), avisa de pantallas sin un botón claro y guarda una captura por paso.
## Uso: xvfb-run -a godot --path . --rendering-method gl_compatibility --resolution 390x844 -s tests/primera_ejecucion.gd -- docs/comparacion [es|en]
## R1-pantallas (22-dic-2026): busca los botones también por su texto traducido (inglés) y avisa si la bienvenida tapa el menú.
## Integración R1/R2 con main: recorrido genérico de §R9 y salida con 1 en modo estricto (test_primera_partida y test_primera_ejecucion).

const PALABRAS_POR_S := 4.0
const AVANZAR: Array[String] = ["Iniciar Campaña", "Comenzar campaña", "Ir a la etapa previa", "Continuar", "Siguiente", "Listo", "Empezar"]
const S_POR_TOQUE := 1.0

var _dir := "docs/comparacion"
var _main: Node
var _filas: Array = []  # [paso, toques, palabras, segundos, nota]
var _n := 0
var _avisos: Array[String] = []
var _idioma := "es"
var estricto := false  # §R9: tests/test_primera_partida.gd lo pone en true: en el CI, cualquier aviso es un fallo


func _init() -> void:
	var a := OS.get_cmdline_user_args()
	if a.size() > 0:
		_dir = a[0]
	if a.size() > 1:
		_idioma = a[1]
	_correr.call_deferred()


func _cuadros(n: int) -> void:
	for i in range(n):
		await process_frame


static func _en_vista(c: Control) -> bool:
	return c.is_visible_in_tree() and not c.is_queued_for_deletion()


func _botones() -> Array:
	return _main.find_children("*", "BaseButton", true, false).filter(func(b: BaseButton) -> bool: return _en_vista(b) and not b.disabled)


func _palabras() -> int:
	var n := 0
	var pantalla := Rect2(Vector2.ZERO, Vector2(Tema.ANCHO, root.get_visible_rect().size.y))
	for l in _main.find_children("*", "Control", true, false):
		if (l is Label or l is Button) and _en_vista(l) and pantalla.encloses((l as Control).get_global_rect()):  # lo que se ve entero, no lo que está más abajo en una lista
			n += String(l.get("text")).split(" ", false).size()
	return n


func _captura(nombre: String) -> void:
	await _cuadros(4)
	await create_timer(0.6).timeout
	_n += 1
	if DisplayServer.get_name() != "headless":
		root.get_texture().get_image().save_png("%s/primera_ejecucion_%02d_%s.png" % [_dir, _n, nombre])


func _pulsar(prefijo: String) -> bool:
	var traducido := tr(prefijo)
	for b in _botones():
		var t := String(b.get("text"))
		if t == "":  # §R13: botón sin texto que cubre una tarjeta (afiliación): se busca por su nombre accesible, como lo lee un lector de pantalla
			t = String((b as Control).accessibility_name)
		if t.begins_with(prefijo) or t.begins_with(traducido) or b.atr(t).begins_with(traducido):
			(b as BaseButton).pressed.emit()
			return true
	_avisos.append("no se encontró «%s» entre: %s" % [prefijo, ", ".join(_botones().map(func(b: BaseButton) -> String: return "«%s»" % String(b.get("text")).replace("\n", " / ").left(40)))])
	return false


func _paso(nombre: String, toques: int, nota: String = "") -> void:
	## Registra el paso ya en pantalla: captura, palabras visibles y segundos estimados.
	await _captura(nombre)
	var pal := _palabras()
	var claro := _botones().any(func(b: BaseButton) -> bool: return b is Button and (b as Button).custom_minimum_size.y >= 48.0)
	if not claro:
		nota += (" · " if nota != "" else "") + "sin botón principal claro"
	_filas.append([nombre, toques, pal, pal / PALABRAS_POR_S + toques * S_POR_TOQUE, nota])


func _correr() -> void:
	create_timer(280.0).timeout.connect(func() -> void:  # §R9: nunca más colgada: si algo falla a mitad, termina con aviso
		print("AVISO: la primera ejecución no terminó en 280 s (pantalla: %s)" % ("" if _main == null or _main._pantalla == null else String(_main._pantalla.get_script().get_global_name())))
		quit(1))
	Movimiento.forzado = 0
	for r in ["user://guardado.json", "user://guardado.bak", "user://guardado.cache", "user://ultima_config.json"]:
		DirAccess.remove_absolute(ProjectSettings.globalize_path(r))
	Tutorial.ruta = "user://preferencias_primera.json"
	DirAccess.remove_absolute(ProjectSettings.globalize_path(Tutorial.ruta))
	_main = load("res://game/main.tscn").instantiate()
	root.add_child(_main)
	Ajustes.idioma = _idioma
	Idioma.aplicar(_idioma)
	await _cuadros(2)
	var menu: Control = _main._pantalla
	var extra := _botones().filter(func(b: BaseButton) -> bool: return String(b.get("text")).begins_with("Continuar") or String(b.get("text")).contains("última"))
	await _paso("menu", 0, "instalación limpia: %s" % ("sin «Continuar» ni «como la última vez»" if extra.is_empty() else "aparece un botón de partida previa"))
	if _main.find_children("*", "DialogoPersonaje", true, false).any(func(n: Node) -> bool: return _en_vista(n)):
		_avisos.append("la bienvenida de la asistente tapa los botones del menú")
	_pulsar("Nueva partida")
	await _cuadros(2)
	for d in _main.find_children("*", "DialogoPersonaje", true, false):  # la bienvenida de la asistente sale al empezar (R1)
		d.queue_free()
	await _cuadros(2)
	await _paso("afiliacion", 1)
	_pulsar(String(_main.datos["leyes"]["afiliacion"]["opciones"]["propio"]["nombre"]))  # primera tarjeta: partido propio
	await _cuadros(2)
	# §R9: el flujo cambió (personaje, test de 6 preguntas, fundación, «Arma tu partido», gabinete): se recorre de forma genérica.
	# En cada pantalla se pulsa el botón de avanzar si está activo; si no, la primera opción grande sin elegir. Así la prueba no
	# se cuelga ni se pierde cuando una pantalla cambia (antes se colgaba tras la afiliación: bool(null) de un campo que ya no existe).
	var primera := "" if _main._pantalla == null else String(_main._pantalla.get_script().get_global_name())
	await _paso("test_pregunta_1", 1, "test ideológico de %d preguntas" % (_main.datos["ideologia"]["preguntas"] as Array).size())
	var toques := 0
	var vistas: Array[String] = []
	var tras := ""
	for _i in range(60):
		if _main._pantalla is PantallaDia:
			break
		tras = "" if _main._pantalla == null else String(_main._pantalla.get_script().get_global_name())
		if not vistas.has(tras):
			vistas.append(tras)
			if tras != primera:
				await _paso(tras.to_snake_case(), toques)
				toques = 0
		var avanzar: Array = _botones().filter(func(b: BaseButton) -> bool:
			var t := String(b.get("text"))
			return AVANZAR.any(func(x: String) -> bool: return t.begins_with(x)))
		if not avanzar.is_empty():
			(avanzar[0] as BaseButton).pressed.emit()
		else:
			var ops: Array = _botones().filter(func(b: BaseButton) -> bool: return (b as Control).custom_minimum_size.y >= 52.0 and not String(b.get("text")).begins_with("Hacer") and not String(b.get("text")).begins_with("Volver") and not (b is Button and (b as Button).button_pressed))
			if ops.is_empty():
				_avisos.append("pantalla sin opción ni botón para avanzar: %s" % tras)
				break
			(ops[0] as BaseButton).pressed.emit()
		toques += 1
		await _cuadros(3)
	var dia: PantallaDia = _main._pantalla if _main._pantalla is PantallaDia else null
	if dia == null:
		_avisos.append("tras la fundación no llega al día (%s)" % tras)
	else:
		await _paso("dia_tutorial_1", 1, "el tutorial se abre solo")
		var pasos_tut := 0
		for _i in range(12):
			if _pulsar("Siguiente"):
				pasos_tut += 1
				await _cuadros(2)
			else:
				_avisos.pop_back()
				break
		_pulsar("Entendido")
		await _cuadros(3)
		await _paso("dia_sin_tutorial", pasos_tut + 1, "%d pasos de tutorial" % (pasos_tut + 1))
		var antes: int = dia.motor.estado.entradas.size()
		toques = 0
		for _i in range(3):  # tocar la carta elige; tocar la elegida la juega (la mano se repinta: se vuelve a buscar)
			if dia.motor.estado.entradas.size() > antes:
				break
			var mano := dia.find_children("*", "CartaUI", true, false).filter(func(c: Node) -> bool: return _en_vista(c))
			if mano.is_empty():
				break
			var elegidas := mano.filter(func(c: CartaUI) -> bool: return c.elegida)
			var c: CartaUI = elegidas[0] if not elegidas.is_empty() else mano[0]
			c.tocada.emit(c)
			toques += 1
			await _cuadros(3)
		var jugo: bool = dia.motor.estado.entradas.size() > antes
		await _paso("primera_carta", toques, "carta jugada" if jugo else "LA CARTA NO SE JUGÓ")
		if not jugo:
			_avisos.append("la primera carta no se jugó con %d toques" % toques)
	var total_t := 0
	var total_s := 0.0
	print("| Paso | Toques | Palabras en pantalla | Segundos estimados | Nota |")
	print("|---|---|---|---|---|")
	for f in _filas:
		total_t += int(f[1])
		total_s += float(f[3])
		print("| %s | %d | %d | %.0f | %s |" % f)
	print("| **Total** | **%d** | | **%.0f s (≈ %.1f min)** | |" % [total_t, total_s, total_s / 60.0])
	for a in _avisos:
		print("AVISO: ", a)
	print("PRIMERA EJECUCION OK" if _avisos.is_empty() else "PRIMERA EJECUCION CON AVISOS")
	if estricto:
		print("test_primera_partida: ", "OK" if _avisos.is_empty() else "FALLO (%d avisos)" % _avisos.size())
	for r in [Tutorial.ruta, "user://guardado.json", "user://guardado.bak", "user://guardado.cache", "user://ultima_config.json"]:
		DirAccess.remove_absolute(ProjectSettings.globalize_path(r))
	quit(1 if estricto and not _avisos.is_empty() else 0)
