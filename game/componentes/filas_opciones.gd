class_name FilasOpciones
extends RefCounted
## Filas de la pantalla de Opciones agregadas con la decisión 11 del 7-dic-2026 (accesibilidad): tamaño de letra en
## tres pasos y ranura de guardado. Las casillas simples (dislexia, ahorro de batería) van con las demás en PantallaAjustes.


## Selector de tres botones; `elegido` es el índice marcado. `al_elegir` recibe el índice tocado. Devuelve la columna.
static func selector(titulo: String, nombres: Array, elegido: int, al_elegir: Callable) -> VBoxContainer:
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 6)
	col.add_child(Tema.etiqueta(titulo, 14, Tema.TEXTO))
	var fila := HBoxContainer.new()
	fila.add_theme_constant_override("separation", 8)
	col.add_child(fila)
	var botones: Array[Button] = []
	for i in nombres.size():
		var b := Tema.boton_secundario(String(nombres[i]), Tema.CREMA, 48)
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.clip_text = true
		botones.append(b)
		fila.add_child(b)
		b.pressed.connect(func() -> void:
			_marcar(botones, i)
			al_elegir.call(i))
	_marcar(botones, elegido)
	return col


static func _marcar(botones: Array[Button], elegido: int) -> void:
	for i in botones.size():
		var b := botones[i]
		b.set_meta("elegido", i == elegido)
		var filo := Tema.ORO if i == elegido else Color("#2A6290")
		b.add_theme_stylebox_override("normal", Tema.caja(Color(Tema.PANEL, 0.78), 14, filo, 2 if i == elegido else 1))


## Tamaño de letra: Normal, Grande (×1,15), Muy grande (×1,3) y Máxima (×1,5). Se aplica al abrir cada pantalla.
static func tamano_letra() -> VBoxContainer:
	return selector(Idioma.t("Tamaño de letra"), Ajustes.NOMBRES_TAMANO, Ajustes.tamano_letra, func(i: int) -> void:
		Ajustes.tamano_letra = i
		Ajustes.guardar()
		Feedback.sonar("toque"))


## Ranuras de guardado 1 a 3 con su resumen. `al_cambiar` se llama tras elegir otra ranura (el menú se vuelve a armar).
static func ranuras(al_cambiar: Callable) -> VBoxContainer:
	var nombres: Array = []
	for n in range(1, Ranuras.CANTIDAD + 1):
		nombres.append("%d" % n)
	var col := selector(Idioma.t("Ranura de guardado"), nombres, Ajustes.ranura - 1, func(i: int) -> void:
		if Ajustes.ranura == i + 1:
			return
		Ajustes.ranura = i + 1
		Ajustes.guardar()
		Feedback.sonar("toque")
		al_cambiar.call())
	for n in range(1, Ranuras.CANTIDAD + 1):
		col.add_child(Tema.etiqueta(Idioma.t("Ranura %d: %s") % [n, Ranuras.resumen(n)], 12, Tema.TEXTO_SUAVE))
	col.add_child(Tema.etiqueta("Cada ranura guarda una partida aparte. La partida en curso sigue en su ranura; la elegida se usa al volver al menú.", 11, Tema.TEXTO_SUAVE))
	return col
