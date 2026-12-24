class_name PanelCargos
extends RefCounted
## Organigrama y cargos del partido (docs/DECISIONES.md §ER y §R12-estructura; sim/partido_estructura.gd y sim/partido_personal.gd): en la semana del
## partido el jugador ve el árbol de cargos (quién depende de quién), crea o suprime los cargos opcionales, cambia la jefatura de cada uno
## y contrata a cada persona comparando currículums lado a lado (CurriculumCargo). Después de esa semana queda a la vista, con lo que el
## organigrama hace cada semana y los escándalos. Solo presentación: todo pasa por motor.mod.partido y motor.mod.personal.

static var _abierto := ""  # cargo con los currículums desplegados: «» = el primer cargo vacante, «-» = ninguno


static func crear(motor: MotorTurno, al_cambiar: Callable) -> Control:
	var po := motor.mod.partido
	var pe := motor.mod.personal
	var col := FilasUI.col(6)
	col.name = "PanelCargos"
	var puestos: Dictionary = po.cfg().get("cargos", {}).get("puestos", {})
	if not po.activa() or puestos.is_empty() or not motor.mod.previa.semana_partido():
		return col
	var abierta := motor.mod.previa.es_semana_partido()
	var org: Dictionary = po.cfg()["cargos"].get("organigrama", {})
	col.add_child(FilasUI.titulo("Organigrama del partido"))
	if abierta:
		col.add_child(Tema.etiqueta(Idioma.t("Solo esta semana: arma la estructura y contrata mirando el currículum. En su oficio una persona rinde x%s y en una fortaleza x%s. Un cargo con su jefatura vacante rinde la mitad y resta cohesión; una jefatura con más de %d cargos directos también.") % [Tema.dec(float(po.cfg()["cargos"].get("multiplicador_oficio", 1.0)), 1), Tema.dec(float(po.cfg()["cargos"].get("multiplicador_fortaleza", 1.0)), 1), int(org.get("tramo_max", 3))], 12, Tema.TEXTO_SUAVE))
	else:
		col.add_child(Tema.etiqueta("La estructura se armó en la semana del partido; rinde cada semana hasta la elección parlamentaria.", 12, Tema.TEXTO_SUAVE))
	col.add_child(_semanal(pe.efecto_semanal()))
	col.add_child(FilasUI.nota("Cifras ilustrativas"))  # #196
	var arbol := pe.vista()
	var abre := _abierto
	if abre == "" and abierta:
		for n in arbol:
			if (n["ocupan"] as Array).size() < int(puestos[n["puesto"]].get("cupos", 1)):
				abre = String(n["puesto"])
				break
	var hacer := func(accion: String, puesto: String, jefatura: String, hecho: String) -> void:
		var r := pe.actuar(accion, puesto, jefatura)
		Feedback.sonar("decision")
		if al_cambiar.is_valid():
			al_cambiar.call(hecho if bool(r.get("ok", false)) else Razones.texto(r))
	col.add_child(_mapa(motor, arbol))
	for n in arbol:
		col.add_child(_nodo(motor, n, abierta, abre, hacer, al_cambiar))
	if abierta and not pe.opcionales().is_empty():
		col.add_child(Tema.etiqueta("Cargos que puedes crear:", 12, Tema.TEXTO))
		for k in pe.opcionales():
			var p: Dictionary = puestos[k]
			var b := Tema.boton(Idioma.t("Crear: %s · %s") % [Idioma.t(String(p["nombre"])), Idioma.t(String(p["detalle"]))], FilasUI.HONDO, Tema.TEXTO, 12, 48)
			b.name = "Crear_" + k
			b.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			b.pressed.connect(func() -> void:
				_abierto = k
				hacer.call("crear", k, "", Idioma.t("Creaste la %s.") % Idioma.t(String(p["nombre"])).to_lower()))
			col.add_child(b)
	return col


static func _mapa(motor: MotorTurno, arbol: Array[Dictionary]) -> Control:
	## Vista de un golpe: el árbol entero en filas cortas (cargo y quién lo ocupa), con la sangría de su nivel.
	var puestos: Dictionary = motor.mod.partido.cfg()["cargos"]["puestos"]
	var figs := motor.mod.partido.figuras_partido()
	var filas := FilasUI.col(2)
	filas.name = "Mapa"
	for n in arbol:
		var quien: Array[String] = []
		for id in n["ocupan"]:
			quien.append(String(figs.get(String(id), {}).get("nombre", id)))
		var fila := HBoxContainer.new()
		var sangria := Control.new()
		sangria.custom_minimum_size.x = 16.0 * int(n["nivel"])
		fila.add_child(sangria)
		var aviso := bool(n["sobre_tramo"]) or (bool(n["sin_jefatura"]) and not quien.is_empty())
		var et := Tema.etiqueta("%s: %s" % [Idioma.t(String(puestos[n["puesto"]]["nombre"])), ", ".join(quien) if not quien.is_empty() else Idioma.t("vacante")], 11, FilasUI.ROJO_TEXTO if aviso else (Tema.TEXTO if not quien.is_empty() else Tema.TEXTO_SUAVE), int(n["nivel"]) == 0)
		et.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		fila.add_child(et)
		filas.add_child(fila)
	return FilasUI.tarjeta(filas, FilasUI.HONDO)


static func _semanal(ef: Dictionary) -> Label:
	var partes: Array[String] = []
	if float(ef["aprobacion"]) != 0.0:
		partes.append(Idioma.t("aprobación %s") % Tema.dec_signo(float(ef["aprobacion"]), 2))
	if float(ef["militantes"]) != 0.0:
		partes.append(Idioma.t("militancia %s") % Tema.dec_signo(float(ef["militantes"]), 0))
	if float(ef["cohesion"]) != 0.0:
		partes.append(Idioma.t("cohesión %s") % Tema.dec_signo(float(ef["cohesion"]), 2))
	var l := Tema.etiqueta((Idioma.t("Cada semana el organigrama da: %s.") % ", ".join(partes)) if not partes.is_empty() else Idioma.t("Cada semana el organigrama da: nada todavía (contrata para que rinda)."), 12, Tema.ORO if not partes.is_empty() else Tema.TEXTO_SUAVE, false, 600)
	l.name = "EfectoSemanal"
	return l


static func _nodo(motor: MotorTurno, n: Dictionary, abierta: bool, abre: String, hacer: Callable, al_cambiar: Callable) -> Control:
	var po := motor.mod.partido
	var pe := motor.mod.personal
	var puesto := String(n["puesto"])
	var puestos: Dictionary = po.cfg()["cargos"]["puestos"]
	var p: Dictionary = puestos[puesto]
	var figs := po.figuras_partido()
	var ocupan: Array = n["ocupan"]
	var tarjeta := FilasUI.col(4)
	tarjeta.name = "Cargo_" + puesto
	tarjeta.add_child(Tema.etiqueta(Idioma.t(String(p["nombre"])), 13, Tema.TEXTO, true))
	tarjeta.add_child(Tema.etiqueta(Idioma.t(String(p["detalle"])), 11, Tema.TEXTO_SUAVE))
	if String(n["jefe"]) != "":
		tarjeta.add_child(Tema.etiqueta(Idioma.t("Depende de: %s") % Idioma.t(String(puestos[n["jefe"]]["nombre"])), 11, Tema.TEXTO_SUAVE))
	for id in ocupan:
		var fid := String(id)
		var txt := Idioma.t("Ocupa: %s · rinde x%s · riesgo %s") % [String(figs.get(fid, {}).get("nombre", fid)), Tema.dec(pe.rinde(puesto, fid), 1), Idioma.t(pe.nivel_riesgo(fid))]
		tarjeta.add_child(FichaPersonaje.con_figura("partido:" + fid, Tema.etiqueta(txt, 11, Tema.ORO), 1))
		if pe.escandalo(fid) >= 0:
			tarjeta.add_child(Tema.etiqueta(Idioma.t("Escándalo: %s salió en la prensa (menos aprobación y cohesión).") % String(figs.get(fid, {}).get("nombre", fid)), 11, FilasUI.ROJO_TEXTO, false, 600))
	var vacantes := int(p.get("cupos", 1)) - ocupan.size()
	if vacantes > 0:
		tarjeta.add_child(Tema.etiqueta(Idioma.t("Vacante") if vacantes == 1 else Idioma.t("%d vacantes") % vacantes, 11, Tema.TEXTO_SUAVE))
	if bool(n["sin_jefatura"]) and not ocupan.is_empty():
		tarjeta.add_child(Tema.etiqueta("Su jefatura está vacante: rinde la mitad y resta cohesión.", 11, FilasUI.ROJO_TEXTO))
	if bool(n["sobre_tramo"]):
		tarjeta.add_child(Tema.etiqueta(Idioma.t("%d cargos directos: demasiados frentes, resta cohesión.") % int(n["directos"]), 11, FilasUI.ROJO_TEXTO))
	if abierta:
		_acciones(motor, tarjeta, n, abre, vacantes, hacer, al_cambiar)
	var caja := MarginContainer.new()
	caja.add_theme_constant_override("margin_left", 14 * mini(int(n["nivel"]), 3))
	caja.add_child(FilasUI.tarjeta(tarjeta, Tema.PANEL, Tema.ORO.darkened(0.35) if int(n["nivel"]) == 0 else Color(0, 0, 0, 0)))
	if not (abierta and abre == puesto and vacantes > 0):
		return caja
	var bloque := FilasUI.col(6)  # los currículums van a lo ancho, sin sangría: dos tarjetas enteras en el teléfono
	bloque.add_child(caja)
	bloque.add_child(CurriculumCargo.crear(motor, puesto, al_cambiar))
	return bloque


static func _acciones(motor: MotorTurno, tarjeta: VBoxContainer, n: Dictionary, abre: String, vacantes: int, hacer: Callable, al_cambiar: Callable) -> void:
	var pe := motor.mod.personal
	var puesto := String(n["puesto"])
	var puestos: Dictionary = motor.mod.partido.cfg()["cargos"]["puestos"]
	var nombre := Idioma.t(String(puestos[puesto]["nombre"])).to_lower()
	var acciones := HFlowContainer.new()
	acciones.add_theme_constant_override("h_separation", 6)
	acciones.add_theme_constant_override("v_separation", 6)
	if vacantes > 0:
		var ver := Tema.boton(Idioma.t("Ocultar currículums") if abre == puesto else Idioma.t("Currículums (%d)") % pe.candidatos(puesto).size(), FilasUI.HONDO, Tema.TEXTO, 12, 44)
		ver.name = "VerCV_" + puesto
		ver.pressed.connect(func() -> void:
			_abierto = "-" if abre == puesto else puesto
			if al_cambiar.is_valid():
				al_cambiar.call(""))
		acciones.add_child(ver)
	var ops := pe.opciones_jefe(puesto)
	if ops.size() > 1:
		var sig := ops[(ops.find(String(n["jefe"])) + 1) % ops.size()]
		var dep := Tema.boton(Idioma.t("Mover bajo: %s") % Idioma.t(String(puestos[sig]["nombre"])), FilasUI.HONDO, Tema.TEXTO, 12, 44)
		dep.name = "Depende_" + puesto
		dep.pressed.connect(func() -> void: hacer.call("depende", puesto, sig, Idioma.t("La %s ahora depende de la %s.") % [nombre, Idioma.t(String(puestos[sig]["nombre"])).to_lower()]))
		acciones.add_child(dep)
	if bool(pe.verificar("suprimir", puesto)["ok"]):
		var sup := Tema.boton(Idioma.t("Suprimir"), FilasUI.HONDO, FilasUI.ROJO_TEXTO, 12, 44)
		sup.name = "Suprimir_" + puesto
		sup.pressed.connect(func() -> void: hacer.call("suprimir", puesto, "", Idioma.t("Suprimiste la %s.") % nombre))
		acciones.add_child(sup)
	if acciones.get_child_count() > 0:
		tarjeta.add_child(acciones)
