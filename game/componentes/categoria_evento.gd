class_name CategoriaEvento
extends RefCounted
## R2-interfaz (23-dic-2026, evaluación de la interfaz: «Eventos» 62): cada evento lleva un ícono y un color según su categoría (la familia
## del evento en data/eventos.json, o su forma: votación, informe, decreto), en una insignia arriba de la hoja. En el escritorio horizontal
## la hoja tiene su propia composición: la ilustración (o el ícono grande de la categoría) a la izquierda y el texto a la derecha.
## Colores: mezclas de la paleta congelada, como los de las cartas (CartaUI.COLORES_CATEGORIA). Solo presentación.

const CATEGORIAS := {  # familia -> [ícono (Icono), color, rótulo]
	"politica": ["building", "#6E678A", "POLÍTICA"],
	"social": ["people", "#945360", "SOCIAL"],
	"ministerio": ["person", "#556B7F", "MINISTERIO"],
	"cadena": ["bolt", "#A67C3D", "CADENA"],
	"institucion": ["building", "#3C4E5E", "INSTITUCIONES"],
	"externo": ["globe", "#2476B6", "EXTERIOR"],
	"economia": ["bars", "#4F8F6B", "ECONOMÍA"],
	"naturaleza": ["map", "#B5544F", "EMERGENCIA"],
	"vecino": ["globe", "#3F8E91", "VECINOS"],
	"medios": ["play", "#4C7FA0", "MEDIOS"],
	"comision": ["people", "#5873A4", "COMISIÓN"],
	"oposicion": ["down", "#793131", "OPOSICIÓN"],
	"memoria": ["star", "#5D6E80", "MEMORIA"],
	"rasgo": ["person", "#9A7A4C", "TU RASGO"],  # §RR: eventos de gobierno que solo salen con un rasgo de tu personaje
	"partido": ["star", "#9A7A4C", "PARTIDO"],
	"votacion": ["building", "#C23B2E", "VOTACIÓN"],
	"informe": ["bars", "#4F8F6B", "INFORME"],
	"evento": ["bolt", "#16405F", "EVENTO"],
}
const ANCHO_LATERAL := 0.42  # horizontal: fracción del ancho para la ilustración


static func de(ev: Dictionary) -> String:
	## Clave de la categoría del evento.
	if ev.get("votacion", null) != null:
		return "votacion"
	if ev.has("informe"):
		return "informe"
	var fam := String(ev.get("familia", ""))
	if CATEGORIAS.has(fam):
		return fam
	var id := String(ev.get("id", ""))
	for k: String in CATEGORIAS:
		if id.contains(k):
			return k
	return "evento"


static func color(ev: Dictionary) -> Color:
	return Color(String(CATEGORIAS[de(ev)][1]))


static func insignia(ev: Dictionary, detalle: String) -> Control:
	## Píldora centrada: ícono y «POLÍTICA · 10:30» sobre el color de la categoría.
	var c: Array = CATEGORIAS[de(ev)]
	var centro := CenterContainer.new()
	centro.name = "InsigniaCategoria"
	var p := PanelContainer.new()
	var caja := Tema.caja(Color(String(c[1])), 12, Color(String(c[1])).lightened(0.25), 1)
	caja.content_margin_left = 10
	caja.content_margin_right = 12
	caja.content_margin_top = 3
	caja.content_margin_bottom = 3
	p.add_theme_stylebox_override("panel", caja)
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 6)
	var ic := Icono.crear(String(c[0]), Tema.CREMA, 16.0)
	ic.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	h.add_child(ic)
	var txt := Idioma.t(String(c[2])) + ((" · " + detalle) if detalle != "" else "")
	h.add_child(Tema.etiqueta_corta(txt, roundi(11.0 * Ajustes.escala_boton()), Tema.CREMA, true))
	p.add_child(h)
	p.accessibility_name = txt
	centro.add_child(p)
	return centro


static func lateral(ev: Dictionary, arte: String) -> Control:
	## Horizontal: columna izquierda con la ilustración del evento o, si no tiene, el ícono grande de su categoría sobre su color.
	var lado := Control.new()
	lado.name = "LateralEvento"
	lado.set_anchors_preset(Control.PRESET_LEFT_WIDE)
	lado.anchor_right = ANCHO_LATERAL
	lado.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var tex := Tema.textura_arte(arte) if arte != "" else null
	if tex != null:
		var img := TextureRect.new()
		img.texture = tex
		img.set_anchors_preset(Control.PRESET_FULL_RECT)
		img.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		img.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
		img.mouse_filter = Control.MOUSE_FILTER_IGNORE
		lado.add_child(img)
	else:
		var fondo := ColorRect.new()
		fondo.color = color(ev).darkened(0.6)  # sobrio: el color se reconoce sin dominar la hoja
		fondo.set_anchors_preset(Control.PRESET_FULL_RECT)
		fondo.mouse_filter = Control.MOUSE_FILTER_IGNORE
		lado.add_child(fondo)
		var centro := CenterContainer.new()
		centro.set_anchors_preset(Control.PRESET_FULL_RECT)
		centro.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var tinte := Color(Tema.CREMA, 0.85)
		var ic := Icono.crear(String(CATEGORIAS[de(ev)][0]), tinte, 24.0)  # tamaño de la guía (Icono.TAMANOS), ampliado como ilustración
		ic.pivot_offset = Vector2(12.0, 12.0)
		ic.scale = Vector2.ONE * 6.0
		centro.add_child(ic)
		lado.add_child(centro)
	var funde := TextureRect.new()  # borde derecho que se funde con el fondo de la hoja
	var g := Gradient.new()
	g.set_color(0, Color(Tema.OCEANO, 0.0))
	g.set_color(1, Tema.OCEANO)
	var gt := GradientTexture2D.new()
	gt.gradient = g
	gt.fill_from = Vector2(0.6, 0.5)
	gt.fill_to = Vector2(1.0, 0.5)
	funde.texture = gt
	funde.set_anchors_preset(Control.PRESET_FULL_RECT)
	funde.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	funde.mouse_filter = Control.MOUSE_FILTER_IGNORE
	lado.add_child(funde)
	return lado
