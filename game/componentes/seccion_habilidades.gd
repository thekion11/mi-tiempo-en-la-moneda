class_name SeccionHabilidades
extends RefCounted
## Árbol de habilidades (sistemas v3, C; V3-22 de docs/PENDIENTES_USUARIO.md; docs/DISENO_SISTEMAS_V3.md §C). Con `editable` (pantalla_fin,
## entre gobiernos) cada nodo es un botón para comprarlo y hay un botón para «olvidar» (devuelve los puntos). Sin `editable` (pausa) es
## una vista de solo lectura. Solo lee y llama a motor.mod.habilidad; las razones de rechazo salen de Razones.
## §R14: cada nodo muestra su nivel, qué le falta («Requiere») y qué abre («Abre»); arriba, cuánto falta para el personaje maximizado; la
## habilidad oculta se ve como «???» con cuántas señales cumple; en gobierno, los poderes de los nodos de maestría se usan desde aquí.

const RAMAS := {"negociacion": "Negociación", "comunicacion": "Comunicación", "gestion": "Gestión", "hacienda": "Hacienda", "sinergia": "Sinergias", "personaje": "Personaje"}


static func crear(motor: MotorTurno, editable: bool) -> Control:
	var caja := FilasUI.col(6)
	caja.set_meta("habilidades", true)
	_llenar(caja, motor, editable)
	return caja


static func _llenar(caja: VBoxContainer, motor: MotorTurno, editable: bool) -> void:
	for h in caja.get_children():
		h.queue_free()
	var hab := motor.mod.habilidad
	caja.add_child(FilasUI.titulo("Tus habilidades"))
	caja.add_child(Tema.etiqueta(Idioma.t("%s para gastar · %s en la carrera") % [Tema.cuantos(hab.disponibles(), "punto", "puntos"), Tema.cuantos(hab.puntos_ganados(), Idioma.t("punto ganado"), Idioma.t("puntos ganados"))], 12, Tema.ORO, true))
	var mx := hab.maximo()
	var prog := Tema.etiqueta(Idioma.t("Personaje maximizado: %d de %d habilidades · faltan %s") % [int(mx["nodos"]), int(mx["total"]), Tema.cuantos(int(mx["puntos_faltan"]), "punto", "puntos")] \
			if int(mx["puntos_faltan"]) > 0 else Idioma.t("Personaje maximizado: tienes todas las habilidades."), 11, Tema.TEXTO_SUAVE)
	prog.name = "ProgresoMaximo"
	prog.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	caja.add_child(prog)
	var aviso := Tema.etiqueta("", 11, FilasUI.ROJO_TEXTO)
	aviso.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	aviso.visible = false
	caja.add_child(aviso)
	if motor.estado.etapa == "gobierno":
		_poderes(caja, motor, editable, aviso)
	var arbol := hab.arbol()
	for rama in RAMAS:
		if not arbol.any(func(n: Dictionary) -> bool: return String(n["rama"]) == rama):
			continue
		caja.add_child(Tema.etiqueta(Idioma.t(String(RAMAS[rama])).to_upper(), 11, Tema.TEXTO_SUAVE, true))
		for n in arbol:
			if String(n["rama"]) == rama:
				_nodo(caja, motor, editable, aviso, n)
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


static func _nodo(caja: VBoxContainer, motor: MotorTurno, editable: bool, aviso: Label, n: Dictionary) -> void:
	## Un nodo: botón con nivel, nombre y estado, y debajo el detalle completo (qué hace, qué le falta, qué abre y su poder).
	var hab := motor.mod.habilidad
	var comprado := bool(n["comprado"])
	var estado := Idioma.t("Tienes esta habilidad") if comprado else (Idioma.t("Cuesta %s") % Tema.cuantos(int(n["costo"]), "punto", "puntos"))
	if int(n["exp_min"]) > 0 and not comprado:
		estado += Idioma.t(" · requiere %d de experiencia (tienes %d)") % [int(n["exp_min"]), motor.mod.evolucion.experiencia()]
	var bloqueada := not comprado and String(n["motivo"]) in ["hab_sin_requisito", "hab_sin_experiencia", "hab_excluida", "hab_oculta", "hab_sin_carrera"]  # F46: se ve antes de tocar
	if bloqueada:
		estado = Idioma.t("Bloqueada · %s") % estado
	var fondo := Tema.PANEL.lightened(0.12) if comprado else (Tema.PANEL.darkened(0.25) if bloqueada else Tema.PANEL)
	var titulo := Idioma.t("Nivel %d · %s") % [int(n["nivel"]), Idioma.t(String(n["nombre"]))]
	var b := FilasUI.fila_boton([[titulo, 13, Tema.ORO if comprado else (Tema.TEXTO_SUAVE if bloqueada else Tema.TEXTO), true], [estado, 10, Tema.TEXTO_SUAVE]], fondo, 52.0)
	if bloqueada:
		b.tooltip_text = Razones.texto({"ok": false, "razon": String(n["motivo"])})
	b.set_meta("nodo", String(n["id"]))
	if not editable or comprado:
		b.disabled = true
	else:
		var id := String(n["id"])
		b.pressed.connect(func() -> void:
			var r := hab.comprar(id)
			if bool(r["ok"]):
				_llenar(caja, motor, editable)
			else:
				aviso.text = Razones.texto(r)
				aviso.visible = true)
	caja.add_child(b)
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
	det.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	det.set_meta("detalle_nodo", String(n["id"]))
	caja.add_child(det)


static func _tr(lista: Array) -> PackedStringArray:
	var res := PackedStringArray()
	for x in lista:
		res.append(Idioma.t(String(x)))
	return res


static func _poderes(caja: VBoxContainer, motor: MotorTurno, editable: bool, aviso: Label) -> void:
	## §R14: poderes de los nodos de maestría, usables en gobierno (cuestan movimientos y vuelven tras su recarga).
	var mae := motor.mod.maestria
	var lista := mae.poderes()
	if lista.is_empty():
		return
	caja.add_child(Tema.etiqueta(Idioma.t("Tus poderes").to_upper(), 11, Tema.ORO, true))
	for p in lista:
		var id := String(p["id"])
		var listo := int(p["semanas"]) == 0
		var estado := (Idioma.t("Usar · cuesta %s") % Tema.cuantos(int(p["costo"]), "movimiento", "movimientos")) if listo \
				else (Idioma.t("Vuelve en %s") % Tema.cuantos(int(p["semanas"]), "semana", "semanas"))
		if int(p["activo"]) > 0:
			estado += Idioma.t(" · en efecto %s más") % Tema.cuantos(int(p["activo"]), "semana", "semanas")
		var b := FilasUI.fila_boton([[Idioma.t(String(p["nombre"])), 13, Tema.ORO if listo else Tema.TEXTO_SUAVE, true], [estado, 10, Tema.TEXTO_SUAVE]], Tema.PANEL.lightened(0.08) if listo else Tema.PANEL, 52.0)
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
		caja.add_child(b)
		var det := Tema.etiqueta(Idioma.t(String(p["texto"])), 10, Tema.TEXTO_SUAVE)
		det.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		caja.add_child(det)
