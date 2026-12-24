class_name PanelPorQue
extends Control
## «¿Por qué pasó esto?» (mejora 4 del estudio de mercado, dueño 8-dic-2026: «si lanza las mejoras de estudio de mercado»):
## al tocar un indicador de la cabecera se abre el desglose de las causas de su cambio esta semana, leídas de los motivos
## que el motor anota (MotorEfectos.motivos_de). Solo presentación: lee el motor y no cambia nada.

const NOMBRES := {"aprobacion": "Aprobación", "capital": "Capital político", "cohesion": "Cohesión", "fiscal": "Fiscal"}
const SIN_CAUSAS := "Esta semana no hubo cambios con una causa anotada."
const OTRAS := "otras causas (dinámica semanal, regiones y ajustes menores)"

var motor: MotorTurno
var indicador := ""


static func crear(p_motor: MotorTurno, p_ind: String) -> PanelPorQue:
	var p := PanelPorQue.new()
	p.name = "PanelPorQue"
	p.motor = p_motor
	p.indicador = p_ind
	p.set_meta("atras", p.queue_free)  # botón Atrás de Android
	return p


static func conectar(refs: Dictionary, capa_de: Callable, motor_de: Callable) -> void:
	## Cada chip de la cabecera abre el panel al tocarlo (en oposición el chip «Rival» no tiene desglose propio).
	for k in refs["chips"].keys():
		var ind := String(k)
		var c := (refs["chips"][k] as Control).get_parent().get_parent() as Control
		c.mouse_filter = Control.MOUSE_FILTER_STOP
		c.tooltip_text = String(Barras.EXPLICA_INDICADOR.get(ind, "")) + Idioma.t(" Toca para ver por qué cambió esta semana.")  # Windows: pista con qué mide cada indicador (§EF punto 8)
		c.gui_input.connect(func(ev: InputEvent) -> void:
			var toque: bool = ev is InputEventMouseButton and ev.pressed and ev.button_index == MOUSE_BUTTON_LEFT
			var capa: Control = capa_de.call()
			if toque and capa != null and String(refs["captions"][ind].text) != "Rival" and capa.get_node_or_null("PanelPorQue") == null:
				capa.add_child(crear(motor_de.call(), ind)))


static func lineas(m: MotorTurno, ind: String) -> Array[Dictionary]:
	## Filas del panel: [{texto, delta}] con las causas y, si quedó algo sin explicar, «otras causas». Solo salida.
	var d: Dictionary = m.fx.motivos_de(ind)
	var res: Array[Dictionary] = []
	for f in d["filas"]:
		res.append({"texto": Idioma.t(String(f["causa"])), "delta": float(f["delta"])})
	if bool(d["conocido"]) and absf(float(d["otros"])) >= float(m.catalogo_leyes["dinamica"]["motivo_delta_minimo"]):
		res.append({"texto": OTRAS, "delta": float(d["otros"])})
	return res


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
	var d: Dictionary = motor.fx.motivos_de(indicador)
	var col := FilasUI.col(8)
	col.add_child(Tema.etiqueta("¿POR QUÉ PASÓ ESTO?", 10, Tema.ORO, true))
	col.add_child(Tema.etiqueta(RotuloIndicador.largo(motor.estado.partido.get("escenario")) if indicador == "aprobacion" else tr(String(NOMBRES.get(indicador, indicador))), 18, Tema.TEXTO, true))
	var ahora := Tema.etiqueta(tr("Ahora: %d") % roundi(motor.estado.ind(indicador)), 13, Tema.TEXTO_SUAVE)
	if bool(d["conocido"]):
		var t := float(d["total"])
		ahora.text += tr(" · esta semana %s%s") % ["+" if t >= 0.0 else "−", Tema.dec(absf(t))]
	col.add_child(ahora)
	var filas := lineas(motor, indicador)
	if filas.is_empty():
		col.add_child(Tema.etiqueta(SIN_CAUSAS, 12, Tema.TEXTO_SUAVE))
	for f in filas:
		var h := HBoxContainer.new()
		h.name = "Causa"
		var dl := float(f["delta"])
		var num := Tema.etiqueta("%s%s" % ["+" if dl >= 0.0 else "−", Tema.dec(absf(dl))], 15, Tema.bien() if dl >= 0.0 else Tema.mal(), true)
		Ajustes.fijar_ancho(num, 56.0)
		h.add_child(num)
		var tx := Tema.etiqueta(Idioma.t(String(f["texto"])), 12, Tema.TEXTO)
		tx.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		tx.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		h.add_child(tx)
		col.add_child(h)
	if indicador == "fiscal":
		var ex := Tema.etiqueta(Barras.EXPLICA_FISCAL, 11, Tema.TEXTO_SUAVE)
		ex.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		col.add_child(ex)
	col.add_child(Tema.etiqueta("Cuenta desde el cierre de la semana anterior.", 10, Tema.TEXTO_SUAVE))
	var real := FuenteIndicador.bloque(indicador)  # §C5-5: qué se mide de verdad y con qué fuente
	if real != null:
		col.add_child(real)
	var cerrar := Tema.boton("Cerrar", Tema.OCEANO, Tema.TEXTO, 13, 48)
	cerrar.name = "Cerrar"
	cerrar.pressed.connect(queue_free)
	col.add_child(cerrar)
	var tarjeta := FilasUI.tarjeta(col)  # alto según el contenido (pocas filas: una por causa), bajo la cabecera
	tarjeta.anchor_right = 1.0
	tarjeta.offset_left = 16.0
	tarjeta.offset_right = -16.0
	tarjeta.offset_top = 120.0
	add_child(tarjeta)
