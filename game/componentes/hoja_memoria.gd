class_name HojaMemoria
extends RefCounted
## Hoja propia de los avisos de memoria (R1-dictadura, 22-dic-2026; evaluación de escenarios y épocas: «una hoja de memoria propia, sin hora,
## con la fuente a la vista, tono sobrio y "Recordar" en vez de "Continuar"»). Los hechos sensibles de las épocas (EscenarioEventos,
## `memoria`: violaciones de derechos humanos, matanzas, violencia política) no son decisiones ni dan puntos: esta hoja los cuenta como
## memoria, con su fecha real, lo que pasó y la fuente. Sin la hora del día, sin fondo ilustrado, sin sonido de evento y con un botón sobrio
## (no el rojo de «Continuar»). Solo presentación: recibe el diccionario que arma MotorEventos.aplicar_evento.

const FONDO := Color("#0A1C2C")  # más oscuro que el océano: una pausa, no una noticia


static func es(ev: Dictionary) -> bool:
	return bool(ev.get("memoria", false))


static func fecha(iso: String) -> String:
	## «11 de septiembre de 1973», «junio de 1974» o «1974» desde AAAA-MM-DD, AAAA-MM o AAAA; tal cual si no calza.
	var p := iso.split("-")
	if p.size() < 2 or not p[0].is_valid_int():
		return iso
	var mes := int(p[1])
	if mes < 1 or mes > 12:
		return iso
	var m := Idioma.t(String(DesafioSemanal.MESES[mes - 1]))
	if p.size() >= 3 and p[2].is_valid_int():
		return Idioma.t("%d de %s de %s") % [int(p[2]), m, p[0]]
	return Idioma.t("%s de %s") % [m, p[0]]


static func crear(ev: Dictionary, al_continuar: Callable) -> Control:
	var capa := Control.new()
	capa.name = "HojaMemoria"
	capa.set_anchors_preset(Control.PRESET_FULL_RECT)
	capa.set_meta("atras", "Lee el aviso y toca «Recordar» para seguir.")  # Atrás no salta un aviso de memoria
	var fondo := ColorRect.new()
	fondo.color = FONDO
	fondo.set_anchors_preset(Control.PRESET_FULL_RECT)
	capa.add_child(fondo)
	var col := VBoxContainer.new()
	col.set_anchors_preset(Control.PRESET_FULL_RECT)
	col.offset_left = Disposicion.lado(24.0, 760.0)
	col.offset_right = -Disposicion.lado(24.0, 760.0)
	col.offset_top = Tema.margen_superior() + 30.0
	col.offset_bottom = -53
	col.add_theme_constant_override("separation", 12)
	capa.add_child(col)
	var sc := ScrollContainer.new()
	sc.size_flags_vertical = Control.SIZE_EXPAND_FILL
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	col.add_child(sc)
	var cuerpo := VBoxContainer.new()
	cuerpo.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	cuerpo.add_theme_constant_override("separation", 12)
	sc.add_child(cuerpo)
	var cab := Idioma.t("MEMORIA")
	var f := String(ev.get("fecha_real", ""))
	if f != "":  # aproximada (semana del 29-dic, punto 65): «hacia septiembre de 1973», sin el día
		cab += " · " + (Idioma.t("hacia %s") % fecha(f.left(7)) if bool(ev.get("fecha_aproximada", false)) else fecha(f)).to_upper()
	cuerpo.add_child(_texto(cab, 11, Tema.CREMA, true))
	var raya := ColorRect.new()
	raya.color = Color(Tema.CREMA, 0.35)
	raya.custom_minimum_size = Vector2(48, 2)
	raya.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	cuerpo.add_child(raya)
	cuerpo.add_child(_texto(Idioma.t(String(ev.get("titulo", ""))), 22, Tema.TEXTO, true))
	var desc := Idioma.t(String(ev.get("descripcion", "")))
	if desc != "":
		cuerpo.add_child(_texto(desc, 14, Tema.TEXTO))
	if String(ev.get("historia", "")) != "":
		cuerpo.add_child(_texto(Idioma.t("Lo que pasó: %s") % Idioma.t(String(ev["historia"])), 13, Tema.CREMA))
	var fuente := String(ev.get("fuente", ""))
	if fuente != "":
		var caja := FilasUI.col(2)
		caja.add_child(_texto(Idioma.t("Fuente"), 10, Tema.TEXTO_SUAVE, true))
		caja.add_child(_texto(TextosEpoca.fuente(fuente), 12, Tema.TEXTO_SUAVE))
		cuerpo.add_child(FilasUI.tarjeta(caja, Tema.PANEL))
	cuerpo.add_child(_texto(Idioma.t("Un aviso de memoria no se decide ni da puntos."), 11, Tema.TEXTO_SUAVE))
	var b := Tema.boton_secundario(Idioma.t("Recordar"), Tema.CREMA, 52.0)
	b.name = "Recordar"
	b.custom_minimum_size.x = 0.0
	b.pressed.connect(func() -> void:
		if capa.is_queued_for_deletion():
			return  # un doble toque no avanza la cola dos veces
		capa.queue_free()
		al_continuar.call())
	col.add_child(b)
	return capa


static func _texto(t: String, tam: int, color: Color, negrita := false) -> Label:
	var l := Tema.etiqueta(t, tam, color, negrita)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	return l
