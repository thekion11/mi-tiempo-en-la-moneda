class_name BarrasConsecuencia
extends Control
## Barras de consecuencia (mejora 2 del estudio de mercado, dueño 8-dic-2026: «si lanza las mejoras de estudio de mercado»):
## al jugar una carta aparecen arriba, en grande y por un momento, los indicadores que cambiaron, cuánto y hacia dónde
## (estilo Reigns). No bloquea toques (se puede seguir jugando) y se va sola. Solo presentación: no toca sim/.

const IND := [["aprobacion", "Aprobación"], ["capital", "Capital"], ["cohesion", "Cohesión"], ["fiscal", "Fiscal"], ["rival", "Rival"]]
const MINIMO := 0.5  # mismo umbral que Barras.resumen_cambios: menos de medio punto no se muestra
const DURACION := 1.8  # segundos en pantalla antes de irse (breve: no estorba la siguiente jugada)
const ALTO_FILA := 34.0

var filas_datos: Array[Dictionary] = []


static func filas(antes: Dictionary, despues: Dictionary) -> Array[Dictionary]:
	## [{ind, nombre, antes, despues, delta}] de los indicadores que se movieron al menos MINIMO, en el orden de la cabecera.
	var res: Array[Dictionary] = []
	for par in IND:
		if not despues.has(par[0]):
			continue
		var a := float(antes.get(par[0], 0.0))
		var d := float(despues[par[0]])
		if absf(d - a) >= MINIMO:
			res.append({"ind": par[0], "nombre": par[1], "antes": a, "despues": d, "delta": d - a})
	return res


static func mostrar(capa: Control, antes: Dictionary, despues: Dictionary) -> String:
	## Muestra las barras (si algo cambió) y devuelve el resumen corto de siempre para el aviso y el número flotante.
	var f := filas(antes, despues)
	if capa != null and not f.is_empty():
		var viejo := capa.get_node_or_null("BarrasConsecuencia")
		if viejo != null:
			viejo.free()  # una jugada rápida reemplaza las barras de la anterior
		var b := BarrasConsecuencia.new()
		b.name = "BarrasConsecuencia"
		b.filas_datos = f
		capa.add_child(b)
	return Barras.resumen_cambios(antes, despues)


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	anchor_right = 1.0
	offset_left = 16.0
	offset_right = -16.0
	offset_top = Tema.margen_superior() + 250.0  # sobre la parte baja del mapa: no tapa la cabecera ni el aviso de arriba
	var col := FilasUI.col(6)
	col.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for f in filas_datos:
		col.add_child(_fila(f))
	var tarjeta := FilasUI.tarjeta(col, Color(Tema.OCEANO, 0.94), Color(Tema.ORO, 0.5))
	tarjeta.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tarjeta.anchor_right = 1.0
	add_child(tarjeta)
	if Movimiento.activo():
		modulate.a = 0.0
		var tw := create_tween()
		tw.tween_property(self, "modulate:a", 1.0, Movimiento.RAPIDO)
		tw.tween_interval(DURACION)
		tw.tween_property(self, "modulate:a", 0.0, Movimiento.BASE)
		tw.tween_callback(queue_free)
	elif is_inside_tree():
		get_tree().create_timer(DURACION).timeout.connect(queue_free)


func _fila(f: Dictionary) -> Control:
	var d := float(f["delta"])
	var color := Tema.bien() if d >= 0.0 else Tema.mal()
	if f["ind"] == "rival":
		color = Tema.mal() if d >= 0.0 else Tema.bien()  # en oposición, que el rival suba es malo para ti
	var h := HBoxContainer.new()
	h.name = "Fila_" + String(f["ind"])
	h.mouse_filter = Control.MOUSE_FILTER_IGNORE
	h.add_theme_constant_override("separation", 10)
	var nom := Tema.etiqueta(Idioma.t(String(f["nombre"])), 13, Tema.TEXTO, true)
	Ajustes.fijar_ancho(nom, 92.0)  # R2-interfaz: crece con la letra grande
	h.add_child(nom)
	var barra := Control.new()
	barra.custom_minimum_size = Vector2(0.0, ALTO_FILA * 0.5)
	barra.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	barra.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	barra.mouse_filter = Control.MOUSE_FILTER_IGNORE
	barra.set_meta("avance", 0.0 if Movimiento.activo() else 1.0)
	barra.draw.connect(func() -> void:
		var w := barra.size.x
		var hh := barra.size.y
		var a := clampf(float(f["antes"]) / 100.0, 0.0, 1.0)
		var z := clampf(float(f["despues"]) / 100.0, 0.0, 1.0)
		var t := float(barra.get_meta("avance", 1.0))
		var ahora := lerpf(a, z, t)
		barra.draw_rect(Rect2(0, 0, w, hh), Tema.PANEL)
		barra.draw_rect(Rect2(0, 0, w * minf(a, ahora), hh), Tema.CREMA)
		barra.draw_rect(Rect2(w * minf(a, ahora), 0, w * absf(ahora - a), hh), color))  # el tramo que cambió, en verde o coral
	h.add_child(barra)
	if Movimiento.activo():
		var tw := barra.create_tween()
		tw.tween_method(func(x: float) -> void:
			barra.set_meta("avance", x)
			barra.queue_redraw(), 0.0, 1.0, Movimiento.ENFASIS).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	var num := Tema.etiqueta(("+" if d >= 0.0 else "−") + Tema.dec(absf(d)), 20, color, true)
	num.name = "Delta"
	num.custom_minimum_size.x = 60.0
	num.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	Movimiento.contar(num, absf(d), func(x: float) -> String: return ("+" if d >= 0.0 else "−") + Tema.dec(x), 0.0, 0.45)  # crece junto con el tramo
	h.add_child(num)
	return h
