class_name PanelPausa
extends RefCounted
## Menú de pausa de la versión de escritorio (solo Windows; E5 de docs/PENDIENTES_USUARIO.md): Continuar, Opciones, Guardar y volver al menú, y Salir del juego.
## Se abre con Esc cuando el día está a la vista y nada lo tapa. Esc de nuevo (o «Continuar») lo cierra. En el teléfono no existe: allí Atrás pide un segundo toque.


static func crear(al_opciones: Callable, al_personaje: Callable, al_menu: Callable, al_salir: Callable, motor: MotorTurno = null) -> Control:
	var raiz := Control.new()
	raiz.set_anchors_preset(Control.PRESET_FULL_RECT)
	raiz.set_meta("pausa", true)
	var velo := ColorRect.new()
	velo.color = Color(0, 0, 0, 0.74)
	velo.set_anchors_preset(Control.PRESET_FULL_RECT)
	raiz.add_child(velo)
	var cerrar := func() -> void: raiz.queue_free()
	raiz.set_meta("atras", cerrar)  # Esc o Atrás cierran la pausa
	CerrarFuera.conectar(velo, cerrar)  # #30: tocar fuera de la tarjeta la cierra (la pausa no pierde ninguna decisión)
	var caja := Tema.caja(Tema.OCEANO, 22, Color("#4C84AE"), 2)
	caja.shadow_size = 28
	caja.shadow_color = Color(0, 0, 0, 0.55)
	for lado in ["left", "right"]:
		caja.set("content_margin_" + lado, 26.0)
	caja.content_margin_top = 22.0
	caja.content_margin_bottom = 22.0
	var hoja := PanelContainer.new()
	hoja.add_theme_stylebox_override("panel", caja)
	hoja.set_anchors_preset(Control.PRESET_CENTER)
	var ajustar := func(ancho: float) -> void:
		var medio := minf(210.0, ancho * 0.5 - 16.0)  # en 390 px la hoja de 420 salía por los dos bordes
		hoja.offset_left = -medio
		hoja.offset_right = medio
	ajustar.call(Disposicion.lienzo().x)
	raiz.resized.connect(func() -> void: ajustar.call(raiz.size.x))  # la ventana se angosta o se ensancha con la pausa abierta
	hoja.offset_top = -258.0
	hoja.offset_bottom = 258.0
	hoja.grow_vertical = Control.GROW_DIRECTION_BOTH
	raiz.add_child(hoja)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 10)
	hoja.add_child(v)
	v.add_child(Tema.etiqueta("PAUSA", 11, Tema.ORO, true))
	v.add_child(Tema.etiqueta("Tu partida se guarda sola", 13, Tema.TEXTO_SUAVE))
	var seguir := Barras.boton_jugar()
	seguir.text = "Continuar"
	seguir.custom_minimum_size = Vector2(0, 52)
	seguir.pressed.connect(cerrar)
	v.add_child(seguir)
	var opciones := Tema.boton("Opciones", Tema.PANEL, Tema.TEXTO, 15, 50)
	opciones.pressed.connect(func() -> void: al_opciones.call(raiz))
	v.add_child(opciones)
	if motor != null and not motor.mod.habilidad.arbol().is_empty():  # V3-22: vista de solo lectura del árbol de habilidades
		var hab := Tema.boton("Tus habilidades", Tema.PANEL, Tema.TEXTO, 15, 50)
		hab.pressed.connect(func() -> void: _ver_habilidades(raiz, motor, cerrar))
		v.add_child(hab)
	var avisos := Tema.boton("Avisos de la semana", Tema.PANEL, Tema.TEXTO, 15, 50)  # #35: los últimos 10 avisos
	avisos.name = "PausaAvisos"
	avisos.pressed.connect(func() -> void: _ver_avisos(raiz, cerrar))
	v.add_child(avisos)
	var glo := Tema.boton("Glosario", Tema.PANEL, Tema.TEXTO, 15, 50)  # §FB #80 y #256: términos y siglas del juego
	glo.name = "PausaGlosario"
	glo.pressed.connect(func() -> void: Glosario.abrir(raiz, motor.catalogo_leyes if motor != null else {}))
	v.add_child(PantallaEnciclopedia.junto(glo, raiz))
	var pj := Tema.boton("Tu personaje", Tema.PANEL, Tema.TEXTO, 15, 50)  # V3-20: ficha del personaje
	pj.name = "PausaPersonaje"
	pj.pressed.connect(func() -> void: al_personaje.call(raiz))
	v.add_child(pj)
	var menu := Tema.boton("Guardar y volver al menú", Tema.PANEL, Tema.TEXTO, 15, 50)
	menu.pressed.connect(func() -> void:
		raiz.queue_free()
		al_menu.call())
	v.add_child(menu)
	var salir := Tema.boton("Guardar y salir del juego", Tema.PANEL, Tema.TEXTO, 15, 50)
	salir.pressed.connect(func() -> void:
		raiz.queue_free()
		al_salir.call())
	v.add_child(salir)
	return TransicionVista.subir(raiz)  # el velo se funde y la hoja sube


static func _ver_avisos(raiz: Control, cerrar: Callable) -> void:
	## #35: capa opaca con los últimos 10 avisos de la semana, del más reciente al más antiguo; Atrás vuelve a la pausa.
	var lista := FilasUI.col(8)
	lista.add_child(Tema.etiqueta("AVISOS DE LA SEMANA", 11, Tema.ORO, true))
	var avisos := HistorialAvisos.lista()
	if avisos.is_empty():
		lista.add_child(Tema.etiqueta("Esta semana todavía no hubo avisos.", 13, Tema.TEXTO_SUAVE))
	for t in avisos:
		lista.add_child(FilasUI.tarjeta(Tema.etiqueta(t, 13, Tema.TEXTO)))
	_capa_lectura(raiz, lista, cerrar, "avisos_pausa")


static func _ver_habilidades(raiz: Control, motor: MotorTurno, cerrar: Callable) -> void:
	## Capa opaca con el árbol en solo lectura; Atrás (o Esc) vuelve a la pausa.
	var lista := FilasUI.col(8)
	lista.add_child(SeccionHabilidades.crear(motor, false))
	_capa_lectura(raiz, lista, cerrar, "habilidades_pausa")


static func _capa_lectura(raiz: Control, lista: Control, cerrar: Callable, marca: String) -> void:
	## Capa opaca de solo lectura sobre la pausa, con un botón Atrás al pie; Atrás (o Esc) vuelve a la pausa.
	var capa := FilasUI.capa_opaca()
	capa.set_meta(marca, true)
	var sc := FilasUI.scroll(lista)
	sc.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	sc.offset_left = 20.0
	sc.offset_right = -20.0
	sc.offset_top = Tema.margen_superior(24.0)
	sc.offset_bottom = -76.0
	capa.add_child(sc)
	var hoja := raiz.get_child(1) as Control
	var foco := raiz.get_viewport().gui_get_focus_owner() if raiz.is_inside_tree() else null
	if foco != null and hoja.is_ancestor_of(foco):  # con el teclado, Enter seguía pulsando el botón que quedó tapado
		foco.release_focus()
	hoja.focus_behavior_recursive = Control.FOCUS_BEHAVIOR_DISABLED
	var volver := func() -> void:
		capa.queue_free()
		hoja.focus_behavior_recursive = Control.FOCUS_BEHAVIOR_INHERITED
		raiz.set_meta("atras", cerrar)
	var atras := Tema.boton("Atrás", Tema.PANEL, Tema.TEXTO, 15, 48)
	atras.anchor_top = 1.0
	atras.anchor_bottom = 1.0
	atras.anchor_right = 1.0
	atras.offset_left = 20.0
	atras.offset_right = -20.0
	atras.offset_top = -66.0
	atras.offset_bottom = -18.0
	atras.pressed.connect(volver)
	capa.add_child(atras)
	raiz.set_meta("atras", volver)
	raiz.add_child(TransicionVista.vigilar_salida(capa))
	TransicionVista.entrar(capa, Vector2(0.0, TransicionVista.ALZA_HOJA))
