class_name PanelNacionCompleto
extends RefCounted
## Pantalla "Chile por regiones" completa: mapa con lista, banner del evento y botón central para avanzar el turno.

const RUTA_VECINOS := "res://data/vecinos.json"
const RUTA_SUDAMERICA := "res://data/geo/sudamerica.json"
const VISTAS := ["chile", "continente", "redes", "campana", "mundo"]  # claves de las migas (#17), en el orden de la fila
const ALTO_MAPA := 240.0  # mínimo de los mapas de Chile y del continente: con más, en teléfono bajo o ventana de 720 el renglón del evento quedaba cortado
const RELLENO_ANGOSTO := 6.0  # a los lados de cada botón cuando la fila tiene cinco (campaña)
const ALTO_FILA := 48.0  # alto de los botones de la fila Chile/Continente/Redes/Campaña/Mundo (lista de bots #41); lo fija tests/test_fila_nacion_48px.gd

# Pendiente rápida #27: los dos JSON del continente se leen y parsean una sola vez por sesión (solo lectura: nadie los modifica).
static var _vecinos: Dictionary = {}
static var _sudamerica: Dictionary = {}
static var _lecturas: int = 0


static func datos_vecinos() -> Dictionary:
	## Países vecinos y potencias; la primera llamada lee el archivo, las siguientes devuelven el mismo diccionario.
	if _vecinos.is_empty():
		_vecinos = Datos.leer_json(RUTA_VECINOS)
		_lecturas += 1
	return _vecinos


static func datos_sudamerica() -> Dictionary:
	## Contornos de Sudamérica; la primera llamada lee el archivo, las siguientes devuelven el mismo diccionario.
	if _sudamerica.is_empty():
		_sudamerica = Datos.leer_json(RUTA_SUDAMERICA)
		_lecturas += 1
	return _sudamerica


static func lecturas_disco() -> int:
	## Cuántas veces se leyó un JSON del continente desde el disco (para las pruebas: no debe crecer al reabrir Nación).
	return _lecturas


static func crear(motor: MotorTurno, geo: Dictionary, regiones: Array, texto_evento: String, _al_avanzar: Callable, al_cambiar: Callable = Callable(), vista_inicial: int = 0) -> Control:
	## vista_inicial: 0 Chile, 1 Continente, 2 Redes, 3 Campaña, 4 Mundo (el acceso directo del mapa abre Mundo, issue #100).
	var pn := PanelNacion.new()
	pn.size_flags_vertical = Control.SIZE_EXPAND_FILL
	pn.custom_minimum_size = Vector2(0, ALTO_MAPA)  # crece con EXPAND hasta llenar la pantalla
	var vn := VBoxContainer.new()
	vn.add_theme_constant_override("separation", 8)
	var migas := Migas.crear([["nacion", Idioma.t("Nación")]])  # #17: «Nación › Continente › Perú»
	vn.set_meta("migas", migas)
	var mm := MarginContainer.new()
	mm.add_theme_constant_override("margin_left", 16)
	mm.add_theme_constant_override("margin_right", 16)
	mm.add_theme_constant_override("margin_top", 4)
	mm.visible = not (Tema.pantalla_baja() and Ajustes.escala_texto() > 1.2)  # teléfono bajo con letra muy grande: el renglón es para el evento
	mm.add_child(migas)
	vn.add_child(mm)
	vn.add_child(_selector(pn, motor, al_cambiar, regiones, vista_inicial))
	var banner := PanelContainer.new()
	banner.add_theme_stylebox_override("panel", Tema.caja(Color("#12395A"), 12, Color("#2B5D86"), 1))
	var lin_ev := Tema.etiqueta(texto_evento, 12, Tema.TEXTO)
	lin_ev.offset_right = 0.0  # sin ancho previo (Tema.etiqueta): si cambia de una a dos líneas, el mapa se acomoda y se pinta dos veces
	lin_ev.max_lines_visible = 2  # un título de consecuencia largo con letra ×1,5 no empuja el panel fuera de la pantalla
	lin_ev.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	banner.add_child(lin_ev)
	var mb := MarginContainer.new()
	mb.name = "EventoNacion"
	mb.add_theme_constant_override("margin_left", 12)
	mb.add_theme_constant_override("margin_right", 12)
	mb.add_child(banner)
	vn.add_child(mb)
	var obras_n: Dictionary = {}
	for o in motor.estado.obras_en_curso:
		obras_n[o["region"]] = int(obras_n.get(o["region"], 0)) + 1
	pn.configurar(geo, regiones, motor.estado.aprobacion_regional, obras_n, ObrasVista.avance_por_region(motor.estado))
	TerritorioEpoca.aplicar(pn._mapa, motor)  # R2: territorio de la época
	return vn


static func _selector(pn: PanelNacion, motor: MotorTurno, al_cambiar: Callable, regiones: Array, vista_inicial: int = 0) -> Control:
	## PR-06c: «Chile» (regiones) o «Continente» (Sudamérica con relaciones); §CR: «Redes» (el muro de la semana); §CV: «Campaña» (spot y terreno).
	var caja := VBoxContainer.new()
	caja.size_flags_vertical = Control.SIZE_EXPAND_FILL
	var fila := HBoxContainer.new()
	fila.add_theme_constant_override("separation", 8)  # ya al límite de 390 px: más separación saca «Mundo» de la pantalla (test_tactil)
	var b_chile := Tema.boton("Chile", Tema.ORO, Tema.TINTA, 13, ALTO_FILA)
	var b_cont := Tema.boton("Continente", Tema.PANEL, Tema.TEXTO, 13, ALTO_FILA)
	var b_redes := Tema.boton("Redes", Tema.PANEL, Tema.TEXTO, 13, ALTO_FILA)
	b_redes.name = "BotonRedes"
	b_redes.visible = motor.redes.activa() and Desbloqueos.visible(motor, "redes")
	b_cont.visible = Desbloqueos.visible(motor, "continente")  # §DV: entrada gradual
	var b_camp := Tema.boton("Campaña", Tema.PANEL, Tema.TEXTO, 13, ALTO_FILA)
	b_camp.name = "BotonCampana"
	b_camp.visible = motor.estado.etapa == "campana"
	var b_mundo := Tema.boton("Mundo", Tema.PANEL, Tema.TEXTO, 13, ALTO_FILA)  # §CX; desde el issue #100 también se ve en campaña (antes lo reemplazaba «Campaña»)
	b_mundo.name = "BotonMundo"
	b_mundo.visible = Desbloqueos.visible(motor, "mundo")
	var una_linea := false
	if b_camp.visible:  # cinco botones en 390 px: letra un punto menor para que «Continente» no se corte
		var total := 32.0  # las cuatro separaciones
		for b: Button in [b_chile, b_cont, b_redes, b_camp, b_mundo]:
			total += _entero(b.text)
		una_linea = total <= Disposicion.lienzo().x - 24.0
		for b in [b_chile, b_cont, b_redes, b_camp, b_mundo]:
			_apretar(b, una_linea)
	for b in [b_chile, b_cont, b_redes, b_camp, b_mundo]:
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		fila.add_child(b)
	var cont := MapaContinente.new()
	cont.size_flags_vertical = Control.SIZE_EXPAND_FILL
	cont.custom_minimum_size = Vector2(0, ALTO_MAPA)
	cont.visible = false
	var vec: Dictionary = datos_vecinos()
	var preparar_cont := func(_c: Variant = null) -> void:  # oculto al abrir: se prepara en el cuadro siguiente (o al tocar Continente)
		if cont.has_meta("listo"):
			return
		cont.set_meta("listo", true)
		for iso in vec["paises"].keys():
			cont.relaciones[iso] = motor.eventos.relacion_exterior(String(iso), float(vec["paises"][iso]["relacion"]))
		var gestiones: Dictionary = motor.eventos.gestiones_exteriores()  # PR-06: pines de la política exterior
		for iso in gestiones.keys():
			var g: Array = gestiones[iso]
			cont.pines[iso] = Idioma.t("%s (semana %d)") % [String(g[-1]["titulo"]), int(g[-1]["turno"])]
		for iso in motor.mod.exterior.vecinos():  # tensiones con los vecinos (15-dic-2026): anillo de alerta en el mapa
			cont.tensiones[iso] = motor.mod.exterior.tension(String(iso))
		cont.cargar(datos_sudamerica(), vec)
		if Disposicion.activa():  # escritorio: el mapa más la columna de leyenda, potencias y vecinos (antes la mitad derecha quedaba vacía)
			cont.poner_lateral(LateralContinente.crear(cont, vec), roundf(Disposicion.lienzo().x * LateralContinente.FRACCION))
	Diferido.luego(cont, preparar_cont)
	var info := Tema.etiqueta(Idioma.t("Toca un país para ver su relación con Chile. Los alfileres marcan tus gestiones exteriores y el signo «!», tensión alta con un vecino."), 11, Tema.TEXTO_SUAVE)
	info.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	info.visible = false
	var fichas := FichasExteriores.crear(motor)  # §EE «3 a»: cartas exteriores de la mano, para soltarlas sobre un país
	var con_fichas := fichas.visible
	cont.poner_fichas(fichas)  # dentro del mapa: el selector conserva sus 7 hijos
	if con_fichas:
		info.text += Idioma.t(" Arrastra una carta exterior sobre un país para jugarla ahí.")
	cont.acepta_cartas = true
	cont.carta_soltada.connect(_soltar_exterior.bind(motor, cont, fichas, info, vec, al_cambiar))  # señal: se desconecta sola al liberar el mapa
	cont.pais_tocado.connect(func(iso: String) -> void:
		var d: Dictionary = vec["paises"].get(iso, {})
		info.text = Idioma.t("%s · relación %d/100 · %s%s%s") % [_geo_nombre(cont, iso), roundi(float(cont.relaciones.get(iso, d.get("relacion", 0)))), Idioma.t(String(d.get("tema", ""))),
				(Idioma.t(" · Tu gestión: ") + String(cont.pines[iso])) if cont.pines.has(iso) else "", _texto_tension(motor, iso)]
		Migas.avisar(caja, "continente", [["pais", _geo_nombre(cont, iso)]]))
	# Redes, Campaña y Mundo se arman al mostrarlos por primera vez (antes se armaban los tres, ocultos, en cada apertura):
	# hasta entonces su lugar lo guarda un Control vacío, así el selector conserva sus 7 hijos.
	var vistas: Array = [null, null, Control.new(), Control.new(), Control.new()]
	var armar := [Callable(), Callable(), func() -> Control: return PanelPrensa.crear_vista(motor, al_cambiar),  # Muro, y en gobierno también Prensa y Encuestas
			func() -> Control: return PanelCampana.crear(motor, regiones, al_cambiar) if b_camp.visible else Control.new(),
			func() -> Control: return PanelMundo.crear(motor, al_cambiar)]
	for k in range(2, 5):
		(vistas[k] as Control).visible = false
	var botones := [b_chile, b_cont, b_redes, b_camp, b_mundo]
	var mostrar := func(vista: int) -> void:  # 0 Chile, 1 Continente, 2 Redes, 3 Campaña, 4 Mundo
		Migas.avisar(caja, "nacion", [[VISTAS[vista], (botones[vista] as Button).text]])  # #17: antes de armar la vista, que dice lo suyo después
		UltimoPanel.anotar_vista(vista)  # #20: la vista de Nación también se recuerda entre sesiones
		if vista == 1:
			preparar_cont.call()
		if vista >= 2 and not (vistas[vista] as Control).has_meta("armada"):
			var vieja: Control = vistas[vista]
			var nueva: Control = armar[vista].call()
			nueva.set_meta("armada", true)
			caja.add_child(nueva)
			caja.move_child(nueva, vieja.get_index())
			vieja.queue_free()
			caja.remove_child(vieja)
			vistas[vista] = nueva
		pn.visible = vista == 0
		cont.visible = vista == 1
		info.visible = vista == 1
		for k in range(2, 5):
			(vistas[k] as Control).visible = vista == k
		PrimeraVez.panel(caja, ["", "nacion_continente", "nacion_redes", "nacion_campana", "nacion_mundo"][vista])  # #81: ayuda de primera vez
		for k in range(botones.size()):
			Tema.colorear(botones[k], Tema.ORO if k == vista else Tema.PANEL, Tema.TINTA if k == vista else Tema.TEXTO)
			if b_camp.visible:
				_apretar(botones[k], una_linea)
	b_chile.pressed.connect(mostrar.bind(0))
	b_cont.pressed.connect(mostrar.bind(1))
	b_redes.pressed.connect(mostrar.bind(2))
	b_camp.pressed.connect(mostrar.bind(3))
	b_mundo.pressed.connect(mostrar.bind(4))
	caja.add_child(fila)
	caja.add_child(pn)
	caja.add_child(cont)
	caja.add_child(info)
	for k in range(2, 5):
		caja.add_child(vistas[k])
	if vista_inicial > 0 and vista_inicial < botones.size() and (botones[vista_inicial] as Control).visible:
		mostrar.call(vista_inicial)
	else:
		Migas.avisar(caja, "nacion", [["chile", Idioma.t("Chile")]])
	return caja


static func _entero(texto: String) -> float:
	## Ancho del botón con su nombre en una sola línea.
	return Tema.fuente_titulo().get_string_size(Idioma.t(texto), HORIZONTAL_ALIGNMENT_LEFT, -1, 12).x + 2.0 * RELLENO_ANGOSTO + 2.0


static func _apretar(b: Button, una_linea: bool) -> void:
	## Con cinco botones, letra fija de 12 y menos relleno a los lados: «Continente» y «Social media» caben enteros en el teléfono; si no hay
	## sitio en una línea, el nombre pasa a dos (entre palabras), y el que tiene el texto más largo recibe más ancho.
	b.add_theme_font_size_override("font_size", 12)
	for e: String in EstiloBoton.ESTADOS + ["hover_pressed"]:
		var caja := b.get_theme_stylebox(e).duplicate() as StyleBox  # las cajas se comparten entre botones: se copia
		caja.content_margin_left = RELLENO_ANGOSTO
		caja.content_margin_right = RELLENO_ANGOSTO
		b.add_theme_stylebox_override(e, caja)
	b.autowrap_mode = TextServer.AUTOWRAP_OFF if una_linea else TextServer.AUTOWRAP_WORD
	Tema.ancho_palabras(b, b.text, Tema.fuente_titulo(), 12)
	b.size_flags_stretch_ratio = _entero(b.text)


static func _texto_tension(motor: MotorTurno, iso: String) -> String:
	## « · Tensión 62/100 (Tensión) con …, presidente …» para los vecinos con tensión (vacío para los demás).
	var ex := motor.mod.exterior
	if ex.cfg().is_empty() or not ex.vecinos().has(iso):
		return ""
	var l := ex.lider(iso)
	return Idioma.t(" · Tensión %d/100 (%s) · %s: %s. Ver Mundo › Vecinos.") % [roundi(ex.tension(iso)), Idioma.t(String(ex.cfg()["textos"]["niveles"][ex.nivel(iso)])), Idioma.t(String(l["cargo"])), String(l["nombre"])]


static func _geo_nombre(cont: MapaContinente, iso: String) -> String:
	return LateralContinente.nombre(cont, iso)


static func _soltar_exterior(idx: int, iso: String, motor: MotorTurno, cont: MapaContinente, fichas: FichasExteriores, info: Label, vec: Dictionary, al_cambiar: Callable) -> void:
	## §EE «3 a»: carta exterior soltada sobre un país del mapa: se juega ahí y se repinta el mapa.
	var r := motor.mod.mundo.jugar_exterior(idx, iso)
	if bool(r.get("ok", false)):
		cont.relaciones[iso] = motor.eventos.relacion_exterior(iso, float(vec["paises"].get(iso, {}).get("relacion", 50.0)))
		var g: Array = motor.eventos.gestiones_exteriores().get(iso, [])
		if not g.is_empty():
			cont.pines[iso] = Idioma.t("%s (semana %d)") % [String(g[-1]["titulo"]), int(g[-1]["turno"])]
		cont.queue_redraw()
		fichas.pintar(motor)
		cont.margen_sup = 50.0 if fichas.visible else 0.0
		info.text = Idioma.t("Jugaste la carta sobre %s: relación %d/100.") % [_geo_nombre(cont, iso), roundi(float(cont.relaciones[iso]))]
		al_cambiar.call(info.text)
	else:
		info.text = Razones.texto(r)
