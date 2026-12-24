class_name PantallaEnciclopedia
extends Control
## Enciclopedia del juego y colección de cartas. Pedidos textuales del dueño (22-dic-2026), que reabren el congelamiento §EJ solo para esto:
## «un agente mas para una wikipedia interna, como colecion, incluyendo a futuro digfrentes cartas por epoca» y «en este caso si te autorizo
## nuevas mecanicas y pantallas junto a modificar lugar y acceso a las pantallas».
## Solo presentación: lee los datos que ya existen (EnciclopediaCatalogo), recuerda qué cartas se han visto (EnciclopediaColeccion) y no toca
## las reglas, el guardado ni la huella, ni da bonos. «Finales y logros» abre la galería de siempre (GaleriaFinales) y los conceptos son los
## del Glosario. Se abre desde el menú principal, desde Pausa y desde Gestión › Partido (en el teléfono no hay Pausa).
## Vertical: portada, lista y página, una a la vez. Horizontal: portada o lista a la izquierda y la página a la derecha.

const ANCHO_LISTA := 470.0
const MAX_HISTORIA := 30

var cat: EnciclopediaCatalogo
var categoria := ""  # "" = portada
var filtro := {}  # {grupo, conj, tema, nuevas} de la categoría abierta
var _historia: Array = []  # páginas abiertas, la última es la que se ve
var _titulo: Label
var _busca: LineEdit
var _chips: VBoxContainer
var _cuenta: Label
var _portada: ScrollContainer
var _vacio: PanelContainer
var _lista: ListaVirtual
var _izq: VBoxContainer
var _ficha: ScrollContainer
var _volver: Button
var _dos := false  # horizontal: lista y página a la vez


static func abrir(padre: Node, datos: Dictionary = {}) -> PantallaEnciclopedia:
	var p := PantallaEnciclopedia.new()
	p.cat = EnciclopediaCatalogo.comun(datos if not datos.is_empty() else _datos_de(padre))
	padre.add_child(p)
	return p


static func junto(glosario: Button, padre: Node) -> HBoxContainer:
	## El botón del Glosario y el de la Enciclopedia en la misma fila (Pausa y Gestión › Partido): no agrega una fila.
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 8)
	var e := glosario.duplicate(0) as Button
	e.name = "AbrirEnciclopedia"
	e.text = Idioma.t("Enciclopedia") + ("  ›" if glosario.text.ends_with("›") else "")
	e.pressed.connect(func() -> void: abrir(padre))
	for b: Button in [glosario, e]:
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		h.add_child(b)
	return h


static func _datos_de(padre: Node) -> Dictionary:
	## Los datos que Main ya tiene cargados; {} si no están a mano (el catálogo los lee).
	if padre.is_inside_tree():
		for n in padre.get_tree().root.get_children():
			if n.get("datos") is Dictionary and (n.get("datos") as Dictionary).has("cartas"):
				return n.get("datos")
	return {}


func _init() -> void:
	name = "Enciclopedia"
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	Tapa.cubrir(self)
	set_meta("atras", atras)


func _ready() -> void:
	EnciclopediaColeccion.volcar()
	if cat == null:
		cat = EnciclopediaCatalogo.comun({})
	_dos = Disposicion.activa()
	var fondo := ColorRect.new()
	fondo.color = Tema.OCEANO
	fondo.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(fondo)
	var fila := HBoxContainer.new()
	fila.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	fila.offset_left = Disposicion.lado(16.0, 1100.0)
	fila.offset_right = -fila.offset_left
	fila.offset_top = Tema.margen_superior() + 8.0
	fila.offset_bottom = -12.0 - Tema.margen_inferior()
	fila.add_theme_constant_override("separation", 20)
	add_child(fila)
	_izq = FilasUI.col(8)
	_izq.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	if _dos:
		_izq.custom_minimum_size.x = ANCHO_LISTA
		_izq.size_flags_stretch_ratio = 0.8
	fila.add_child(_izq)
	_titulo = Tema.etiqueta_corta("Enciclopedia", FilasUI.TAM_TITULO_PANTALLA, Tema.TEXTO, true)
	_titulo.name = "TituloEnciclopedia"
	_titulo.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	_izq.add_child(_titulo)
	_busca = Tema.campo("Buscar en la enciclopedia", 60)
	_busca.name = "BuscarEnciclopedia"
	_busca.custom_minimum_size.y = 46.0
	_busca.accessibility_name = Idioma.t("Buscar en la enciclopedia")
	_busca.text_changed.connect(func(_t: String) -> void: _filtrar())
	_izq.add_child(_busca)
	_chips = FilasUI.col(6)
	_izq.add_child(_chips)
	_cuenta = Tema.etiqueta("", 12, Tema.ORO, false, 600)
	_cuenta.name = "CuentaEnciclopedia"
	_izq.add_child(_cuenta)
	_portada = FilasUI.scroll(FilasUI.col(8))
	_izq.add_child(_portada)
	_lista = ListaVirtual.new()
	_lista.name = "ListaEnciclopedia"
	_lista.alto = roundf(26.0 + 32.0 * maxf(1.0, Ajustes.escala_texto()))
	_lista.crear_fila = _crear_fila
	_lista.pintar_fila = _pintar_fila
	_lista.al_elegir = abrir_pagina
	_izq.add_child(_lista)
	_vacio = FilasUI.vacio("")
	_izq.add_child(_vacio)
	_ficha = ScrollContainer.new()
	_ficha.name = "ZonaFicha"
	_ficha.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_ficha.follow_focus = true
	_ficha.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_ficha.size_flags_vertical = Control.SIZE_EXPAND_FILL
	if _dos:
		fila.add_child(_ficha)
	else:
		_izq.add_child(_ficha)
	_volver = Tema.boton("Volver", Tema.PANEL, Tema.TEXTO, 15, 48)
	_volver.name = "VolverEnciclopedia"
	_volver.pressed.connect(atras)
	_izq.add_child(_volver)
	ir_a("")
	Movimiento.aparecer(fila)


func _exit_tree() -> void:
	EnciclopediaColeccion.volcar()


# --- Navegación ---

func ir_a(c: String, p_filtro: Dictionary = {}) -> void:
	## Abre la portada («») o la lista de una categoría.
	categoria = c
	filtro = p_filtro.duplicate()
	_historia.clear()
	_busca.text = ""
	if c == "":
		_armar_portada()
	_armar_chips()
	_mostrar()
	_filtrar()


func atras() -> void:
	## Un paso atrás: página anterior, lista, portada y, al final, cierra (botón «Volver», Atrás de Android y Esc).
	if not _historia.is_empty() and not (_dos and _historia.size() == 1):
		_historia.pop_back()
		_mostrar()
		_lista.repintar()
	elif categoria != "":
		ir_a("")
	elif _busca.text != "":
		_historia.clear()
		_busca.text = ""
		_mostrar()
		_filtrar()
	else:
		queue_free()


func abrir_pagina(p: Dictionary) -> void:
	if p.is_empty():
		return
	if _historia.is_empty() or _historia.back()["id"] != p["id"]:
		if _dos and _lista.is_visible_in_tree() and p in _lista.datos():
			_historia.clear()  # en horizontal, elegir en la lista cambia la página; solo los enlaces dejan rastro para volver
		_historia.append(p)
		if _historia.size() > MAX_HISTORIA:
			_historia.pop_front()
	_busca.release_focus()
	_mostrar()
	if p.has("cid"):
		EnciclopediaColeccion.leida(String(p["cid"]))
	_lista.repintar()


func _mostrar() -> void:
	## Página abierta o lista. En vertical ocupan el mismo lugar; en horizontal la página va siempre a la derecha.
	var con := not _historia.is_empty()
	for h in _ficha.get_children():
		if h is ScrollBar:
			continue
		_ficha.remove_child(h)
		h.queue_free()
	var lista_visible := _dos or not con
	_busca.visible = lista_visible
	_chips.visible = lista_visible and _chips.get_child_count() > 0
	_cuenta.visible = lista_visible and _cuenta.text != ""
	_ficha.visible = con or _dos
	_titulo.text = _nombre_categoria(categoria)
	_mostrar_lista(lista_visible)
	if con:
		var f := FichaEnciclopedia.crear(_historia.back(), cat, abrir_pagina, func(id: String) -> void: ir_a("cartas", {"conj": id}))
		f.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		_ficha.add_child(f)
		_ficha.scroll_vertical = 0
		Movimiento.aparecer(f)
	elif _dos:
		var v := FilasUI.vacio("Elige una página para leerla aquí.", "escuela")
		v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		_ficha.add_child(v)


func _mostrar_lista(si: bool) -> void:
	var en_portada := categoria == "" and _busca.text.strip_edges() == ""
	_portada.visible = si and en_portada
	_lista.visible = si and not en_portada and not _lista.datos().is_empty()
	_vacio.visible = si and not en_portada and _lista.datos().is_empty()
	_vacio.size_flags_vertical = Control.SIZE_EXPAND_FILL


static func _nombre_categoria(c: String) -> String:
	for par in EnciclopediaCatalogo.CATEGORIAS:
		if String(par[0]) == c:
			return String(par[1])
	return "Enciclopedia"


# --- Portada ---

func _armar_portada() -> void:
	var col := _portada.get_child(0) as VBoxContainer
	for h in col.get_children():
		col.remove_child(h)
		h.queue_free()
	for par in EnciclopediaCatalogo.CATEGORIAS:
		col.add_child(_mosaico(String(par[0]), String(par[1]), String(par[2])))
	col.add_child(FilasUI.nota("Lo informativo está abierto desde el principio; las cartas se descubren al jugar. Cifras de las cartas: ilustrativas."))
	Movimiento.escalonar(col)


func _mosaico(id: String, nombre: String, icono: String) -> Button:
	var avance := Vector2i(-1, -1)
	var linea := ""
	match id:
		"cartas":
			avance = cat.avance()
			linea = FichaEnciclopedia.texto_avance(avance)
			if EnciclopediaColeccion.n_nuevas() > 0:
				linea += " · " + Tema.cuantos(EnciclopediaColeccion.n_nuevas(), "nueva", "nuevas")
		"epocas": linea = Idioma.t("Épocas, gobiernos y figuras")
		"instituciones": linea = Idioma.t("Qué hace cada una y cómo se nombra")
		"paises": linea = Idioma.t("Países de la ONU y dónde participa Chile")
		"conceptos": linea = Idioma.t("El glosario: términos y siglas")
		"finales":
			var f := GaleriaFinales.filas(cat.leyes, Coleccion.cargar())
			avance = Vector2i(int(f["n_finales"]) + int(f["n_logros"]) + int(f["n_carrera"]), (f["finales"] as Array).size() + (f["logros"] as Array).size() + (f["carrera"] as Array).size())
			linea = Idioma.t("%d de %d alcanzados") % [avance.x, avance.y]
	var b := Button.new()
	b.name = "Cat_" + id
	b.accessibility_name = "%s. %s" % [Idioma.t(nombre), linea]
	b.mouse_filter = Control.MOUSE_FILTER_PASS
	Tema.estilo_tarjeta(b)
	var h := HBoxContainer.new()
	h.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	h.offset_left = 14.0
	h.offset_right = -14.0
	h.add_theme_constant_override("separation", 14)
	h.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.add_child(h)
	var ic := Icono.crear(icono, Tema.ORO, 24.0)
	ic.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	h.add_child(ic)
	var v := FilasUI.col(2)
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	h.add_child(v)
	v.add_child(_una_linea(nombre, 15, Tema.TEXTO, true))
	v.add_child(_una_linea(linea, 12, Tema.TEXTO_SUAVE, false))
	if avance.y > 0:
		var barra := FilasUI.chip_barra(0.0, Tema.ORO)
		barra.mouse_filter = Control.MOUSE_FILTER_IGNORE
		for parte in ["background", "fill"]:
			(barra.get_theme_stylebox(parte) as StyleBoxFlat).set_content_margin_all(0.0)  # barra fina de 8 px
		v.add_child(barra)
		Movimiento.barra(barra, 100.0 * float(avance.x) / float(avance.y))
	b.custom_minimum_size.y = maxf(68.0, roundf(28.0 + 40.0 * Ajustes.escala_texto()))
	b.pressed.connect(func() -> void:
		if id == "finales":
			add_child(GaleriaFinales.crear(cat.leyes, cat.vida))
		else:
			ir_a(id))
	return b


static func _una_linea(t: String, tam: int, color: Color, titulo: bool) -> Label:
	## Una sola línea que respeta el tamaño de letra elegido y termina en «…» si no cabe.
	var l := Tema.etiqueta(t, tam, color, titulo)
	l.autowrap_mode = TextServer.AUTOWRAP_OFF
	l.clip_text = true
	l.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	return l


# --- Filtros y lista ---

func _armar_chips() -> void:
	for h in _chips.get_children():
		_chips.remove_child(h)
		h.queue_free()
	if categoria == "cartas":
		var fila: Array = [["", "Todas"]]
		if EnciclopediaColeccion.n_nuevas() > 0:
			fila.append(["*", Idioma.t("Nuevas (%d)") % EnciclopediaColeccion.n_nuevas()])
		for c in cat.conjuntos():
			fila.append([c["id"], c["titulo"]])
		_fila_chips("conj", fila)
		var temas: Array = [["", "Todos los temas"]]
		for t in EnciclopediaCatalogo.TEMAS:
			temas.append([t, EnciclopediaCatalogo.TEMAS[t]])
		_fila_chips("tema", temas)
	elif not (EnciclopediaCatalogo.GRUPOS.get(categoria, []) as Array).is_empty():
		_fila_chips("grupo", [["", "Todas" if categoria == "instituciones" else "Todos"]] + (EnciclopediaCatalogo.GRUPOS[categoria] as Array))


func _fila_chips(clave: String, opciones: Array) -> void:
	var sc := ScrollContainer.new()
	sc.name = "Chips_" + clave
	sc.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_SHOW_NEVER
	sc.follow_focus = true
	sc.custom_minimum_size.y = 44.0
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 6)
	sc.add_child(h)
	for par in opciones:
		var b := Tema.boton_secundario(String(par[1]), Tema.CREMA, 44.0)
		b.name = "Chip_" + String(par[0]).validate_node_name().replace("*", "nuevas")
		b.set_meta("valor", String(par[0]))
		b.mouse_filter = Control.MOUSE_FILTER_PASS
		b.pressed.connect(func() -> void: _elegir_chip(clave, String(par[0])))
		h.add_child(b)
	_chips.add_child(sc)
	_pintar_chips()


func _elegir_chip(clave: String, valor: String) -> void:
	if clave == "conj":
		filtro["nuevas"] = valor == "*"
		filtro["conj"] = "" if valor == "*" else valor
	else:
		filtro[clave] = valor
	if _dos:
		_historia.clear()
		_mostrar()
	_filtrar()


func _pintar_chips() -> void:
	for sc in _chips.get_children():
		var clave := String(sc.name).trim_prefix("Chips_")
		var actual := "*" if clave == "conj" and bool(filtro.get("nuevas", false)) else String(filtro.get(clave, ""))
		for b: Button in sc.get_child(0).get_children():
			var si := String(b.get_meta("valor")) == actual
			Tema.colorear(b, Tema.ORO if si else FilasUI.HONDO, Tema.TINTA if si else Tema.CREMA)
			b.accessibility_description = Idioma.t("Elegido") if si else ""
			if si and actual != "":
				_a_la_vista(sc, b)


static func _a_la_vista(sc: ScrollContainer, b: Button) -> void:
	## El filtro elegido puede estar fuera de la fila (se llegó desde la página de una época): se muestra cuando ya tiene su tamaño.
	for _i in range(2):
		await (Engine.get_main_loop() as SceneTree).process_frame
	if is_instance_valid(b) and is_instance_valid(sc) and b.is_inside_tree():
		sc.ensure_control_visible(b)


func _filtrar() -> void:
	_pintar_chips()
	var q := _busca.text.strip_edges()
	var res: Array = [] if categoria == "" and q == "" else cat.buscar(categoria, q, filtro)
	_lista.poner(res)
	var t := ""
	if categoria == "cartas" and q == "" and not bool(filtro.get("nuevas", false)) and String(filtro.get("tema", "")) == "":
		t = FichaEnciclopedia.texto_avance(cat.avance(String(filtro.get("conj", ""))))
	elif categoria != "" or q != "":
		t = Tema.cuantos(res.size(), "página", "páginas")
	var conj := String(filtro.get("conj", ""))
	var sin_cartas := categoria == "cartas" and conj != "" and cat.avance(conj).y == 0
	if sin_cartas:
		t = ""
	(_vacio.get_child(0).get_child(1) as Label).text = "Cartas propias de esta época: próximamente." if sin_cartas else "Nada coincide. Prueba con otra palabra o quita un filtro."
	_cuenta.text = t
	var lista_visible := _dos or _historia.is_empty()
	_cuenta.visible = lista_visible and t != ""
	_mostrar_lista(lista_visible)


func _crear_fila() -> Button:
	var b := Button.new()
	b.add_theme_stylebox_override("focus", Tema.foco())
	var h := HBoxContainer.new()
	h.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	h.offset_left = 10.0
	h.offset_right = -10.0
	h.add_theme_constant_override("separation", 10)
	h.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.add_child(h)
	var ic := Icono.crear("card", Tema.ORO, 20.0)
	ic.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	h.add_child(ic)
	var v := FilasUI.col(0)
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	h.add_child(v)
	v.add_child(_una_linea("", 13, Tema.TEXTO, true))
	v.add_child(_una_linea("", 11, Tema.TEXTO_SUAVE, false))
	var nueva := Tema.etiqueta_corta("NUEVA", 10, Tema.ORO, false, 800)
	nueva.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	h.add_child(nueva)
	b.set_meta("partes", [ic, v.get_child(0), v.get_child(1), nueva])
	return b


func _pintar_fila(b: Button, p: Dictionary) -> void:
	var tapada := EnciclopediaCatalogo.oculta(p)
	var partes: Array = b.get_meta("partes")
	var titulo := Idioma.t("Carta por descubrir") if tapada else String(p["titulo"])
	var sub := String(p["sub"])
	if String(p["grupo"]) == "epoca":
		var av := cat.avance(String(p["dato"]["id"]))
		sub += " · " + (Idioma.t("cartas: %d de %d") % [av.x, av.y] if av.y > 0 else Idioma.t("cartas propias: próximamente"))
	var ic := partes[0] as Icono
	ic.tipo = String(p["icono"])
	ic.color = Color(Tema.TEXTO_SUAVE, 0.45) if tapada else Tema.ORO
	ic.queue_redraw()
	(partes[1] as Label).text = titulo
	(partes[1] as Label).add_theme_color_override("font_color", Tema.TEXTO_SUAVE if tapada else Tema.TEXTO)
	(partes[2] as Label).text = sub
	var nueva := p.has("cid") and EnciclopediaColeccion.es_nueva(String(p["cid"]))
	(partes[3] as Label).visible = nueva
	var elegida: bool = _dos and not _historia.is_empty() and _historia.back()["id"] == p["id"]
	var fondo := Color(Tema.PANEL, 0.35) if tapada else FilasUI.HONDO
	Tema.colorear(b, fondo, Tema.TEXTO, 12, Tema.ORO if elegida else (Color(p["color"]) if String(p["cat"]) == "cartas" and not tapada else Color("#2A6290")), 2 if elegida else 1)
	b.accessibility_name = "%s. %s%s" % [titulo, sub, (". " + Idioma.t("Nueva")) if nueva else ""]
