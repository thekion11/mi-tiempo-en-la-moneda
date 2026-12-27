class_name PanelEncargos
extends RefCounted
## Gestión › Encargos (26-dic-2026): la tarea propia de cada ministro del gabinete (EncargosMinistros). Solo la hace ese ministro, por
## delegación: usa el cupo de delegaciones de la semana y un movimiento, puede salir mal y se repite cada cierto tiempo. Cada fila muestra
## la cara del ministro, su encargo, lo que mueve, el remate de su estilo, el riesgo y cuándo vuelve a estar listo.


static func crear(motor: MotorTurno, avisar: Callable, cambio: Callable) -> Control:
	var enc := motor.mod.encargos
	var est := motor.estado
	var col := FilasUI.col(8)
	col.name = "PanelEncargos"
	var maximo := int(motor.catalogo_leyes["delegacion"]["max_por_turno"])
	col.add_child(Tema.etiqueta(Idioma.t("ENCARGOS PROPIOS · %d de %d delegaciones de esta semana usadas") % [est.delegadas_turno, maximo], 11, Tema.ORO, true))
	col.add_child(Tema.etiqueta("Cada ministro trae una tarea que solo él o ella puede hacer. Cuesta un movimiento y una delegación de la semana, y puede salir mal.", 12, Tema.TEXTO_SUAVE))
	var listos := enc.disponibles()
	var orden: Array = est.gabinete.duplicate()
	orden.sort_custom(func(a: String, b: String) -> bool: return listos.has(a) and not listos.has(b))  # los listos primero
	for id in orden:
		var d := enc.de_ministro(String(id))
		if d.is_empty():
			continue
		col.add_child(_fila(motor, String(id), d, listos.has(String(id)), avisar, cambio))
	return FilasUI.scroll(col)


const IND := {"aprobacion": "aprobación", "capital": "capital político", "cohesion": "cohesión", "fiscal": "caja fiscal", "riesgo_ejecucion": "riesgo de ejecución", "rival": "rival"}


static func efectos_texto(efs: Array, escala := 1.0, solo := 0) -> String:
	## «+0,3 aprobación · −0,5 riesgo de ejecución»: lo que mueve el encargo (delta × escala), con los nombres de los indicadores.
	## solo: 0 todos, 1 solo lo que ayuda, −1 solo lo que cuesta (bajar el riesgo de ejecución o al rival ayuda).
	var partes: Array[String] = []
	for ef in efs:
		var ind := String(ef["ind"])
		var ayuda := (float(ef["delta"]) < 0.0) == BAJAR_AYUDA.has(ind)
		if (solo == 1 and not ayuda) or (solo == -1 and ayuda):
			continue
		partes.append("%s %s" % [Tema.dec_signo(float(ef["delta"]) * escala), RotuloIndicador.minuscula() if ind == "aprobacion" else Idioma.t(String(IND.get(ind, ind)))])
	return " · ".join(partes)


const BAJAR_AYUDA := ["riesgo_ejecucion", "rival"]


static func _fila(motor: MotorTurno, id: String, d: Dictionary, listo: bool, avisar: Callable, cambio: Callable) -> Control:
	var mi: Dictionary = motor.catalogo_ministros[id]
	var esc := float(motor.mod.encargos.cfg()["escala"]) * (1.0 + float(mi["bono_ejecucion"]))  # lo que mueve bien hecho: el encargo es de su área (resolver_delegacion)
	var caja := HBoxContainer.new()
	caja.name = "Encargo_" + id
	caja.add_theme_constant_override("separation", 10)
	caja.add_child(PantallaReparto.cara(id, String(mi["alias"]), "ministro"))
	var v := FilasUI.col(2)
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	v.add_child(Tema.etiqueta(Idioma.t(String(d["titulo"])), 14, Tema.TEXTO, true))
	v.add_child(Tema.etiqueta("%s · %s" % [Idioma.t(String(mi["alias"])), Idioma.t(String(mi["cartera"]))], 11, Tema.TEXTO_SUAVE))
	v.add_child(Tema.etiqueta(Idioma.t(String(d["texto"])), 12, Tema.TEXTO))
	var gana := efectos_texto(d["efectos"], esc, 1)
	if gana != "":
		v.add_child(Tema.etiqueta(gana, 12, Tema.bien(), true))
	var cuesta := efectos_texto(d["efectos"], esc, -1)  # repaso 27-dic: los costos (caja fiscal, cohesión) no van en verde
	if cuesta != "":
		v.add_child(Tema.etiqueta(Idioma.t("Cuesta: %s") % cuesta, 12, Tema.mal(), true))
	if String(d["remate"]) != "":
		v.add_child(Tema.etiqueta("%s (%s)" % [Idioma.t(String(d["remate"])), efectos_texto(d["remate_efectos"], esc)], 11, Tema.ORO))
	var p := motor.mod.encargos.prob_fallo(id)
	v.add_child(Tema.etiqueta(Idioma.t("Probabilidad de fallo: %s") % Tema.pct_frac(p), 11, PanelDelegar.color_riesgo(p)))
	var b := Tema.boton("Encargar", Tema.ROJO if listo else Tema.PANEL, Tema.TEXTO, 13, 44)
	b.name = "Encargar"
	var r := motor.mod.encargos.verificar(id)
	if not listo:
		b.disabled = true
		var espera := motor.mod.encargos.espera(id)
		b.text = Idioma.t("Listo en %s") % Tema.cuantos(espera, Idioma.t("semana"), Idioma.t("semanas")) if espera > 0 else Idioma.t("Encargar")
		b.tooltip_text = Razones.texto(r)
	b.pressed.connect(func() -> void:
		var res := motor.mod.encargos.encargar(id)
		if not bool(res["ok"]):
			avisar.call(Razones.texto(res))
			return
		var msg := Idioma.t("%s: encargo cumplido.")
		if bool(res.get("anulada", false)):
			msg = Idioma.t("%s: lo dejó sin hacer.")
		elif bool(res["escandalo"]):
			msg = Idioma.t("%s: salió mal y terminó en escándalo (baja tu aprobación y tu capital político).")
		elif bool(res["fallo"]):
			msg = Idioma.t("%s: salió a medias.")
		avisar.call(msg % Idioma.t(String(mi["alias"])))
		cambio.call())
	v.add_child(b)
	caja.add_child(v)
	return FilasUI.tarjeta(caja)
