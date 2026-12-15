class_name FilasEscritorio
extends RefCounted
## Sección «Escritorio» de la pantalla de Ajustes (solo Windows): modo de ventana, volumen de música y de efectos, abrir la carpeta de guardados
## y borrar la partida guardada (con confirmación). La lógica y el guardado viven en AjustesEscritorio.


static func agregar(filas: VBoxContainer, al_borrar: Callable = Callable()) -> void:
	filas.add_child(Tema.etiqueta("ESCRITORIO", 11, Tema.ORO, true))
	# Modo de ventana
	var fila_modo := HBoxContainer.new()
	var rot := Tema.etiqueta("Ventana", 14, Tema.TEXTO)
	rot.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	fila_modo.add_child(rot)
	var sel := OptionButton.new()
	for n in AjustesEscritorio.NOMBRES_MODO:
		sel.add_item(n)
	sel.select(AjustesEscritorio.modo_actual())
	sel.custom_minimum_size = Vector2(220, 48)
	sel.item_selected.connect(func(i: int) -> void:
		AjustesEscritorio.poner_modo(i)
		AjustesEscritorio.guardar()
		Feedback.sonar("toque"))
	fila_modo.add_child(sel)
	filas.add_child(fila_modo)
	filas.add_child(_selector(Idioma.t("Tamaño de la interfaz"), AjustesEscritorio.NOMBRES_TAMANO_UI, AjustesEscritorio.tamano_ui, func(i: int) -> void:
		AjustesEscritorio.tamano_ui = i
		AjustesEscritorio.guardar()
		reescalar(filas.get_tree())
		Feedback.sonar("toque")))
	volumenes(filas)
	var abrir := Tema.boton("Abrir la carpeta de guardados", Tema.PANEL, Tema.TEXTO, 14, 48)
	abrir.pressed.connect(AjustesEscritorio.abrir_carpeta_de_guardados)
	filas.add_child(abrir)
	var borrar := Tema.boton("Borrar la partida guardada", Tema.PANEL, Tema.TEXTO, 14, 48)
	var armado := [false]
	borrar.pressed.connect(func() -> void:
		if not armado[0]:  # primer toque: pide confirmar; sin segundo toque en 5 s vuelve a su estado
			armado[0] = true
			borrar.text = "Toca otra vez para borrar la partida (no se puede deshacer)"
			var t := borrar.get_tree().create_timer(5.0)
			var ref: WeakRef = weakref(borrar)  # el temporizador sobrevive al botón: capturarlo directo da «Lambda capture was freed» al cerrar los ajustes antes de 5 s
			t.timeout.connect(func() -> void:
				var b: Button = ref.get_ref()
				if b != null:
					armado[0] = false
					b.text = "Borrar la partida guardada")
			return
		var n := AjustesEscritorio.borrar_partida()
		armado[0] = false
		borrar.text = Idioma.t("Partida borrada") if n > 0 else Idioma.t("No había partida guardada")
		if al_borrar.is_valid():
			al_borrar.call())
	filas.add_child(borrar)


## Deslizadores de volumen de la música, de los efectos y de las voces (Windows y, desde §FB #203, Android). Guardan al moverse.
static func volumenes(filas: VBoxContainer) -> void:
	filas.add_child(_deslizador(Idioma.t("Volumen de la música"), AjustesEscritorio.musica, func(v: float) -> void:
		AjustesEscritorio.musica = v
		AjustesEscritorio.aplicar_volumenes()
		AjustesEscritorio.guardar()))
	filas.add_child(_deslizador(Idioma.t("Volumen de los efectos"), AjustesEscritorio.efectos, func(v: float) -> void:
		AjustesEscritorio.efectos = v
		AjustesEscritorio.aplicar_volumenes()
		AjustesEscritorio.guardar()
		Feedback.sonar("toque")))
	filas.add_child(_deslizador(Idioma.t("Volumen de las voces"), AjustesEscritorio.voces, func(v: float) -> void:  # Voces (14-dic-2026)
		AjustesEscritorio.voces = v
		AjustesEscritorio.aplicar_volumenes()
		AjustesEscritorio.guardar()))


## Vuelve a calcular el lienzo lógico con el tamaño de interfaz elegido (en headless las pruebas fijan el lienzo a mano).
static func reescalar(arbol: SceneTree) -> void:
	if arbol == null or DisplayServer.get_name() == "headless":
		return
	var r := arbol.root
	if Disposicion.horizontal(r.size):
		r.content_scale_size = Disposicion.base(r.size)


static func _selector(titulo: String, nombres: Array, actual: int, al_elegir: Callable) -> Control:
	var fila := HBoxContainer.new()
	var rot := Tema.etiqueta(titulo, 14, Tema.TEXTO)
	rot.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	fila.add_child(rot)
	var sel := OptionButton.new()
	for n in nombres:
		sel.add_item(String(n))
	sel.select(actual)
	sel.custom_minimum_size = Vector2(220, 48)
	sel.item_selected.connect(al_elegir)
	fila.add_child(sel)
	return fila


static func _deslizador(titulo: String, valor: float, al_cambiar: Callable) -> Control:
	## Windows: rótulo, deslizador y porcentaje en una fila. Teléfono (#203): el rótulo arriba y el deslizador a todo el ancho debajo.
	var fila := HBoxContainer.new()
	fila.custom_minimum_size = Vector2(0, 48)
	var rot := Tema.etiqueta(titulo, 14, Tema.TEXTO)
	rot.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var pct := Tema.etiqueta(Tema.pct_frac(valor), 13, Tema.TEXTO_SUAVE)
	pct.custom_minimum_size = Vector2(52, 0)
	pct.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	var s := HSlider.new()
	s.name = "Deslizador"
	s.min_value = 0.0
	s.max_value = 1.0
	s.step = 0.05
	s.value = valor
	s.custom_minimum_size = Vector2(220, 48)
	s.value_changed.connect(func(v: float) -> void:
		pct.text = Tema.pct_frac(v)
		al_cambiar.call(v))
	if not Disposicion.escritorio:
		var v := VBoxContainer.new()
		v.add_theme_constant_override("separation", 0)
		v.add_child(rot)
		s.custom_minimum_size.x = 0.0
		s.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		fila.add_child(s)
		fila.add_child(pct)
		v.add_child(fila)
		return v
	fila.add_child(rot)
	fila.add_child(s)
	fila.add_child(pct)
	return fila
