class_name CartaLinea
extends CartaUI
## Carta para construir líneas propias (dueño, 28-dic-2026: «que sea estilo cartas y que no se vea como un formulario»): la misma carta de la mano
## (marco, dibujo, cinta, gema y fichas) con contenido libre. La usan los tipos de línea, los consejos y el proyecto.
## `carta`: {id, titulo, dibujo: ruta, cinta, color, gema, gema_color, fichas: [[texto, 1 bueno · -1 malo · 0 neutro]], muda: solo el dibujo}.

const NEUTRO := Color("#2C5675")


static func crear(d: Dictionary) -> CartaLinea:
	var c := CartaLinea.new()
	c.configurar((d as Dictionary).merged({"categoria": "transportes", "efectos": []}), 0)
	var dice: Array = [String(d.get("cinta", "")), String(d["titulo"])]
	for f in d.get("fichas", []):
		dice.append(String(f[0]))
	c.accessibility_name = ". ".join(dice)
	c.tooltip_text = String(d["titulo"]) if Disposicion.escritorio else ""
	return c


func _dibujar_sup() -> void:
	var col: Color = carta.get("color", Tema.PANEL)
	if String(carta.get("cinta", "")) != "":
		var txt := String(carta["cinta"])
		var izq := (40.0 if String(carta.get("gema", "")) != "" else 10.0) * _k()
		var t := _cabe(txt, 800, size.x - izq - 18.0 * _k())
		var ancho := minf(size.x - izq - 6.0 * _k(), Tema.fuente_texto(800).get_string_size(txt, HORIZONTAL_ALIGNMENT_LEFT, -1, t).x + 12.0)
		var r := Rect2(size.x - ancho - 6.0 * _k(), 9.0 * _k(), ancho, float(t) + 6.0)
		_sup.draw_style_box(CajasCompartidas.caja(col, 5), r)
		_sup.draw_string(Tema.fuente_texto(800), r.position + Vector2(0, float(t) + 1.5), txt, HORIZONTAL_ALIGNMENT_CENTER, ancho, t, ColoresLinea.tinta(col))
	if String(carta.get("gema", "")) != "":
		medalla(_sup, Vector2(21, 21) * _k(), 15.0 * _k(), String(carta["gema"]), carta.get("gema_color", Tema.ORO))


static func medalla(ci: CanvasItem, c: Vector2, r: float, texto: String, col: Color) -> void:
	## La gema de la carta con otra cifra y otro color: la nota del proyecto o lo que sube un consejo.
	ci.draw_circle(c + Vector2(0, 1.5), r + 2.0, Color(0, 0, 0, 0.35))
	ci.draw_circle(c, r + 2.0, Tema.OCEANO)
	ci.draw_circle(c, r, col.darkened(0.25))
	ci.draw_circle(c + Vector2(0, -0.8), r - 2.0, col)
	ci.draw_arc(c, r - 3.5, PI * 1.1, PI * 1.7, 10, Color(1, 1, 1, 0.55), 2.0)
	var t := int(r * (1.0 if texto.length() <= 3 else 0.86))
	ci.draw_string(Tema.fuente_titulo(), c + Vector2(-r, t * 0.36), texto, HORIZONTAL_ALIGNMENT_CENTER, r * 2.0, t, ColoresLinea.tinta(col))


func _pintar(ci: CanvasItem) -> void:
	var w := size.x
	if elegida:
		for k in range(4):
			var g := 3.0 + float(k) * 3.0
			ci.draw_style_box(CajasCompartidas.caja(Color(Tema.ORO, 0.07), 16 + k * 2), Rect2(-g, -g, w + g * 2.0, size.y + g * 2.0))
	ci.draw_style_box(CajasCompartidas.degradada(Color("#FFE08A"), Color("#B8851A"), 13) if elegida else CajasCompartidas.degradada(Color("#AEBCCB"), Color("#5D6E80"), 13), Rect2(Vector2.ZERO, size))
	ci.draw_style_box(CajasCompartidas.degradada(Color("#12395C"), Color("#0A2037"), 11), Rect2(Vector2(2.5, 2.5), size - Vector2(5, 5)))
	if carta.get("muda", false):
		return
	var fin := 5.0 + _alto_arte()
	var lineas := _lineas_titulo()
	var tit := _titulo_ajustado(String(carta["titulo"]), w - 14.0, _letra(11.0), lineas)
	ci.draw_multiline_string(Tema.fuente_titulo(), Vector2(8, fin + 5.0 + float(tit[1])), String(tit[0]), HORIZONTAL_ALIGNMENT_LEFT, w - 14, int(tit[1]), lineas, Tema.TEXTO)
	var fichas: Array = (carta.get("fichas", []) as Array).slice(0, 3)
	var alto := float(_letra(10.0)) + 7.0
	var y := size.y - (alto + 2.0) * fichas.size() - 2.0
	for f in fichas:
		_ficha(ci, Rect2(6, y, w - 12, alto), String(f[0]), int(f[1]))
		y += alto + 2.0


func _ficha(ci: CanvasItem, r: Rect2, texto: String, tono: int) -> void:
	## Sin la flecha de la mano: aquí lo malo puede ser un «+» (cuesta más), y una flecha abajo con un «+» se contradice.
	ci.draw_style_box(CajasCompartidas.caja(NEUTRO if tono == 0 else (Color("#1F7A4D") if tono > 0 else Color("#B3322B")), 9), r)
	var t := _cabe(texto, 700, r.size.x - 11.0)
	ci.draw_string(Tema.fuente_texto(700), Vector2(r.position.x + 7.0, r.position.y + (r.size.y + float(t)) * 0.5 - 1.5), texto, HORIZONTAL_ALIGNMENT_LEFT, r.size.x - 10.0, t, Tema.TEXTO)


func _cabe(texto: String, peso: int, ancho: float) -> int:
	## La letra de la carta, o menos si con ella el texto se cortaría.
	var t := _letra(10.0)
	while t > 8 and Tema.fuente_texto(peso).get_string_size(texto, HORIZONTAL_ALIGNMENT_LEFT, -1, t).x > ancho:
		t -= 1
	return t


func _lineas_titulo() -> int:
	return 2 if carta.is_empty() or size.x < 1.0 else clampi(_lineas(Tema.fuente_titulo(), String(carta["titulo"]), size.x - 14.0, maxi(10, _letra(11.0) - 2)), 2, 4)


func _alto_arte() -> float:
	## Con tres fichas el dibujo cede lugar para que el nombre se lea entero; en la muda ocupa toda la carta.
	if carta.get("muda", false):
		return size.y - 10.0
	return super() - (18.0 * _k() if (carta.get("fichas", []) as Array).size() > 2 else 0.0)
