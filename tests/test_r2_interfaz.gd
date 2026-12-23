extends SceneTree
## R2-interfaz (23-dic-2026): lo nuevo de la ronda 2 de la interfaz. Glosario contextual (siglas tocables), citas en «Fuente»
## plegable, avisos de dos líneas con tono bueno o malo, «Saltar al gobierno», Hacienda (gráfico de 26 semanas y deslizador de
## impuestos), ícono y color por categoría de evento, asistente que no tapa el botón principal, botones fijos que crecen con la
## letra grande, letra grande en las cartas, música ofrecida en Android, mecánicas explicadas al primer uso y un solo número por jugada.

var _fallos := 0


func _check(c: bool, msg: String) -> void:
	if not c:
		_fallos += 1
		print("FALLO R2-INTERFAZ: ", msg)


func _init() -> void:
	_correr.call_deferred()


func _cuadros(n: int) -> void:
	for i in range(n):
		await process_frame


func _correr() -> void:
	var tmp := "user://r2_interfaz_prueba"
	DirAccess.make_dir_recursive_absolute(tmp)
	_glosario()
	_plegable()
	_toast()
	_textos()
	_ajustes()
	_categoria()
	var datos := Datos.cargar_todo()
	var motor := _saltar_al_gobierno(datos)
	if motor != null:
		_hacienda(motor)
		await _deslizador(motor)
	await _glosario_ui()
	await _aviso_personaje()
	_carta()
	print("R2-INTERFAZ: %s (%d fallos)" % ["OK" if _fallos == 0 else "FALLA", _fallos])
	quit(0 if _fallos == 0 else 1)


func _glosario() -> void:
	var t := GlosarioContextual.terminos_en("El FEES y el TC revisan la urgencia; SECTRA no es TC.")
	var ids := t.map(func(x: Array) -> String: return String(GlosarioContextual.TERMINOS[int(x[2])][0]))
	_check(ids == ["FEES", "TC", "urgencia", "SECTRA", "TC"], "términos en orden y palabras completas («TC» no calza dentro de «SECTRA»): %s" % str(ids))
	_check(GlosarioContextual.terminos_en("Este texto no tiene siglas.").is_empty(), "sin términos, nada")
	_check(GlosarioContextual.terminos_en("Quórum calificado").size() == 1, "las palabras se buscan sin distinguir mayúsculas")
	for i in range(GlosarioContextual.TERMINOS.size()):
		var d := GlosarioContextual.definicion(i)
		_check(d.contains(": ") and d.length() < 140, "definición de una línea: %s" % d)
	Idioma.aplicar("en")
	var en := GlosarioContextual.terminos_en("The IRR of the project and the quorum.")
	_check(en.size() == 2, "en inglés se buscan los términos traducidos (%d)" % en.size())
	_check(GlosarioContextual.definicion(0).begins_with("IRR: Internal rate"), "definición en inglés: %s" % GlosarioContextual.definicion(0))
	Idioma.aplicar("es")


func _plegable() -> void:
	var p := Plegable.separar_fuente("Promulgar o vetar dentro de 30 días (art. 73 de la Constitución).")
	_check(String(p[0]) == "Promulgar o vetar dentro de 30 días." and String(p[1]).contains("73"), "la cita sale del texto a «Fuente»: %s" % str(p))
	var q := Plegable.separar_fuente("Art. 73 y 75 de la Constitución: veto dentro de 30 días.")
	_check(String(q[0]).begins_with("Veto") and String(q[1]).contains("75"), "la cita al comienzo también: %s" % str(q))
	_check(String(Plegable.separar_fuente("Sin citas aquí.")[1]) == "", "sin citas no hay «Fuente»")
	var c := Plegable.con_fuente("Fechas de Servel: gobernador con 40 % o segunda vuelta (art. 111 CPR).", 11)
	var det := c.find_child("Detalle", true, false) as Label
	var b := c.find_child("Desplegar", true, false) as Button
	_check(det != null and not det.visible and b != null and b.custom_minimum_size.y >= 44.0, "la fuente parte plegada tras un botón de 44 px")
	if b != null and det != null:
		b.button_pressed = true
		_check(det.visible, "el botón despliega la fuente")
	c.free()
	var simple := Plegable.con_fuente("Sin artículo.")
	_check(simple is Label, "sin cita es una etiqueta común")
	simple.free()


func _toast() -> void:
	_check(Toast.tono("Salió mal: la carta no prendió") == -1 and Toast.tono("Falló el decreto") == -1, "malas noticias")
	_check(Toast.tono("Salió bien: +2") == 1 and Toast.tono("Funcionó: listo") == 1, "buenas noticias")
	_check(Toast.tono("Carta jugada.") == 0, "neutra")
	Idioma.aplicar("en")
	_check(Toast.tono(Idioma.t("Salió mal: %s") % "x") == -1, "en inglés también se reconoce la mala noticia (%s)" % (Idioma.t("Salió mal: %s") % "x"))
	Idioma.aplicar("es")
	var t := Toast.new()
	root.add_child(t)
	t.mostrar("Un aviso muy largo que no debería ocupar más de dos líneas aunque tenga muchas palabras y siga y siga y siga y siga y siga y siga y siga y siga y siga.")
	_check(t.max_lines_visible == Toast.MAX_LINEAS, "el aviso flotante muestra a lo más dos líneas")
	_check(t.accessibility_name.begins_with("Un aviso"), "el lector de pantalla tiene el texto del aviso")
	t.free()


func _textos() -> void:
	var sin := AvisoTextos.promesa("Biobío", 1.8, false)
	_check(not sin.contains("1,8") and sin.contains("Biobío"), "la promesa sin cifra cuando las barras ya la muestran: %s" % sin)
	_check(AvisoTextos.promesa("", 1.8).contains("1,8"), "sin barras la promesa conserva su cifra")
	var r := Barras.resumen_cambios({"aprobacion": 50.0, "capital": 30.0}, {"aprobacion": 51.84, "capital": 30.2})
	_check(r == "%s +1,8" % Idioma.t("Aprob."), "resumen de la jugada con un decimal, como las barras: «%s»" % r)
	for k in ["mec_carta", "mec_delegar", "mec_ahorro", "mec_decision", "mec_baul"]:
		_check(PrimeraVez.PANELES.has(k), "la mecánica %s tiene su explicación de primera vez" % k)


func _ajustes() -> void:
	var b := Button.new()
	Ajustes.escala_prueba = 1.0
	Ajustes.fijar_ancho(b, 104.0)
	_check(is_equal_approx(b.custom_minimum_size.x, 104.0), "con letra normal el ancho fijo es el de siempre")
	Ajustes.escala_prueba = 1.5
	Ajustes.fijar_ancho(b, 104.0)
	_check(b.custom_minimum_size.x >= 104.0 * 1.25 - 0.01, "con letra ×1,5 el botón fijo crece (%.0f px)" % b.custom_minimum_size.x)
	Ajustes.escala_prueba = 0.0
	b.free()
	var m := Ajustes.musica
	var o := Ajustes.musica_ofrecida
	Ajustes.musica = false
	Ajustes.musica_ofrecida = false
	_check(Ajustes.ofrecer_musica("Android") and not Ajustes.ofrecer_musica("Windows"), "la música se ofrece solo en Android")
	Ajustes.musica_ofrecida = true
	_check(not Ajustes.ofrecer_musica("Android"), "y una sola vez")
	var tarjeta := OfertaMusica.crear()
	_check(tarjeta.find_child("EncenderMusica", true, false) != null and tarjeta.find_child("AhoraNo", true, false) != null, "la oferta tiene sus dos botones")
	tarjeta.free()
	Ajustes.musica = m
	Ajustes.musica_ofrecida = o


func _categoria() -> void:
	_check(CategoriaEvento.de({"votacion": {}}) == "votacion", "una votación es su propia categoría")
	_check(CategoriaEvento.de({"familia": "economia"}) == "economia", "la familia manda")
	_check(CategoriaEvento.de({"id": "algo_raro"}) == "evento", "lo desconocido cae en «evento»")
	var colores := {}
	for k: String in CategoriaEvento.CATEGORIAS:
		colores[String(CategoriaEvento.CATEGORIAS[k][1])] = true
		_check(Icono.TIPOS.has(String(CategoriaEvento.CATEGORIAS[k][0])) or String(CategoriaEvento.CATEGORIAS[k][0]) == "globe", "ícono válido para %s" % k)
	_check(colores.size() >= 12, "las categorías se distinguen por color (%d colores)" % colores.size())
	var ins := CategoriaEvento.insignia({"familia": "social"}, "10:30")
	var p := ins.get_child(0) as Control
	_check(p != null and p.accessibility_name.contains("10:30"), "la insignia se lee con el lector de pantalla")
	ins.free()


func _saltar_al_gobierno(datos: Dictionary) -> MotorTurno:
	var p := InicioRapido.partido(datos)
	_check(p.has("escenario") and String(p["escenario"].get("inicio", "")) == "gobierno", "«Saltar al gobierno» lleva el escenario con inicio en el gobierno")
	p["previa"] = true  # como Main._iniciar_campana en una partida nueva
	p["semana_partido"] = true
	var m := Partida.crear(datos, 4242, p)
	_check(m.estado.etapa == "gobierno" and m.estado.turno_actual == 1, "parte en la semana 1 de gobierno (etapa %s, semana %d)" % [m.estado.etapa, m.estado.turno_actual])
	var normal := Partida.crear(datos, 4242, InicioRapido.partido_defecto(datos))
	_check(normal.estado.etapa != "gobierno", "la partida rápida de siempre no cambia (etapa %s)" % normal.estado.etapa)
	normal.cerrar()
	return m if m.estado.etapa == "gobierno" else null


func _hacienda(motor: MotorTurno) -> void:
	HistorialFiscal.reiniciar_cache()
	if FileAccess.file_exists(HistorialFiscal.ruta()):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(HistorialFiscal.ruta()))
	HistorialFiscal.anotar(motor)
	HistorialFiscal.anotar(motor)
	_check(HistorialFiscal.ultimos(motor, 26).size() == 1, "la misma semana se anota una sola vez")
	var rng := RandomNumberGenerator.new()
	rng.seed = 9
	for _s in range(3):
		Bots.jugar_turno(motor, "codicioso", rng)
		motor.terminar_turno()
		HistorialFiscal.anotar(motor)
	var pts := HistorialFiscal.ultimos(motor, 26)
	_check(pts.size() == 4 and (pts[0] as Array).size() == 4, "un punto por semana con caja, deuda y recaudación (%d)" % pts.size())
	HistorialFiscal.reiniciar_cache()
	_check(HistorialFiscal.ultimos(motor, 26).size() == 4, "los puntos quedan en su archivo")
	var g := GraficoHacienda.crear(motor)
	_check(g.serie("caja").size() == 4 and g.serie("balance").size() == 3 and g.serie("recaudacion").size() == 4, "cuatro franjas con sus series")
	_check(g.resumen().contains(Idioma.t("Caja fiscal")) and g.accessibility_name == g.resumen(), "el gráfico se resume para el lector de pantalla")
	g.free()


func _deslizador(motor: MotorTurno) -> void:
	var aj: MotorAjustes = motor.mod.ajustes
	_check(ImpuestosDeslizador.texto_efecto(motor, 0) == Idioma.t("Mueve la perilla para ver el efecto antes de confirmar."), "sin mover, pide mover la perilla")
	_check(ImpuestosDeslizador.texto_efecto(motor, 1).begins_with(Idioma.t("Si confirmas: %s.").split("%")[0]), "subir muestra el efecto antes de confirmar")
	var avisos: Array[String] = []
	var caja := ImpuestosDeslizador.crear(motor, func(t: String) -> void: avisos.append(t), func() -> void: pass)
	root.add_child(caja)
	await _cuadros(2)
	var s := caja.find_child("NivelImpuestos", true, false) as HSlider
	var conf := caja.find_child("ConfirmarImpuestos", true, false) as Button
	var antes := aj.nivel_impuestos()
	_check(s != null and conf != null and conf.disabled, "sin mover la perilla, «Confirmar» está apagado")
	if s != null and conf != null:
		s.value = antes + 1
		_check(aj.nivel_impuestos() == antes, "mover la perilla no cambia nada todavía")
		_check((caja.find_child("EfectoImpuestos", true, false) as Label).text.begins_with(Idioma.t("Si confirmas: %s.").split("%")[0]), "la perilla muestra el efecto")
		if not conf.disabled:
			conf.pressed.emit()
			_check(aj.nivel_impuestos() == antes + 1 and avisos.size() == 1, "«Confirmar» sube un nivel (%d → %d)" % [antes, aj.nivel_impuestos()])
	caja.queue_free()


func _glosario_ui() -> void:
	var v := VBoxContainer.new()
	v.size = Vector2(390, 200)
	root.add_child(v)
	var l := Tema.etiqueta("El FEES guarda lo que sobra.", 13, Tema.TEXTO)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.add_child(l)
	var b := Tema.boton("FEES", Tema.PANEL, Tema.TEXTO, 12, 44)
	v.add_child(b)
	await _cuadros(2)
	_check(GlosarioContextual.marcar(v) == 1, "se marca la etiqueta con sigla y no el texto de un botón")
	_check(l.mouse_filter == Control.MOUSE_FILTER_PASS, "la etiqueta marcada recibe el toque sin frenar el deslizamiento")
	_check(GlosarioContextual.marcar(v) == 0, "marcar dos veces no duplica")
	var capa := GlosarioContextual.mostrar(l, 3, l.get_global_rect().position)
	await _cuadros(1)
	_check(root.get_node_or_null("GlosarioContextual") == capa, "tocar la sigla abre su definición")
	capa.queue_free()
	var hoja := Control.new()
	GlosarioContextual.vigilar(hoja)
	root.add_child(hoja)
	var tarde := Tema.etiqueta("La ley pide quórum calificado.", 13, Tema.TEXTO)
	hoja.add_child(tarde)
	await _cuadros(3)
	_check(tarde.has_meta("glosario"), "una hoja que rearma su contenido marca también lo que entra después")
	hoja.queue_free()
	v.queue_free()
	await _cuadros(1)


func _aviso_personaje() -> void:
	var padre := Control.new()
	padre.size = Vector2(390, 844)
	root.add_child(padre)
	var mano := Control.new()
	mano.position = Vector2(0, 520)
	mano.size = Vector2(390, 214)
	padre.add_child(mano)
	var boton := Button.new()
	boton.position = Vector2(16, 739)
	boton.size = Vector2(358, 52)
	padre.add_child(boton)
	padre.set_meta("ancla_aviso", mano)
	padre.set_meta("zona_principal", boton)
	await _cuadros(1)
	var y := AvisoPersonaje.posicion_y(padre, 844.0, 120.0)
	_check(y + 120.0 <= 739.0 - 5.0, "la asistente nunca tapa el botón principal (base %.0f)" % (y + 120.0))
	_check(y >= 500.0, "la asistente aparece sobre la mano, no sobre el mapa ni la lista (y = %.0f)" % y)
	var alta := AvisoPersonaje.posicion_y(padre, 844.0, 400.0)
	_check(alta + 400.0 <= 739.0 - 5.0, "con burbuja alta sube lo necesario para no tapar el botón")
	padre.queue_free()


func _carta() -> void:
	var c := CartaUI.new()
	c.size = Vector2(104, 150)
	Ajustes.escala_prueba = 1.0
	_check(c._letra(10.0) == 10 and c._letra(11.0) == 11, "con letra normal la carta se ve como siempre")
	Ajustes.escala_prueba = 1.5
	_check(c._letra(10.0) >= 12 and c._letra(11.0) >= 13, "con letra ×1,5 el título y los chips de la carta crecen (%d, %d)" % [c._letra(11.0), c._letra(10.0)])
	_check(c._alto_arte() < 150.0 * 0.5, "y la ilustración cede alto al texto")
	c.size = Vector2(130, 187)
	Ajustes.escala_prueba = 1.0
	_check(c._letra(10.0) > 10, "una carta más grande (horizontal) tiene letra más grande")
	Ajustes.escala_prueba = 0.0
	c.free()
