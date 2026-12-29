class_name RielRegiones
extends ScrollContainer
## Riel de regiones sobre el mapa del día (pedido del usuario del 27-nov-2026, opción elegida «Mapa A + riel»): las 16
## regiones de norte a sur con su aprobación, deslizable. Tocar una la elige y acerca el mapa sobre ella; tocar la ya
## elegida abre su detalle (Nación, o el mapa urbano para la Metropolitana).

signal elegida(id: String)
signal detalle(id: String)
signal cambiar_capa

var _botones: Dictionary = {}  # id -> Button
var _valores: Dictionary = {}  # id -> Label del porcentaje
var _seleccion := ""
var _previos: Dictionary = {}  # id -> aprobación mostrada: al cambiar, la cifra cuenta y aparece una flecha
var _flechas: Dictionary = {}  # id -> Icono «up» / «down»
var _norte_sur: Array[String] = []  # orden geográfico de los datos (el de siempre)
var _nombres: Dictionary = {}  # id -> nombre corto
var _aprob: Dictionary = {}  # última aprobación pintada
var _col: VBoxContainer
var cabecera: Button  # #19: alterna el orden norte-sur, por aprobación y por nombre

const ORDENES := ["norte_sur", "aprobacion", "nombre"]
const TEXTO_ORDEN := {"norte_sur": "Orden: norte a sur", "aprobacion": "Orden: aprobación", "nombre": "Orden: nombre"}
static var orden := "norte_sur"  # #19 (dueño, 9-dic-2026): norte-sur por defecto; se recuerda mientras la app está abierta


var huella: Dictionary = {}  # §R13: región -> puntos de voto que tu campaña ya dejó ahí (CampanaDecisiones.regional); vacío fuera de campaña
var capa: Dictionary = {}  # otra capa en vez de la aprobación (CapasPintura.datos): cifras, colores y leyenda; {} es la aprobación
var boton_capa: Button  # elige qué se pinta en el mapa (SelectorCapas)
var _leyenda: HFlowContainer  # una línea; con letra grande baja
var _huellas: Dictionary = {}  # id -> Label con «▲ +1,2» (la huella de campaña de la región)


func construir(regiones: Array) -> void:
	horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 6)
	col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	add_child(col)
	_col = col
	cabecera = Button.new()
	cabecera.name = "OrdenRiel"
	cabecera.custom_minimum_size = Vector2(0.0, Tema.TACTIL)
	cabecera.add_theme_font_override("font", Tema.fuente_texto(600))
	cabecera.add_theme_font_size_override("font_size", 11)
	cabecera.add_theme_color_override("font_color", Tema.ORO)
	cabecera.add_theme_color_override("font_hover_color", Tema.ORO)
	cabecera.add_theme_color_override("font_pressed_color", Tema.ORO)
	var caja_orden := Tema.caja(Color(0.04, 0.13, 0.21, 0.92), 12, Color("#2B5D86"), 1)
	caja_orden.content_margin_left = 4.0  # comparte la fila con el botón de capas
	caja_orden.content_margin_right = 4.0
	for e in ["normal", "hover", "pressed"]:
		cabecera.add_theme_stylebox_override(e, caja_orden)
	cabecera.add_theme_stylebox_override("focus", Tema.foco())  # ronda 6: foco de teclado visible en escritorio
	cabecera.tooltip_text = "Toca para cambiar el orden: norte a sur, por aprobación o por nombre"
	cabecera.pressed.connect(alternar_orden)
	cabecera.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	cabecera.clip_text = true
	var arriba := HBoxContainer.new()
	arriba.add_theme_constant_override("separation", 6)
	arriba.add_child(cabecera)
	boton_capa = Button.new()
	boton_capa.name = "CapaMapa"
	boton_capa.custom_minimum_size = Vector2(48.0, Tema.TACTIL)
	boton_capa.tooltip_text = "Qué se pinta en el mapa: aprobación, obras, alcaldes o gobernadores"
	boton_capa.accessibility_name = boton_capa.tooltip_text
	boton_capa.add_theme_stylebox_override("focus", Tema.foco())
	var ic := Icono.crear("layers", Tema.ORO, 24.0)
	ic.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var centro := CenterContainer.new()
	centro.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	centro.mouse_filter = Control.MOUSE_FILTER_IGNORE
	centro.add_child(ic)
	boton_capa.add_child(centro)
	boton_capa.pressed.connect(func() -> void: cambiar_capa.emit())
	arriba.add_child(boton_capa)
	col.add_child(arriba)
	_leyenda = HFlowContainer.new()
	_leyenda.add_theme_constant_override("h_separation", 7)
	_leyenda.add_theme_constant_override("v_separation", 1)
	_leyenda.name = "LeyendaCapa"
	col.add_child(_leyenda)
	for r in regiones:
		var id := String(r["id"])
		_norte_sur.append(id)
		_nombres[id] = NombreRegion.corto(String(r["nombre"]))
		var b := Button.new()
		b.custom_minimum_size = Vector2(48.0, 48.0)  # #222: 48×48 dp en el riel (sobre el mínimo general de 44)
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.add_theme_stylebox_override("focus", Tema.foco())  # ronda 6: foco de teclado visible en escritorio
		var fila := HBoxContainer.new()
		fila.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		fila.offset_left = 10.0
		fila.offset_right = -10.0
		fila.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var nombre := Tema.etiqueta_corta(NombreRegion.corto(String(r["nombre"])), 12, Tema.TEXTO, false, 600)
		nombre.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		nombre.clip_text = true
		nombre.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		nombre.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		var valor := Tema.etiqueta_corta("", 12, Tema.TEXTO, true)
		valor.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		var flecha := Icono.crear("up", Tema.TEXTO, 12.0)
		flecha.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		flecha.visible = false
		var hu := Tema.etiqueta_corta("", 10, Tema.ORO, true)
		hu.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		hu.visible = false
		_huellas[id] = hu
		fila.add_child(nombre)
		fila.add_child(hu)
		fila.add_child(flecha)
		fila.add_child(valor)
		_flechas[id] = flecha
		b.add_child(fila)
		b.pressed.connect(func() -> void:
			if id == _seleccion:
				detalle.emit(id)
			else:
				elegida.emit(id))
		col.add_child(b)
		_botones[id] = b
		_valores[id] = valor
	_ordenar()


func pintar(aprobacion: Dictionary, seleccion: String) -> void:
	## Porcentaje y color de cada región; la elegida con borde dorado y siempre a la vista en el riel.
	var cambio := seleccion != _seleccion
	_seleccion = seleccion
	_aprob = (capa["valores"] if not capa.is_empty() else aprobacion).duplicate()
	_ordenar()
	_pintar_leyenda()
	for id in _botones.keys():
		var v := float(aprobacion.get(id, 0.0))
		var antes: float = _previos.get(id, v)
		_previos[id] = v
		var flecha: Icono = _flechas[id]
		if roundi(antes) != roundi(v):  # cambió: flecha hacia donde se movió y la cifra cuenta
			flecha.tipo = "up" if v > antes else "down"
			flecha.color = Tema.bien() if v > antes else FilasUI.ROJO_TEXTO
			flecha.visible = true
			flecha.queue_redraw()
			if Movimiento.activo() and capa.is_empty():
				Movimiento.contar(_valores[id], v, func(x: float) -> String: return Tema.pct(x), antes)
			else:
				(_valores[id] as Label).text = Tema.pct(v)
		else:
			(_valores[id] as Label).text = Tema.pct(v)
		(_valores[id] as Label).add_theme_color_override("font_color", Tema.color_aprobacion(v + 12.0))
		if flecha.visible and not capa.is_empty():  # la flecha es de la aprobación: vuelve con ella
			flecha.visible = false
			flecha.set_meta("vuelve", true)
		elif capa.is_empty() and flecha.has_meta("vuelve"):
			flecha.visible = true
			flecha.remove_meta("vuelve")
		if not capa.is_empty():
			(_valores[id] as Label).text = String(capa["textos"].get(id, ""))
			(_valores[id] as Label).add_theme_color_override("font_color", capa["colores"].get(id, Tema.TEXTO) if capa["colores"].get(id) != CapasPintura.SIN_DATO else Tema.TEXTO_SUAVE)
		var h := float(huella.get(id, 0.0))  # §R13: dónde ya dejaste huella de campaña (dorado: suma; gris: resta)
		(_huellas[id] as Label).visible = absf(h) >= 0.05
		(_huellas[id] as Label).text = Tema.dec_signo(h)
		(_huellas[id] as Label).add_theme_color_override("font_color", Tema.ORO if h > 0.0 else Tema.TEXTO_SUAVE)
		(_botones[id] as Button).accessibility_description = Idioma.t("Huella de tu campaña: %s puntos de voto") % Tema.dec_signo(h) if absf(h) >= 0.05 else ""
		var on: bool = id == seleccion
		var caja := Tema.caja(Color(0.07, 0.2, 0.32, 0.92) if not on else Tema.PANEL, 12, Tema.ORO if on else Color("#2B5D86"), 2 if on else 1)
		for e in ["normal", "hover", "pressed"]:
			(_botones[id] as Button).add_theme_stylebox_override(e, caja)
	if cambio and _botones.has(seleccion):
		ensure_control_visible.call_deferred(_botones[seleccion])


func _pintar_leyenda() -> void:
	## Qué significa cada color cuando el mapa no muestra la aprobación.
	for h in _leyenda.get_children():
		_leyenda.remove_child(h)
		h.queue_free()
	_leyenda.visible = not capa.is_empty()
	var borde := Tema.caja(Color(0.04, 0.13, 0.21, 0.92) if capa.is_empty() else Tema.PANEL, 12, Color("#2B5D86") if capa.is_empty() else Tema.ORO, 1 if capa.is_empty() else 2)
	for e in ["normal", "hover", "pressed"]:
		boton_capa.add_theme_stylebox_override(e, borde)
	for par: Array in capa.get("leyenda", []):
		var fila := HBoxContainer.new()
		fila.add_theme_constant_override("separation", 3)
		var punto := ColorRect.new()
		punto.color = par[0]
		punto.custom_minimum_size = Vector2(9.0, 9.0)
		punto.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		fila.add_child(punto)
		fila.add_child(Tema.etiqueta_corta(String(par[1]), 10, Tema.TEXTO))
		_leyenda.add_child(fila)


func boton(id: String) -> Control:
	return _botones.get(id, null)


## #19: ids en el orden pedido. «aprobacion» va de mayor a menor (empate: norte a sur); «nombre», alfabético sin tildes.
static func ordenar_ids(norte_sur: Array[String], modo: String, aprobacion: Dictionary, nombres: Dictionary) -> Array[String]:
	var ids: Array[String] = norte_sur.duplicate()
	if modo == "aprobacion":
		ids.sort_custom(func(a: String, b: String) -> bool:
			var va := float(aprobacion.get(a, 0.0))
			var vb := float(aprobacion.get(b, 0.0))
			return va > vb if not is_equal_approx(va, vb) else norte_sur.find(a) < norte_sur.find(b))
	elif modo == "nombre":
		ids.sort_custom(func(a: String, b: String) -> bool:
			return PantallaCartera._sin_tildes(String(nombres.get(a, a))) < PantallaCartera._sin_tildes(String(nombres.get(b, b))))
	return ids


func alternar_orden() -> void:
	orden = ORDENES[(ORDENES.find(orden) + 1) % ORDENES.size()]
	_ordenar()
	if _botones.has(_seleccion):
		ensure_control_visible.call_deferred(_botones[_seleccion])


## Ids en el orden en que se ven ahora en el riel.
func orden_visible() -> Array[String]:
	var r: Array[String] = []
	for h in _col.get_children():
		for id in _botones.keys():
			if _botones[id] == h:
				r.append(String(id))
	return r


func _ordenar() -> void:
	if _col == null:
		return
	cabecera.text = tr("Orden: cantidad" if orden == "aprobacion" and not capa.is_empty() else String(TEXTO_ORDEN.get(orden, TEXTO_ORDEN["norte_sur"])))
	var i := 2  # la cabecera y la leyenda van siempre primero
	for id in ordenar_ids(_norte_sur, orden, _aprob, _nombres):
		_col.move_child(_botones[id], i)
		i += 1
