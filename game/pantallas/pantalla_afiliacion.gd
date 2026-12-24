class_name PantallaAfiliacion
extends Control
## PR-01: cómo entras a la política. Tres tarjetas de un toque; si eliges un partido existente, una lista de partidos ficticios y,
## al tocar uno, su ficha (§R11, FichaPartido: qué ofrece y qué pide) con «Entrar» y «Volver a la lista».

signal elegida(afiliacion: String, base: Dictionary)
signal carrera  # §R15: modo «Carrera desde cero» (desde los 18 años)
signal escenarios  # §FD: abrir la lista de escenarios (jugar con otros partidos, otro Congreso u otro gabinete)
signal volver  # §R13: «Volver» al menú desde las tres tarjetas

const ICONOS := {"propio": "star", "independiente": "person", "existente": "people"}

var datos: Dictionary = {}
var personaje: Dictionary = {}  # V3-20: lo que se eligió en el paso «Tu personaje» (vacío si los datos no traen personaje)
var _col: VBoxContainer


func _ready() -> void:
	var mc := MarginContainer.new()
	mc.set_anchors_preset(Control.PRESET_FULL_RECT)
	for lado in ["left", "right"]:
		mc.add_theme_constant_override("margin_" + lado, 20)
	mc.add_theme_constant_override("margin_top", 56)
	mc.add_theme_constant_override("margin_bottom", 28)
	add_child(mc)
	_col = VBoxContainer.new()
	_col.add_theme_constant_override("separation", 12)
	mc.add_child(_col)
	_tarjetas()
	PrimeraVez.bienvenida(self)  # #84 y R1 (22-dic-2026): la asistente saluda al empezar la primera partida, no encima del menú


func _tarjetas() -> void:
	for h in _col.get_children():
		h.queue_free()
	_col.add_child(Tema.etiqueta("¿Cómo entras a la política?", 22, Tema.TEXTO, true))
	if _jugar_como():
		return
	var ops: Dictionary = datos["leyes"]["afiliacion"]["opciones"]
	var fila: BoxContainer = _col
	if Disposicion.activa():  # escritorio ancho: las tres opciones lado a lado
		fila = HBoxContainer.new()
		fila.add_theme_constant_override("separation", 14)
		_col.add_child(fila)
	if fila != _col:
		_col.alignment = BoxContainer.ALIGNMENT_CENTER  # escritorio: el grupo queda centrado en la ventana, no pegado arriba con la mitad vacía
	else:  # teléfono: las tarjetas en un desplazable que usa el alto; Escenarios y Volver quedan siempre a la vista (letra máxima)
		fila = FilasUI.col(12)
		fila.size_flags_vertical = Control.SIZE_EXPAND_FILL
		var sc := FilasUI.scroll(fila)
		sc.size_flags_vertical = Control.SIZE_EXPAND_FILL
		_col.add_child(sc)
	for k in ["propio", "independiente", "existente"]:
		if fila is HBoxContainer:
			fila.add_child(_tarjeta_horizontal(Idioma.t(String(ops[k]["nombre"])), Idioma.t(String(ops[k]["descripcion"])), k))
			continue
		fila.add_child(_tarjeta_vertical(ops[k], k))
	if not Escenario.hay(FlujoEscenarios.elegido):  # §R15: la carrera desde cero no usa escenario (empieza en la Chile ficticia de siempre)
		(_col if fila is HBoxContainer else fila).add_child(_tarjeta_carrera())
	_col.add_child(_boton_escenarios())
	var vb := Tema.boton(tr("Volver"), Tema.OCEANO.lightened(0.14), Tema.TEXTO, 14, 48)
	vb.name = "VolverMenu"
	vb.pressed.connect(func() -> void: volver.emit())
	_col.add_child(vb)
	Movimiento.escalonar(_col, 0.05, 0.07)


func _tarjeta_vertical(op: Dictionary, k: String) -> Control:
	## §R13, teléfono: cada vía es una tarjeta que usa el alto (las tres se reparten la pantalla) con ícono, nombre, dos ventajas y una
	## desventaja en líneas cortas (antes, tres botones planos con un párrafo y media pantalla vacía). Toda la tarjeta se toca.
	var card := PanelContainer.new()
	card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	card.size_flags_vertical = Control.SIZE_EXPAND_FILL
	card.add_theme_stylebox_override("panel", Tema.caja(Tema.PANEL, 18, Color("#2A6290"), 1))
	var m := MarginContainer.new()
	for lado in ["left", "right", "top", "bottom"]:
		m.add_theme_constant_override("margin_" + lado, 14)
	m.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 12)
	h.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var ic := Icono.crear(String(ICONOS.get(k, "dot")), Tema.ORO, 30.0)
	ic.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	h.add_child(ic)
	var v := FilasUI.col(3)
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.add_child(Tema.etiqueta(Idioma.t(String(op["nombre"])), 17, Tema.ORO, true))
	for t in op.get("pros", []):
		v.add_child(Tema.etiqueta("+ " + Idioma.t(String(t)), 12, Tema.bien()))
	for t in op.get("contras", []):
		v.add_child(Tema.etiqueta("− " + Idioma.t(String(t)), 12, Tema.TEXTO_SUAVE))
	if op.get("pros", []).is_empty():  # datos sin ventajas escritas: la descripción de siempre
		v.add_child(Tema.etiqueta(Idioma.t(String(op["descripcion"])), 12, Tema.TEXTO_SUAVE))
	for l in v.get_children():
		(l as Control).mouse_filter = Control.MOUSE_FILTER_IGNORE
		if l is Label:
			(l as Label).autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	h.add_child(v)
	m.add_child(h)
	card.add_child(m)
	var b := Button.new()  # la tarjeta entera es el botón (encima del contenido, transparente, con su foco visible)
	b.name = "OpcionAfiliacion_%s" % k
	b.flat = true
	b.custom_minimum_size = Vector2(0, 96)
	b.accessibility_name = Idioma.t(String(op["nombre"]))
	b.accessibility_description = Idioma.t(String(op["descripcion"]))
	b.pressed.connect(_elegir.bind(k))
	card.add_child(b)
	return card


func _tarjeta_carrera() -> Button:
	## §R15 (dueño, 22-dic-2026): modo único «Carrera desde cero», aparte de las tres formas de entrar a la campaña presidencial.
	var b := Tema.boton("%s\n%s" % [tr("Modo carrera: desde los 18 años"), tr("Estudia, trabaja, gana elecciones locales y llega a La Moneda con tu propia historia.")], Tema.PANEL, Tema.ORO, 14, 92)
	b.name = "ModoCarrera"
	b.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	Tema.estilo_tarjeta(b)
	b.add_theme_stylebox_override("normal", Tema.caja_degradada(Color("#1A4C73"), Color("#133C5C"), 16, Tema.ORO, 2))
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b.pressed.connect(func() -> void: carrera.emit())
	return b


func _jugar_como() -> bool:
	## §FD, «Jugar como» (EscenarioModos.jugador): entras al partido del gobernante de la época; la única tarjeta es ese partido. true si la hay.
	var pid := Escenario._s(EscenarioModos.jugador(FlujoEscenarios.elegido).get("partido"))
	for p in datos.get("coalicion", []):
		if pid != "" and String(p["id"]) == pid:
			var nom := EscenarioModos.nombre_en(FlujoEscenarios.elegido)  # en blanco cuenta como sin nombre
			var cargo := EscenarioModos.cargo_en(FlujoEscenarios.elegido)  # una figura de la época (EpocaFiguras): quién era al empezar
			var b := Tema.boton("%s\n%s%s · %s" % [Idioma.t("Juegas como %s") % nom if nom != "" else Idioma.t("Juegas como el gobernante de la época"), cargo + "\n" if cargo != "" else "", p["sigla"], Idioma.t(String(p["nombre"]))], Tema.PANEL, Tema.TEXTO, 14, 104)
			b.name = "JugarComo"
			b.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			Tema.estilo_tarjeta(b)
			b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			b.pressed.connect(paso_personaje.bind("existente", p))
			_col.add_child(b)
			_col.add_child(_boton_escenarios())
			Movimiento.escalonar(_col, 0.05, 0.07)
			return true
	return false


func _boton_escenarios() -> Button:
	## §FD: sin escenario, una entrada discreta a la lista; con uno elegido, su título y la opción de cambiarlo.
	var esc: Variant = FlujoEscenarios.elegido
	var t := tr("Escenarios: otros partidos y otro Congreso")
	if Escenario.hay(esc):  # con el inicio que eligió el jugador al tocar «Jugar» (HojaInicio)
		var fmt := tr("Escenario: %s · desde gobierno · Cambiar") if InicioEscenario.es_gobierno(esc) else tr("Escenario: %s · desde campaña · Cambiar")
		t = fmt % Idioma.t(str((esc as Dictionary).get("titulo", "")))
	var b := Tema.boton_secundario(t, Tema.ORO, 46)
	b.name = "Escenarios"
	b.custom_minimum_size.x = 0.0
	b.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART  # un título largo pasa a otra línea: «Cambiar» no se corta
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b.pressed.connect(func() -> void: escenarios.emit())
	return b


func _tarjeta_horizontal(nombre: String, descripcion: String, k: String) -> Button:
	## Escritorio: título dorado y descripción más suave debajo, con jerarquía (en la fila de 3 tarjetas).
	var b := Tema.boton("", Tema.PANEL, Tema.TEXTO, 16, 260)
	b.name = "OpcionAfiliacion_%s" % k
	b.accessibility_name = "%s. %s" % [nombre, descripcion]
	Tema.estilo_tarjeta(b)
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var v := VBoxContainer.new()
	v.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	v.offset_left = 20.0
	v.offset_right = -20.0
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	v.add_theme_constant_override("separation", 10)
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var t := Tema.etiqueta(nombre, 20, Tema.ORO, true)
	t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var d := Tema.etiqueta(descripcion, 14, Tema.TEXTO_SUAVE)
	d.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	d.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	v.add_child(t)
	v.add_child(d)
	b.add_child(v)
	b.pressed.connect(_elegir.bind(k))
	return b


func _elegir(k: String) -> void:
	if k == "existente":
		_lista_partidos()
	else:
		paso_personaje(k, {})


func paso_personaje(k: String, base: Dictionary) -> void:
	## V3-20: paso «Tu personaje» antes del test y la identidad; Volver (o Atrás) regresa a las tarjetas.
	if not datos["leyes"].has("personaje"):
		elegida.emit(k, base)
		return
	for h in _col.get_children():
		h.queue_free()
	var p := PasoPersonaje.crear(datos["leyes"], EscenarioModos.nombre_en(FlujoEscenarios.elegido))  # «Jugar como» con nombre: no se pide otro
	p.listo.connect(func(pj: Dictionary) -> void:
		personaje = pj
		elegida.emit(k, base))
	p.volver.connect(_tarjetas)
	_col.add_child(p)


func _lista_partidos() -> void:
	for h in _col.get_children():
		h.queue_free()
	_col.add_child(Tema.etiqueta("Elige tu partido", 22, Tema.TEXTO, true))
	var rot := "Partidos del escenario. Toca uno para ver qué ofrece y qué pide." if Escenario.hay(FlujoEscenarios.elegido) else "Partidos ficticios, con cifras ilustrativas. Toca uno para ver qué ofrece y qué pide."
	var l_rot := Tema.etiqueta(rot, 11, Tema.TEXTO_SUAVE)
	l_rot.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_col.add_child(l_rot)
	var sc := ScrollContainer.new()
	sc.size_flags_vertical = Control.SIZE_EXPAND_FILL
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	var lista := VBoxContainer.new()
	lista.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	lista.add_theme_constant_override("separation", 8)
	sc.add_child(lista)
	_col.add_child(sc)
	var rival := Escenario._s(EscenarioModos.rival(FlujoEscenarios.elegido).get("partido"))  # §FD: el partido del presidente real es el de tu rival
	for p in datos["coalicion"]:
		if String(p["id"]) == rival:
			continue
		var b := Tema.boton("%s · %s\n%s" % [p["sigla"], Idioma.t(String(p["nombre"])), Idioma.t(String(p["alias_bloque"]))], Tema.PANEL, Tema.TEXTO, 13, 60)
		Tema.estilo_tarjeta(b)
		if str(p.get("color", "")).begins_with("#") and Color.html_is_valid(str(p["color"])):  # §FD: el color que le dio el escenario
			b.add_theme_stylebox_override("normal", Tema.caja(Color("#123A58"), 16, Color(str(p["color"])), 3))
		b.name = "Partido_%s" % String(p["id"])
		b.accessibility_description = Idioma.t("Abre la ficha del partido: qué ofrece y qué pide.")
		b.pressed.connect(_ficha.bind(p))  # §R11: primero la ficha; desde ella se entra
		lista.add_child(b)
	Movimiento.escalonar(_col, 0.0, 0.05)
	Movimiento.escalonar(lista, 0.12, 0.03, 12)
	var volver := Tema.boton("Volver", Tema.OCEANO.lightened(0.14), Tema.TEXTO, 14, 48)
	volver.pressed.connect(_tarjetas)
	_col.add_child(volver)


func _ficha(p: Dictionary) -> void:
	## §R11: ficha del partido antes de entrar; «Entrar» sigue a «Tu personaje», «Volver a la lista» regresa.
	for h in _col.get_children():
		h.queue_free()
	_col.add_child(Tema.etiqueta(tr("Antes de entrar"), 22, Tema.TEXTO, true))
	var sc := ScrollContainer.new()
	sc.size_flags_vertical = Control.SIZE_EXPAND_FILL
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	var f := FichaPartido.crear(p, datos)
	f.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sc.add_child(f)
	_col.add_child(sc)
	var entrar := Tema.boton(tr("Entrar a %s") % String(p.get("sigla", "")), Tema.ORO, Tema.TINTA, 15, 52)
	entrar.name = "EntrarPartido"
	entrar.pressed.connect(paso_personaje.bind("existente", p))
	_col.add_child(entrar)
	var volver := Tema.boton(tr("Volver a la lista"), Tema.OCEANO.lightened(0.14), Tema.TEXTO, 14, 48)
	volver.name = "VolverLista"
	volver.pressed.connect(_lista_partidos)
	_col.add_child(volver)
	Movimiento.escalonar(_col, 0.0, 0.05)
	entrar.grab_focus.call_deferred()  # teclado: Enter entra, Tab llega a Volver
