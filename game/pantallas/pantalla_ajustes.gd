class_name PantallaAjustes
extends Control
## Ajustes (Opciones): sonido, vibración, animaciones y accesibilidad (tamaño de letra, letra para dislexia, ahorro de
## batería y ranura de guardado: decisión 11 del 7-dic-2026). Se abre como capa sobre el menú y guarda al cambiar.
## También «Repetir tutorial» (pendiente rápida #18): borra las ayudas vistas para que vuelvan a mostrarse, y «Créditos» (Creditos).

signal cerrada

const TXT_REPETIR := "Repetir tutorial"
const AVISO_REPETIR := "El tutorial se mostrará de nuevo en tu próxima semana"

var _aviso: Toast
var _ranura_cambiada := false  # al cerrar, el menú se vuelve a armar para ofrecer «Continuar» de la ranura nueva
var idioma_cambiado := false  # al cerrar, la pantalla de abajo se vuelve a armar en el idioma nuevo (FilaIdioma)


func _ready() -> void:
	set_meta("atras", queue_free)  # botón Atrás de Android
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)  # antes quedaba en tamaño 0: sin fondo, el menú se veía detrás
	var fondo := ColorRect.new()
	fondo.color = Tema.OCEANO
	fondo.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(fondo)
	Tapa.cubrir(self, false)  # fondo opaco: el menú (o la pausa y el día) de abajo no se dibuja
	var mc := MarginContainer.new()
	mc.set_anchors_preset(Control.PRESET_FULL_RECT)
	for lado in ["left", "right"]:
		mc.add_theme_constant_override("margin_" + lado, roundi(Disposicion.lado(20.0, 1000.0 if Disposicion.escritorio else 640.0)))
	mc.add_theme_constant_override("margin_top", roundi(maxf(56.0, Tema.margen_superior() + 8.0)))  # muesca o cámara
	mc.add_theme_constant_override("margin_bottom", 28)
	add_child(mc)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 12)
	mc.add_child(col)
	col.add_child(Tema.etiqueta("Ajustes", FilasUI.TAM_TITULO_PANTALLA, Tema.TEXTO, true))
	var sc := ScrollContainer.new()  # en un teléfono bajo con barra de gestos las 7 filas no caben: se desplazan y «Cerrar» queda fijo
	sc.size_flags_vertical = Control.SIZE_EXPAND_FILL
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	col.add_child(sc)
	var filas := VBoxContainer.new()
	filas.add_theme_constant_override("separation", 12)
	filas.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var der: VBoxContainer = null  # Windows: la sección «Escritorio» va en una segunda columna a la derecha
	if Disposicion.escritorio:
		var dos := HBoxContainer.new()
		dos.add_theme_constant_override("separation", 44)
		dos.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		sc.add_child(dos)
		dos.add_child(filas)
		der = VBoxContainer.new()
		der.add_theme_constant_override("separation", 12)
		der.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		dos.add_child(der)
	else:
		sc.add_child(filas)
	filas.add_child(FilaIdioma.crear(_al_cambiar_idioma))
	for fila in [[tr("Sonido"), "sonido"], [tr("Música"), "musica"], [tr("Voces de los personajes"), "voces"], [tr("Vibración"), "vibracion"], [tr("Animaciones y movimiento"), "animaciones"], [tr("Animaciones rápidas"), "rapidas"], [tr("Votaciones en una sola página"), "votos_juntos"], [tr("Reducir movimiento"), "reducir"], [tr("Avisos más largos"), "avisos_largos"], [tr("Asistente de la semana"), "asistente"], [tr("Ahorro de batería"), "ahorro"], [tr("Letra para dislexia"), "dislexia"], [tr("Colores para daltonismo"), "daltonico"], [tr("Mostrar todo desde el inicio"), "mostrar_todo"], [tr("Modo simple"), "modo_simple"], [tr("Métricas de prueba"), "metricas"]]:
		if fila[1] == "vibracion" and not OS.has_feature("android"):  # revisión 22-dic (F42): solo el teléfono vibra (Feedback.sonar)
			continue
		var cb := CheckButton.new()
		Interruptor.aplicar(cb)
		cb.text = fila[0]
		cb.custom_minimum_size = Vector2(0, 52)
		cb.button_pressed = Ajustes.leer(fila[1])
		cb.add_theme_font_size_override("font_size", 14)
		cb.toggled.connect(func(on: bool) -> void:
			Ajustes.poner(fila[1], on)
			Ajustes.guardar()
			Feedback.sonar("toque"))
		filas.add_child(cb)
	if not Disposicion.escritorio:  # §FB #203: en Android, volumen de música y de efectos por separado (en Windows van en la columna «Escritorio»)
		FilasEscritorio.volumenes(filas)
	filas.add_child(FilasOpciones.tamano_letra())
	filas.add_child(Tema.etiqueta("El tamaño de letra se aplica al abrir cada pantalla. Ahorro de batería: menos cuadros por segundo y sin animaciones decorativas. Letra para dislexia: Atkinson Hyperlegible. Daltonismo: la escala de aprobación y lo que sube o baja pasan a azul y naranja. Mostrar todo: sin la entrada gradual, todas las pestañas desde la primera semana. Modo simple: oculta Mundo, Empresas, Ciencia, Fondos e Instituciones; la partida sigue igual.", 11, Tema.TEXTO_SUAVE))
	var rep := Tema.boton(TXT_REPETIR, Tema.PANEL, Tema.TEXTO, 14, 52)
	rep.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	rep.pressed.connect(_repetir_tutorial)
	filas.add_child(rep)
	var glo := Tema.boton("Glosario", Tema.PANEL, Tema.TEXTO, 14, 52)  # §FB #80 y #256
	glo.name = "AjustesGlosario"
	glo.pressed.connect(func() -> void: Glosario.abrir(self))
	filas.add_child(glo)
	var cre := Tema.boton("Créditos", Tema.PANEL, Tema.TEXTO, 14, 52)  # ronda 9, punto 13: equipo, aviso de ficción y recursos de terceros
	cre.name = "AjustesCreditos"
	cre.pressed.connect(func() -> void: Creditos.abrir(self))
	filas.add_child(cre)
	filas.add_child(ReporteFallo.filas(func(t: String) -> void: _aviso.mostrar(t), _motor_abierto))  # idea 10 del dueño: reporte para itch.io
	filas.add_child(Metricas.filas(func(t: String) -> void: _aviso.mostrar(t)))  # §DY: explicación, copiar y borrar
	filas.add_child(PanelEstadisticas.filas_ajustes(self, func(t: String) -> void: _aviso.mostrar(t)))  # contador anónimo y consentimiento para enviarlo
	filas.add_child(FilasOpciones.ranuras(func() -> void: _ranura_cambiada = true))
	if Disposicion.escritorio:  # solo Windows: ventana, volúmenes, carpeta de guardados y borrar partida
		FilasEscritorio.agregar(der, _al_borrar_partida)
	var ver := VersionJuego.etiqueta()  # Fondo Audiovisual, punto 1: versión a la vista; 7 toques encienden el modo captura del video (punto 3)
	ver.custom_minimum_size = Vector2(0, 44)  # el gesto oculto es un objetivo táctil
	ver.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	ModoCaptura.vigilar(ver, func(t: String) -> void: _aviso.mostrar(t))
	filas.add_child(ver)
	Movimiento.escalonar(filas, 0.0, 0.05)
	var b := Tema.boton("Cerrar", Tema.ROJO, Tema.TEXTO, 15, 52)
	b.pressed.connect(func() -> void:
		var principal := get_tree().current_scene
		cerrada.emit()
		queue_free()
		if idioma_cambiado:
			FilaIdioma.rehacer(principal)
		elif _ranura_cambiada and principal != null and principal.get("motor") == null and principal.has_method("mostrar_menu"):
			principal.mostrar_menu.call_deferred())
	if Disposicion.activa():  # escritorio: un botón de ancho cómodo, centrado, en vez de una franja de 840 px
		b.custom_minimum_size.x = 360.0
		b.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	col.add_child(b)
	_aviso = Toast.new()  # encima de todo: se agrega al final
	add_child(_aviso)


func _al_cambiar_idioma() -> void:
	## La misma pantalla se vuelve a abrir en el idioma nuevo (con las filas armadas con formato ya traducidas).
	var nueva := PantallaAjustes.new()
	nueva.idioma_cambiado = true
	nueva._ranura_cambiada = _ranura_cambiada
	get_parent().add_child(nueva)
	queue_free()


func _motor_abierto() -> MotorTurno:
	## La partida abierta (Ajustes desde la pausa) o null (desde el menú: el reporte usa la última que se cerró).
	var principal := get_tree().current_scene if is_inside_tree() else null
	return principal.get("motor") as MotorTurno if principal != null else null


func _repetir_tutorial() -> void:
	## Borra las claves de ayudas vistas (Tutorial.reiniciar) y avisa cuándo volverán a verse.
	Tutorial.reiniciar()
	Feedback.sonar("toque")
	if _aviso != null:
		_aviso.mostrar(AVISO_REPETIR)


func _al_borrar_partida() -> void:
	## Tras borrar la partida el menú debe dejar de ofrecer «Continuar partida»: se vuelve a armar.
	var principal := get_tree().current_scene
	cerrada.emit()
	queue_free()
	if principal != null and principal.has_method("mostrar_menu"):
		principal.mostrar_menu.call_deferred()
