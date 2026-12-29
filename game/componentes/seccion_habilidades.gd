class_name SeccionHabilidades
extends RefCounted
## Árbol de habilidades (sistemas v3, C; V3-22 de docs/PENDIENTES_USUARIO.md; docs/DISENO_SISTEMAS_V3.md §C). Con `editable` (pantalla_fin,
## entre gobiernos) cada nodo es un botón para comprarlo y hay un botón para «olvidar» (devuelve los puntos). Sin `editable` (pausa) es
## una vista de solo lectura. Solo lee y llama a motor.mod.habilidad; las razones de rechazo salen de Razones.
## §R14: cada nodo muestra su nivel, qué le falta («Requiere») y qué abre («Abre»); arriba, cuánto falta para el personaje maximizado; la
## habilidad oculta se ve como «???» con cuántas señales cumple; en gobierno, los poderes de los nodos de maestría se usan desde aquí.
## §R15 (dueño, 23-dic-2026: «el arbol de habilidades debe tener una estetica mejor»): cabecera con los puntos en grande y la barra del
## personaje maximizado; cada rama es una tarjeta con su color (de la paleta congelada), su avance y una escalera de nodos (MarcaHabilidad)
## que se colorea a medida que compras; en horizontal las ramas van en columnas (2 o 3 según el ancho). Entrada escalonada (Movimiento).

const RAMAS := {"negociacion": "Negociación", "comunicacion": "Comunicación", "gestion": "Gestión", "hacienda": "Hacienda", "sinergia": "Sinergias", "personaje": "Personaje"}
const ANCHO_COLUMNA := 380.0  # ancho mínimo de una rama en la grilla horizontal


static func color_rama(rama: String) -> Color:
	## Color de cada rama, solo de la paleta (Tema): verde, celeste, oro, naranja, coral y crema.
	match rama:
		"negociacion":
			return Tema.SUBE
		"comunicacion":
			return Tema.CELESTE
		"gestion":
			return Tema.ORO
		"hacienda":
			return Tema.ESCALA_APROBACION[1]
		"sinergia":
			return Tema.BAJA_TEXTO
	return Tema.CREMA


static func crear(motor: MotorTurno, editable: bool, animar: bool = true) -> Control:
	var caja := FilasUI.col(12)
	caja.set_meta("habilidades", true)
	caja.set_meta("animar", animar)
	_llenar(caja, motor, editable)
	return caja


static func _llenar(caja: VBoxContainer, motor: MotorTurno, editable: bool) -> void:
	for h in caja.get_children():
		h.queue_free()
	var hab := motor.mod.habilidad
	caja.add_child(_cabecera(motor))
	var aviso := Tema.etiqueta("", 11, FilasUI.ROJO_TEXTO)
	aviso.visible = false
	caja.add_child(aviso)
	if motor.estado.etapa == "gobierno":
		_poderes(caja, motor, editable, aviso)
	var arbol := hab.arbol()
	var grilla := GridContainer.new()
	grilla.add_theme_constant_override("h_separation", 12)
	grilla.add_theme_constant_override("v_separation", 12)
	grilla.resized.connect(func() -> void: grilla.columns = clampi(floori(grilla.size.x / ANCHO_COLUMNA), 1, 3))
	caja.add_child(grilla)
	for rama in RAMAS:
		var nodos := arbol.filter(func(n: Dictionary) -> bool: return String(n["rama"]) == rama)
		if nodos.is_empty():
			continue
		nodos.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return int(a["nivel"]) < int(b["nivel"]))  # escalera por nivel
		grilla.add_child(_rama(caja, motor, editable, aviso, rama, nodos))
	if editable:
		if motor.estado.etapa in ["fin_mandato", "crisis"]:
			caja.add_child(Tema.etiqueta("Los puntos del gobierno que acaba de cerrar se suman al empezar el siguiente.", 11, Tema.TEXTO_SUAVE))
		var olv := Tema.boton("Olvidar habilidades (devuelve los puntos)", Tema.PANEL, Tema.TEXTO, 13, 48)
		olv.set_meta("olvidar", true)
		olv.disabled = not bool(hab.verificar_olvidar()["ok"])
		olv.pressed.connect(func() -> void:
			if bool(hab.olvidar()["ok"]):
				_llenar(caja, motor, editable))
		caja.add_child(olv)
	else:
		caja.add_child(Tema.etiqueta("Los puntos se gastan al terminar cada gobierno.", 11, Tema.TEXTO_SUAVE))
	caja.add_child(FilasUI.nota("Efectos ilustrativos del juego."))
	if bool(caja.get_meta("animar", true)):  # en la pantalla de fin la anima ActosFin, que un toque puede terminar; aquí sus tweens quedarían sueltos
		Movimiento.escalonar(grilla)


static func _cabecera(motor: MotorTurno) -> Control:
	## Los puntos para gastar en grande (oro), los ganados en la carrera y la barra del personaje maximizado.
	var hab := motor.mod.habilidad
	var col := FilasUI.col(6)
	col.add_child(FilasUI.titulo("Tus habilidades"))
	var fila := HBoxContainer.new()
	fila.add_theme_constant_override("separation", 12)
	var num := Tema.etiqueta_corta(str(hab.disponibles()), 40, Tema.ORO, true)
	num.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	fila.add_child(num)
	var textos := FilasUI.col(0)
	textos.alignment = BoxContainer.ALIGNMENT_CENTER
	textos.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	textos.add_child(Tema.etiqueta(Idioma.t("puntos para gastar") if hab.disponibles() != 1 else Idioma.t("punto para gastar"), 14, Tema.TEXTO, true))
	textos.add_child(Tema.etiqueta(Idioma.t("%s en la carrera") % Tema.cuantos(hab.puntos_ganados(), Idioma.t("punto ganado"), Idioma.t("puntos ganados")), 11, Tema.TEXTO_SUAVE))
	var de_carrera := hab.puntos_externos("carrera")  # lo que estudiaste y trabajaste en el modo Carrera (CarreraHerencia.al_crear)
	if de_carrera > 0:
		var ec := Tema.etiqueta(Idioma.t("De ellos, %s por tu vida antes de La Moneda") % Tema.cuantos(de_carrera, "punto", "puntos"), 11, Tema.ORO)
		ec.name = "PuntosCarrera"
		textos.add_child(ec)
	fila.add_child(textos)
	col.add_child(fila)
	var mx := hab.maximo()
	var prog := Tema.etiqueta(Idioma.t("Personaje maximizado: %d de %d habilidades · faltan %s") % [int(mx["nodos"]), int(mx["total"]), Tema.cuantos(int(mx["puntos_faltan"]), "punto", "puntos")] \
			if int(mx["puntos_faltan"]) > 0 else Idioma.t("Personaje maximizado: tienes todas las habilidades."), 11, Tema.TEXTO_SUAVE)
	prog.name = "ProgresoMaximo"
	col.add_child(prog)
	col.add_child(FilasUI.chip_barra(100.0 * float(mx["nodos"]) / maxf(1.0, float(mx["total"])), Tema.ORO))
	return FilasUI.tarjeta(col, FilasUI.HONDO, Tema.ORO.darkened(0.35))


static func _rama(caja: VBoxContainer, motor: MotorTurno, editable: bool, aviso: Label, rama: String, nodos: Array) -> Control:
	## Tarjeta de una rama: insignia con su inicial, nombre, «n de m» con su barra y la escalera de nodos.
	var color := color_rama(rama)
	var col := FilasUI.col(4)
	var cab := HBoxContainer.new()
	cab.add_theme_constant_override("separation", 10)
	var insignia := PanelContainer.new()
	var st := Tema.caja(color, 16)
	st.set_content_margin_all(0)
	insignia.add_theme_stylebox_override("panel", st)
	insignia.custom_minimum_size = Vector2(32, 32)
	var ini := Tema.etiqueta_corta(Idioma.t(String(RAMAS[rama])).left(1), 16, Tema.TINTA, true)
	ini.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	ini.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	insignia.add_child(ini)
	cab.add_child(insignia)
	var tienes := nodos.filter(func(n: Dictionary) -> bool: return bool(n["comprado"])).size()
	var txt := FilasUI.col(4)
	txt.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	txt.add_child(Tema.etiqueta_corta(Idioma.t(String(RAMAS[rama])).to_upper(), 13, color, true))
	txt.add_child(FilasUI.chip_barra(100.0 * float(tienes) / float(nodos.size()), color))
	cab.add_child(txt)
	var cuenta := Tema.etiqueta_corta(Idioma.t("%d de %d") % [tienes, nodos.size()], 12, Tema.TEXTO_SUAVE)
	cuenta.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	cab.add_child(cuenta)
	col.add_child(cab)
	var escalera := FilasUI.col(0)  # sin separación: la línea de la escalera pasa de un nodo al siguiente sin cortes
	col.add_child(escalera)
	for i in range(nodos.size()):
		escalera.add_child(_nodo(caja, motor, editable, aviso, nodos[i], color, i > 0, i < nodos.size() - 1, i > 0 and bool(nodos[i - 1]["comprado"])))
	var t := FilasUI.tarjeta(col, Tema.PANEL)
	var sb := t.get_theme_stylebox("panel") as StyleBoxFlat
	sb.border_color = color
	sb.border_width_top = 3  # el color de la rama como filete superior
	t.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	t.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	return t


static func _nodo(caja: VBoxContainer, motor: MotorTurno, editable: bool, aviso: Label, n: Dictionary, color: Color, arriba: bool, abajo: bool, arriba_activa: bool) -> Control:
	## Un nodo: su marca en la escalera, el botón con nivel, nombre y estado, y debajo el detalle (qué hace, qué le falta, qué abre y su poder).
	var hab := motor.mod.habilidad
	var comprado := bool(n["comprado"])
	var estado := Idioma.t("Tienes esta habilidad") if comprado else (Idioma.t("Cuesta %s") % Tema.cuantos(int(n["costo"]), "punto", "puntos"))
	if int(n["exp_min"]) > 0 and not comprado:
		estado += Idioma.t(" · requiere %d de experiencia (tienes %d)") % [int(n["exp_min"]), motor.mod.evolucion.experiencia()]
	var bloqueada := not comprado and String(n["motivo"]) in ["hab_sin_requisito", "hab_sin_experiencia", "hab_excluida", "hab_oculta", "hab_sin_carrera"]  # F46: se ve antes de tocar
	if bloqueada:
		estado = Idioma.t("Bloqueada · %s") % estado
	var marca := "tiene" if comprado else ("oculta" if bool(n["oculto"]) else ("bloqueada" if bloqueada else "libre"))
	var fondo := color.darkened(0.62) if comprado else (FilasUI.HONDO if bloqueada else Tema.PANEL.lightened(0.06))
	var titulo := Idioma.t("Nivel %d · %s") % [int(n["nivel"]), Idioma.t(String(n["nombre"]))]
	var b := FilasUI.fila_boton([[titulo, 13, color.lightened(0.25) if comprado else (Tema.TEXTO_SUAVE if bloqueada else Tema.TEXTO), true], [estado, 10, Tema.TEXTO_SUAVE]], fondo, 52.0)
	if marca == "libre" and editable:  # a la venta: borde del color de la rama, para que se vea qué se puede comprar ahora
		for e in ["normal", "hover", "focus"]:
			b.add_theme_stylebox_override(e, Tema.caja(fondo if e != "hover" else fondo.lightened(0.08), 14, color, 2))
	if comprado:
		b.add_theme_stylebox_override("disabled", Tema.caja(fondo, 14))  # comprado no se ve apagado
	if bloqueada:
		b.tooltip_text = Razones.texto({"ok": false, "razon": String(n["motivo"])})
	b.set_meta("nodo", String(n["id"]))
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	if not editable or comprado:
		b.disabled = true
	else:
		var id := String(n["id"])
		b.pressed.connect(func() -> void:
			var r := hab.comprar(id)
			if bool(r["ok"]):
				Feedback.sonar("decision")
				_llenar(caja, motor, editable)
			else:
				aviso.text = Razones.texto(r)
				aviso.visible = true)
	var partes: Array[String] = [Idioma.t(String(n["texto"]))]
	if bool(n["oculto"]):
		var s := motor.mod.maestria.senales()
		partes.append(Idioma.t("Señales: %d de %d.") % [int(s["cumplidas"]), int(s["total"])])
	if not comprado and not (n["faltan"] as Array).is_empty():
		partes.append(Idioma.t("Requiere: %s.") % ", ".join(_tr(n["faltan"])))
	if not (n["abre"] as Array).is_empty():
		partes.append(Idioma.t("Abre: %s.") % ", ".join(_tr(n["abre"])))
	if String(n["poder"]) != "":
		partes.append(Idioma.t("Poder: %s.") % Idioma.t(String(n["poder"])))
	var det := Tema.etiqueta(" ".join(partes), 10, Tema.TEXTO_SUAVE)
	det.set_meta("detalle_nodo", String(n["id"]))
	var der := FilasUI.col(4)
	der.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	der.add_child(b)
	der.add_child(det)
	var aire := Control.new()
	aire.custom_minimum_size = Vector2(0, 6)
	der.add_child(aire)
	var fila := HBoxContainer.new()
	fila.add_theme_constant_override("separation", 6)
	fila.add_child(MarcaHabilidad.crear(color, marca, int(n["nivel"]), arriba, abajo, arriba_activa))
	fila.add_child(der)
	return fila


static func _tr(lista: Array) -> PackedStringArray:
	var res := PackedStringArray()
	for x in lista:
		res.append(Idioma.t(String(x)))
	return res


static func _poderes(caja: VBoxContainer, motor: MotorTurno, editable: bool, aviso: Label) -> void:
	## §R14: poderes de los nodos de maestría, usables en gobierno (cuestan movimientos y vuelven tras su recarga). §R15: en una tarjeta dorada.
	var mae := motor.mod.maestria
	var lista := mae.poderes()
	if lista.is_empty():
		return
	var col := FilasUI.col(6)
	col.add_child(Tema.etiqueta(Idioma.t("Tus poderes").to_upper(), 12, Tema.ORO, true))
	for p in lista:
		var id := String(p["id"])
		var listo := int(p["semanas"]) == 0
		var estado := (Idioma.t("Usar · cuesta %s") % Tema.cuantos(int(p["costo"]), "movimiento", "movimientos")) if listo \
				else (Idioma.t("Vuelve en %s") % Tema.cuantos(int(p["semanas"]), "semana", "semanas"))
		if int(p["activo"]) > 0:
			estado += Idioma.t(" · en efecto %s más") % Tema.cuantos(int(p["activo"]), "semana", "semanas")
		var b := FilasUI.fila_boton([[Idioma.t(String(p["nombre"])), 13, Tema.ORO if listo else Tema.TEXTO_SUAVE, true], [estado, 10, Tema.TEXTO_SUAVE]], Tema.PANEL.lightened(0.08) if listo else Tema.PANEL, 52.0)
		if listo:
			for e in ["normal", "hover", "focus"]:
				b.add_theme_stylebox_override(e, Tema.caja(Tema.PANEL.lightened(0.08 if e != "hover" else 0.14), 14, Tema.ORO, 2))
		b.set_meta("poder", id)
		b.disabled = not listo
		b.pressed.connect(func() -> void:
			var r := mae.usar_poder(id)
			if bool(r["ok"]):
				Feedback.sonar("decision")
				_llenar(caja, motor, editable)
			else:
				aviso.text = Razones.texto(r)
				aviso.visible = true)
		col.add_child(b)
		col.add_child(Tema.etiqueta(Idioma.t(String(p["texto"])), 10, Tema.TEXTO_SUAVE))
	caja.add_child(FilasUI.tarjeta(col, FilasUI.HONDO, Tema.ORO.darkened(0.35)))
