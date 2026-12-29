class_name OverlaysDia
extends RefCounted
## Capas a pantalla completa: eventos y votaciones bicamerales, e hito de obra.


static func _fondo_radial() -> TextureRect:
	var g := Gradient.new()
	g.colors = PackedColorArray([Color("#154F7A"), Color("#0B2236"), Color("#081A2B")])
	g.offsets = PackedFloat32Array([0.0, 0.55, 1.0])
	var t := GradientTexture2D.new()
	t.gradient = g
	t.fill = GradientTexture2D.FILL_RADIAL
	t.fill_from = Vector2(0.5, 0.22)
	t.fill_to = Vector2(0.5, 1.05)
	t.width = 390
	t.height = 844
	var r := TextureRect.new()
	r.texture = t
	r.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	r.set_anchors_preset(Control.PRESET_FULL_RECT)
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return r


static func _centrada(texto: String, tam: int, color: Color, titulo: bool = false, peso: int = 400) -> Label:
	var l := Tema.etiqueta(texto, tam, color, titulo, peso)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	return l


static func _pagina_votacion(col: VBoxContainer, camara: String, voto: Dictionary, nombres: Dictionary, oficialismo: int = 0) -> float:
	## Devuelve cuánto falta para el golpe del sello: lo que celebra el resultado (camino, firma) espera a que terminen de caer los votos.
	var es_cam := camara == "camara"
	var total := int(voto["total_camara"]) if es_cam else int(voto["total_senado"])
	var favor := int(voto["camara"]) if es_cam else int(voto["senado"])
	var abst := int(voto["abst_camara"]) if es_cam else int(voto["abst_senado"])
	var contra := int(voto["contra_camara"]) if es_cam else int(voto["contra_senado"])
	var minimo := int(voto["min_camara"]) if es_cam else int(voto["min_senado"])
	col.add_child(_centrada(Idioma.t("%s · %d MIEMBROS") % [Idioma.t(String(nombres[camara])).to_upper(), total], 11, Tema.ORO, true))
	var req := _centrada(Idioma.t("Requiere %d votos de %d %s") % [minimo, total, Idioma.t("diputados" if es_cam else "senadores")], 13, Tema.TEXTO_SUAVE)
	col.add_child(req)
	var h := Hemiciclo.new()
	h.custom_minimum_size = Vector2(0, 230.0 if Disposicion.activa() else (clampf(170.0 - (693.0 - Tema.alto_util()), 90.0, 170.0) if Tema.pantalla_baja() else 205.0))  # con muesca y barra de gestos se achica más; en escritorio horizontal es más grande
	h.configurar_votos(total, favor, abst, contra)
	h.oficialismo = mini(oficialismo, total)  # §FB #65: anillo dorado en los asientos del gobierno (propios + aliados)
	col.add_child(h)
	var dur := h.animar_votacion(minimo, favor)  # los votos caen; ajustada = más lenta
	VotacionJunta.callar(h, dur)
	var margen := Idioma.t(" · faltaron %d") % (minimo - favor) if favor < minimo else (Idioma.t(" · justo en el umbral") if favor == minimo else Idioma.t(" · %s de margen") % Tema.cuantos(favor - minimo, "voto", "votos"))
	VotacionJunta.al_final(req, req.text + margen, Tema.mal() if favor < minimo else Tema.TEXTO_SUAVE, dur)  # el porqué del rechazo o el margen (rápida 15), al terminar la cuenta
	var leyenda := HBoxContainer.new()
	leyenda.alignment = BoxContainer.ALIGNMENT_CENTER
	leyenda.add_theme_constant_override("separation", 12)
	for par in [[Tema.bien(), Idioma.t("A favor %d") % favor], [Color("#9AA9C0"), Idioma.t("Abstención %d") % abst], [Tema.mal(), Idioma.t("En contra %d") % contra]]:
		leyenda.add_child(Icono.crear("dot", par[0], 12.0))
		leyenda.add_child(Tema.etiqueta_corta(par[1], 11, Tema.TEXTO_SUAVE))
	col.add_child(leyenda)
	if h.oficialismo > 0:
		col.add_child(_centrada(Idioma.t("Anillo dorado: los %d asientos del oficialismo") % h.oficialismo, 11, Tema.TEXTO_SUAVE))
	if dur > 0.0:  # el desglose aparece al terminar de caer los votos: nunca contradice la cifra que va contando
		leyenda.modulate.a = 0.0
		leyenda.create_tween().tween_property(leyenda, "modulate:a", 1.0, 0.25).set_delay(dur)
		EtiquetaCallada.callar_todas(leyenda, dur)
	col.add_child(SelloVoto.crear(favor >= minimo, dur + 0.05))  # cae al terminar de llenarse el hemiciclo
	var golpe := dur + 0.05 + SelloVoto.GOLPE if dur > 0.0 else 0.0
	h.rematar(golpe)
	return golpe


static func _camino(col: VBoxContainer, paginas: Array, i: int, nombres: Dictionary, demora: float = 0.0) -> void:
	## Camino de la ley: cámara de origen -> cámara revisora -> Tribunal Constitucional (si corresponde) -> promulgación.
	var tarjeta := PanelContainer.new()
	tarjeta.add_theme_stylebox_override("panel", Tema.caja(Color(0.06, 0.18, 0.3, 0.55), 14, Color("#2B5D86"), 1))
	var cv := VBoxContainer.new()
	cv.add_theme_constant_override("separation", 6)
	cv.add_child(Tema.etiqueta("Camino de la ley", 14, Tema.TEXTO, true))
	var pasos := [["1", Idioma.t("%s (cámara de origen)") % Idioma.t(String(nombres[paginas[0]]))], ["2", Idioma.t("%s (cámara revisora)") % Idioma.t(String(nombres[paginas[1]]))], ["3", Idioma.t("Tribunal Constitucional (control o recurso, si corresponde)")], ["4", Idioma.t("Promulgación (dentro de 10 días, Art. 75)")]]  # #92: dos pasos separados; #91: plazo real de promulgación
	for k in range(pasos.size()):
		var f := HBoxContainer.new()
		f.add_theme_constant_override("separation", 8)
		var hecho := k < i or (k == i and i == 0)
		var c := Tema.etiqueta_corta(pasos[k][0], 12, Tema.TINTA, true)
		c.add_theme_stylebox_override("normal", Tema.caja(Tema.bien() if hecho else Color("#9AA9C0"), 12))
		if hecho and Movimiento.intenso():  # mejora #66: cada etapa cumplida «hace tic» (se apaga con «Reducir movimiento»)
			var tw := c.create_tween()
			tw.tween_interval(demora + 0.3 + 0.12 * k)  # tras el golpe del sello
			tw.tween_method(func(t: float) -> void:
				c.pivot_offset = c.size * 0.5
				c.scale = Vector2.ONE * (1.0 + 0.5 * sin(PI * t) * (1.0 - t)), 0.0, 1.0, 0.45)
		f.add_child(c)
		var txt := Tema.etiqueta(String(pasos[k][1]), 12, Tema.TEXTO if k <= i + 1 else Tema.TEXTO_SUAVE)
		txt.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		f.add_child(txt)
		cv.add_child(f)
	tarjeta.add_child(cv)
	col.add_child(tarjeta)


static func con_articulo(prep: String, camara: String) -> String:
	## «al Senado», «en el Senado», «a la Cámara de Diputadas y Diputados»: antes decía «a la Senado».
	if Idioma.ingles():
		return "%s the %s" % ["to" if prep == "a" else "in", Idioma.t(camara)]  # i18n: no
	var masculino := camara.begins_with("Senado")
	if prep == "a" and masculino:
		return Idioma.t("al ") + camara
	return "%s %s %s" % [prep, "el" if masculino else "la", camara]


static func _consecuencias(col: VBoxContainer, ev: Dictionary, voto: Dictionary, tc: Dictionary, nombres: Dictionary, orden: Array, demora: float = 0.0) -> void:
	var texto := ""
	var primera_ok: bool = (int(voto["camara"]) >= int(voto["min_camara"])) if orden[0] == "camara" else (int(voto["senado"]) >= int(voto["min_senado"]))
	var segunda_ok: bool = (int(voto["senado"]) >= int(voto["min_senado"])) if orden[0] == "camara" else (int(voto["camara"]) >= int(voto["min_camara"]))
	if not primera_ok:
		texto = Idioma.t("El proyecto cae %s y no llega %s: pierdes capital político.") % [con_articulo("en", nombres[orden[0]]), con_articulo("a", nombres[orden[1]])]
	elif not segunda_ok:
		texto = Idioma.t("Aprobado %s, pero rechazado %s: el proyecto muere y pierdes capital político.") % [con_articulo("en", nombres[orden[0]]), con_articulo("en", nombres[orden[1]])]
	elif bool(tc["recurso"]) and not bool(tc.get("requerimiento", true)):  # issue #105: solo el control preventivo obligatorio (Art. 93 N° 1)
		texto = Idioma.t("Aprobado en ambas cámaras. Por ser orgánica constitucional o interpretativa pasa por el control preventivo obligatorio del Tribunal Constitucional: %s") % [Idioma.t("la declara inconstitucional, cae y pierdes capital político.") if bool(tc["cae"]) else (Idioma.t("objeta algunas disposiciones (rechazo parcial): se promulga sin ellas y rinde menos.") if bool(tc.get("parcial", false)) else Idioma.t("la encuentra conforme y se promulga."))]
	elif bool(tc["recurso"]) and bool(tc["cae"]):
		texto = Idioma.t("Aprobado en ambas cámaras, pero el Tribunal Constitucional acoge el recurso de la oposición: la norma cae y pierdes capital político.")
	elif bool(tc["recurso"]):
		texto = Idioma.t("Aprobado en ambas cámaras. La oposición recurrió al Tribunal Constitucional, pero fue rechazado: la norma se promulga.")
	else:
		texto = Idioma.t("Aprobado %s y %s. Se promulga sin reparos.") % [con_articulo("en", nombres[orden[0]]), con_articulo("en", nombres[orden[1]])]
	var tarjeta := PanelContainer.new()
	tarjeta.add_theme_stylebox_override("panel", Tema.caja(Color(0.06, 0.18, 0.3, 0.55), 14, Color("#2B5D86"), 1))
	var cv := VBoxContainer.new()
	cv.add_theme_constant_override("separation", 8)
	cv.add_child(Tema.etiqueta("Consecuencias", 14, Tema.TEXTO, true))
	var efectos: Variant = ev.get("efectos", null)
	if efectos != null and not efectos.is_empty():
		cv.add_child(_fila_efectos(efectos))
	cv.add_child(Tema.etiqueta(texto, 12, Tema.TEXTO))
	if primera_ok and segunda_ok and not bool(tc.get("cae", false)):
		cv.add_child(FirmaLey.crear(maxf(1.6, demora + 0.7)))  # issue #101: la firma presidencial se traza al promulgar
		GolpePrensa.titular_ley(cv, ev, maxf(2.0, demora + 1.2))  # ítem 63: portada del diario si la ley es grande
	tarjeta.add_child(cv)
	if primera_ok and segunda_ok and bool(tc.get("cae", false)):  # mejora #46: la ley que cae en el TC sacude la tarjeta (se apaga con «Reducir movimiento»)
		var ref: WeakRef = weakref(tarjeta)  # el temporizador del árbol sobrevive a la tarjeta: capturarla directo da «Lambda capture was freed» si se cierra antes de 0,3 s
		tarjeta.ready.connect(func() -> void: tarjeta.get_tree().create_timer(maxf(0.3, demora + 0.3)).timeout.connect(func() -> void:
			var viva: Control = ref.get_ref()
			if viva != null:
				GolpePrensa.temblar(viva, 6.0)), CONNECT_ONE_SHOT)
	col.add_child(tarjeta)
	var sabias := sabias_que(ev)
	if sabias != null and primera_ok and segunda_ok and not bool(tc.get("cae", false)):
		col.add_child(sabias)


static func texto_sabias_que(ev: Dictionary) -> String:
	## Ítem 197: dato cívico con el artículo constitucional del tipo de norma («articulo_constitucional» de data/leyes.json).
	var art := String(ev.get("articulo", "")).strip_edges()
	if art.is_empty():
		return ""
	var tipo := String(ev.get("tipo_ley", "")).strip_edges()
	return Idioma.t("Esta norma es %s y su tramitación se rige por el %s (Constitución Política de la República).") % [(Idioma.t("una «%s»") % tipo) if tipo != "" else Idioma.t("de rango legal"), art]


static func sabias_que(ev: Dictionary) -> Control:
	var texto := texto_sabias_que(ev)
	if texto.is_empty():
		return null
	var p := PanelContainer.new()
	p.name = "SabiasQue"
	p.add_theme_stylebox_override("panel", Tema.caja(Color(0.95, 0.76, 0.31, 0.10), 14, Tema.ORO, 1))
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 4)
	v.add_child(Tema.etiqueta("¿Sabías que…?", 13, Tema.ORO, true))
	v.add_child(Tema.etiqueta(texto, 12, Tema.TEXTO))
	p.add_child(v)
	return p


static func descripcion_limpia(titulo: String, desc: String) -> String:
	## Quita el título repetido al inicio («Se publica la Ley N° 21.810: Modifica…» → «Modifica…»).
	var t := titulo.strip_edges()
	if t != "" and desc.begins_with(t):
		var resto := desc.substr(t.length()).lstrip(" :·-–—").strip_edges()
		if resto.length() > 0:
			return resto.left(1).to_upper() + resto.substr(1)
	return desc


static func impacto_opciones(ops: Array) -> Control:
	## Revisión del usuario del 30-nov-2026 («evitaría que el jugador elija a ciegas»): bajo el enunciado, cada opción con
	## hacia dónde mueve cada indicador (↑ sube, ↓ baja; doble flecha si es un cambio grande), sin cifras exactas.
	var v := FilasUI.col(6)
	v.add_child(_centrada(Idioma.t("Qué implica cada opción"), 12, Tema.ORO, true))
	for op: Dictionary in ops:
		var partes: Array[String] = []
		for e in op.get("efectos", []):
			var d := float(e["delta"])
			if absf(d) < 0.5:
				continue
			var flecha := ("↑" if d > 0.0 else "↓").repeat(2 if absf(d) >= 3.0 else 1)
			partes.append("%s %s" % [String(TableroGabinete.NOMBRES_IND.get(String(e["ind"]), e["ind"])), flecha])
		if op.has("riesgo") or op.get("apuesta", false):
			partes.append(Idioma.t("con riesgo"))
		if op.has("insignia") or op.get("ingenio", false):  # §R13: abre un rasgo de tu personaje; §DT-3: la salida ingeniosa de una crisis
			partes.push_front("★ " + (Idioma.t(String(op["insignia"])) if op.has("insignia") else Idioma.t("Salida ingeniosa")))
		if op.has("diferido") or op.has("cadena"):
			partes.append(DuracionEfecto.marca_opcion(op))  # #155: «efecto en 12 semanas», «sigue en 6 semanas»
		var c := FilasUI.col(1)
		c.add_child(Tema.etiqueta(Idioma.t(String(op["texto"])), 12, Tema.TEXTO, false, 700))
		c.add_child(Tema.etiqueta(" · ".join(partes) if not partes.is_empty() else Idioma.t("Sin cambios inmediatos"), 11, Tema.TEXTO_SUAVE))
		v.add_child(FilasUI.tarjeta(c))
	return v


static func _fila_efectos(efectos: Array) -> GridContainer:
	var fila := GridContainer.new()  # rejilla: con 4 o más efectos, 2 columnas para que las palabras no se partan (revisión 16-dic, F10)
	fila.columns = 2 if efectos.size() >= 4 else maxi(1, efectos.size())
	fila.add_theme_constant_override("h_separation", 8)
	fila.add_theme_constant_override("v_separation", 6)
	var nombres := {"aprobacion": RotuloIndicador.largo(), "capital": Idioma.t("Capital político"), "cohesion": Idioma.t("Cohesión"), "fiscal": Idioma.t("Caja fiscal"), "riesgo_ejecucion": Idioma.t("Riesgo de ejecución"), "viviendas_anio": Idioma.t("Viviendas/año"), "rival": Idioma.t("Rival")}
	for ef in efectos:
		var d := float(ef["delta"])
		var bueno := d >= 0.0 if not String(ef["ind"]) in ["riesgo_ejecucion", "rival"] else d <= 0.0
		var cp := PanelContainer.new()
		cp.add_theme_stylebox_override("panel", Tema.caja(Color("#14405F"), 10))
		cp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var cvv := VBoxContainer.new()
		cvv.add_theme_constant_override("separation", 0)
		cvv.add_child(Tema.etiqueta(String(nombres.get(String(ef["ind"]), String(ef["ind"]))), 10, Tema.TEXTO_SUAVE))
		cvv.add_child(Tema.etiqueta(Tema.signo(d), 16, Tema.bien() if bueno else Tema.mal(), true))
		cp.add_child(cvv)
		fila.add_child(cp)
	return fila


static func evento(ev: Dictionary, al_continuar: Callable, nombres: Dictionary, _dia: int = 0, al_decidir: Callable = Callable(), al_ir: Callable = Callable(), region: String = "") -> Control:
	## Evento del día. Si trae votación, se muestra cámara por cámara en el orden de tramitación (origen -> revisora).
	## Evento regional (§FB #33): con `al_ir`, un botón secundario «Ir a la región» que, al continuar o decidir, lleva el mapa a `region`.
	if HojaMemoria.es(ev) and ev.get("opciones", null) == null:
		return HojaMemoria.crear(ev, al_continuar)  # R1-dictadura: aviso de memoria en su propia hoja (sin hora, con la fuente, «Recordar»)
	var ir := {"si": false}
	if al_ir.is_valid():
		var seguir := al_continuar
		al_continuar = func() -> void:
			if bool(ir["si"]):
				al_ir.call()
			seguir.call()
	var capa := Control.new()
	capa.set_anchors_preset(Control.PRESET_FULL_RECT)
	capa.set_meta("atras", "Responde el evento para seguir.")  # Atrás no salta un evento ni una votación
	capa.add_child(_fondo_radial())
	var arte_ev := ArtePropio.evento(ev)  # §DX: fondo propio del evento (por id o por familia), si existe
	var dos_col := Disposicion.activa() and not ev.has("escena") and not String(ev.get("id", "")).contains("franja")  # R2: horizontal en dos columnas
	if dos_col:
		capa.add_child(CategoriaEvento.lateral(ev, arte_ev))  # ilustración (o ícono de la categoría) a la izquierda, texto a la derecha
	elif arte_ev != "":
		capa.add_child(Tema.fondo_hero("", 0.72 if Disposicion.activa() else 0.5, 0.3, arte_ev))  # escritorio: franja más alta (la de 0,5 cortaba el sujeto)
	if ev.get("votacion", null) != null:  # votación del Congreso: música de tensión mientras está en pantalla
		Musica.tension(true)
		capa.tree_exiting.connect(func() -> void: Musica.tension(false))
	if ev.has("escena"):  # debate o entrevista: focos, EN VIVO / AL AIRE y puntos de ronda detrás del texto
		var esc: Dictionary = (ev["escena"] as Dictionary).duplicate()
		esc["titular"] = String(ev.get("titulo", ""))
		capa.add_child(EscenaTV.crear(esc))
	elif String(ev.get("id", "")).contains("franja"):  # franja electoral en TV: barras de color y reloj del spot
		capa.add_child(EscenaTV.crear({"nombre": Idioma.t("Franja electoral"), "tipo": "franja"}))
	var col := VBoxContainer.new()
	col.set_anchors_preset(Control.PRESET_FULL_RECT)
	col.offset_left = Disposicion.lado(16.0, 760.0)  # horizontal: el evento se lee en una columna centrada
	col.offset_right = -Disposicion.lado(16.0, 760.0)
	col.offset_top = Tema.margen_superior() + 18.0  # zona segura del teléfono: en la maqueta el título casi toca el borde
	if ev.has("escena") or String(ev.get("id", "")).contains("franja"):
		col.offset_top += 30.0  # la insignia EN VIVO / FRANJA ELECTORAL (y = 14 a 36) no tapa la cabecera de la escena
	col.offset_bottom = -53  # el botón principal queda en (16, 739, 358×52), igual que en las demás pantallas
	if dos_col:
		col.anchor_left = CategoriaEvento.ANCHO_LATERAL
		col.offset_left = 28.0
		col.offset_right = -40.0
	col.add_theme_constant_override("separation", 10)
	capa.add_child(col)
	var boton := Barras.boton_jugar()
	var v: Variant = ev.get("votacion", null)
	var paginas: Array = []
	if v != null:
		var origen := String(v.get("origen", "camara"))
		paginas = [origen, "senado" if origen == "camara" else "camara"]
	var estado := {"i": 0, "armar": Callable()}  # el diccionario se captura por referencia (la lambda no se ve a sí misma)
	estado["armar"] = func() -> void:
		for h in col.get_children():
			h.queue_free()
		var sc := ScrollContainer.new()  # con letra grande en un teléfono bajo el contenido se desplaza y los botones quedan fijos abajo
		sc.size_flags_vertical = Control.SIZE_EXPAND_FILL
		sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
		var cuerpo := VBoxContainer.new()
		cuerpo.add_theme_constant_override("separation", 10)
		cuerpo.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		sc.add_child(cuerpo)
		col.add_child(sc)
		var recorte := func() -> void:  # el sello cae desde grande: solo se recorta si de verdad hay que desplazar
			if is_instance_valid(sc) and is_instance_valid(cuerpo):
				sc.clip_contents = cuerpo.get_combined_minimum_size().y > sc.size.y + 0.5
		sc.resized.connect(recorte)
		cuerpo.minimum_size_changed.connect(recorte)
		var cab := (Idioma.t("EVENTO · %s") % String(ev["hora"]))
		if ev.has("escena"):  # debate o entrevista: cabecera de escena con el avance de las rondas
			cab = Idioma.t("%s · RONDA %d DE %d") % [String(ev["escena"]["nombre"]).to_upper(), int(ev["escena"]["ronda"]), int(ev["escena"]["rondas"])]
		if ev.has("informe"):
			cab = Idioma.t("INFORME ECONÓMICO · %s") % String(ev["hora"])
		cuerpo.add_child(_centrada(cab, 11, Tema.ORO, true) if ev.has("escena") else CategoriaEvento.insignia(ev, String(ev["hora"])))  # R2: ícono y color por categoría
		cuerpo.add_child(_centrada(Idioma.t(String(ev["titulo"])), 24, Tema.TEXTO, true))
		for t in TextosEvento.sublineas(ev):  # §C5-3: qué crisis sigue y su capítulo; #155: cuántas semanas dura o tarda su efecto
			cuerpo.add_child(_centrada(t, 12, Tema.ORO, false, 600))
		var pj_v: Variant = ev.get("personaje", {})  # agenda del elenco ampliado: su cara, nombre, cargo y lo que dice
		var pj: Dictionary = pj_v if pj_v is Dictionary else {}  # los arcos traen solo el id (su cara va en su propia tarjeta)
		if not pj.is_empty():
			cuerpo.add_child(CabeceraPersonaje.crear(pj, String(ev.get("linea", ""))))
		if ev.has("choque"):  # choque entre dos ministros: sus caras frente a frente (sim/choques_ministros.gd)
			cuerpo.add_child(EscenaChoque.crear(ev["choque"]))
		if ev.has("movilizacion"):  # paro o marcha de un gremio: escalera de fases, su dirigente y el costo semanal (sim/movilizaciones.gd)
			cuerpo.add_child(EscenaMovilizacion.crear(ev["movilizacion"]))
		if ev.has("caso"):  # caso de corrupción: portada del medio y las caras (sim/casos_corrupcion.gd)
			cuerpo.add_child(EscenaCaso.crear(ev["caso"]))
		if v == null:  # R2-interfaz: descripción, luego opciones y al final los efectos (antes el efecto iba primero, P11)
			var ef: Variant = ev.get("efectos", null)
			var decide: bool = ev.get("opciones", null) != null
			var desc := TextosEvento.descripcion(ev).trim_prefix(String(pj.get("rol", "\n")) + ". ")  # el cargo ya va en la burbuja
			if desc != "":  # la hoja de «lo que pasó» tras decidir trae solo la historia
				cuerpo.add_child(_centrada(descripcion_limpia(Idioma.t(String(ev["titulo"])), desc), 13, Tema.TEXTO_SUAVE))
			if String(ev.get("historia", "")) != "":  # hecho de una época (EscenarioEventos): lo que pasó en la realidad
				cuerpo.add_child(_centrada(Idioma.t("Lo que pasó: %s") % Idioma.t(String(ev["historia"])), 13, Tema.CREMA))
			if ef != null and not ef.is_empty():
				cuerpo.add_child(_fila_efectos(ef))
			if ev.has("informe"):  # informe trimestral de la economía (§CL): tabla, meta de inflación y proyección
				cuerpo.add_child(InformeEconomico.crear(ev["informe"]))
			if al_ir.is_valid():
				cuerpo.add_child(_boton_region(ir, region))
			if ev.has("modelo_3d"):  # baños del Metro: maqueta 3D de cada modelo y versión (dueño, 15-dic-2026)
				cuerpo.add_child(Banos3D.boton(ev["modelo_3d"], String(ev["titulo"]), capa))
			if decide and not al_decidir.is_valid() and not ev.has("escena") and not String(ev.get("id", "")).contains("franja"):
				cuerpo.add_child(impacto_opciones(ev["opciones"]))  # qué implica cada opción: no se elige a ciegas (con decisión, lo dice cada carta, §FB)
		else:
			var i: int = estado["i"]
			var voto: Dictionary = v["voto"]
			var pag_ok := true
			var golpe := 0.0
			if VotacionAcusacion.es(v):  # §FB #110: acusación constitucional (Cámara: ¿ha lugar?; Senado solo si lo declara)
				golpe = VotacionAcusacion.pagina(cuerpo, String(paginas[i]), v, nombres, String(ev.get("descripcion", "")) if i == 0 else "")
				Feedback.sonar("mazo")
				if i == 1 or not VotacionAcusacion.sigue(v):
					VotacionAcusacion.consecuencias(cuerpo, ev, v, golpe)
				i = -1  # ya armada: no pasa por las páginas de una ley
			elif i == 0 and VotacionJunta.toca(v):  # las dos cámaras en una sola página, si así se eligió
				VotacionJunta.armar(cuerpo, ev, v, nombres, paginas)
				estado["i"] = 1
				i = -1
			if i >= 0 and i < 2:
				golpe = _pagina_votacion(cuerpo, String(paginas[i]), voto, nombres, int(v.get("oficialismo", {}).get(paginas[i], 0)))
				Feedback.sonar("mazo")  # ítem 207: el mazo al conocerse la votación de cada cámara
				var fav: int = int(voto["camara"]) if paginas[i] == "camara" else int(voto["senado"])
				pag_ok = fav >= int(voto["min_camara" if paginas[i] == "camara" else "min_senado"])
			var desde := cuerpo.get_child_count()
			if i == 0 and pag_ok:
				_camino(cuerpo, paginas, 0, nombres, golpe)
			if i == 1 or (i == 0 and not pag_ok):
				_consecuencias(cuerpo, ev, voto, v["tc"], nombres, paginas, golpe)
			VotacionJunta.despues_desde(cuerpo, desde, golpe)
		if ev.get("opciones", null) != null and al_decidir.is_valid():  # decisión del jugador: no gasta movimientos
			var ops: Array = ev["opciones"]
			cuerpo.add_child(_centrada(Idioma.t("Elige una carta"), 12, Tema.ORO, true))  # §FB: las opciones son cartas, no un formulario
			for pos in range(ops.size()):
				var k: int = orden_opciones(String(ev.get("id", "")), ops.size())[pos]  # E20: la mejor opción no siempre va primero
				var ob := CartaOpcion.crear(ops[k], k, false, pos)
				var decidir := func() -> void:  # una sola vez, al tocar (`elegida`); la animación viene después
					if capa.is_queued_for_deletion() or estado.has("decidido"): return
					estado["decidido"] = true
					al_decidir.call(k)
				ob.elegida.connect(decidir)
				ob.pressed.connect(func() -> void:
					if capa.is_queued_for_deletion(): return  # ítem 272: un doble toque no decide ni avanza la cola dos veces
					decidir.call()
					estado.erase("armar")
					capa.queue_free()
					al_continuar.call())
				cuerpo.add_child(ob)
			Movimiento.escalonar(cuerpo, 0.0, Movimiento.PASO, 24)
			return
		var b := Barras.boton_jugar()
		b.custom_minimum_size = Vector2(0, 52)
		b.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART  # «Pasa a la Cámara de Diputadas y Diputados» no cabe en una línea: baja a dos
		var ultima := v == null or int(estado["i"]) == 1 or not VotacionJunta.pasa(v, paginas, int(estado["i"]))
		b.text = Idioma.t("Continuar") if ultima else Idioma.t("Pasa %s") % con_articulo("a", nombres[paginas[1]])
		if v != null and not VotacionAcusacion.es(v) and (int(estado["i"]) == 0 or VotacionJunta.toca(v)):
			cuerpo.add_child(VotacionJunta.cambiar(func() -> void: estado["i"] = 0; estado["armar"].call()))
		b.pressed.connect(func() -> void:
			if capa.is_queued_for_deletion(): return  # ítem 272: un segundo toque rápido no llama dos veces a al_continuar
			if ultima:
				estado.erase("armar")  # rompe el ciclo diccionario -> lambda -> diccionario (si no, la pantalla nunca se libera)
				capa.queue_free()
				al_continuar.call()
			else:
				estado["i"] = int(estado["i"]) + 1
				estado["armar"].call())
		col.add_child(b)
	boton.free()
	estado["armar"].call()
	capa.tree_exited.connect(func() -> void: estado.clear())  # la lambda «armar» guarda `estado` (ciclo de referencias): se rompe al cerrar la hoja
	GlosarioContextual.vigilar(capa)  # R2-interfaz: siglas y términos tocables también en eventos y votaciones
	return capa


static func _boton_region(ir: Dictionary, region: String) -> Control:
	## «Ir a la región» (secundario, centrado): no cierra el evento; al seguir, el mapa se acerca a la región. Se puede deshacer.
	var b := Tema.boton_secundario("Ir a la región", Tema.CREMA, 44.0)
	b.name = "IrRegion"
	Ajustes.fijar_ancho(b, 180.0)
	b.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	b.tooltip_text = Idioma.t("Al seguir, el mapa se acerca a %s") % region
	b.toggle_mode = true  # un segundo toque lo deshace
	b.toggled.connect(func(si: bool) -> void:
		ir["si"] = si
		b.text = (Idioma.t("Al seguir: %s") % region if region.length() <= 22 else Idioma.t("Al seguir: la región")) if si else Idioma.t("Ir a la región"))
	return b


static func eventos_de_votaciones(motor: MotorTurno) -> Array[Dictionary]:
	## Las leyes que llegaron a votación esta semana se muestran cámara por cámara.
	var evs: Array[Dictionary] = []
	for vt in motor.votaciones_semana:
		var carta: Dictionary = motor._cartas_por_id[vt["carta_id"]]
		var tipo := motor.legal.tipo(String(carta["requisitos"]["ley"]))
		if motor.legal.sin_congreso():  # época sin Congreso (EscenarioCamaras): se promulga por decreto, sin hemiciclo
			evs.append({"titulo": Idioma.t(String(carta["titulo"])), "hora": Idioma.t("DECRETO"), "descripcion": Idioma.t("Promulgado por decreto: en esta época no hay Congreso."), "efectos": carta["efectos"], "votacion": null})
			continue
		evs.append({"titulo": Idioma.t(String(carta["titulo"])), "hora": Idioma.t("VOTACIÓN"), "descripcion": Idioma.t(String(tipo["nombre"])),
				"efectos": carta["efectos"], "tipo_ley": String(tipo.get("nombre", "")), "articulo": String(tipo.get("articulo_constitucional", "")),
				"votacion": {"voto": vt["voto"], "tc": vt["tc"], "aprobada": vt["aprobada"], "origen": vt["origen"], "oficialismo": motor.legal.oficialismo(motor.estado)}})  # §FB #65
	return evs


static func orden_opciones(id: String, n: int) -> Array[int]:
	## E20: en 2 de cada 3 eventos la mejor opción venía primero y la primera carta iba destacada. El orden se baraja con el id del evento,
	## así es el mismo cada vez que sale ese evento y no depende del azar de la partida. El índice que se decide sigue siendo el del dato.
	var orden: Array[int] = []
	for i in range(n):
		orden.append(i)
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(id)
	for i in range(n - 1, 0, -1):
		var j := rng.randi_range(0, i)
		var t := orden[i]
		orden[i] = orden[j]
		orden[j] = t
	return orden
