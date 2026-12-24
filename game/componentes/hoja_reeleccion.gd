class_name HojaReeleccion
extends Control
## §R19 (24-dic-2026): la reforma de reelección es la primera carta interactiva. Antes de presentarla, esta hoja pregunta qué reforma va
## al Congreso: una sola reelección o sin límite, con lo que cuesta cada una. Al elegir llama a ReformaReeleccion.elegir y después a
## `al_elegir` (que presenta o juega la carta como siempre). Solo presentación.

var motor: MotorTurno
var al_elegir := Callable()


static func crear(p_motor: MotorTurno, p_al_elegir: Callable) -> HojaReeleccion:
	var h := HojaReeleccion.new()
	h.name = "HojaReeleccion"
	h.motor = p_motor
	h.al_elegir = p_al_elegir
	h.set_meta("atras", h.queue_free)  # botón Atrás de Android
	return h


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
	col.add_child(Tema.etiqueta(Idioma.t("REFORMA CONSTITUCIONAL"), 10, Tema.ORO, true))
	col.add_child(Tema.etiqueta(Idioma.t("¿Qué reelección propones?"), 18, Tema.TEXTO, true))
	col.add_child(Tema.etiqueta(Idioma.t("La reforma queda vigente para los gobiernos que vienen. Hoy la Constitución no permite la reelección inmediata (art. 25)."), 12, Tema.TEXTO_SUAVE))
	for v in motor.mod.reeleccion.versiones():
		col.add_child(_opcion(v))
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


static func interceptar(m: MotorTurno, carta_id: String, capa: Node, seguir: Callable) -> bool:
	## Si la carta es la reforma y falta elegir la versión, abre la hoja sobre `capa` y devuelve true (al elegir, llama a `seguir`).
	if capa == null or not m.mod.reeleccion.pide_eleccion(carta_id):
		return false
	capa.add_child(crear(m, seguir))
	return true


static func costo_texto(costo: Dictionary) -> String:
	## «Cuesta además 3 de aprobación, 4 de cohesión y 2 de capital.» o «Sin costo extra.»
	var nombres := {"aprobacion": "de aprobación", "cohesion": "de cohesión", "capital": "de capital"}
	var partes: Array[String] = []
	for k in costo:
		partes.append("%s %s" % [Tema.dec(absf(float(costo[k])), 0), Idioma.t(String(nombres.get(k, k)))])
	if partes.is_empty():
		return Idioma.t("Sin costo extra.")
	var txt := partes[0] if partes.size() == 1 else ", ".join(partes.slice(0, partes.size() - 1)) + " " + Idioma.t("y") + " " + partes[-1]
	return Idioma.t("Cuesta además %s.") % txt


func _opcion(v: Dictionary) -> Control:
	var caja := FilasUI.col(4)
	var b := Tema.boton(Idioma.t(String(v["nombre"])), Tema.PANEL, Tema.ORO, 15, 52)
	b.name = "Version_" + String(v["id"])
	b.pressed.connect(func() -> void:
		var r := motor.mod.reeleccion.elegir(String(v["id"]))
		if bool(r.get("ok", false)):
			Feedback.sonar("decision")
			queue_free()
			al_elegir.call())
	caja.add_child(b)
	var t := Tema.etiqueta(Idioma.t(String(v["texto"])) + " " + costo_texto(v.get("costo", {})), 12, Tema.TEXTO_SUAVE)
	t.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	caja.add_child(t)
	return caja
