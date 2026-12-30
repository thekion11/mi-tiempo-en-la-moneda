class_name PanelInscripcion
extends RefCounted
## Inscripción de candidaturas parlamentarias de la etapa previa (docs/DECISIONES.md §DZ; sim/etapa_previa.gd). Va al comienzo de la
## pestaña «Congreso» mientras dura la etapa previa: una fila por región con sus candidaturas (mujeres y hombres), el tope legal, la
## estimación de escaños con la aprobación de hoy y el cabeza de lista; la cuota de género nacional y el cierre del Servel. Ronda 12
## (R12-candidatos): plan recomendado de un toque y listas delegadas en la secretaría general. Solo presentación: todo pasa por motor.mod.


static func _nombres(motor: MotorTurno) -> Dictionary:
	var n := {}
	for r in motor.regiones.catalogo:
		n[String(r["id"])] = NombreRegion.largo(String(r["nombre"]))
	return n


static func texto_cuota(c: Dictionary, tope: float) -> String:
	## «Cuota de género: 20 mujeres y 18 hombres (53 % el sexo mayoritario; tope 60 %) · cumple».
	if int(c["total"]) == 0:
		return Idioma.t("Aún no inscribes candidaturas.")
	var mayor := 100.0 * float(maxi(int(c["mujeres"]), int(c["hombres"]))) / float(c["total"])
	return Idioma.t("Cuota de género: %d M y %d H, mayoría %s (tope %s) · %s") % [int(c["mujeres"]), int(c["hombres"]),
		Tema.pct(mayor), Tema.pct(100.0 * tope), Idioma.t("cumple") if bool(c["ok"]) else Idioma.t("NO CUMPLE: si cierra así, el Servel rechaza todas tus candidaturas")]


static func texto_proyeccion(p: Dictionary) -> String:
	## «4 escaños · tu lista ~23 % → ~1 electo · a 2,1 pts del escaño 2» (estimación de ListasParlamentarias.proyectar).
	var e := int(p["electos"])
	if bool(p["hipotetica"]):
		return Idioma.t("%d escaños · sin lista: 0 electos (con lista completa ~%d)") % [int(p["escanos"]), e]
	var base := Idioma.t("%d escaños · tu lista ~%s → ~%s") % [int(p["escanos"]), Tema.pct(float(p["voto_lista"])), Tema.cuantos(e, Idioma.t("electo"), Idioma.t("electos"))]
	if float(p["falta"]) >= 0.0:
		base += Idioma.t(" · a %s pts del escaño %d") % [Tema.dec(float(p["falta"])), e + 1]
	elif bool(p["tope_candidatos"]):
		base += Idioma.t(" · el escaño %d pide más candidatos") % (e + 1)
	elif e >= int(p["escanos"]):
		base += Idioma.t(" · todos los escaños")
	if e > 0 and float(p["margen"]) >= 0.0:
		base += Idioma.t(" · margen %s pts") % Tema.dec(float(p["margen"]))
	if int(p["senadores"]) > 0:
		base += Idioma.t(" · Senado ~%d de %d") % [int(p["electos_senado"]), int(p["senadores"])]
	return base


static func _boton_ancho(texto: String, fondo: Color, tinta: Color, ancho: float) -> Button:
	var b := Tema.boton(texto, fondo, tinta, 12, 44)
	Ajustes.fijar_ancho(b, ancho)  # R2-interfaz: crece con la letra grande
	return b


static func _boton_ancho_doble(texto: String, nombre: String) -> Button:
	var b := Tema.boton(texto, FilasUI.HONDO, Tema.TEXTO, 12, 48)
	b.name = nombre
	b.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	return b


static func _cabecera(motor: MotorTurno, v: Dictionary, col: VBoxContainer, aviso: Callable) -> void:
	## Plan recomendado, listas completas y delegación en la secretaría general (o retomar el control).
	var pv := motor.mod.previa
	if not bool(v["abierta"]):
		if bool(v["delegada"]):
			col.add_child(Tema.etiqueta(Idioma.t("La secretaría general armó tus listas."), 11, Tema.TEXTO_SUAVE))
		return
	if bool(v["delegada"]):
		var pen := Tema.dec(pv.penalizacion_delegada())
		col.add_child(Tema.etiqueta(Idioma.t("La secretaría general arma y mantiene tus listas de diputados y senadores cada semana hasta el cierre. Menos control: cada lista pierde %s pts de voto (una secretaría con titular lo alivia).") % pen, 11, Tema.TEXTO_SUAVE))
		var ret := Tema.boton(Idioma.t("Retomar el control de las listas"), FilasUI.HONDO, Tema.TEXTO, 13, 48)
		ret.name = "RetomarListas"
		ret.pressed.connect(func() -> void: aviso.call(pv.listas("retomar"), Idioma.t("Retomaste el control de las listas.")))
		col.add_child(ret)
		return
	var plan := Tema.boton(Idioma.t("Plan recomendado: listas y cabezas de lista"), Tema.ORO, Tema.TINTA, 13, 48)
	plan.name = "PlanRecomendado"
	plan.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	plan.pressed.connect(func() -> void:
		var r := pv.listas("plan")
		aviso.call(r, Idioma.t("Plan aplicado: %s, %s y %s.") % [Tema.cuantos(int(r.get("listas", 0)), Idioma.t("lista nueva"), Idioma.t("listas nuevas")),
			Tema.cuantos(int(r.get("rostros", 0)), Idioma.t("rostro nacional"), Idioma.t("rostros nacionales")), Tema.cuantos(int(r.get("locales", 0)), Idioma.t("figura local"), Idioma.t("figuras locales"))]))
	col.add_child(plan)
	var fila := HBoxContainer.new()
	fila.add_theme_constant_override("separation", 6)
	if not (v["sin_inscribir"] as Array).is_empty():
		var todas := _boton_ancho_doble(Idioma.t("Listas completas en %s") % Tema.cuantos((v["sin_inscribir"] as Array).size(), Idioma.t("región más"), Idioma.t("regiones más")), "InscribirTodas")
		todas.pressed.connect(func() -> void:
			var n := pv.inscribir_todas()
			aviso.call({"ok": true}, Idioma.t("Inscribiste %s, con mitad de mujeres y mitad de hombres.") % Tema.cuantos(n, Idioma.t("lista completa"), Idioma.t("listas completas"))))
		fila.add_child(todas)
	var dele := _boton_ancho_doble(Idioma.t("Delegar en la secretaría general"), "DelegarListas")
	dele.pressed.connect(func() -> void: aviso.call(pv.listas("delegar"), Idioma.t("La secretaría general se hace cargo de tus listas hasta el cierre.")))
	fila.add_child(dele)
	col.add_child(fila)


static func _fila_region(motor: MotorTurno, p: Dictionary, nombre: String, editar: bool, aviso: Callable) -> Control:
	var pv := motor.mod.previa
	var po := motor.mod.partido
	var id := String(p["region"])
	var l := pv.lista(id)
	var mu := int(l.get("m", 0))
	var ho := int(l.get("h", 0))
	var tope := pv.cupo_max(id)
	var bloque := FilasUI.col(2)
	bloque.name = "Region_" + id
	var fila := HBoxContainer.new()
	fila.add_theme_constant_override("separation", 6)
	var info := VBoxContainer.new()
	info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	info.add_theme_constant_override("separation", 0)
	var detalle := Idioma.t("sin lista") if mu + ho == 0 else "%d M · %d H" % [mu, ho]
	var fig := po.figura(id) if po.activa() else ""
	if fig != "":
		detalle += " · " + String(po.cfg()["figuras"][fig]["nombre"])
	for et in [Tema.etiqueta_corta(nombre, 13, Tema.TEXTO, true), Tema.etiqueta_corta(Idioma.t("%s · tope %d") % [detalle, tope], 11, Tema.TEXTO_SUAVE if mu + ho > 0 else Tema.mal())]:
		et.clip_text = true  # nombres largos («Metropolitana de Santiago») se cortan con puntos suspensivos y no ensanchan el panel
		et.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		info.add_child(et)
	fila.add_child(info)
	if editar:
		for par in [["+M", mu + 1, ho, Idioma.t("Sumaste una candidata")], ["+H", mu, ho + 1, Idioma.t("Sumaste un candidato")]]:
			var b := _boton_ancho(String(par[0]), FilasUI.HONDO, Tema.TEXTO, 46)
			b.disabled = mu + ho >= tope
			b.pressed.connect(func() -> void: aviso.call(pv.inscribir(id, int(par[1]), int(par[2])), Idioma.t("%s en %s.") % [String(par[3]), nombre]))
			fila.add_child(b)
		var completa := mu + ho == 0
		var bl := _boton_ancho(Idioma.t("Completa") if completa else Idioma.t("Retirar"), Tema.ORO if completa else FilasUI.HONDO, Tema.TINTA if completa else Tema.TEXTO, 76)
		var lc := pv.lista_completa(id)
		bl.pressed.connect(func() -> void:
			if completa:
				aviso.call(pv.inscribir(id, int(lc["m"]), int(lc["h"])), Idioma.t("Lista completa en %s.") % nombre)
			else:
				aviso.call(pv.inscribir(id, 0, 0), Idioma.t("Retiraste la lista de %s.") % nombre))
		fila.add_child(bl)
	bloque.add_child(fila)
	var pr := Tema.etiqueta(texto_proyeccion(p), 11, Tema.ORO if float(p["falta"]) >= 0.0 and not bool(p["hipotetica"]) else Tema.TEXTO_SUAVE)
	pr.name = "Proyeccion"
	bloque.add_child(pr)
	if editar and mu + ho > 0 and po.activa():
		bloque.add_child(_cabeza(motor, id, nombre, fig, aviso))
	return bloque


static func _cabeza(motor: MotorTurno, id: String, nombre: String, actual: String, aviso: Callable) -> Control:
	## Cabeza de lista de la región desde la misma fila (§EB): figura local, rostro nacional (con tope y costo de capital) o dirigente.
	var po := motor.mod.partido
	var figs: Dictionary = po.cfg()["figuras"]
	var fila := HBoxContainer.new()
	fila.name = "Figura_" + id
	fila.add_theme_constant_override("separation", 4)
	var et := Tema.etiqueta_corta(Idioma.t("Cabeza de lista"), 11, Tema.TEXTO_SUAVE)
	et.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	et.clip_text = true
	et.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	fila.add_child(et)
	for par in [["local", Idioma.t("Local")], ["nacional", Idioma.t("Rostro")], ["dirigente", Idioma.t("Dirig.")]]:
		var tipo := String(par[0])
		var b := _boton_ancho(String(par[1]), Tema.ORO if actual == tipo else FilasUI.HONDO, Tema.TINTA if actual == tipo else Tema.TEXTO, 64)
		b.disabled = actual == tipo
		b.pressed.connect(func() -> void: aviso.call(po.actuar("figura", id, tipo), Idioma.t("%s encabeza la lista de %s.") % [String(figs[tipo]["nombre"]), nombre]))
		fila.add_child(b)
	return fila


static func crear(motor: MotorTurno, al_cambiar: Callable) -> Control:
	var pv := motor.mod.previa
	var v := pv.vista()
	var col := FilasUI.col(8)
	col.name = "PanelInscripcion"
	var aviso := func(r: Dictionary, hecho: String) -> void:
		Feedback.sonar("decision")
		if al_cambiar.is_valid():
			al_cambiar.call(hecho if bool(r.get("ok", false)) else Razones.texto(r))
	col.add_child(FilasUI.titulo("Candidaturas parlamentarias"))
	var cierre := Idioma.t("La inscripción cierra el 18 de agosto (semana %d de %d de la etapa previa).") % [int(v["ultima_inscripcion"]), int(v["semanas"])]
	if pv.corta():  # 27-dic: antes de una campaña que no es la primera, la etapa previa es corta y sin las fechas de 2025
		cierre = Idioma.t("Tu partido dejó inscritas listas completas; puedes cambiarlas hasta que cierre la inscripción, al terminar la semana %d de %d de la etapa previa.") % [int(v["ultima_inscripcion"]), int(v["semanas"])]
	if not bool(v["abierta"]):
		var sin := (v["sin_inscribir"] as Array).size()
		var total := pv.regiones().size()
		var estado := Idioma.t(" Tus listas quedaron inscritas.")  # revisión 0.10.0: antes lo decía también sin ninguna lista inscrita
		if bool(v["rechazada"]):
			estado = Idioma.t(" El Servel rechazó tus candidaturas por no cumplir la cuota de género: tu partido no tendrá escaños propios.")
		elif total > 0 and sin >= total:
			estado = Idioma.t(" No quedó ninguna lista inscrita: tu partido no tendrá escaños propios.")
		elif sin > 0:
			estado = Idioma.t(" Quedaron inscritas tus listas en %d de %d regiones; en las demás no tendrás escaños propios.") % [total - sin, total]
		cierre = Idioma.t("La inscripción ya cerró.") + estado
	col.add_child(Tema.etiqueta(Idioma.t("%s Por región puedes inscribir hasta los escaños a elegir más uno por distrito (Ley 18.700). Una región sin candidatos no te da escaños propios; una lista completa suma algo de voto.") % cierre, 11, Tema.TEXTO_SUAVE))
	if bool(v["rige_cuota"]):  # 29-dic: en una elección anterior a la Ley 20.840 (cuota_desde_anio) no hay cuota de género que mostrar
		var cuota := Tema.etiqueta(texto_cuota(v["cuota"], float(pv.cfg()["cuota_max_sexo"])), 12, Tema.TEXTO if bool(v["cuota"]["ok"]) else Tema.mal())
		cuota.name = "Cuota"
		col.add_child(cuota)
	_cabecera(motor, v, col, aviso)
	var editar := bool(v["abierta"]) and not bool(v["delegada"])
	var nombres := _nombres(motor)
	var filas := FilasUI.col(10)
	filas.name = "Regiones"
	filas.add_child(Tema.etiqueta(Idioma.t("Ordenadas por dónde más rinde trabajar, con la aprobación regional de hoy:"), 11, Tema.TEXTO_SUAVE))
	for p in ListasParlamentarias.proyectar(motor):
		filas.add_child(_fila_region(motor, p, String(nombres.get(String(p["region"]), p["region"])), editar, aviso))
	col.add_child(FilasUI.tarjeta(filas))
	col.add_child(FilasUI.nota(Idioma.t("Estimación ilustrativa: sin el choque de la elección ni el voto por distrito. Rostros nacionales: hasta %d, cuestan capital.") % int(motor.mod.partido.cfg().get("max_rostros_nacionales", 0))))
	col.add_child(FilasUI.nota("Las cartas que juegues en la etapa previa preparan la lista de la región que elijas en el mapa (sin promesa de campaña): suben su voto hasta un tope y su aprobación, que se diluye cada semana si no sigues trabajando (ilustrativo)."))
	return col
