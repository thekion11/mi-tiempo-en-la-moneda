class_name SeccionHabilidades
extends RefCounted
## Árbol de habilidades (sistemas v3, C; V3-22 de docs/PENDIENTES_USUARIO.md; docs/DISENO_SISTEMAS_V3.md §C). Con `editable` (pantalla_fin,
## entre gobiernos) cada nodo es un botón para comprarlo y hay un botón para «olvidar» (devuelve los puntos). Sin `editable` (pausa) es
## una vista de solo lectura. Solo lee y llama a motor.mod.habilidad; las razones de rechazo salen de Razones.

const RAMAS := {"negociacion": "Negociación", "comunicacion": "Comunicación", "gestion": "Gestión", "hacienda": "Hacienda", "personaje": "Personaje"}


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
	var aviso := Tema.etiqueta("", 11, FilasUI.ROJO_TEXTO)
	aviso.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	aviso.visible = false
	caja.add_child(aviso)
	var arbol := hab.arbol()
	for rama in RAMAS:
		caja.add_child(Tema.etiqueta(Idioma.t(String(RAMAS[rama])).to_upper(), 11, Tema.TEXTO_SUAVE, true))
		for n in arbol:
			if String(n["rama"]) != rama:
				continue
			var estado := Idioma.t("Tienes esta habilidad") if bool(n["comprado"]) else (Idioma.t("Cuesta %s") % Tema.cuantos(int(n["costo"]), "punto", "puntos"))
			if int(n["exp_min"]) > 0 and not bool(n["comprado"]):
				estado += Idioma.t(" · requiere %d de experiencia (tienes %d)") % [int(n["exp_min"]), motor.mod.evolucion.experiencia()]
			var bloqueada := not bool(n["comprado"]) and String(n["motivo"]) in ["hab_sin_requisito", "hab_sin_experiencia", "hab_excluida"]  # F46: se ve antes de tocar
			if bloqueada:
				estado = Idioma.t("Bloqueada · %s") % estado
			var fondo := Tema.PANEL.lightened(0.12) if bool(n["comprado"]) else (Tema.PANEL.darkened(0.25) if bloqueada else Tema.PANEL)
			var b := FilasUI.fila_boton([[String(n["nombre"]), 13, Tema.ORO if bool(n["comprado"]) else (Tema.TEXTO_SUAVE if bloqueada else Tema.TEXTO), true], [String(n["texto"]), 10, Tema.TEXTO_SUAVE], [estado, 10, Tema.TEXTO_SUAVE]], fondo, 64.0)
			if bloqueada:
				b.tooltip_text = Razones.texto({"ok": false, "razon": String(n["motivo"])})
			b.set_meta("nodo", String(n["id"]))
			if not editable or bool(n["comprado"]):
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
