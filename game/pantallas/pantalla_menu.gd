class_name PantallaMenu
extends Control

signal nueva
signal continuar
signal repetir
signal desafio(partido: Dictionary, semilla: int)  # desafío de la semana (idea 8 del dueño)
signal muestra  # Fondo Audiovisual, punto 2: partida de muestra en el año 3 (PartidaMuestra)

var hay_guardado: bool = false
var respaldo: Dictionary = {}  # #244: RespaldoGuardado.ofrecer(): el guardado está dañado y hay un respaldo sano
var hay_ultima: bool = false  # hay una configuración previa (partido, afiliación y dificultad) para repetir
var aviso: String = ""  # mensaje para el jugador (p. ej. guardado descartado)
var datos: Dictionary = {}
var _creditos: PanelContainer


func _ready() -> void:
	## Dirección visual v4 (lienzo de Claude Design, artboard «Menú principal»): insignia, cinta tricolor,
	## motas de ambiente, botón principal con halo y secundarios en grilla. Mismos textos y acciones que antes.
	add_child(Tema.fondo_hero("politica", 0.78, 0.22, ArtePropio.pantalla("menu", "res://game/arte/marca/portada.jpg")))  # portada nueva (vector plano); si falta, usa la de la categoría
	add_child(Particulas.new())
	var col := VBoxContainer.new()
	col.set_anchors_preset(Control.PRESET_FULL_RECT)
	col.offset_left = 24
	col.offset_right = -24
	if Disposicion.activa():  # horizontal: título y botones en una columna a la izquierda y la portada a la vista a la derecha
		col.anchor_right = 0.0
		col.offset_left = 64.0
		col.offset_right = 64.0 + 520.0
	col.offset_top = Tema.margen_superior(28.0) if Tema.pantalla_baja() else 84.0  # teléfono bajo con letra grande: el pie legal no cabía
	col.offset_bottom = -40
	col.add_theme_constant_override("separation", 6 if Tema.pantalla_baja() else 12)  # 360×640 con letra ×1,5: el aviso legal se salía del lienzo
	add_child(col)
	var marca := HBoxContainer.new()
	marca.add_theme_constant_override("separation", 10)
	marca.add_child(Barras.insignia())
	var sup := Tema.etiqueta_corta("SIMULADOR POLÍTICO POR TURNOS", 11, Tema.ORO, true)
	sup.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	marca.add_child(sup)
	var ver := VersionJuego.etiqueta()  # Fondo Audiovisual, punto 1: versión a la vista en la pantalla de inicio (arriba: nunca queda fuera del lienzo)
	ver.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	ver.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	ver.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	marca.add_child(ver)
	col.add_child(marca)
	col.add_child(Tema.etiqueta_corta("Mis Años\nen La Moneda", 46, Tema.TEXTO, true))  # 46 pt: no necesita crecer con «Texto grande»
	col.add_child(_cinta())
	col.add_child(Tema.etiqueta("Funda tu partido, gana la elección y gobierna cuatro años, una semana por turno.", 14, Tema.TEXTO_SUAVE))
	var esp := Control.new()
	esp.size_flags_vertical = Control.SIZE_EXPAND_FILL
	col.add_child(esp)
	if aviso != "":
		var av := PanelContainer.new()
		av.add_theme_stylebox_override("panel", Tema.caja(Color("#FBEFD2"), 12, Tema.ORO, 2))
		av.add_child(Tema.etiqueta(aviso, 12, Tema.TINTA, false, 600))
		col.add_child(av)
	var n := Barras.boton_jugar()
	n.text = "Nueva partida"
	n.pressed.connect(func() -> void: nueva.emit())
	col.add_child(n)
	if hay_guardado and not respaldo.is_empty():  # #244: en vez de «Continuar», la opción manual de restaurar el respaldo
		col.add_child(Tema.etiqueta("Tu último guardado está dañado. Hay un respaldo del guardado anterior: puedes seguir desde ahí.", 12, Tema.CREMA))
		var rr := Tema.boton("Restaurar respaldo", Tema.ORO, Tema.TINTA, 15, 50)
		rr.name = "RestaurarRespaldo"
		rr.pressed.connect(func() -> void:
			RespaldoGuardado.restaurar(respaldo)
			continuar.emit())
		col.add_child(rr)
	elif hay_guardado:
		var c := Tema.boton("Continuar partida", Tema.PANEL, Tema.CREMA, 15, 50)
		for e in ["normal", "hover"]:
			c.add_theme_stylebox_override(e, Tema.caja_degradada(Color("#1B4F78") if e == "normal" else Color("#22608F"), Color("#0F2F4A"), 25, Color("#4C84AE"), 2))
		c.pressed.connect(func() -> void: continuar.emit())
		col.add_child(c)
	var rp := Tema.boton_secundario(tr("Partida rápida (como la última vez)") if hay_ultima else tr("Partida rápida"))
	rp.pressed.connect(func() -> void: repetir.emit())
	rp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var fila_rp := HBoxContainer.new()  # «Colección» (finales y logros, mejora 3 del estudio de mercado) junto a la partida rápida: no agrega una fila
	fila_rp.add_theme_constant_override("separation", 8)
	fila_rp.add_child(rp)
	var colec := Tema.boton_secundario("Colección", Tema.ORO)
	colec.name = "Coleccion"
	colec.pressed.connect(func() -> void: add_child(GaleriaFinales.crear(datos["leyes"])))
	fila_rp.add_child(colec)
	col.add_child(fila_rp)
	var ds := Tema.boton_secundario(Idioma.t("Desafío de la semana"), Tema.ORO)  # idea 8 del dueño: mismas condiciones para todos esta semana
	ds.name = "DesafioSemana"
	ds.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	ds.pressed.connect(func() -> void:
		var pd := PantallaDesafio.new()
		pd.datos = datos
		pd.hay_guardado = hay_guardado
		pd.jugar.connect(func(p: Dictionary, s: int) -> void: desafio.emit(p, s))
		add_child(pd))
	col.add_child(ds)
	if PartidaMuestra.disponible():  # Fondo Audiovisual, punto 2: el jurado ve el año 3 sin jugar 130 semanas; no toca la partida del jugador
		var pm := Tema.boton_secundario(tr("Partida de muestra (año 3)"), Tema.CREMA)
		pm.name = "PartidaMuestra"
		pm.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		pm.pressed.connect(func() -> void: muestra.emit())
		col.add_child(pm)
	var grilla := GridContainer.new()
	grilla.columns = 2
	grilla.add_theme_constant_override("h_separation", 8)
	grilla.add_theme_constant_override("v_separation", 8)
	var acciones := [
		[tr("Cartera de proyectos"), Tema.CREMA, func() -> void: add_child(PantallaCartera.crear(datos))],
		[tr("Informe de prueba"), Tema.TEXTO_SUAVE, func() -> void: add_child(PantallaInforme.crear())],
		[tr("Ajustes"), Tema.TEXTO_SUAVE, func() -> void: add_child(PantallaAjustes.new())],
		[tr("Créditos"), Tema.TEXTO_SUAVE, _mostrar_creditos],
	]
	if ModoCaptura.activo:  # Fondo Audiovisual, punto 3: el video no muestra herramientas de prueba
		acciones = acciones.filter(func(a: Array) -> bool: return String(a[0]) != tr("Informe de prueba"))
	for a in acciones:
		var b := Tema.boton_secundario(String(a[0]), a[1])
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.pressed.connect(a[2])
		grilla.add_child(b)
	col.add_child(grilla)
	col.add_child(Tema.etiqueta("Obra de ficción satírica: los políticos reales aparecen solo con alias y retratos recreados; los demás personajes son ficticios y las cifras, ilustrativas.", 10, Tema.TEXTO_SUAVE))
	Movimiento.escalonar(col, 0.05, 0.045)
	Movimiento.halo(n)
	PrimeraVez.bienvenida(self, func() -> void: nueva.emit())  # #84: primera apertura: la asistente saluda y dice la meta


func _cinta() -> Control:
	## Cinta tricolor bajo el título (rojo, crema y panel, con filo dorado): la banda presidencial en la paleta congelada.
	var c := Control.new()
	c.custom_minimum_size = Vector2(150, 6)
	c.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	c.set_meta("avance", 0.0 if Movimiento.activo() else 1.0)
	c.draw.connect(func() -> void:
		var w := 150.0 * float(c.get_meta("avance"))
		c.draw_rect(Rect2(-1, -1, w + 2, 8), Tema.ORO)
		for i in range(3):
			var x0 := 50.0 * i
			if x0 < w:
				c.draw_rect(Rect2(x0, 0, minf(50.0, w - x0), 6), [Tema.ROJO, Tema.CREMA, Tema.PANEL][i]))
	if Movimiento.activo():
		c.create_tween().tween_method(func(t: float) -> void:
			c.set_meta("avance", t)
			c.queue_redraw(), 0.0, 1.0, 0.6).set_delay(0.25).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	return c


func _mostrar_creditos() -> void:
	if _creditos != null:
		_creditos.queue_free()
		_creditos = null
		return
	_creditos = PanelContainer.new()  # P4: hoja inferior que deja visible el título del juego
	var sb := Tema.caja(Tema.PANEL, 20, Color("#2A6290"), 1)
	sb.shadow_color = Color(0, 0, 0, 0.5)
	sb.shadow_size = 18
	sb.content_margin_left = 18
	sb.content_margin_right = 18
	sb.content_margin_top = 16
	sb.content_margin_bottom = 16
	_creditos.add_theme_stylebox_override("panel", sb)
	_creditos.set_anchors_preset(Control.PRESET_FULL_RECT)
	var arriba := 330.0
	if Disposicion.activa():  # escritorio: la hoja ocupa la zona derecha y deja visibles el título y los botones del menú
		arriba = 40.0
		_creditos.offset_left = 580.0
		_creditos.offset_right = -32.0
		_creditos.offset_bottom = -40.0
	else:
		_creditos.offset_left = Disposicion.lado(12.0, 900.0)
		_creditos.offset_right = -Disposicion.lado(12.0, 900.0)
		_creditos.offset_bottom = -12
	_creditos.offset_top = arriba
	_creditos.set_meta("atras", _mostrar_creditos)  # botón Atrás de Android: cierra los créditos
	add_child(_creditos)
	if Movimiento.activo():
		_creditos.position.y += 520.0
		_creditos.create_tween().tween_property(_creditos, "position:y", arriba, 0.34).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 8)
	_creditos.add_child(v)
	v.add_child(Tema.etiqueta("Créditos y atribuciones", 18, Tema.ORO, true))
	var txt := tr("Aviso: obra de ficción satírica. Los políticos reales aparecen solo con alias satíricos y retratos recreados (caricaturas, nunca fotos). Ministros, asesores, partidos y demás personajes de pantalla son ficticios. Las cifras marcadas como ilustrativas no son datos oficiales; las fechas y reglas reales citan su fuente (Servel, Constitución, SECTRA). Dentro de la partida estos rótulos van como notas al pie.\n\n") \
		+ tr("Mapa de regiones: GeoJSON público simplificado (ver docs/DATOS.md).\n") \
		+ tr("Calles, Metro, río y parques de Gran Santiago: © colaboradores de OpenStreetMap (ODbL), extracto de BBBike. Relieve: teselas públicas de elevación (Terrarium).\n") \
		+ tr("Líneas 7, 8 y 9 del Metro: trazado de OpenStreetMap; colores de es.wikipedia y Wikidata (sin confirmar por Metro S.A.). Estaciones de las líneas en operación cotejadas con el GTFS de la Red Metropolitana (DTPM).\n") \
		+ tr("Mapa de Sudamérica: Natural Earth (dominio público), simplificado; mapa ilustrativo que no define límites ni reclamos. Relaciones entre países: cifras ilustrativas.\n") \
		+ tr("Ilustraciones de cartas generadas con IA (Gemini y Canva) para este proyecto.\n") \
		+ tr("Tipografías: Space Grotesk e Inter (SIL OFL 1.1).\n") \
		+ tr("Música y efectos de sonido: sintetizados para este proyecto (tools/audio), sin muestras de terceros.\n") \
		+ tr("Motor: Godot Engine (MIT).\n") \
		+ tr("Cifras marcadas como ilustrativas no representan datos oficiales.")
	var sc := ScrollContainer.new()
	sc.size_flags_vertical = Control.SIZE_EXPAND_FILL
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	var lbl := Tema.etiqueta(txt, 12, Tema.TEXTO)
	lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sc.add_child(lbl)
	v.add_child(sc)
	var cerrar := Tema.boton("Cerrar", Tema.ROJO, Tema.TEXTO, 14, 48)
	cerrar.pressed.connect(_mostrar_creditos)
	v.add_child(cerrar)
