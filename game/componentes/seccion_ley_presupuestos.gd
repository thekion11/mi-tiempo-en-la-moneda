class_name SeccionLeyPresupuestos
extends RefCounted
## Ley de Presupuestos anual en la hoja «Hacienda» de Gestión (antes pestaña «Fondos») (docs/DISENO_SISTEMAS_V3.md §G, paso V3-02; autorizado por el usuario el
## 4-dic-2026). Muestra el plazo del Art. 67 CPR y, mientras está abierto, las 3 orientaciones con su efecto en la unidad fiscal ilustrativa.
## Con V3-26 y V3-27 el proyecto se ingresa con un modo de reparto (recomendaciones, automático o manual) y se debate semana a semana
## (motor.mod.debate_lp): partidas con «+» y «−», la demanda de la semana con Ceder o Mantener y «Pedir la votación».
## Solo lee y llama a motor.mod.ley_presupuestos y motor.mod.debate_lp.

static var _elegida := "neutro"  # orientación marcada antes de ingresar el proyecto (solo interfaz)
const MODOS := [["recomendado", "Ingresar con las recomendaciones"], ["automatico", "Ingresar con relleno automático"], ["manual", "Ingresar y repartir a mano"]]


static func crear(motor: MotorTurno, avisar: Callable, al_cambio: Callable) -> Control:
	var lp := motor.mod.ley_presupuestos
	var leyes := motor.catalogo_leyes
	var v := lp.ventana()
	var col := FilasUI.col(6)
	col.name = "LeyPresupuestos"
	if not bool(v["abierta"]):
		col.add_child(Tema.etiqueta("Ley de Presupuestos", 15, Tema.TEXTO, true))
		col.add_child(Plegable.con_fuente("El proyecto se presenta cada año desde la semana del 30 de septiembre, con 60 días para que el Congreso lo despache (Art. 67 CPR).", 11))  # R2: cita en «Fuente»
		return FilasUI.tarjeta(col, Tema.PANEL, Color(0, 0, 0, 0))
	var anio := int(v["anio"])
	col.add_child(Tema.etiqueta(Idioma.t("Ley de Presupuestos %d") % (anio + 1), 15, Tema.TEXTO, true))
	if bool(v["presentada"]):
		var r := lp.registro(anio)
		var nombre := String(leyes["ley_presupuestos"]["orientaciones"][String(r["orientacion"])]["nombre"])
		col.add_child(Tema.etiqueta(Idioma.t("Orientación %s. %s") % [nombre.to_lower(), Idioma.t("Despachada por el Congreso.") if bool(r["aprobada"]) else Idioma.t("El Congreso no la despachó: rige el proyecto del Ejecutivo, con costo de capital.")], 12, Tema.ORO))
		return FilasUI.tarjeta(col, Tema.PANEL, Color(0, 0, 0, 0))
	var br := Tema.boton(Idioma.t("Abrir el reparto por ministerio"), Tema.ORO, Tema.TINTA, 14, 48)
	br.name = "AbrirReparto"
	br.pressed.connect(func() -> void: PantallaReparto.abrir(br, motor, al_cambio))
	col.add_child(br)
	if not motor.mod.debate_lp.actual().is_empty():
		SeccionDebatePresupuestos.llenar(col, motor, avisar, al_cambio, int(v["semanas_restantes"]))
		return FilasUI.tarjeta(col, Tema.PANEL, Tema.ORO)
	col.add_child(Tema.etiqueta(Idioma.t("Elige la orientación del gasto del próximo año y cómo repartirlo por partidas. %s de plazo; si el Congreso la rechaza rige igual, pero cuesta capital.") % (Idioma.t("Queda 1 semana") if int(v["semanas_restantes"]) == 1 else Idioma.t("Quedan %d semanas") % int(v["semanas_restantes"])), 11, Tema.TEXTO_SUAVE))
	for o: Dictionary in lp.opciones():
		var fis := 0.0
		for ef in o["efectos"]:
			if String(ef["ind"]) == "fiscal":
				fis += float(ef["delta"])
		var detalle := Idioma.t("%s\n%s · aprobación probable %s") % [String(o["texto"]), texto_fiscal(leyes, fis) if fis != 0.0 else Idioma.t("sin cambio fiscal"), Tema.pct(minf(float(o["prob_senado"]), float(o["prob_camara"])) * 100.0)]
		var b := Tema.boton("%s%s\n%s" % ["» " if String(o["id"]) == _elegida else "", String(o["nombre"]), detalle], Tema.PANEL.lightened(0.2 if String(o["id"]) == _elegida else 0.08), Tema.TEXTO, 12, 72)
		b.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		b.name = "Orientacion_" + String(o["id"])
		var id := String(o["id"])
		b.pressed.connect(func() -> void:
			_elegida = id
			al_cambio.call())
		col.add_child(b)
	for md in MODOS:
		var bm := Tema.boton(String(md[1]), Tema.PANEL.lightened(0.12), Tema.ORO, 13, 48)
		bm.name = "Modo_" + String(md[0])
		var modo := String(md[0])
		bm.pressed.connect(func() -> void:
			var r := motor.mod.debate_lp.decidir("abrir", _elegida, modo)
			if bool(r.get("ok", false)):
				_elegida = "neutro"
			avisar.call(Razones.texto(r) if not bool(r.get("ok", false)) else Idioma.t("Proyecto ingresado al Congreso: empieza el debate presupuestario."))
			al_cambio.call())
		col.add_child(bm)
	var bd := Tema.boton("Presentar sin debate (votación inmediata)", Tema.PANEL.lightened(0.04), Tema.TEXTO_SUAVE, 12, 48)
	bd.name = "SinDebate"
	bd.pressed.connect(func() -> void:
		var r := lp.presentar(_elegida)
		if not bool(r.get("ok", false)):
			avisar.call(Razones.texto(r))
			return
		_elegida = "neutro"
		avisar.call(Idioma.t("Ley de Presupuestos %d: %s.") % [int(r["anio"]) + 1, Idioma.t("despachada") if bool(r["aprobada"]) else Idioma.t("rechazada, rige la del Ejecutivo con costo de capital")])
		al_cambio.call())
	col.add_child(bd)
	col.add_child(FilasUI.nota(Idioma.t(UnidadFiscal.rotulo(leyes)).capitalize()))
	return FilasUI.tarjeta(col, Tema.PANEL, Tema.ORO)


static func texto_fiscal(leyes: Dictionary, puntos: float) -> String:
	## UnidadFiscal.texto (sim/, en español) en el idioma activo: en inglés, «−3 fiscal ≈ US$990 M (0.3 % of GDP; illustrative figure)».
	if Idioma.actual == "es":
		return UnidadFiscal.texto(leyes, puntos)
	var musd := roundi(absf(UnidadFiscal.a_musd(leyes, puntos)))
	var miles := str(musd)
	var i := miles.length() - 3
	while i > 0:
		miles = miles.insert(i, ",")
		i -= 3
	var pct := ("%.2f" % absf(UnidadFiscal.a_pct_pib(leyes, puntos))).rstrip("0").rstrip(".")
	var signo := "−" if puntos < 0.0 else ("+" if puntos > 0.0 else "")
	var pts := ("%.1f" % absf(puntos)).trim_suffix(".0")
	return Idioma.t("%s%s de fiscal ≈ US$%s M (%s %% del PIB; %s)") % [signo, pts, miles, pct, Idioma.t(UnidadFiscal.rotulo(leyes))]
