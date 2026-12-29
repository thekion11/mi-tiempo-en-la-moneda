class_name SeccionRuta
extends RefCounted
## Pestaña «Hoja de ruta» de Gestión (§HR; dueño, 23-dic-2026: «me gustaria implematr eso»). Arriba, el paso en curso con su barra;
## luego, la primera vez, los cuatro caminos como tarjetas (lema, «Ganas», «Cuesta» y la afinidad con tu partido); con camino elegido, su
## árbol de cinco niveles, los otros plegados con candado y el cambio de camino; abajo, las tres ramas abiertas y las huellas. Tocar un
## paso abre su ficha (DetalleRuta). En el día, una pastilla con el paso y sus semanas (nunca bloquea «Terminar semana»).
## Solo lee motor.mod.ruta y llama a su API.

const ANCHO_DOS := 620.0  # desde este ancho, las tarjetas y las ramas van en dos columnas


static func crear(motor: MotorTurno, avisar: Callable, al_cambio: Callable) -> Control:
	var hr := motor.mod.ruta
	var cfg: Dictionary = motor.catalogo_leyes["hoja_de_ruta"]
	var col := FilasUI.col(10)
	col.name = "SeccionRuta"
	var abrir := func(id: String) -> void: DetalleRuta.abrir(col, motor, id, avisar, al_cambio)  # la ficha va a la capa de la pantalla del día
	col.add_child(Tema.etiqueta("Hoja de ruta", 16, Tema.TEXTO, true))
	col.add_child(Tema.etiqueta(Idioma.t("Qué tipo de gobierno quieres ser. Un paso a la vez: cada uno toma semanas, cuesta %s de capital por semana y, al terminar, cambia las reglas de tu gobierno.") % Tema.dec(float(cfg["capital_semanal"]), 2), 11, Tema.TEXTO_SUAVE))
	col.add_child(_en_curso(motor, abrir))
	if not hr.abierta():
		col.add_child(Tema.etiqueta(Idioma.t("Se abre en la semana %d de tu gobierno (faltan %s). Mientras, mira los caminos.") % [int(cfg["semana_apertura"]), Tema.cuantos(int(cfg["semana_apertura"]) - motor.estado.turno_actual, "semana", "semanas")], 12, Tema.ORO, false, 600))
	if hr.camino() == "":
		col.add_child(Tema.etiqueta("ELIGE TU CAMINO", 11, Tema.ORO, true))
		col.add_child(Tema.etiqueta("Los cuatro se excluyen: al empezar el primer paso de uno, los otros se cierran. Ninguno es el correcto.", 11, Tema.TEXTO_SUAVE))
		var grilla := _grilla()
		for c in hr.caminos("camino"):
			grilla.add_child(_tarjeta(motor, c, abrir))
		col.add_child(grilla)
	else:
		col.add_child(_camino_elegido(motor, abrir, avisar, al_cambio))
	col.add_child(Tema.etiqueta("RAMAS ABIERTAS", 11, Tema.ORO, true))
	col.add_child(Tema.etiqueta("Para cualquier gobierno. No alcanza para todo: elige.", 11, Tema.TEXTO_SUAVE))
	var ramas := _grilla()
	for r in hr.caminos("rama"):
		ramas.add_child(_bloque(motor, r, abrir))
	col.add_child(ramas)
	var hu := hr.huellas()
	if not hu.is_empty():
		var nombres := PackedStringArray()
		for c in hu:
			nombres.append(TextosRuta.nombre_camino(motor, c))
		var lh := Tema.etiqueta(Idioma.t("Huella de tus gobiernos anteriores: %s.") % ", ".join(nombres), 11, Tema.CELESTE, false, 600)
		lh.name = "Huellas"
		col.add_child(lh)
	col.add_child(FilasUI.nota("Textos de ficción. Cifras ilustrativas."))
	Movimiento.escalonar(col)
	return FilasUI.tarjeta(col, Tema.PANEL, Color(0, 0, 0, 0))


static func _grilla() -> GridContainer:
	var g := GridContainer.new()
	g.columns = 1
	g.add_theme_constant_override("h_separation", 10)
	g.add_theme_constant_override("v_separation", 10)
	g.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	g.resized.connect(func() -> void:
		var n := 2 if g.size.x >= ANCHO_DOS else 1
		if g.columns != n:
			g.columns = n)
	return g


static func _en_curso(motor: MotorTurno, abrir: Callable) -> Control:
	## Franja del paso en curso (o «Elige el próximo paso»), con su barra.
	var hr := motor.mod.ruta
	var id := hr.activo()
	var fila := HBoxContainer.new()
	fila.name = "EnCurso"
	fila.add_theme_constant_override("separation", 10)
	var v := VBoxContainer.new()
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	if id == "":
		fila.add_child(EmblemaRuta.crear(hr.camino() if hr.camino() != "" else "", 36.0, hr.camino() == ""))
		v.add_child(Tema.etiqueta("Elige el próximo paso" if hr.abierta() else "Aún sin paso en curso", 13, Tema.TEXTO, true))
		if hr.espera() > 0:
			v.add_child(Tema.etiqueta(Idioma.t("Cambio de camino: %s sin avanzar.") % Tema.cuantos(hr.espera(), "semana", "semanas"), 11, Tema.BAJA_TEXTO))
	else:
		var c := String(hr.paso(id)["camino"])
		fila.add_child(EmblemaRuta.crear(c, 36.0))
		v.add_child(Tema.etiqueta(TextosRuta.nombre_paso(motor, id), 13, Tema.TEXTO, true))
		var est := hr.estado_de(id)
		var linea := Idioma.t("%s · faltan %s") % [TextosRuta.palabra(est), Tema.cuantos(hr.semanas_restantes(id), "semana", "semanas")]
		if hr.espera() > 0:
			linea += " · " + Idioma.t("Cambio de camino: %s sin avanzar.") % Tema.cuantos(hr.espera(), "semana", "semanas")
		v.add_child(Tema.etiqueta(linea, 11, TextosRuta.color(est).lightened(0.2), false, 600))
		var barra := FilasUI.chip_barra(0.0, TextosRuta.color(est))
		barra.name = "AvanceEnCurso"
		v.add_child(barra)
		Movimiento.barra(barra, 100.0 * float(hr.avance(id)) / float(maxi(1, hr.total_semanas(id))), 0.0)
		var b := Tema.boton_secundario("Ver", Tema.ORO, 44)
		b.name = "VerEnCurso"
		b.accessibility_name = Idioma.t("Ver el paso en curso")
		b.pressed.connect(func() -> void: abrir.call(id))
		fila.add_child(v)
		fila.add_child(b)
		return FilasUI.tarjeta(fila, Color("#123A57"), Tema.ORO)
	fila.add_child(v)
	return FilasUI.tarjeta(fila, Color("#123A57"), Color("#2E6490"))


static func _tarjeta(motor: MotorTurno, c: String, abrir: Callable) -> Control:
	## Tarjeta de un camino sin elegir: emblema, nombre, lema, ganas, cuesta, afinidad y el botón del primer paso.
	var hr := motor.mod.ruta
	var d: Dictionary = motor.catalogo_leyes["hoja_de_ruta"]["caminos"][c]
	var v := FilasUI.col(4)
	var cab := HBoxContainer.new()
	cab.add_theme_constant_override("separation", 10)
	cab.add_child(EmblemaRuta.crear(c, 44.0))
	var t := VBoxContainer.new()
	t.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	t.add_child(Tema.etiqueta(TextosRuta.nombre_camino(motor, c), 14, EmblemaRuta.color_de(c), true))
	t.add_child(Tema.etiqueta(Idioma.t(String(d["lema"])), 11, Tema.TEXTO_SUAVE))
	cab.add_child(t)
	v.add_child(cab)
	v.add_child(_par("Ganas", Idioma.t(String(d["gana"])), Tema.bien()))
	v.add_child(_par("Cuesta", Idioma.t(String(d["cuesta"])), Tema.BAJA_TEXTO))
	var af := TextosRuta.afinidad(motor, c)
	if af != "":
		var la := Tema.etiqueta(af, 11, Tema.CELESTE if hr.afinidad(c) == "cerca" else Color("#F0A857"), false, 600)
		la.name = "Afinidad"
		v.add_child(la)
	var primero := String(hr.pasos_de(c)[0])
	var b := Tema.boton(Idioma.t("Primer paso: %s") % TextosRuta.nombre_paso(motor, primero), Tema.ORO, Tema.TINTA, 12, 48)
	b.name = "Camino_" + c
	b.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	b.pressed.connect(func() -> void: abrir.call(primero))
	v.add_child(b)
	var niveles := {}
	for id in hr.pasos_de(c):
		niveles[int(hr.paso(String(id))["nivel"])] = true
	var arbol := Plegable.crear(Idioma.t("Los %d niveles del camino") % niveles.size(), "Ver", "", 11)
	(arbol.get_node("Detalle") as Label).text = ""
	var cuerpo := ArbolRuta.crear(motor, c, abrir)
	cuerpo.visible = false
	arbol.add_child(cuerpo)
	(arbol.find_child("Desplegar", true, false) as Button).toggled.connect(func(on: bool) -> void: cuerpo.visible = on)
	v.add_child(arbol)
	var tj := FilasUI.tarjeta(v, Color("#123A57"), Color(EmblemaRuta.color_de(c), 0.6))
	tj.name = "Tarjeta_" + c
	tj.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	return tj


static func _par(rotulo: String, texto: String, color: Color) -> Control:
	var f := HBoxContainer.new()
	f.add_theme_constant_override("separation", 6)
	var r := Tema.etiqueta_corta(Idioma.t(rotulo), 11, color, true)
	r.custom_minimum_size.x = 58.0
	r.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	f.add_child(r)
	var l := Tema.etiqueta(texto, 11, Tema.TEXTO)
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	l.custom_minimum_size.x = 0.0
	f.add_child(l)
	return f


static func _camino_elegido(motor: MotorTurno, abrir: Callable, avisar: Callable, al_cambio: Callable) -> Control:
	var hr := motor.mod.ruta
	var c := hr.camino()
	var v := FilasUI.col(8)
	v.name = "CaminoElegido"
	var cab := HBoxContainer.new()
	cab.add_theme_constant_override("separation", 10)
	cab.add_child(EmblemaRuta.crear(c, 44.0))
	var t := VBoxContainer.new()
	t.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	t.add_child(Tema.etiqueta(Idioma.t("TU CAMINO"), 10, Tema.ORO, true))
	t.add_child(Tema.etiqueta(TextosRuta.nombre_camino(motor, c), 15, EmblemaRuta.color_de(c), true))
	var af := TextosRuta.afinidad(motor, c)
	t.add_child(Tema.etiqueta(Idioma.t(String(motor.catalogo_leyes["hoja_de_ruta"]["caminos"][c]["lema"])) + ("" if af == "" else " " + af), 11, Tema.TEXTO_SUAVE))
	cab.add_child(t)
	v.add_child(cab)
	v.add_child(ArbolRuta.crear(motor, c, abrir))
	var otros := PackedStringArray()
	for o in hr.caminos("camino"):
		if o != c:
			otros.append(TextosRuta.nombre_camino(motor, o))
	var cerr := HBoxContainer.new()
	cerr.name = "Cerrados"
	cerr.add_theme_constant_override("separation", 8)
	var lc := Tema.etiqueta(Idioma.t("Cerrados: %s.") % " · ".join(otros), 11, Tema.TEXTO_SUAVE)
	lc.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	lc.custom_minimum_size.x = 0.0
	cerr.add_child(lc)
	if hr.cambios_restantes() > 0 and hr.abierta():  # antes de abrir (camino del escenario) no se cambia
		var b := Tema.boton_secundario("Cambiar de camino", Tema.ORO, 44)
		b.name = "CambiarCamino"
		b.pressed.connect(func() -> void: CambioRuta.abrir(b, motor, avisar, al_cambio))
		cerr.add_child(b)
	v.add_child(cerr)
	if not hr.perdidos().is_empty():
		var nombres := PackedStringArray()
		for id in hr.perdidos():
			nombres.append(TextosRuta.citar(TextosRuta.nombre_paso(motor, String(id))))
		v.add_child(Tema.etiqueta(Idioma.t("Sin efecto desde que cambiaste de camino: %s.") % ", ".join(nombres), 11, Tema.TEXTO_SUAVE))
	return FilasUI.tarjeta(v, Color("#123A57"), Color(EmblemaRuta.color_de(c), 0.7))


static func _bloque(motor: MotorTurno, r: String, abrir: Callable) -> Control:
	## Una rama abierta: su emblema, nombre y lema, y sus cuatro pasos encadenados.
	var d: Dictionary = motor.catalogo_leyes["hoja_de_ruta"]["caminos"][r]
	var v := FilasUI.col(6)
	var cab := HBoxContainer.new()
	cab.add_theme_constant_override("separation", 8)
	cab.add_child(EmblemaRuta.crear(r, 32.0))
	var t := VBoxContainer.new()
	t.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	t.add_child(Tema.etiqueta(TextosRuta.nombre_camino(motor, r), 13, EmblemaRuta.color_de(r), true))
	t.add_child(Tema.etiqueta(Idioma.t(String(d["lema"])), 10, Tema.TEXTO_SUAVE))
	cab.add_child(t)
	v.add_child(cab)
	v.add_child(ArbolRuta.crear(motor, r, abrir))
	var tj := FilasUI.tarjeta(v, Color("#123A57"), Color(EmblemaRuta.color_de(r), 0.45))
	tj.name = "Rama_" + r
	tj.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	return tj


static func pastilla(d: PantallaDia) -> Button:
	## Pastilla «Ruta» sobre el mapa: el paso en curso y sus semanas, o un globo si no hay paso. Lleva a Gestión › Hoja de ruta.
	var b := BotonPastilla.crear("star", Idioma.t("Ruta · %d sem") % 88)  # el ancho de la pastilla con el texto más largo
	b.name = "AccesoRuta"
	var et: Label = null
	for l in b.find_children("*", "Label", true, false):
		if (l as Label).name != "Pendientes" and et == null:
			et = l
	var refrescar := func() -> void:
		if not is_instance_valid(b) or d.motor == null:
			return
		var hr := d.motor.mod.ruta
		b.visible = hr.abierta() and Desbloqueos.visible(d.motor, "ruta")
		var id := hr.activo()
		if et != null:
			et.text = Idioma.t("Ruta") if id == "" else (Idioma.t("Ruta · %d sem") % hr.semanas_restantes(id) if not hr.sin_capital() else Idioma.t("Ruta · pausa"))
		BotonPastilla.aviso(b, 1 if id == "" and b.visible else 0)
		b.tooltip_text = Idioma.t("Hoja de ruta: elige el próximo paso") if id == "" else Idioma.t("Hoja de ruta: %s, faltan %s") % [TextosRuta.nombre_paso(d.motor, id), Tema.cuantos(hr.semanas_restantes(id), "semana", "semanas")]
		b.accessibility_name = b.tooltip_text
	refrescar.call()
	d.accion_hecha.connect(refrescar)
	b.pressed.connect(func() -> void:
		PanelGestion.pestana = "ruta"
		d._abrir_panel("gabinete"))
	return b
