extends SceneTree
## §FB, mejoras de Hacienda y de la interfaz (docs/MEJORAS_PRUEBA_03DIC.md): #173 aviso con confirmación antes de un refuerzo que deja la caja
## cerca o bajo el umbral crítico; #166 y #167 presupuesto total en US$ «(ilustrativo)» y barras por partida; #169 regla de balance estructural;
## #80 y #256 glosario desde la pausa, Ajustes y Gestión › Partido, con fuentes; #203 volumen de música y efectos en Android; #243 aviso
## «Guardado» tras cerrar la semana; #244 «Restaurar respaldo» en el menú; #37 próximo hito del calendario.

var _fallos := 0


func _check(c: bool, msg: String) -> void:
	if not c:
		print("FALLO: ", msg)
		_fallos += 1


func _init() -> void:
	_correr.call_deferred()


func _cuadros(n: int) -> void:
	for i in range(n):
		await process_frame


func _textos(n: Node) -> String:
	var t: PackedStringArray = []
	for l in n.find_children("*", "Label", true, false):
		t.append((l as Label).text)
	for b in n.find_children("*", "Button", true, false):
		t.append((b as Button).text)
	return "\n".join(t)


func _boton(n: Node, contiene: String) -> Button:
	for b in n.find_children("*", "Button", true, false):
		if (b as Button).text.contains(contiene) and not b.is_queued_for_deletion():
			return b
	return null


func _escribir(ruta: String, texto: String) -> void:
	var f := FileAccess.open(ruta, FileAccess.WRITE)
	f.store_string(texto)
	f.close()


func _borrar(ruta: String) -> void:
	if FileAccess.file_exists(ruta):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(ruta))


func _correr() -> void:
	Movimiento.forzado = 0
	Tutorial.ruta = "user://preferencias_hacienda_fb.json"
	Tutorial.marcar_visto()
	Disposicion.escritorio = false
	var datos := Datos.cargar_todo()
	_datos_y_glosario(datos)
	await _hacienda(datos)
	_hitos(datos)
	await _ajustes()
	await _main_guardado_y_respaldo()
	_borrar("user://preferencias_hacienda_fb.json")
	print("test_hacienda_fb: ", "OK" if _fallos == 0 else "%d fallos" % _fallos)
	quit(1 if _fallos > 0 else 0)


func _datos_y_glosario(datos: Dictionary) -> void:
	var leyes: Dictionary = datos["leyes"]
	_check(float(leyes["presupuesto_ministerial"].get("margen_aviso_fiscal", -1.0)) > 0.0, "leyes.json › presupuesto_ministerial › margen_aviso_fiscal existe")
	_check(absf(ResumenPresupuesto.total_musd(leyes) - 82500.0) < 0.5, "25 %% del PIB con 1 punto = 0,1 %% = US$330 M da US$82.500 M (%s)" % ResumenPresupuesto.total_musd(leyes))
	_check(ResumenPresupuesto.musd(82500.0) == "US$82.500 M", "el monto se escribe con punto de miles")
	var ids := {}
	for f in datos["fuentes"]:
		ids[String(f["id"])] = true
	var nombres: Array = Glosario.TERMINOS.map(func(t: Array) -> String: return String(t[0]))
	for clave in ["PA", "Capital político", "Cohesión", "TC", "Quórum", "FEES", "SECTRA", "Ley de Presupuestos", "Veto", "Urgencia"]:
		_check(nombres.any(func(n: String) -> bool: return n.contains(clave)), "el glosario tiene «%s»" % clave)
	for t: Array in Glosario.TERMINOS:
		var txt := Glosario.texto(t, leyes)
		_check(not txt.contains("{") and txt.length() > 40, "la definición de «%s» está completa" % t[0])
		_check(String(t[2]) == "" or ids.has(String(t[2])), "la fuente de «%s» existe en fuentes.json" % t[0])
		for ch in txt:
			_check(ch.unicode_at(0) < 0x2190 or ch in ["−", "›"], "sin emojis ni símbolos raros en «%s» (%s)" % [t[0], ch])
	var quorum := Glosario.texto(Glosario.TERMINOS.filter(func(t: Array) -> bool: return String(t[0]) == "Quórum")[0], leyes)
	for parte in ["Simple", "Absoluto", "Calificado", "LOC", "4/7"]:
		_check(quorum.contains(parte), "el quórum explica «%s»" % parte)
	var urg := Glosario.texto(Glosario.TERMINOS.filter(func(t: Array) -> bool: return String(t[0]) == "Urgencia")[0], leyes)
	_check(urg.contains("30 días") and urg.contains("15 días") and urg.contains("6 días"), "las urgencias dan sus plazos reales")
	for f in ResumenPresupuesto.FUENTES_REGLA:
		_check(ids.has(f), "la fuente %s de la regla fiscal existe" % f)
	_check(ResumenPresupuesto.TEXTO_REGLA.contains("20.128") and ResumenPresupuesto.TEXTO_REGLA.contains("balance estructural"), "el texto educativo nombra la Ley 20.128 y el balance estructural")


func _hacienda(datos: Dictionary) -> void:
	var leyes: Dictionary = datos["leyes"]
	var m := AyudaV2.gobierno(datos, 31)
	var nada := func(_t: String) -> void: pass
	var hoja := HojasGestion.crear("hacienda", m, nada, func() -> void: pass)
	root.add_child(hoja)
	await _cuadros(3)
	var res := hoja.find_child("ResumenPresupuesto", true, false)
	_check(res != null, "la hoja Hacienda trae el resumen del presupuesto")
	var tot := hoja.find_child("TotalPresupuesto", true, false) as Label
	_check(tot != null and tot.text.contains("US$82.500 M"), "el total va en millones de dólares")
	var notas := res.find_children("*", "Label", true, false).filter(func(l: Label) -> bool: return l.has_meta("nota_legal") and l.text.contains("ilustrativos"))
	_check(not notas.is_empty(), "el rótulo de cifras ilustrativas va como nota al pie (avisos legales, 30-nov-2026)")
	var g := hoja.find_child("GraficoGasto", true, false)
	var orden: Array = leyes["ley_presupuestos"]["debate"]["orden"]
	_check(g != null and g.get_child_count() == orden.size(), "una barra por partida")
	var r := ResumenPresupuesto.reparto(m)
	var suma := 0
	for id in orden:
		suma += int(r["partidas"][id])
	_check(suma == 100 and String(r["origen"]).begins_with("Reparto base"), "sin ley propia el reparto es la base y suma 100 (%d)" % suma)
	var bregla := hoja.find_child("BotonReglaFiscal", true, false) as Button
	var tregla := hoja.find_child("TextoReglaFiscal", true, false) as Label
	_check(bregla != null and tregla != null and not tregla.visible, "la regla fiscal parte plegada")
	if bregla != null:
		bregla.pressed.emit()
		_check(tregla.visible, "al tocarla se despliega")
	_check(hoja.find_child("ProximoHito", true, false) != null, "la hoja Hacienda muestra el próximo hito (#37)")
	var minimo := 99
	for l in hoja.find_children("*", "Label", true, false):
		minimo = mini(minimo, (l as Label).get_theme_font_size("font_size"))
	_check(minimo >= 10, "ninguna letra bajo 10 en la hoja (%d)" % minimo)
	hoja.free()
	# #173: confirmación con el valor proyectado
	var critico := float(leyes["dinamica"]["fiscal_critico"])
	var umbral := ResumenPresupuesto.umbral_aviso(leyes)
	_check(ResumenPresupuesto.requiere_confirmar(leyes, umbral + 2.0, 3.0) and not ResumenPresupuesto.requiere_confirmar(leyes, umbral + 10.0, 3.0), "pide confirmar solo si queda bajo el umbral de aviso")
	var aviso := ResumenPresupuesto.texto_aviso(leyes, critico + 4.0, 6.0)
	_check(aviso.contains("quedaría en %d" % roundi(critico - 2.0)) and aviso.contains("bajo el umbral crítico"), "el aviso da el valor proyectado (%s)" % aviso)
	_con_proyecto(m)
	var p := m.presupuesto.panel()
	var slot := ""
	for f: Dictionary in p["ministerios"]:
		if bool(f["puede_asignar"]) and (f["niveles_posibles"] as Array).has("pequeno"):
			slot = String(f["slot"])
			break
	_check(slot != "", "hay un ministerio que puede recibir un refuerzo")
	var costo := float(leyes["presupuesto_ministerial"]["niveles"]["pequeno"]["fiscal"])
	m.estado.indicadores["fiscal"] = umbral + costo - 1.0  # proyectado: un punto bajo el umbral de aviso (y sobre el piso del motor)
	PanelPresupuesto._abierto = slot
	var panel := PanelPresupuesto.crear(m, nada, func() -> void: pass)
	root.add_child(panel)
	await _cuadros(2)
	var bp := _boton(panel, "fiscal −%s" % Tema.dec(costo, 0))
	_check(bp != null, "está el botón del refuerzo pequeño")
	if bp != null:
		bp.pressed.emit()
		await _cuadros(1)
		var conf := panel.find_child("ConfirmarFiscal", true, false)
		_check(conf != null and _textos(conf).contains("quedaría en %s" % Tema.dec(umbral - 1.0, 0)), "el refuerzo pide confirmar con el valor proyectado")
		_check(not bool(m.presupuesto.panel()["ministerios"].filter(func(f: Dictionary) -> bool: return String(f["slot"]) == slot)[0]["activo"]), "antes de confirmar no se asigna nada")
		var no := panel.find_child("CancelarAsignar", true, false) as Button
		no.pressed.emit()
		await _cuadros(1)
		_check(panel.find_child("ConfirmarFiscal", true, false) == null or panel.find_child("ConfirmarFiscal", true, false).is_queued_for_deletion(), "Cancelar quita la confirmación")
		bp.pressed.emit()
		await _cuadros(1)
		var si := panel.find_child("AsignarIgual", true, false) as Button
		si.pressed.emit()
		_check(bool(m.presupuesto.panel()["ministerios"].filter(func(f: Dictionary) -> bool: return String(f["slot"]) == slot)[0]["activo"]), "«Asignar igual» asigna el refuerzo")
	panel.free()
	# Con caja holgada no se pregunta
	var m2 := AyudaV2.gobierno(datos, 32)
	_con_proyecto(m2)
	m2.estado.indicadores["fiscal"] = 90.0
	PanelPresupuesto._abierto = slot
	var panel2 := PanelPresupuesto.crear(m2, nada, func() -> void: pass)
	root.add_child(panel2)
	await _cuadros(2)
	var bp2 := _boton(panel2, "fiscal −%s" % Tema.dec(costo, 0))
	if bp2 != null:
		bp2.pressed.emit()
		_check(panel2.find_child("ConfirmarFiscal", true, false) == null, "con la caja holgada el refuerzo se asigna sin preguntar")
	panel2.free()
	PanelPresupuesto._abierto = ""
	# El asistente nombra el próximo hito
	var lineas := AsistenteSemana.lineas(m)
	_check(lineas.any(func(l: Dictionary) -> bool: return String(l["texto"]).begins_with("Próximo hito")), "el asistente de la semana nombra el próximo hito")
	m.cerrar()
	m2.cerrar()


func _con_proyecto(m: MotorTurno) -> void:
	## Un proyecto de ley en trámite de un sector con ministro: ese ministerio ya puede recibir un refuerzo (como test_presupuesto_ministerial).
	for c in m.catalogo_cartas:
		if c["requisitos"]["ley"] != null and m.gabinete.titular(String(c["categoria"])) != "":
			m.estado.proyectos_ley.append({"carta_id": c["id"], "tipo_ley": c["requisitos"]["ley"], "escala": 1.0, "region": "", "origen": "camara",
					"dia_ingreso": m.estado.dia_actual, "dia_votacion": m.estado.dia_actual + 30})
			return


func _hitos(datos: Dictionary) -> void:
	var m := AyudaV2.gobierno(datos, 33)  # semana 1 de gobierno: 11-mar-2026
	var l := Hitos.lista(m)
	var por_id := {}
	for h in l:
		por_id[String(h["id"])] = h
	_check(por_id.has("cuenta_publica") and String(por_id["cuenta_publica"]["fecha_iso"]) == "2026-06-01" and int(por_id["cuenta_publica"]["semanas"]) == 11, "Cuenta Pública el 1-jun-2026, a 11 semanas (%s)" % [por_id.get("cuenta_publica")])
	_check(por_id.has("presupuestos") and String(por_id["presupuestos"]["fecha_iso"]) == "2026-09-30", "ingreso de la Ley de Presupuestos el 30-sep")
	_check(por_id.has("fiestas_patrias") and String(por_id["fiestas_patrias"]["fecha_iso"]) == "2026-09-18", "Fiestas Patrias el 18-sep")
	_check(por_id.has("intermedias") and String(por_id["intermedias"]["fecha_iso"]) == "2028-10-29", "elecciones regionales y municipales del 29-oct-2028")
	_check(por_id.has("fin_mandato") and int(por_id["fin_mandato"]["semanas"]) == m.turnos_mandato() - 1, "fin del mandato")
	var ord := true
	for i in range(1, l.size()):
		ord = ord and int(l[i - 1]["semanas"]) <= int(l[i]["semanas"])
	_check(ord, "los hitos van del más cercano al más lejano")
	_check(Hitos.texto(m) == "Faltan 11 semanas para la Cuenta Pública (1 jun 2026)", "texto del próximo hito (%s)" % Hitos.texto(m))
	for i in range(11):
		m.terminar_turno()
	_check(Hitos.texto(m).begins_with("Esta semana: la Cuenta Pública"), "en su semana dice «Esta semana» (%s)" % Hitos.texto(m))
	m.cerrar()
	var c := AyudaV2.gobierno(datos, 34)
	c.estado.etapa = "campana"
	c.estado.turno_actual = 3
	var h := Hitos.proximo(c)
	_check(String(h.get("id", "")) == "eleccion" and int(h["semanas"]) == 5 and String(h["fecha_iso"]) == "2025-11-16", "en la campaña el próximo hito es la elección del 16-nov-2025 (%s)" % [h])
	c.estado.etapa = "fin"
	_check(Hitos.texto(c) == "", "en un fin de periodo no hay hito")
	c.cerrar()


func _ajustes() -> void:
	var musica0 := AjustesEscritorio.musica
	var efectos0 := AjustesEscritorio.efectos
	AjustesEscritorio.asegurar_bus_efectos()
	Disposicion.escritorio = false
	var a := PantallaAjustes.new()
	root.add_child(a)
	await _cuadros(3)
	var sl: Array = a.find_children("*", "HSlider", true, false)
	_check(sl.size() == 3, "en Android Ajustes tiene tres deslizadores: música, efectos y voces (%d)" % sl.size())
	_check(a.find_children("*", "OptionButton", true, false).is_empty(), "en Android no aparecen el modo de ventana ni el tamaño de la interfaz")
	_check(_textos(a).contains("Volumen de la música") and _textos(a).contains("Volumen de los efectos"), "los rótulos de los volúmenes")
	if sl.size() == 2:
		_check(sl.all(func(s: HSlider) -> bool: return s.get_global_rect().size.y >= 44.0 and s.get_global_rect().size.x > 200.0), "los deslizadores son tocables (≥ 44 px) y anchos")
		_check(sl.all(func(s: HSlider) -> bool: return s.get_global_rect().end.x <= 390.5), "los deslizadores caben en 390 px")
		(sl[0] as HSlider).value = 0.5
		(sl[1] as HSlider).value = 0.25
		_check(absf(AjustesEscritorio.musica - 0.5) < 0.01 and absf(AjustesEscritorio.efectos - 0.25) < 0.01, "mover los deslizadores cambia los volúmenes")
		var ie := AudioServer.get_bus_index(AjustesEscritorio.BUS_EFECTOS)
		_check(ie >= 0 and absf(AudioServer.get_bus_volume_db(ie) + 12.04) < 0.1, "el volumen de efectos llega a su bus")
	var bg := a.find_child("AjustesGlosario", true, false) as Button
	_check(bg != null, "Ajustes ofrece el glosario")
	if bg != null:
		bg.pressed.emit()
		await _cuadros(2)
		var glo := a.find_child("Glosario", true, false)
		_check(glo != null and _textos(glo).contains("Tribunal Constitucional"), "el glosario se abre desde Ajustes")
		var volver := glo.find_child("BotonVolverGlosario", true, false) as Button if glo != null else null
		_check(volver != null and volver.get_global_rect().size.y >= 44.0, "el glosario tiene «Volver» tocable")
		if volver != null:
			volver.pressed.emit()
	a.queue_free()
	await _cuadros(2)
	AjustesEscritorio.musica = musica0
	AjustesEscritorio.efectos = efectos0
	AjustesEscritorio.aplicar_volumenes()
	_borrar(AjustesEscritorio.RUTA)
	# Pausa de escritorio: botón Glosario
	var pausa := PanelPausa.crear(func(_r: Control) -> void: pass, func(_r: Control) -> void: pass, func() -> void: pass, func() -> void: pass, null)
	root.add_child(pausa)
	await _cuadros(2)
	var bpg := pausa.find_child("PausaGlosario", true, false) as Button
	_check(bpg != null, "la pausa tiene «Glosario»")
	if bpg != null:
		bpg.pressed.emit()
		await _cuadros(1)
		_check(pausa.find_child("Glosario", true, false) != null, "el glosario se abre sobre la pausa")
	pausa.free()


func _main_guardado_y_respaldo() -> void:
	var main: Node = load("res://game/main.tscn").instantiate()
	root.add_child(main)
	await process_frame
	var resp: Array[Dictionary] = []
	for p in main.datos["ideologia"]["preguntas"]:
		resp.append(p["opciones"][1])
	main.motor = Partida.crear(main.datos, 41, GeneradorPartido.construir_partido("R", "R", "metropolitana", resp, main.datos["ideologia"]))
	main.mostrar_dia()
	await _cuadros(2)
	var G: String = main.RUTA_GUARDADO
	var B: String = main.RUTA_RESPALDO
	for r in [G, B, G + ".tmp", RespaldoGuardado.DESCARTADO]:
		_borrar(r)
	# #243: «Guardado» tras cerrar la semana
	main.guardar()
	_check(main.get_node_or_null(IndicadorGuardado.NOMBRE) == null, "una acción cualquiera no muestra el aviso «Guardado»")
	main.motor.terminar_turno()
	main.guardar()
	var ind := main.get_node_or_null(IndicadorGuardado.NOMBRE) as IndicadorGuardado
	_check(ind != null and ind.visible and _textos(ind).contains("Guardado"), "al cerrar la semana aparece el aviso «Guardado»")
	if ind != null:
		_check(ind.mouse_filter == Control.MOUSE_FILTER_IGNORE and ind.get_index() == main.get_child_count() - 1, "el aviso no recibe toques y queda encima")
		_check(ind.position.x >= 0.0 and ind.position.y + ind.size.y <= 845.0 and ind.position.y > 400.0, "el aviso queda abajo dentro de la pantalla (%s)" % ind.position)
		main.motor.terminar_turno()
		main.guardar()
		_check(main.find_children(IndicadorGuardado.NOMBRE + "*", "", false, false).size() == 1, "se reutiliza un solo aviso")
		await create_timer(IndicadorGuardado.VISIBLE_S + 0.3).timeout
		_check(not ind.visible, "el aviso se va solo")
	# #244: guardado sano: no se ofrece restaurar
	_check(FileAccess.file_exists(B), "hay respaldo tras dos guardados")
	_check(RespaldoGuardado.ofrecer(G, B, main._huella_datos).is_empty(), "con el guardado sano no se ofrece restaurar")
	main.mostrar_menu()
	await _cuadros(2)
	_check(main._pantalla.find_child("RestaurarRespaldo", true, false) == null and _boton(main._pantalla, "Continuar partida") != null, "con el guardado sano el menú ofrece «Continuar»")
	# Guardado dañado y respaldo sano: «Restaurar respaldo» en vez de «Continuar»
	_escribir(G, "{\"semilla\": 41, \"entradas\"")
	main.mostrar_menu()
	await _cuadros(2)
	var rr := main._pantalla.find_child("RestaurarRespaldo", true, false) as Button
	_check(rr != null and _boton(main._pantalla, "Continuar partida") == null, "con el guardado dañado el menú ofrece «Restaurar respaldo»")
	_check(rr == null or rr.get_global_rect().size.y >= 44.0, "el botón de restaurar es tocable")
	if rr != null:
		rr.pressed.emit()
		await _cuadros(2)
		_check(main._pantalla is PantallaDia and main.motor != null, "restaurar sigue la partida desde el respaldo")
		_check(ValidarGuardado.guardado_valido(Datos.leer_json(G)) and FileAccess.file_exists(RespaldoGuardado.DESCARTADO), "el guardado vuelve a ser válido y el dañado queda aparte")
	# Ambos dañados: no hay respaldo que ofrecer
	_escribir(G, "roto")
	_escribir(B, "{\"semilla\": 1, \"entradas\": \"roto\"}")
	_check(RespaldoGuardado.ofrecer(G, B, main._huella_datos).is_empty(), "un respaldo dañado no se ofrece")
	main.motor = null
	main.mostrar_menu()
	await _cuadros(2)
	_check(main._pantalla.find_child("RestaurarRespaldo", true, false) == null, "sin respaldo sano no aparece «Restaurar respaldo»")
	for r in [G, B, G + ".tmp", RespaldoGuardado.DESCARTADO, main.RUTA_CACHE]:
		_borrar(r)
	main.queue_free()
	await _cuadros(2)
