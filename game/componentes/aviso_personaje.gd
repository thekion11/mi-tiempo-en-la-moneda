class_name AvisoPersonaje
extends Control
## Aviso breve con un personaje de pixel art (mejoras #68 y #81 de docs/MEJORAS_PRUEBA_03DIC.md; §FB, dueño 12-dic-2026: «los
## personajes deben tener forma física y esta debe interactuar con el jugador»). Un busto chico y una burbuja crema de una o dos
## líneas, arriba a la izquierda bajo el aviso dorado. No bloquea nada: todo el aviso ignora el ratón y los toques, así el mapa
## y la mano siguen respondiendo debajo. Se va solo a los pocos segundos (más con Ajustes › «Avisos más largos»).
## Gestos: «asentir» (cabecea, contento) y «negar» (sacude la cabeza, preocupado). Con Ajustes › «Reducir movimiento», sin
## animaciones o con ahorro de batería aparece y se va sin moverse. Si llega otro aviso con uno en pantalla, espera su turno.
## Reutilizable: AvisoPersonaje.mostrar(capa, Elenco.linea(rol, texto), gesto). Solo presentación.

const ANCHO_MAX := 340.0
const ESCALA := 2  # px por pixel del busto (32 × 36): 64 × 72 px
const ARRIBA := 172.0  # bajo el aviso dorado (Toast, y = 112) y la cabecera del día
const IZQUIERDA := 12.0
const MAX_COLA := 3  # avisos en espera; los demás se descartan (son ayudas, no información única)
const TAM_TEXTO := 13
const COLA_BURBUJA := 9.0  # largo de la punta de la burbuja hacia el busto

## Pruebas headless: en una prueba sin pantalla el aviso no aparece salvo que la prueba lo pida (tests/test_avisos_personaje.gd).
static var en_pruebas := false

var linea: Dictionary = {}
var gesto: String = ""
var _cola: Array = []
var _cerrando := false
var _soporte: Control
var _busto: PersonajePixel
var _burbuja: PanelContainer
var _nombre: Label
var _texto: Label
var _punta: Control
var _tw: Tween


## ¿Puede aparecer un aviso? (no en pruebas headless que no lo pidan).
static func permitido() -> bool:
	return en_pruebas or DisplayServer.get_name() != "headless"


## Muestra `p_linea` ({"quien", "rol", "cargo", "texto"} y, si se quiere, "emocion"; ver Elenco.linea) sobre `host`. Si ya hay un
## aviso en ese host, la línea queda en su cola y sale después. Devuelve el aviso que la mostrará (null si no se puede).
static func mostrar(host: Control, p_linea: Dictionary, p_gesto: String = "") -> AvisoPersonaje:
	if host == null or not is_instance_valid(host) or not permitido() or String(p_linea.get("texto", "")).is_empty():
		return null
	var vivo := actual(host)
	if vivo != null:
		if vivo._cola.size() < MAX_COLA:
			vivo._cola.append([p_linea, p_gesto])
		return vivo
	var a := AvisoPersonaje.new()
	a.linea = p_linea
	a.gesto = p_gesto
	host.add_child(a)
	return a


## Aviso en pantalla en `host` (null si no hay).
static func actual(host: Node) -> AvisoPersonaje:
	if host == null:
		return null
	for h in host.get_children():
		if h is AvisoPersonaje and not (h as AvisoPersonaje)._cerrando and not h.is_queued_for_deletion():
			return h
	return null


## Segundos a la vista: según el largo del texto (2,5 a 6 s), el doble con «Avisos más largos».
static func duracion_para(texto: String) -> float:
	return clampf(float(texto.length()) * 0.045, 2.5, 6.0) * (2.0 if Ajustes.avisos_largos else 1.0)


# --- delegación (#68) --------------------------------------------------------------------------------------------------

## Carta delegada: el ministro asiente (salió bien) o niega (falló, a medias o con polémica). Devuelve el texto del aviso dorado
## de siempre (Feedback.texto_delegacion), para que PantallaDia lo muestre en una sola línea.
static func delegacion(host: Control, r: Dictionary) -> String:
	if bool(r.get("ok", false)):
		mostrar(host, linea_delegacion(r), gesto_delegacion(r))
	return Feedback.texto_delegacion(r)


## true si la carta delegada salió bien (sin fallo, anulación ni escándalo).
static func delegacion_bien(r: Dictionary) -> bool:
	return not (bool(r.get("fallo", false)) or bool(r.get("anulada", false)) or bool(r.get("escandalo", false)))


## «asentir» o «negar» según cómo salió la carta delegada.
static func gesto_delegacion(r: Dictionary) -> String:
	return "asentir" if delegacion_bien(r) else "negar"


## La frase del ministro, en primera persona y corta (una línea de burbuja).
static func linea_delegacion(r: Dictionary) -> Dictionary:
	if r.get("linea_personaje") is Dictionary and not (r["linea_personaje"] as Dictionary).is_empty():
		return r["linea_personaje"]  # la línea del ministro según su ánimo (LineasPersonajes, desde el panel de delegar)
	var quien := String(r.get("ministro_alias", "")).strip_edges()
	var carta := String(r.get("titulo_carta", ""))
	var cual := "«%s»" % Idioma.t(carta) if carta != "" else Idioma.t("la carta")
	var texto := Idioma.t("Listo: %s ya está en marcha.") % cual
	if bool(r.get("escandalo", false)):
		texto = Idioma.t("Me enredé con %s. Fue un error mío.") % cual
	elif bool(r.get("anulada", false)):
		texto = Idioma.t("No pude sacar adelante %s. Lo siento.") % cual
	elif bool(r.get("fallo", false)):
		texto = Idioma.t("Salió a medias: %s rindió menos.") % cual
	var l := Elenco.linea("ministro", texto, quien)
	l["id"] = String(r.get("ministro_id", ""))
	if quien == "":
		l["quien"] = Idioma.t("Tu ministro")
	var cartera := String(r.get("ministro_cartera", ""))
	l["cargo"] = cartera if cartera != "" else Idioma.t("Gabinete")
	l["emocion"] = "contento" if delegacion_bien(r) else "preocupado"
	return l


# --- el aviso ----------------------------------------------------------------------------------------------------------

func _init() -> void:
	name = "AvisoPersonaje"
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_meta("sin_tapa", true)  # se muestra y se va solo: Tapa no lo toca (como el aviso dorado)
	_armar()


func _armar() -> void:
	_soporte = Control.new()
	_soporte.name = "Soporte"
	_soporte.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_soporte.custom_minimum_size = Vector2(PersonajePixel.COLUMNAS * ESCALA, PersonajePixel.FILAS * ESCALA)
	_soporte.size = _soporte.custom_minimum_size
	add_child(_soporte)
	_busto = PersonajePixel.new()
	_busto.name = "Busto"
	_busto.escala = ESCALA
	_soporte.add_child(_busto)
	_punta = Control.new()
	_punta.name = "Punta"
	_punta.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_punta.draw.connect(_dibujar_punta)
	add_child(_punta)
	_burbuja = PanelContainer.new()
	_burbuja.name = "Burbuja"
	_burbuja.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var sb := Tema.caja(Tema.CREMA, 14, Tema.OCEANO.lerp(Color.BLACK, 0.45), 2)
	sb.content_margin_left = 12
	sb.content_margin_right = 12
	sb.content_margin_top = 7
	sb.content_margin_bottom = 8
	sb.shadow_color = Color(Color.BLACK, 0.3)
	sb.shadow_size = 6
	sb.shadow_offset = Vector2(0, 3)
	_burbuja.add_theme_stylebox_override("panel", sb)
	add_child(_burbuja)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 2)
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_burbuja.add_child(v)
	_nombre = Tema.etiqueta_corta("", 11, Tema.ROJO.lerp(Color.BLACK, 0.25), true)
	_nombre.name = "Nombre"
	_nombre.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	v.add_child(_nombre)
	_texto = Tema.etiqueta("", TAM_TEXTO, Tema.TINTA, false, 600)
	_texto.offset_right = 0.0  # la burbuja se mide al entrar: sin ancho previo (Tema.etiqueta)
	_texto.name = "Texto"
	v.add_child(_texto)


func _ready() -> void:
	_poner(linea, gesto)


## Texto que se ve ahora en la burbuja.
func texto() -> String:
	return _texto.text


## Busto del personaje que habla (para pruebas y para quien quiera cambiarle la emoción).
func busto() -> PersonajePixel:
	return _busto


## Líneas que esperan su turno.
func en_cola() -> int:
	return _cola.size()


func _poner(l: Dictionary, g: String) -> void:
	linea = l
	gesto = g
	_busto.id = String(l.get("id", ""))
	_busto.nombre = String(l.get("quien", ""))
	_busto.rol = String(l.get("rol", ""))
	var emo := String(l.get("emocion", ""))
	if emo == "":
		emo = "contento" if g == "asentir" else ("preocupado" if g == "negar" else "")
	if emo == "":
		_busto.emocion_de_estado()  # sin gesto ni emoción en la línea: el ánimo del personaje en la partida
	else:
		_busto.emocion(emo)
	var cargo := Idioma.t(String(l.get("cargo", "")))  # revisión 0.10.0: en inglés el cargo también se traduce
	_nombre.text = String(l.get("quien", "")) + (" · " + cargo if cargo != "" else "")
	_texto.text = String(l.get("texto", ""))
	accessibility_name = "%s: %s" % [_nombre.text, _texto.text]  # R2-interfaz: el lector de pantalla lee quién habla y qué dice
	set("accessibility_live", 1)  # cortés: se anuncia sin cortar lo que se está leyendo
	Voces.hablar(Voces.clave(l), _busto.emocion_actual(), _texto.text)  # voz corta del personaje, con pausa (no en cada aviso)
	_colocar()
	if _tw != null and _tw.is_valid():
		_tw.kill()
	_soporte.position = Vector2.ZERO
	modulate.a = 1.0
	var animar := Movimiento.activo() and not Ajustes.reducir
	_busto.hablando = animar
	_tw = create_tween()
	if animar:
		modulate.a = 0.0
		_tw.tween_property(self, "modulate:a", 1.0, 0.18)
		_gesto(_tw, g)
		_tw.tween_callback(func() -> void: _busto.hablando = false)
	_tw.tween_interval(duracion_para(_texto.text))
	if animar:
		_tw.tween_property(self, "modulate:a", 0.0, 0.25)
	_tw.tween_callback(_siguiente)


func _gesto(tw: Tween, g: String) -> void:
	## Asentir: dos cabeceos hacia abajo. Negar: tres sacudidas a los lados. Ambos vuelven al lugar.
	match g:
		"asentir":
			for k in range(2):
				tw.tween_property(_soporte, "position:y", 4.0, 0.12).set_trans(Tween.TRANS_SINE)
				tw.tween_property(_soporte, "position:y", 0.0, 0.14).set_trans(Tween.TRANS_SINE)
		"negar":
			for k in range(3):
				tw.tween_property(_soporte, "position:x", -4.0, 0.07)
				tw.tween_property(_soporte, "position:x", 4.0, 0.09)
			tw.tween_property(_soporte, "position:x", 0.0, 0.07)
		_:
			tw.tween_interval(0.3)


func _siguiente() -> void:
	## Pasa a la línea en espera o se cierra.
	if not _cola.is_empty():
		var sig: Array = _cola.pop_front()
		_poner(sig[0], String(sig[1]))
		return
	cerrar()


## Cierra el aviso ya (una sola vez).
func cerrar() -> void:
	if _cerrando:
		return
	_cerrando = true
	_busto.hablando = false
	if _tw != null and _tw.is_valid():
		_tw.kill()
	queue_free()


func _notification(what: int) -> void:
	if what == NOTIFICATION_PARENTED or what == NOTIFICATION_RESIZED:
		_colocar.call_deferred()


func _colocar() -> void:
	if not is_inside_tree():
		return
	var padre := get_parent() as Control
	var area := padre.size if padre != null and padre.size.x > 0.0 else get_viewport_rect().size
	var alto_busto := float(PersonajePixel.FILAS * ESCALA)
	var ancho_busto := float(PersonajePixel.COLUMNAS * ESCALA)
	var ancho := minf(ANCHO_MAX, area.x - IZQUIERDA * 2.0)
	var bw := maxf(120.0, ancho - ancho_busto - COLA_BURBUJA)
	_texto.custom_minimum_size.x = bw - 24.0  # márgenes de la burbuja: el alto del texto con ajuste de línea se mide a este ancho
	_nombre.custom_minimum_size.x = bw - 24.0
	_burbuja.custom_minimum_size.x = bw
	_burbuja.size = Vector2(bw, 0.0)
	var bh := _burbuja.get_combined_minimum_size().y
	_burbuja.size = Vector2(bw, bh)
	var alto := maxf(alto_busto, bh)
	size = Vector2(ancho_busto + COLA_BURBUJA + bw, alto)
	position = Vector2(IZQUIERDA, posicion_y(padre, area.y, alto))
	_busto.position = Vector2(0.0, alto - alto_busto)
	_burbuja.position = Vector2(ancho_busto + COLA_BURBUJA, 0.0)
	_punta.position = Vector2(ancho_busto - 2.0, 0.0)
	_punta.size = Vector2(COLA_BURBUJA + 4.0, alto)
	_punta.queue_redraw()


static func posicion_y(padre: Control, alto_area: float, alto: float) -> float:
	## Altura del aviso. R2-interfaz: en la pantalla del día la capa marca un ancla (la mano: el aviso aparece sobre las cartas, sin
	## tapar el mapa ni la lista de regiones) y el botón principal, que el aviso nunca tapa.
	var y := minf(ARRIBA + Tema.margen_superior(0.0), maxf(0.0, alto_area - alto - 12.0))
	if padre == null:
		return y
	var base := padre.get_global_rect().position
	var ancla: Variant = padre.get_meta("ancla_aviso", null)
	if ancla is Control and is_instance_valid(ancla) and (ancla as Control).is_visible_in_tree() and (ancla as Control).size.y > 0.0:
		y = (ancla as Control).get_global_rect().position.y - base.y + 6.0
	var boton: Variant = padre.get_meta("zona_principal", null)
	if boton is Control and is_instance_valid(boton) and (boton as Control).is_visible_in_tree():
		y = minf(y, (boton as Control).get_global_rect().position.y - base.y - alto - 6.0)
	return maxf(0.0, y)


func _dibujar_punta() -> void:
	## Punta de la burbuja hacia la cara del busto.
	var y := clampf(float(PersonajePixel.FILAS * ESCALA) * 0.4 + (size.y - PersonajePixel.FILAS * ESCALA), 12.0, maxf(12.0, _burbuja.size.y - 12.0))
	var borde := Tema.OCEANO.lerp(Color.BLACK, 0.45)
	var x1 := COLA_BURBUJA + 4.0
	var pts := PackedVector2Array([Vector2(x1, y - 7.0), Vector2(x1, y + 7.0), Vector2(0.0, y)])
	_punta.draw_colored_polygon(pts, Tema.CREMA)
	_punta.draw_line(Vector2(x1 - 1.0, y - 7.0), Vector2(0.0, y), borde, 2.0, true)
	_punta.draw_line(Vector2(x1 - 1.0, y + 7.0), Vector2(0.0, y), borde, 2.0, true)
