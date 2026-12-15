class_name PantallaTrenes
extends RefCounted
## «Transporte público de Chile»: trenes de EFE de solo lectura (issue #113; docs/MEJORAS_PRUEBA_03DIC.md crítica 2).
## Una pestaña por ciudad (Santiago, Valparaíso, Concepción) y cada servicio como diagrama esquemático: estaciones en
## orden de recorrido, terminales destacados y combinaciones (estaciones compartidas entre líneas) en blanco con borde.
## Datos en data/trenes_efe.json (validados con tools/validar_trenes.py). Tema claro, como el mapa urbano.

const RUTA := "res://data/trenes_efe.json"
static var _datos: Dictionary = {}


static func datos() -> Dictionary:
	if _datos.is_empty():
		_datos = Datos.leer_json(RUTA)
	return _datos


static func crear(ciudad_inicial: int = 0) -> Control:
	var d := datos()
	var capa := ColorRect.new()
	capa.color = Tema.FONDO_CLARO
	capa.set_anchors_preset(Control.PRESET_FULL_RECT)
	capa.mouse_filter = Control.MOUSE_FILTER_STOP
	Tapa.cubrir(capa)  # botón Atrás de Android y lo de abajo oculto
	var col := VBoxContainer.new()
	col.set_anchors_preset(Control.PRESET_FULL_RECT)
	col.offset_left = 16
	col.offset_right = -16
	col.offset_top = Tema.margen_superior() + 8.0
	col.offset_bottom = -12.0
	col.add_theme_constant_override("separation", 10)
	capa.add_child(col)
	var cab := HBoxContainer.new()
	var tit := VBoxContainer.new()
	tit.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tit.add_theme_constant_override("separation", -2)
	tit.add_child(Tema.etiqueta_corta("TRANSPORTE PÚBLICO DE CHILE", 10, Tema.GRIS_CLARO, false, 700))
	tit.add_child(Tema.etiqueta_corta("Trenes de EFE", 24, Tema.TINTA, true))
	cab.add_child(tit)
	var volver := Tema.boton("Volver", Color.WHITE, Tema.TINTA, 13, 44)
	for e in ["normal", "hover", "pressed"]:
		volver.add_theme_stylebox_override(e, Tema.caja(Color.WHITE, 12, Tema.TINTA, 2))
	volver.name = "BotonVolverTrenes"
	volver.pressed.connect(capa.queue_free)
	cab.add_child(volver)
	col.add_child(cab)
	var chips := HBoxContainer.new()
	chips.add_theme_constant_override("separation", 6)
	col.add_child(chips)
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	var lista := VBoxContainer.new()
	lista.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	lista.add_theme_constant_override("separation", 14)
	scroll.add_child(lista)
	col.add_child(scroll)
	var nota := Tema.etiqueta(Idioma.t("Diagrama esquemático, no a escala. Fuente: %s (corte %s). %s") % [String(d.get("fuente", "")), String(d.get("corte", "")), String(d.get("pendiente", ""))], 10, Tema.GRIS_CLARO)
	nota.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	col.add_child(nota)
	var ciudades: Array = d.get("ciudades", [])
	var botones: Array[Button] = []
	var mostrar := func(i: int) -> void:
		for h in lista.get_children():
			h.queue_free()
		for k in range(botones.size()):
			var activo := k == i
			Tema.colorear(botones[k], Tema.TINTA if activo else Color.WHITE, Color.WHITE if activo else Tema.TINTA, 12, Tema.TINTA, 2)
		var compartidas := _compartidas(ciudades[i]["lineas"])
		for l: Dictionary in ciudades[i]["lineas"]:
			lista.add_child(_tarjeta(l, compartidas))
	for i in range(ciudades.size()):
		var b := Tema.boton(Idioma.t(String(ciudades[i]["nombre"])), Color.WHITE, Tema.TINTA, 13, 44)
		b.name = "Ciudad_" + String(ciudades[i]["id"])
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.pressed.connect(mostrar.bind(i))
		botones.append(b)
		chips.add_child(b)
	if not ciudades.is_empty():
		mostrar.call(clampi(ciudad_inicial, 0, ciudades.size() - 1))
	return capa


static func _compartidas(lineas: Array) -> Dictionary:
	## Estaciones que aparecen en más de una línea de la ciudad (combinaciones).
	var cuenta: Dictionary = {}
	for l: Dictionary in lineas:
		for e: String in l["estaciones"]:
			cuenta[e] = int(cuenta.get(e, 0)) + 1
	var res: Dictionary = {}
	for e: String in cuenta.keys():
		if int(cuenta[e]) > 1:
			res[e] = true
	return res


static func _tarjeta(l: Dictionary, compartidas: Dictionary) -> Control:
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", Tema.caja(Color.WHITE, 14, Color("#D9D4C7"), 1))
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 6)
	var est: Array = l["estaciones"]
	var cab := HBoxContainer.new()
	var nombre := Tema.etiqueta(Idioma.t(String(l["nombre"])), 14, Tema.TINTA, true)
	nombre.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	nombre.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	cab.add_child(nombre)
	cab.add_child(Tema.etiqueta_corta(Idioma.t("%d estaciones") % est.size(), 11, Tema.GRIS_CLARO))
	v.add_child(cab)
	v.add_child(Tema.etiqueta_corta(Idioma.t("Opera: %s") % String(l.get("operador", "EFE")), 10, Tema.GRIS_CLARO))
	var esq := EsquemaTren.new()
	esq.color = Color(String(l["color"]))
	esq.estaciones = est
	esq.combinaciones = compartidas
	v.add_child(esq)
	p.add_child(v)
	return p


class EsquemaTren extends Control:
	## Línea vertical con una estación por fila: punto en el color de la línea, terminales más grandes y
	## combinaciones en blanco con borde. Altura fija por estación, así el desplazamiento es parejo.
	const FILA := 22.0
	var color := Color.BLACK
	var estaciones: Array = []
	var combinaciones: Dictionary = {}

	func _ready() -> void:
		custom_minimum_size = Vector2(0, FILA * float(estaciones.size()) + 6.0)
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _draw() -> void:
		if estaciones.is_empty():
			return
		var x := 18.0
		var y0 := FILA * 0.5 + 3.0
		draw_line(Vector2(x, y0), Vector2(x, y0 + FILA * float(estaciones.size() - 1)), color, 6.0, true)
		var fuente := Tema.fuente_texto(400)
		var fuerte := Tema.fuente_texto(700)
		for i in range(estaciones.size()):
			var y := y0 + FILA * float(i)
			var nombre := String(estaciones[i])
			var terminal := i == 0 or i == estaciones.size() - 1
			if combinaciones.has(nombre):
				draw_circle(Vector2(x, y), 7.0, Color.WHITE)
				draw_arc(Vector2(x, y), 7.0, 0.0, TAU, 20, Tema.TINTA, 2.0, true)
			else:
				draw_circle(Vector2(x, y), 6.5 if terminal else 4.5, color)
				draw_circle(Vector2(x, y), 2.0, Color.WHITE)
			draw_string(fuerte if terminal or combinaciones.has(nombre) else fuente, Vector2(x + 16.0, y + 5.0), Idioma.t(nombre), HORIZONTAL_ALIGNMENT_LEFT, size.x - x - 20.0, 12, Tema.TINTA)
