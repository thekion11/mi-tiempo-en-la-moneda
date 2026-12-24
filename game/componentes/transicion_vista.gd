class_name TransicionVista
extends RefCounted
## Paso suave entre pantallas, pestañas y hojas. Lo que se va no sigue vivo mientras se despide: se libera al instante, como
## siempre, y lo que se desvanece es una foto del último cuadro dibujado, copiada dentro de la GPU. Así la pantalla vieja no procesa, no recibe señales
## ni toques, no deja fugas y no confunde al botón Atrás ni a quien pregunta «¿hay algo abierto?».
## Solo presentación. Sin animaciones (o en headless, donde no hay cuadro que fotografiar) el cambio es inmediato; con
## «Reducir movimiento» quedan solo los fundidos.

const SALIDA := 0.2  # lo que tarda en desvanecerse la foto
const PASO_LATERAL := 34.0  # px que recorre un panel al entrar desde su lado
const ALZA_HOJA := 64.0  # px que sube una hoja al abrirse y baja al cerrarse
const CAPA := 60  # CanvasLayer de la foto: sobre las pantallas, bajo los rótulos de captura
const LADO_FOTO := 720.0  # px del lado corto de la foto como máximo: en pantallas densas dura 0,2 s y no hace falta más
const ORDEN := ["mapa", "comite", "nacion", "congreso", "gabinete"]  # de izquierda a derecha en la barra

static var _foto: CanvasLayer  # la única foto viva
static var _cuadro_foto := -1  # cuadro en que se tomó (dos cambios en el mismo cuadro comparten foto)
static var _cuadro_tamano := -10  # último cambio de tamaño de la ventana: su último cuadro ya no calza


static func vivo(n: Node) -> bool:
	## false si el nodo o alguno de sus ancestros se está despidiendo (Movimiento.salir) o ya se va a liberar.
	while n != null:
		if n.has_meta("_saliendo") or n.is_queued_for_deletion():
			return false
		n = n.get_parent()
	return true


static func abiertos(capa: Node, salvo: Node = null) -> bool:
	## ¿Hay algo abierto en la capa? No cuenta `salvo` (el aviso breve) ni lo que se está despidiendo.
	return capa.get_children().any(func(h: Node) -> bool: return h != salvo and not h.has_meta("_saliendo"))


static func cambio_tamano() -> void:
	## Giro, pantalla dividida, plegable o ventana estirada: la foto en curso tiene el tamaño viejo y taparía lo nuevo deformada.
	_quitar_foto()
	_cuadro_tamano = Engine.get_process_frames()


# ------------------------------------------------------------------ la foto que se desvanece
static func _quitar_foto() -> void:
	if is_instance_valid(_foto):
		_foto.queue_free()
	_foto = null


static func _capturar(arbol: SceneTree) -> SubViewport:
	## Copia del último cuadro dibujado, o null si no hay (headless, primer cuadro o ventana recién redimensionada). La copia la
	## hace la GPU al empezar el cuadro siguiente: un SubViewport se dibuja una sola vez y antes que la ventana, cuya textura aún
	## guarda el cuadro anterior. Leerla con get_image() obligaba a esperar a la GPU, bajar toda la pantalla y volver a subirla.
	if not Movimiento.activo() or DisplayServer.get_name() == "headless" or Engine.get_frames_drawn() < 2 or Engine.get_process_frames() - _cuadro_tamano < 3:
		return null
	var pantalla := arbol.root.get_texture()
	var tam := pantalla.get_size()
	if tam.x < 1.0 or tam.y < 1.0:
		return null
	var copia := SubViewport.new()
	copia.disable_3d = true
	copia.size = Vector2i((tam * minf(1.0, LADO_FOTO / minf(tam.x, tam.y))).round())
	copia.render_target_update_mode = SubViewport.UPDATE_ONCE
	var img := TextureRect.new()
	img.texture = pantalla
	img.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	img.size = Vector2(copia.size)
	copia.add_child(img)
	return copia


static func _poner_copia(arbol: SceneTree, baja: bool, recorte: Rect2 = Rect2(), velo: Color = Color.TRANSPARENT) -> void:
	## La copia vive dentro de la capa de la foto: se libera con ella.
	var copia := _capturar(arbol)
	var capa := poner_foto(arbol, copia.get_texture() if copia != null else null, baja, recorte, velo)
	if capa != null:
		capa.add_child(copia)
	elif copia != null:
		copia.free()


static func despedir(arbol: SceneTree, baja: bool = false) -> void:
	## La vista actual se funde sobre lo que viene (y con `baja`, además desciende, como una hoja que se guarda).
	if not Movimiento.activo() or arbol == null or (is_instance_valid(_foto) and _cuadro_foto == Engine.get_process_frames()):
		return
	_poner_copia(arbol, baja)


static func poner_foto(arbol: SceneTree, tex: Texture2D, baja: bool = false, recorte: Rect2 = Rect2(), velo: Color = Color.TRANSPARENT) -> CanvasLayer:
	## `recorte` (en coordenadas de la interfaz): solo esa parte de la foto, sobre un velo que también se funde.
	_quitar_foto()
	if tex == null or not Movimiento.activo():
		return null
	var lienzo := arbol.root.get_visible_rect().size
	var capa := CanvasLayer.new()
	capa.name = "FotoTransicion"
	capa.layer = CAPA
	var tw_nodos: Array[CanvasItem] = []
	if recorte.has_area():
		var fondo := ColorRect.new()
		fondo.color = velo
		fondo.set_anchors_preset(Control.PRESET_FULL_RECT)
		tw_nodos.append(fondo)
		var escala := tex.get_size() / lienzo
		var parte := AtlasTexture.new()
		parte.atlas = tex
		parte.region = Rect2(recorte.position * escala, recorte.size * escala)
		tex = parte
	else:
		recorte = Rect2(Vector2.ZERO, lienzo)
	var img := TextureRect.new()
	img.texture = tex
	img.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	img.position = recorte.position
	img.size = recorte.size
	tw_nodos.append(img)
	for n in tw_nodos:
		(n as Control).mouse_filter = Control.MOUSE_FILTER_IGNORE
		capa.add_child(n)
	arbol.root.add_child(capa)
	_foto = capa
	_cuadro_foto = Engine.get_process_frames()
	var tw := capa.create_tween().set_parallel(true).set_trans(Tween.TRANS_CUBIC)
	for n in tw_nodos:
		tw.tween_property(n, "modulate:a", 0.0, SALIDA).set_ease(Tween.EASE_OUT)
	if baja and Movimiento.intenso():
		tw.tween_property(img, "position:y", img.position.y + ALZA_HOJA, SALIDA).set_ease(Tween.EASE_IN)
	tw.chain().tween_callback(capa.queue_free)
	return capa


# ------------------------------------------------------------------ hojas sobre el día
static func vigilar(dia: Control, capa: Control, fondo: Control) -> void:
	## Todo lo que se abra o se cierre sobre `capa` pasa con un fundido, venga de donde venga. `fondo` es lo que una vista
	## opaca oculta al abrirse (Tapa). Solo cuentan las vistas que atienden el botón Atrás: los adornos se despiden solos.
	capa.child_entered_tree.connect(func(h: Node) -> void:
		if h.has_meta("atras") and not fondo.visible and fondo.has_meta("_tapas") and int(fondo.get_meta("_tapas")) == 1:
			despedir(dia.get_tree()))
	capa.child_exiting_tree.connect(func(h: Node) -> void:
		if h.has_meta("atras") and h.is_queued_for_deletion() and not h.has_meta("_saliendo") and vivo(dia):
			_cerrar(dia.get_tree(), h as Control))


static func vigilar_salida(vista: Control) -> Control:
	## Lo mismo para una hoja abierta dentro de otra (fuera de la capa del día): baja y se funde al cerrarse.
	vista.tree_exiting.connect(func() -> void:
		if vista.is_queued_for_deletion() and vivo(vista.get_parent()):
			_cerrar(vista.get_tree(), vista))
	return vista


static func partes(vista: Control) -> Array[Control]:
	## [velo, hoja] de una hoja con velo (pausa, delegar, facultades), o vacío si la vista no tiene esa forma.
	var r: Array[Control] = []
	if vista == null or vista.get_child_count() < 2 or not (vista.get_child(0) is ColorRect) or not (vista.get_child(1) is PanelContainer):
		return r
	var velo := vista.get_child(0) as ColorRect
	if velo.color.a < 1.0:
		r.append(velo)
		r.append(vista.get_child(1) as Control)
	return r


static func _cerrar(arbol: SceneTree, vista: Control) -> void:
	if vista == null or not Movimiento.activo() or not vista.visible or (is_instance_valid(_foto) and _cuadro_foto == Engine.get_process_frames()):
		return
	var p := partes(vista)
	if p.is_empty():
		despedir(arbol, vista is ColorRect or not (vista.get_child_count() > 0 and vista.get_child(0) is ColorRect and (vista.get_child(0) as ColorRect).color.a < 1.0))
		return
	var r := p[1].get_global_rect().intersection(Rect2(Vector2.ZERO, arbol.root.get_visible_rect().size))
	_poner_copia(arbol, true, r, (p[0] as ColorRect).color)


static func subir(vista: Control) -> Control:
	## Abre una hoja con velo: el velo se funde y la hoja sube a su sitio.
	var p := partes(vista)
	if not p.is_empty():
		entrar(p[0], Vector2.ZERO)
		entrar(p[1], Vector2(0.0, ALZA_HOJA))
	return vista


# ------------------------------------------------------------------ entradas
static func lado(de: String, a: String) -> float:
	## 1 si el panel nuevo está a la derecha del anterior en la barra, -1 a la izquierda, 0 si es el mismo o no se sabe.
	var i := ORDEN.find(de)
	var j := ORDEN.find(a)
	return 0.0 if i < 0 or j < 0 else signf(float(j - i))


static func entrar(c: Control, desde: Vector2, alfa: float = 0.0, dur: float = Movimiento.BASE) -> void:
	## Se funde desde `alfa` y llega desde `desde` (px). El desplazamiento es solo visual (offset_transform): no toca posición,
	## tamaño ni zona táctil, así que sirve también dentro de contenedores. Repetirla corta la anterior y termina exacto.
	if c == null:
		return
	if c.has_meta("_tw_vista"):
		var viejo: Variant = c.get_meta("_tw_vista")
		if is_instance_valid(viejo):
			(viejo as Tween).kill()
		c.remove_meta("_tw_vista")
	c.modulate.a = 1.0
	c.offset_transform_position = Vector2.ZERO
	c.offset_transform_enabled = false
	if not Movimiento.activo():
		return
	c.modulate.a = alfa
	var tw := c.create_tween().set_parallel(true).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	c.set_meta("_tw_vista", tw)
	tw.tween_property(c, "modulate:a", 1.0, dur)
	if desde != Vector2.ZERO and Movimiento.intenso():
		c.offset_transform_enabled = true
		c.offset_transform_position = desde
		tw.tween_property(c, "offset_transform_position", Vector2.ZERO, dur + 0.06)
		tw.chain().tween_callback(func() -> void: c.offset_transform_enabled = false)


static func panel(p: Control, de: String, a: String) -> void:
	## Pestaña de la barra: entra desde el lado hacia el que se navega. Si es la misma, rehecha tras una acción, apenas un
	## parpadeo suave: el jugador sigue leyendo donde estaba.
	var l := lado(de, a)
	entrar(p, Vector2(PASO_LATERAL * l, 0.0), 0.0 if l != 0.0 else 0.6)
