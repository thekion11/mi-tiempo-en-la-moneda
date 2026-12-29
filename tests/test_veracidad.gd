extends SceneTree
## Texto que miente (idea de «Búsqueda infinita de fallas»): lo que la pantalla dice coincide con el motor. Un bot juega
## la campaña y semanas de gobierno; después de cada semana la cabecera (semana, fecha, movimientos y chips), el botón
## principal, el contador del gabinete, el riesgo de delegar y el puntaje del fin deben decir lo mismo que `estado`.
## Además ninguna cifra visible usa punto decimal («57.4 %»): en Chile es coma, y el punto queda para los miles.

var _fallos := 0
var _vistas := 0  # comprobaciones hechas (que la prueba no pase en vacío)
var _motivos_vistos := 0
var _decimal := RegEx.create_from_string("\\d\\.\\d(?!\\d)|\\d\\.\\d\\d(?!\\d)")


func _check(c: bool, msg: String) -> void:
	_vistas += 1
	if not c:
		print("FALLO: ", msg)
		_fallos += 1


func _init() -> void:
	_correr.call_deferred()


func _cuadros(n: int) -> void:
	for i in range(n):
		await process_frame


func _sin_punto_decimal(raiz: Node, donde: String) -> void:
	for n in raiz.find_children("*", "Control", true, false):
		if (n is Label or n is Button) and (n as Control).is_visible_in_tree():
			var t := String(n.get("text"))
			_check(_decimal.search(t) == null, "%s: «%s» usa punto decimal" % [donde, t.left(60)])


func _abrir_hacienda(dia: PantallaDia) -> Control:
	## Gestión › «Hacienda» (antes la pestaña «Fondos»): toca el acceso de la fila de hojas y devuelve la hoja abierta.
	dia._abrir_panel("gabinete")
	await _cuadros(2)
	(_vig(dia).find_child("Hoja_hacienda", true, false) as Button).pressed.emit()
	await _cuadros(2)
	return dia._capa.find_child("HojaHacienda", false, false) as Control


func _armado(_dia: PantallaDia) -> void:
	## Congreso arma lo de abajo (la agenda, entre otras cosas) en los cuadros siguientes (ArmadoPorPartes, FPS 29-dic-2026).
	await _cuadros(2)
	for i in range(300):
		if not ArmadoPorPartes.ocupado():
			break
		await process_frame
	_check(not ArmadoPorPartes.ocupado(), "el armado por partes no terminó en 300 cuadros")
	await _cuadros(2)


func _vig(dia: PantallaDia) -> Node:
	## El panel a la vista: Congreso, Gabinete y Nación quedan guardados ocultos en la zona de paneles (CachePanel, FPS 29-dic-2026),
	## y buscar en toda la zona podría encontrar lo de un panel oculto.
	var v := CachePanel.vigente(dia)
	return v if v != null else dia._zona_panel


func _hay(raiz: Node, texto: String) -> bool:
	return raiz.find_children("*", "Label", true, false).any(func(l: Label) -> bool: return l.text.contains(texto) and not l.is_queued_for_deletion())


func _cabecera(dia: PantallaDia, donde: String) -> void:
	var est := dia.motor.estado
	var tit: Label = dia._r["dia"]  # el título del día entra entero (con baúl, rayo y luna de miel se cortaba en «Di»)
	_check(tit.get_theme_font("font").get_string_size(tit.text, HORIZONTAL_ALIGNMENT_LEFT, -1, tit.get_theme_font_size("font_size")).x <= tit.size.x + 1.0, "%s: el título «%s» se corta en la cabecera" % [donde, tit.text])
	var lv := LunaDeMiel.vista(est, dia.motor.catalogo_leyes)  # luna de miel y piso ideológico: lo que dice el motor
	var luna_on := bool(lv["activa"]) and est.etapa == "gobierno"
	_check(dia._r["luna"].visible == luna_on and (not luna_on or dia._r["luna"].text == "Luna de miel · %d sem" % int(lv["semanas_restantes"])), "%s: la píldora de la luna de miel (%s) coincide con el motor" % [donde, dia._r["luna"].text])
	var chip_ap: Control = dia._r["chips"]["aprobacion"].get_parent().get_parent()
	_check(is_equal_approx(float(chip_ap.get_meta("piso", -1.0)), float(dia.motor.piso.resumen()["nacional"]) / 100.0), "%s: la marca del piso en la barra de aprobación es la del motor" % donde)
	_check(dia._r["pa"].text == ManoUI.texto_pastilla(est, int(dia.motor.movimientos.ahorro_movimientos()["tope_efectivo"])) and dia._r["pa"].text.begins_with(str(est.pa_actual)), "%s: la pastilla dice «%s» y quedan %d movimientos" % [donde, dia._r["pa"].text, est.pa_actual])
	var b := String(dia._btn_jugar.text)
	_check(b == "Ir a las urnas" or (b == "Terminar semana" if est.pa_actual > 0 else b == "Siguiente semana"), "%s: el botón dice «%s» con %d movimientos" % [donde, b, est.pa_actual])
	var sem := int(dia.datos["leyes"]["hemiciclo"]["semanas_campana"])
	var esperado := ("Campaña · Sem. %d/%d" % [mini(est.turno_actual, sem), sem]) if est.etapa == "campana" else ("Semana %d" % est.turno_actual)
	_check(est.etapa == "oposicion" or dia._r["dia"].text == esperado, "%s: la cabecera dice «%s» y el motor está en «%s»" % [donde, dia._r["dia"].text, esperado])
	for k in dia._r["chips"].keys():
		var ind := "rival" if est.etapa == "oposicion" and k == "fiscal" else String(k)
		_check(dia._r["chips"][k].text == str(roundi(est.ind(ind))), "%s: el chip %s dice %s y el motor %s" % [donde, k, dia._r["chips"][k].text, Tema.dec(est.ind(ind))])
	_sin_punto_decimal(dia, donde)


func _correr() -> void:
	Movimiento.forzado = 0
	Tutorial.ruta = "user://preferencias_veracidad.json"
	Tutorial.marcar_visto()
	var main: Node = load("res://game/main.tscn").instantiate()
	root.add_child(main)
	await _cuadros(2)
	var d: Dictionary = main.datos
	var resp: Array[Dictionary] = []
	for p in d["ideologia"]["preguntas"]:
		resp.append(p["opciones"][1])
	var rng := RandomNumberGenerator.new()
	var motor: MotorTurno = null
	for semilla in [41, 43, 47, 53]:  # una partida que gane la elección, para ver también el gobierno
		rng.seed = semilla
		motor = Partida.crear(d, semilla, GeneradorPartido.construir_partido("Verdad", "VER", "metropolitana", resp, d["ideologia"]))
		main.motor = motor
		main.mostrar_dia()
		await _cuadros(2)
		for s in range(int(d["leyes"]["hemiciclo"]["semanas_campana"])):
			Bots.jugar_turno(motor, "experto", rng)
			main._pantalla._refrescar()
			await _cuadros(1)
			_cabecera(main._pantalla, "campaña sem. %d" % (s + 1))
			motor.terminar_turno()
		if Bots.elegir(motor, d, "experto", rng) and motor.estado.etapa == "gobierno":
			break
	_check(motor.estado.etapa == "gobierno", "algún bot llega al gobierno")
	main.mostrar_dia()
	await _cuadros(2)
	_check(main._pantalla is PantallaGabinete, "recién ganada la elección viene la transición del gabinete")
	motor.elegir_gabinete(motor.estado.gabinete.duplicate())  # confirmar el preseleccionado cierra la transición
	DirAccess.remove_absolute(ProjectSettings.globalize_path(Tutorial.ruta))
	Tutorial.marcar_visto("tutorial_visto")  # vio el tutorial de campaña, no la ayuda de gobierno
	main.mostrar_dia()
	await _cuadros(4)
	var ayudas: Array = main._pantalla._capa.get_children().filter(func(h: Node) -> bool: return h is Tutorial)
	_check(ayudas.size() == 1 and (ayudas[0] as Tutorial).clave == "ayuda_gobierno", "el primer día de gobierno aparece la ayuda breve (agenda y ahorro)")
	if ayudas.size() == 1:
		var tope := int(motor.catalogo_leyes["mano"]["tope_ahorro"])
		(ayudas[0] as Tutorial)._paso = Tutorial.PASOS_GOBIERNO.map(func(x: Array) -> String: return String(x[0])).find("Ahorro")  # §EP: el orden cambió
		(ayudas[0] as Tutorial)._mostrar()
		_check((ayudas[0] as Tutorial)._texto.text.contains("hasta %d" % tope), "la ayuda dice el tope de ahorro de leyes.json (%d)" % tope)
		(ayudas[0] as Tutorial)._cerrar()
	_check(not Tutorial.debe_mostrar("ayuda_gobierno"), "la ayuda de gobierno no se repite")
	main.mostrar_dia()
	await _cuadros(2)
	var dia: PantallaDia = main._pantalla
	for s in range(6):
		Bots.jugar_turno(motor, "experto", rng)
		dia._refrescar()
		await _cuadros(1)
		_cabecera(dia, "gobierno sem. %d" % (s + 1))
		motor.terminar_turno()
		var mv := motor.motivos_semana()  # el telón explica los cambios con estas filas
		var lineas := TelonSemana.lineas_motivos(mv)
		_check(lineas.size() == mv.size() and mv.size() <= 3, "el telón muestra una línea por motivo (%d de %d)" % [lineas.size(), mv.size()])
		for k in range(lineas.size()):
			_check(lineas[k].ends_with(": " + String(mv[k]["causa"])) and lineas[k].contains("−" if float(mv[k]["delta"]) < 0.0 else "+") and _decimal.search(lineas[k]) == null, "motivo bien escrito: «%s»" % lineas[k])
		_motivos_vistos += mv.size()
		dia._refrescar()
		await _cuadros(1)
		_cabecera(dia, "gobierno, inicio de la sem. %d" % (s + 2))
	# gabinete: el contador dice cuántos ministros hay de verdad
	dia._abrir_panel("gabinete")
	await _cuadros(2)
	var cont: Array = _vig(dia).find_children("*", "Label", true, false).filter(func(l: Label) -> bool: return l.text.begins_with("Gabinete: "))
	_check(not cont.is_empty() and cont[0].text == "Gabinete: %d de %d ministros" % [motor.estado.gabinete.size(), int(motor.catalogo_leyes["gabinete"]["tamano"])], "el contador del gabinete coincide (%s)" % (cont[0].text if not cont.is_empty() else "no está"))
	_sin_punto_decimal(dia, "panel gabinete")
	for panel in ["comite", "congreso", "nacion"]:
		dia._abrir_panel(panel)
		await _armado(dia)
		_sin_punto_decimal(dia, "panel " + panel)
	# baúl de balas de plata: el contador del ícono y la hoja dicen lo del motor; usar pide confirmar y gasta una
	dia._refrescar()
	_check(dia._r["baul"].visible and dia._r["baul_n"].text == str(motor.balas.usos_restantes()), "baúl: el ícono muestra las balas que quedan (%s)" % dia._r["baul_n"].text)
	dia._abrir_baul()
	await _cuadros(2)
	var hoja_b: Array = dia._capa.get_children().filter(func(h: Node) -> bool: return h.has_meta("atras") and not h.find_children("*", "Label", true, false).filter(func(l: Label) -> bool: return l.text.begins_with("FACULTADES PRESIDENCIALES")).is_empty())
	_check(hoja_b.size() == 1, "baúl: se abre la hoja de las balas")
	if hoja_b.size() == 1:
		var bb := motor.balas.baul()
		var titulos: Array = bb["items"].map(func(it: Dictionary) -> String: return String(it["titulo"]))
		_check(titulos.all(func(t: String) -> bool: return _hay(hoja_b[0], t)), "baúl: están las %d balas" % titulos.size())
		var ics: Array = hoja_b[0].find_children("*", "Icono", true, false).filter(func(i: Icono) -> bool: return i.tipo == "capital")
		_check(ics.size() == titulos.size(), "baúl: cada bala muestra su costo con el ícono del capital (%d de %d)" % [ics.size(), titulos.size()])
		_check(dia._r.has("ic_capital") and (dia._r["ic_capital"] as Icono).tipo == "capital" and (dia._r["ic_capital"] as Control).is_visible_in_tree(), "el chip de capital de la barra superior lleva el mismo ícono")
		var usar: Array = hoja_b[0].find_children("*", "Button", true, false).filter(func(b: Button) -> bool: return b.text == "Usar")
		var n_disp: int = bb["items"].filter(func(it: Dictionary) -> bool: return bool(it["disponible"])).size()
		_check(usar.size() == n_disp, "baúl: un botón «Usar» por bala disponible (%d de %d)" % [usar.size(), n_disp])
		if not usar.is_empty():
			var antes_b := motor.balas.usos_restantes()
			(usar[0] as Button).pressed.emit()
			_check(motor.balas.usos_restantes() == antes_b and (usar[0] as Button).text.contains("· Confirmar · riesgo") and (usar[0] as Button).icon != null, "baúl: el primer toque solo pide confirmar con costo y riesgo")
			(usar[0] as Button).pressed.emit()
			await _cuadros(2)
			_check(motor.balas.usos_restantes() == antes_b - 1 and dia._r["baul_n"].text == str(antes_b - 1), "baúl: confirmar gasta una bala y el contador baja")
		for h in dia._capa.get_children():  # se vuelve a abrir el baúl (usar una bala lo cierra)
			if h is Control and h != dia._toast:
				h.queue_free()
		dia._abrir_baul()
		await _cuadros(2)
		var hoja_c: Node = dia._capa.get_child(dia._capa.get_child_count() - 1)
		var n_ir: int = motor.balas.baul()["items"].filter(func(it: Dictionary) -> bool: return PanelBalas.falta_proyecto(motor, it)).size()
		var ir: Array = hoja_c.find_children("*", "Button", true, false).filter(func(b: Button) -> bool: return b.text == "Presentar un proyecto")
		_check(ir.size() == n_ir, "baúl: «Presentar un proyecto» solo en las balas bloqueadas por no tener proyecto en trámite (%d de %d)" % [ir.size(), n_ir])
		if not ir.is_empty() and is_instance_valid(ir[0]):
			(ir[0] as Button).pressed.emit()
			await _armado(dia)
			_check(dia._panel_actual == "congreso" and _hay(_vig(dia), "Agenda del gobierno"), "baúl: «Presentar un proyecto» cierra la hoja y abre la agenda del Congreso")
		_sin_punto_decimal(dia, "baúl")
		for h in dia._capa.get_children():
			if h is Control and h != dia._toast:
				h.queue_free()
		await _cuadros(1)
	# presupuesto extra a ministerios (Gestión › Hacienda): la cabecera dice lo del motor y asignar desde la pantalla lo activa
	var hoja := await _abrir_hacienda(dia)
	var pp := motor.presupuesto.panel()
	_check(_hay(hoja, "Este año: %s de %s de fiscal usados · %d de %d ministerios con extra" % [Tema.dec(float(pp["gastado_anio"]), 0), Tema.dec(float(pp["tope_anual"]), 0), int(pp["simultaneos"]), int(pp["max_simultaneos"])]), "fondos: la cabecera coincide con el motor")
	var libre: Array = (pp["ministerios"] as Array).filter(func(x: Dictionary) -> bool: return bool(x["puede_asignar"]) and (x["niveles_posibles"] as Array).has("pequeno"))
	if not libre.is_empty():
		PanelPresupuesto._abierto = String(libre[0]["slot"])
		hoja.queue_free()
		hoja = await _abrir_hacienda(dia)
		var nb: Array = hoja.find_children("*", "Button", true, false).filter(func(b: Button) -> bool: return b.text.begins_with(String(pp["niveles"]["pequeno"]["nombre"]).replace("Refuerzo ", "").capitalize()))
		_check(nb.size() == 1, "fondos: la fila desplegada ofrece el refuerzo pequeño")
		if nb.size() == 1:
			(nb[0] as Button).pressed.emit()
			await _cuadros(2)
			var igual := hoja.find_child("AsignarIgual", true, false) as Button  # con la caja cerca del umbral crítico pide confirmar (#173)
			if igual != null:
				igual.pressed.emit()
				await _cuadros(2)
			var tras: Array = (motor.presupuesto.panel()["ministerios"] as Array).filter(func(x: Dictionary) -> bool: return String(x["slot"]) == String(libre[0]["slot"]))
			_check(not tras.is_empty() and bool(tras[0]["activo"]) and String(tras[0]["nivel"]) == "pequeno", "fondos: asignar desde la pantalla deja el extra activo en el motor")
		_sin_punto_decimal(hoja, "fondos")
	hoja.queue_free()
	PanelPresupuesto._abierto = ""
	# agenda legislativa (pestaña Congreso): el contador y la lista dicen lo del motor, y presentar desde la pantalla la agrega
	dia._abrir_panel("congreso")
	await _armado(dia)
	var ea := motor.agenda.estado_agenda()
	var ids_cat := motor.agenda.agenda_catalogo().map(func(e: Dictionary) -> String: return String(e["carta_id"]))
	var ley_mano := motor.estado.mano.filter(func(c: Dictionary) -> bool: return ids_cat.has(String(c["id"])))
	var chip_mano: Array = _vig(dia).find_children("*", "Button", true, false).filter(func(b: Button) -> bool: return b.text == "En tu mano")
	_check(chip_mano.size() == (1 if bool(ea["puede_presentar"]) and not ley_mano.is_empty() else 0), "agenda: el chip «En tu mano» aparece solo si hay leyes presentables en la mano")
	_check(_hay(_vig(dia), PanelAgenda.texto_contador(ea)), "agenda: el contador coincide con el motor")
	var cat := motor.agenda.agenda_catalogo()
	if bool(ea["puede_presentar"]) and not cat.is_empty():
		var titulo := String(ley_mano[0]["titulo"]) if not ley_mano.is_empty() else String(cat[0]["titulo"])  # con leyes en la mano la lista abre filtrada en «Mano»: se ve primero lo que hay en ella
		var cabs: Array = _vig(dia).find_children("*", "Label", true, false).filter(func(l: Label) -> bool: return l.text == titulo)
		_check(not cabs.is_empty(), "agenda: el catálogo muestra «%s»" % titulo)
		if not cabs.is_empty():
			var cab: Node = cabs[0]
			while cab != null and not (cab is Button):
				cab = cab.get_parent()
			(cab as Button).pressed.emit()  # abre sus urgencias
			await _cuadros(2)
			var urg: Array = _vig(dia).find_children("*", "Button", true, false).filter(func(b: Button) -> bool: return b.text.begins_with(String(cat[0]["urgencias"][0]["nombre"]) + " · ") and not b.disabled)
			var antes := motor.agenda.en_tramite().size()
			if not urg.is_empty():
				(urg[0] as Button).pressed.emit()
				await _cuadros(3)
				var ahora := motor.agenda.en_tramite()
				_check(ahora.size() == antes + 1 or _hay(_vig(dia), "Elige la urgencia"), "agenda: presentar desde la pantalla lo deja en trámite (o el Corrector responde)")
				if ahora.size() == antes + 1:
					_check(_hay(_vig(dia), String(ahora.back()["etapa_nombre"])) and _hay(_vig(dia), "aprobación %d %%" % roundi(float(ahora.back()["prob_aprobacion"]) * 100.0)), "agenda: el proyecto en trámite muestra su etapa y su probabilidad del motor")
		_sin_punto_decimal(dia, "agenda legislativa")
	var guarda := int(motor.movimientos.ahorro_movimientos()["se_guardan"])
	var ind_previos: Dictionary = motor.estado.indicadores.duplicate()
	Movimiento.forzado = 1
	dia._terminar_turno()  # con Congreso abierto, la pestaña se rehace con la semana nueva (hallazgo del fuzz de fallas)
	await _cuadros(2)
	Movimiento.forzado = 0
	var previos: Array = dia._capa.find_children("*", "Label", true, false).filter(func(l: Label) -> bool: return l.has_meta("previo"))
	var esperados: Array = ["aprobacion", "capital", "cohesion", "fiscal"].map(func(k: String) -> int: return roundi(float(ind_previos.get(k, 0.0))))
	_check(previos.size() >= 4 and previos.slice(0, 4).map(func(l: Label) -> int: return int(l.get_meta("previo"))) == esperados and previos.all(func(l: Label) -> bool: return l.text == "%d →" % int(l.get_meta("previo"))), "telón: «100 → 99», cada indicador parte del valor que tenía al cerrar la semana (%s)" % str(esperados))
	var linea_ahorro: Array = dia._capa.find_children("*", "Label", true, false).filter(func(l: Label) -> bool: return l.text.begins_with("Guardaste"))
	if guarda > 0:
		_check(not linea_ahorro.is_empty() and linea_ahorro[0].text.begins_with("Guardaste %d " % guarda) and linea_ahorro[0].text.ends_with("tienes %d." % motor.estado.pa_actual), "telón: «Guardaste N … tienes M» dice lo del motor")
	else:
		_check(linea_ahorro.is_empty(), "telón: sin movimientos guardados no hay línea de ahorro")
	await _armado(dia)
	var ea2 := motor.agenda.estado_agenda()
	_check(dia._panel_actual == "congreso" and _hay(_vig(dia), PanelAgenda.texto_contador(ea2)), "agenda: tras terminar la semana el contador sigue igual al motor")
	for h in dia._capa.get_children():
		if h is Control and h != dia._toast:
			h.queue_free()
	dia._cola_eventos.clear()
	await _cuadros(1)
	dia._abrir_panel("mapa")
	await _cuadros(1)
	# delegar: cada fila dice la probabilidad real de fallo de ese ministro con la carta elegida
	var puede := motor.estado.delegadas_turno < int(motor.catalogo_leyes["delegacion"]["max_por_turno"]) and not motor.estado.mano.is_empty()
	_check(puede, "al empezar la semana se puede delegar (para revisar la hoja)")
	if puede:
		dia._delegar()
		await _cuadros(2)
		var filas: Array = dia._capa.find_children("*", "Label", true, false).filter(func(l: Label) -> bool: return l.text.begins_with("Probabilidad de fallo: "))
		_check(filas.size() == motor.estado.gabinete.size(), "la hoja de delegar lista a todo el gabinete (%d de %d)" % [filas.size(), motor.estado.gabinete.size()])
		var esperadas: Array = motor.estado.gabinete.map(func(id: String) -> String: return "Probabilidad de fallo: %d %%" % roundi(motor.prob_fallo_delegacion(dia._sel, id) * 100.0))
		_check(not filas.is_empty(), "la hoja de delegar muestra probabilidades")
		for l in filas:
			_check(esperadas.has(l.text), "delegar: «%s» no es la probabilidad de ningún ministro" % l.text)
		_sin_punto_decimal(dia, "hoja de delegar")
		for h in dia._capa.get_children():
			if h is Control and h != dia._toast:
				h.queue_free()
		await _cuadros(1)
	_check(_motivos_vistos > 0, "en 6 semanas de gobierno hubo algún cambio con causa para el telón")
	# telón con encuesta y 3 motivos en el teléfono bajo: todo en pantalla
	Movimiento.forzado = 1
	root.content_scale_size = Vector2i(390, 693)
	var capa := Control.new()
	capa.size = Vector2(390, 693)
	root.add_child(capa)
	var tres := [{"ind": "cohesion", "delta": -1.85, "causa": "desgaste del gobierno"}, {"ind": "riesgo_ejecucion", "delta": 2.0, "causa": "obras atrasadas en regiones"}, {"ind": "capital", "delta": -1.0, "causa": "rechazo del Congreso a tu proyecto de ley"}]
	TelonSemana.mostrar(capa, ["Semana 3", ""], ["Semana 4", "Dom 12 oct 2025"], {"aprobacion": 40.0, "capital": 50.0, "cohesion": 80.0, "fiscal": 50.0}, {"aprobacion": 41.0, "capital": 49.0, "cohesion": 78.15, "fiscal": 50.0}, false, func() -> void: pass,
		[{"intencion": 40.0, "margen": 3.0}, {"etapa": "campana", "turno": 4, "intencion": 41.5, "margen": 2.8, "umbral": 51.0, "rival": null, "regiones": [{"id": "aysen", "valor": 31.0}]}], d["regiones"], 8, tres)
	await create_timer(0.8).timeout
	var tl: Array = capa.find_children("*", "Label", true, false)
	_check(tl.any(func(l: Label) -> bool: return l.text == "Cohesión −1,9: desgaste del gobierno"), "el telón dice por qué bajó la cohesión")
	for l: Label in tl:
		_check(l.get_global_rect().end.y <= 693.5, "telón en 390×693: «%s» se sale por abajo (%s)" % [l.text.left(30), l.get_global_rect()])
	capa.queue_free()
	Movimiento.forzado = 0
	root.content_scale_size = Vector2i(390, 844)
	await _cuadros(1)
	# escenas de TV: la insignia EN VIVO / FRANJA ELECTORAL (y = 14 a 36 bajo la muesca) no tapa la cabecera del evento
	for evtv: Dictionary in [{"id": "evt_tv", "titulo": "Entrevista en televisión abierta", "hora": "21:00", "descripcion": "x", "efectos": [], "escena": {"nombre": "Entrevista en televisión abierta", "ronda": 1, "rondas": 2}, "opciones": [{"texto": "a"}]}, {"id": "evt_camp_franja1", "titulo": "Franja", "hora": "20:30", "descripcion": "x", "efectos": [], "opciones": [{"texto": "a"}]}]:
		var ovtv: Control = OverlaysDia.evento(evtv, func() -> void: pass, {}, 3, func(_i: int) -> void: pass)
		root.add_child(ovtv)
		await _cuadros(2)
		var cabs: Array = ovtv.find_children("*", "Label", true, false).filter(func(l: Label) -> bool: return l.text.begins_with("EVENTO ·") or l.text.contains("RONDA"))  # F11: la cabecera ya no muestra el día absoluto
		_check(not cabs.is_empty() and cabs[0].get_global_rect().position.y >= Tema.margen_superior() + 36.0, "TV «%s»: la cabecera queda bajo la insignia (%s)" % [String(evtv["id"]), cabs[0].get_global_rect() if not cabs.is_empty() else "sin cabecera"])
		ovtv.queue_free()
	# fin del mandato: el puntaje en pantalla es el del motor y los hitos no usan punto decimal
	for h in motor.mandato.hitos(1000):
		_check(_decimal.search(String(h["texto"])) == null, "hito con punto decimal: «%s»" % String(h["texto"]))
	motor.mandato.finalizar("fin_mandato")
	main.mostrar_fin()
	await _cuadros(3)
	var pts := str(int(motor.estado.resultado_final.get("puntaje", -1)))
	var hay: bool = main._pantalla.find_children("*", "Label", true, false).any(func(l: Label) -> bool: return l.text == pts)
	_check(hay, "la pantalla de fin muestra el puntaje del motor (%s)" % pts)
	_sin_punto_decimal(main._pantalla, "fin")
	var graf: Array = main._pantalla.find_children("*", "GraficoMandato", true, false)
	_check(graf.size() == 1, "fin: está el gráfico del mandato")
	if graf.size() == 1:
		var gp: Array = graf[0].puntos
		var anio_hoy := int(Barras.fecha_iso(motor.catalogo_leyes, "gobierno", motor.estado.turno_actual, motor.estado.dia_actual).left(4))
		_check(not gp.is_empty() and int(gp[0]["anio"]) == int(String(motor.catalogo_leyes["calendario"]["fecha_inicio_campana"]).left(4)) and int(gp.back()["anio"]) <= anio_hoy, "gráfico: los años van del inicio de la campaña a la fecha del motor")
		_check(graf[0].elecciones.size() == 1 and String(gp[int(graf[0].elecciones[0][0])]["etapa"]) == "campana", "gráfico: una marca de elección en la última semana de campaña")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(Tutorial.ruta))
	DirAccess.remove_absolute(ProjectSettings.globalize_path(main.RUTA_GUARDADO))
	_check(_vistas > 400, "la prueba hizo muchas comprobaciones (%d)" % _vistas)
	if _fallos == 0:
		print("VERACIDAD OK (%d comprobaciones)" % _vistas)
	quit(1 if _fallos > 0 else 0)
