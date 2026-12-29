class_name PanelAgenda
extends RefCounted
## Agenda legislativa del gobierno en la pestaña Congreso (pedido del usuario del 27-nov-2026: «Falta poder solicitar que
## se presenten leyes desdé mi gobierno»). Solo lee y llama a motor.agenda (docs/DECISIONES.md §BM): proyectos en
## trámite, catálogo por categoría con su costo en movimientos, urgencias con capital y probabilidad, delegar en el
## ministro del área y el Corrector como alternativas tocables (nunca un «no» seco).

const POR_PAGINA := 8
const OFRECE_RETIRAR := 0.6  # bajo esta probabilidad la tarjeta ofrece retirar el proyecto
const ETAPAS := [["primer_tramite", "1.er trámite"], ["segundo_tramite", "2.º trámite"], ["comision_mixta", "Mixta"], ["tc", "TC"], ["promulgacion", "Ley"]]
static var _recien := ""  # proyecto recién presentado: llega a la agenda destacado
static var _etapa_vista := {}  # carta_id -> etapa la última vez que se mostró: si avanzó, la etapa nueva late


static func _area(cat: String) -> String:
	return Idioma.t("Descentralización") if cat == "descentralizacion" else Idioma.t(String(TableroGabinete.AREAS.get(cat, cat.capitalize())))


static func _costo(n: int) -> HBoxContainer:
	## «⚡ 2»: costo en movimientos con el mismo rayo de la cabecera.
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 2)
	h.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var ic := Icono.crear("bolt", Tema.ORO, 16.0, true)  # tamaño de la guía junto a texto
	ic.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	h.add_child(ic)
	h.add_child(Tema.etiqueta_corta(str(n), 12, Tema.ORO, true))
	return h


static func texto_contador(ea: Dictionary) -> String:
	## Cabecera de la agenda: «2 de 3 en trámite»; con mayoría propia no hay tope (maximo = -1, §FB) y antes decía «0 de -1».
	if int(ea["maximo"]) < 0:
		return Idioma.t("Agenda del gobierno · %d en trámite · sin tope por tu mayoría") % int(ea["en_tramite"])
	return Idioma.t("Agenda del gobierno · %d de %d en trámite") % [int(ea["en_tramite"]), int(ea["maximo"])]


static func tramite(motor: MotorTurno, al_cambio: Callable = Callable()) -> VBoxContainer:
	## Proyectos del gobierno en trámite: etapa, cámara, semanas restantes, probabilidad estimada y si va delegado.
	var col := FilasUI.col(6)
	var ea := motor.agenda.estado_agenda()
	col.add_child(Tema.etiqueta(texto_contador(ea), 15, Tema.TEXTO, true))
	var lista := motor.agenda.en_tramite()
	if lista.is_empty():
		col.add_child(Tema.etiqueta("Aún no presentas proyectos propios. Abajo eliges uno y su urgencia.", 12, Tema.TEXTO_SUAVE))
	for p in lista:
		var v := FilasUI.col(3)
		var nuevo := String(p["carta_id"]) == _recien
		v.add_child(Tema.etiqueta((Idioma.t("Recién presentado · ") if nuevo else "") + Idioma.t(String(p["titulo"])), 12, Tema.ORO if nuevo else Tema.TEXTO, false, 600))
		v.add_child(_etapas(String(p["carta_id"]), String(p["etapa"])))
		var area := _area(String(p.get("categoria", "")))  # mejora #97: el ministerio que patrocina el proyecto
		var donde := (area + " · " if area != "" else "") + String(p["etapa_nombre"]) + ((" · " + String(motor.catalogo_leyes["congreso"]["nombres"].get(p["camara"], p["camara"]))) if String(p["camara"]) != "" else "")
		v.add_child(Tema.etiqueta(Idioma.t("%s · faltan %d %s%s") % [donde, int(p["semanas_restantes"]), Idioma.t("semana" if int(p["semanas_restantes"]) == 1 else "semanas"), Idioma.t(" · delegado") if bool(p["delegada"]) else ""], 11, Tema.TEXTO_SUAVE))
		if String(p["etapa"]) == "comision_mixta":  # #101: qué es la comisión mixta y por qué ocurre
			v.add_child(Tema.etiqueta("Comisión mixta: diputados y senadores buscan un texto común porque las cámaras no se pusieron de acuerdo.", 11, Tema.TEXTO_SUAVE))
		var prob := float(p["prob_aprobacion"])
		var fila := HBoxContainer.new()
		fila.add_theme_constant_override("separation", 8)
		var barra := FilasUI.chip_barra(prob * 100.0, PanelDelegar.color_riesgo(1.0 - prob))
		barra.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		barra.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		fila.add_child(barra)
		fila.add_child(Tema.etiqueta_corta(Idioma.t("aprobación %s") % Tema.pct(prob * 100.0), 11, Tema.TEXTO, false, 600))
		v.add_child(fila)
		var retirar := PanelRetiro.boton(motor, String(p["carta_id"]), al_cambio) if prob < OFRECE_RETIRAR else null  # n.º 35; los demás se retiran desde «Tabla y comisiones»
		if retirar != null:
			v.add_child(retirar)
		elif prob < OFRECE_RETIRAR and MotorAgenda.ETAPAS_VOTO.has(p["etapa"]):  # recién presentado: la comisión lo recibe al cerrar la semana
			v.add_child(Tema.etiqueta("Podrás retirarlo desde la próxima semana.", 11, Tema.TEXTO_SUAVE))
		var t := FilasUI.tarjeta(v, Tema.PANEL, Tema.ORO if nuevo else Color(0, 0, 0, 0))
		col.add_child(t)
		if nuevo and Movimiento.activo():  # el proyecto llega a la agenda: entra y late
			Movimiento.aparecer(t, 0.1)
			Movimiento.latido.call_deferred(t, 1.06)
	_recien = ""
	return col


static func _etapas(id: String, etapa: String) -> HBoxContainer:
	## Pasos del trámite: hechos en dorado, el actual con borde crema (late si avanzó desde la última vez), los que faltan tenues.
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 4)
	var actual: int = ETAPAS.map(func(e: Array) -> String: return e[0]).find(etapa)
	var antes: int = ETAPAS.map(func(e: Array) -> String: return e[0]).find(String(_etapa_vista.get(id, etapa)))
	var avanzo := antes >= 0 and antes < actual
	_etapa_vista[id] = etapa
	for i in range(ETAPAS.size()):
		var l := Tema.etiqueta_corta(String(ETAPAS[i][1]), 10, Tema.TINTA if i < actual else (Tema.TEXTO if i == actual else Tema.TEXTO_SUAVE), i == actual)
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var fondo := Tema.ORO if i < actual else (Tema.OCEANO if i == actual else Color(Tema.OCEANO, 0.4))
		var caja := Tema.caja(fondo, 6, Tema.CREMA if i == actual else Color(0, 0, 0, 0), 1 if i == actual else 0)
		caja.content_margin_top = 2.0
		caja.content_margin_bottom = 2.0
		l.add_theme_stylebox_override("normal", caja)
		h.add_child(l)
		if avanzo and i >= antes and i <= actual and Movimiento.activo():
			_avanzar(l, caja, i == actual, 0.35 + 0.3 * float(i - antes))
	return h


static func _avanzar(l: Label, caja: StyleBoxFlat, llega: bool, demora: float) -> void:
	## El proyecto avanzó: cada etapa cumplida se dora una tras otra y, al final, se enciende el borde de la etapa a la que llegó, que late.
	var fondo := caja.bg_color
	var borde := caja.border_color
	var tinta := l.get_theme_color("font_color")
	var tw := l.create_tween()
	if llega:
		caja.border_color = Color(borde, 0.0)
		tw.tween_interval(demora)
		tw.tween_callback(func() -> void: Movimiento.latido(l, 1.2))
		tw.tween_property(caja, "border_color", borde, 0.3)
		return
	caja.bg_color = Tema.OCEANO
	l.add_theme_color_override("font_color", Tema.TEXTO)
	tw.tween_interval(demora)
	tw.tween_property(caja, "bg_color", fondo, 0.3)
	tw.parallel().tween_callback(func() -> void: l.add_theme_color_override("font_color", tinta)).set_delay(0.1)


static func presentar(motor: MotorTurno, al_presentar: Callable, abierto_inicial: String = "") -> VBoxContainer:
	## «Presentar un proyecto»: categorías, catálogo y, al tocar uno, sus urgencias, la delegación y el Corrector.
	## Atajo: el chip «En tu mano» reúne las leyes de tu mano, y la carta elegida en la mano llega ya desplegada.
	var col := FilasUI.col(8)
	col.add_child(Tema.etiqueta("Presentar un proyecto", 15, Tema.TEXTO, true))
	var ea := motor.agenda.estado_agenda()
	if not bool(ea["puede_presentar"]):
		col.add_child(Tema.etiqueta(Razones.texto({"razon": ea["razon"]}), 12, Tema.ORO, false, 600))
		return col
	for rr in motor.agenda.reingresables():  # D14 b: tras un rechazo, la versión reducida vuelve sin esperar
		var rid := String(rr["carta_id"])
		var b := Tema.boton(Idioma.t("Reingresar versión reducida: «%s» (%d %% del efecto, %d mov., %s de aprobación)") % [Idioma.t(String(rr["titulo"])), roundi(float(rr["escala"]) * 100.0), int(rr["costo"]), Tema.pct(float(rr["prob"]) * 100.0)], Tema.OCEANO.lightened(0.14), Tema.TEXTO, 12, Tema.TACTIL)
		b.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		b.pressed.connect(func() -> void:
			if bool(motor.agenda.reingresar_reducida(rid).get("ok", false)):
				Feedback.sonar("decision")
				_recien = rid
				al_presentar.call(Idioma.t("Versión reducida reingresada: «%s». Lo ves arriba, en la agenda del gobierno.") % Idioma.t(String(motor._cartas_por_id[rid]["titulo"]))))
		col.add_child(b)
	var catalogo := motor.agenda.agenda_catalogo()
	if catalogo.is_empty():
		col.add_child(Tema.etiqueta("Con tu gabinete y esta etapa no hay proyectos de ley presentables. Revisa el gabinete o espera la próxima ventana.", 12, Tema.TEXTO_SUAVE))
		return col
	var en_mano := {}
	for c in motor.estado.mano:
		en_mano[String(c["id"])] = true
	var hay_mano := catalogo.any(func(e: Dictionary) -> bool: return en_mano.has(String(e["carta_id"])))
	var cats: Array[String] = (["mano", ""] as Array[String]) if hay_mano else ([""] as Array[String])
	for e in catalogo:
		if not cats.has(String(e["categoria"])):
			cats.append(String(e["categoria"]))
	var inicial_en := catalogo.any(func(e: Dictionary) -> bool: return String(e["carta_id"]) == abierto_inicial)
	var estado := {"cat": "mano" if hay_mano else "", "abierto": abierto_inicial if inicial_en else "", "max": POR_PAGINA}
	var chips := HBoxContainer.new()
	chips.add_theme_constant_override("separation", 6)
	var sc := ScrollContainer.new()
	sc.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	sc.custom_minimum_size = Vector2(0, Tema.TACTIL)
	sc.add_child(chips)
	col.add_child(sc)
	var lista := FilasUI.col(6)
	col.add_child(lista)
	col.add_child(Tema.etiqueta("Probabilidades estimadas con el Congreso de hoy: cambian con tu capital, tu cohesión y la coalición.", 11, Tema.TEXTO_SUAVE))
	col.add_child(FilasUI.nota("Cifras ilustrativas"))
	var acc := {}
	acc["pintar"] = func() -> void:
		for c in chips.get_children():
			var on: bool = String(c.get_meta("cat")) == estado["cat"]
			Tema.colorear(c as Button, Tema.ORO if on else Tema.PANEL, Tema.TINTA if on else Tema.TEXTO, 22, Tema.ORO, 1)
		for h in lista.get_children():
			h.queue_free()
		var vistos := 0
		for e in catalogo:
			if estado["cat"] == "mano" and not en_mano.has(String(e["carta_id"])):
				continue
			if estado["cat"] != "" and estado["cat"] != "mano" and String(e["categoria"]) != estado["cat"]:
				continue
			vistos += 1
			if vistos > int(estado["max"]):
				var mas := Tema.boton("Ver más proyectos", Tema.OCEANO.lightened(0.14), Tema.TEXTO, 12, Tema.TACTIL)
				mas.pressed.connect(func() -> void:
					estado["max"] = int(estado["max"]) + POR_PAGINA
					acc["pintar"].call())
				lista.add_child(mas)
				break
			lista.add_child(_entrada(motor, e, String(estado["abierto"]) == String(e["carta_id"]), func() -> void:
				estado["abierto"] = "" if estado["abierto"] == e["carta_id"] else String(e["carta_id"])
				acc["pintar"].call(), al_presentar))
	for cat in cats:
		var b := Tema.boton(Idioma.t("Todas") if cat == "" else (Idioma.t("En tu mano") if cat == "mano" else _area(cat)), Tema.PANEL, Tema.TEXTO, 12, Tema.TACTIL)
		b.set_meta("cat", cat)
		b.pressed.connect(func() -> void:
			estado["cat"] = cat
			estado["abierto"] = ""
			estado["max"] = POR_PAGINA
			acc["pintar"].call())
		chips.add_child(b)
	acc["pintar"].call()
	col.tree_exited.connect(func() -> void: acc.clear())  # la lambda de «pintar» guarda `acc` (ciclo de referencias) y el catálogo: al cerrar el panel se rompe el ciclo (fuga de ~1,5 MB por apertura de Congreso)
	return col


static func _entrada(motor: MotorTurno, e: Dictionary, abierta: bool, al_tocar: Callable, al_presentar: Callable) -> Control:
	var v := FilasUI.col(6)
	var cab := Button.new()
	cab.custom_minimum_size = Vector2(0, 52)
	for st in ["normal", "hover", "pressed", "focus"]:
		cab.add_theme_stylebox_override(st, StyleBoxEmpty.new())
	cab.pressed.connect(al_tocar)
	if motor._cartas_por_id.has(String(e["carta_id"])):  # #24: mantener el dedo muestra la ficha de la carta
		PulsacionLarga.enganchar(cab, motor._cartas_por_id[String(e["carta_id"])], motor)
	var fila := HBoxContainer.new()
	fila.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	fila.add_theme_constant_override("separation", 8)
	fila.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var tx := FilasUI.col(1)
	tx.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tx.custom_minimum_size.x = 1.0
	tx.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var titulo := Tema.etiqueta_corta(Idioma.t(String(e["titulo"])), 12, Tema.TEXTO, false, 600)
	titulo.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART  # hasta dos líneas: la tarjeta tiene alto para ambas; sobre eso, «…»
	titulo.max_lines_visible = 2
	titulo.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	tx.add_child(titulo)
	fila.minimum_size_changed.connect(func() -> void:  # la cabecera (un botón) crece con el título de dos líneas
		cab.custom_minimum_size.y = maxf(52.0, fila.get_combined_minimum_size().y + 10.0))
	var simple: Dictionary = e["urgencias"][0]
	var sub := Tema.etiqueta_corta(Idioma.t("aprobación %s · %s · %s") % [Tema.pct(float(simple["prob"]) * 100.0), _area(String(e["categoria"])), Idioma.t(String(motor.legal.tipo(String(e["tipo_ley"])).get("nombre", e["tipo_ley"])))], 11, Tema.TEXTO_SUAVE)
	sub.clip_text = true  # lo importante va primero: si no cabe, se corta el tipo de ley
	sub.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	tx.add_child(sub)
	for l in tx.get_children():
		(l as Control).mouse_filter = Control.MOUSE_FILTER_IGNORE
	fila.add_child(tx)
	fila.add_child(_costo(int(e["costo_mov"])))
	cab.add_child(fila)
	v.add_child(cab)
	if abierta:
		v.add_child(_detalle(motor, e, al_presentar))
	return FilasUI.tarjeta(v, Tema.PANEL, Tema.ORO if abierta else Color(0, 0, 0, 0))


static func _detalle(motor: MotorTurno, e: Dictionary, al_presentar: Callable) -> VBoxContainer:
	var v := FilasUI.col(6)
	var id := String(e["carta_id"])
	var carta: Dictionary = motor._cartas_por_id[id]
	var ministro := motor.gabinete.titular(String(e["categoria"]))
	var delegar := CheckButton.new()
	Interruptor.aplicar(delegar)
	delegar.custom_minimum_size = Vector2(0, Tema.TACTIL)
	delegar.add_theme_font_size_override("font_size", 12)
	delegar.text = "Delegar en el ministro"
	if ministro != "" and bool(motor.gabinete.validar_delegacion(ministro)["ok"]):
		delegar.text = Idioma.t("Delegar en %s · %s · falla %s") % [motor.catalogo_ministros[ministro]["alias"], Tema.cuantos(int(motor.catalogo_leyes["delegacion"].get("costo_mov", 0)), Idioma.t("movimiento"), Idioma.t("movimientos")),
				Tema.pct(motor.gabinete.prob_fallo(carta, ministro) * 100.0)]  # R1-equilibrio: delegar cuesta movimientos
	else:
		delegar.disabled = true
	delegar.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	var respuesta := FilasUI.col(4)
	v.add_child(Tema.etiqueta("Elige la urgencia (más rápida cuesta capital político):", 11, Tema.TEXTO_SUAVE))
	for u in e["urgencias"]:
		var b := Tema.boton(Idioma.t("%s · %s · %d días · aprobación %s") % [Tema.dec(float(u["costo_capital"]), 0), Idioma.t(String(u["nombre"])), int(u["dias"]), Tema.pct(float(u["prob"]) * 100.0)], Tema.ROJO if String(u["id"]) == "simple" else Tema.OCEANO.lightened(0.14), Tema.TEXTO, 12, Tema.TACTIL)
		b.icon = Icono.textura_capital(Tema.TEXTO)  # «[columna] 2 · Simple · 30 días»: el costo en capital va primero, con su ícono
		b.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		b.disabled = not bool(u["alcanza"])
		if b.disabled:  # apagada, pero dice por qué (nunca un «no» seco)
			b.text += Idioma.t(" · falta capital (tienes %s)") % Tema.dec(motor.estado.ind("capital"), 0)
		b.pressed.connect(func() -> void: _enviar(motor, id, String(u["id"]), ministro, delegar.button_pressed, respuesta, al_presentar))
		v.add_child(b)
	v.add_child(delegar)
	if not (e["corrector"] as Dictionary).is_empty():
		v.add_child(Tema.etiqueta("Apoyo bajo en el Congreso. Alternativas:", 11, Tema.ORO, false, 600))
		_opciones(motor, id, ministro, delegar, e["corrector"], respuesta, al_presentar)
	v.add_child(respuesta)
	return v


static func _enviar(motor: MotorTurno, id: String, urgencia: String, ministro: String, delegar: bool, respuesta: VBoxContainer, al_presentar: Callable) -> void:
	if HojaReeleccion.interceptar(motor, id, respuesta.get_tree().current_scene if respuesta.is_inside_tree() else null, _enviar.bind(motor, id, urgencia, ministro, delegar, respuesta, al_presentar)):
		return  # §R19: la reforma de reelección pregunta antes qué reelección va al Congreso
	var r := motor.agenda.presentar(id, urgencia, ministro, delegar)
	if bool(r.get("ok", false)):
		Feedback.sonar("decision")
		_recien = id
		al_presentar.call(Idioma.t("Proyecto presentado: «%s», urgencia %s. Lo ves arriba, en la agenda del gobierno.") % [Idioma.t(String(motor._cartas_por_id[id]["titulo"])), Idioma.t(String(motor.agenda.urgencia(urgencia)["nombre"])).to_lower()])
		return
	for h in respuesta.get_children():
		h.queue_free()
	respuesta.add_child(Tema.etiqueta(Razones.texto(r), 12, Tema.ORO, false, 600))  # el Corrector: nunca un «no» seco
	if r.has("corrector"):
		_opciones(motor, id, ministro, null, r["corrector"], respuesta, al_presentar)


static func _opciones(motor: MotorTurno, id: String, ministro: String, delegar: CheckButton, corrector: Dictionary, destino: VBoxContainer, al_presentar: Callable) -> void:
	## Opciones del Corrector: otra urgencia (tocable: la presenta así), versión por tramos o esperar (solo explican).
	for o in corrector.get("opciones", []):
		if String(o["tipo"]) == "urgencia":
			var b := Tema.boton(Idioma.t(String(o["texto"])), Tema.OCEANO.lightened(0.14), Tema.TEXTO, 12, Tema.TACTIL)
			b.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			b.pressed.connect(func() -> void: _enviar(motor, id, String(o["urgencia"]), ministro, delegar != null and delegar.button_pressed, destino, al_presentar))
			destino.add_child(b)
		else:
			destino.add_child(Tema.etiqueta("· " + Idioma.t(String(o["texto"])), 11, Tema.TEXTO_SUAVE))
