class_name MarcaReto
extends RefCounted
## Las dos comunas que une el reto semanal, a la luz sobre el mapa: el resto queda en penumbra, y cada una lleva su nombre hasta que la línea
## la toca, cuando se marca como cumplida. Solo presentación.

const SOMBRA := Color(0.03, 0.10, 0.17, 0.42)


static func pintar(m: EditorLinea) -> void:
	## La penumbra, bajo las líneas y con el mapa ya corrido y acercado.
	if m.metas.is_empty():
		return
	if not m.metas.has("luz"):
		m.metas["luz"] = _luz(m.lineas.mapa().geo, [int(m.metas["a"]["i"]), int(m.metas["b"]["i"])])
	m.draw_texture_rect(m.metas["luz"], UrbanoBase.area(m.size, m.MARGEN), false)


static func _luz(geo: Dictionary, comunas: Array) -> ImageTexture:
	var col := int(geo["columnas"])
	var img := Image.create(col, int(geo["filas"]), false, Image.FORMAT_RGBA8)
	for k in range((geo["comuna"] as Array).size()):
		img.set_pixel(k % col, k / col, Color(SOMBRA, 0.0) if comunas.has(int(geo["comuna"][k])) else SOMBRA)
	return ImageTexture.create_from_image(img)


static func nombres(m: EditorLinea) -> void:
	## El nombre de cada comuna sobre su centro, con un visto si la línea ya parte o llega ahí.
	if m.metas.is_empty():
		return
	var f := Tema.fuente_titulo()
	var puntas: Array = [] if m.est.is_empty() else [m.lineas.mapa().comuna_en(m.est[0]), m.lineas.mapa().comuna_en(m.est[m.est.size() - 1])]
	for k in ["a", "b"]:
		var c: Dictionary = m.metas[k]
		var lista := puntas.has(int(c["i"]))
		var w := f.get_string_size(String(c["n"]), HORIZONTAL_ALIGNMENT_LEFT, -1, 14).x + (44.0 if lista else 24.0)
		var r := Rect2(m._px(c["p"]) - Vector2(w * 0.5, 46.0), Vector2(w, 28.0))
		m.draw_style_box(CajasCompartidas.caja(Tema.OCEANO, 14, Tema.VERDE if lista else Tema.ORO, 2), r)
		m.draw_string(f, r.position + Vector2(12.0, 19.0), String(c["n"]), HORIZONTAL_ALIGNMENT_LEFT, -1, 14, Tema.TEXTO)
		if lista:
			var q := r.position + Vector2(w - 21.0, 14.0)
			m.draw_polyline(PackedVector2Array([q + Vector2(-5, 0), q + Vector2(-1, 4), q + Vector2(7, -5)]), Tema.VERDE, 3.0, true)
