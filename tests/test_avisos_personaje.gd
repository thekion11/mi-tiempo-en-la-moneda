extends SceneTree
## Mejoras #68, #70, #79, #81 y #84 (docs/MEJORAS_PRUEBA_03DIC.md): avisos breves con personaje (AvisoPersonaje) que no
## bloquean, se van solos, esperan su turno y respetan «Reducir movimiento»; el ministro asiente o niega al delegar; cinta
## «¡Nueva!» en las cartas vistas por primera vez (preferencias, no partida); carta sugerida en la primera semana guiada
## (heurística, contorno en la mano y línea de la asistente); ayuda de primera vez por panel y bienvenida en la primera
## apertura (PrimeraVez), con «Repetir tutorial» y las pruebas que saltan las ayudas. Todo en un user:// aislado.

const RUTA_PRUEBA := "user://preferencias_test_avisos.json"

var _fallos := 0


func _check(c: bool, msg: String) -> void:
	if not c:
		print("FALLO: ", msg)
		_fallos += 1


func _init() -> void:
	_correr.call_deferred()


func _borrar() -> void:
	if FileAccess.file_exists(RUTA_PRUEBA):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(RUTA_PRUEBA))
	PrimeraVez.reiniciar_cache()


func _host(tam: Vector2) -> Control:
	var h := Control.new()
	h.size = tam
	root.add_child(h)
	return h


func _avisos(host: Node) -> Array:
	return host.get_children().filter(func(c: Node) -> bool: return c is AvisoPersonaje and not c.is_queued_for_deletion())


func _no_bloquea(a: Control) -> bool:
	if a.mouse_filter != Control.MOUSE_FILTER_IGNORE:
		return false
	for c in a.find_children("*", "Control", true, false):
		if (c as Control).mouse_filter != Control.MOUSE_FILTER_IGNORE:
			return false
	return true


func _letra_minima(a: Control) -> int:
	var m := 999
	for l in a.find_children("*", "Label", true, false):
		m = mini(m, (l as Label).get_theme_font_size("font_size"))
	return m


func _esperar(seg: float) -> void:
	await create_timer(seg).timeout


func _probar_aviso() -> void:
	for tam in [Vector2(390, 844), Vector2(1280, 720), Vector2(360, 640)]:
		var host := _host(tam)
		var l := Elenco.linea("hacienda", "La caja está sana. Puedes gastar con calma esta semana.")
		var a := AvisoPersonaje.mostrar(host, l, "asentir")
		_check(a != null, "el aviso aparece en %s" % tam)
		await process_frame
		await process_frame
		_check(a.texto() == String(l["texto"]), "la burbuja dice la línea")
		_check(a.busto().nombre == String(l["quien"]) and a.busto().rol == "hacienda", "el busto es el personaje de la línea")
		_check(a.busto().emocion_actual() == "contento", "asentir pone la cara contenta")
		_check(_no_bloquea(a), "el aviso no bloquea toques ni ratón (todo MOUSE_FILTER_IGNORE) en %s" % tam)
		_check(_letra_minima(a) >= 10, "letra mínima 10 en el aviso (%d)" % _letra_minima(a))
		var r := Rect2(a.position, a.size)
		_check(Rect2(Vector2.ZERO, tam).encloses(r), "el aviso cabe en la pantalla %s (%s)" % [tam, r])
		_check(a.size.x <= AvisoPersonaje.ANCHO_MAX + 0.5, "el aviso no pasa de %d px de ancho" % int(AvisoPersonaje.ANCHO_MAX))
		_check(a.position.y >= 150.0, "el aviso queda bajo la cabecera y el aviso dorado")
		host.queue_free()
	# Cola: un segundo aviso espera; el máximo de la cola se respeta; se va solo.
	var host := _host(Vector2(390, 844))
	var a := AvisoPersonaje.mostrar(host, Elenco.linea("congreso", "Primero yo."))
	var b := AvisoPersonaje.mostrar(host, Elenco.linea("redes", "Después yo."), "negar")
	_check(a == b and a.en_cola() == 1, "el segundo aviso espera en la cola del primero")
	for k in range(AvisoPersonaje.MAX_COLA + 2):
		AvisoPersonaje.mostrar(host, Elenco.linea("mundo", "Extra %d" % k))
	_check(a.en_cola() == AvisoPersonaje.MAX_COLA, "la cola no pasa de %d" % AvisoPersonaje.MAX_COLA)
	_check(_avisos(host).size() == 1, "un solo aviso a la vez en la misma capa")
	await process_frame
	a._siguiente()
	_check(a.texto() == "Después yo." and a.busto().emocion_actual() == "preocupado", "al terminar pasa a la línea en espera (negar: preocupado)")
	_check(AvisoPersonaje.mostrar(host, {"texto": ""}) == null and a.en_cola() == AvisoPersonaje.MAX_COLA - 1, "una línea vacía no crea aviso ni entra a la cola")
	a._cola.clear()
	_check(AvisoPersonaje.duracion_para("x") >= 2.5 and AvisoPersonaje.duracion_para("x".repeat(400)) <= 6.0, "dura entre 2,5 y 6 s")
	Ajustes.avisos_largos = true
	_check(is_equal_approx(AvisoPersonaje.duracion_para("x"), 5.0), "con «Avisos más largos» dura el doble")
	Ajustes.avisos_largos = false
	await _esperar(AvisoPersonaje.duracion_para("Después yo.") + 0.6)
	_check(_avisos(host).is_empty(), "el aviso se va solo")
	# Movimiento: con animaciones el ministro sacude la cabeza; con «Reducir movimiento», quieto.
	Movimiento.forzado = 1
	for reducir in [false, true]:
		Ajustes.reducir = reducir
		var c := AvisoPersonaje.mostrar(host, Elenco.linea("ministro", "No pude."), "negar")
		var max_x := 0.0
		var t0 := Time.get_ticks_msec()
		while Time.get_ticks_msec() - t0 < 700:
			await process_frame
			max_x = maxf(max_x, absf(c.get_node("Soporte").position.x))
		if reducir:
			_check(max_x == 0.0 and c.modulate.a == 1.0, "con «Reducir movimiento» el busto no se mueve ni se funde")
		else:
			_check(max_x > 0.5, "con animaciones el busto sacude la cabeza al negar")
		c.cerrar()
		await process_frame
	Ajustes.reducir = false
	Movimiento.forzado = -1
	host.queue_free()


func _probar_delegacion() -> void:
	var host := _host(Vector2(390, 844))
	var base := {"ok": true, "ministro_alias": "Rita Campos", "ministro_cartera": "Ministerio de Salud", "titulo_carta": "Plan de vacunas", "quedan_delegaciones": 1}
	var txt := AvisoPersonaje.delegacion(host, base)
	_check(txt == Feedback.texto_delegacion(base), "devuelve el mismo texto del aviso dorado")
	await process_frame
	var a: AvisoPersonaje = AvisoPersonaje.actual(host)
	_check(a != null and a.gesto == "asentir" and a.busto().emocion_actual() == "contento", "si sale bien, el ministro asiente contento")
	_check(a != null and a.texto().contains("Plan de vacunas") and a.busto().nombre == "Rita Campos", "el aviso nombra la carta y al ministro")
	_check(a != null and String(a.linea["cargo"]) == "Ministerio de Salud", "el cargo es la cartera del ministro")
	a.cerrar()
	for caso in ["fallo", "anulada", "escandalo"]:
		var r := base.duplicate()
		r[caso] = true
		_check(AvisoPersonaje.gesto_delegacion(r) == "negar", "%s: el ministro niega" % caso)
		var l := AvisoPersonaje.linea_delegacion(r)
		_check(String(l["emocion"]) == "preocupado" and String(l["texto"]).contains("Plan de vacunas"), "%s: cara preocupada y la carta nombrada" % caso)
		_check(String(l["texto"]).length() <= 70, "%s: la frase es corta (una línea de burbuja)" % caso)
	var sin := AvisoPersonaje.linea_delegacion({"ok": true})
	_check(String(sin["quien"]) == "Tu ministro" and String(sin["texto"]).contains("la carta"), "sin datos, el aviso sigue teniendo sentido")
	await process_frame
	AvisoPersonaje.delegacion(host, {"ok": false, "razon": "pa_insuficiente"})
	await process_frame
	_check(_avisos(host).is_empty(), "una delegación rechazada no muestra al ministro")
	AvisoPersonaje.en_pruebas = false
	_check(AvisoPersonaje.mostrar(host, Elenco.linea("asistente", "Hola")) == null, "en pruebas headless que no lo piden no aparece")
	AvisoPersonaje.en_pruebas = true
	host.queue_free()


func _probar_bienvenida() -> void:
	_borrar()
	_check(PrimeraVez.debe_bienvenida(), "primera apertura: toca la bienvenida")
	var lineas := PrimeraVez.lineas_bienvenida()
	_check(lineas.size() == 2 and String(lineas[0]["rol"]) == "asistente", "la asistente saluda y dice la meta")
	_check(String(lineas[1]["texto"]).begins_with("Tu meta:") and String(lineas[1]["texto"]).count(".") == 1, "la meta cabe en una frase")
	var capa := _host(Vector2(390, 844))
	var empezo := [false]
	var d := PrimeraVez.bienvenida(capa, func() -> void: empezo[0] = true)
	_check(d != null and d is DialogoPersonaje, "la bienvenida abre un diálogo con la asistente")
	_check(not PrimeraVez.debe_bienvenida(), "queda marcada al abrirse")
	_check(PrimeraVez.bienvenida(capa) == null, "no se repite")
	if d != null:
		d.saltar()
		_check(d.con_opciones() and d.opciones.size() == 2, "ofrece empezar una partida o mirar el menú")
		d.elegir(0)
		_check(empezo[0], "«Empezar una partida» abre la partida nueva")
	await process_frame
	capa.queue_free()
	_borrar()
	Tutorial.marcar_visto("tutorial_visto")
	_check(not PrimeraVez.debe_bienvenida(), "quien ya hizo el tutorial (versión anterior) no ve la bienvenida")
	_borrar()
	Tutorial.marcar_visto()
	_check(not PrimeraVez.debe_bienvenida() and not PrimeraVez.panel_pendiente("congreso"), "saltar todas las ayudas (pruebas) salta también estas")
	var prefs := Tutorial.prefs()
	prefs["otra"] = true
	Tutorial.escribir(prefs)
	Tutorial.reiniciar()
	_check(PrimeraVez.debe_bienvenida() and PrimeraVez.panel_pendiente("congreso"), "«Repetir tutorial» vuelve a mostrar la bienvenida y las ayudas")
	_check(bool(Tutorial.prefs().get("otra", false)), "«Repetir tutorial» no toca otras preferencias")


func _probar_paneles(motor: MotorTurno) -> void:
	_borrar()
	var roles := Elenco.roles()
	for k in PrimeraVez.PANELES:
		var t := String(PrimeraVez.PANELES[k][1])
		_check(roles.has(String(PrimeraVez.PANELES[k][0])), "%s: el personaje existe en el elenco" % k)
		_check(t.length() <= 120 and t.ends_with("."), "%s: frase corta y completa (%d letras)" % [k, t.length()])
		_check(PrimeraVez.panel_pendiente(k), "%s: pendiente al principio" % k)
	_check(not PrimeraVez.panel_pendiente("no_existe"), "un panel sin ayuda no queda pendiente")
	var host := _host(Vector2(390, 844))
	PrimeraVez.panel(host, "congreso")
	_check(_avisos(host).is_empty(), "la ayuda espera al final del cuadro (el panel aún se arma)")
	await process_frame
	await process_frame
	var a: AvisoPersonaje = AvisoPersonaje.actual(host)
	_check(a != null and a.texto() == String(PrimeraVez.PANELES["congreso"][1]), "la primera vez en Congreso, su personaje explica el panel")
	_check(not PrimeraVez.panel_pendiente("congreso"), "la ayuda de Congreso queda vista")
	if a != null:
		a.cerrar()
	await process_frame
	PrimeraVez.panel(host, "congreso")
	PrimeraVez.panel(host, "no_existe")
	await process_frame
	await process_frame
	_check(_avisos(host).is_empty(), "una sola vez por panel; los paneles sin ayuda no muestran nada")
	PrimeraVez.panel(host, "hoja_hacienda", "Macarena Prueba")
	await process_frame
	await process_frame
	a = AvisoPersonaje.actual(host)
	_check(a != null and a.busto().nombre == "Macarena Prueba", "Hacienda habla con el nombre del ministro de la partida")
	if a != null:
		a.cerrar()
	await process_frame
	# Integración: la pestaña de Gestión abierta avisa una vez, y el aviso va a la capa más alta (sin pantalla del día).
	var g := PanelGestion.crear(motor, func(_t: String) -> void: pass, func() -> void: pass)
	host.add_child(g)
	await process_frame
	await process_frame
	a = AvisoPersonaje.actual(host)
	_check(a != null and a.texto() == String(PrimeraVez.PANELES[PanelGestion.pestana][1]), "abrir Gestión muestra la ayuda de la pestaña «%s»" % PanelGestion.pestana)
	_check(PrimeraVez.capa_de(g) == host, "sin pantalla del día, la capa es el Control más alto")
	var libre := PanelGestion.crear(motor, func(_t: String) -> void: pass, func() -> void: pass)
	libre.free()  # un panel liberado antes del final del cuadro no rompe nada
	await process_frame
	host.queue_free()
	Ajustes.asistente = false
	PrimeraVez.panel(root, "equipo")
	await process_frame
	_check(PrimeraVez.panel_pendiente("equipo"), "con el asistente apagado no hay ayudas (y quedan para después)")
	Ajustes.asistente = true


func _probar_cartas(motor: MotorTurno) -> void:
	_borrar()
	var ids: Array[String] = []
	for c in motor.estado.mano:
		ids.append(String(c["id"]))
	_check(not ids.is_empty(), "hay mano para probar")
	var n1 := PrimeraVez.cartas_nuevas(motor)
	_check(n1.size() == ids.size(), "la primera vez todas las cartas de la mano son nuevas (%d de %d)" % [n1.size(), ids.size()])
	var guardadas: Variant = Tutorial.prefs().get(PrimeraVez.PREF_CARTAS, [])
	_check(guardadas is Array and (guardadas as Array).size() == ids.size(), "las cartas vistas quedan en las preferencias")
	_check(PrimeraVez.cartas_nuevas(motor).size() == ids.size(), "la cinta dura toda la semana en que aparecieron")
	PrimeraVez.reiniciar_cache()
	_check(PrimeraVez.cartas_nuevas(motor).is_empty(), "al volver a abrir el juego, las ya vistas no son nuevas")
	_check(PrimeraVez.carta_vista(ids[0]), "carta_vista lee las preferencias")
	Tutorial.escribir({})
	PrimeraVez.reiniciar_cache()
	PrimeraVez.cartas_nuevas(motor)
	motor.estado.turno_actual += 1
	_check(PrimeraVez.cartas_nuevas(motor).is_empty(), "la semana siguiente la cinta ya no está")
	motor.estado.turno_actual -= 1
	# La mano pinta la cinta en las nuevas.
	_borrar()
	var mano := ManoUI.new()
	mano.size = Vector2(390, 230)
	root.add_child(mano)
	mano.pintar(motor, 0)
	var con_cinta := 0
	for c in mano.get_children():
		if c is CartaUI and (c as CartaUI).nueva:
			con_cinta += 1
	_check(con_cinta == ids.size(), "la mano marca «¡Nueva!» en cada carta nueva (%d)" % con_cinta)
	await process_frame
	await process_frame
	mano.queue_free()


func _probar_sugerencia(motor: MotorTurno) -> void:
	var e := motor.estado
	_check(e.ciclo == 1 and e.turno_actual == 1 and SugerenciaCarta.activa(motor), "primera semana del gobierno: toca sugerir")
	var i := SugerenciaCarta.sugerida(motor)
	_check(i >= 0 and i < e.mano.size(), "hay una carta sugerida")
	if i >= 0:
		_check(motor.costo_carta(e.mano[i]) <= e.pa_actual, "la sugerida se puede pagar")
		var t := SugerenciaCarta.texto(motor)
		_check(t.contains(String(e.mano[i]["titulo"])) and t.contains("verde"), "la asistente nombra la carta y dónde está marcada")
		var lineas := AsistenteSemana.lineas(motor)
		_check(lineas.size() >= 2 and String(lineas[1]["texto"]) == t, "el resumen de la semana trae la sugerencia en la segunda línea")
		var mejor_ap := -INF
		for k in range(e.mano.size()):
			if motor.costo_carta(e.mano[k]) <= e.pa_actual and SugerenciaCarta.aprobacion(e.mano[k]) > 0.0:
				mejor_ap = maxf(mejor_ap, SugerenciaCarta.aprobacion(e.mano[k]) / float(maxi(1, motor.costo_carta(e.mano[k]))))
		if mejor_ap > -INF and ManoUI.promesas_pendientes(motor).is_empty():
			_check(is_equal_approx(SugerenciaCarta.aprobacion(e.mano[i]) / float(maxi(1, motor.costo_carta(e.mano[i]))), mejor_ap), "elige la de más aprobación por movimiento")
	# Promesa: gana aunque dé menos aprobación.
	var ultima := e.mano.size() - 1
	if ultima >= 0 and motor.costo_carta(e.mano[ultima]) <= e.pa_actual:
		var antes := e.promesas_campana.duplicate(true)
		e.promesas_campana.append({"carta_id": String(e.mano[ultima]["id"]), "cumplida": false})
		_check(SugerenciaCarta.mejor(motor) == ultima, "prefiere la carta que cumple una promesa (estrella)")
		e.promesas_campana = antes
	# Contorno en la mano.
	var mano := ManoUI.new()
	mano.size = Vector2(390, 230)
	root.add_child(mano)
	mano.pintar(motor, 0)
	var marcos := mano.find_children("MarcoSugerida", "Panel", true, false)
	_check(marcos.size() == 1, "la mano marca una sola carta sugerida (%d)" % marcos.size())
	if marcos.size() == 1:
		_check((marcos[0] as Control).mouse_filter == Control.MOUSE_FILTER_IGNORE, "el contorno no tapa los toques")
		_check(((marcos[0] as Node).get_parent() as CartaUI).carta == e.mano[i], "el contorno está en la carta sugerida")
	mano.queue_free()
	# Se apaga: al jugar una carta, en la tercera semana, fuera del primer ciclo y con el asistente apagado.
	e.registrar_accion("carta", {"id": "x"})
	_check(not SugerenciaCarta.activa(motor), "tras jugar una carta esa semana ya no sugiere")
	e.registro_acciones.pop_back()
	e.turno_actual = SugerenciaCarta.SEMANAS_GOBIERNO + 1
	_check(not SugerenciaCarta.activa(motor) and SugerenciaCarta.texto(motor) == "", "pasadas las semanas guiadas no sugiere")
	e.turno_actual = 1
	e.etapa = "campana"
	_check(SugerenciaCarta.activa(motor), "primera semana de campaña: sugiere")
	e.turno_actual = 2
	_check(not SugerenciaCarta.activa(motor), "segunda semana de campaña: ya no")
	e.turno_actual = 1
	e.etapa = "gobierno"
	e.ciclo = 2
	_check(not SugerenciaCarta.activa(motor), "en el segundo gobierno de la carrera no sugiere")
	e.ciclo = 1
	Ajustes.asistente = false
	_check(SugerenciaCarta.sugerida(motor) == -1, "con el asistente apagado no sugiere")
	Ajustes.asistente = true


func _probar_carta_dibujo(motor: MotorTurno) -> void:
	var c := CartaUI.new()
	c.nueva = true
	c.promesa = true
	c.configurar(motor.estado.mano[0], 1)
	c.size = Vector2(ManoUI.ANCHO, ManoUI.ALTO)
	root.add_child(c)
	await process_frame
	await process_frame
	_check(c.nueva and is_instance_valid(c), "la carta con cinta «¡Nueva!» se dibuja")
	c.queue_free()


func _correr() -> void:
	var original := Tutorial.ruta
	Tutorial.ruta = RUTA_PRUEBA
	_borrar()
	AvisoPersonaje.en_pruebas = true
	var datos := Datos.cargar_todo()
	var motor := AyudaV2.gobierno(datos, 4242)
	await _probar_aviso()
	await _probar_delegacion()
	await _probar_bienvenida()
	await _probar_paneles(motor)
	await _probar_cartas(motor)
	await _probar_sugerencia(motor)
	await _probar_carta_dibujo(motor)
	AvisoPersonaje.en_pruebas = false
	_borrar()
	Tutorial.ruta = original
	PrimeraVez.reiniciar_cache()
	motor.cerrar()
	await process_frame
	if _fallos == 0:
		print("test_avisos_personaje OK")
		quit(0)
	else:
		print("test_avisos_personaje: %d fallos" % _fallos)
		quit(1)
