class_name TarjetaTendencia
extends RefCounted
## Tarjeta «Tendencia del día» arriba del muro de redes (15-dic-2026): la etiqueta grande, de dónde nació, el medidor del ánimo de la
## conversación (de furia a celebración), cuántas publicaciones lleva, el riesgo de volverse viral, las cuatro respuestas con su efecto y
## lo que dicen tres periodistas del elenco (con su cara). Abajo, cómo terminó la de la semana pasada. Solo presentación: todo lo decide
## TendenciaRedes; los textos salen de TextosTendencia.

const COLORES_CLASE := {"error": Tema.ROJO, "crisis": Tema.ORO, "bulo": Tema.TEXTO_SUAVE, "neutro": Tema.TEXTO_SUAVE}  # «positivo»: Tema.bien() (daltonismo)


static func crear(motor: MotorTurno, al_cambiar: Callable, rearmar: Callable) -> Control:
	var td := motor.mod.tendencia
	var t := td.actual()
	var v := FilasUI.col(8)
	var cab := HBoxContainer.new()
	cab.add_theme_constant_override("separation", 8)
	var sobre := Tema.etiqueta_corta(Idioma.t("TENDENCIA DEL DÍA"), 11, Tema.ORO, true)
	sobre.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	cab.add_child(sobre)
	var cl := td.clase()
	cab.add_child(PanelRedes._chip(TextosTendencia.clase(cl), _color(cl, Tema.TEXTO_SUAVE)))
	v.add_child(cab)
	var txt_et := TextosTendencia.etiqueta(t)
	var et := Tema.etiqueta(txt_et, 24 if txt_et.length() <= 20 else (20 if txt_et.length() <= 25 else 17), Tema.CREMA, true)  # una etiqueta no tiene espacios: mejor achicarla que cortarla
	et.name = "EtiquetaTendencia"
	et.autowrap_mode = TextServer.AUTOWRAP_ARBITRARY
	v.add_child(et)
	v.add_child(Tema.etiqueta(DiscursosUI.origen_tendencia(motor, t), 13, Tema.TEXTO_SUAVE))  # la frase viral del punto de prensa, citada (ronda 13)
	v.add_child(_medidor(Idioma.t("Ánimo de la conversación"), td.sentimiento()))
	var p := td.prob_viral()
	var cifras := Tema.etiqueta(Idioma.t("%s mil publicaciones · riesgo de volverse viral: %d %%") % [Tema.dec(float(td.volumen()), 0), roundi(100.0 * p)], 12,
			FilasUI.ROJO_TEXTO if p >= 0.5 else Tema.TEXTO, false, 600)
	cifras.name = "RiesgoViral"
	v.add_child(cifras)
	v.add_child(_barra(p))
	if cl in ["positivo", "neutro"]:
		v.add_child(Tema.etiqueta(Idioma.t("Tendencia a favor: no hace falta responder.") if cl == "positivo" else Idioma.t("Hoy las redes hablan de otra cosa: no hace falta responder."), 12, Tema.TEXTO_SUAVE))
	elif td.respuesta() == "":
		v.add_child(Tema.etiqueta(Idioma.t("¿Cómo respondes? Se resuelve al empezar la próxima semana."), 12, Tema.TEXTO, false, 600))
		var g := GridContainer.new()
		g.name = "RespuestasTendencia"
		g.columns = 2
		g.add_theme_constant_override("h_separation", 6)
		g.add_theme_constant_override("v_separation", 6)
		for r in motor.catalogo_leyes["redes"]["tendencia"]["respuestas"]:
			var id := String(r["id"])
			var costo := PanelRedes.texto_efectos(r["inmediato"])
			var b := Tema.boton(Idioma.t("%s\nViral %d %%%s") % [TextosTendencia.respuesta(id), roundi(100.0 * td.prob_viral(id)), "" if costo == "" else " · " + costo], Tema.PANEL, Tema.TEXTO, 12, 56)
			b.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			b.tooltip_text = TextosTendencia.respuesta_desc(id)
			b.set_meta("respuesta", id)
			b.pressed.connect(func() -> void:
				var res := td.responder(id)
				Feedback.sonar("decision")
				if al_cambiar.is_valid():
					al_cambiar.call(Razones.texto(res) if not bool(res.get("ok", false)) else Idioma.t("Respondiste a %s: %s. Riesgo de volverse viral: %d %%.") % [TextosTendencia.etiqueta(t), TextosTendencia.respuesta(id).to_lower(), roundi(100.0 * td.prob_viral())])
				rearmar.call())
			g.add_child(b)
		v.add_child(g)
	else:
		var r := td.respuesta()
		var resp := Tema.etiqueta(Idioma.t("Respondiste: %s. %s") % [TextosTendencia.respuesta(r), TextosTendencia.respuesta_desc(r)], 12, Tema.TEXTO, false, 600)
		resp.name = "RespuestaDada"
		v.add_child(resp)
	if not cl in ["positivo", "neutro"]:
		var ef := PanelRedes.texto_efectos(td.efectos_viral())
		if ef != "":
			v.add_child(Tema.etiqueta(Idioma.t("Si se vuelve viral: %s.") % ef, 12, FilasUI.ROJO_TEXTO))
		var reac := td.reacciones()
		if not reac.is_empty():
			v.add_child(Tema.etiqueta_corta(Idioma.t("QUÉ DICEN LOS PERIODISTAS"), 10, Tema.ORO, true))
			for x in reac:
				v.add_child(_reaccion(motor, x, int(t["h"])))
	var ant := td.anterior()
	if not ant.is_empty() and String(td.tipo_cfg(String(ant["tipo"])).get("clase", "")) != "neutro":
		var fin := Tema.etiqueta(TextosTendencia.resultado(ant, PanelRedes.texto_efectos(ant.get("efectos", []))), 11, Tema.TEXTO_SUAVE)
		fin.name = "TendenciaAnterior"
		v.add_child(fin)
	var tj := FilasUI.tarjeta(v, FilasUI.HONDO, Color(_color(cl, Tema.ORO), 0.7))
	tj.name = "TendenciaDelDia"
	return tj


static func _medidor(titulo: String, valor: int) -> Control:
	## Barra de furia (rojo) a celebración (verde) con una marca en `valor` (−100 a 100).
	var col := FilasUI.col(2)
	var fila := HBoxContainer.new()
	var t := Tema.etiqueta_corta(titulo, 11, Tema.TEXTO_SUAVE)
	t.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	fila.add_child(t)
	var palabra := Idioma.t("furia") if valor <= -50 else (Idioma.t("molestia") if valor < -10 else (Idioma.t("tibia") if valor <= 10 else (Idioma.t("simpatía") if valor < 50 else Idioma.t("celebración"))))
	fila.add_child(Tema.etiqueta_corta(palabra, 11, Tema.mal() if valor < -10 else (Tema.bien() if valor > 10 else Tema.TEXTO_SUAVE), false, 600))
	col.add_child(fila)
	var c := Control.new()
	c.name = "MedidorSentimiento"
	c.custom_minimum_size = Vector2(0, 14)
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	c.set_meta("valor", valor)
	c.draw.connect(func() -> void:
		var w := c.size.x
		var n := 24
		for i in range(n):
			var x0 := w * float(i) / float(n)
			c.draw_rect(Rect2(x0, 3, w / float(n) + 0.5, 8), Tema.mal().lerp(Tema.bien(), float(i) / float(n - 1)))
		var x := w * (float(valor) + 100.0) / 200.0
		c.draw_rect(Rect2(clampf(x - 2.0, 0.0, w - 4.0), 0, 4, 14), Tema.CREMA)
		c.draw_rect(Rect2(clampf(x - 1.0, 1.0, w - 3.0), 1, 2, 12), Tema.TINTA))
	col.add_child(c)
	return col


static func _barra(p: float) -> Control:
	var c := Control.new()
	c.name = "BarraViral"
	c.custom_minimum_size = Vector2(0, 8)
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	c.draw.connect(func() -> void:
		c.draw_rect(Rect2(0, 0, c.size.x, 8), Color(Tema.TEXTO, 0.15))
		c.draw_rect(Rect2(0, 0, c.size.x * clampf(p, 0.0, 1.0), 8), Tema.mal() if p >= 0.5 else Tema.ORO))
	return c


static func _reaccion(motor: MotorTurno, x: Dictionary, h: int) -> Control:
	## Una fila: cara del periodista, nombre y medio, y lo que dice.
	var fila := HBoxContainer.new()
	fila.add_theme_constant_override("separation", 8)
	var cara := PersonajePixel.new()
	cara.id = String(x["personaje"])
	cara.escala = 2
	cara.encuadre = "cara"
	cara.animado = false
	var tono := String(x["tono"])
	cara.emocion("contento" if tono == "favorable" else ("molesto" if tono == "hostil" else "neutral"))
	cara.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	fila.add_child(cara)
	var txt := FilasUI.col(0)
	txt.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var nombre := String(motor.mod.profundidad.ficha(String(x["personaje"])).get("nombre", ""))
	txt.add_child(Tema.etiqueta("%s · %s" % [nombre, TextosPrensa.nombre_medio(String(x["medio"]))], 11, Tema.TEXTO_SUAVE, false, 600))
	txt.add_child(Tema.etiqueta("«%s»" % TextosTendencia.reaccion(tono, h + Huella.fnv32(String(x["medio"]))), 12, PanelPrensa.color_tono(tono) if tono != "sin_respuesta" else Tema.TEXTO))
	fila.add_child(txt)
	return fila


static func _color(cl: String, otro: Color) -> Color:
	return Tema.bien() if cl == "positivo" else COLORES_CLASE.get(cl, otro)
