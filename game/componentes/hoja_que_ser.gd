class_name HojaQueSer
extends Control
## «¿Qué quieres ser ahora?» (diseño «Qué ser al dejar La Moneda», 24-dic-2026; §R21 y §R22): cuando de verdad dejas La Moneda (mandato
## completo o gobierno caído, sin reelección), el botón principal del fin abre esta hoja con los caminos: liderar la oposición (o romper con
## tu sector si sigue gobernando), mirar desde fuera (la etapa de expresidente) y volver al inicio. Arriba dice quién gobierna. Solo
## presentación: cada camino llama a la señal que ya usaba la pantalla de fin.

var motor: MotorTurno
var caminos: Dictionary = {}  # id -> Callable: "oposicion", "mirar", "inicio" (y los que sume otra regla)


static func aplica(m: MotorTurno) -> bool:
	## ¿Se abre la hoja al seguir? Tras un gobierno cerrado sin reelección posible y con la etapa de expresidente disponible y sin empezar.
	return m.estado.etapa in ["fin_mandato", "crisis"] and m.mod.expres.disponible() and m.mod.expres.estado().is_empty() \
			and not (m.estado.etapa == "fin_mandato" and m.mod.reeleccion.podra_postular())


static func crear(p_motor: MotorTurno, p_caminos: Dictionary) -> HojaQueSer:
	var h := HojaQueSer.new()
	h.name = "HojaQueSer"
	h.motor = p_motor
	h.caminos = p_caminos
	h.set_meta("atras", h.queue_free)  # botón Atrás de Android
	return h


static func quien_gobierna(m: MotorTurno) -> String:
	## Línea de arriba: tu sector, el otro sector o, tras una caída, quién ocupa tu oficina.
	if m.estado.etapa == "crisis":
		return Idioma.t("Tu gobierno no llegó al final. Otro sector ocupa ahora tu oficina.")
	return Idioma.t("Gobierna tu sector: tu candidato asumió con tu apoyo.") if SucesionCarrera.sector_propio(m) else Idioma.t("Gobierna el otro sector: asumió con un programa distinto al tuyo.")


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	var velo := ColorRect.new()
	velo.color = Color(0.02, 0.07, 0.12, 0.78)
	velo.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	velo.gui_input.connect(func(ev: InputEvent) -> void:
		if ev is InputEventMouseButton and ev.pressed:
			queue_free())
	add_child(velo)
	var col := FilasUI.col(10)
	col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	col.add_child(Tema.etiqueta(Idioma.t("DESPUÉS DE LA MONEDA"), 10, Tema.ORO, true))
	col.add_child(Tema.etiqueta(Idioma.t("¿Qué quieres ser ahora?"), 18, Tema.TEXTO, true))
	col.add_child(_texto(quien_gobierna(motor), Tema.TEXTO))
	if SucesionCarrera.rompe(motor):
		col.add_child(_texto(Idioma.t("Tu sector gobierna: no puedes ser oposición sin romper con él."), Tema.TEXTO_SUAVE))
		col.add_child(_camino("oposicion", "Romper con tu sector", "Pierdes cohesión y algunos te llamarán desleal."))
	else:
		col.add_child(_camino("oposicion", "Liderar la oposición", "Un año para fiscalizar, armar alianzas y preparar la vuelta."))
	col.add_child(_camino("mirar", "Mirar desde fuera", "Dos años para ver qué hacen con lo que dejaste."))
	if caminos.has("cargo"):
		col.add_child(_camino("cargo", "Buscar otro cargo público", "Vuelves a la calle a pedir votos."))
	col.add_child(_camino("inicio", "Volver al inicio", "Terminar aquí esta partida."))
	var cerrar := Tema.boton_secundario(Idioma.t("Ahora no"))
	cerrar.name = "Cerrar"
	cerrar.pressed.connect(queue_free)
	col.add_child(cerrar)
	var sc := ScrollContainer.new()
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	sc.size_flags_vertical = Control.SIZE_EXPAND_FILL
	sc.add_child(col)
	var tarjeta := FilasUI.tarjeta(sc)
	tarjeta.name = "Tarjeta"
	HojaCentrada.ubicar(tarjeta)
	add_child(tarjeta)


func _camino(id: String, nombre: String, texto: String) -> Control:
	var caja := FilasUI.col(4)
	var b := Tema.boton(Idioma.t(nombre), Tema.PANEL, Tema.ORO, 15, 52)
	b.name = "Camino_" + id
	b.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	b.pressed.connect(func() -> void:
		Feedback.sonar("decision")
		queue_free()
		(caminos[id] as Callable).call())
	caja.add_child(b)
	caja.add_child(_texto(Idioma.t(texto), Tema.TEXTO_SUAVE))
	return caja


func _texto(t: String, color: Color) -> Label:
	var l := Tema.etiqueta(t, 12, color)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	return l
