class_name PanelesDia
extends RefCounted
## Paneles inferiores de la pantalla de día: Comité, Congreso y Gabinete. Construyen Controls a partir del motor.


static func _scroll(contenido: BoxContainer) -> ScrollContainer:
	var sc := ScrollContainer.new()
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	sc.size_flags_vertical = Control.SIZE_EXPAND_FILL
	sc.add_child(contenido)
	contenido.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	return sc


static func _tarjeta(hijo: Control, color: Color = Tema.PANEL) -> PanelContainer:
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", Tema.caja(color, 14))
	p.add_child(hijo)
	return p


static func _chip(titulo: String, valor: String, color: Color, tinta: Color = Tema.TINTA) -> PanelContainer:
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 0)
	v.add_child(Tema.etiqueta(titulo, 10, tinta))
	var val := Tema.etiqueta_corta(valor, 13 if valor.length() <= 10 else 11, tinta, true)  # una línea: «Prefactibilidad» no se parte ni se corta
	v.add_child(val)
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", Tema.caja(color, 10))
	p.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	p.add_child(v)
	return p


static func _camara_bloques(motor: MotorTurno, camara: bool, titulo: String, col: VBoxContainer) -> void:
	var comp := motor.legal.composicion(motor.estado, camara)
	var fila := HBoxContainer.new()
	fila.add_child(Tema.etiqueta_corta(titulo, 15, Tema.TEXTO, true))
	var espacio := Control.new()
	espacio.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	fila.add_child(espacio)
	fila.add_child(Tema.etiqueta_corta(Idioma.t("%d miembros") % int(comp["total"]), 11, Tema.TEXTO_SUAVE))
	col.add_child(fila)
	var h := Hemiciclo.new()
	h.custom_minimum_size = Vector2(0, 150 if not camara else 170)
	h.configurar_bloques(int(comp["total"]), [[comp["propios"], Tema.ORO], [comp["aliados"], Tema.bien()], [comp["oposicion"], Tema.oposicion()]], int(comp["propios"]) + int(comp["aliados"]), Idioma.t("apoyo esperado"))
	col.add_child(h)
	h.animar(0.9)
	var minimo := int(motor.legal.tipo("quorum_calificado").get("votos_minimos_camara" if camara else "votos_minimos", 0))
	var leyenda := HBoxContainer.new()
	leyenda.alignment = BoxContainer.ALIGNMENT_CENTER
	leyenda.add_theme_constant_override("separation", 10)
	for par in [[Tema.ORO, Idioma.t("Tu bancada %d") % int(comp["propios"])], [Tema.bien(), Idioma.t("Aliados %d") % int(comp["aliados"])], [Tema.oposicion(), (Idioma.t("Gobierno y otros %d") if motor.estado.etapa == "oposicion" else Idioma.t("Oposición %d")) % int(comp["oposicion"])]]:  # en la oposición, el resto es el gobierno
		leyenda.add_child(Icono.crear("dot", par[0], 12.0))
		leyenda.add_child(Tema.etiqueta_corta(par[1], 11, Tema.TEXTO_SUAVE))
	col.add_child(leyenda)
	col.add_child(Tema.etiqueta(Idioma.t("Mayoría necesaria para leyes de quórum calificado: %d votos.") % minimo, 11, Tema.TEXTO_SUAVE))
	col.add_child(FilasUI.nota(Idioma.t("Asistencia a las votaciones: %s de presentes (supuesto ilustrativo).") % Tema.pct(float(motor.catalogo_leyes["congreso"]["asistencia_presentes"]) * 100.0)))  # #106


static func _resumen_semana(motor: MotorTurno) -> PanelContainer:
	## §R9: una tarjeta corta con lo que importa esta semana: tu apoyo en cada cámara y los proyectos que se votan pronto.
	var v := FilasUI.col(4)
	v.name = "ResumenSemana"
	v.add_child(Tema.etiqueta(Idioma.t("ESTA SEMANA EN EL CONGRESO"), 10, Tema.ORO, true))
	for camara in [true, false]:
		var comp := motor.legal.composicion(motor.estado, camara)
		var apoyo := int(comp["propios"]) + int(comp["aliados"])
		var mayoria := floori(float(comp["total"]) / 2.0) + 1
		v.add_child(Tema.etiqueta((Idioma.t("Cámara: %d de %d votos a favor esperados (mayoría: %d).") if camara else Idioma.t("Senado: %d de %d votos a favor esperados (mayoría: %d).")) % [apoyo, int(comp["total"]), mayoria], 12, Tema.bien() if apoyo >= mayoria else Tema.TEXTO, false, 600))
	var pronto := 0
	for p in motor.estado.proyectos_ley:
		pronto += 1 if int(p["dia_votacion"]) - motor.estado.dia_actual <= motor.estado.dias_por_turno * 2 else 0
	var n := motor.estado.proyectos_ley.size()
	v.add_child(Tema.etiqueta(Idioma.t("Sin proyectos en trámite: presenta uno más abajo o juega una carta con ley.") if n == 0 else Idioma.t("%d en trámite; %d se votan en las próximas dos semanas.") % [n, pronto], 12, Tema.TEXTO_SUAVE, false, 600))
	return _tarjeta(v)


static func _sin_congreso() -> PanelContainer:
	## Estado de la pestaña Congreso en una época sin Congreso (Colonia, juntas, régimen militar): se gobierna por decreto.
	var v := FilasUI.col(6)
	v.name = "SinCongreso"
	v.add_child(FilasUI.titulo(Idioma.t("Sin Congreso en esta época")))
	v.add_child(Tema.etiqueta(Idioma.t("No hay Congreso que funcione: las leyes se dictan por decreto, sin votación ni Tribunal Constitucional, y no hay elección parlamentaria."), 12, Tema.TEXTO_SUAVE))
	return _tarjeta(v)


static func congreso(motor: MotorTurno, al_abrir_obra: Callable = Callable(), al_cartera: Callable = Callable(), al_presentar: Callable = Callable(), abierto: String = "", al_promesa: Callable = Callable(), pliegue: float = 0.0) -> Control:
	## pliegue: alto visible del panel. Con él, lo que cae bajo la vista se arma en los cuadros siguientes (ArmadoPorPartes, FPS
	## 29-dic-2026); sin él (0), todo en el acto. El árbol final es el mismo.
	var est := motor.estado
	var nombres: Dictionary = motor.catalogo_leyes["congreso"]["nombres"]
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 10)
	var der := col  # lo que va después de las cámaras: en el teléfono sigue en la misma columna
	var raiz: BoxContainer = col
	if Disposicion.activa():  # escritorio ancho: las cámaras a la izquierda y la tramitación, las obras y el legado a la derecha
		var dos := HBoxContainer.new()
		dos.add_theme_constant_override("separation", 24)
		col.custom_minimum_size = Vector2(430, 0)
		col.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
		der = VBoxContainer.new()
		der.add_theme_constant_override("separation", 10)
		der.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		dos.add_child(col)
		dos.add_child(der)
		raiz = dos
	var a := ArmadoPorPartes.new(pliegue, [col, der])
	if est.etapa == "previa":  # etapa previa (§DZ): inscripción de candidaturas parlamentarias por región
		a.poner(col, func() -> Node: return PanelInscripcion.crear(motor, al_presentar))
		a.poner(col, func() -> Node: return PanelPactos.crear(motor, al_presentar))
		a.poner(col, func() -> Node: return PanelPartido.crear(motor, al_presentar))
		a.poner(col, func() -> Node: return PanelCargos.crear(motor, al_presentar))  # cargos de la semana del partido (§ER)
	if est.etapa == "oposicion":  # oposición activa (§CS): postura, comisiones, mesa con el gobierno, crítica y bancada
		a.poner(col, func() -> Node: return PanelOposicion.crear(motor, al_presentar))
	if est.etapa == "gobierno" and motor.catalogo_leyes.has("veto"):  # veto presidencial: proyecto del Congreso por firmar
		a.poner(col, func() -> Node: return SeccionVeto.crear(motor, al_presentar))
	a.poner(col, func() -> Node: return SeccionOposicion.crear(motor))  # la oposición que actúa cuando gobiernas (§C5-2): su fuerza, lo que tiene en marcha y lo que hizo
	if est.etapa == "gobierno":  # facultades presidenciales (balas de plata): el baúl junto a la fecha, también desde el Congreso
		a.poner(col, func() -> Node: return _boton_facultades(motor))
		if not motor.legal.sin_congreso():
			a.poner(col, func() -> Node: return SeccionTC.crear(motor, al_presentar))  # §R8: preparación ante el Tribunal Constitucional
	var decreto := motor.legal.sin_congreso()  # escenario sin Congreso (EscenarioCamaras): se gobierna por decreto
	if decreto:
		a.poner(col, func() -> Node: return _sin_congreso())
	else:
		a.poner(col, func() -> Node: return Tema.etiqueta("CONGRESO NACIONAL · BICAMERAL", 10, Tema.ORO, true))
		a.poner(col, func() -> Node: return SeccionMisLeyes.presidencias(motor))  # §FB #100: presidencias de cada cámara (nombres ficticios)
		a.poner(col, func() -> Node: return _resumen_semana(motor))  # §R9: arriba, lo que se puede hacer esta semana
		a.poner(col, func() -> Node:  # el botón (en el teléfono) y las cámaras van juntos: el botón las muestra
			var camaras := FilasUI.col(10)  # §R9: hemiciclos plegables (en el teléfono ocupaban media pantalla antes de lo accionable)
			camaras.name = "Camaras"
			camaras.visible = Disposicion.activa()
			if not Disposicion.activa():
				var ver := Tema.boton(Idioma.t("Ver las dos cámaras"), FilasUI.HONDO, Tema.TEXTO, 13, Tema.TACTIL)
				ver.name = "VerCamaras"
				ver.pressed.connect(func() -> void:
					camaras.visible = not camaras.visible
					ver.text = Idioma.t("Ocultar las cámaras") if camaras.visible else Idioma.t("Ver las dos cámaras"))
				col.add_child(ver)
			_camara_bloques(motor, true, Idioma.t(String(nombres["camara"])), camaras)
			_camara_bloques(motor, false, Idioma.t(String(nombres["senado"])), camaras)
			return camaras)
	if not decreto:  # §DR: resultado de la elección parlamentaria, regiones tocables
		a.poner(col, func() -> Node:
			var electo := PantallaCongresoElecto.vista(motor, true, a)
			return _tarjeta(electo) if electo != null else null)
	if al_presentar.is_valid() and not decreto:  # bancadas y negociación de votos (15-dic-2026)
		a.poner(col, func() -> Node: return SeccionBancadas.crear(motor, al_presentar, a))
	if est.etapa == "gobierno" and motor.mod.facc.activo() and not motor.mod.facc.estado().is_empty():  # r16: facciones de tu bancada
		a.poner(col, func() -> Node: return _boton_facciones(motor))
	if est.etapa == "gobierno" and motor.mod.tabla.activo():  # r17: tabla de la sala y comisiones
		a.poner(col, func() -> Node: return _boton_tabla(motor))
	a.poner(der, func() -> Node: return Tema.etiqueta("Proyectos en tramitación", 15, Tema.TEXTO, true))
	if est.proyectos_ley.is_empty():
		a.poner(der, func() -> Node: return Tema.etiqueta("Ninguno. Las cartas con ley entran por una cámara, pasan a la otra y se votan en ambas; luego puede intervenir el Tribunal Constitucional.", 12, Tema.TEXTO_SUAVE))
	for p in est.proyectos_ley:
		a.poner(der, func() -> Node: return _proyecto(motor, p, nombres, decreto))
	a.poner(der, func() -> Node: return SeccionMisLeyes.crear(motor))  # §FB #113 y #96: «Mis leyes» y los proyectos que cayeron, con su razón
	if est.etapa == "gobierno" and al_presentar.is_valid():  # agenda legislativa del gobierno (docs/DECISIONES.md §BM)
		a.poner(der, func() -> Node:
			var agenda := FilasUI.col(10)  # bajo las cámaras (fuera de la vista al abrir en el teléfono): se arma en el cuadro siguiente
			Diferido.luego(agenda, func(ag: Control) -> void:
				ag.add_child(PanelAgenda.tramite(motor, al_presentar))
				ag.add_child(PanelAgenda.presentar(motor, al_presentar, abierto)))
			return agenda)
	if al_presentar.is_valid():  # plebiscito con campaña y encuestas (15-dic-2026)
		a.poner(der, func() -> Node: return SeccionPlebiscito.crear(motor, al_presentar))
	a.poner(der, func() -> Node: return Tema.etiqueta("Obras en curso", 15, Tema.TEXTO, true))
	a.poner(der, func() -> Node: return ObrasLista.crear(motor, al_abrir_obra, false, a))  # ronda 12: barra, etapa, avance de la semana e inauguración estimada (antes, botones de texto)
	_legado(a, der, motor, al_promesa)
	if al_cartera.is_valid():
		a.poner(der, func() -> Node:
			var bc := Tema.boton("Cartera de proyectos reales", Tema.PANEL.lightened(0.1), Tema.TEXTO, 13, 48)
			bc.pressed.connect(al_cartera)
			return bc)
	if not motor.mod.instituciones.catalogo.is_empty() and Desbloqueos.visible(motor, "instituciones"):  # «Modo simple» la oculta (§EG); instituciones del Estado y sus reformas (docs/DECISIONES.md §CZ)
		PanelInstituciones.crear_en(a, der, motor, al_presentar)
	var sc := _scroll(raiz)
	a.seguir(sc)
	return sc


static func _proyecto(motor: MotorTurno, p: Dictionary, nombres: Dictionary, decreto: bool) -> Control:
	## Tarjeta de un proyecto en tramitación: título, tipo, cámaras, barra de avance y cuándo se vota.
	var est := motor.estado
	var c: Dictionary = motor._cartas_por_id[p["carta_id"]]
	var t := motor.legal.tipo(String(p["tipo_ley"]))
	var total := maxi(1, int(p["dia_votacion"]) - int(p["dia_ingreso"]))
	var frac := float(est.dia_actual - int(p["dia_ingreso"])) / float(total)
	var origen := String(p["origen"])
	var revisora := "senado" if origen == "camara" else "camara"
	var donde := Idioma.t(String(nombres[origen]) if frac < 0.5 else String(nombres[revisora]))
	var barra := ProgressBar.new()
	barra.show_percentage = false
	barra.custom_minimum_size = Vector2(0, 6)
	barra.value = clampf(frac, 0.0, 1.0) * 100.0
	barra.add_theme_stylebox_override("background", Tema.caja(Color("#274A66"), 3))
	barra.add_theme_stylebox_override("fill", Tema.caja(Tema.ORO, 3))
	var v := VBoxContainer.new()
	v.add_child(Tema.etiqueta("%s\n%s · %s → %s" % [Idioma.t(String(c["titulo"])), Idioma.t(String(t["nombre"])), Idioma.t(String(nombres[origen])), Idioma.t(String(nombres[revisora]))], 12, Tema.TEXTO))
	v.add_child(barra)
	v.add_child(Tema.etiqueta(Idioma.t("Decreto · se promulga el día %d") % int(p["dia_votacion"]) if decreto else Idioma.t("Hoy en la %s · votación %s · mínimo %d senadores y %d diputados") % [donde, _cuando_vota(motor, int(p["dia_votacion"])), int(t["votos_minimos"]), int(t.get("votos_minimos_camara", 0))], 11, Tema.TEXTO_SUAVE))
	return _tarjeta(v)


static func _legado(a: ArmadoPorPartes, der: VBoxContainer, motor: MotorTurno, al_promesa: Callable) -> void:
	## Metas de legado (promesas de campaña): cumplidas y pendientes; una pendiente se toca para ir a donde se cumple (§DF).
	var est := motor.estado
	if est.promesas_campana.is_empty():
		return
	a.poner(der, func() -> Node: return Tema.etiqueta("Metas de legado (promesas de campaña)", 15, Tema.TEXTO, true))
	a.poner(der, func() -> Node:
		var corte := Barras.legado(est, motor.catalogo_leyes["legado"])  # cuánto cuestan las pendientes en el próximo corte
		return null if corte.is_empty() else Tema.etiqueta(Idioma.t(String(corte["texto"])), 12, Tema.mal() if int(corte["faltan"]) <= 8 else Tema.TEXTO_SUAVE, false, 600))
	for pr in est.promesas_campana:
		a.poner(der, func() -> Node:
			if pr["cumplida"] or not al_promesa.is_valid():
				return Tema.etiqueta((Idioma.t("Cumplida · ") if pr["cumplida"] else Idioma.t("Pendiente · ")) + Idioma.t(String(pr["titulo"])), 12, Tema.bien() if pr["cumplida"] else Tema.TEXTO)
			var bp := Tema.boton(Idioma.t("Pendiente · %s  ›") % Idioma.t(String(pr["titulo"])), Tema.PANEL, Tema.TEXTO, 12, 44)  # tocarla lleva a donde se cumple (§DF)
			bp.alignment = HORIZONTAL_ALIGNMENT_LEFT
			bp.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART  # un título largo ensanchaba todo el panel del Congreso más allá de la pantalla
			bp.pressed.connect(al_promesa.bind(String(pr["carta_id"])))
			return bp)


static func pintar_region(_r: Dictionary, motor: MotorTurno, datos: Dictionary, _region: String) -> void:
	## Tarjeta de la región elegida (nombre, aprobación, obras en curso).
	var est := motor.estado
	if _region == "" or not est.aprobacion_regional.has(_region):
		_r["rg_nombre"].text = "Elige una región"
		_r["rg_valor"].text = ""
		_r["rg_sub"].text = Idioma.t("Toca el mapa para %s.") % (Idioma.t("dirigir tu promesa de campaña") if est.etapa == "campana" else Idioma.t("ver su aprobación"))
		_r["rg_barra"].value = 0
		return
	var nombre := _region
	for r in datos["regiones"]:
		if r["id"] == _region:
			nombre = NombreRegion.corto(String(r["nombre"]))  # cabe en la tarjeta estrecha sobre el mapa (#252: «RM»)
	var n_obras := 0
	for o in est.obras_en_curso:
		if o["region"] == _region:
			n_obras += 1
	var v := float(est.aprobacion_regional[_region])
	_r["rg_nombre"].text = nombre
	_r["rg_valor"].text = Tema.pct(v)
	_r["rg_valor"].add_theme_color_override("font_color", Tema.color_aprobacion(v + 12.0))
	_r["rg_sub"].text = Idioma.t("%d %s en curso%s") % [n_obras, Idioma.t("obra" if n_obras == 1 else "obras"), ObrasVista.texto_region(est, _region) + _propuestas_texto(motor, _region)]
	var alc := AlcaldiasTexto.linea(motor, _region)  # issue #111: alcaldías visibles en la ficha regional
	if alc != "":
		_r["rg_sub"].text += "\n" + alc
	Movimiento.barra(_r["rg_barra"], v)  # la barra se desliza hasta la aprobación de la región elegida
	_r["rg_barra"].add_theme_stylebox_override("fill", Tema.caja(Tema.color_aprobacion(v + 12.0), 4))


static func _propuestas_texto(motor: MotorTurno, region: String) -> String:
	## Ítem 271 (prueba 03-dic): cuenta las propuestas abiertas de la región elegida según su propia «region», no solo en la metropolitana.
	var n := 0
	for pid in motor.estado.propuestas_abiertas:
		if String(motor.catalogo_propuestas.get(pid, {}).get("region", "")) == region:
			n += 1
	if n == 0:
		return ""
	return " · %d %s" % [n, Idioma.t("propuesta nueva") if n == 1 else Idioma.t("propuestas nuevas")]


static func _boton_facultades(motor: MotorTurno) -> Control:
	var b := Tema.boton_secundario(Idioma.t("Facultades presidenciales (%d de %d)  ›") % [motor.balas.usos_restantes(), int(motor.balas.baul()["usos_habilitados"])], Tema.ORO, 44)
	b.name = "BotonFacultadesCongreso"
	b.pressed.connect(func() -> void:
		var p: Node = b
		while p != null and not (p is PantallaDia):
			p = p.get_parent()
		if p != null:
			(p as PantallaDia)._abrir_baul())
	return b


static func _boton_facciones(motor: MotorTurno) -> Control:
	## r16: acceso a las facciones de tu bancada, con cuántos díscolos hay hoy.
	var col := FilasUI.col(4)
	var b := Tema.boton_secundario(Idioma.t("Facciones de tu bancada  ›"), Tema.ORO, 44)
	b.name = "BotonFacciones"
	b.pressed.connect(func() -> void:
		var p: Node = b
		while p != null and not (p is PantallaDia):
			p = p.get_parent()
		if p != null:
			var d := p as PantallaDia
			d._capa.add_child(PanelFacciones.crear(motor, func(t: String) -> void: PanelGira.tras_gira(d, t))))
	col.add_child(b)
	col.add_child(Tema.etiqueta(PanelFacciones.estado_corto(motor), 11, Tema.TEXTO_SUAVE))
	return col


static func _boton_tabla(motor: MotorTurno) -> Control:
	## r17: acceso a la tabla de la sala y las comisiones, con lo que se vota esta semana y los congelados.
	var col := FilasUI.col(4)
	var b := Tema.boton_secundario(Idioma.t("Tabla y comisiones  ›"), Tema.ORO, 44)
	b.name = "BotonTabla"
	b.pressed.connect(func() -> void:
		var p: Node = b
		while p != null and not (p is PantallaDia):
			p = p.get_parent()
		if p != null:
			var d := p as PantallaDia
			d._capa.add_child(PanelTabla.crear(motor, func(t: String) -> void: PanelGira.tras_gira(d, t))))
	col.add_child(b)
	col.add_child(Tema.etiqueta(PanelTabla.estado_corto(motor), 11, Tema.TEXTO_SUAVE))
	return col


static func _cuando_vota(motor: MotorTurno, dia_votacion: int) -> String:
	## F11: «esta semana» o «en 3 semanas» en vez del número de día absoluto.
	var faltan := ceili(float(dia_votacion - motor.estado.dia_actual) / float(maxi(1, motor.estado.dias_por_turno)))
	return Idioma.t("esta semana") if faltan <= 0 else Idioma.t("en %s") % Tema.cuantos(faltan, "semana", "semanas")
