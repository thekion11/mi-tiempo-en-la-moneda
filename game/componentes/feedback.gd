class_name Feedback
extends RefCounted
## Sonido, vibración y textos flotantes. Respeta Ajustes; si faltan los audios o no hay dispositivo de audio, no hace nada.

static var _jugadores: Dictionary = {}  # nombre -> AudioStreamPlayer
static var _ultimo: Dictionary = {}  # nombre -> ms del último disparo (evita el mismo sonido doble encadenado)
const ANTIRREBOTE_MS := 120  # dos disparos del mismo sonido más juntos que esto suenan como uno solo
const SONIDOS := ["toque", "jugar", "exito", "alerta", "evento", "decision", "turno", "error", "pluma", "mazo",
	"ley_aprobada", "ley_rechazada", "fanfarria", "multitud", "crisis", "logro",
	"panel", "carta", "encuesta", "pagina", "camara", "urna", "monedas", "campanilla", "tren", "bus"]  # pluma y mazo: ítems 206 y 207; ley_*: ítem 50; fanfarria: 54;
	# multitud: 69; crisis (inicio de una crisis) y logro: Fondo Audiovisual, punto 5; panel a monedas: §R11 (acciones frecuentes sin sonido propio);
	# campanilla, tren y bus: inauguraciones (ítem 50 de la semana del 29-dic)
## §R11: mezcla. Todos los .wav salen al mismo pico (-2 dBFS), pero no suenan igual de fuerte: los cortos y frecuentes (toque, panel,
## carta) van más bajos para no cansar y los largos y llenos (multitud, fanfarria, crisis) algo más bajos que el resto para no tapar la
## música ni las voces. Sin entrada: VOLUMEN_EFECTO dB.
const VOLUMEN_EFECTO := -6.0
const VOLUMENES := {"toque": -11.0, "panel": -13.0, "carta": -11.0, "encuesta": -9.0, "pagina": -9.0, "camara": -8.0, "monedas": -9.0,
	"decision": -7.0, "multitud": -9.0, "fanfarria": -7.0, "crisis": -7.0, "urna": -6.0,
	"campanilla": -8.0, "tren": -8.0, "bus": -8.0}
static var _ultimo_cualquiera := -1000  # ms del último sonido de cualquier tipo (el toque genérico de botón no se encima a otro)
const TOQUE_LIBRE_MS := 60  # el toque genérico solo suena si en este lapso no sonó nada (el botón ya tenía su propio sonido)


static func iniciar(raiz: Node) -> void:
	for n in SONIDOS:
		var ruta := "res://game/audio/%s.wav" % n
		if not ResourceLoader.exists(ruta) or _jugadores.has(n) and is_instance_valid(_jugadores[n]):
			continue
		var p := AudioStreamPlayer.new()
		p.stream = load(ruta)
		p.volume_db = float(VOLUMENES.get(n, VOLUMEN_EFECTO))
		AjustesEscritorio.asegurar_bus_efectos()  # ítem 204: bus propio de efectos en todas las plataformas (en Windows con volumen en Ajustes)
		p.bus = AjustesEscritorio.BUS_EFECTOS
		raiz.add_child(p)
		_jugadores[n] = p


static func sonar(nombre: String) -> void:
	if Ajustes.sonido and _jugadores.has(nombre) and is_instance_valid(_jugadores[nombre]):
		var ahora := Time.get_ticks_msec()
		if ahora - int(_ultimo.get(nombre, -ANTIRREBOTE_MS)) < ANTIRREBOTE_MS:
			return  # p. ej. el noticiero y el primer evento que llega justo detrás
		_ultimo[nombre] = ahora
		_ultimo_cualquiera = ahora
		var p := _jugadores[nombre] as AudioStreamPlayer
		if nombre == "toque":  # ítem 209: tono ±5 % para que el toque repetido no canse (solo presentación, fuera de la simulación)
			p.pitch_scale = randf_range(0.95, 1.05)
		p.play()


static func enganchar(b: BaseButton) -> void:
	## Toque genérico para todo botón (main.gd lo engancha al crearse): suena al soltar, en diferido, y solo si el propio botón no hizo
	## sonar nada (decision, exito, …). Un botón con el metadato «sin_sonido» queda en silencio.
	if b.has_meta("_toque") or b.has_meta("sin_sonido"):
		return
	b.set_meta("_toque", true)
	b.pressed.connect(func() -> void: _toque_generico.call_deferred())


static func _toque_generico() -> void:
	if Time.get_ticks_msec() - _ultimo_cualquiera >= TOQUE_LIBRE_MS:
		sonar("toque")


static func vibrar(ms: int = 30) -> void:
	if Ajustes.vibracion and OS.has_feature("android"):  # Input.vibrate_handheld solo vibra en el teléfono (§EF punto 3)
		Input.vibrate_handheld(ms)


static func flotante(padre: Control, texto: String, pos: Vector2, color: Color = Tema.CREMA) -> void:
	## Texto que sube y se desvanece (lo que cambió una carta). Sin animaciones activadas, no se muestra.
	if not Movimiento.activo() or texto == "":  # mismo criterio que el resto (Ajustes, headless y pruebas forzadas)
		return
	var l := Tema.etiqueta(texto, 14, color, true)
	l.custom_minimum_size.x = minf(260.0, maxf(120.0, padre.size.x - pos.x - 12.0))  # sin ancho, el texto se partía letra por letra (auditoría 13-dic-2026)
	l.add_theme_color_override("font_outline_color", Tema.OCEANO)
	l.add_theme_constant_override("outline_size", 4)
	l.position = Vector2(clampf(pos.x, 8.0, maxf(8.0, padre.size.x - l.custom_minimum_size.x - 8.0)), pos.y)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	padre.add_child(l)
	var tw := l.create_tween().set_parallel(true)
	tw.tween_property(l, "position:y", pos.y - 70.0, 1.1).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tw.tween_property(l, "modulate:a", 0.0, 1.1).set_delay(0.35)
	tw.chain().tween_callback(l.queue_free)


static func tras_jugar(capa: Control, r: Dictionary, cambios: String, pos: Vector2 = Vector2(110, 430)) -> void:
	## Sonido, vibración y número flotante al jugar una carta (según salga bien, mal o con escándalo).
	if bool(r.get("escandalo", false)) or bool(r.get("salio_mal", false)):
		sonar("alerta")
		vibrar(60)
	else:
		sonar("jugar")
		vibrar(20)
	flotante(capa, cambios, pos, Tema.bien() if not bool(r.get("salio_mal", false)) else Tema.mal())


static func sello(capa: Control, texto: String, color: Color = Tema.ORO) -> void:
	## Mejora #61: sello que cae sobre la pantalla al delegar (se estampa grande, asienta y se desvanece). Sin animaciones, no se muestra.
	if not Movimiento.intenso() or capa == null:
		return
	var l := Tema.etiqueta_corta(texto, 26, Tema.CREMA if color == Tema.ROJO else color, true)  # el rojo va en el borde: contraste ≥ 4,5:1
	l.add_theme_stylebox_override("normal", Tema.caja(Color(Tema.OCEANO, 0.85), 8, color, 3))
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	l.rotation = deg_to_rad(-8.0)
	capa.add_child(l)
	l.position = capa.size * 0.5 - l.get_combined_minimum_size() * 0.5
	l.pivot_offset = l.get_combined_minimum_size() * 0.5
	l.scale = Vector2.ONE * 1.8
	l.modulate.a = 0.0
	var tw := l.create_tween()
	tw.set_parallel(true)
	tw.tween_property(l, "scale", Vector2.ONE, 0.18).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tw.tween_property(l, "modulate:a", 1.0, 0.12)
	tw.chain().tween_interval(0.6)
	tw.chain().tween_property(l, "modulate:a", 0.0, 0.35)
	tw.chain().tween_callback(l.queue_free)
	vibrar(25)


static func texto_delegacion(r: Dictionary) -> String:
	## §FB (dueño, 12-dic-2026: «se deben mejorar las notificaciones, ser mas especificas»): aviso de una carta delegada con quién la ejecutó,
	## qué carta era, cómo salió y cuántas delegaciones quedan esta semana.
	var quien := String(r.get("ministro_alias", ""))
	quien = quien if quien != "" else Idioma.t("El ministro")
	var carta := " «%s»" % String(r["titulo_carta"]) if String(r.get("titulo_carta", "")) != "" else ""
	var n := int(r.get("quedan_delegaciones", -1))
	var quedan := "" if n < 0 else (Idioma.t(" No te quedan delegaciones esta semana.") if n == 0 else (Idioma.t(" Te queda 1 delegación esta semana.") if n == 1 else Idioma.t(" Te quedan %d delegaciones esta semana.") % n))
	if bool(r.get("escandalo", false)):
		return Idioma.t("Polémica ministerial: %s se enredó con%s. Pierdes aprobación y capital.%s") % [quien, carta, quedan]
	if bool(r.get("anulada", false)):
		return Idioma.t("%s no ejecutó%s: la carta se perdió.%s") % [quien, carta, quedan]
	if bool(r.get("fallo", false)):
		return Idioma.t("%s ejecutó%s a medias: efecto reducido.%s") % [quien, carta, quedan]
	return Idioma.t("%s ejecutó%s por menos movimientos que jugarla.%s") % [quien, carta, quedan]  # R1-equilibrio: delegar ya no es gratis
