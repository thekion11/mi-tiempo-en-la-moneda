class_name PanelInstituciones
extends RefCounted
## Instituciones del Estado (docs/DECISIONES.md §CZ): el Estado en cifras y quién encabeza cada institución (JefesEstadoUI), las instituciones principales agrupadas por poder, con sus funciones reales y cómo se
## nombra su cabeza, y las reformas que puedes proponer a cada una (se votan en el Congreso con su quórum). Vive en la pestaña «Congreso».
## Solo presentación: todo lo decide MotorInstituciones.

const PODERES := [["ejecutivo", "Ejecutivo"], ["legislativo", "Legislativo"], ["judicial", "Judicial"], ["autonomo", "Órganos autónomos"], ["defensa_seguridad", "Defensa y seguridad"], ["territorial", "Regiones y comunas"]]
const TIPOS := {"reforma_constitucional": "Reforma constitucional", "ley_organica_constitucional": "Ley orgánica constitucional", "quorum_calificado": "Ley de quórum calificado", "ley_simple": "Ley simple"}


static func texto_voto(r: Dictionary) -> String:
	## «Aprobada: Senado 30 de 29 necesarios, Cámara 90 de 89.»
	if not bool(r.get("ok", false)):
		return Razones.texto(r)
	var v: Dictionary = r["voto"]
	return Idioma.t("%s Senado %d de %d necesarios, Cámara %d de %d. %s.") % [Idioma.t("Reforma aprobada:") if bool(r["aprobada"]) else Idioma.t("Reforma rechazada:"), int(v["senado"]), int(v["min_senado"]), int(v["camara"]), int(v["min_camara"]), PanelRedes.texto_efectos(r["efectos"])]


static func crear(motor: MotorTurno, al_cambiar: Callable) -> Control:
	var col := FilasUI.col(8)
	col.name = "PanelInstituciones"
	col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_armar(col, motor, al_cambiar, {"abierta": ""})
	return col


static func crear_en(a: ArmadoPorPartes, padre: Node, motor: MotorTurno, al_cambiar: Callable) -> void:
	## Lo mismo que crear(), pero pieza por pieza con el armado del Congreso: bajo la vista, en los cuadros siguientes (FPS 29-dic-2026).
	a.poner(padre, func() -> Node:
		var col := FilasUI.col(8)
		col.name = "PanelInstituciones"
		col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		_armar(col, motor, al_cambiar, {"abierta": ""}, a)
		return col)


static func _armar(col: VBoxContainer, motor: MotorTurno, al_cambiar: Callable, sel: Dictionary, a: ArmadoPorPartes = null) -> void:
	## Con `a`, cada pieza pasa por el armado por partes; sin él (al rearmar tras un toque), todo en el acto. Al rearmar mientras el
	## Congreso aún se arma, lo que faltaba de la columna vieja se descarta (si no, llegaría encima de la nueva, repetido).
	ArmadoPorPartes.descartar(col)
	for h in col.get_children():
		col.remove_child(h)
		h.queue_free()
	var poner := func(crear: Callable) -> void: ArmadoPorPartes.en(a, col, crear)
	var inst := motor.mod.instituciones
	var cfg: Dictionary = motor.catalogo_leyes["instituciones"]
	var rearmar := func() -> void: _armar(col, motor, al_cambiar, sel)
	poner.call(func() -> Node: return FilasUI.titulo("Instituciones del Estado"))
	poner.call(func() -> Node: return JefesEstadoUI.crear(motor, a))  # escala de Chile (15-dic-2026): cifras reales y jefes de cada institución con su cara
	var gobierno := motor.estado.etapa == "gobierno"
	poner.call(func() -> Node:
		var espera := inst.semanas_para_reforma()
		var cupo := Tema.etiqueta(Idioma.t("Las reformas se proponen desde el gobierno.") if not gobierno else (Idioma.t("Puedes proponer una reforma: cuesta %s y %s de capital, y se vota en el Congreso.") % [Tema.cuantos(int(cfg["costo_movimientos"]), "movimiento", "movimientos"), Tema.dec(float(cfg["costo_capital"]))] if espera == 0 else Idioma.t("Próxima reforma institucional en %s.") % Tema.cuantos(espera, "semana", "semanas")), 12, Tema.ORO if gobierno and espera == 0 else Tema.TEXTO_SUAVE, false, 600)
		cupo.name = "CupoInstituciones"
		return cupo)
	poner.call(func() -> Node:
		var mo := inst.modernizacion()
		if int(mo["total"]) <= 0:
			return null
		var t_mo := Idioma.t("Modernización del Estado: %d de %d etapas.") % [int(mo["hechas"]), int(mo["total"])]  # P07-10: avance de la modernización del Estado (sus etapas están en la ficha de la Presidencia)
		t_mo += Idioma.t(" Siguiente: %s (ficha de la Presidencia).") % Idioma.t(String(inst.reforma(String(mo["siguiente"]))["nombre"])) if String(mo["siguiente"]) != "" else Idioma.t(" Completa.")
		var et_mo := Tema.etiqueta(t_mo, 12, Tema.TEXTO, false, 600)
		et_mo.name = "AvanceModernizacion"
		return et_mo)
	if gobierno:
		poner.call(func() -> Node: return PanelDecisionesInst.crear(motor, al_cambiar, rearmar))  # §IN: reparos, ternas e informes que esperan respuesta (ritmo)
		poner.call(func() -> Node: return PanelQuina.crear(motor, al_cambiar, rearmar, a))  # §IN: la quina de la Corte Suprema (Suprema y Fiscal Nacional)
		poner.call(func() -> Node: return PanelSillasTC.crear(motor, al_cambiar, rearmar))  # §IN paso 2: las diez sillas del Tribunal y el decreto en revisión
		poner.call(func() -> Node: return PanelJefaturas.crear(motor, al_cambiar, rearmar))  # §EF punto 4: vacantes de jefes de instituciones
	for par in PODERES:
		var del_poder: Array = inst.catalogo.filter(func(i: Dictionary) -> bool: return String(i["poder"]) == String(par[0]))
		if del_poder.is_empty():
			continue
		poner.call(func() -> Node: return Tema.etiqueta_corta(Idioma.t(String(par[1])).to_upper(), 10, Tema.ORO, true))
		for i in del_poder:
			var id := String(i["id"])
			var abierta: bool = String(sel["abierta"]) == id
			poner.call(func() -> Node:
				var n_vig := inst.reformas_de(id).filter(func(r: Dictionary) -> bool: return bool(r["vigente"])).size()
				var b := FilasUI.fila_boton([[_corto(Idioma.t(String(i["nombre"]))), 13, Tema.TEXTO, true], ["%s%s" % [Idioma.t(String(i["cabeza"])), "" if n_vig == 0 else " · %s" % Tema.cuantos(n_vig, Idioma.t("reforma vigente"), Idioma.t("reformas vigentes"))], 11, Tema.ORO if n_vig > 0 else Tema.TEXTO_SUAVE]], FilasUI.HONDO if not abierta else Tema.PANEL, 52.0)
				b.set_meta("institucion", id)
				b.pressed.connect(func() -> void:
					sel["abierta"] = "" if abierta else id
					rearmar.call())
				return b)
			if abierta:
				poner.call(func() -> Node: return _ficha(motor, i, al_cambiar, rearmar))
	poner.call(func() -> Node: return FilasUI.nota("Funciones y nombramientos: Constitución y leyes vigentes (corte 2-dic-2026). Las reformas y sus efectos son ilustrativos del juego."))


static func _corto(nombre: String) -> String:
	## Nombre para la fila de 390 px: sin el paréntesis cuando es largo («Fuerzas Armadas (Ejército, Armada y Fuerza Aérea)»).
	return nombre.get_slice(" (", 0) if nombre.length() > 36 else nombre


static func _ficha(motor: MotorTurno, i: Dictionary, al_cambiar: Callable, rearmar: Callable) -> Control:
	var inst := motor.mod.instituciones
	var cuerpo := FilasUI.col(6)
	var nom := Idioma.t(String(i["nombre"]))
	if _corto(nom) != nom:  # la fila muestra el nombre corto (sin el paréntesis, que no cabía): aquí va completo
		cuerpo.add_child(Tema.etiqueta(nom, 12, Tema.TEXTO, false, 600))
	cuerpo.add_child(Tema.etiqueta(Idioma.t("A cargo: %s") % Idioma.t(String(i["cabeza"])), 11, Tema.TEXTO_SUAVE))  # en la fila se corta si es larga
	var jefe := motor.mod.autoridades.jefe_de(String(i["id"]))
	var cr := motor.mod.nom.cara(String(i["id"]))  # §IN: quien nombraste
	if not cr.is_empty():
		cuerpo.add_child(Tema.etiqueta(Idioma.t("Nombrado por ti: %s") % String(cr["nombre"]), 11, Tema.ORO))
	if not jefe.is_empty() and (cr.is_empty() or String(i["id"]) == "cortesuprema"):
		cuerpo.add_child(Tema.etiqueta(Idioma.t("Hoy: %s") % String(jefe["nombre"]), 11, Tema.TEXTO))
	var base := String(i["capitulo"]) if i["capitulo"] != null else String(i["ley"]) if i["ley"] != null else ""
	if base != "":
		cuerpo.add_child(Tema.etiqueta(Idioma.t(base), 10, Tema.TEXTO_SUAVE))
	cuerpo.add_child(Tema.etiqueta(Idioma.t("Cómo se nombra: %s") % Idioma.t(String(i["como_se_nombra"])), 11, Tema.TEXTO_SUAVE))
	for f in i["funciones"]:
		cuerpo.add_child(Tema.etiqueta("· %s" % Idioma.t(String(f)), 12, Tema.TEXTO))
	for r in inst.reformas_de(String(i["id"])):
		if bool(r["vigente"]):
			cuerpo.add_child(Tema.etiqueta(Idioma.t("Vigente: %s") % Idioma.t(String(r["nombre"])), 12, Tema.bien(), false, 600))
			if r.has("regla_texto"):  # §R8: la regla del juego que cambió
				cuerpo.add_child(Tema.etiqueta(Idioma.t(String(r["regla_texto"])), 11, Tema.TEXTO_SUAVE))
			continue
		var b := Tema.boton(Idioma.t("%s\n%s · %s\nSenado %d %% · Cámara %d %% · %s") % [Idioma.t(String(r["nombre"])), Idioma.t(String(r["descripcion"])), Idioma.t(String(TIPOS.get(r["tipo_ley"], r["tipo_ley"]))), roundi(100.0 * float(r["prob_senado"])), roundi(100.0 * float(r["prob_camara"])), PanelRedes.texto_efectos(r["efectos"])] + ("\n" + Idioma.t(String(r["regla_texto"])) if r.has("regla_texto") else ""), FilasUI.HONDO, Tema.TEXTO, 12, 84)
		b.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		b.set_meta("reforma", String(r["id"]))
		b.disabled = not bool(inst.verificar(String(r["id"]))["ok"])
		b.pressed.connect(func() -> void:
			var res := inst.proponer(String(r["id"]))
			Feedback.sonar("decision")
			if al_cambiar.is_valid():
				al_cambiar.call(texto_voto(res))
			rearmar.call())
		cuerpo.add_child(b)
	var t := FilasUI.tarjeta(cuerpo)
	t.set_meta("ficha", String(i["id"]))
	return t
