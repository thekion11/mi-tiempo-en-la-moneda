class_name ObjetivosHistoria
extends RefCounted
## Modo historia (ronda 13, «Súmalas todas», dueño, 16-dic-2026): piezas de interfaz de los objetivos del escenario. La pastilla
## «Objetivos» sobre el mapa (con cuántos llevas), la hoja con cada objetivo, su barra de avance y su pista, las estrellas y la
## sección del final. Solo presentación: lee ModoHistoria (sim/) y no cambia la partida.

const ESTADOS := {"logrado": "Cumplido", "en_camino": "Vas bien", "pendiente": "Pendiente", "fallido": "No cumplido"}


static func color_estado(estado: String) -> Color:
	match estado:
		"logrado":
			return Tema.bien()
		"fallido":
			return Tema.mal()
		"en_camino":
			return Tema.ORO
	return Tema.TEXTO_SUAVE


static func estrellas(n: int, total: int = 3, lado: float = 18.0) -> HBoxContainer:
	## Fila de `total` estrellas con `n` llenas (doradas) y el resto en contorno.
	var h := HBoxContainer.new()
	h.name = "Estrellas"
	h.add_theme_constant_override("separation", 2)
	h.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for i in range(total):
		h.add_child(Icono.crear("star", Tema.ORO if i < n else Tema.TEXTO_SUAVE, lado, i < n))
	h.tooltip_text = Idioma.t("%d de %d estrellas") % [n, total]
	return h


static func _num(v: float, dec: int) -> String:
	return Tema.miles(roundi(v)) if dec == 0 else Tema.dec(v, dec)


static func valor_texto(o: Dictionary, leyes: Dictionary) -> String:
	## Dónde vas y cuál es la meta, en palabras («Hoy: 2.618 · meta: 2.450 o menos»).
	var meta := float(o["meta"])
	var actual := float(o["actual"])
	match String(o["tipo"]):
		"indicador", "economia":
			var dec := 0
			var suf := " %" if String(o["dato"]) == "aprobacion" else ""
			if String(o["tipo"]) == "economia":
				for ind in leyes["economia"]["indicadores"]:
					if String(ind["id"]) == String(o["dato"]):
						dec = int(ind.get("decimales", 1))
			var cola := Idioma.t("o menos") if String(o["op"]) == "<=" else Idioma.t("o más")
			return Idioma.t("Hoy: %s · meta: %s %s") % [_num(actual, dec) + suf, _num(meta, dec) + suf, cola]
		"aprobacion_minima":
			var mn := float(o["minimo"])
			if is_inf(mn):
				return Idioma.t("Hoy: %s %% · piso: %s %%") % [Tema.dec(actual, 0), Tema.dec(meta, 0)]
			return Idioma.t("Hoy: %s %% · tu semana más baja: %s %% · piso: %s %%") % [Tema.dec(actual, 0), Tema.dec(mn, 0), Tema.dec(meta, 0)]
		"ley":
			if String(o["estado"]) == "logrado":
				return Idioma.t("Aprobada")
			return Idioma.t("En trámite en el Congreso") if bool(o["tramite"]) else Idioma.t("Todavía no la presentas")
		"leyes", "metas":
			return Idioma.t("%d de %d") % [mini(roundi(actual), roundi(meta)), roundi(meta)]
		"obra":
			return Idioma.t("Avance de la obra: %d %%") % roundi(actual * 100.0)
	return ""


static func fila(o: Dictionary, leyes: Dictionary, con_pista: bool = true) -> Control:
	## Un objetivo: estado (ícono y palabra), texto, barra de avance, dónde vas y, si se pide, la pista de cómo lograrlo.
	var est := String(o["estado"])
	var c := color_estado(est)
	var v := FilasUI.col(4)
	var cab := HBoxContainer.new()
	cab.add_theme_constant_override("separation", 8)
	var tipo_ic := "star" if est == "logrado" else "dot"
	var ic := Icono.crear(tipo_ic, c, 16.0, est == "logrado")
	ic.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	cab.add_child(ic)
	var t := Tema.etiqueta(Idioma.t(String(o["texto"])), 13, Tema.TEXTO, false, 600)
	t.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	cab.add_child(t)
	v.add_child(cab)
	v.add_child(FilasUI.chip_barra(float(o["fraccion"]) * 100.0, c if est != "pendiente" else Tema.CELESTE))
	var pie := HBoxContainer.new()
	pie.add_theme_constant_override("separation", 8)
	var val := Tema.etiqueta(valor_texto(o, leyes), 11, Tema.TEXTO_SUAVE)
	val.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	pie.add_child(val)
	pie.add_child(Tema.etiqueta_corta(Idioma.t(String(ESTADOS.get(est, est))), 11, c, true))
	v.add_child(pie)
	if con_pista and String(o["pista"]) != "" and est != "logrado" and est != "fallido":
		v.add_child(Tema.etiqueta(Idioma.t(String(o["pista"])), 11, Tema.CREMA))
	return FilasUI.tarjeta(v, FilasUI.HONDO)


static func pastilla(d: PantallaDia) -> Button:
	## Acceso «Objetivos» sobre el mapa con cuántos llevas (p. ej. «1/4»); null si la partida no es del modo historia. Se refresca con
	## cada acción y avisa cuando un objetivo se cumple.
	if ModoHistoria.id_de(d.motor.estado) == "":
		return null
	var b := BotonPastilla.crear("star", Idioma.t("Objetivos"))
	b.name = "AccesoObjetivos"
	b.tooltip_text = Idioma.t("Objetivos del escenario del modo historia")
	var vistos := {}
	var refrescar := func(avisar: bool) -> void:
		if not is_instance_valid(b) or d.motor == null:
			return
		var lista := ModoHistoria.objetivos(d.motor, d.datos["leyes"])
		var hechos := 0
		for o in lista:
			if String(o["estado"]) == "logrado":
				hechos += 1
				if avisar and not vistos.has(o["id"]):
					d._avisar(Idioma.t("Objetivo cumplido: %s") % Idioma.t(String(o["texto"])))
				vistos[o["id"]] = true
		var g := b.find_child("Pendientes", true, false) as Label
		g.text = " %d/%d " % [hechos, lista.size()]
		g.visible = true
	refrescar.call(false)
	d.accion_hecha.connect(func() -> void: refrescar.call(true))
	b.pressed.connect(func() -> void: d._capa.add_child(hoja(d.motor, d.datos["leyes"])))
	var est := d.motor.estado
	if est.turno_actual == 1 and est.entradas.is_empty() and not d.reabrir:  # primera semana del escenario: la situación y los objetivos antes que nada
		_abrir_intro.bind(d).call_deferred()
	return b


static func _abrir_intro(d: PantallaDia) -> void:
	if is_instance_valid(d) and d._capa != null:
		d._capa.add_child(hoja(d.motor, d.datos["leyes"], true))


static func encabezado(motor: MotorTurno, leyes: Dictionary) -> VBoxContainer:
	## Nombre del escenario, semana y calificación (la del final o la que tendrías si el año terminara hoy).
	var r := ModoHistoria.resultado(motor, leyes)
	var v := FilasUI.col(6)
	v.add_child(Tema.etiqueta(Idioma.t("MODO HISTORIA"), 10, Tema.ORO, true))
	v.add_child(Tema.etiqueta(Idioma.t(String(r["nombre"])), 18, Tema.TEXTO, true))
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 8)
	var est := estrellas(int(r["estrellas"]))
	est.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	h.add_child(est)
	var txt := Idioma.t("%s · %d de %d objetivos cumplidos") % [Idioma.t(String(r["calificacion"])), int(r["cumplidos"]), int(r["total"])] if bool(r["terminado"]) \
		else Idioma.t("Semana %d de %d · %d cumplidos y %d en camino de %d") % [int(r["semana"]), int(r["semanas"]), int(r["cumplidos"]), int(r["en_camino"]), int(r["total"])]
	var l := Tema.etiqueta(txt, 12, Tema.CREMA)
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	h.add_child(l)
	v.add_child(h)
	return v


static func hoja(motor: MotorTurno, leyes: Dictionary, intro: bool = false) -> Control:
	## Capa con los objetivos del escenario, su avance y sus pistas, sobre la pantalla del día (Cerrar, tocar fuera o Atrás la cierran).
	## Con `intro` (primera semana) suma la situación de partida y el botón dice «Empezar el año».
	var raiz := Control.new()
	raiz.name = "HojaObjetivos"
	raiz.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	raiz.mouse_filter = Control.MOUSE_FILTER_STOP
	raiz.set_meta("atras", raiz.queue_free)
	var velo := ColorRect.new()
	velo.color = Color(0.02, 0.07, 0.12, 0.78)
	velo.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	velo.gui_input.connect(func(ev: InputEvent) -> void:
		if ev is InputEventMouseButton and ev.pressed:
			raiz.queue_free())
	raiz.add_child(velo)
	var lista := FilasUI.col(8)
	for o in ModoHistoria.objetivos(motor, leyes):
		lista.add_child(fila(o, leyes))
	lista.add_child(FilasUI.nota(Idioma.t("Escenario ficticio; cifras ilustrativas. Los objetivos de cierre se deciden en la última semana del año.")))
	if intro:
		var esc := ModoHistoria.escenario(leyes, ModoHistoria.id_de(motor.estado))
		lista.add_child(Tema.etiqueta(Idioma.t(String(esc.get("resumen", ""))), 13, Tema.CREMA))
		lista.move_child(lista.get_child(lista.get_child_count() - 1), 0)
	var marco := FilasUI.col(10)
	marco.add_child(encabezado(motor, leyes))
	marco.add_child(FilasUI.scroll(lista))
	var cerrar := Tema.boton(Idioma.t("Empezar el año") if intro else Idioma.t("Cerrar"), Tema.ORO if intro else Tema.PANEL, Tema.TINTA if intro else Tema.TEXTO, 13, 48)
	cerrar.name = "Cerrar"
	cerrar.pressed.connect(raiz.queue_free)
	marco.add_child(cerrar)
	var tarjeta := FilasUI.tarjeta(marco)
	tarjeta.set_anchors_preset(Control.PRESET_FULL_RECT)
	tarjeta.offset_left = Disposicion.lado(16.0, 620.0)
	tarjeta.offset_right = -tarjeta.offset_left
	tarjeta.offset_top = maxf(70.0, Tema.margen_superior() + 40.0)
	tarjeta.offset_bottom = -70.0
	raiz.add_child(tarjeta)
	return raiz


static func seccion_fin(motor: MotorTurno, leyes: Dictionary) -> Control:
	## Bloque del final: calificación con estrellas, cada objetivo cumplido o no y si es tu mejor resultado en el escenario
	## (RegistroHistoria, solo en este dispositivo). null si la partida no es del modo historia.
	if ModoHistoria.id_de(motor.estado) == "":
		return null
	var v := FilasUI.col(8)
	v.name = "ResultadoHistoria"
	v.add_child(encabezado(motor, leyes))
	var rec := RegistroHistoria.registrar(motor, leyes)
	if bool(rec.get("record", false)):
		v.add_child(Tema.etiqueta(Idioma.t("Tu mejor resultado en este escenario."), 12, Tema.ORO, true))
	elif not rec.is_empty():
		v.add_child(Tema.etiqueta(Idioma.t("Tu mejor resultado en este escenario sigue siendo de %d de %d estrellas.") % [int(rec["mejor"]["estrellas"]), 3], 12, Tema.TEXTO_SUAVE))
	for o in ModoHistoria.objetivos(motor, leyes):
		v.add_child(fila(o, leyes, false))
	return v
