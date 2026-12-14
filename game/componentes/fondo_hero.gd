class_name FondoHero
extends RefCounted
## Fondo de pantalla completa con ilustración (menú, fin de partida, cambio de mando, eventos con arte propio).
## Teléfono: la ilustración ocupa la parte de arriba (`fraccion` del alto) y se funde con el océano hacia abajo.
## Formato horizontal (§CF): la misma franja en 1280×720 recortaba la ilustración a una tira delgada; ahí cubre toda la
## pantalla, con un velo que la oscurece hacia abajo y hacia la izquierda (donde van los títulos) para que el texto se lea.


static func crear(categoria: String, fraccion: float = 0.62, oscurecer: float = 0.0, ruta_propia: String = "") -> Control:
	var raiz := Control.new()
	raiz.set_anchors_preset(Control.PRESET_FULL_RECT)
	raiz.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var ancho := Disposicion.activa() and fraccion < 0.95
	var ruta := ruta_propia if ruta_propia != "" else "res://game/arte/cartas/%s.jpg" % categoria
	if ResourceLoader.exists(ruta):
		var hero := TextureRect.new()
		hero.name = "Ilustracion"
		hero.texture = Tema.textura_arte(ruta)
		hero.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		hero.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		hero.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
		hero.set_anchors_preset(Control.PRESET_FULL_RECT)
		hero.anchor_bottom = 1.0 if ancho else fraccion
		hero.modulate = Color(1.0 - oscurecer, 1.0 - oscurecer, 1.0 - oscurecer)
		hero.mouse_filter = Control.MOUSE_FILTER_IGNORE
		raiz.add_child(hero)
	var g := Gradient.new()
	if ancho:  # la ilustración se ve arriba y se apaga hacia el pie, donde van los botones
		g.colors = PackedColorArray([Color(0.04, 0.13, 0.21, 0.22), Color(0.04, 0.13, 0.21, 0.55), Color(0.04, 0.13, 0.21, 0.88), Color("#07182A")])
		g.offsets = PackedFloat32Array([0.0, 0.45, 0.8, 1.0])
	else:
		g.colors = PackedColorArray([Color(0.04, 0.13, 0.21, 0.30), Color(0.04, 0.13, 0.21, 0.78), Color("#0B2236"), Color("#07182A")])
		g.offsets = PackedFloat32Array([0.0, fraccion * 0.62, fraccion, 1.0])
	raiz.add_child(_velo(g, Vector2(0.5, 0.0), Vector2(0.5, 1.0)))
	if ancho:  # velo lateral: la columna izquierda (títulos) queda más oscura que la derecha
		var gl := Gradient.new()
		gl.colors = PackedColorArray([Color(0.04, 0.13, 0.21, 0.6), Color(0.04, 0.13, 0.21, 0.0)])
		gl.offsets = PackedFloat32Array([0.0, 0.55])
		raiz.add_child(_velo(gl, Vector2(0.0, 0.5), Vector2(1.0, 0.5)))
	return raiz


static func _velo(g: Gradient, desde: Vector2, hasta: Vector2) -> TextureRect:
	var gt := GradientTexture2D.new()
	gt.gradient = g
	gt.fill_from = desde
	gt.fill_to = hasta
	gt.width = 8 if desde.x == hasta.x else 256
	gt.height = 844 if desde.x == hasta.x else 8
	var vel := TextureRect.new()
	vel.texture = gt
	vel.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	vel.set_anchors_preset(Control.PRESET_FULL_RECT)
	vel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return vel
