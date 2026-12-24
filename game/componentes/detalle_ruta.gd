class_name DetalleRuta
extends Control
## Ficha de un paso de la hoja de ruta (§HR): qué es, cuánto toma, qué cambia al terminar (una vez y mientras dure el gobierno), qué cartas
## trae, si deja una decisión o una huella, qué falta para empezarlo y qué cierra. Botones: Empezar (o «Elegir este camino»), Retomar o
## Detener. Solo llama a motor.mod.ruta; cada decisión queda en el guardado. Se cierra tocando fuera.

var motor: MotorTurno
var paso_id := ""
var avisar: Callable
var al_cambio: Callable
var _col: VBoxContainer


static func abrir(desde: Node, p_motor: MotorTurno, id: String, p_avisar: Callable, p_al_cambio: Callable) -> DetalleRuta:
	## Abre la ficha sobre la capa de la pantalla del día (o sobre lo más alto que contiene a `desde`).
	var d := DetalleRuta.new()
	d.name = "DetalleRuta"
	d.motor = p_motor
	d.paso_id = id
	d.avisar = p_avisar
	d.al_cambio = p_al_cambio
	var capa := PrimeraVez.capa_de(desde)
	(capa if capa != null else desde.get_tree().root).add_child(d)
	return d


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
	_col = FilasUI.col(8)
	_col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var sc := ScrollContainer.new()
	sc.name = "Scroll"
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	sc.size_flags_vertical = Control.SIZE_EXPAND_FILL
	sc.add_child(_col)
	var tarjeta := FilasUI.tarjeta(sc)
	tarjeta.name = "Tarjeta"
	HojaCentrada.ubicar(tarjeta)
	add_child(tarjeta)
	_armar()
	Movimiento.aparecer(tarjeta)


func _armar() -> void:
	var hr := motor.mod.ruta
	var cfg: Dictionary = motor.catalogo_leyes["hoja_de_ruta"]
	var p := hr.paso(paso_id)
	var camino := String(p["camino"])
	var est := hr.estado_de(paso_id)
	var cab := HBoxContainer.new()
	cab.add_theme_constant_override("separation", 10)
	cab.add_child(EmblemaRuta.crear(camino, 44.0, est == "cerrado"))
	var tit := VBoxContainer.new()
	tit.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tit.add_child(Tema.etiqueta(("%s · " % TextosRuta.nombre_camino(motor, camino)).to_upper() + Idioma.t("Nivel %d") % int(p["nivel"]), 10, EmblemaRuta.color_de(camino), true))
	var nom := Tema.etiqueta(TextosRuta.nombre_paso(motor, paso_id), 16, Tema.TEXTO, true)
	nom.name = "Titulo"
	tit.add_child(nom)
	cab.add_child(tit)
	_col.add_child(cab)
	_col.add_child(Tema.etiqueta(Idioma.t(String(p["texto"])), 12, Tema.TEXTO))
	var dur := Idioma.t("Toma %s · cuesta %s de capital por semana mientras avanza.") % [Tema.cuantos(hr.total_semanas(paso_id), "semana", "semanas"), Tema.dec(float(cfg["capital_semanal"]), 2)]
	if est in ["en_curso", "sin_capital", "detenido"]:
		dur = Idioma.t("%s: van %d de %d semanas.") % [TextosRuta.palabra(est), hr.avance(paso_id), hr.total_semanas(paso_id)]
	var l_dur := Tema.etiqueta(dur, 11, TextosRuta.color(est).lightened(0.2), false, 600)
	l_dur.name = "Duracion"
	_col.add_child(l_dur)
	if est == "sin_capital":
		_col.add_child(Tema.etiqueta(Idioma.t("Pausado: con menos de %d de capital político no avanza. Vuelve solo cuando lo juntes.") % int(cfg["capital_minimo"]), 11, Tema.BAJA_TEXTO))
	var ad := TextosRuta.adelantado(motor, paso_id)
	if ad != "" and est in ["disponible", "bloqueado"]:
		_col.add_child(Tema.etiqueta(ad + (" " + Idioma.t("Ya lo cumples.") if hr.adelantado(paso_id) else ""), 11, Tema.CELESTE))
	_seccion(Idioma.t("Al terminar"), _al_terminar(p))
	var ganas := TextosRuta.reglas(motor, p.get("reglas", {}))
	if not ganas.is_empty():
		_seccion(Idioma.t("Mientras dure tu gobierno"), ganas)
	if p.has("huella"):
		_seccion(Idioma.t("Huella en tus gobiernos siguientes"), TextosRuta.reglas(motor, p["huella"]))
	if p.has("pide") and est in ["disponible", "bloqueado"]:
		_seccion(Idioma.t("Para empezarlo"), TextosRuta.condiciones(motor, p["pide"]), Tema.CELESTE)
	if est == "bloqueado":
		var faltan := PackedStringArray()
		for f in hr.faltan(paso_id):
			faltan.append(TextosRuta.falta(motor, f))
		_seccion(Idioma.t("Qué falta"), faltan, Tema.BAJA_TEXTO)
	var aviso := _aviso(p, est)
	if aviso != "":
		var la := Tema.etiqueta(aviso, 11, Tema.ORO, false, 600)
		la.name = "Aviso"
		_col.add_child(la)
	_botones(est, p)
	_col.add_child(FilasUI.nota("Cifras ilustrativas."))


func _al_terminar(p: Dictionary) -> PackedStringArray:
	var res := TextosRuta.efectos(p.get("efectos", []))
	res.append(Idioma.t("Titular: «%s» (aprobación %s)") % [Idioma.t(String(p["titular"])), Tema.dec_signo(float(motor.catalogo_leyes["hoja_de_ruta"]["aprobacion_titular"]), 1)])
	var cartas := PackedStringArray()
	for cid in p.get("desbloquea", []):
		var c: Dictionary = motor._cartas_por_id.get(String(cid), {})
		if not c.is_empty():
			cartas.append(TextosRuta.citar(Idioma.t(String(c["titulo"]))))
	if not cartas.is_empty():
		res.append(Idioma.t("Llegan a tu mazo: %s") % ", ".join(cartas))
	if p.has("evento"):
		res.append(Idioma.t("La semana siguiente, una decisión."))
	if motor.mod.ruta.afinidad(String(p["camino"])) == "lejos":
		res.append(TextosRuta.afinidad(motor, String(p["camino"])))
	return res


func _aviso(p: Dictionary, est: String) -> String:
	var hr := motor.mod.ruta
	if est != "disponible" and est != "detenido":
		return ""
	var partes := PackedStringArray()
	if String(motor.catalogo_leyes["hoja_de_ruta"]["caminos"][String(p["camino"])]["tipo"]) == "camino" and hr.camino() == "":
		partes.append(Idioma.t("Elegir este paso fija tu camino: los otros tres se cierran. Puedes cambiar una vez por gobierno, con costo."))
	for x in p.get("excluye", []):
		if est == "disponible":
			partes.append(Idioma.t("Cierra «%s»: de los dos, solo uno.") % TextosRuta.nombre_paso(motor, String(x)))
	if hr.activo() != "" and hr.activo() != paso_id:
		partes.append(Idioma.t("«%s» queda detenido, con su avance.") % TextosRuta.nombre_paso(motor, hr.activo()))
	return " ".join(partes)


func _seccion(titulo: String, lineas: PackedStringArray, color: Color = Tema.TEXTO) -> void:
	if lineas.is_empty():
		return
	_col.add_child(Tema.etiqueta(titulo.to_upper(), 10, Tema.ORO, true))
	for t in lineas:
		var fila := HBoxContainer.new()
		fila.add_theme_constant_override("separation", 6)
		var punto := Tema.etiqueta_corta("•", 12, Tema.ORO)
		punto.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
		fila.add_child(punto)
		var l := Tema.etiqueta(t, 12, color)
		l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		l.custom_minimum_size.x = 0.0
		fila.add_child(l)
		_col.add_child(fila)


func _botones(est: String, p: Dictionary) -> void:
	var hr := motor.mod.ruta
	var fila := HBoxContainer.new()
	fila.add_theme_constant_override("separation", 8)
	var texto := ""
	if est == "disponible":
		texto = "Elegir este camino" if String(motor.catalogo_leyes["hoja_de_ruta"]["caminos"][String(p["camino"])]["tipo"]) == "camino" and hr.camino() == "" else "Empezar"
	elif est == "detenido":
		texto = "Retomar"
	elif est in ["en_curso", "sin_capital"]:
		texto = "Detener"
	if texto != "":
		var b := Tema.boton(texto, Tema.ORO if texto != "Detener" else Tema.PANEL, Tema.TINTA if texto != "Detener" else Tema.TEXTO, 14, 48)
		b.name = "Accion"
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.pressed.connect(func() -> void:
			var r := hr.pausar() if texto == "Detener" else hr.iniciar(paso_id)
			if not bool(r.get("ok", false)):
				avisar.call(Razones.texto(r))
				return
			Feedback.sonar("decision")
			avisar.call(Idioma.t("Detuviste «%s»: su avance queda guardado.") % TextosRuta.nombre_paso(motor, paso_id) if texto == "Detener" else Idioma.t("En curso: «%s». Avanza cada semana que juegues.") % TextosRuta.nombre_paso(motor, paso_id))
			al_cambio.call()
			queue_free())
		fila.add_child(b)
	var cerrar := Tema.boton_secundario("Cerrar")
	cerrar.name = "Cerrar"
	cerrar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	cerrar.pressed.connect(queue_free)
	fila.add_child(cerrar)
	_col.add_child(fila)
