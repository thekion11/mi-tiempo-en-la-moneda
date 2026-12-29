class_name SelectorRecuerdo
extends RefCounted
## «Recuerdo de otro gobierno» al fundar (PR-11; sim/recuerdo_legado.gd): «Ninguno» o uno de tus mejores gobiernos terminados en este aparato
## (Coleccion › progreso › gobiernos). Sin gobiernos terminados, o en una partida con escenario, la fila no aparece.


static func corresponde() -> bool:
	## ¿La próxima partida es normal? (Con un escenario o una época elegidos no se ofrece.)
	return not Escenario.hay(FlujoEscenarios.elegido)


static func agregar(form: Control, leyes: Dictionary) -> OptionButton:
	## Agrega al formulario el título, el selector (48 px) y la línea que dice qué hace; devuelve el selector o null si no hay qué ofrecer.
	var lista := RecuerdoLegado.ofrecidos(Coleccion.cargar()["progreso"]["gobiernos"], leyes)
	if lista.is_empty():
		return null
	form.add_child(Tema.etiqueta("Recuerdo de otro gobierno (opcional)", 12, Tema.TEXTO_SUAVE))
	var op := OptionButton.new()
	op.name = "Recuerdo"
	op.custom_minimum_size = Vector2(0, 48)
	op.fit_to_longest_item = false
	op.clip_text = true
	op.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED  # los nombres los escribió quien juega
	op.add_item(Idioma.t("Ninguno"))
	op.set_item_metadata(0, {})
	for g in lista:
		op.add_item(String(g["nombre"]))  # el tramo va en la línea de abajo: junto al nombre no cabe en un teléfono
		op.set_item_metadata(op.item_count - 1, {"nombre": g["nombre"], "tramo": g["tramo"]})
	form.add_child(op)
	var desc := Tema.etiqueta(texto({}, leyes), 11, Tema.TEXTO_SUAVE)
	desc.name = "RecuerdoTexto"
	desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	op.item_selected.connect(func(i: int) -> void: desc.text = texto(op.get_item_metadata(i), leyes))
	form.add_child(desc)
	return op


static func aplicar(partido: Dictionary, op: OptionButton) -> void:
	## Solo un recuerdo elegido se anota («Ninguno» deja el partido igual que siempre: mismo guardado y misma huella).
	if op != null and op.selected > 0:
		partido[RecuerdoLegado.CLAVE] = (op.get_item_metadata(op.selected) as Dictionary).duplicate()


static func nombre_tramo(tramo: String, leyes: Dictionary) -> String:
	## «Gobierno recordado», «Gobierno correcto»…: el nombre del tramo en el legado de la carrera.
	for t in leyes["legado_carrera"]["tramos"]:
		if String(t["id"]) == tramo:
			return Idioma.t(String(t["nombre"]))
	return ""


static func texto(r: Dictionary, leyes: Dictionary) -> String:
	## Qué hace exactamente la opción elegida, en una línea de teléfono.
	if r.is_empty():
		return Idioma.t("Empiezas de cero, como siempre.")
	return Idioma.t("%s: +%s de aprobación, solo al empezar.") % [nombre_tramo(String(r["tramo"]), leyes), Tema.dec(RecuerdoLegado.bono_tramo(String(r["tramo"]), leyes))]


static func linea_fin(m: MotorTurno) -> String:
	## Mención en la pantalla de fin del primer periodo de una partida que empezó con un recuerdo ("" si no).
	var b := RecuerdoLegado.bono(m.estado.partido, m.catalogo_leyes)
	if m.estado.ciclo != 1 or is_zero_approx(b):
		return ""
	return Idioma.t("Partiste con el recuerdo del gobierno de %s: +%s de aprobación.") % [String(m.estado.partido[RecuerdoLegado.CLAVE]["nombre"]), Tema.dec(b)]
