class_name ManoAnimada
extends RefCounted
## Movimiento de las cartas de la mano (lo usa ManoUI): reparto desde el mazo con vuelta de carta, carta que se levanta al
## elegirla y «no» con la cabeza cuando la jugada se rechaza. Cada vez que la mano se pinta, las cartas son nodos nuevos: por
## eso cada una parte de donde estaba la anterior (`foto`) y un cambio rápido nunca da un salto. Solo presentación: el lugar
## final va en la carta desde el principio (meta «_destino») y con «Reducir movimiento» solo hay fundidos.

const VUELO := 0.38  # del mazo a su lugar
const PASO := 0.05  # entre una carta y la siguiente del reparto
const MAX_PASOS := 6  # desde la séptima entran juntas: el reparto completo dura menos de 0,8 s
const GIRO := 0.11  # media vuelta de carta
const CANTO := 0.06  # carta de canto: nunca escala 0 (la transformación no se podría invertir para los toques)


static func foto(mano: Control) -> Dictionary:
	## id de carta -> dónde está ahora mismo (aunque vaya en pleno vuelo) y si era la elegida.
	var r := {}
	for h in mano.get_children():
		if h is CartaUI and not h.is_queued_for_deletion():
			var c := h as CartaUI
			r[String(c.carta.get("id", ""))] = {"pos": c.position, "rot": c.rotation_degrees, "elegida": c.elegida, "alfa": c.modulate.a}
	return r


static func colocar(c: CartaUI, pos: Vector2, rot: float, esc: Vector2) -> void:
	c.position = pos
	c.rotation_degrees = rot
	c.scale = esc
	c.set_meta("_destino", [pos, rot, esc])
	c.set_meta("_cuadro", Engine.get_process_frames())


static func _tween(c: CartaUI) -> Tween:
	## Un solo tween de posición, giro y escala por carta: el nuevo reemplaza al anterior.
	if c.has_meta("_tw_mano"):
		(c.get_meta("_tw_mano") as Tween).kill()
	var tw := c.create_tween().set_parallel(true).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	c.set_meta("_tw_mano", tw)
	return tw


static func _asentar(c: CartaUI) -> void:
	## Antes de un gesto (lucir, negar) la carta queda en su lugar: si venía volando, de frente y a su altura. Posada no se le toca
	## la altura, porque la elegida se mece.
	var d: Array = c.get_meta("_destino")
	if c.has_meta("_tw_mano") and (c.get_meta("_tw_mano") as Tween).is_running():
		c.position.y = (d[0] as Vector2).y
	var dorso := c.get_node_or_null("Dorso")
	if dorso != null:  # su tween se corta: nadie más lo quitaría
		c.remove_child(dorso)
		dorso.queue_free()
	c.position.x = (d[0] as Vector2).x
	c.rotation_degrees = d[1]
	c.scale = d[2]


static func repartir(c: CartaUI, orden: int, mazo: Vector2, dorada: bool) -> void:
	## Carta nueva: sale del mazo (fuera de la pantalla, a la derecha: no tapa ningún botón) boca abajo, vuela a su sitio del abanico y se da vuelta en el camino. `dorada` = llegó por reposición.
	if not Movimiento.activo():
		return
	var demora := PASO * float(mini(orden, MAX_PASOS))
	if not Movimiento.intenso():  # «Reducir movimiento»: aparece en su sitio
		c.modulate.a = 0.0
		c.create_tween().tween_property(c, "modulate:a", 1.0, 0.2).set_delay(demora)
		return
	var d: Array = c.get_meta("_destino")
	var esc: Vector2 = d[2]
	var dorso := _dorso(c, dorada)
	c.position = mazo
	c.rotation_degrees = 24.0
	c.scale = esc * 0.7
	var tw := _tween(c)
	tw.tween_property(c, "position", d[0], VUELO).set_delay(demora).set_trans(Tween.TRANS_CUBIC)  # sin rebote: la primera se saldría por el borde
	tw.tween_property(c, "rotation_degrees", d[1], VUELO).set_delay(demora)
	tw.tween_property(c, "scale:y", esc.y, VUELO).set_delay(demora)
	tw.tween_property(c, "scale:x", esc.x * CANTO, GIRO).set_delay(demora + 0.05).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
	tw.tween_callback(dorso.queue_free).set_delay(demora + 0.05 + GIRO)
	tw.tween_property(c, "scale:x", esc.x, GIRO * 1.6).set_delay(demora + 0.05 + GIRO)
	if dorada:
		c.modulate = Tema.ORO
		c.create_tween().tween_property(c, "modulate", Color.WHITE, 0.7)


static func acomodar(c: CartaUI, antes: Dictionary) -> void:
	## Carta que ya estaba: va de donde estaba a su nuevo lugar. Si es la recién elegida, salta un poco más arriba y se posa.
	if not Movimiento.intenso():  # apagado o «Reducir movimiento»: ya quedó en su sitio
		return
	var d: Array = c.get_meta("_destino")
	var pos: Vector2 = d[0]
	var esc: Vector2 = d[2]
	c.position = antes["pos"]
	c.rotation_degrees = float(antes["rot"])
	var tw := _tween(c)
	if c.elegida and not bool(antes["elegida"]):
		c.scale = esc / 1.15
		tw.tween_property(c, "position", pos - Vector2(0, 16), 0.13).set_trans(Tween.TRANS_QUAD)
		tw.tween_property(c, "position", pos, 0.2).set_delay(0.13).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
		tw.tween_property(c, "scale", esc, 0.24)
		tw.tween_property(c, "rotation_degrees", d[1], 0.2)
		return
	if bool(antes["elegida"]) and not c.elegida:  # la que deja de estar elegida se achica al bajar
		c.scale = esc * 1.15
		tw.tween_property(c, "scale", esc, 0.2).set_trans(Tween.TRANS_QUAD)
	tw.tween_property(c, "position", pos, 0.25).set_trans(Tween.TRANS_CUBIC)
	tw.tween_property(c, "rotation_degrees", d[1], 0.25).set_trans(Tween.TRANS_CUBIC)


static func capa_encima(mano: Control) -> Control:
	## La capa de hojas de la pantalla del día (telón, noticiero, eventos), o null si la mano no está en el día.
	var n: Node = mano if mano.is_inside_tree() else null
	while n != null and not n is PantallaDia:
		n = n.get_parent()
	return (n as PantallaDia)._capa if n != null else null


static func tapada(mano: Control, capa: Control) -> bool:
	## Hay una hoja que recibe los toques sobre el centro de la mano.
	var centro := mano.get_global_rect().get_center()
	for h in capa.get_children():
		var c := h as Control
		if c != null and c.visible and not c.is_queued_for_deletion() and c.mouse_filter == Control.MOUSE_FILTER_STOP and c.get_global_rect().has_point(centro):
			return true
	return false


static func lucir(c: CartaUI, orden: int) -> void:
	## Carta nueva que llegó con la mano tapada: brilla y crece un instante desde su base (sin mover su posición: la elegida se mece).
	if not Movimiento.activo() or not c.has_meta("_destino"):
		return
	var demora := PASO * float(mini(orden, MAX_PASOS))
	var brillo := c.create_tween()
	brillo.tween_property(c, "modulate", Color(Color.WHITE.lerp(Tema.ORO, 0.35) * 1.45, 1.0), 0.1).set_delay(demora)
	brillo.tween_property(c, "modulate", Color.WHITE, 0.4)
	if not Movimiento.intenso():
		return
	var d: Array = c.get_meta("_destino")
	var esc: Vector2 = d[2]
	_asentar(c)
	var tw := _tween(c)
	tw.set_parallel(false)
	tw.tween_property(c, "scale", esc * 1.12, 0.13).set_delay(demora).set_trans(Tween.TRANS_QUAD)
	tw.tween_property(c, "scale", esc, 0.28)


static func negar(c: CartaUI) -> void:
	## La jugada se rechazó (no alcanzan los movimientos, falta caja…): la carta dice que no y se tiñe de rojo un instante. El motivo va en el aviso.
	## Una carta pintada en este mismo cuadro no se niega: la mano se repintó porque la jugada pasó, y esta es la siguiente.
	if not Movimiento.activo() or c == null or not c.has_meta("_destino") or int(c.get_meta("_cuadro", -1)) == Engine.get_process_frames():
		return
	if c.has_meta("_tw_no"):
		(c.get_meta("_tw_no") as Tween).kill()
	c.modulate = Color.WHITE.lerp(Tema.ROJO, 0.55)
	var tinte := c.create_tween()
	c.set_meta("_tw_no", tinte)
	tinte.tween_property(c, "modulate", Color.WHITE, 0.4)
	if not Movimiento.intenso():
		return
	var d: Array = c.get_meta("_destino")
	var x: float = (d[0] as Vector2).x
	_asentar(c)
	var tw := _tween(c)
	tw.set_parallel(false).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	for paso: float in [-9.0, 8.0, -5.0, 3.0, 0.0]:
		tw.tween_property(c, "position:x", x + paso, 0.06)


static func _dorso(c: CartaUI, dorada: bool) -> Panel:
	## Reverso de la carta: tapa el frente hasta la media vuelta y se libera.
	var p := Panel.new()
	p.name = "Dorso"
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	p.set_anchors_preset(Control.PRESET_FULL_RECT)
	p.add_theme_stylebox_override("panel", CajasCompartidas.caja(Tema.PANEL, 13, Tema.ORO, 4 if dorada else 3))
	var lado := 40.0
	var estrella := Icono.crear("star", Tema.ORO, lado, true)
	estrella.position = (c.size - Vector2(lado, lado)) * 0.5
	p.add_child(estrella)
	c.add_child(p)
	return p
