class_name PanelGabinete
extends RefCounted
## Selector de gabinete (DISENO_V2 §1, Fase C): un candidato por ministerio (4 o más por cargo desde r7, cada uno con estilo, ejecución, riesgo,
## afinidad con tu partido, partido o independiente, y sus fortalezas y riesgos en palabras; con filtros y desplazamiento).
## Se usa en la etapa de configuración
## y, editable, en campaña y en la primera semana de gobierno.


static func puede_editar(motor: MotorTurno) -> bool:
	## Solo en la primera semana de gobierno: en campaña gobierna el equipo automático (el gabinete se elige tras ganar).
	var e := motor.estado
	return e.etapa == "gobierno" and e.turno_actual == 1


static func transicion_pendiente(motor: MotorTurno) -> bool:
	## Recién ganada la elección y sin gabinete nombrado desde la votación (docs/GABINETE_TRAS_ELECCION.md). Usa la salida
	## del núcleo si existe; si no, la misma regla sobre el historial de entradas.
	if motor.gabinete.has_method("pendiente_confirmar"):
		return bool(motor.gabinete.call("pendiente_confirmar"))
	var e := motor.estado
	if e.etapa != "gobierno" or e.turno_actual != 1:
		return false
	for i in range(e.entradas.size() - 1, -1, -1):
		var tipo := String(e.entradas[i]["tipo"])
		if tipo == "gabinete":
			return false
		if tipo == "eleccion":
			return true
	return false


static func _agregar_relleno(raiz: VBoxContainer, motor: MotorTurno, elegidos: Array, refrescar: Callable, auto: Dictionary = {}) -> void:
	## PR-05: «Rellenar» completa solo los vacíos (nunca pisa lo escogido), explica por qué y se puede deshacer.
	var previo: Array = []
	var pagado := [""]  # modo del último relleno con costo, para devolver su capital al deshacer
	var motivos := Tema.etiqueta("", 11, Tema.TEXTO_SUAVE)
	motivos.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	var fila := HBoxContainer.new()
	fila.add_theme_constant_override("separation", 8)
	var modos: Dictionary = motor.catalogo_leyes["gabinete"]["relleno"]["modos"]
	for modo in modos.keys():
		var costo := RellenoGabinete.costo(motor, String(modo))  # la «máxima eficacia» cuesta capital político (dueño, 7-dic-2026)
		var b := Tema.boton(Idioma.t(String(modos[modo]["nombre"])) + ("" if costo <= 0.0 else Idioma.t(" (−%d de capital)") % roundi(costo)), Tema.PANEL, Tema.TEXTO, 12, 44)
		b.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART  # en el panel del día es más angosto: dos líneas antes que cortar el texto
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.clip_text = true
		b.custom_minimum_size.x = 0.0
		b.pressed.connect(func() -> void:
			var cobro := RellenoGabinete.cobrar(motor, String(modo))
			if not bool(cobro["ok"]):
				motivos.text = Idioma.t("Te falta capital político: este relleno cuesta %d.") % roundi(float(cobro["costo"]))
				return
			previo.assign(elegidos)
			var nuevos := motor.gabinete.rellenar(elegidos, String(modo))
			motivos.text = "\n".join(nuevos.map(func(n: Dictionary) -> String: return String(n["motivo"])))
			pagado[0] = String(modo) if float(cobro["costo"]) > 0.0 else ""
			if not pagado[0].is_empty():  # dueño, 7-dic-2026: se devuelve, pero no de golpe
				motivos.text += Idioma.t("\nSi deshaces, el capital se devuelve en %d cuotas semanales.") % RellenoGabinete.semanas_reembolso(motor, pagado[0])
			for n in nuevos:
				elegidos.append(String(n["id"]))
				auto[String(n["id"])] = true  # en el tablero se ven punteados: los puso el relleno, no tú
			refrescar.call())
		fila.add_child(b)
	var deshacer := Tema.boton("Deshacer", Tema.OCEANO.lightened(0.14), Tema.TEXTO, 12, 44)
	deshacer.clip_text = true
	Ajustes.fijar_ancho(deshacer, 84.0)
	deshacer.pressed.connect(func() -> void:
		if not previo.is_empty() or not motivos.text.is_empty():
			elegidos.assign(previo)
			previo.clear()
			motivos.text = ""
			if not String(pagado[0]).is_empty():
				var dev := RellenoGabinete.devolver(motor, String(pagado[0]))
				pagado[0] = ""
				motivos.text = Idioma.t("Se devolverán %d de capital en %d cuotas semanales.") % [roundi(float(dev["costo"])), int(dev["semanas"])]
			refrescar.call())
	fila.add_child(deshacer)
	raiz.add_child(Tema.etiqueta("Rellenar los cargos vacíos (no cambia lo que elegiste):", 11, Tema.TEXTO_SUAVE))
	raiz.add_child(fila)
	raiz.add_child(motivos)


static func crear(motor: MotorTurno, texto_boton: String, al_confirmar: Callable, al_error: Callable = Callable(), con_bloqueadas: bool = false, por_partes: bool = false) -> Control:
	## Tablero de los 25 ministerios y baraja de candidatos (opción A elegida por el usuario el 27-nov-2026). Tocar un
	## puesto muestra sus candidatos (filtrables); tocar una carta anticipa su efecto y tocarla otra vez (o arrastrarla
	## al puesto) la nombra. El relleno automático completa los vacíos sin pisar lo elegido y se ve punteado.
	var tam := int(motor.catalogo_leyes["gabinete"]["tamano"])
	var editable := puede_editar(motor)
	var elegidos: Array = motor.estado.gabinete.duplicate()
	var auto := {}  # candidatos puestos por el relleno automático (el gabinete inicial lo arma el relleno)
	if editable:
		for id in elegidos:
			auto[String(id)] = true
	var estado := {"slot": "", "previsto": "", "filtro": "todos"}
	var vit_cfg: Dictionary = motor.catalogo_leyes["gabinete"].get("vitrina", {})
	var siglas := {}  # partido de la coalición -> sigla, para la carta del candidato
	for pid in motor.coalicion.partidos.keys():
		siglas[pid] = String(motor.coalicion.partidos[pid].get("sigla", pid))
	var raiz := VBoxContainer.new()
	raiz.add_theme_constant_override("separation", 8)
	var contador := Tema.etiqueta("", 15, Tema.ORO, true)
	var barra := FilasUI.chip_barra(0.0, Tema.ORO)
	var resumen := Tema.etiqueta("", 11, Tema.TEXTO_SUAVE)
	var reaccion := Tema.etiqueta("", 12, Tema.TEXTO, false, 600)  # lo que pasó al nombrar (queda a la vista bajo el resumen)
	var previa := Tema.etiqueta("", 11, Tema.TEXTO_SUAVE)  # pie de la ficha: rasgo y efecto si lo nombras
	var boton := Tema.boton(texto_boton, Tema.ROJO, Tema.TEXTO, 15, 52)
	var por_cargo := {}  # ministerio -> candidatos (en el orden del catálogo)
	for id in motor.catalogo_ministros.keys():
		var slot := motor.gabinete.slot_de(String(id))
		if not por_cargo.has(slot):
			por_cargo[slot] = []
		por_cargo[slot].append(String(id))
	var del_cargo := func(slot: String) -> String:
		for id in elegidos:
			if motor.gabinete.slot_de(String(id)) == slot:
				return String(id)
		return ""
	var grilla := GridContainer.new()
	grilla.columns = 5
	grilla.add_theme_constant_override("h_separation", 6)
	grilla.add_theme_constant_override("v_separation", 6)
	var titulo_baraja := Tema.etiqueta("", 11, Tema.ORO, false, 600)
	var baraja := VBoxContainer.new()  # filas de candidatos, como una ficha de contratación (ejemplo del usuario, 27-nov-2026)
	baraja.add_theme_constant_override("separation", 5)
	var filtros := HFlowContainer.new()  # r7: con 4 o más candidatos por cargo, filtros y desplazamiento
	filtros.name = "FiltrosGabinete"
	filtros.add_theme_constant_override("h_separation", 4)
	filtros.add_theme_constant_override("v_separation", 4)
	var sc_baraja := FilasUI.scroll(baraja)
	sc_baraja.name = "BarajaGabinete"
	var puestos := {}
	var acciones := {}  # el diccionario se captura por referencia: las lambdas se llaman entre sí a través de él
	acciones["nombrar"] = func(id: String) -> void:
		if not editable:
			return
		var slot := motor.gabinete.slot_de(id)
		var origen := Rect2()  # la ficha del candidato, para que vuele a su puesto
		for c in baraja.get_children():
			if c is TableroGabinete.Candidato and (c as TableroGabinete.Candidato).id == id and (c as Control).is_visible_in_tree():
				origen = (c as Control).get_global_rect()
		var antes := motor.gabinete.efecto_semanal_de(elegidos)
		var actual: String = del_cargo.call(slot)
		if actual != "":
			elegidos.erase(actual)
		elegidos.append(id)
		auto.erase(id)
		var despues := motor.gabinete.efecto_semanal_de(elegidos)
		var dif := {}
		for k in despues.keys() + antes.keys():
			dif[k] = float(despues.get(k, 0.0)) - float(antes.get(k, 0.0))
		var ef := TableroGabinete.texto_efecto(dif)
		reaccion.text = Idioma.t("Nombraste a %s. %s") % [motor.catalogo_ministros[id]["alias"], ef if ef != "" else Idioma.t("El efecto semanal no cambia.")]
		estado["previsto"] = ""
		Feedback.sonar("decision")
		acciones["refrescar"].call()
		if acciones.has("cerrar_ficha"):
			acciones["cerrar_ficha"].call()  # nombrado: la ficha se cierra y se ve el tablero
		if Movimiento.activo() and puestos.has(slot):
			TableroGabinete.volar(raiz, origen, puestos[slot], String(motor.catalogo_ministros[id]["alias"]))  # la ficha vuela al puesto y este late
	acciones["refrescar"] = func() -> void:
		contador.text = Idioma.t("Gabinete: %d de %d ministros") % [elegidos.size(), tam]
		barra.value = 100.0 * float(elegidos.size()) / float(tam)
		reaccion.visible = reaccion.text != ""
		previa.visible = previa.text != ""
		var ef := TableroGabinete.texto_efecto(motor.gabinete.efecto_semanal_de(elegidos))
		resumen.text = Idioma.t("Efecto semanal del equipo: %s") % (ef if ef != "" else "neutro")
		boton.disabled = elegidos.size() != tam
		boton.visible = editable
		for slot in puestos.keys():
			var actual: String = del_cargo.call(slot)
			(puestos[slot] as TableroGabinete.Puesto).pintar("vacio" if actual == "" else ("auto" if auto.has(actual) else "elegido"), slot == estado["slot"], actual,
					String(motor.catalogo_ministros.get(actual, {}).get("alias", "")))
		acciones["baraja"].call()
	acciones["baraja"] = func() -> void:  # la ficha del puesto elegido: sus candidatos y los filtros (dentro de la ficha oculta)
		for h in baraja.get_children():
			h.queue_free()
		var s_slot := String(estado["slot"])
		titulo_baraja.text = String(motor.catalogo_ministros[por_cargo[s_slot][0]]["cartera"]).replace("Ministerio de ", "").replace("Ministerio del ", "") if por_cargo.has(s_slot) else ""
		var n_vistos := 0
		for id in por_cargo.get(s_slot, []):
			var fi := motor.gabinete.ficha_candidato(id)
			if not TableroGabinete.pasa_filtro(String(estado["filtro"]), fi, vit_cfg) and not elegidos.has(id) and estado["previsto"] != id:
				continue  # el que ocupa el cargo y el que estás mirando siempre se ven
			n_vistos += 1
			var c := TableroGabinete.Candidato.new(fi, elegidos.has(id), estado["previsto"] == id, motor.catalogo_ministros[id].get("retrato", {}), TableroGabinete.vitrina(fi, vit_cfg, siglas))
			c.pressed.connect(func() -> void:
				if not editable:
					return
				if estado["previsto"] == id:
					acciones["nombrar"].call(id)  # segundo toque: nombra
					return
				estado["previsto"] = id
				var prueba: Array = elegidos.filter(func(x: String) -> bool: return motor.gabinete.slot_de(x) != s_slot)
				prueba.append(id)
				var a0 := motor.gabinete.efecto_semanal_de(elegidos)
				var a1 := motor.gabinete.efecto_semanal_de(prueba)
				var dif := {}
				for k in a1.keys() + a0.keys():
					dif[k] = float(a1.get(k, 0.0)) - float(a0.get(k, 0.0))
				var ef2 := TableroGabinete.texto_efecto(dif)
				previa.text = TableroGabinete.texto_previa(motor.catalogo_ministros[id], ef2)
				acciones["refrescar"].call())
			baraja.add_child(c)
		if por_cargo.has(s_slot):
			titulo_baraja.text += Idioma.t(" · %d de %d candidatos") % [n_vistos, (por_cargo[s_slot] as Array).size()]
		for b in filtros.get_children():
			var activo := String(b.get_meta("filtro", "")) == String(estado["filtro"])
			Tema.colorear(b as Button, Tema.ORO if activo else Color("#123552"), Tema.TINTA if activo else Tema.TEXTO, 14, Tema.ORO if activo else Color("#2A6290"), 1)
	for f in TableroGabinete.FILTROS:
		var bf := Tema.boton(String(f[1]), Color("#123552"), Tema.TEXTO, 11, Tema.TACTIL)
		bf.name = "Filtro_" + String(f[0])
		bf.set_meta("filtro", String(f[0]))
		bf.custom_minimum_size = Vector2(0, Tema.TACTIL)
		bf.pressed.connect(func() -> void:
			estado["filtro"] = String(f[0])
			acciones["refrescar"].call())
		filtros.add_child(bf)
	for slot in por_cargo.keys():
		var p := TableroGabinete.Puesto.new(String(slot), TableroGabinete.corto(String(slot), String(motor.catalogo_ministros[por_cargo[slot][0]]["cartera"]), String(motor.catalogo_ministros[por_cargo[slot][0]].get("corto", ""))))
		p.al_soltar = acciones["nombrar"]
		p.pressed.connect(func() -> void:
			estado["slot"] = String(slot)
			estado["previsto"] = ""
			previa.text = ""
			acciones["refrescar"].call()
			if acciones.has("abrir_ficha"):
				acciones["abrir_ficha"].call())
		grilla.add_child(p)
		puestos[slot] = p
	for slot in por_cargo.keys():  # abre en el primer puesto vacío (o el primero)
		if del_cargo.call(slot) == "":
			estado["slot"] = String(slot)
			break
	if estado["slot"] == "" and not por_cargo.is_empty():
		estado["slot"] = String(por_cargo.keys()[0])
	boton.pressed.connect(func() -> void:
		var r := motor.elegir_gabinete(elegidos)
		if bool(r["ok"]):
			al_confirmar.call()
		elif al_error.is_valid():
			al_error.call(Razones.texto(r)))
	raiz.add_child(contador)
	raiz.add_child(barra)
	raiz.add_child(resumen)
	reaccion.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	raiz.add_child(reaccion)
	var marco := FilasUI.col(6)  # ficha de contratación (ejemplo del usuario): título y cartera, 3 candidatos y el efecto al pie
	var cab := HBoxContainer.new()
	var sub := FilasUI.col(0)
	sub.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sub.add_child(Tema.etiqueta_corta("Elige a tu ministro", 14, Tema.TEXTO, true))
	sub.add_child(titulo_baraja)  # la cartera bajo el título
	cab.add_child(sub)
	var cerrar := Tema.boton("×", Color(0, 0, 0, 0), Tema.TEXTO, 22, Tema.TACTIL)
	cerrar.custom_minimum_size = Vector2(Tema.TACTIL, Tema.TACTIL)
	cab.add_child(cerrar)
	marco.add_child(cab)
	marco.add_child(filtros)
	marco.add_child(sc_baraja)
	previa.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	marco.add_child(previa)
	var ficha := FilasUI.tarjeta(marco, Color("#0F2D46"), Tema.ORO)
	var velo := Control.new()  # la ficha se despliega encima del tablero al tocar un puesto (pedido del usuario del 27-nov-2026)
	velo.top_level = true
	velo.visible = false
	velo.z_index = 5
	var sombra := ColorRect.new()
	sombra.color = Color(0, 0, 0, 0.62)
	sombra.set_anchors_preset(Control.PRESET_FULL_RECT)
	velo.add_child(sombra)
	var centro := CenterContainer.new()
	centro.set_anchors_preset(Control.PRESET_FULL_RECT)
	centro.mouse_filter = Control.MOUSE_FILTER_IGNORE
	centro.add_child(ficha)
	velo.add_child(centro)
	acciones["cerrar_ficha"] = func() -> void:
		velo.visible = false
		estado["previsto"] = ""
		previa.text = ""
	acciones["abrir_ficha"] = func() -> void:
		var vp := raiz.get_viewport_rect().size
		velo.position = Vector2.ZERO
		velo.size = vp
		ficha.custom_minimum_size.x = minf(vp.x - 24.0, 380.0 if vp.x < 700.0 else 460.0)
		sc_baraja.custom_minimum_size.y = clampf(vp.y - 330.0, 200.0, 4.0 * 121.0)  # caben unas 4 cartas; el resto se desplaza
		velo.visible = true
		if Movimiento.activo():
			Movimiento.aparecer(ficha)
	velo.set_meta("atras", acciones["cerrar_ficha"])  # botón Atrás de Android: cierra la ficha del puesto (issue #106); Main.atras solo la ve si está visible
	cerrar.pressed.connect(acciones["cerrar_ficha"])
	sombra.gui_input.connect(func(ev: InputEvent) -> void:
		if ev is InputEventMouseButton and not ev.pressed and ev.button_index == MOUSE_BUTTON_LEFT:
			acciones["cerrar_ficha"].call())  # tocar fuera de la ficha la cierra
	var contenido := FilasUI.col(8)
	contenido.add_child(grilla)
	contenido.add_child(Tema.etiqueta(Idioma.t("Dorado: lo elegiste tú · azul: relleno automático. Toca un puesto para abrir su ficha con sus candidatos."), 11, Tema.TEXTO_SUAVE))
	if editable:
		_agregar_relleno(contenido, motor, elegidos, acciones["refrescar"], auto)
	else:
		contenido.add_child(Tema.etiqueta(Idioma.t("En campaña trabaja el equipo automático. Eliges tu gabinete al ganar la elección y puedes cambiarlo en tu primera semana de gobierno.") if motor.estado.etapa == "campana" else Idioma.t("El gabinete quedó cerrado: solo se cambia en la primera semana de gobierno."), 11, Tema.ORO))
	if con_bloqueadas:  # bajo el tablero (fuera de la vista al abrir): se arma en los cuadros siguientes (Diferido)
		contenido.add_child(Tema.etiqueta("Cartas bloqueadas con tu gabinete actual", 14, Tema.TEXTO, true))
		Diferido.por_partes(contenido, func() -> Array: return BloqueoCarta.bloqueadas(motor, 30), func(e: Dictionary) -> Control:  # solo se muestran 30: no hace falta redactar las ~1.500 restantes
			var v := FilasUI.col(0)
			v.add_child(Tema.etiqueta(Idioma.t(String(e["carta"]["titulo"])), 12, Tema.TEXTO, false, 600))
			v.add_child(Tema.etiqueta(Idioma.t("Bloqueada: ") + String(e["motivo"]), 11, FilasUI.ROJO_TEXTO))
			return FilasUI.tarjeta(v, Tema.OCEANO.lightened(0.06)))
	var sc := FilasUI.scroll(contenido)
	raiz.add_child(sc)
	raiz.add_child(boton)
	if por_partes and not ArmadoPorPartes.de_una:  # la ficha está oculta hasta tocar un puesto: sus candidatos y ella entran en el cuadro siguiente al de la apertura (FPS 29-dic-2026)
		var baraja_ahora: Callable = acciones["baraja"]
		acciones["baraja"] = func() -> void: pass
		acciones["refrescar"].call()
		acciones["baraja"] = baraja_ahora
		Diferido.luego(raiz, func(r: Control) -> void:
			if acciones.has("baraja"):
				acciones["baraja"].call()
			r.add_child(velo))  # al final: encima de todo, también del botón principal
		raiz.tree_exited.connect(func() -> void:
			if is_instance_valid(velo) and velo.get_parent() == null:
				velo.queue_free())  # cerrado antes de que entrara: no queda suelta
	else:
		raiz.add_child(velo)  # al final: encima de todo, también del botón principal
		acciones["refrescar"].call()
	raiz.tree_exited.connect(func() -> void: acciones.clear())  # las lambdas se llaman entre sí por `acciones` (ciclo de referencias): al cerrar el panel se rompe
	return raiz
