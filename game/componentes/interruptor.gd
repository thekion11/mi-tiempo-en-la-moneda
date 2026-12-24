class_name Interruptor
extends RefCounted
## Interruptor (CheckButton) con los colores de la paleta: encendido, pista oro y perilla crema; apagado, pista panel con
## borde claro (el del tema por defecto era casi invisible sobre el océano); deshabilitado, más tenue. Se dibuja una vez.
## Al cambiarlo la perilla se desliza (CUADROS dibujos intermedios en caché); sin animaciones o con «Reducir movimiento» cambia al instante.

const ANCHO := 40
const ALTO := 22
const CUADROS := 6  # tramos del deslizamiento

static var _cache: Dictionary = {}


static func aplicar(cb: CheckButton) -> void:
	cb.set_meta("sin_presion", true)  # fila de borde a borde: no crece ni se hunde (la lista la cortaría); responde la perilla
	for clave in ["checked", "unchecked", "checked_disabled", "unchecked_disabled", "checked_mirrored", "unchecked_mirrored", "checked_disabled_mirrored", "unchecked_disabled_mirrored"]:
		cb.add_theme_icon_override(clave, _icono(1.0 if clave.begins_with("checked") else 0.0, clave.contains("disabled")))
	if not cb.has_meta("_desliza"):
		cb.set_meta("_desliza", true)
		cb.toggled.connect(func(on: bool) -> void: _deslizar(cb, on))
	cb.add_theme_color_override("font_color", Tema.TEXTO)
	cb.add_theme_color_override("font_hover_color", Tema.TEXTO)
	cb.add_theme_color_override("font_pressed_color", Tema.TEXTO)
	cb.add_theme_color_override("font_hover_pressed_color", Tema.TEXTO)
	cb.add_theme_color_override("font_focus_color", Tema.TEXTO)
	cb.add_theme_color_override("font_disabled_color", Color(Tema.TEXTO_SUAVE, 0.7))


static func _deslizar(cb: CheckButton, on: bool) -> void:
	## Pinta los tramos en el ícono del estado nuevo; el del otro estado queda siempre en su dibujo final.
	if cb.has_meta("_tw_perilla") and is_instance_valid(cb.get_meta("_tw_perilla")):
		(cb.get_meta("_tw_perilla") as Tween).kill()
	var poner := func(paso: int) -> void: cb.add_theme_icon_override("checked" if on else "unchecked", _icono(float(paso) / float(CUADROS), false))
	cb.add_theme_icon_override("unchecked" if on else "checked", _icono(0.0 if on else 1.0, false))
	if not cb.is_inside_tree() or not Movimiento.intenso():
		poner.call(CUADROS if on else 0)
		return
	var tw := cb.create_tween()
	cb.set_meta("_tw_perilla", tw)
	poner.call(1 if on else CUADROS - 1)  # desde el primer cuadro: sin asomarse el dibujo final
	for i in range(2, CUADROS + 1):
		tw.tween_interval(0.024)
		tw.tween_callback(poner.bind(i if on else CUADROS - i))


static func _icono(avance: float, apagado_del_todo: bool) -> Texture2D:
	## `avance` 0 = apagado, 1 = encendido; en medio, la perilla a mitad de camino y los colores mezclados.
	var clave := "%.2f|%s" % [avance, apagado_del_todo]
	if _cache.has(clave):
		return _cache[clave]
	var esc := 2  # se pinta al doble y se muestra a tamaño lógico: nítido en el teléfono
	var w := ANCHO * esc
	var h := ALTO * esc
	var img := Image.create(w, h, false, Image.FORMAT_RGBA8)
	var pista := Tema.PANEL.lerp(Tema.ORO, avance)
	var borde := Tema.PANEL.lightened(0.45).lerp(Tema.ORO, avance)
	var perilla := Tema.PANEL.lightened(0.6).lerp(Tema.CREMA, avance)
	var alfa := 0.45 if apagado_del_todo else 1.0
	var r := float(h) * 0.5
	var cx := lerpf(r, float(w) - r, avance)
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
