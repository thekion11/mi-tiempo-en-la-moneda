class_name ManoUI
extends Control
## Abanico de la mano. Solo las cartas que entran animan su llegada (mano continua, DISENO_V2 §3 y §12);
## las que ya estaban se reacomodan. Las que traen el registro `reposicion` entran con un giro dorado. El movimiento vive en ManoAnimada.

signal tocada(indice: int)
signal arrastrada(pos: Vector2)  # gesto de jugar la carta elegida: deslizarla hacia arriba, hacia el mapa (PR-02)

const ANCHO := 104.0
const ALTO := 170.0
var arriba: float = 46.0  # altura de reposo de las cartas en la mano (menos en pantallas bajas)
var escala: float = 1.0  # tamaño de las cartas: en pantallas bajas (360×640) se achican para que el mapa pase el tercio (dueño, 8-dic-2026, §EF punto 6)
const PULSACION_LARGA_MS := 450  # mantener el dedo sobre una carta abre su ficha ampliada (P10)

var _pos_prev: Dictionary = {}  # id de carta -> última posición de reposo
var _sel_prev: int = -1
var _ancho_pintado: float = -1.0  # ancho con el que se pintó el abanico (horizontal): solo se repinta si cambia
var _pendiente: Array = []  # horizontal: argumentos de la primera pintada, aplazada hasta que la mano tenga su ancho
var _inicio: Vector2 = Vector2.ZERO
var _activo: bool = false
var _motor: MotorTurno
var _por_lucir: Array[String] = []  # cartas que entraron con la mano tapada (telón, noticiero, evento): se lucen al destaparse
var _ministro: String = ""
var _ficha: FichaAmpliada
var _toque: int = 0  # contador de pulsaciones: invalida el temporizador de una pulsación ya soltada
var _dedo: Vector2 = Vector2.ZERO  # última posición del dedo (de los propios eventos: fiable en teléfono y en pruebas)


func _input(ev: InputEvent) -> void:
	## Deslizar hacia arriba (≥ 70 px, más vertical que horizontal) desde la mano juega la carta elegida; tocar sigue sirviendo como respaldo.
	if ev is InputEventMouseMotion or ev is InputEventScreenDrag:
		_dedo = ev.position
		return
	if Disposicion.escritorio and ev is InputEventMouseButton and ev.button_index == MOUSE_BUTTON_RIGHT:  # Windows: clic derecho mantenido = ficha completa
		if ev.pressed:
			var sobre_c := get_viewport().gui_get_hovered_control()
			if is_visible_in_tree() and get_global_rect().has_point(ev.position) and (sobre_c == null or sobre_c == self or is_ancestor_of(sobre_c)):
				_abrir_ficha_en(ev.position)
		elif _ficha != null:
			_ficha.queue_free()
			_ficha = null
		return
	if not (ev is InputEventMouseButton and ev.button_index == MOUSE_BUTTON_LEFT):
		return
	if ev.pressed:
		var sobre := get_viewport().gui_get_hovered_control()  # si una capa (evento, tutorial) tapa la mano, el gesto no cuenta
		_activo = is_visible_in_tree() and get_global_rect().has_point(ev.position) and (sobre == null or sobre == self or is_ancestor_of(sobre))
		_inicio = ev.position
		_dedo = ev.position
		_toque += 1
		if _activo:
			var n := _toque
			get_tree().create_timer(PULSACION_LARGA_MS / 1000.0).timeout.connect(func() -> void: _pulsacion_larga(n))
	elif _ficha != null:  # soltar cierra la ficha; no juega ni desliza
		_ficha.queue_free()
		_ficha = null
		_activo = false
		_toque += 1
	elif _activo:
		_toque += 1
		_activo = false
		if ev.canceled:  # el sistema canceló el toque (llamada entrante, notificación): el gesto no cuenta
			return
		var d: Vector2 = ev.position - _inicio
		if d.y < -70.0 and absf(d.x) < absf(d.y) * 0.8 or d.length() > 70.0 and not get_global_rect().has_point(ev.position):
			arrastrada.emit(ev.position)
			if ev.position.y < get_global_rect().position.y:  # soltada hacia el mapa: si la jugada pasó, la mano ya se pintó de nuevo
				_negar_si_sigue()


func _negar_si_sigue() -> void:
	## Tras pedir jugar la elegida, la mano solo sigue igual si el motor la rechazó: la carta dice que no (el motivo va en el aviso).
	for h in get_children():
		if h is CartaUI and (h as CartaUI).elegida and not h.is_queued_for_deletion():
			ManoAnimada.negar(h as CartaUI)


func _notification(what: int) -> void:
	## La app pierde el foco o pasa a segundo plano con el dedo puesto: se anula el gesto (no se abre la ficha más tarde)
	## y se cierra la ficha si estaba abierta.
	if what in [NOTIFICATION_APPLICATION_FOCUS_OUT, NOTIFICATION_APPLICATION_PAUSED, NOTIFICATION_WM_CLOSE_REQUEST, NOTIFICATION_EXIT_TREE]:
		EnciclopediaColeccion.volcar()
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT or what == NOTIFICATION_APPLICATION_PAUSED:
		_toque += 1
		_activo = false
		if _ficha != null:
			_ficha.queue_free()
			_ficha = null


func _pulsacion_larga(n: int) -> void:
	## Sigue presionado sobre la misma carta sin moverse: abre su ficha ampliada.
	if n != _toque or not _activo or _motor == null or not is_inside_tree():
		return
	var pos := _dedo
	if pos.distance_to(_inicio) > 14.0:
		return
	_abrir_ficha_en(pos)


func _abrir_ficha_en(pos: Vector2) -> bool:
	## Abre la ficha ampliada de la carta que está en `pos` (la de encima primero: la elegida se dibuja al final). Devuelve si abrió alguna.
	if _motor == null or not is_inside_tree() or _ficha != null:
		return false
	var hijos := get_children()
	hijos.reverse()
	for c in hijos:
		if c is CartaUI and not c.is_queued_for_deletion() and (c as CartaUI).get_global_rect().has_point(pos):
			_ficha = FichaAmpliada.crear((c as CartaUI).carta, (c as CartaUI).costo, _motor.catalogo_leyes, RegistroLeyes.aviso_espera(_motor, String((c as CartaUI).carta.get("id", ""))))
			_ficha.version = ReeleccionTextos.linea_version(_motor, String((c as CartaUI).carta.get("id", "")))
			get_tree().root.add_child(_ficha)
			Feedback.vibrar(15)
			return true
	return false


static func texto_movimientos(est: EstadoSimulacion) -> String:
	## "5 mov base · aprob. +1 · asesor +1": origen de los movimientos del turno (el bono de asesores rige desde el siguiente amanecer).
	var ap := int(est.bono_mov.get("aprobacion", 0))
	var ase := int(est.bono_mov.get("asesores", 0))
	var s := Idioma.t("%d por semana") % est.pa_maximo
	if ap > 0:
		s += Idioma.t(" · aprob. +%d") % ap
	if ase > 0:
		s += Idioma.t(" · asesor +%d") % ase
	return s


const AYUDA_MOVIMIENTOS := "Movimientos disponibles (el rayo): cada carta cuesta de 1 a 3. Lo que no gastes se guarda para la semana siguiente, hasta el tope."


static func texto_pastilla(est: EstadoSimulacion, tope: int = 0) -> String:
	## Solo los movimientos disponibles, junto al rayo (pedido del usuario del 27-nov: se acumulan, así que «x/5» confunde,
	## y la palabra «movimientos» se cortaba). Con tope de ahorro, al llegar se avisa discreto: «10 · tope».
	return (Idioma.t("%d · tope") % est.pa_actual) if tope > 0 and est.pa_actual >= tope else str(est.pa_actual)


func _al_cambiar_tamano() -> void:
	if not is_inside_tree():
		return
	if not _pendiente.is_empty():  # primera pintada aplazada hasta tener tamaño: con su entrada completa
		var p := _pendiente
		_pendiente = []
		pintar(p[0], p[1], p[2], p[3])
	elif _motor != null and not _activo and absf(size.x - _ancho_pintado) > 1.0:  # no mientras se arrastra una carta
		pintar(_motor, _sel_prev, _ministro)  # la ventana cambió de ancho: las cartas se deslizan a su nuevo lugar


static func lugares_agrupados(mano: Array) -> Array[int]:
	## Dueño, 7-dic-2026 (#158, «5 si»): lugar en el abanico de cada carta de la mano, agrupadas por color de ministerio
	## (categoría, en el orden en que aparece cada una por primera vez; dentro del grupo, el orden de la mano). No toca la mano.
	var grupos: Array[String] = []
	for c in mano:
		if not grupos.has(String(c["categoria"])):
			grupos.append(String(c["categoria"]))
	var res: Array[int] = []
	res.resize(mano.size())
	var k := 0
	for g in grupos:
		for i in mano.size():
			if String(mano[i]["categoria"]) == g:
				res[i] = k
				k += 1
	return res


func pintar(motor: MotorTurno, sel: int, ministro: String = "", nuevas: Array = []) -> void:
	if Disposicion.activa() and size.x <= 0.0 and not motor.estado.mano.is_empty():  # horizontal: sin ancho real el abanico saldría mal; se espera al tamaño
		_pendiente = [motor, sel, ministro, nuevas]
		if not resized.is_connected(_al_cambiar_tamano):
			resized.connect(_al_cambiar_tamano)
		return
	_motor = motor
	_ministro = ministro
	var foto := ManoAnimada.foto(self)
	for h in get_children():
		h.queue_free()
	var est := motor.estado
	var n := est.mano.size()
	if n == 0:  # estado vacío: la zona de la mano dice qué pasa y qué hacer, en vez de quedar en blanco
		_pos_prev.clear()
		var vacio := Tema.etiqueta("Sin cartas en la mano\nTermina la semana: al empezar la próxima entran cartas nuevas.", 13, Tema.TEXTO_SUAVE)
		vacio.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		vacio.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		vacio.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		vacio.offset_left = 24.0
		vacio.offset_right = -24.0
		add_child(vacio)
		return
	if not Disposicion.activa():
		_pendiente = []  # el formato volvió a vertical antes de recibir tamaño: no se repinta con argumentos viejos
	var zona := size.x if Disposicion.activa() and size.x > 0.0 else Tema.ANCHO
	_ancho_pintado = zona  # horizontal: el abanico usa el ancho real de la columna
	if Disposicion.activa() and not resized.is_connected(_al_cambiar_tamano):
		resized.connect(_al_cambiar_tamano)  # la primera vez se pinta antes de tener tamaño: se repinta al recibirlo
	var aw := ANCHO * escala  # ancho visible de cada carta (la escala gira sobre el centro de su base)
	CartaUI.escala_mano = escala
	var paso := 0.0 if n < 2 else minf(aw * 0.8, (zona - 20.0 - aw) / float(n - 1))
	var x0 := (zona - (aw + paso * float(n - 1))) * 0.5 - (ANCHO - aw) * 0.5
	_sel_prev = sel
	var orden: Array[int] = []
	for i in range(n):
		if i != sel:
			orden.append(i)
	orden.append(sel)  # la elegida se dibuja encima
	var lugar := lugares_agrupados(est.mano)  # #158: el abanico agrupa por color de ministerio (solo el dibujo; el índice en la mano no cambia)
	var previas := _pos_prev
	_pos_prev = {}
	var prom := ManoUI.promesas_pendientes(motor)
	var cintas := PrimeraVez.cartas_nuevas(motor)  # #70: cinta «¡Nueva!» en las cartas que ves por primera vez
	EnciclopediaColeccion.ver(motor)  # las cartas a la vista quedan descubiertas en la enciclopedia
	var sugerida := SugerenciaCarta.sugerida(motor)  # #79: primera semana guiada, carta sugerida con contorno verde
	var k := 0
	var reparto := previas.is_empty()  # mano entera nueva: se reparte de izquierda a derecha
	for i in orden:
		var id := String(est.mano[i]["id"])
		var c := CartaUI.new()
		var costo := motor.costo_carta(est.mano[i], ministro)
		c.promesa = prom.has(id)  # §FB: estrella de promesa de campaña
		c.nueva = cintas.has(id)
		c.etapa = est.etapa
		c.valor_campana = ManoUI.valor_campana(motor, est.mano[i]) if est.etapa == "campana" else 0.0
		c.aviso = ManoUI.aviso_recursos(motor, est.mano[i])
		c.configurar(est.mano[i], costo)
		c.elegida = i == sel
		c.atenuada = i != sel or costo > est.pa_actual
		c.size = Vector2(ANCHO, ALTO)
		c.pivot_offset = Vector2(ANCHO * 0.5, ALTO)
		var reposo := Vector2(x0 + paso * float(lugar[i]), arriba)
		var rot := float(lugar[i] - (n - 1) * 0.5) * 5.0
		var esc := Vector2.ONE * escala
		var destino := reposo
		if i == sel:
			esc = Vector2(1.15, 1.15) * escala
			destino.y = arriba - 2.0  # sube y crece sin tapar la cabecera "Tu mano"
			rot = 0.0
		_pos_prev[id] = destino
		c.tocada.connect(func(_c: CartaUI) -> void:
			var juega := _c.elegida  # segundo toque: pide jugarla
			tocada.emit(i)
			if juega:
				_negar_si_sigue())
		add_child(c)
		if i == sugerida:
			SugerenciaCarta.marcar(c)
		ManoAnimada.colocar(c, destino, rot, esc)  # lugar final; con «Animaciones» apagado (o headless) queda así
		if not Movimiento.activo():
			continue
		if foto.has(id) and previas.has(id):
			ManoAnimada.acomodar(c, foto[id])
		else:
			ManoAnimada.repartir(c, lugar[i] if reparto else k, Vector2(zona + 24.0, arriba + 20.0), nuevas.has(id))
			k += 1
			if not _por_lucir.has(id):
				_por_lucir.append(id)
		if i == sel:
			Movimiento.mecer(c, destino.y, 3.0, 0.8)  # la elegida se mece suave tras posarse; el resto queda quieta
	if k > 0:
		_revisar_tapada.call_deferred()  # al cierre del cuadro: el telón de la semana se agrega después de pintar la mano


func _revisar_tapada() -> void:
	## Las cartas nuevas que nadie vio llegar (la semana cambia con el telón encima) dan un salto cuando la mano queda a la vista.
	var capa := ManoAnimada.capa_encima(self)
	if _por_lucir.is_empty() or capa == null:
		return
	if not ManoAnimada.tapada(self, capa):
		_por_lucir.clear()  # el reparto se vio
	elif not capa.child_exiting_tree.is_connected(_al_destapar):
		capa.child_exiting_tree.connect(_al_destapar)


func _al_destapar(_n: Node) -> void:
	_lucir_nuevas.call_deferred()


func _lucir_nuevas() -> void:
	var capa := ManoAnimada.capa_encima(self)
	if _por_lucir.is_empty() or capa == null or ManoAnimada.tapada(self, capa):
		return
	capa.child_exiting_tree.disconnect(_al_destapar)
	var k := 0
	for h in get_children():
		if h is CartaUI and not h.is_queued_for_deletion() and _por_lucir.has(String((h as CartaUI).carta.get("id", ""))):
			ManoAnimada.lucir(h as CartaUI, k)
			k += 1
	_por_lucir.clear()


static func valor_campana(motor: MotorTurno, carta: Dictionary) -> float:
	## Aprobación que suma la carta como promesa de campaña (lo mismo que MotorCartas._jugar_en_campana, sin el bono de habilidad).
	var camp: Dictionary = motor.catalogo_leyes["campana"]
	var ef_apr := 0.0
	for ef in carta.get("efectos", []):
		if String(ef["ind"]) == "aprobacion":
			ef_apr += float(ef.get("campana", ef["delta"]))
	return maxf(float(camp["piso_aprobacion_carta"]), float(camp["aprobacion_base_por_carta"]) + ef_apr)


static func aviso_recursos(motor: MotorTurno, carta: Dictionary) -> String:
	## «Sin capital» o «Sin caja» si en el gobierno la carta no se puede pagar hoy (revisión 16-dic, F3).
	var est := motor.estado
	if est.etapa != "gobierno":
		return ""
	if MotorCartas.costo_capital(carta) > est.ind("capital"):
		return Idioma.t("Sin capital")
	var caja := motor.legal.presupuesto(carta["efectos"], est)
	if not caja.is_empty() and not motor.cartas._version_viable(carta, caja):
		return Idioma.t("Sin caja")
	return ""


static func promesas_pendientes(p_motor: MotorTurno) -> Dictionary:
	## Ids de cartas que cumplen una promesa de campaña aún pendiente (solo gobernando): {id: true}.
	var r := {}
	if p_motor.estado.etapa == "gobierno":
		for p in p_motor.estado.promesas_pendientes():
			r[String(p["carta_id"])] = true
	return r
