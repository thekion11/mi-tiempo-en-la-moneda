class_name HojaReto
extends Control
## El resultado del reto semanal: la carta de tu línea en el mapa, sus estrellas y cuánto movió frente a la meta y a tu marca.

var p: PantallaReto
var _n := 0
var _antes := 0.0
var _marca := false
var _brillo := 0.0  # 0 a n: cuántas estrellas ya cayeron


static func crear(pantalla: PantallaReto, estrellas: int, antes: float, marca: bool) -> HojaReto:
	## `antes`: los viajes de tu marca anterior; `marca`: si esta la superó.
	var h := HojaReto.new()
	h.name = "HojaReto"
	h.p = pantalla
	h._n = estrellas
	h._antes = antes
	h._marca = marca
	return h


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	var a := p.estudio
	var fondo := TextureRect.new()
	fondo.texture = Tema.textura_arte(CartasDeLinea.ARTE % ("modo_" + String(a["modo"])))
	fondo.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	fondo.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	fondo.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	fondo.modulate = Color(0.32, 0.36, 0.42)
	add_child(fondo)
	var col := FilasUI.col(10)
	col.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	col.offset_top = Tema.margen_superior() + 10.0
	col.offset_bottom = -maxf(14.0, Tema.margen_inferior())
	col.offset_left = Disposicion.lado(16.0, 480.0)
	col.offset_right = -Disposicion.lado(16.0, 480.0)
	add_child(col)
	var sc := ScrollContainer.new()
	sc.size_flags_vertical = Control.SIZE_EXPAND_FILL
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	var c := _carta(a)
	c.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	c.size_flags_vertical = Control.SIZE_SHRINK_CENTER | Control.SIZE_EXPAND
	sc.add_child(c)
	col.add_child(sc)
	var fila := HBoxContainer.new()
	fila.add_theme_constant_override("separation", 8)
	for x in [["CopiarReto", tr("Copiar resultado"), _copiar], ["SalirReto", tr("Salir"), p._salir]]:
		var b := Tema.boton_secundario(x[1])
		b.name = x[0]
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.pressed.connect(x[2])
		fila.add_child(b)
	col.add_child(fila)
	var otra := Barras.boton_jugar()
	otra.name = "MejorarReto"
	otra.text = tr("Mejorarla")
	otra.custom_minimum_size = Vector2(0, 52)
	otra.pressed.connect(p.seguir_trazando)
	col.add_child(otra)


func _carta(a: Dictionary) -> Control:
	var c := CartaProyecto.marco_carta()
	var v := FilasUI.col(8)
	c.add_child(v)
	var m := CartaProyecto.MapaDeCarta.de(p)
	m.custom_minimum_size = Vector2(0, 145.0 if Tema.pantalla_baja() or Disposicion.activa() else 210.0)
	v.add_child(m)
	var est := Control.new()
	est.name = "Estrellas"
	est.custom_minimum_size = Vector2(0, 58)
	est.accessibility_name = tr("%d de 3 estrellas") % _n
	est.draw.connect(_estrellas.bind(est))
	v.add_child(est)
	var t := Tema.etiqueta(tr("%s viajes al día") % Tema.miles(PantallaReto._redondo(a["viajes"])), 24, Tema.TEXTO, true)
	t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(t)
	var s := Tema.etiqueta("%s · %s" % [tr("De %s a %s") % [p.reto["a"]["n"], p.reto["b"]["n"]], tr(String(p.l.cfg()["modos"][a["modo"]]["nombre"]))], 13, Tema.TEXTO_SUAVE)
	s.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(s)
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 6)
	var tope := float(p.reto["tope"])
	h.add_child(CartaProyecto.ficha_cifra(tr("COSTÓ (US$)"), tr("%s M") % Tema.miles(roundi(float(a["costo"]))), tr("de %s M") % Tema.miles(roundi(tope))))
	h.add_child(CartaProyecto.ficha_cifra(tr("META"), Tema.miles(PantallaReto._redondo(p.reto["meta"])), tr("lo que mueve una línea simple"), float(a["viajes"]) >= float(p.reto["meta"])))
	h.add_child(CartaProyecto.ficha_cifra(tr("TU MARCA"), Tema.miles(PantallaReto._redondo(maxf(_antes, float(a["viajes"])))), tr("¡nueva!") if _marca and _antes > 0.0 else (tr("la primera") if _antes <= 0.0 else tr("sigue en pie")), true))
	v.add_child(h)
	var f := Tema.etiqueta(_frase(a), 13, Tema.TEXTO, false, 600)
	f.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(f)
	return c


static func avance(p: PantallaReto) -> Control:
	## Mientras se traza en el computador: las estrellas que lleva y las tres cifras que deciden.
	var a := p.estudio
	var n := RetoLinea.estrellas(p.l, p.reto, float(a["viajes"])) if p.por_que_no() == "" else 0
	var c := CartaProyecto.marco_carta()
	c.name = "AvanceReto"
	var v := FilasUI.col(8)
	c.add_child(v)
	v.add_child(Tema.imagen(CartasDeLinea.ARTE % ("modo_" + String(a["modo"])), 96.0, 13.0))
	var est := Control.new()
	est.custom_minimum_size = Vector2(0, 40)
	est.accessibility_name = Idioma.t("%d de 3 estrellas") % n
	est.draw.connect(func() -> void:
		for k in range(3):
			est.draw_colored_polygon(_estrella(Vector2(est.size.x * 0.5 + (k - 1) * 42.0, 20.0), 17.0), Tema.ORO if k < n else Color("#16405F")))
	v.add_child(est)
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 6)
	var mia := float(RegistroReto.de(String(p.reto["clave"])).get("viajes", 0.0))
	h.add_child(CartaProyecto.ficha_cifra(Idioma.t("CUESTA"), Idioma.t("US$ %s M") % Tema.miles(roundi(float(a["costo"]))), Idioma.t("de %s M") % Tema.miles(roundi(float(p.reto["tope"]))), float(a["costo"]) <= float(p.reto["tope"])))
	h.add_child(CartaProyecto.ficha_cifra(Idioma.t("VIAJES AL DÍA"), Tema.miles(PantallaReto._redondo(a["viajes"])), Idioma.t("meta: %s") % Tema.miles(PantallaReto._redondo(p.reto["meta"])), float(a["viajes"]) >= float(p.reto["meta"])))
	if mia > 0.0:
		h.add_child(CartaProyecto.ficha_cifra(Idioma.t("TU MARCA"), Tema.miles(PantallaReto._redondo(mia)), Idioma.t("viajes al día"), true))
	v.add_child(h)
	return c


func _frase(a: Dictionary) -> String:
	if _n < 3:
		return p.proxima_estrella(float(a["viajes"]))
	return tr("Tres estrellas. Todavía te quedan US$ %s M para subir tu marca.") % Tema.miles(floori(float(p.reto["tope"]) - float(a["costo"])))


func _process(delta: float) -> void:
	if _brillo >= float(_n):
		set_process(false)
		return
	_brillo = float(_n) if not Movimiento.activo() else minf(float(_n), _brillo + delta * 2.6)
	(find_child("Estrellas", true, false) as Control).queue_redraw()


func _estrellas(ci: Control) -> void:
	for k in range(3):
		var c := Vector2(ci.size.x * 0.5 + (k - 1) * 62.0, 30.0 - (5.0 if k == 1 else 0.0))
		var t := clampf(_brillo - k, 0.0, 1.0)
		ci.draw_colored_polygon(_estrella(c, 25.0), Color("#16405F"))
		if t > 0.0:
			ci.draw_colored_polygon(_estrella(c, 25.0 * (1.0 + 0.5 * (1.0 - t)) * sqrt(t)), Tema.ORO)


static func _estrella(c: Vector2, r: float) -> PackedVector2Array:
	var res := PackedVector2Array()
	for i in range(10):
		res.append(c + Vector2.from_angle(-PI * 0.5 + i * PI / 5.0) * (r if i % 2 == 0 else r * 0.45))
	return res


func _copiar() -> void:
	ReporteFallo.copiar(texto(p.reto, p.estudio, _n, p.l.cfg()))
	p.mapa.avisar(tr("Resultado copiado."))
	(find_child("CopiarReto", true, false) as Button).text = tr("Copiado")


static func texto(reto: Dictionary, a: Dictionary, n: int, cfg: Dictionary) -> String:
	## Lo que se pega en un chat para comparar.
	return Idioma.t("Reto de transporte %s: de %s a %s con US$ %s M. Mi línea (%s, %s km) mueve %s viajes al día: %d de 3 estrellas. Mis años en la moneda") % [String(reto["clave"]), reto["a"]["n"], reto["b"]["n"],
			Tema.miles(roundi(float(reto["tope"]))), Idioma.t(String(cfg["modos"][a["modo"]]["nombre"])), Tema.dec(float(a["km"]), 1), Tema.miles(PantallaReto._redondo(a["viajes"])), n]
