class_name PantallaMenu
extends Control

signal nueva
signal continuar
signal repetir
signal desafio(partido: Dictionary, semilla: int)  # desafío de la semana (idea 8 del dueño) y modo historia (ronda 13): partido escrito y semilla fija
signal gobernar  # R2-interfaz: «Saltar al gobierno», partida que empieza en la semana 1 de gobierno (InicioRapido)
signal muestra  # Fondo Audiovisual, punto 2: partida de muestra en el año 3 (PartidaMuestra)

var hay_guardado: bool = false
var respaldo: Dictionary = {}  # #244: RespaldoGuardado.ofrecer(): el guardado está dañado y hay un respaldo sano
var hay_ultima: bool = false  # hay una configuración previa (partido, afiliación y dificultad) para repetir
var aviso: String = ""  # mensaje para el jugador (p. ej. guardado descartado)
var datos: Dictionary = {}
var _creditos: PanelContainer

## Aviso de ficción del menú (ronda 9, punto 8; en inglés por game/i18n/en.po). Empieza como lo busca tests/test_avisos_legales.gd.
const AVISO_FICCION := "Obra de ficción satírica: los nombres parodiados no representan dichos ni hechos reales de nadie; los demás personajes son ficticios y las cifras, ilustrativas."


func _ready() -> void:
	## Dirección visual v4 (lienzo de Claude Design, artboard «Menú principal»): insignia, cinta tricolor,
	## motas de ambiente, botón principal con halo y secundarios en grilla. Mismos textos y acciones que antes.
	var fondo := Tema.fondo_hero("politica", 0.78, 0.22, ArtePropio.pantalla("menu", "res://game/arte/marca/portada.jpg"))  # portada nueva (vector plano); si falta, usa la de la categoría
	add_child(fondo)
	if fondo.has_node("Ilustracion"):
		ActosFin.acercar(fondo.get_node("Ilustracion") as Control, 9.0)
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
	var ins := Barras.insignia()
	VidaIconos.insignia(ins)
	marca.add_child(ins)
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
	if not Tema.pantalla_baja():  # teléfono bajo: la fila del modo historia (ronda 13) ocupa su lugar y el aviso legal sigue a la vista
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
	EstiloBoton.con_icono(n, "star", Tema.TEXTO)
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
		EstiloBoton.degradado(c, Color("#1B4F78"), Color("#0F2F4A"), 25, Color("#4C84AE"), 2)
		EstiloBoton.con_icono(c, "play", Tema.CREMA)
		c.pressed.connect(func() -> void: continuar.emit())
		col.add_child(c)
	var mh := Tema.boton_secundario(Idioma.t("Modo historia: un año con objetivos"), Tema.ORO)  # ronda 13 («Súmalas todas»): escenarios de un año
	mh.name = "ModoHistoria"
	EstiloBoton.con_icono(mh, "building", Tema.ORO)
	mh.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	mh.pressed.connect(func() -> void:
		var ph := PantallaHistoria.new()
		ph.datos = datos
		ph.hay_guardado = hay_guardado
		ph.jugar.connect(func(p: Dictionary, s: int) -> void: desafio.emit(p, s))  # misma vía que el desafío: partido escrito y semilla fija
		add_child(ph))
	col.add_child(mh)
	var rp := Tema.boton_secundario(tr("Partida rápida (como la última)") if hay_ultima else tr("Partida rápida"))
	EstiloBoton.con_icono(rp, "bolt", Tema.CREMA)
	rp.pressed.connect(func() -> void: repetir.emit())
	rp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var fila_rp := HBoxContainer.new()  # «Enciclopedia» (cartas, épocas, glosario y la colección de finales y logros) junto a la partida rápida: no agrega una fila
	fila_rp.add_theme_constant_override("separation", 8)
	fila_rp.add_child(rp)
	var colec := Tema.boton_secundario("Enciclopedia", Tema.ORO)
	colec.name = "Enciclopedia"
	colec.pressed.connect(func() -> void: PantallaEnciclopedia.abrir(self, datos))
	fila_rp.add_child(colec)
	col.add_child(fila_rp)
	var ds := Tema.boton_secundario(Idioma.t("Desafío de la semana"), Tema.ORO)  # idea 8 del dueño: mismas condiciones para todos esta semana
	ds.name = "DesafioSemana"
	var hora_cl: Dictionary = datos.get("leyes", {}).get("desafio_semanal", {}).get("hora_chile", {}) if datos.has("leyes") else {}
	if not hora_cl.is_empty():  # v2: cuenta regresiva y racha a la vista sin abrirlo (escritorio: al pasar el puntero; lectores de pantalla)
		var rch := RankingDesafio.racha(String(DesafioSemanal.semana_de_hoy(hora_cl)["clave"]))
		ds.tooltip_text = Idioma.t("Mismo país y misma crisis para todos. Nuevo desafío en %s.") % PantallaDesafio.cuenta(DesafioSemanal.segundos_al_cambio(int(Time.get_unix_time_from_system()), hora_cl)) \
			+ ((" " + Idioma.t("Racha: %s seguidas") % Tema.cuantos(int(rch["actual"]), "semana", "semanas")) if int(rch["actual"]) > 0 else "")
	ds.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	ds.pressed.connect(func() -> void:
		var pd := PantallaDesafio.new()
		pd.datos = datos
		pd.hay_guardado = hay_guardado
		pd.jugar.connect(func(p: Dictionary, s: int) -> void: desafio.emit(p, s))
		add_child(pd))
	var fila_ds := HBoxContainer.new()  # el desafío y la partida de muestra comparten fila: el menú cabe en teléfonos bajos con letra grande
	fila_ds.add_theme_constant_override("separation", 8)
	fila_ds.add_child(ds)
	var gob := Tema.boton_secundario(tr("Saltar al gobierno"), Tema.ORO)  # R2-interfaz: sin campaña, en La Moneda desde el 11 de marzo de 2026 (InicioRapido)
	gob.name = "SaltarGobierno"
	gob.tooltip_text = tr("Empieza el 11 de marzo de 2026 en La Moneda, con un partido de centro y el gabinete por confirmar.")
	gob.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	gob.pressed.connect(func() -> void: gobernar.emit())
	fila_ds.add_child(gob)
	col.add_child(fila_ds)
	var grilla := GridContainer.new()
	grilla.columns = 3  # R2-interfaz: «Extras» pasó a esta fila para dejar sitio a «Saltar al gobierno»
	grilla.add_theme_constant_override("h_separation", 8)
	grilla.add_theme_constant_override("v_separation", 8)
	var acciones := [
		[tr("Ajustes"), Tema.TEXTO_SUAVE, func() -> void: add_child(PantallaAjustes.new())],
		[tr("Créditos"), Tema.TEXTO_SUAVE, _mostrar_creditos],
		[tr("Extras"), Tema.CREMA, func() -> void: add_child(MenuExtras.crear(MenuExtras.opciones(self, datos, PartidaMuestra.disponible(), OS.is_debug_build() and not ModoCaptura.activo)))],  # R1: muestra del año 3, cartera e informe de prueba
	]
	for a in acciones:
		var b := Tema.boton_secundario(String(a[0]), a[1])
		if String(a[0]) == tr("Extras"):
			b.name = "Extras"  # las pruebas y el recorrido lo buscan por nombre
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.pressed.connect(a[2])
		grilla.add_child(b)
	col.add_child(grilla)
	col.add_child(Tema.etiqueta(AVISO_FICCION, 10, Tema.TEXTO_SUAVE))  # siempre visible y pequeño (ronda 9, punto 8)
	if Ajustes.ofrecer_musica():
		add_child(OfertaMusica.crear())  # R2-interfaz: en Android, la primera vez, ofrece encender la música
	Movimiento.escalonar(col, 0.05, 0.045)
	Movimiento.halo(n)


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
	_creditos = Creditos.crear(_mostrar_creditos)  # P4: hoja inferior que deja visible el título del juego (equipo, aviso y terceros: ronda 9)
	add_child(_creditos)
	var arriba := _ubicar_creditos()
	if Movimiento.activo():
		_creditos.position.y += 520.0
		var tw := _creditos.create_tween()
		tw.tween_property(_creditos, "position:y", arriba, 0.34).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
		tw.finished.connect(func() -> void:
			if is_instance_valid(_creditos):
				_ubicar_creditos())  # mover la posición no debe cambiar el alto: «Cerrar» queda siempre a la vista


func _ubicar_creditos() -> float:
	## Anclas y márgenes de la hoja de créditos; devuelve su borde superior.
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
	return arriba
