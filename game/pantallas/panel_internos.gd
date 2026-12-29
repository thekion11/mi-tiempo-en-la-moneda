class_name PanelInternos
extends RefCounted
## Movimientos internos (DISENO_V2 §6, solo gobierno): buscar metas, ajustar índices sectoriales, reducir errores
## de ejecución y acelerar obras. Presupuesto propio: `estado.internos_actual` (3 por turno).


static func _boton(texto: String, fondo: Color, accion: Callable, color: Color = Tema.TEXTO) -> Button:
	var b := Tema.boton(texto, fondo, color, 12, 44)
	b.pressed.connect(accion)
	return b


static func _trato(caja: Control, motor: MotorTurno, acciones: Array, cual: Variant = null) -> void:
	## Quién lo ejecuta y cómo queda contigo (n.º 39); nada si no hay nadie.
	var l := LineaTrato.crear(motor, acciones, cual) if motor.estado.etapa == "gobierno" else null
	if l != null:
		caja.add_child(l)


static func crear(motor: MotorTurno, avisar: Callable, cambio: Callable) -> Control:
	var est := motor.estado
	var cfg: Dictionary = motor.catalogo_leyes["movimientos_internos"]
	var col := FilasUI.col(8)
	var ejecutar := func(r: Dictionary, ok_txt: String) -> void:
		avisar.call(LineaTrato.aviso(motor, ok_txt, r) if bool(r["ok"]) else Razones.texto(r))
		cambio.call()
	col.add_child(Tema.etiqueta("MOVIMIENTOS INTERNOS · COALICIÓN", 10, Tema.ORO, true))
	col.add_child(Tema.etiqueta(Idioma.t("Movimientos internos: %d de %d esta semana") % [est.internos_actual, int(cfg["por_turno"]) + int(motor.mod.reglas.suma("internos_extra"))], 15, Tema.ORO, true))
	col.add_child(FilasUI.puntos(est.internos_actual, int(cfg["por_turno"]) + int(motor.mod.reglas.suma("internos_extra"))))
	if motor.movimientos.costo_capital() > 0.0:  # R1-equilibrio: los internos cuestan capital político
		col.add_child(Tema.etiqueta(Idioma.t("Cada uno cuesta además %s de capital político, el mismo que te da votos en el Congreso.") % Tema.dec(motor.movimientos.costo_capital()), 11, Tema.TEXTO_SUAVE))
	if est.etapa == "gobierno" and not TratoMinistros.cfg(motor, "meta").is_empty():
		col.add_child(Tema.etiqueta("Casi todos los movimientos los hace un ministro: lo que le das sube su lealtad y lo que le exiges la baja. Un ministro leal usa más presupuesto en tus prioridades y falla menos en tus encargos.", 11, Tema.TEXTO_SUAVE))
	if est.etapa != "gobierno":
		col.add_child(Tema.etiqueta("Solo se pueden usar en gobierno. En campaña los movimientos son los de tus cartas.", 12, Tema.TEXTO_SUAVE))
	if est.etapa == "gobierno":
		if motor.catalogo_leyes.has("asesores_aviso"):
			col.add_child(SeccionAvisos.crear(motor))  # P07-04
		if motor.catalogo_leyes.has("consultas_ministros"):
			col.add_child(SeccionConsulta.crear(motor, ejecutar))  # P07-05
		col.add_child(PanelCanjePromesa.crear(motor, ejecutar))  # P07-06: empujar una promesa
		col.add_child(FilasUI.titulo("Logros"))
		col.add_child(SeccionLogros.crear(motor))  # P07-02
	# Metas
	col.add_child(FilasUI.titulo("Buscar metas"))
	var disp := motor.movimientos.metas_disponibles()
	col.add_child(Tema.etiqueta(Idioma.t("%s · %s. Algunas desbloquean cartas: cada una dice cuántas.") % [Tema.cuantos(disp.size(), Idioma.t("meta disponible"), Idioma.t("metas disponibles")), Tema.cuantos(est.metas_cumplidas.size(), "cumplida", "cumplidas")], 11, Tema.TEXTO_SUAVE))
	if est.etapa == "gobierno":  # §R8: foco de gestión y metas que compiten
		var tope := motor.movimientos.tope_anual()
		col.add_child(Tema.etiqueta(Idioma.t("Este año cumpliste %d de %d metas posibles: elige en qué enfocar a tu equipo.") % [motor.movimientos.metas_este_anio(), tope], 11, Tema.ORO))
	for meta in disp:
		var v := FilasUI.col(4)
		v.add_child(Tema.etiqueta("%s · %s" % [Idioma.t(String(meta["nombre"])), Idioma.t(String(meta["sector_nombre"]))], 13, Tema.TEXTO, true))
		v.add_child(Tema.etiqueta(Idioma.t(String(meta["descripcion"])), 11, Tema.TEXTO_SUAVE))
		var rival := motor.movimientos.rival_de(String(meta["id"]))
		if not rival.is_empty():
			v.add_child(Tema.etiqueta(Idioma.t("Compite con «%s»: si cumples esta, la otra se cierra. %s") % [Idioma.t(String(motor.movimientos.metas[rival["meta"]]["nombre"])), Idioma.t(String(rival["texto"]))], 11, Tema.ROJO))
		v.add_child(Tema.etiqueta(Idioma.t("Al cumplirla: %s.") % PanelRedes.texto_efectos(meta["efectos"]), 11, Tema.TEXTO))
		var n_des := motor.movimientos.cartas_de_meta(String(meta["id"])).size()  # week item 19: the cards it really opens, not the empty «desbloquea» list
		var n_ya := motor.movimientos.cartas_de_meta_ya(String(meta["id"])).size()  # some open only in later years: say how many enter now
		var txt_des := Idioma.t(" · no desbloquea cartas")
		if n_des > 0:
			txt_des = Idioma.t(" · desbloquea %s") % Tema.cuantos(n_des, "carta", "cartas")
		if n_ya < n_des:
			txt_des += Idioma.t(" (%s; el resto, en años siguientes)") % Tema.cuantos(n_ya, "ya disponible", "ya disponibles")
		var costo := Tema.etiqueta(Idioma.t("Costo %d mov. interno%s%s") % [int(meta["costo_mov"]), "" if int(meta["costo_mov"]) == 1 else "s", txt_des], 11, Tema.ORO)
		costo.set_meta("cartas_meta", n_des)
		costo.set_meta("cartas_meta_ya", n_ya)
		v.add_child(costo)
		if motor.movimientos.costo_capital_meta() > 0.0:  # §R12
			v.add_child(Tema.etiqueta(Idioma.t("Además cuesta %s de capital político.") % Tema.dec(motor.movimientos.costo_capital_meta()), 11, Tema.ORO))
		var id := String(meta["id"])
		_trato(v, motor, ["meta"], id)
		v.add_child(_boton(Idioma.t("Buscar meta"), Tema.ROJO, func() -> void:
			var r := motor.buscar_meta(id)
			if bool(r.get("ok", false)) and col.is_inside_tree():  # mejora #48: chispas doradas al cumplir una meta (se apagan con «Reducir movimiento»)
				Particulas.lanzar(col.get_tree(), "metas", 28, 1.4)  # §DT-7: chispas, distinto de las serpentinas del legado
			ejecutar.call(r, Idioma.t("Meta cumplida: %s.") % meta["nombre"])))
		col.add_child(FilasUI.tarjeta(v))
	# Sectores
	col.add_child(FilasUI.titulo("Índices sectoriales"))
	col.add_child(Tema.etiqueta("Subir un índice da aprobación pero cuesta caja fiscal; bajarlo hace lo contrario. Solo sectores con ministro.", 11, Tema.TEXTO_SUAVE))
	var cats: Array = motor.gabinete.categorias_activas().keys()
	cats.sort()
	var cfg_s: Dictionary = cfg["ajustar_sector"]
	for cat in cats:
		var cs := String(cat)
		var idx := float(est.indices_sector.get(cs, cfg_s["inicial"]))
		var h := HBoxContainer.new()
		h.add_theme_constant_override("separation", 6)
		var etiq := Tema.etiqueta_corta("%s · %d" % [BloqueoCarta.nombre_cat(cs), roundi(idx)], 13, Tema.TEXTO, false, 600)
		etiq.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		etiq.custom_minimum_size = Vector2(0, 44)
		etiq.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		h.add_child(etiq)
		var bajar := _boton("−", Tema.PANEL.lightened(0.1), func() -> void: ejecutar.call(motor.ajustar_sector(cs, -1), Idioma.t("Índice de %s: bajó.") % BloqueoCarta.nombre_cat(cs)))
		var subir := _boton("+", Tema.PANEL.lightened(0.1), func() -> void: ejecutar.call(motor.ajustar_sector(cs, 1), Idioma.t("Índice de %s: subió.") % BloqueoCarta.nombre_cat(cs)))
		bajar.custom_minimum_size.y = 44
		Ajustes.fijar_ancho(bajar, 56.0)
		subir.custom_minimum_size.y = 44
		Ajustes.fijar_ancho(subir, 56.0)
		h.add_child(bajar)
		h.add_child(subir)
		var vs := FilasUI.col(4)
		vs.add_child(h)
		var bi := FilasUI.chip_barra(idx, Tema.color_aprobacion(idx))
		bi.custom_minimum_size.y = 4.0
		vs.add_child(bi)
		_trato(vs, motor, ["subir", "bajar"], cs)
		col.add_child(FilasUI.tarjeta(vs))
	# Errores
	col.add_child(FilasUI.titulo("Errores de ejecución"))
	var ver := FilasUI.col(4)
	var baja := absi(roundi(float(cfg["reducir_errores"]["delta_riesgo"])))
	var riesgo := Tema.etiqueta("", 12, Tema.TEXTO)  # el panel se rehace tras cada acción: la cifra cuenta desde la que se veía antes
	CifraViva.rehecha(riesgo, motor, "riesgo", est.ind("riesgo_ejecucion"), func(x: float) -> String: return Idioma.t("Riesgo de ejecución: %d. Cada movimiento lo baja %d puntos.") % [roundi(x), baja], "riesgo_ejecucion")
	ver.add_child(riesgo)
	ver.add_child(Tema.etiqueta("Se revisa la cartera que peor ejecuta, y a nadie le gusta que lo revisen.", 11, Tema.TEXTO_SUAVE))
	_trato(ver, motor, ["errores"])
	ver.add_child(_boton(Idioma.t("Reducir errores · %d mov.") % int(cfg["reducir_errores"]["costo"]), Tema.ROJO, func() -> void: ejecutar.call(motor.reducir_errores(), Idioma.t("Riesgo de ejecución reducido."))))
	col.add_child(FilasUI.tarjeta(ver))
	# Obras
	col.add_child(FilasUI.titulo("Acelerar proyectos"))
	if est.obras_en_curso.is_empty():
		col.add_child(FilasUI.vacio("No hay obras en curso.", "train"))
	for i in range(est.obras_en_curso.size()):
		var o: Dictionary = est.obras_en_curso[i]
		var vo := FilasUI.col(4)
		vo.add_child(Tema.etiqueta(Idioma.t("%s · fase %d de 5 · %d %%") % [NombreCompuesto.de_obra(o, motor.estado.lineas_jugador), MotorObras.fase_de(o), roundi(100.0 * float(o["dias_avanzados"]) / float(o["dias_totales"]))], 12, Tema.TEXTO))
		if int(o.get("pausa", 0)) > 0:
			vo.add_child(Tema.etiqueta(ObrasLista.detenida(motor, o) + ".", 12, Tema.ORO, false, 600))
			col.add_child(FilasUI.tarjeta(vo))
			continue
		_trato(vo, motor, ["acelerar"], i)
		vo.add_child(_boton(Idioma.t("Acelerar +%d días · %d mov.") % [int(cfg["acelerar_proyecto"]["dias"]), int(cfg["acelerar_proyecto"]["costo"])], Tema.ROJO, func() -> void: ejecutar.call(motor.acelerar_proyecto(i), Idioma.t("Obra acelerada."))))
		col.add_child(FilasUI.tarjeta(vo))
	return FilasUI.scroll(col)
