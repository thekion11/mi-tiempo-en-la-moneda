extends SceneTree
## Cartas y eventos en movimiento: el reparto, la carta elegida, la negación y la hoja del evento terminan exactos; apagadas quedan al
## instante; con «Reducir movimiento» no hay desplazamiento, giro ni escala. Elegir una opción decide una sola vez.

var _fallos := 0
var _main: Node
var _dia: PantallaDia


func _check(c: bool, msg: String) -> void:
	if not c:
		print("FALLO: ", msg)
		_fallos += 1


func _init() -> void:
	_correr.call_deferred()


func _esperar(seg: float) -> void:
	await create_timer(seg).timeout
	for i in range(3):
		await process_frame


func _cartas() -> Array:
	return _dia._mano.get_children().filter(func(n: Node) -> bool: return n is CartaUI and not n.is_queued_for_deletion())


func _elegida() -> CartaUI:
	return _cartas().filter(func(c: CartaUI) -> bool: return c.elegida)[0]


func _en_su_sitio(c: CartaUI, tol_y: float = 0.01) -> bool:
	var d: Array = c.get_meta("_destino")
	return absf(c.position.x - d[0].x) < 0.01 and absf(c.position.y - d[0].y) <= tol_y and is_equal_approx(c.rotation_degrees, d[1]) and c.scale.is_equal_approx(d[2])


func _todas_quietas(donde: String) -> void:
	for c: CartaUI in _cartas():
		_check(_en_su_sitio(c, 3.1 if c.elegida else 0.01), "%s: «%s» termina en su lugar exacto (%s, %s, %s)" % [donde, c.carta["id"], c.position, c.rotation_degrees, c.scale])
		_check(c.modulate == Color.WHITE and c.find_child("Dorso", false, false) == null, "%s: «%s» queda de frente y sin tinte" % [donde, c.carta["id"]])


func _repartir() -> void:
	_dia._mano._pos_prev.clear()
	for c in _dia._mano.get_children():
		c.free()
	_dia._pintar_mano()


func _hoja(contador: Array) -> Control:
	var ops := [{"texto": "Primera", "efectos": []}, {"texto": "Segunda", "efectos": []}]
	var ev := {"id": "prueba_anim", "titulo": "Titular de prueba", "descripcion": "Descripción", "hora": "09:00", "votacion": null, "efectos": [], "opciones": ops}
	var h := OverlaysDia.evento(ev, func() -> void: contador.append("sigue"), {}, 0, func(i: int) -> void: contador.append(i))
	root.add_child(h)
	EntradaEvento.animar(h, ev)
	return h


func _correr() -> void:
	Movimiento.forzado = 0
	Tutorial.ruta = "user://preferencias_animar_cartas.json"
	Tutorial.marcar_visto()
	_main = load("res://game/main.tscn").instantiate()
	root.add_child(_main)
	await process_frame
	var datos: Dictionary = _main.datos
	var resp: Array[Dictionary] = []
	for p in datos["ideologia"]["preguntas"]:
		resp.append(p["opciones"][1])
	_main.motor = Partida.crear(datos, 11, GeneradorPartido.construir_partido("G", "GGG", "metropolitana", resp, datos["ideologia"]))
	_main.mostrar_dia()
	await process_frame
	_dia = _main._pantalla
	for t in _dia._capa.find_children("*", "Tutorial", true, false):
		t.queue_free()
	await process_frame
	await _mano()
	await _interrumpida()
	await _jugada_real()
	await _eventos()
	await _decision_guardada()
	await _reloj()
	Movimiento.forzado = -1
	Ajustes.reducir = false
	_main.queue_free()
	await process_frame
	DirAccess.remove_absolute(ProjectSettings.globalize_path(Tutorial.ruta))
	print("test_animar_cartas: ", "OK" if _fallos == 0 else "FALLO")
	quit(1 if _fallos > 0 else 0)


func _mano() -> void:
	var est: EstadoSimulacion = _main.motor.estado
	# apagado: al instante
	_repartir()
	for c: CartaUI in _cartas():
		_check(_en_su_sitio(c), "apagado: la carta nace en su lugar")
	# encendido: reparto desde el mazo, boca abajo, y termina exacto
	Movimiento.forzado = 1
	_repartir()
	_check(_cartas().all(func(c: CartaUI) -> bool: return c.find_child("Dorso", false, false) != null and not _en_su_sitio(c)), "el reparto sale del mazo boca abajo")
	await _esperar(1.0)
	_todas_quietas("reparto")
	# elegir otra en rápida sucesión: nada salta ni queda a medias
	var y0 := _elegida().position.y
	_dia._on_carta(1)
	_check(absf(_elegida().position.y - y0) < 8.0, "la recién elegida parte de donde estaba")
	await process_frame
	_dia._on_carta(2)
	await process_frame
	_dia._on_carta(0)
	await _esperar(0.6)
	_todas_quietas("elegir rápido")
	# sin movimientos: la jugada se rechaza y la carta dice que no, sin cambiar nada
	est.pa_actual = 0
	_dia._refrescar()
	await _esperar(0.6)
	var entradas := est.entradas.size()
	var c := _elegida()
	c.tocada.emit(c)
	if not c.is_queued_for_deletion():
		_check(c.modulate != Color.WHITE, "la carta rechazada se tiñe un instante")
	await _esperar(0.03)
	c.tocada.emit(c)  # insistir no la deja corrida
	await _esperar(0.7)
	_check(est.entradas.size() == entradas, "la jugada rechazada no entra al historial")
	_todas_quietas("negación")
	# mano tapada por una hoja: al destaparse, las cartas nuevas se lucen y vuelven a su tamaño
	var tapa := Control.new()
	tapa.set_anchors_preset(Control.PRESET_FULL_RECT)
	_dia._capa.add_child(tapa)
	_repartir()
	await _esperar(1.0)
	_check(_dia._mano._por_lucir.size() == _cartas().size(), "con la mano tapada las nuevas quedan por lucir")
	tapa.queue_free()
	await _esperar(0.08)
	_check(_dia._mano._por_lucir.is_empty() and _cartas().any(func(k: CartaUI) -> bool: return k.modulate != Color.WHITE), "al destaparse, las nuevas brillan")
	await _esperar(1.0)
	_todas_quietas("lucir")
	# «Reducir movimiento»: solo fundidos
	Ajustes.reducir = true
	_repartir()
	for k: CartaUI in _cartas():
		_check(_en_su_sitio(k) and k.find_child("Dorso", false, false) == null, "reducido: la carta no se desplaza ni se da vuelta")
	await _esperar(0.7)
	_todas_quietas("reducido")
	_dia._on_carta(1)
	_check(_cartas().all(func(k: CartaUI) -> bool: return _en_su_sitio(k)), "reducido: elegir no desplaza")
	await process_frame
	ManoAnimada.negar(_elegida())
	_check(_elegida().modulate != Color.WHITE, "reducido: la negación tiñe")
	await _esperar(0.05)
	_check(_en_su_sitio(_elegida()), "reducido: la negación solo tiñe")
	await _esperar(0.6)
	var llego := [false]
	var antes := _dia._capa.get_child_count()
	ManoVuelo.lanzar(_dia._capa, ManoVuelo.datos(_main.motor, _dia._sel, _dia._mano), _dia._mapa, "", Tema.bien(), func(_p: Vector2) -> void: llego[0] = true)
	_check(llego[0], "reducido: la carta jugada no vuela y el aviso llega al instante")
	await _esperar(0.4)
	_check(_dia._capa.get_child_count() == antes, "reducido: la copia de la carta se libera")
	Ajustes.reducir = false


func _interrumpida() -> void:
	## Lucir o negar una carta que aún viene volando boca abajo: termina de frente y en su lugar, no a medio camino.
	Movimiento.forzado = 1
	for caso: String in ["lucir", "negar"]:
		_repartir()
		await _esperar(0.06)
		_check(_cartas().any(func(c: CartaUI) -> bool: return c.find_child("Dorso", false, false) != null), "%s: el reparto va a medio camino" % caso)
		for c: CartaUI in _cartas():
			if caso == "lucir":
				ManoAnimada.lucir(c, 0)
			else:
				ManoAnimada.negar(c)
		await _esperar(1.0)
		_todas_quietas("reparto interrumpido por " + caso)


func _jugada_real() -> void:
	## Jugar con doble toque: una sola carta, y la que queda elegida no se niega (el rojo es solo para la jugada rechazada).
	var est: EstadoSimulacion = _main.motor.estado
	est.pa_actual = 5
	_dia._refrescar()
	await _esperar(0.6)
	var antes := est.entradas.size()
	_dia._mano_tocada = true
	var c := _elegida()
	c.tocada.emit(c)
	_check(est.entradas.size() == antes + 1, "el doble toque juega la carta")
	_check(not _elegida().has_meta("_tw_no") and _elegida().modulate != Color.WHITE.lerp(Tema.ROJO, 0.55), "la jugada aceptada no niega la carta siguiente")
	c.tocada.emit(c)  # un toque más, en el mismo cuadro, sobre la carta que ya salió
	_check(est.entradas.size() == antes + 1, "un toque de más no juega otra carta")
	await _esperar(1.0)
	_todas_quietas("tras jugar")


func _eventos() -> void:
	for modo: String in ["apagado", "reducido", "completo"]:
		Movimiento.forzado = 0 if modo == "apagado" else 1
		Ajustes.reducir = modo == "reducido"
		var hecho := []
		var h := _hoja(hecho)
		await process_frame
		var ops := h.find_children("CartaOpcion*", "", true, false)
		var b0 := h.find_child("Opcion0", true, false) as Button
		var b1 := h.find_child("Opcion1", true, false) as Button
		_check(ops.size() == 2 and not b0.disabled and b0.mouse_filter == Control.MOUSE_FILTER_STOP, "%s: las opciones se pueden tocar desde el primer cuadro" % modo)
		if modo != "completo":
			_check(ops.all(func(o: Control) -> bool: return o.rotation == 0.0 and o.scale == Vector2.ONE), "%s: las opciones no giran ni escalan" % modo)
		else:
			await _esperar(1.0)
			_check(ops.all(func(o: Control) -> bool: return o.rotation == 0.0 and o.scale.is_equal_approx(Vector2.ONE) and o.modulate.a == 1.0), "completo: las opciones terminan derechas y opacas")
			_check(h.find_child("LineaTitular", true, false) == null, "completo: la línea del titular se libera")
		b0.pressed.emit()
		b0.pressed.emit()  # doble toque
		b1.pressed.emit()  # y otro sobre la otra carta
		if modo == "apagado":
			_check(hecho == [0, "sigue"], "apagado: decide al instante y una sola vez (%s)" % [hecho])
		else:
			_check(hecho == [0] and is_instance_valid(h) and not h.is_queued_for_deletion(), "%s: se decide al tocar y la hoja sigue mientras se ve la elegida (%s)" % [modo, hecho])
		await _esperar(0.3)
		_check(hecho == [0, "sigue"], "%s: decide una sola vez, la primera que se tocó (%s)" % [modo, hecho])
		_check(not is_instance_valid(h), "%s: la hoja se cierra" % modo)
	Ajustes.reducir = false


func _decision_guardada() -> void:
	## La app pasa a segundo plano en el mismo cuadro del toque: la partida guardada ya trae la decisión, una sola vez.
	Movimiento.forzado = 1
	var est: EstadoSimulacion = _main.motor.estado
	var ev: Dictionary = {}
	for e: Dictionary in _main.datos["eventos"]:
		if e.get("opciones", null) != null and not String(e["id"]).contains("franja"):
			ev = e.duplicate(true)
			break
	ev["hora"] = "09:00"
	ev["votacion"] = null
	est.eventos_ocurridos[String(ev["id"])] = est.dia_actual
	var antes := est.entradas.size()
	EventoDia.abrir(_dia, ev)
	(_dia._capa.find_child("Opcion0", true, false) as Button).pressed.emit()
	_main.propagate_notification(Node.NOTIFICATION_APPLICATION_PAUSED)
	_check(est.entradas.size() == antes + 1, "la decisión queda registrada al tocar (%d -> %d)" % [antes, est.entradas.size()])
	var g: Variant = JSON.parse_string(FileAccess.get_file_as_string("user://guardado.json"))
	_check(g is Dictionary and JSON.stringify(g).contains(String(ev["id"])), "el guardado de la pausa trae la decisión")
	_main.propagate_notification(Node.NOTIFICATION_APPLICATION_RESUMED)
	await _esperar(0.4)
	_check(est.entradas.size() == antes + 1, "al volver no se decide otra vez")


func _reloj() -> void:
	Movimiento.forzado = 1
	var r := RelojCrisis.new()
	root.add_child(r)
	r.etapa = 2
	_check(r._etq.text.begins_with("H+24") and r._avance < 2.0, "la hora cambia de inmediato y la aguja barre")
	await _esperar(0.8)
	_check(is_equal_approx(r._avance, 2.0), "la aguja termina en su hora (%s)" % r._avance)
	Ajustes.reducir = true
	r.etapa = 3
	_check(is_equal_approx(r._avance, 3.0), "reducido: la aguja salta a su hora")
	Ajustes.reducir = false
	var giro := r._giro
	r.hide()
	await _esperar(0.1)
	_check(is_equal_approx(r._giro, giro), "escondido, el reloj no gasta cuadros")
	r.show()
	await _esperar(0.1)
	_check(r._giro != giro, "a la vista, la aguja vuelve a oscilar")
	r.queue_free()
