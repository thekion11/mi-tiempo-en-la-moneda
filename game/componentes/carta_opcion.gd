class_name CartaOpcion
extends PanelContainer
## Opción de una decisión dibujada como carta (§FB, dueño 12-dic-2026: «cuando se toman decisiones en tipo formulario siento que son feos, el
## juego debe hacer incluso que las opciones que hoy son formularios pasen a ser cartas»). Carta crema con borde dorado: número de opción,
## marcas (riesgo, efecto a futuro), el texto de la opción y fichas con hacia dónde mueve cada indicador (sin cifras exactas, como antes).
## Se toca una vez para elegir. Solo presentación: quien la crea decide qué hace `pressed`. Un botón plano «Opcion<k>» cubre la carta (zona táctil,
## foco de teclado y lector de pantalla); la carta es un PanelContainer para que el texto y las fichas midan bien su ancho.

signal elegida  # al instante del toque: aquí se registra la decisión (si la app muere durante el resalte, no se pierde)
signal pressed  # tras el resalte: aquí se cierra la hoja

const RESALTE := 0.2  # segundos entre elegir y resolver: se ve qué carta elegiste
const APAGADA := 0.3

const NOMBRES := {"aprobacion": "Aprobación", "capital": "Capital", "cohesion": "Cohesión", "fiscal": "Fiscal", "riesgo_ejecucion": "Riesgo", "viviendas_anio": "Viviendas", "tension": "Tensión con el vecino"}


static func crear(op: Dictionary, k: int, destacada: bool = false, pos: int = -1) -> CartaOpcion:
	## Carta para la opción `op` ({texto, efectos?, riesgo?, diferido?, cadena?, nota?}) con índice `k` en el dato (desde 0); `pos` es el lugar en que se
	## muestra (el número «OPCIÓN n»), por defecto el mismo `k`.
	var c := CartaOpcion.new()
	c.name = "CartaOpcion%d" % k
	c.custom_minimum_size = Vector2(0, 72)
	c.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var borde := Tema.ORO if destacada else Tema.ORO.lerp(Tema.CREMA, 0.45)
	c.add_theme_stylebox_override("panel", _caja(Tema.CREMA, borde, 2))
	var b := Button.new()
	b.name = "Opcion%d" % k
	b.flat = true
	b.accessibility_name = String(op.get("texto", ""))
	b.tooltip_text = String(op.get("texto", ""))
	b.focus_mode = Control.FOCUS_ALL
	b.custom_minimum_size = Vector2(Tema.TACTIL, Tema.TACTIL)
	for e in ["normal", "hover", "pressed", "disabled"]:
		b.add_theme_stylebox_override(e, StyleBoxEmpty.new())
	b.add_theme_stylebox_override("focus", Tema.foco())
	b.mouse_entered.connect(func() -> void: c.add_theme_stylebox_override("panel", _caja(Tema.CREMA.lerp(Tema.ORO, 0.12), Tema.ORO, 3)))
	b.mouse_exited.connect(func() -> void: c.add_theme_stylebox_override("panel", _caja(Tema.CREMA, borde, 2)))
	b.pressed.connect(c._elegir)
	var m := MarginContainer.new()
	m.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for lado in ["left", "right"]:
		m.add_theme_constant_override("margin_" + lado, 14)
	for lado in ["top", "bottom"]:
		m.add_theme_constant_override("margin_" + lado, 9)
	var v := VBoxContainer.new()
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.add_theme_constant_override("separation", 4)
	var marcas: Array[String] = [Idioma.t("OPCIÓN %d") % ((k if pos < 0 else pos) + 1)]
	if op.has("riesgo"):
		marcas.append(Idioma.t("CON RIESGO"))
	if op.has("diferido") or op.has("cadena"):
		marcas.append(DuracionEfecto.marca_opcion(op).to_upper())  # #155: cuántas semanas tarda (antes «EFECTO A FUTURO»)
	if op.get("ingenio", false):
		marcas.append(Idioma.t("SALIDA INGENIOSA"))  # §DT-3: rinde más si respondes a tiempo (antes el texto empezaba con «Ingenio:»)
	var cab := Tema.etiqueta(" · ".join(marcas), 10, Tema.ROJO if op.has("riesgo") else Tema.GRIS_CLARO, true)
	cab.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.add_child(cab)
	var tit := Tema.etiqueta(String(op.get("texto", "")), 14, Tema.TINTA, true)
	tit.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.add_child(tit)
	var fichas := HFlowContainer.new()
	fichas.mouse_filter = Control.MOUSE_FILTER_IGNORE
	fichas.add_theme_constant_override("h_separation", 6)
	fichas.add_theme_constant_override("v_separation", 4)
	for f in efectos_resumidos(op.get("efectos", [])):
		fichas.add_child(_ficha(String(f[0]), bool(f[1])))
	var votos: Array = op.get("votos", [])  # jugadas de la oposición (§C5-2): votos que gana o pierde tu proyecto
	if not votos.is_empty():
		fichas.add_child(_ficha(Idioma.t("Votos en el Congreso %s") % ("↑" if float(votos[0]) > 0.0 else "↓"), float(votos[0]) > 0.0))
	if op.has("nota"):  # cartas ciudadanas (§VC): qué cuesta o qué arriesgas, en palabras
		var nota := Tema.etiqueta(String(op["nota"]), 12, Tema.GRIS_CLARO)
		nota.mouse_filter = Control.MOUSE_FILTER_IGNORE
		v.add_child(nota)
	elif fichas.get_child_count() == 0:
		fichas.add_child(_ficha(Idioma.t("Sin cambios inmediatos"), true, true))
	v.add_child(fichas)
	m.add_child(v)
	c.add_child(m)
	c.add_child(b)  # encima: el toque en cualquier parte de la carta la elige
	return c


func _ready() -> void:
	## Entra ladeada y se endereza, una tras otra (el fundido y el tamaño los pone quien arma la hoja, Movimiento.escalonar).
	if not Movimiento.intenso():
		return
	rotation_degrees = -2.5 if get_index() % 2 == 0 else 2.5
	create_tween().tween_property(self, "rotation_degrees", 0.0, 0.34).set_delay(Movimiento.PASO * float(mini(get_index(), 12))).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func _elegir() -> void:
	## Avisa `elegida` de inmediato; la carta se enciende y las demás se apagan un instante; después avisa `pressed`, una sola vez: mientras tanto ningún
	## otro toque cuenta, ni sobre otra carta. Sin animaciones avisa de inmediato.
	var grupo := get_parent()
	if grupo == null or grupo.has_meta("_opcion_elegida"):
		return
	if not Movimiento.activo():
		elegida.emit()
		pressed.emit()
		return
	grupo.set_meta("_opcion_elegida", true)
	elegida.emit()
	add_theme_stylebox_override("panel", _caja(Tema.CREMA.lerp(Tema.ORO, 0.35), Tema.ORO, 4))
	var tw := create_tween().set_parallel(true).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	for h in grupo.get_children():
		if h is CartaOpcion and h != self:  # self_modulate y no modulate: la entrada escalonada puede ir aún a medio camino
			tw.tween_property(h, "self_modulate:a", APAGADA, RESALTE * 0.7)
			tw.tween_property(h.get_child(0), "modulate:a", APAGADA, RESALTE * 0.7)
	if Movimiento.intenso():
		tw.tween_method(func(t: float) -> void:
			pivot_offset = size * 0.5
			scale = Vector2.ONE * (1.0 + 0.035 * sin(t * PI)), 0.0, 1.0, RESALTE)
	tw.chain().tween_interval(0.01)
	tw.chain().tween_callback(func() -> void:
		grupo.remove_meta("_opcion_elegida")
		pressed.emit())


static func efectos_resumidos(efectos: Array) -> Array:
	## [[texto, bueno]]: hacia dónde mueve cada indicador (↑ sube, ↓ baja; doble flecha si es un cambio grande), sin cambios menores a 0,5.
	var out: Array = []
	for e in efectos:
		var d := float(e["delta"])
		if absf(d) < 0.5:
			continue
		var ind := String(e["ind"])
		var flecha := ("↑" if d > 0.0 else "↓").repeat(2 if absf(d) >= 3.0 else 1)
		var bueno := d > 0.0 if not ind in ["riesgo_ejecucion", "tension"] else d < 0.0
		out.append(["%s %s" % [(RotuloIndicador.largo() if ind == "aprobacion" else Idioma.t(String(NOMBRES.get(ind, TableroGabinete.NOMBRES_IND.get(ind, ind))))), flecha], bueno])
	return out


static func _ficha(texto: String, bueno: bool, neutra: bool = false) -> PanelContainer:
	var p := PanelContainer.new()
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var fondo := Tema.CREMA.lerp(Tema.OCEANO, 0.1) if neutra else (Tema.SUBE.lerp(Tema.CREMA, 0.72) if bueno else Tema.BAJA.lerp(Tema.CREMA, 0.68))
	var sb := Tema.caja(fondo, 9)
	sb.content_margin_left = 8.0
	sb.content_margin_right = 8.0
	sb.content_margin_top = 2.0
	sb.content_margin_bottom = 2.0
	p.add_theme_stylebox_override("panel", sb)
	var l := Tema.etiqueta_corta(texto, 11, Tema.GRIS_CLARO if neutra else (Tema.bien_tinta() if bueno else Tema.mal_tinta()), false, 600)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	p.add_child(l)
	return p


static func _caja(fondo: Color, borde: Color, grosor: int) -> StyleBoxFlat:
	var sb := Tema.caja(fondo, 16, borde, grosor)
	sb.shadow_color = Color(Color.BLACK, 0.25)
	sb.shadow_size = 6
	sb.shadow_offset = Vector2(0, 3)
	return sb
