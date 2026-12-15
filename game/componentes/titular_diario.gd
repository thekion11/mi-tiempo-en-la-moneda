class_name TitularDiario
extends Control
## Titular tipo diario (ítem 63 de MEJORAS_PRUEBA_03DIC, autorizado por el dueño el 9-dic-2026): al promulgarse una ley
## grande (quórum calificado, orgánica constitucional, interpretativa o reforma constitucional) entra una portada del
## periódico ficticio «El Vocero Nacional» con el nombre de la ley a ocho columnas. No hay fuente de periódico con
## licencia OFL en el repositorio: la cabecera y el titular aplican un estilo a Space Grotesk 700 (condensada y con
## interletra), y la bajada a Inter inclinada, todo con FontVariation. Colores de la paleta congelada (crema, tinta,
## rojo). Solo presentación: se va sola y no bloquea los toques. Sin animaciones no aparece; con «Reducir movimiento»
## entra con un fundido, sin giro ni escala.

const DIARIO := "EL VOCERO NACIONAL"
const TIPOS_GRANDES := ["Quórum Calificado", "Orgánica Constitucional", "interpretativa", "Reforma Constitucional"]
const ESPERA := 2.4

var titulo_ley: String = ""
var tipo_ley: String = ""
static var _cabecera: FontVariation
static var _titular: FontVariation
static var _bajada: FontVariation


static func es_grande(ev: Dictionary) -> bool:
	var t := String(ev.get("tipo_ley", ""))
	for g in TIPOS_GRANDES:
		if t.contains(g):
			return true
	return false


static func fuente_cabecera() -> Font:
	## Cabecera: Space Grotesk 700 ancha y con interletra (mancheta de diario).
	if _cabecera == null:
		_cabecera = FontVariation.new()
		_cabecera.base_font = Tema.fuente_titulo()
		_cabecera.spacing_glyph = 3
	return _cabecera


static func fuente_titular() -> Font:
	## Titular: Space Grotesk 700 condensada al 82 % y con el trazo engrosado (tipo de portada a ocho columnas).
	if _titular == null:
		_titular = FontVariation.new()
		_titular.base_font = Tema.fuente_titulo()
		_titular.variation_transform = Transform2D(Vector2(0.82, 0.0), Vector2(0.0, 1.0), Vector2.ZERO)
		_titular.variation_embolden = 0.4
		_titular.spacing_glyph = -1
	return _titular


static func fuente_bajada() -> Font:
	## Bajada: Inter 400 inclinada (cursiva simulada; Inter no trae eje itálico en el repositorio).
	if _bajada == null:
		_bajada = FontVariation.new()
		_bajada.base_font = Tema.fuente_texto(400)
		_bajada.variation_transform = Transform2D(Vector2(1.0, 0.0), Vector2(0.2, 1.0), Vector2.ZERO)
	return _bajada


static func titular_de(titulo: String) -> String:
	return Idioma.t("¡SE PROMULGA %s!") % titulo.to_upper()


static func mostrar(capa: Node, ev: Dictionary) -> TitularDiario:
	if capa == null or not Movimiento.activo() or not es_grande(ev):
		return null
	var t := TitularDiario.new()
	t.titulo_ley = String(ev.get("titulo", ""))
	t.tipo_ley = String(ev.get("tipo_ley", ""))
	capa.add_child(t)
	return t


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	var vista := get_viewport().get_visible_rect().size if get_parent() is Window else (get_parent() as Control).size
	var ancho := minf(340.0, vista.x - 32.0)
	var hoja := PanelContainer.new()
	var sb := Tema.caja(Tema.CREMA, 4, Tema.TINTA, 2)
	sb.shadow_color = Color(0, 0, 0, 0.45)
	sb.shadow_size = 14
	for lado in ["left", "right"]:
		sb.set("content_margin_" + lado, 14)
	sb.content_margin_top = 10
	sb.content_margin_bottom = 12
	hoja.add_theme_stylebox_override("panel", sb)
	hoja.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 4)
	var cab := _etiqueta(DIARIO, fuente_cabecera(), 18, Tema.TINTA)
	cab.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(cab)
	v.add_child(_regla(2.0))
	var fecha := _etiqueta(tr("EDICIÓN EXTRAORDINARIA"), fuente_cabecera(), 10, Tema.ROJO)
	fecha.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(fecha)
	v.add_child(_regla(1.0))
	var tit := _etiqueta(titular_de(titulo_ley), fuente_titular(), 26, Tema.TINTA)
	tit.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	v.add_child(tit)
	var baj := _etiqueta(tr("El Congreso despacha la %s y el Ejecutivo la promulga.") % tipo_ley.get_slice(" (", 0).to_lower(), fuente_bajada(), 12, Tema.GRIS_CLARO)
	baj.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	v.add_child(baj)
	var nota := _etiqueta(tr("Diario ficticio"), fuente_bajada(), 10, Tema.GRIS_CLARO)  # #196: rótulo legal al pie, no en la cabecera
	nota.set_meta("nota_legal", true)
	v.add_child(nota)
	hoja.add_child(v)
	for l in [tit, baj]:  # el ancho fijo deja que el texto se corte en líneas antes de medir el alto
		(l as Label).custom_minimum_size.x = ancho - 28.0
	add_child(hoja)
	hoja.size = Vector2(ancho, 0.0)
	size = Vector2(ancho, hoja.get_combined_minimum_size().y)
	hoja.size = size
	position = Vector2((vista.x - size.x) * 0.5, vista.y * 0.28)
	pivot_offset = size * 0.5
	var tw := create_tween()
	if Movimiento.intenso():  # la portada entra girando, como en el cine
		scale = Vector2.ONE * 0.15
		rotation_degrees = 160.0
		tw.tween_property(self, "scale", Vector2.ONE, 0.45).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		tw.parallel().tween_property(self, "rotation_degrees", 3.0, 0.45).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	else:
		modulate.a = 0.0
		tw.tween_property(self, "modulate:a", 1.0, 0.25)
	tw.tween_interval(ESPERA)
	tw.tween_property(self, "modulate:a", 0.0, 0.3)
	tw.tween_callback(queue_free)


static func _etiqueta(texto: String, fuente: Font, tam: int, color: Color) -> Label:
	var l := Label.new()
	l.text = texto
	l.add_theme_font_override("font", fuente)
	l.add_theme_font_size_override("font_size", tam)
	l.add_theme_color_override("font_color", color)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l


static func _regla(grosor: float) -> ColorRect:
	var r := ColorRect.new()
	r.color = Tema.TINTA
	r.custom_minimum_size = Vector2(0, grosor)
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return r
