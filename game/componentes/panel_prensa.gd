class_name PanelPrensa
extends RefCounted
## Prensa y encuestas (dueño, 14-dic-2026: «Encuestas y prensa: titulares semanales que reaccionan a tus decisiones, con medios de distinta
## línea editorial»). Vive en Nación › Redes, con tres pestañas: «Muro» (las redes de siempre, PanelRedes), «Prensa» (la portada de El
## Vocero Nacional, los titulares de los otros medios con su línea y su tono, la columna de opinión y las ediciones anteriores) y
## «Encuestas» (PanelEncuestas). Solo presentación: todo lo decide MotorPrensa. Fuera del gobierno no hay prensa y queda solo el muro.

const PESTANAS := ["Muro", "Prensa", "Encuestas"]
static var pestana_inicial := 0  # la elige quien abre la vista (el Despacho abre «Prensa»); se usa una vez


static func crear_vista(motor: MotorTurno, al_cambiar: Callable) -> Control:
	## Vista «Redes» de Nación: el muro solo, o las tres pestañas si hay prensa (gobierno).
	var ini := pestana_inicial
	pestana_inicial = 0
	if not motor.mod.prensa.activa():
		return PanelRedes.crear(motor, al_cambiar)
	var caja := FilasUI.col(8)
	caja.name = "VistaRedesPrensa"
	caja.size_flags_vertical = Control.SIZE_EXPAND_FILL
	caja.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var fila := HBoxContainer.new()
	fila.add_theme_constant_override("separation", 6)
	caja.add_child(fila)
	var vistas: Array = [PanelRedes.crear(motor, al_cambiar), null, null]
	var botones: Array[Button] = []
	var al_cambiar_prensa := func(aviso: String) -> void:  # tras responder la filtración, la marca de la pestaña se va
		if botones.size() > 1 and botones[1].find_child("Marca", false, false) != null:
			botones[1].find_child("Marca", false, false).visible = _pendiente(motor)
		if al_cambiar.is_valid():
			al_cambiar.call(aviso)
	var mostrar := func(k: int) -> void:
		if vistas[k] == null:
			vistas[k] = crear(motor, al_cambiar_prensa) if k == 1 else PanelEncuestas.crear(motor)
			caja.add_child(vistas[k])
		for j in range(vistas.size()):
			if vistas[j] != null:
				(vistas[j] as Control).visible = j == k
		for j in range(botones.size()):
			Tema.colorear(botones[j], Tema.ORO if j == k else Tema.PANEL, Tema.TINTA if j == k else Tema.TEXTO)
	for k in range(PESTANAS.size()):
		var b := Tema.boton(Idioma.t(String(PESTANAS[k])), Tema.PANEL, Tema.TEXTO, 13, 44)
		b.name = "Pestana" + PESTANAS[k]
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.pressed.connect(mostrar.bind(k))
		if k == 1 and _pendiente(motor):
			b.add_child(_marca())  # medios interactivos: hay una filtración por responder
		botones.append(b)
		fila.add_child(b)
	caja.add_child(vistas[0])
	mostrar.call(clampi(ini, 0, 2))
	return caja


static func color_tono(t: String) -> Color:
	## Verde a favor, rojo en contra, gris neutral (la escala de aprobación de la paleta).
	return Tema.bien() if t == "favorable" else (Tema.mal() if t == "hostil" else Tema.TEXTO_SUAVE)


static func estilo(motor: MotorTurno, medio: String) -> String:
	return String(motor.mod.prensa.medio(medio).get("estilo", "sobrio"))


static func texto_titular(motor: MotorTurno, t: Dictionary) -> String:
	## Titular ya armado de un medio (TextosPrensa con el estilo del medio). La «ref» del estado va en español (no cambia con el
	## idioma): se traduce aquí, antes de ponerla en la plantilla.
	var r := String(t.get("ref", ""))
	if r != "" and not r.begins_with("@") and Idioma.ref(r) != r:
		t = t.duplicate()
		t["ref"] = Idioma.ref(r)
	return TextosPrensa.titular(t, estilo(motor, String(t["medio"])))


static func crear(motor: MotorTurno, al_cambiar: Callable = Callable()) -> Control:
	## Pestaña «Prensa»: resultado de lo último que hiciste, filtración, portada, titulares de los demás medios (cada uno con su nota y
	## sus acciones), relación con cada medio, columna, influencia, historial y ediciones anteriores. Se rehace sola tras cada acción.
	var col := FilasUI.col(10)
	col.name = "PanelPrensa"
	_llenar(col, motor, al_cambiar)
	return FilasUI.scroll(col)


static func _llenar(col: VBoxContainer, motor: MotorTurno, al_cambiar: Callable) -> void:
	for h in col.get_children():
		col.remove_child(h)
		h.queue_free()
	var refrescar := func(aviso: String) -> void:  # aviso: lo que acaba de pasar (vacío al solo abrir o cerrar una nota)
		_llenar(col, motor, al_cambiar)
		if aviso != "" and al_cambiar.is_valid():
			al_cambiar.call(aviso)  # la pantalla del día refresca movimientos y caja y muestra el aviso
	var ed := motor.mod.prensa.ultima()
	if not ed.is_empty():  # lo que acabas de hacer y lo que espera respuesta van primero, sobre el rival y la portada
		var res := MediosAccionUI.resultado()
		if res != null:
			col.add_child(res)
		var fil := MediosAccionUI.filtracion(motor, refrescar)
		if fil != null:
			col.add_child(fil)
	if motor.mod.nemesis.visible():  # rival con nombre (r13): su fuerza y su declaración, arriba de la portada
		col.add_child(TarjetaRival.crear(motor))
	if ed.is_empty():
		col.add_child(FilasUI.vacio(Idioma.t("La prensa publica su primera edición al empezar la semana de gobierno."), "people"))
	else:
		var tits: Array = motor.mod.prensa.titulares(ed)
		col.add_child(_pieza(motor, ed, tits[0], true, refrescar))
		var ancho := Disposicion.activa()
		var rejilla := GridContainer.new()
		rejilla.columns = 2 if ancho else 1
		rejilla.add_theme_constant_override("h_separation", 10)
		rejilla.add_theme_constant_override("v_separation", 10)
		rejilla.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		for i in range(1, tits.size()):
			var tj := _pieza(motor, ed, tits[i], false, refrescar)
			tj.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			rejilla.add_child(tj)
		col.add_child(rejilla)
		Movimiento.escalonar(rejilla, 0.08)
		if motor.mod.medios.activo():
			col.add_child(MediosAccionUI.franja(motor))
		if not (ed["columna"] as Dictionary).is_empty():
			col.add_child(_columna(motor, ed["columna"]))
		if float(ed["efecto"]) < 0.0:
			var inf := Tema.etiqueta(Idioma.t("Los medios críticos amplificaron las malas noticias: aprobación %s esta semana.") % Tema.dec_signo(float(ed["efecto"]), 2), 12, FilasUI.ROJO_TEXTO, false, 600)
			inf.name = "InfluenciaPrensa"
			col.add_child(inf)
		col.add_child(Tema.etiqueta("La relación con cada periodista (sus charlas, tus réplicas y el avisaje) cambia cómo te trata su medio.", 11, Tema.TEXTO_SUAVE))
		var hist := MediosAccionUI.historial(motor)
		if hist != null:
			col.add_child(hist)
		var previas := motor.mod.prensa.ediciones()
		if previas.size() > 1:
			col.add_child(FilasUI.titulo("Ediciones anteriores"))
			for k in range(previas.size() - 2, maxi(-1, previas.size() - 6), -1):
				var pe: Dictionary = previas[k]
				var t0: Dictionary = motor.mod.prensa.titulares(pe)[0]
				var fila := FilasUI.col(2)
				fila.add_child(Tema.etiqueta_corta(Idioma.t("Semana %d · %s") % [int(pe["turno"]), TextosPrensa.nombre_medio(String(t0["medio"]))], 11, Tema.TEXTO_SUAVE, false, 600))
				fila.add_child(Tema.etiqueta(texto_titular(motor, t0), 13, Tema.TEXTO))
				col.add_child(FilasUI.tarjeta(fila, Color(Tema.PANEL, 0.55)))
	col.add_child(FilasUI.nota("Medios, periodistas y titulares ficticios."))


static func _pieza(motor: MotorTurno, ed: Dictionary, t: Dictionary, grande: bool, refrescar: Callable) -> Control:
	## Portada o titular de un medio con su estilo propio y, debajo, su nota y acciones (medios interactivos).
	var v := FilasUI.col(6)
	v.name = "Medio_" + String(t["medio"])
	var p := PortadaMedio.crear(motor, t, texto_titular(motor, t), grande, int(ed["turno"]))
	v.add_child(p)
	if grande:
		var md := TextosPrensa.medio(String(t["medio"]))
		v.add_child(Tema.etiqueta("%s · %s. %s" % [Idioma.t(String(md.get("tipo", ""))), Idioma.t(String(md.get("linea", ""))), _periodista(motor, String(t["medio"]))], 11, Tema.TEXTO_SUAVE))
	if motor.mod.medios.activo():
		v.add_child(MediosAccionUI.nota(motor, t, refrescar))
	return v


static func _pendiente(motor: MotorTurno) -> bool:
	## ¿Hay una filtración que espera respuesta?
	var f := motor.mod.medios.filtracion()
	return not f.is_empty() and String(f["r"]) == ""


static func _marca() -> Control:
	## Punto rojo en la esquina de la pestaña: hay algo por responder.
	var m := Panel.new()
	m.name = "Marca"
	m.add_theme_stylebox_override("panel", Tema.caja(Tema.ROJO, 6, Tema.CREMA, 2))
	m.custom_minimum_size = Vector2(12, 12)
	m.size = Vector2(12, 12)
	m.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	m.position = Vector2(-16, 6)
	m.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if Movimiento.intenso():  # con «Reducir movimiento» el punto no late
		m.ready.connect(func() -> void: Movimiento.latido(m, 1.4), CONNECT_ONE_SHOT)
	return m


static func _periodista(motor: MotorTurno, medio: String) -> String:
	var per := String(motor.mod.prensa.medio(medio).get("personaje", ""))
	if per == "":
		return ""
	var nombre := String(motor.mod.profundidad.ficha(per).get("nombre", ""))
	return "" if nombre == "" else Idioma.t("%s, relación %d/100.") % [nombre, roundi(motor.mod.prensa.relacion(per))]


static func _columna(motor: MotorTurno, c: Dictionary) -> Control:
	var tx := TextosPrensa.columna(c)
	var v := FilasUI.col(4)
	v.add_child(Tema.etiqueta_corta("COLUMNA DE OPINIÓN", 11, Tema.ORO, true))
	var tit := Tema.etiqueta(Idioma.t(String(tx["titulo"])), 17, Tema.TEXTO, true)
	tit.name = "TituloColumna"
	v.add_child(tit)
	var autor := String(motor.mod.profundidad.ficha(String(c["autor"])).get("nombre", ""))
	v.add_child(Tema.etiqueta(Idioma.t("Por %s, en %s") % [autor, TextosPrensa.nombre_medio(String(c["medio"]))], 11, Tema.TEXTO_SUAVE, false, 600))
	v.add_child(Tema.etiqueta(String(tx["cuerpo"]), 13, Tema.TEXTO))
	return FilasUI.tarjeta(v, FilasUI.HONDO, Color(Tema.ORO, 0.5))
