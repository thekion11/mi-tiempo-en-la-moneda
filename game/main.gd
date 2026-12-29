extends Control
## Enrutador de pantallas + guardado por eventos (semilla + historial de entradas).

var RUTA_GUARDADO := Ranuras.guardado(1)  # ranura activa (Ranuras): se fija al mostrar el menú
var RUTA_RESPALDO := Ranuras.respaldo(1)  # copia del último guardado bueno: si el actual se daña, se recupera de aquí
var RUTA_CACHE := Ranuras.cache(1)  # instantánea de carga (ver sim/instantanea.gd): solo acelera continuar, el guardado sigue siendo el historial
const RUTA_ULTIMA := "user://ultima_config.json"  # último partido fundado: «Nueva partida como la última vez»

var datos: Dictionary = {}
var geo: Dictionary = {}
var motor: MotorTurno
var _pantalla: Control
var _baja_previa := false  # modo compacto con que se armó la pantalla actual (Tema.pantalla_baja)

var _huella_datos: String = ""


static func aspecto_para(ventana: Vector2i) -> Window.ContentScaleAspect:
	## Teléfonos (hasta 16:9): ancho lógico 390 y el alto que dé el teléfono (keep_width con la base de base_para: 360×640 -> 390×693).
	## Más anchos (tablet 4:3, plegable abierto): con keep_width quedarían menos de 693 de alto y no cabe la pantalla del día,
	## así que se muestra el 390×844 completo, centrado, con bandas de color océano a los lados (keep).
	if Disposicion.horizontal(ventana):  # escritorio con la ventana ancha: lienzo horizontal que se expande (Disposicion)
		return Window.CONTENT_SCALE_ASPECT_EXPAND
	if ventana.x <= 0 or ventana.y <= 0:
		return Window.CONTENT_SCALE_ASPECT_KEEP_WIDTH
	return Window.CONTENT_SCALE_ASPECT_KEEP if float(ventana.x) / float(ventana.y) > 0.565 else Window.CONTENT_SCALE_ASPECT_KEEP_WIDTH


static func base_para(ventana: Vector2i) -> Vector2i:
	## Tamaño lógico base. En un teléfono es 390 de ancho por el alto que dé su proporción (360×640 -> 390×693): con la
	## base fija de 390×844, keep_width solo crece hacia abajo, y un 16:9 (más ancho que 390:844) quedaba en 390×844
	## achicado al 82 % con bandas a los lados, con la letra bajo el mínimo. Tablet y plegable abierto: 390×844 (keep).
	if Disposicion.horizontal(ventana):
		return Disposicion.base(ventana)  # ventana chica: lienzo más pequeño, interfaz más grande
	if ventana.x <= 0 or ventana.y <= 0 or float(ventana.x) / float(ventana.y) > 0.565:
		return Vector2i(390, 844)
	return Vector2i(390, roundi(390.0 * float(ventana.y) / float(ventana.x)))


var _horiz_previa: bool = false  # el formato (Disposicion) con el que se armó el día


func _ajustar_aspecto() -> void:
	var r := get_tree().root
	if r.size.x <= 0 or r.size.y <= 0:  # ventana minimizada: no hay formato que decidir (al restaurarla vuelve a llegar el tamaño)
		return
	TransicionVista.cambio_tamano(); r.content_scale_aspect = aspecto_para(r.size)
	if DisplayServer.get_name() != "headless":  # las pruebas headless simulan cada alto con content_scale_size
		r.content_scale_size = base_para(r.size)
		var baja := Tema.pantalla_baja()
		var horiz := Disposicion.horizontal(r.size)
		if baja != _baja_previa or horiz != _horiz_previa:  # pantalla dividida, plegable o ventana de escritorio que cruza vertical/horizontal: el día se armó para otro formato
			var cruzo := horiz != _horiz_previa
			_baja_previa = baja
			_horiz_previa = horiz
			_rehacer_dia.call_deferred()
			if cruzo:
				_rehacer_otra_pantalla.call_deferred()
		_reaplicar_margen.call_deferred()


func _rehacer_dia(intento: int = 0) -> void:
	## Rearma el día si se armó para otro formato u otro alto, solo si no hay nada abierto encima (un evento o una votación no se pierden):
	## si hay algo abierto reintenta cada medio segundo (hasta 10 min) hasta poder rearmarlo.
	var dia := _pantalla as PantallaDia
	if dia == null or motor == null or (dia._horizontal == Disposicion.activa() and dia._baja == Tema.pantalla_baja()):
		return
	if not TransicionVista.abiertos(dia._capa, dia._toast):
		mostrar_dia(false)
	elif intento < 1200:  # 10 minutos: el tutorial o un evento pueden estar abiertos un buen rato
		get_tree().create_timer(0.5).timeout.connect(_rehacer_dia.bind(intento + 1))


func _rehacer_otra_pantalla() -> void:
	## El formato cambió (vertical <-> horizontal) con una pantalla distinta del día abierta: el menú y la afiliación no guardan estado y se rearman.
	if _pantalla is PantallaMenu:
		mostrar_menu()
	elif _pantalla is PantallaAfiliacion:
		mostrar_afiliacion()


func _reaplicar_margen() -> void:
	## Las pantallas a pantalla completa se centran con un margen calculado al abrirlas: se recalcula si la ventana cambia de ancho.
	if _pantalla == null or _pantalla is PantallaDia or not is_instance_valid(_pantalla):
		return
	var lado := Disposicion.margen_lateral(_pantalla, get_viewport_rect().size.x)
	_pantalla.offset_left = lado
	_pantalla.offset_right = -lado


func _ready() -> void:
	RenderingServer.set_default_clear_color(Tema.OCEANO)  # bandas laterales en tablet o plegable abierto
	if Disposicion.escritorio and DisplayServer.get_name() != "headless":
		DisplayServer.window_set_min_size(Disposicion.MINIMO_VENTANA)  # ni tan chica que no quepa la interfaz
	_ajustar_aspecto()
	get_tree().root.size_changed.connect(_ajustar_aspecto)  # el plegable cambia de tamaño al abrirse
	Ajustes.cargar()
	var faltan := Datos.ARCHIVOS.filter(func(n: String) -> bool: return not FileAccess.file_exists("res://data/%s.json" % n))
	if not faltan.is_empty():  # instalación dañada: un mensaje claro en vez de un error de script
		mostrar_error_datos(faltan)
		return
	datos = Datos.cargar_todo(); IdiomaDatos.al_cargar_datos(datos)  # inglés: títulos de las cartas generadas por plantilla
	_huella_datos = Datos.huella_rapida(datos)  # una sola vez por arranque, y en disco por versión de datos: calcularla cada vez costaría ~1-2 s en un teléfono modesto
	geo = Datos.leer_json("res://data/geo/regiones_mapa.json")
	var g := Gradient.new()
	g.colors = PackedColorArray([Color("#154F7A"), Color("#0B2236"), Color("#07182A")])
	g.offsets = PackedFloat32Array([0.0, 0.55, 1.0])
	var gt := GradientTexture2D.new()
	gt.gradient = g
	gt.fill = GradientTexture2D.FILL_RADIAL
	gt.fill_from = Vector2(0.5, 0.18)
	gt.fill_to = Vector2(0.5, 1.05)
	gt.width = 390
	gt.height = 844
	var fondo := TextureRect.new()
	fondo.texture = gt
	fondo.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	fondo.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(fondo)
	Feedback.iniciar(self); Musica.iniciar(self); Voces.iniciar(self); RitmoCuadros.iniciar(self)  # #232: 60 fps en el día y 30 en menús (teléfono)
	Metricas.iniciar(self); LogrosSteam.iniciar(self, datos["leyes"]); ModoCaptura.iniciar(self); Accesible.iniciar(self)  # §DY métricas; logros de Steam solo si existe GodotSteam; modo captura (Fondo Audiovisual); §R11 foco con teclado
	AjustesEscritorio.iniciar()  # Windows: modo de ventana y volúmenes guardados (después de crear los buses)
	if AjustesEscritorio.otra_instancia():  # dos ventanas sobre el mismo guardado se pisarían la partida
		_avisar_atras.call_deferred(tr("Ya hay otra ventana del juego abierta con este guardado. Cierra una para no perder partidas."))
	get_tree().node_added.connect(_al_agregar)  # todo botón del juego se hunde y rebota al tocarlo (Movimiento.presion)
	mostrar_menu(); ComiteMapa3D.precalentar.call_deferred(self)  # §EV: shaders del Comité 3D mientras se ve el menú
	SesionApp.al_arrancar.call_deferred(self)  # el SO mató la app en segundo plano: se vuelve a la pantalla en que estaba


func _al_agregar(n: Node) -> void:
	if n is BaseButton:
		Movimiento.presion(n); Movimiento.sobrevolar(n as BaseButton); Feedback.enganchar(n as BaseButton); Accesible.etiquetar_boton(n as BaseButton)  # toque genérico (Fondo Audiovisual, punto 5); §R11: nombre accesible del botón de ícono
		PistasEscritorio.enganchar(n as BaseButton)  # Windows: cursor de mano y pista al pasar el ratón por todo lo que se puede pulsar (§EF punto 8)


func _cambiar(p: Control) -> void:
	if _pantalla != null:
		_pantalla.queue_free(); TransicionVista.despedir(get_tree())  # se libera ya; lo que se funde es una foto de su último cuadro
	_pantalla = p
	p.set_anchors_preset(Control.PRESET_FULL_RECT)
	p.offset_bottom = -roundf(Tema.margen_inferior())  # barra de gestos de Android: ningún botón queda debajo
	var lado := Disposicion.margen_lateral(p, get_viewport_rect().size.x)  # horizontal: las pantallas de formulario se leen en una columna centrada
	p.offset_left = lado
	p.offset_right = -lado
	add_child(p)
	Movimiento.entrar_pantalla(p); Accesible.foco_inicial(p, not (p is PantallaDia))  # se funde y sube; §R11: con teclado, el foco en su primer control


func mostrar_error_datos(faltan: Array) -> void:
	## Sin datos del juego no hay partida posible: se dice qué falta y la acción viable (reinstalar).
	var fondo := ColorRect.new()
	fondo.color = Tema.OCEANO
	fondo.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(fondo)
	var col := VBoxContainer.new()
	col.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	col.offset_left = 24.0
	col.offset_right = -24.0
	col.alignment = BoxContainer.ALIGNMENT_CENTER
	col.add_theme_constant_override("separation", 14)
	fondo.add_child(col)
	col.add_child(Tema.etiqueta("No se pudieron cargar los datos del juego", 20, Tema.TEXTO, true))
	col.add_child(Tema.etiqueta(tr("Faltan archivos de la instalación (%s). Actualiza o reinstala Mis Años en La Moneda desde Google Play.") % ", ".join(faltan.map(func(n: String) -> String: return n + ".json")), 13, Tema.TEXTO_SUAVE))
	var b := Barras.boton_jugar()
	b.text = "Cerrar el juego"; b.pressed.connect(func() -> void: get_tree().quit())
	col.add_child(b)


func mostrar_menu(aviso: String = "") -> void:
	if motor != null:  # sin partida activa, cerrar o pasar a segundo plano no reescribe el guardado (borrar la partida y «Otra vez» resucitaban)
		var viejo := motor; ReporteFallo.recordar(viejo)  # un reporte de fallo hecho desde el menú incluye la última partida
		motor = null
		viejo.cerrar.call_deferred()
	Musica.etapa("inicio")  # el menú tiene tema propio (Fondo Audiovisual, punto 5)
	var m := PantallaMenu.new()
	m.aviso = aviso
	RUTA_GUARDADO = Ranuras.guardado(Ajustes.ranura); RUTA_RESPALDO = Ranuras.respaldo(Ajustes.ranura); RUTA_CACHE = Ranuras.cache(Ajustes.ranura)
	GuardadoPartida.recuperar_tmp(RUTA_GUARDADO)  # issue #109: corte entre el borrado y el renombrado en Windows
	m.hay_guardado = FileAccess.file_exists(RUTA_GUARDADO) or FlujoCarrera.hay(Ajustes.ranura)  # §R15: también una carrera desde cero en curso
	m.datos = datos; m.respaldo = RespaldoGuardado.ofrecer(RUTA_GUARDADO, RUTA_RESPALDO, _huella_datos)  # #244: guardado dañado con respaldo sano
	m.nueva.connect(mostrar_afiliacion); FlujoEscenarios.elegir(null)  # §FD: volver al menú quita el escenario elegido
	m.hay_ultima = FileAccess.file_exists(RUTA_ULTIMA)
	m.repetir.connect(_repetir_ultima); m.desafio.connect(func(p: Dictionary, s: int) -> void: _iniciar_campana(p, true, s))  # desafío de la semana: semilla fija
	m.gobernar.connect(func() -> void: _iniciar_campana(InicioRapido.partido(datos), true))  # R2-interfaz: «Saltar al gobierno» (11-mar-2026, semana 1 de gobierno)
	m.continuar.connect(continuar_guardado); m.muestra.connect(func() -> void: PartidaMuestra.abrir(self))  # Fondo Audiovisual, punto 2: muestra del año 3 en su propio archivo
	_cambiar(m)


func mostrar_afiliacion() -> void:
	var a := PantallaAfiliacion.new(); a.carrera.connect(func() -> void: FlujoCarrera.nueva(self))  # §R15: «Carrera desde cero»
	a.datos = FlujoEscenarios.datos(datos); a.escenarios.connect(func() -> void: FlujoEscenarios.abrir(self)); a.volver.connect(mostrar_menu)  # §FD, §R13
	a.elegida.connect(func(k: String, b: Dictionary) -> void: mostrar_partido(k, b, a.personaje))
	_cambiar(a)


func mostrar_partido(afiliacion: String = "propio", base: Dictionary = {}, personaje: Dictionary = {}) -> void:
	var p := PantallaPartido.new()
	p.personaje = personaje  # V3-20
	p.datos = FlujoEscenarios.datos(datos); p.afiliacion = afiliacion; p.con_recuerdo = SelectorRecuerdo.corresponde()
	p.base = base
	p.fundado.connect(_iniciar_campana)
	_cambiar(p)


func _repetir_ultima() -> void:
	## Partida rápida (1 toque): la última configuración o, si no hay, un partido por defecto; sin pasar por afiliación, test ni gabinete.
	var p: Variant = Datos.leer_json(RUTA_ULTIMA) if FileAccess.file_exists(RUTA_ULTIMA) else null
	if p is Dictionary and ValidarGuardado.partido_valido(p):  # un archivo dañado o de otra versión no llega a Partida.crear
		_iniciar_campana(p, true)
		return
	if FileAccess.file_exists(RUTA_ULTIMA):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(RUTA_ULTIMA))  # archivo dañado: se descarta
	_iniciar_campana(InicioRapido.partido_defecto(datos), true)


func _iniciar_campana(partido: Dictionary, directo: bool = false, semilla_fija: int = -1) -> void:
	## El gabinete se elige tras ganar (27-nov-2026: «la elección del gabinete es después de las elecciones»).
	CaraJugador.al_empezar(partido); partido = FlujoEscenarios.al_iniciar(partido)  # §FD: el escenario elegido viaja en el partido (guardado, replay y «como la última vez»)
	for r in [RUTA_RESPALDO, RUTA_GUARDADO, FlujoCarrera.ruta(Ajustes.ranura), FlujoCarrera.ruta(Ajustes.ranura) + ".bak"]: DirAccess.remove_absolute(ProjectSettings.globalize_path(r))  # partida nueva: ni el respaldo ni el guardado de la anterior quedan como respaldo
	var tmp := RUTA_ULTIMA + ".tmp"; var f := FileAccess.open(tmp, FileAccess.WRITE) if not (partido.has("desafio") or partido.has("historia")) else null  # como el guardado: aparte y se renombra (ni el desafío ni el modo historia son «la última configuración»)
	if f != null:
		f.store_string(JSON.stringify(RecuerdoLegado.sin(partido))); f.close()
		DirAccess.rename_absolute(ProjectSettings.globalize_path(tmp), ProjectSettings.globalize_path(RUTA_ULTIMA))
	partido = partido.duplicate(true); partido.erase("reglas"); partido["previa"] = bool(datos["leyes"].get("etapa_previa", {}).get("activo", false)) and not partido.has("historia"); partido["semana_partido"] = partido["previa"] and bool(datos["leyes"]["etapa_previa"].get("semana_partido", {}).get("activo", false))  # partida nueva: etapa previa (§DZ) con la semana del partido (§ER); el guardado lo recuerda
	var semilla := semilla_fija if semilla_fija >= 0 else int(Time.get_unix_time_from_system()) % 2000000000
	var anterior := motor
	motor = Partida.crear(datos, semilla, partido)
	Desbloqueos.nueva_partida(semilla); Estadisticas.partida_empezada(motor.estado.partido)  # §DV: entrada gradual de pestañas solo en partidas nuevas; contador anónimo (sin escenario, §FD)
	UrbanoBase.reiniciar(); VozEscrita.olvidar()  # líneas ocultas, líneas del jugador y la cuenta de frases típicas de la partida anterior no pasan a la nueva
	guardar()
	if not directo and PantallaDesarrolloPartido.corresponde(motor):  # §EP: «Arma tu partido» antes de la pantalla de juego
		var p := PantallaDesarrolloPartido.new(); p.motor = motor; p.listo.connect(func() -> void: guardar(); mostrar_dia()); _cambiar(p)
	else:
		mostrar_dia()
	if anterior != null: anterior.cerrar.call_deferred()  # libera los ciclos de referencias de la partida anterior (ya no se usa)


func mostrar_gabinete() -> void:
	## Transición presidencial: tras ganar la elección, el jugador nombra su gabinete antes de su primera semana de gobierno.
	var g := PantallaGabinete.new()
	g.motor = motor
	g.listo.connect(func() -> void:
		guardar()
		mostrar_dia())
	_cambiar(g)


func _guardado_ok(g: Variant) -> bool:
	return g is Dictionary and g.has("semilla") and g.has("entradas") and str(g.get("huella_datos", "")) == _huella_datos and ValidarGuardado.guardado_valido(g)


func continuar_guardado() -> void:
	if FlujoCarrera.continuar(self): return  # §R15: carrera desde cero en curso
	var g: Variant = Datos.leer_json(RUTA_GUARDADO)
	var recuperado := false
	if not _guardado_ok(g) and FileAccess.file_exists(RUTA_RESPALDO):  # guardado dañado: se prueba la copia del último bueno
		var b: Variant = Datos.leer_json(RUTA_RESPALDO)
		if _guardado_ok(b):
			DirAccess.rename_absolute(ProjectSettings.globalize_path(RUTA_GUARDADO), ProjectSettings.globalize_path("user://guardado_descartado.json"))
			DirAccess.copy_absolute(ProjectSettings.globalize_path(RUTA_RESPALDO), ProjectSettings.globalize_path(RUTA_GUARDADO))
			g = b
			recuperado = true
	if MigracionGuardado.continuar(self, g):  # §R9: otra versión de los datos ya no descarta la partida: se reproduce con los datos nuevos
		return
	if not (g is Dictionary) or not g.has("semilla") or not g.has("entradas") or str(g.get("huella_datos", "")) != _huella_datos:
		push_warning("Guardado dañado o incompatible con esta versión de los datos.")
		# se conserva una copia (por si sirve para diagnosticar) y se quita el original: así el botón no reaparece fallando otra vez
		DirAccess.rename_absolute(ProjectSettings.globalize_path(RUTA_GUARDADO), ProjectSettings.globalize_path("user://guardado_descartado.json"))
		mostrar_menu(tr("No se pudo continuar: el guardado estaba dañado o es de otra versión del juego. Empieza una partida nueva."))
		return
	if not ValidarGuardado.guardado_valido(g):  # misma huella de datos pero otra forma de las entradas: se descarta igual que un guardado dañado
		push_warning("Guardado con estructura inválida.")
		DirAccess.rename_absolute(ProjectSettings.globalize_path(RUTA_GUARDADO), ProjectSettings.globalize_path("user://guardado_descartado.json"))
		mostrar_menu(tr("No se pudo continuar: el guardado estaba dañado o es de otra versión del juego. Empieza una partida nueva."))
		return
	var sha := FileAccess.get_sha256(RUTA_GUARDADO)
	var snap := Instantanea.leer(FileAccess.get_file_as_bytes(RUTA_CACHE)) if FileAccess.file_exists(RUTA_CACHE) else {}
	var rapida := Instantanea.vale_para(snap, _huella_datos, sha)
	var anterior := motor
	motor = Partida.cargar(datos, g, snap, _huella_datos, sha)
	if not rapida:
		guardar_instantanea()  # el próximo arranque ya no tendrá que simular el historial
	UrbanoBase.reiniciar(); VozEscrita.olvidar()  # la cuenta de frases típicas y las líneas recientes eran de la partida anterior
	mostrar_dia()
	if anterior != null: anterior.cerrar.call_deferred()  # libera los ciclos de referencias de la partida anterior (ya no se usa)
	if _pantalla is PantallaDia:
		(_pantalla as PantallaDia).retomar_decisiones()  # una decisión que quedó abierta al cerrarse la app
	if recuperado and _pantalla is PantallaDia:
		(_pantalla as PantallaDia)._avisar("Recuperamos tu partida de hace un momento: el último guardado estaba dañado.")


func mostrar_dia(repetir_eventos: bool = true) -> void:
	if not MotorTurno.ETAPAS_JUEGO.has(motor.estado.etapa) and not motor.estado.eleccion_pendiente(int(datos["leyes"]["hemiciclo"]["semanas_campana"])):
		mostrar_fin()
		return
	if PanelGabinete.transicion_pendiente(motor):  # recién ganada la elección (también al continuar un guardado): primero el gabinete
		mostrar_gabinete()
		return
	Musica.etapa(motor.estado.etapa, Musica.es_semana_eleccion(motor.estado, int(datos["leyes"]["hemiciclo"]["semanas_campana"])))  # ítem 64
	var d := PantallaDia.new()
	d.motor = motor
	d.datos = datos
	d.geo = geo
	d.reabrir = not repetir_eventos  # rearmado por cambio de formato: no vuelve a pasar los eventos de la semana ya vistos
	d.accion_hecha.connect(func() -> void: guardar(); Particulas.revisar_legado(get_tree(), motor.estado); Musica.realce(Musica.es_semana_eleccion(motor.estado, int(datos["leyes"]["hemiciclo"]["semanas_campana"]))))  # §DT-7: serpentinas al cumplir una meta de legado
	d.terminado.connect(mostrar_fin)
	d.transicion.connect(func() -> void:
		guardar()
		mostrar_gabinete())
	_cambiar(d)


func mostrar_fin() -> void:
	guardar()
	var rf: Dictionary = motor.estado.resultado_final
	RegistroPrueba.anotar("fin", motor, _huella_datos, {"motivo": str(rf.get("motivo", motor.estado.etapa)), "puntaje": int(rf.get("puntaje", 0))})
	var f := PantallaFin.new()
	f.motor = motor
	f.datos = datos
	f.otra_vez.connect(func() -> void:
		DirAccess.remove_absolute(ProjectSettings.globalize_path(RUTA_GUARDADO))
		mostrar_menu())
	f.continuar.connect(func() -> void:  # carrera política: oposición o reelección, y vuelta a jugar
		if bool((motor.mandato.continuar_segundo_mandato() if f.segundo else motor.continuar_carrera())["ok"]):  # §EF punto 1: segundo mandato o carrera
			motor.iniciar_turno()
			UrbanoBase.reiniciar()
			guardar()
			mostrar_dia())
	f.vida_publica.connect(func() -> void: PantallaExpresidente.abrir(self))  # §R21: «Después de La Moneda»
	f.otro_cargo.connect(func() -> void: FlujoCarrera.desde_moneda(self))  # §R23: «Buscar otro cargo público»
	f.jugar_siguiente.connect(func(esc: Dictionary) -> void: DirAccess.remove_absolute(ProjectSettings.globalize_path(RUTA_GUARDADO)); FlujoEscenarios.jugar(self, esc))  # el gobierno siguiente de la época: partida nueva, como desde la lista
	f.reintentar.connect(func() -> void:
		DirAccess.remove_absolute(ProjectSettings.globalize_path(RUTA_GUARDADO))
		FlujoEscenarios.desde_partido(motor.estado.partido, datos); FlujoEscenarios.reintentar(self))  # §FD: se repite el escenario de la partida
	_cambiar(f)


func guardar() -> void:
	if motor == null:
		return
	if not GuardadoPartida.escribir(motor.estado.exportar_json(_huella_datos), RUTA_GUARDADO, RUTA_RESPALDO):  # se escribe aparte, se comprueba y se renombra
		_avisar_atras.call_deferred(tr("No se pudo guardar la partida (¿disco lleno?). Tu avance anterior sigue a salvo."))
	else:
		var ult: Array[Dictionary] = motor.estado.entradas
		if not ult.is_empty() and ["cerrar", "eleccion", "continuar"].has(String(ult.back()["tipo"])):
			guardar_instantanea(); IndicadorGuardado.mostrar(self); HistorialFiscal.anotar(motor)  # al cerrar la semana (~10 ms): continuar después no simula el historial; #243: aviso «Guardado»; R2: punto del gráfico de Hacienda
	RegistroPrueba.anotar("accion", motor, _huella_datos)


func guardar_instantanea() -> void:
	if motor == null or not FileAccess.file_exists(RUTA_GUARDADO):
		return
	var f := FileAccess.open(RUTA_CACHE, FileAccess.WRITE)
	if f != null:
		f.store_buffer(Instantanea.tomar(motor, _huella_datos, FileAccess.get_sha256(RUTA_GUARDADO)))


var _atras_ms: int = -100000  # hora del último Atrás que pidió confirmar
var _aviso_atras: Toast


func atras() -> void:
	## Botón o gesto Atrás de Android (project.godot › quit_on_go_back = false: nunca sale al primer toque).
	## Cierra lo que esté encima (vista, hoja, ficha, ajustes, créditos, tutorial, telón); un evento o una votación
	## no se salta. Con un panel del día abierto vuelve al mapa. En el día pide un segundo Atrás para ir al menú
	## (la partida se guarda), y en el menú un segundo Atrás para salir. El resto de las pantallas vuelve al menú.
	var arriba: Control = null
	for n in get_tree().root.find_children("*", "Control", true, false):
		if n.has_meta("atras") and (n as Control).is_visible_in_tree() and TransicionVista.vivo(n):  # lo que se está despidiendo no cuenta
			arriba = n  # el último en el árbol es el que se dibuja encima
	if arriba != null:
		var accion: Variant = arriba.get_meta("atras")
		if accion is Callable:
			(accion as Callable).call()
		else:
			_avisar_atras(String(accion))
		return
	if _pantalla is PantallaDia:
		var dia := _pantalla as PantallaDia
		if dia._zona_panel.visible:
			dia._abrir_panel("mapa")
		elif Disposicion.escritorio:  # Windows: Esc abre el menú de pausa (PanelPausa) en vez de pedir un segundo Atrás
			_abrir_pausa(dia)
		elif _confirmar_atras(tr("Pulsa Atrás otra vez para ir al menú. Tu partida se guarda sola.")):
			guardar()
			mostrar_menu()
	elif _pantalla is PantallaMenu:
		if _confirmar_atras(tr("Pulsa Atrás otra vez para salir del juego.")):
			get_tree().quit()
	elif _pantalla != null:
		mostrar_menu()


func _abrir_pausa(dia: PantallaDia) -> void:
	dia._capa.add_child(PanelPausa.crear(
		func(raiz: Control) -> void: raiz.add_child(PantallaAjustes.new()),  # Opciones: Ajustes encima de la pausa
		func(raiz: Control) -> void: raiz.add_child(FichaPersonaje.crear(motor, dia._toast.mostrar, func() -> void: guardar())),
		func() -> void:
			guardar()
			mostrar_menu(),
		func() -> void:
			guardar()
			get_tree().quit(), dia.motor))


func _confirmar_atras(aviso: String) -> bool:
	var ahora := Time.get_ticks_msec()
	if ahora - _atras_ms < 2500:
		_atras_ms = -100000
		return true
	_atras_ms = ahora
	_avisar_atras(aviso)
	return false


func _avisar_atras(txt: String) -> void:
	if _aviso_atras == null:
		_aviso_atras = Toast.new()
		add_child(_aviso_atras)
	move_child(_aviso_atras, get_child_count() - 1)  # encima de la pantalla actual
	_aviso_atras.mostrar(txt)


func _exit_tree() -> void:
	AjustesEscritorio.liberar_instancia()  # el bloqueo de ventana única no sobrevive a un reinicio de Windows con un número de proceso reutilizado
	get_tree().paused = false  # si Main se va estando en segundo plano (pruebas del ciclo de vida), el árbol no queda en pausa
	Musica.pausar(false)


func _unhandled_key_input(ev: InputEvent) -> void:  # escritorio: Esc = Atrás, F11 / Alt+Enter = pantalla completa (AtajosEscritorio)
	match AtajosEscritorio.accion(ev):
		AtajosEscritorio.ATRAS:
			atras.call_deferred()
		AtajosEscritorio.PANTALLA_COMPLETA:
			AtajosEscritorio.alternar_pantalla_completa()


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_GO_BACK_REQUEST:
		atras.call_deferred()  # fuera de la propagación de la notificación: durante ella Main no admite hijos nuevos (el aviso)
		return
	if what in [NOTIFICATION_APPLICATION_PAUSED, NOTIFICATION_WM_CLOSE_REQUEST, NOTIFICATION_APPLICATION_FOCUS_OUT]:
		SesionApp.al_salir(self)  # partida, instantánea y pantalla en curso (SesionApp): al volver nada se pierde
	if what == NOTIFICATION_APPLICATION_PAUSED or what == NOTIFICATION_APPLICATION_RESUMED:  # en segundo plano no corre nada:
		var fondo := what == NOTIFICATION_APPLICATION_PAUSED  # ni animaciones, ni _process, ni música (batería)
		get_tree().paused = fondo
		Musica.pausar(fondo)
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT or what == NOTIFICATION_APPLICATION_FOCUS_IN:  # llamada o cortina encima: la música baja
		Musica.atenuar(what == NOTIFICATION_APPLICATION_FOCUS_OUT)
