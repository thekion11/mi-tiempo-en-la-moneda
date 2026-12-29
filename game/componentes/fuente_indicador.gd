class_name FuenteIndicador
extends RefCounted
## «Fuente en cada indicador» (dueño, 23-dic-2026: «Las cinco, en orden»; docs/DECISIONES.md §C5-5): qué mide de verdad cada indicador, su
## última cifra real, y de dónde y de cuándo es. Los textos están en data/indicadores_reales.json y las fuentes en data/fuentes.json: otro
## país u otra fecha es cambiar esos datos. Se ve en «¿Por qué pasó esto?», al tocar una fila del informe económico y en el glosario de los
## términos subrayados. Solo presentación: el motor no lee estas cifras y la partida no cambia.

const ARCHIVO := "res://data/indicadores_reales.json"

static var _datos: Dictionary = {}


static func datos() -> Dictionary:
	if _datos.is_empty():
		var d: Variant = Datos.leer_json(ARCHIVO)
		_datos = d if d is Dictionary else {"indicadores": {}, "glosario": {}, "otros": []}
	return _datos


static func de(id: String) -> Dictionary:
	## {mide, dato, fuente} del indicador, o {} si no tiene.
	return (datos()["indicadores"] as Dictionary).get(id, {})


static func fuente(ref: String) -> Dictionary:
	## La entrada de data/fuentes.json de una referencia «fuentes.json#id», o {}.
	var id := ref.get_slice("#", 1)
	for f in Glosario.fuentes():
		if f is Dictionary and String(f.get("id", "")) == id:
			return f
	return {}


static func linea(ref: String) -> String:
	## «Fuente: Banco Central de Chile · dato al 15-12-2026».
	var f := fuente(ref)
	if f.is_empty():
		return ""
	var p := String(f["fecha_corte"]).split("-")
	var inst := String(f["institucion"])
	if Idioma.ingles():  # «Medio, con datos de la Institución»: el nexo se traduce y los nombres propios quedan como están
		for par: Array in [[", con datos de la ", ", with data from the "], [", con datos del ", ", with data from the "], [", con datos de ", ", with data from "]]:  # i18n: no (el nexo se cambia aquí mismo)
			inst = inst.replace(String(par[0]), String(par[1]))
	return Idioma.t("Fuente: %s · dato al %s") % [inst, "%s-%s-%s" % [p[2], p[1], p[0]]]


static func de_termino(termino: String) -> String:
	## Línea de fuente de un término del glosario contextual; "" si es de uso general.
	var ref := String((datos()["glosario"] as Dictionary).get(termino, ""))
	return linea(ref) if ref != "" else ""


static func bloque(id: String, con_boton: bool = true) -> Control:
	## Recuadro «En el Chile de hoy»: qué mide, la cifra real y su fuente; null si el indicador no tiene.
	var x := de(id)
	if x.is_empty():
		return null
	var c := FilasUI.col(4)
	c.add_child(Tema.etiqueta(Idioma.t(String(x["nombre"])) if x.has("nombre") else Idioma.t(String(datos().get("rotulo", ""))), 10, Tema.ORO, true))
	c.add_child(Tema.etiqueta(Idioma.t(String(x["mide"])), 12, Tema.TEXTO_SUAVE))
	c.add_child(Tema.etiqueta(Idioma.t(String(x["dato"])), 13, Tema.TEXTO, false, 600))
	c.add_child(Tema.etiqueta(linea(String(x["fuente"])), 11, Tema.TEXTO_SUAVE))
	if con_boton:
		var b := Tema.boton("Abrir la fuente", Tema.PANEL, Tema.TEXTO, 12, 44)
		b.name = "AbrirFuente"
		var url := String(fuente(String(x["fuente"])).get("url", ""))
		b.pressed.connect(func() -> void: OS.shell_open(url))
		c.add_child(b)
	var t := FilasUI.tarjeta(c, FilasUI.HONDO)
	t.name = "EnLaRealidad"
	return t


static func otras() -> Control:
	## Cifras reales que no son una fila del informe (ahorro del Fisco, viviendas, obras): cierran el informe económico.
	var c := FilasUI.col(8)
	for id in datos()["otros"]:
		var b := bloque(String(id), false)
		if b != null:
			c.add_child(b)
	return c


static func sobre(fila: Control, id: String, nombre: String, valor: String) -> Control:
	## La misma fila, tocable (y alcanzable con teclado): abre la ficha del indicador. Sin dato real, la fila queda como está.
	if de(id).is_empty():
		return fila
	var caja := MarginContainer.new()
	caja.name = "Fila_%s" % id
	caja.add_child(fila)
	var b := Button.new()
	b.name = "VerFuente"
	b.flat = true
	b.mouse_filter = Control.MOUSE_FILTER_PASS  # la lista sigue deslizándose bajo el dedo
	b.accessibility_name = "%s: %s" % [nombre, valor]
	b.pressed.connect(func() -> void: abrir(b, id, nombre, valor))
	caja.add_child(b)
	return caja


static func abrir(desde: Control, id: String, nombre: String, valor: String) -> CanvasLayer:
	## Ficha del indicador sobre la hoja: lo que marca tu partida y, debajo, lo real con su fuente.
	var raiz := desde.get_tree().root
	var previa := raiz.get_node_or_null("FichaIndicador")
	if previa != null:
		previa.free()
	var capa := CanvasLayer.new()
	capa.name = "FichaIndicador"
	capa.layer = 80
	var hoja := Control.new()
	hoja.name = "Hoja"
	hoja.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	hoja.set_meta("atras", capa.queue_free)  # botón Atrás de Android
	capa.add_child(hoja)
	var velo := ColorRect.new()
	velo.color = Color(0.02, 0.07, 0.12, 0.78)
	velo.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	velo.gui_input.connect(func(ev: InputEvent) -> void:
		if ev is InputEventMouseButton and not ev.pressed:
			capa.queue_free())
	hoja.add_child(velo)
	var c := FilasUI.col(8)
	c.add_child(Tema.etiqueta(nombre, 18, Tema.TEXTO, true))
	c.add_child(Tema.etiqueta(Idioma.t("En tu partida: %s") % valor, 14, Tema.TEXTO))
	c.add_child(bloque(id))
	var cerrar := Tema.boton("Cerrar", Tema.OCEANO, Tema.TEXTO, 13, 48)
	cerrar.name = "Cerrar"
	cerrar.pressed.connect(capa.queue_free)
	c.add_child(cerrar)
	var t := FilasUI.tarjeta(c)
	t.set_anchors_preset(Control.PRESET_CENTER)
	t.grow_horizontal = Control.GROW_DIRECTION_BOTH
	t.grow_vertical = Control.GROW_DIRECTION_BOTH
	t.custom_minimum_size.x = minf(desde.get_viewport_rect().size.x - 32.0, 520.0)
	hoja.add_child(t)
	raiz.add_child(capa)
	var ref: WeakRef = weakref(capa)
	desde.tree_exiting.connect(func() -> void:  # la ficha se va con su informe
		if ref.get_ref() != null:
			(ref.get_ref() as Node).queue_free(), CONNECT_ONE_SHOT)
	return capa
