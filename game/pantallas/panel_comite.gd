class_name PanelComite
extends RefCounted
## Comité de Planificación: variantes A/B/C (nivel 1), sliders (nivel 2) y estaciones sobre el grafo con Dijkstra (nivel 3).


static func _scroll(contenido: VBoxContainer) -> ScrollContainer:
	var sc := ScrollContainer.new()
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	sc.size_flags_vertical = Control.SIZE_EXPAND_FILL
	sc.add_child(contenido)
	contenido.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	return sc


static func crear(motor: MotorTurno, al_aprobar: Callable, region: String = "", al_impulsar: Callable = Callable(), al_abrir_obra: Callable = Callable(), al_trazar: Callable = Callable()) -> Control:
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 10)
	if motor.estado.etapa == "gobierno":  # ronda 12: las obras del Estado, con su avance, en la pestaña de la infraestructura
		col.add_child(ObrasLista.crear(motor, al_abrir_obra))
	if al_trazar.is_valid() and motor.estado.etapa == "gobierno" and motor.mod.lineas.activo():
		col.add_child(_trazar(motor, al_trazar))
	col.add_child(Tema.etiqueta("COMITÉ DE PLANIFICACIÓN", 10, Tema.ORO, true))
	var abiertas := motor.estado.propuestas_abiertas
	if abiertas.is_empty():
		col.add_child(FilasUI.vacio(Idioma.t("No hay propuestas abiertas. Juega una carta de Comité (Metro, tren) para recibir tres variantes."), "train"))
	for pid in abiertas:
		_propuesta(col, motor, String(pid), al_aprobar)
	if al_impulsar.is_valid() and motor.sectra.disponible():
		col.add_child(PanelSectra.crear(motor, region, al_impulsar))
	elif al_impulsar.is_valid():
		var ne := FilasUI.nota(Idioma.t("La cartera de proyectos de SECTRA es la de hoy: en un gobierno de época no se ofrece."))
		ne.name = "SectraEpoca"
		col.add_child(ne)
	return _scroll(col)


static func _trazar(motor: MotorTurno, al_trazar: Callable) -> Control:
	## Entrada a la construcción libre de líneas (dueño, 27-dic-2026): siempre a la vista en el gobierno, con lo que ya llevas.
	var v := FilasUI.col(8)
	v.add_child(Tema.etiqueta("Traza tu propia línea", 16, Tema.TEXTO, true))
	v.add_child(Tema.etiqueta(TextosLinea.situacion(motor.mod.lineas), 12, Tema.TEXTO_SUAVE))
	var b := Tema.boton("Abrir el mapa y trazar", Tema.ORO, Tema.TINTA, 14, 48)
	b.name = "TrazarLinea"
	b.pressed.connect(al_trazar)
	v.add_child(b)
	return FilasUI.tarjeta(v, Tema.PANEL)


static func _propuesta(col: VBoxContainer, motor: MotorTurno, pid: String, al_aprobar: Callable) -> void:
	var prop: Dictionary = motor.catalogo_propuestas[pid]
	col.add_child(Tema.etiqueta(Idioma.t(String(prop["titulo"])), 20, Tema.TEXTO, true))
	var quien := String(prop["presenta"]).replace(" (personaje ficticio)", "")
	var titular := motor.gabinete.titular("transportes") if motor.estado.etapa == "gobierno" else ""
	var fila_q := HBoxContainer.new()  # cara de quien presenta: la ministra o el ministro de Transportes en el cargo, si lo hay
	fila_q.add_theme_constant_override("separation", 8)
	fila_q.add_child(FichaPersonaje.cara(titular, "" if titular != "" else quien, "ministro", 2, "cara", {"alias": Idioma.t("La ") + quien}))
	var et := Tema.etiqueta(Idioma.t("Presenta ") + (String(motor.catalogo_ministros[titular]["alias"]) if titular != "" else Idioma.t("la ") + quien), 11, Tema.TEXTO_SUAVE)
	et.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	et.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	fila_q.add_child(et)
	col.add_child(fila_q)
	col.add_child(FilasUI.nota("Personaje ficticio · cifras ilustrativas"))
	var estado := {"v": prop["variantes"][0], "custom": {}, "nombre": "", "est": [], "abierto": false}
	var izq: BoxContainer = col  # el mapa y su leyenda
	var der: BoxContainer = col  # las variantes, la edición del trazado y la ficha
	var ancho := Disposicion.activa()
	if ancho:  # escritorio ancho: el mapa a la izquierda, más alto, y la decisión (variantes, cifras, aprobar) a la derecha
		var dos := HBoxContainer.new()
		dos.add_theme_constant_override("separation", 22)
		izq = VBoxContainer.new()
		izq.add_theme_constant_override("separation", 10)
		izq.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		izq.size_flags_stretch_ratio = 1.2
		der = VBoxContainer.new()
		der.add_theme_constant_override("separation", 10)
		der.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		dos.add_child(izq)
		dos.add_child(der)
		col.add_child(dos)
	var mapa := ComiteMapa.new()
	mapa.trazar = func(ids: Array) -> Array: return motor.mod.lineas.trazado_comite(pid, String(estado["v"]["id"]), ids)
	mapa.semilla = hash(pid) % 1000
	var pila := Control.new()
	pila.custom_minimum_size = Vector2(0, 430 if ancho else 270)
	mapa.set_anchors_preset(Control.PRESET_FULL_RECT)
	pila.add_child(mapa)
	var m3d := ComiteMapa3D.new()
	m3d.semilla = mapa.semilla
	m3d.set_anchors_preset(Control.PRESET_FULL_RECT)
	m3d.visible = false
	pila.add_child(m3d)
	var tog := HBoxContainer.new()
	tog.anchor_left = 1.0
	tog.anchor_right = 1.0
	tog.offset_left = -112.0
	tog.offset_right = -8.0
	tog.offset_top = 8.0
	var b2 := Tema.boton("2D", Tema.CREMA, Tema.TINTA, 12, 44)
	var b3 := Tema.boton("3D", Tema.OCEANO, Tema.TEXTO, 12, 44)
	b2.custom_minimum_size = Vector2(48, 44)
	b3.custom_minimum_size = Vector2(48, 44)
	UrbanoBase.propias = motor.estado.lineas_jugador
	UrbanoBase.por_tramo = RedCrecimiento.con_tramo(motor)
	UrbanoBase.fecha_iso = Barras.fecha_iso(motor.catalogo_leyes, motor.estado.etapa, motor.estado.turno_actual, motor.estado.dia_actual, motor.estado.ciclo, motor.estado.dias_carrera, bool(motor.estado.partido.get("semana_partido", false)))
	UrbanoBase.aperturas = LineasReales.aperturas(motor)
	var leyenda := LeyendaMetro.new()
	leyenda.oscuro = true
	leyenda.cambiado.connect(mapa.queue_redraw)
	mapa.cambio_linea.connect(leyenda.refrescar)
	var marcar := func(en_3d: bool) -> void:
		## El modo activo va relleno en crema con borde dorado; el inactivo, oscuro y sin borde.
		for par in [[b2, not en_3d], [b3, en_3d]]:
			var b: Button = par[0]
			var activo: bool = par[1]
			for e in ["normal", "hover", "pressed", "focus"]:
				b.add_theme_stylebox_override(e, Tema.caja(Tema.CREMA if activo else Tema.OCEANO, 14, Tema.ORO, 3) if activo else Tema.caja(Tema.OCEANO, 14, Color("#5D7A94"), 1))
			for e in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
				b.add_theme_color_override(e, Tema.TINTA if activo else Tema.TEXTO)
		leyenda.visible = not en_3d
	b2.pressed.connect(func() -> void:
		m3d.visible = false
		mapa.visible = true
		marcar.call(false))
	b3.pressed.connect(func() -> void:
		var trazado: Array = mapa._ruta_edicion if mapa.editando and mapa._ruta_edicion.size() >= 2 else estado["v"]["trazado"]  # con edición, el trazado propio
		m3d.poner_trazado(trazado, bool(estado["v"]["elevada"]))
		m3d.visible = true
		mapa.visible = false
		marcar.call(true))
	marcar.call(false)
	tog.add_child(b2)
	tog.add_child(b3)
	pila.add_child(tog)
	izq.add_child(pila)
	izq.add_child(leyenda)
	var detalle := VBoxContainer.new()
	var edicion := VBoxContainer.new()
	edicion.visible = false
	var fila_v := HBoxContainer.new()
	for v in prop["variantes"]:
		var b := Tema.boton(Idioma.t("Variante ") + String(v["id"]), Tema.OCEANO.lightened(0.14), Tema.TEXTO, 13, 44)
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.pressed.connect(func() -> void:
			mapa.terminar_edicion()
			edicion.visible = false
			estado["v"] = v
			estado["custom"] = {}
			estado["est"] = []  # otra variante, otras estaciones: los nombres de estaciones se reinician
			mapa.poner_variante(v["trazado"], bool(v["elevada"]), _pos_estaciones(motor, v))
			if m3d.visible:
				m3d.poner_trazado(v["trazado"], bool(v["elevada"]))
			_ficha(detalle, pid, v, prop, motor, al_aprobar, {}, func() -> void: _activar_edicion(mapa, edicion, detalle, pid, estado, prop, motor, al_aprobar), estado))
		fila_v.add_child(b)
	der.add_child(fila_v)
	der.add_child(edicion)
	der.add_child(detalle)
	var v0: Dictionary = prop["variantes"][0]
	mapa.trazado = v0["trazado"]
	mapa.elevada = bool(v0["elevada"])
	mapa.estaciones_pos = _pos_estaciones(motor, v0)
	_ficha(detalle, pid, v0, prop, motor, al_aprobar, {}, func() -> void: _activar_edicion(mapa, edicion, detalle, pid, estado, prop, motor, al_aprobar), estado)


static func _pos_estaciones(motor: MotorTurno, v: Dictionary) -> Array:
	var res: Array = []
	for id in motor.grafo.estaciones_base(v):
		if motor.grafo.pos.has(id):
			res.append([motor.grafo.pos[id].x, motor.grafo.pos[id].y])
	return res


static func _activar_edicion(mapa: ComiteMapa, edicion: VBoxContainer, detalle: VBoxContainer, pid: String, estado: Dictionary, prop: Dictionary, motor: MotorTurno, al_aprobar: Callable) -> void:
	if not motor.grafo.listo():
		return
	var base: Dictionary = estado["v"]
	var ests := motor.grafo.estaciones_base(base)
	var ctrl := {"ritmo": 0.0, "cobertura": 0.0}
	estado["ids"] = ests.duplicate()
	for h in edicion.get_children():
		h.queue_free()
	edicion.visible = true
	edicion.add_theme_constant_override("separation", 8)
	edicion.add_child(Tema.etiqueta("Modificar trazado · arrastra las estaciones sobre las calles", 13, Tema.ORO, true))
	var fila := HBoxContainer.new()
	fila.add_theme_constant_override("separation", 8)
	var mas := Tema.boton("+ Estación", Tema.PANEL, Tema.TEXTO, 12, 44)
	var menos := Tema.boton("− Quitar", Tema.PANEL, Tema.TEXTO, 12, 44)
	mas.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	menos.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	mas.pressed.connect(mapa.agregar_estacion)
	menos.pressed.connect(mapa.quitar_estacion)
	fila.add_child(mas)
	fila.add_child(menos)
	edicion.add_child(fila)
	var actualizar := func() -> void:
		var custom := {"base": String(base["id"]), "estaciones": mapa.estaciones.duplicate(), "ritmo": snappedf(ctrl["ritmo"], 0.05), "cobertura": snappedf(ctrl["cobertura"], 0.05), "red_real": true}
		estado["custom"] = custom
		if motor.grafo.estaciones_validas(custom["estaciones"]):
			var vm := motor.grafo.variante_modificada(base, custom["estaciones"], custom["ritmo"], custom["cobertura"])
			vm["corrector_texto"] = " ".join(motor.grafo.advertencias(vm, prop, Idioma.t))
			_mover_nombres(estado, custom["estaciones"])
			_ficha(detalle, pid, vm, prop, motor, al_aprobar, custom, Callable(), estado)
	for par in [["ritmo", Idioma.t("Ritmo de construcción"), Idioma.t("más lento y barato"), Idioma.t("más rápido y caro")], ["cobertura", Idioma.t("Cobertura"), Idioma.t("menos población y conflicto"), Idioma.t("más población y expropiaciones")]]:
		var cab := HBoxContainer.new()
		var tit := Tema.etiqueta_corta(String(par[1]), 12, Tema.TEXTO, false, 700)
		tit.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var valor := Tema.etiqueta_corta("0 %", 12, Tema.ORO, true)
		cab.add_child(tit)
		cab.add_child(valor)
		edicion.add_child(cab)
		var sl := HSlider.new()
		sl.min_value = 0.0
		sl.max_value = 1.0
		sl.step = 0.05
		sl.tick_count = 5
		sl.ticks_on_borders = true
		sl.custom_minimum_size = Vector2(0, 44)
		sl.add_theme_stylebox_override("slider", Tema.caja(Color("#274A66"), 6))
		sl.add_theme_stylebox_override("grabber_area", Tema.caja(Tema.ORO, 6))
		sl.add_theme_stylebox_override("grabber_area_highlight", Tema.caja(Tema.ORO.lightened(0.2), 6))
		sl.add_theme_icon_override("grabber", Tema.perilla(15.0, Tema.CREMA, Tema.ORO))
		sl.add_theme_icon_override("grabber_highlight", Tema.perilla(17.0, Color.WHITE, Tema.ORO))
		sl.add_theme_icon_override("tick", Tema.perilla(2.5, Color("#5D7A94"), Color("#5D7A94")))
		sl.value_changed.connect(func(v: float) -> void:
			ctrl[par[0]] = v
			valor.text = Tema.pct_frac(v)
			actualizar.call())
		edicion.add_child(sl)
		var extremos := HBoxContainer.new()
		var izq := Tema.etiqueta_corta(String(par[2]), 10, Tema.TEXTO_SUAVE)
		izq.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		extremos.add_child(izq)
		extremos.add_child(Tema.etiqueta_corta(String(par[3]), 10, Tema.TEXTO_SUAVE))
		edicion.add_child(extremos)
	if estado.has("cb_est") and mapa.estaciones_cambiadas.is_connected(estado["cb_est"]):
		mapa.estaciones_cambiadas.disconnect(estado["cb_est"])  # cada «Modificar trazado» reconectaba otra lambda y las anteriores seguían activas
	estado["cb_est"] = func(_e: Array) -> void: actualizar.call()
	mapa.estaciones_cambiadas.connect(estado["cb_est"])
	mapa.iniciar_edicion(motor.grafo, ests)


static func _ficha(detalle: VBoxContainer, pid: String, v: Dictionary, prop: Dictionary, motor: MotorTurno, al_aprobar: Callable, custom: Dictionary, al_modificar: Callable, estado: Dictionary = {}) -> void:
	for h in detalle.get_children():
		h.queue_free()
	detalle.add_theme_constant_override("separation", 8)
	detalle.add_child(Tema.etiqueta(Idioma.t("Variante %s · %s") % [v["id"], Idioma.t(String(v["nombre"]))], 16, Tema.TEXTO, true))
	var llega := lo_que_llega(motor, prop, pid, v)
	var cifras := HBoxContainer.new()
	cifras.add_child(PanelesDia._chip("Costo", Idioma.t("US$%s M") % Tema.miles(roundi(float(v["costo_musd"]))), Tema.CREMA))
	cifras.add_child(PanelesDia._chip("Plazo", TextosLinea.plazo(float(llega["obra"]["anios"])), Tema.CREMA))
	cifras.add_child(PanelesDia._chip("Población servida", Idioma.t("%d mil") % int(v["poblacion_miles"]), Tema.CREMA))
	detalle.add_child(cifras)
	if String(llega["obra"]["fecha"]) != "":
		detalle.add_child(Tema.etiqueta(TextosLinea.cuando_abre(llega["obra"]), 13, Tema.TEXTO if bool(llega["obra"]["en_mandato"]) or bool(llega["obra"]["tramo_en_mandato"]) else Tema.BAJA_TEXTO, false, 600))
	var efectos := HBoxContainer.new()
	var nombres := {"aprobacion": Idioma.t("Aprobación regional"), "fiscal": Idioma.t("Credibilidad fiscal"), "riesgo_ejecucion": Idioma.t("Riesgo de ejecución")}
	var fondos := {"aprobacion": Color("#DDF1E6"), "fiscal": Color("#FBEFD2"), "riesgo_ejecucion": Color("#F7D9D5")}
	for ef in llega["efectos"]:
		efectos.add_child(PanelesDia._chip(nombres[ef["ind"]], Tema.dec_signo(float(ef["delta"]), 1), fondos[ef["ind"]]))
	detalle.add_child(efectos)
	detalle.add_child(Tema.etiqueta(Idioma.t("Expropiaciones: %d predios · Rechazo vecinal: %s") % [int(v["expropiaciones"]), Idioma.t(String(v["rechazo_vecinal"]))], 12, Tema.TEXTO_SUAVE))
	var corr := PanelContainer.new()
	corr.add_theme_stylebox_override("panel", Tema.caja(Color("#FBEFD2"), 10))
	var txt := Idioma.t(String(v["corrector_texto"]))  # el del trazado propio ya viene traducido
	if float(llega["parte"]) < 0.995:
		var frase := Idioma.t(" La caja alcanza para US$%s M, el %d %% del proyecto. La aprobación, la caja y el riesgo de arriba ya son los de esa parte; el costo, el plazo, la gente y las expropiaciones son los del proyecto completo.") if ReglasGuardado.rige(motor.estado, ReglasGuardado.COSTOS) \
			else Idioma.t(" La caja alcanza para US$%s M, el %d %% del proyecto. El plazo, la aprobación, la caja y el riesgo de arriba ya son los de esa parte; el costo, la gente y las expropiaciones son los del proyecto completo.")
		txt += frase % [Tema.miles(roundi(float(prop["capacidad_musd"]))), roundi(float(llega["parte"]) * 100.0)]
	corr.add_child(Tema.etiqueta(Idioma.t("Corrector de realismo: ") + txt, 12, Tema.TINTA))
	detalle.add_child(corr)
	var n_est := 0
	if not custom.is_empty():
		n_est = (custom["estaciones"] as Array).size()
	elif motor.grafo.listo():
		n_est = motor.grafo.estaciones_base(v).size()
	var posiciones: Array = []
	if n_est > 0 and motor.grafo.listo():
		var ids: Array = custom["estaciones"] if not custom.is_empty() else motor.grafo.estaciones_base(v)
		for id in ids:
			if motor.grafo.pos.has(id):
				posiciones.append([motor.grafo.pos[id].x, motor.grafo.pos[id].y])
	if not estado.is_empty() and n_est > 0:
		detalle.add_child(_nombrar(estado, prop, n_est, posiciones))
	var fila := HBoxContainer.new()
	fila.add_theme_constant_override("separation", 8)
	if al_modificar.is_valid():
		var mod := Tema.boton("Modificar trazado", Color.WHITE, Tema.TINTA, 13, 52)
		for e in ["normal", "hover", "pressed"]:
			mod.add_theme_stylebox_override(e, Tema.caja(Color.WHITE, 18, Tema.TINTA, 2))
		mod.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		mod.pressed.connect(al_modificar)
		fila.add_child(mod)
	var ok := Barras.boton_jugar()
	ok.text = Idioma.t("Aprobar · cuesta %s") % AvisoTextos.movs(int(prop["costo_pa"]))
	ok.add_theme_font_size_override("font_size", 14)
	ok.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	ok.disabled = int(prop["costo_pa"]) > motor.estado.pa_actual
	ok.pressed.connect(func() -> void: al_aprobar.call(pid, String(v["id"]), custom, _nombres(estado, n_est, posiciones)))  # al pulsar, no al dibujar: si no, lo que se escribe después se pierde
	fila.add_child(ok)
	detalle.add_child(fila)


static func lo_que_llega(motor: MotorTurno, prop: Dictionary, pid: String, v: Dictionary) -> Dictionary:
	## Lo que de verdad pasa si se aprueba esa variante hoy, con la misma cuenta de MotorCartas.aprobar_propuesta: {parte (0 a 1, lo que la caja
	## alcanza a construir), efectos (ya recortados a esa parte), obra (TextosLinea.apertura_obra: plazo y fecha con el ritmo de las obras)}.
	var parte := LineasJugador.parte_que_alcanza(prop, v, motor.catalogo_leyes)
	var efectos: Array = v["efectos"].map(func(ef: Dictionary) -> Dictionary: return ef.merged({"delta": float(ef["delta"]) * parte}, true))
	var riesgo := 0.0
	for ef in efectos:
		if ef["ind"] == "riesgo_ejecucion":
			riesgo += float(ef["delta"])
	var region := String(prop.get("region", ""))
	return {"parte": parte, "efectos": efectos, "obra": TextosLinea.apertura_obra(motor, LineasJugador.dias_de_obra(motor.estado, v, parte, motor.catalogo_leyes), region, riesgo, pid)}


static func _mover_nombres(estado: Dictionary, ids: Array) -> void:
	## Al agregar, quitar o arrastrar estaciones, cada nombre escrito sigue en la suya: por su id, y la arrastrada (otro id en el mismo lugar) por su orden.
	var antes: Array = estado["ids"]
	var est: Array = estado["est"]
	var nuevo: Array = []
	for i in range(ids.size()):
		var j := antes.find(ids[i])
		if j < 0 and ids.size() == antes.size() and not ids.has(antes[i]):
			j = i
		nuevo.append(String(est[j]) if j >= 0 and j < est.size() else "")
	estado["est"] = nuevo
	estado["ids"] = ids.duplicate()


static func _nombres(estado: Dictionary, n_est: int, posiciones: Array) -> Dictionary:
	## {linea, estaciones} como están escritos ahora; la estación que se dejó vacía toma la sugerencia (la que se ve en gris).
	if estado.is_empty():
		return {"linea": "", "estaciones": []}
	var sug := NombresEstacion.sugerir(posiciones)
	var est: Array = estado["est"]
	var fin: Array = []
	for i in range(n_est):
		var t := String(est[i]) if i < est.size() else ""
		fin.append(t if t.strip_edges() != "" else (sug[i] if i < sug.size() else ""))
	return {"linea": String(estado["nombre"]), "estaciones": fin}


static func _nombrar(estado: Dictionary, prop: Dictionary, n_est: int, posiciones: Array = []) -> Control:
	## Nombre de la línea y de sus estaciones: solo se pueden poner ahora, mientras se planifica (después quedan fijos).
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 6)
	var est: Array = estado["est"]
	while est.size() < n_est:
		est.append("")
	var cuerpo := VBoxContainer.new()
	cuerpo.add_theme_constant_override("separation", 6)
	cuerpo.visible = bool(estado["abierto"])
	var abrir := Tema.boton("Nombrar la línea y sus estaciones (opcional)", Tema.PANEL, Tema.TEXTO, 12, 44)
	abrir.pressed.connect(func() -> void:
		estado["abierto"] = not bool(estado["abierto"])
		cuerpo.visible = bool(estado["abierto"]))
	col.add_child(abrir)
	cuerpo.add_child(Tema.etiqueta("Solo puedes ponerles nombre ahora, mientras planificas. Si lo dejas vacío, la línea usa el nombre de la propuesta.", 11, Tema.TEXTO_SUAVE))
	cuerpo.add_child(Tema.etiqueta("Nombre de la línea", 12, Tema.TEXTO, false, 700))
	var campo_linea := Tema.campo(String(prop["titulo"]), 30, String(estado["nombre"]))
	campo_linea.text_changed.connect(func(t: String) -> void: estado["nombre"] = t)
	cuerpo.add_child(campo_linea)
	cuerpo.add_child(Tema.etiqueta("Estaciones, en orden · lo que dejes vacío usa el nombre sugerido en gris", 12, Tema.TEXTO, false, 700))
	var sug := NombresEstacion.sugerir(posiciones)
	var campos: Array[LineEdit] = []
	for i in range(n_est):
		var c := Tema.campo(sug[i] if i < sug.size() else Idioma.t("Estación %d") % (i + 1), 26, String(est[i]))
		c.text_changed.connect(func(t: String) -> void: est[i] = t)
		cuerpo.add_child(c)
		campos.append(c)
	var llenar := Tema.boton("Escribir los nombres sugeridos", Tema.PANEL, Tema.TEXTO, 12, 44)
	llenar.pressed.connect(func() -> void:  # rellena solo los vacíos; los que el jugador escribió no se tocan
		for i in range(campos.size()):
			if String(est[i]).strip_edges() == "" and i < sug.size():
				est[i] = sug[i]
				campos[i].text = sug[i])
	cuerpo.add_child(llenar)
	col.add_child(cuerpo)
	return col
