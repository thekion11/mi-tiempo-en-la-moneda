class_name Interruptor
extends RefCounted
## Interruptor (CheckButton) con los colores de la paleta: encendido, pista oro y perilla crema; apagado, pista panel con
## borde claro (el del tema por defecto era casi invisible sobre el océano); deshabilitado, más tenue. Se dibuja una vez.

const ANCHO := 40
const ALTO := 22

static var _cache: Dictionary = {}


static func aplicar(cb: CheckButton) -> void:
	for clave in ["checked", "unchecked", "checked_disabled", "unchecked_disabled", "checked_mirrored", "unchecked_mirrored", "checked_disabled_mirrored", "unchecked_disabled_mirrored"]:
		cb.add_theme_icon_override(clave, _icono(clave.begins_with("checked"), clave.contains("disabled")))
	cb.add_theme_color_override("font_color", Tema.TEXTO)
	cb.add_theme_color_override("font_hover_color", Tema.TEXTO)
	cb.add_theme_color_override("font_pressed_color", Tema.TEXTO)
	cb.add_theme_color_override("font_hover_pressed_color", Tema.TEXTO)
	cb.add_theme_color_override("font_focus_color", Tema.TEXTO)
	cb.add_theme_color_override("font_disabled_color", Color(Tema.TEXTO_SUAVE, 0.7))


static func _icono(encendido: bool, apagado_del_todo: bool) -> Texture2D:
	var clave := "%s|%s" % [encendido, apagado_del_todo]
	if _cache.has(clave):
		return _cache[clave]
	var esc := 2  # se pinta al doble y se muestra a tamaño lógico: nítido en el teléfono
	var w := ANCHO * esc
	var h := ALTO * esc
	var img := Image.create(w, h, false, Image.FORMAT_RGBA8)
	var pista := Tema.ORO if encendido else Tema.PANEL
	var borde := Tema.ORO if encendido else Tema.PANEL.lightened(0.45)
	var perilla := Tema.CREMA if encendido else Tema.PANEL.lightened(0.6)
	var alfa := 0.45 if apagado_del_todo else 1.0
	var r := float(h) * 0.5
	var cx := float(w) - r if encendido else r
	for y in range(h):
		for x in range(w):
			var px := float(x) + 0.5
			var py := float(y) + 0.5
			var qx := clampf(px, r, float(w) - r)
			var d := Vector2(px - qx, py - r).length()  # distancia al eje de la pista redondeada
			var c := Color(0, 0, 0, 0)
			var a_pista := clampf(r - d + 0.5, 0.0, 1.0)
			if a_pista > 0.0:
				var en_borde := clampf(d - (r - 2.0 * float(esc)) + 0.5, 0.0, 1.0)
				c = pista.lerp(borde, en_borde)
				c.a = a_pista
			var dk := Vector2(px - cx, py - r).length()
			var a_per := clampf((r - 3.0 * float(esc)) - dk + 0.5, 0.0, 1.0)
			if a_per > 0.0:
				var base := c if c.a > 0.0 else pista
				c = Color(base.lerp(perilla, a_per), maxf(c.a, a_per))
			c.a *= alfa
			img.set_pixel(x, y, c)
	img.resize(ANCHO, ALTO, Image.INTERPOLATE_LANCZOS)
	var t := ImageTexture.create_from_image(img)
	_cache[clave] = t
	return t
