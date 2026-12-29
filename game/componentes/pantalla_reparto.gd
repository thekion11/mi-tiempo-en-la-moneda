class_name PantallaReparto
extends RefCounted
## Reparto de la Ley de Presupuestos por ministerio (idea 2 del dueño, 15-dic-2026: «el presupuesto anual repartido entre ministerios, con
## efecto en el ánimo de los ministros y las regiones»). Pantalla propia que se abre con el aviso de la Ley de Presupuestos, desde la tarjeta de
## Hacienda o desde el Despacho. Arriba, el marco fiscal de la orientación y cuánto llevas repartido (barra contra el 100 %: sobre el marco
## cuesta caja, bajo él la ahorra). Una fila por partida con la cara del ministro a cargo, su porcentaje y su monto en US$, el reparto entre
## sus ministerios, la diferencia con la ley real de 2026 (en una época, con su base: BasePresupuesto) y lo que dirá el ministro; «−» y «+» mueven solo esa partida. Debajo, la demanda de
## la semana con su cara (Ceder o Mantener), el despacho probable con el aviso de recorte del Congreso (Art. 67 CPR) y «Pedir la votación».
## Votada la ley, muestra el resultado: recortes, ministros contentos o molestos y gobernadores que reaccionan. Solo presentación: llama a
## motor.mod.debate_lp y motor.mod.ley_presupuestos; lo que pasa lo deciden ellos.

const MODOS := [["recomendado", "Con las recomendaciones de los ministros"], ["automatico", "Relleno automático según la orientación"], ["manual", "A mano, desde la ley 2026"]]
static var _orientacion := "neutro"  # orientación marcada antes de ingresar el proyecto (solo interfaz)


static func abrir(desde: Node, motor: MotorTurno, al_cambio: Callable = Callable()) -> Control:
	## Abre la pantalla encima de la pantalla del día (o de la raíz) y la devuelve. `al_cambio` se llama al cerrarla.
	var p: Node = desde
	while p != null and not (p is PantallaDia):
		p = p.get_parent()
	var vista := crear(motor)
	if al_cambio.is_valid():
		vista.tree_exited.connect(al_cambio)
	if p != null:
		(p as PantallaDia)._capa.add_child(vista)
	elif desde != null and desde.is_inside_tree():
		desde.get_tree().root.add_child(vista)
	return vista


static func marco_musd(leyes: Dictionary, orientacion: String) -> float:
	## Gasto total del año en millones de US$ según la orientación (marco fiscal, ilustrativo).
	var uf: Dictionary = leyes["unidad_fiscal"]
	var g: Dictionary = leyes["ley_presupuestos"]["debate"].get("marco", {}).get("gasto_pib_pct", {})
	var pct := float(g.get(orientacion, leyes["ley_presupuestos"]["gasto_total_pib_pct"]))
	return pct / float(uf["pib_pct_por_punto"]) * float(uf["musd_por_punto"])


static func ministro_de(motor: MotorTurno, partida: Dictionary) -> String:
	## Id del ministro a cargo de la partida (el titular del primer ministerio con titular); "" si no hay.
	for mi in partida.get("ministerios_peso", {}):
		var mid := motor.gabinete.de_ministerio(String(mi))
		if mid != "":
			return mid
	return ""


static func cara(id: String, nombre: String, rol: String = "") -> PersonajePixel:
	## Cabeza de pixel art de 48 px con el ánimo del personaje en la partida.
	var p := PersonajePixel.new()
	p.name = "Cara"
	p.encuadre = "cara"
	p.escala = 2
	p.id = id
	p.nombre = nombre
	p.rol = rol
	p.animado = false
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	p.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	p.emocion_de_estado()
	return p


static func crear(motor: MotorTurno) -> Control:
	var capa := ColorRect.new()
	capa.name = "PantallaReparto"
	capa.color = Tema.OCEANO
	capa.set_anchors_preset(Control.PRESET_FULL_RECT)
	capa.mouse_filter = Control.MOUSE_FILTER_STOP
	Tapa.cubrir(capa)
	var col := VBoxContainer.new()
	col.set_anchors_preset(Control.PRESET_FULL_RECT)
	col.offset_left = Disposicion.lado(14.0, 760.0)
	col.offset_right = -Disposicion.lado(14.0, 760.0)
	col.offset_top = Tema.margen_superior() + 8.0
	col.offset_bottom = -10.0
	col.add_theme_constant_override("separation", 6)
	capa.add_child(col)
	var cab := HBoxContainer.new()
	var tit := VBoxContainer.new()
	tit.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tit.add_theme_constant_override("separation", -2)
	tit.add_child(Tema.etiqueta_corta(Idioma.t("GOBIERNO › HACIENDA"), 10, Tema.TEXTO_SUAVE, false, 700))
	var titulo := Tema.etiqueta_corta(Idioma.t("Ley de Presupuestos"), FilasUI.TAM_TITULO_PANTALLA, Tema.TEXTO, true)
	titulo.name = "TituloReparto"
	tit.add_child(titulo)
	cab.add_child(tit)
	var volver := Tema.boton_secundario(Idioma.t("Volver"), Tema.CREMA, 44)
	volver.name = "BotonVolverReparto"
	volver.pressed.connect(capa.queue_free)
	cab.add_child(volver)
	col.add_child(cab)
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	var cuerpo := VBoxContainer.new()
	cuerpo.name = "CuerpoReparto"
	cuerpo.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	cuerpo.add_theme_constant_override("separation", 8)
	scroll.add_child(cuerpo)
	col.add_child(scroll)
	# La función de repintar vive en un metadato de la capa (un nodo, no un RefCounted): antes se guardaba en un diccionario que ella misma
	# capturaba, y ese ciclo dejaba en memoria el motor entero al cerrar la pantalla (revisión del 29-dic). Al liberar la capa se va con ella.
	var pintar := func(aviso: String) -> void:
		for h in cuerpo.get_children():
			cuerpo.remove_child(h)
			h.queue_free()
		_pintar(cuerpo, titulo, motor, capa.get_meta(&"pintar"), aviso)
	capa.set_meta(&"pintar", pintar)
	pintar.call("")
	return capa


static func _pintar(cuerpo: VBoxContainer, titulo: Label, motor: MotorTurno, pintar: Callable, aviso: String) -> void:
	var lp := motor.mod.ley_presupuestos
	var v := lp.ventana()
	var dlp := motor.mod.debate_lp
	if aviso != "":
		var av := Tema.etiqueta(aviso, 12, Tema.ORO, false, 700)
		av.name = "AvisoReparto"
		cuerpo.add_child(av)
	if not bool(v["abierta"]) or motor.estado.etapa != "gobierno":
		titulo.text = Idioma.t("Ley de Presupuestos")
		var ult := _ultimo_votado(motor)
		if ult >= 0:
			_resultado(cuerpo, motor, ult)
		else:
			cuerpo.add_child(Plegable.con_fuente("El proyecto se ingresa cada año desde la semana del 30 de septiembre y el Congreso tiene 60 días para despacharlo (Art. 67 CPR)."))  # R2: cita en «Fuente»
		_pie(cuerpo, motor)
		return
	var anio := int(v["anio"])
	titulo.text = Idioma.t("Ley de Presupuestos %d") % (anio + 1)
	var semanas := int(v["semanas_restantes"])
	var plazo := Idioma.t("Queda 1 semana de plazo") if semanas == 1 else Idioma.t("Quedan %d semanas de plazo") % semanas
	if bool(v["presentada"]) and dlp.actual().is_empty():
		_resultado(cuerpo, motor, anio)
	elif not dlp.actual().is_empty():
		cuerpo.add_child(Tema.etiqueta(Idioma.t("%s: en la última el Congreso vota solo. Sube o baja cada partida; el total se compara con el marco fiscal.") % plazo, 11, Tema.TEXTO_SUAVE))
		_marco(cuerpo, motor, dlp.actual())
		for id in motor.catalogo_leyes["ley_presupuestos"]["debate"]["orden"]:
			cuerpo.add_child(_fila(motor, String(id), dlp.actual(), pintar))
		_demanda(cuerpo, motor, pintar)
		_votacion(cuerpo, motor, pintar)
	else:
		cuerpo.add_child(Tema.etiqueta(Idioma.t("%s. Elige la orientación del gasto del próximo año y cómo partir el reparto; luego lo ajustas partida por partida.") % plazo, 11, Tema.TEXTO_SUAVE))
		_ingreso(cuerpo, motor, pintar)
	_pie(cuerpo, motor)


static func _pie(cuerpo: VBoxContainer, motor: MotorTurno) -> void:
	cuerpo.add_child(FilasUI.nota(BasePresupuesto.nota_bases(motor)))  # en una época no cita la ley 2026 (BasePresupuesto)


static func _ingreso(cuerpo: VBoxContainer, motor: MotorTurno, pintar: Callable) -> void:
	## Antes de ingresar: orientación (con su marco) y modo de partida.
	var leyes := motor.catalogo_leyes
	var fila := HBoxContainer.new()
	fila.add_theme_constant_override("separation", 6)
	for o: Dictionary in motor.mod.ley_presupuestos.opciones():
		var id := String(o["id"])
		var activo := id == _orientacion
		var b := Tema.boton("%s\n%s" % [Idioma.t(String(o["nombre"])), ResumenPresupuesto.musd(marco_musd(leyes, id))], Tema.ORO if activo else Tema.PANEL, Tema.TINTA if activo else Tema.TEXTO, 12, 56)
		b.name = "Orientacion_" + id
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.pressed.connect(func() -> void:
			_orientacion = id
			pintar.call(""))
		fila.add_child(b)
	cuerpo.add_child(fila)
	for o: Dictionary in motor.mod.ley_presupuestos.opciones():
		if String(o["id"]) == _orientacion:
			cuerpo.add_child(Tema.etiqueta(Idioma.t("%s Aprobación probable en el Congreso: %s.") % [Idioma.t(String(o["texto"])), Tema.pct(minf(float(o["prob_senado"]), float(o["prob_camara"])) * 100.0)], 11, Tema.TEXTO_SUAVE))
	cuerpo.add_child(Tema.etiqueta(Idioma.t("¿Cómo partes el reparto?"), 14, Tema.TEXTO, true))
	for md in MODOS:
		var modo := String(md[0])
		var b := Tema.boton(BasePresupuesto.modo_manual(motor) if modo == "manual" else String(md[1]), Tema.PANEL.lightened(0.12), Tema.ORO, 13, 48)
		b.name = "Ingresar_" + modo
		b.pressed.connect(func() -> void:
			var r := motor.mod.debate_lp.decidir("abrir", _orientacion, modo)
			if bool(r.get("ok", false)):
				_orientacion = "neutro"
			pintar.call(Razones.texto(r) if not bool(r.get("ok", false)) else Idioma.t("Proyecto ingresado al Congreso: ajusta las partidas y responde el debate.")))
		cuerpo.add_child(b)


static func _marco(cuerpo: VBoxContainer, motor: MotorTurno, r: Dictionary) -> void:
	## Tarjeta del marco fiscal: total repartido contra el 100 % de la orientación.
	var leyes := motor.catalogo_leyes
	var mc: Dictionary = leyes["ley_presupuestos"]["debate"]["marco"]
	var orient := String(r["orientacion"])
	var total := DebatePresupuestos.total(r["reparto"])
	var marco := marco_musd(leyes, orient)
	var v := FilasUI.col(4)
	var nombre_o := Idioma.t(String(leyes["ley_presupuestos"]["orientaciones"][orient]["nombre"])).to_lower()
	v.add_child(Tema.etiqueta_corta(Idioma.t("Marco fiscal %s: %s") % [nombre_o, ResumenPresupuesto.musd(marco)], 13, Tema.TEXTO, true))
	var barra := FilasUI.chip_barra(minf(100.0, float(total) / float(100 + int(mc["margen_sobre"])) * 100.0), Tema.ORO if total <= 100 else Tema.mal())
	barra.name = "BarraMarco"
	barra.custom_minimum_size.y = 12
	v.add_child(barra)
	var lt := Tema.etiqueta(Idioma.t("Repartido: %d %% del marco · %s") % [total, ResumenPresupuesto.musd(marco * float(total) / 100.0)], 12, Tema.ORO if total <= 100 else Tema.mal(), false, 700)
	lt.name = "TotalReparto"
	v.add_child(lt)
	var dif := total - 100
	var fx := float(mc["fiscal_por_punto"]) * float(absi(dif))
	var txt := Idioma.t("Justo en el marco: Hacienda está tranquila.")
	if dif > 0:
		txt = Idioma.t("Te pasas %d puntos: al votarse costará %s de caja, Hacienda lo anotará y el Congreso lo mirará con más recelo.") % [dif, Tema.dec(fx, 0)]
	elif dif < 0:
		txt = Idioma.t("Quedan %d puntos sin repartir: al votarse ahorras %s de caja.") % [-dif, Tema.dec(fx, 0)]
	v.add_child(Tema.etiqueta(txt, 11, Tema.TEXTO_SUAVE))
	cuerpo.add_child(FilasUI.tarjeta(v, Tema.PANEL, Tema.ORO if dif <= 0 else Tema.mal()))


static func _fila(motor: MotorTurno, id: String, r: Dictionary, pintar: Callable) -> Control:
	## Una partida: cara del ministro, porcentaje y monto, reparto entre ministerios, diferencia con 2026, reacción esperada y «−» / «+».
	var leyes := motor.catalogo_leyes
	var c: Dictionary = leyes["ley_presupuestos"]["debate"]
	var p: Dictionary = c["partidas"][id]
	var pct := int(r["reparto"][id])
	var base := int(p["base"])
	var dl := pct - base
	var monto := marco_musd(leyes, String(r["orientacion"])) * float(pct) / 100.0
	var h := HBoxContainer.new()
	h.name = "Partida_" + id
	h.add_theme_constant_override("separation", 8)
	var mid := ministro_de(motor, p)
	var alias := String(motor.catalogo_ministros.get(mid, {}).get("alias", "")) if mid != "" else ""
	h.add_child(cara(mid, alias, "ministro" if mid != "" else "hacienda"))
	var v := FilasUI.col(1)
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var cab := Tema.etiqueta("%s · %d %%%s" % [Idioma.t(String(p["nombre"])), pct, "" if dl == 0 else " (%s%d)" % ["+" if dl > 0 else "−", absi(dl)]], 13, Tema.TEXTO, false, 700)
	cab.name = "Encabezado"
	v.add_child(cab)
	v.add_child(Tema.etiqueta(ResumenPresupuesto.musd(monto) + " · " + _ministerios(motor, p, monto), 10, Tema.TEXTO_SUAVE))
	var tope := float(maxi(base, pct) + 6)
	var bar := FilasUI.chip_barra(float(pct) / tope * 100.0, Tema.bien() if dl > 0 else (Tema.mal() if dl < 0 else Tema.TEXTO_SUAVE))
	bar.custom_minimum_size.y = 6
	v.add_child(bar)
	var umbral := int(c["consecuencias"]["umbral_puntos"])
	var quien := alias if alias != "" else Idioma.t("El ministerio")
	var dice := BasePresupuesto.sin_cambios(motor, quien)
	if dl >= umbral:
		dice = Idioma.t("%s lo agradecerá y su sector mejorará durante el año.") % quien
	elif dl <= -umbral:
		dice = Idioma.t("%s resentirá el recorte y las regiones lo notarán.") % quien
	var ld := Tema.etiqueta(dice, 10, Tema.bien() if dl >= umbral else (Tema.mal() if dl <= -umbral else Tema.TEXTO_SUAVE))
	ld.name = "Reaccion"
	v.add_child(ld)
	h.add_child(v)
	for s in [["-", "−", Idioma.t("Menos")], ["+", "+", Idioma.t("Mas")]]:
		var b := Tema.boton(String(s[1]), Tema.PANEL.lightened(0.14), Tema.TEXTO, 18, 44)
		b.name = String(s[2])
		Ajustes.fijar_ancho(b, 44.0)
		b.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		var signo := String(s[0])
		b.pressed.connect(func() -> void:
			var res: Dictionary = motor.mod.debate_lp.decidir("ajustar", id, signo)
			pintar.call(Razones.texto(res) if not bool(res.get("ok", false)) else ""))
		h.add_child(b)
	return FilasUI.tarjeta(h, Tema.PANEL)


static func _ministerios(motor: MotorTurno, p: Dictionary, monto: float) -> String:
	## «Trabajo US$15.600 M, Vivienda US$6.200 M y 1 más»: el monto de la partida repartido como en la ley real.
	var pesos: Dictionary = p.get("ministerios_peso", {})
	if pesos.size() <= 1:
		return Idioma.t("todo en un ministerio")
	var suma := 0.0
	for k in pesos:
		suma += float(pesos[k])
	var partes: Array[String] = []
	var n := 0
	for k in pesos:
		n += 1
		if n > 2:
			break
		var nombre := Idioma.t(String(motor.catalogo_ministros.get(motor.gabinete.de_ministerio(String(k)), {}).get("cartera", String(k)))).replace("Ministerio de ", "").replace("Ministerio del ", "").replace("Ministry of the ", "").replace("Ministry of ", "").replace("Ministry ", "")
		partes.append("%s %s" % [nombre, ResumenPresupuesto.musd(monto * float(pesos[k]) / suma)])
	var resto := pesos.size() - partes.size()
	return ", ".join(partes) + (Idioma.t(" y %d más") % resto if resto > 0 else "")


static func _demanda(cuerpo: VBoxContainer, motor: MotorTurno, pintar: Callable) -> void:
	## Demanda de la semana del debate con la cara de quien la hace.
	var dlp := motor.mod.debate_lp
	var d := dlp.demanda_pendiente()
	if d.is_empty():
		cuerpo.add_child(Tema.etiqueta(Idioma.t("Ya respondiste la demanda de esta semana: la próxima llega en la siguiente."), 11, Tema.TEXTO_SUAVE))
		return
	var v := FilasUI.col(6)
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 8)
	var partida: Dictionary = motor.catalogo_leyes["ley_presupuestos"]["debate"]["partidas"][String(d["partida"])]
	var mid := ministro_de(motor, partida) if String(d["id"]) == "ministro" else ""
	var rol := "ministro" if mid != "" else ("oposicion" if String(d["id"]) == "oposicion" else "congreso")
	h.add_child(cara(mid, String(motor.catalogo_ministros.get(mid, {}).get("alias", Elenco.de(rol).get("nombre", ""))) if mid != "" else String(Elenco.de(rol).get("nombre", "")), rol))
	var t := FilasUI.col(2)
	t.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	t.add_child(Tema.etiqueta(Idioma.t("Prensa: «%s»") % Idioma.t(String(d["titular"])), 10, Tema.TEXTO_SUAVE))
	t.add_child(Tema.etiqueta(Idioma.t(String(d["texto"])), 12, Tema.TEXTO))
	h.add_child(t)
	v.add_child(h)
	var fila := HBoxContainer.new()
	fila.add_theme_constant_override("separation", 6)
	for acc in [["ceder", Idioma.t("Ceder")], ["mantener", Idioma.t("Mantener")]]:
		var b := Tema.boton(String(acc[1]), Tema.PANEL.lightened(0.12), Tema.TEXTO, 13, 48)
		b.name = "Demanda_" + String(acc[0])
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var ac := String(acc[0])
		b.pressed.connect(func() -> void:
			var r := dlp.decidir(ac)
			pintar.call(Razones.texto(r) if not bool(r.get("ok", false)) else (Idioma.t("Cediste ante la demanda.") if ac == "ceder" else Idioma.t("Mantuviste tu proyecto."))))
		fila.add_child(b)
	v.add_child(fila)
	cuerpo.add_child(FilasUI.tarjeta(v, Tema.PANEL.lightened(0.05)))


static func _votacion(cuerpo: VBoxContainer, motor: MotorTurno, pintar: Callable) -> void:
	var dlp := motor.mod.debate_lp
	var c: Dictionary = motor.catalogo_leyes["ley_presupuestos"]["debate"]
	var prob := dlp.prob_aprobacion()
	cuerpo.add_child(Tema.etiqueta_corta(Idioma.t("Despacho probable: %s") % Tema.pct(prob * 100.0), 13, Tema.TEXTO, true))
	var rec := dlp.recortes_congreso(dlp.actual(), prob)
	if not rec.is_empty():
		var n := 0
		for k in rec:
			n += int(rec[k])
		var l := Tema.etiqueta(Idioma.t("Con este apoyo, la comisión mixta recortaría %d puntos de lo que más subiste: el Congreso solo puede reducir gastos (Art. 67 CPR).") % n, 11, Tema.mal())
		l.name = "AvisoRecorte"
		cuerpo.add_child(l)
	elif prob < float(c["congreso_recorte"]["umbral_prob"]):
		cuerpo.add_child(Tema.etiqueta(BasePresupuesto.sin_subidas(motor), 11, Tema.TEXTO_SUAVE))
	var bv := Tema.boton(Idioma.t("Pedir la votación"), Tema.ORO, Tema.TINTA, 15, 52)
	bv.name = "PedirVotacion"
	bv.pressed.connect(func() -> void:
		var res := dlp.decidir("votar")
		pintar.call(Razones.texto(res) if not bool(res.get("ok", false)) else Idioma.t("Ley de Presupuestos %d: %s.") % [int(res["anio"]) + 1, Idioma.t("despachada") if bool(res["aprobada"]) else Idioma.t("rechazada, rige la del Ejecutivo con costo de capital")]))
	cuerpo.add_child(bv)


static func _ultimo_votado(motor: MotorTurno) -> int:
	var mejor := -1
	for k in motor.estado.extra.get("lpd", {"anios": {}})["anios"]:
		if bool(motor.mod.debate_lp.registro(int(str(k))).get("votada", false)):
			mejor = maxi(mejor, int(str(k)))
	return mejor


static func _resultado(cuerpo: VBoxContainer, motor: MotorTurno, anio: int) -> void:
	## Resultado de la ley votada: despacho, recortes del Congreso, ministros y gobernadores que reaccionaron.
	var r := motor.mod.debate_lp.registro(anio)
	var lr := motor.mod.ley_presupuestos.registro(anio)
	var v := FilasUI.col(6)
	v.name = "ResultadoReparto"
	v.add_child(Tema.etiqueta_corta(Idioma.t("Ley de Presupuestos %d") % (anio + 1), 15, Tema.TEXTO, true))
	v.add_child(Tema.etiqueta(Idioma.t("Despachada por el Congreso.") if bool(lr.get("aprobada", false)) else Idioma.t("El Congreso no la despachó: rige el proyecto del Ejecutivo, con costo de capital."), 12, Tema.ORO))
	var c: Dictionary = motor.catalogo_leyes["ley_presupuestos"]["debate"]
	var rec: Dictionary = r.get("recortes", {})
	for k in rec:
		v.add_child(Tema.etiqueta(Idioma.t("La comisión mixta recortó %d puntos a %s (Art. 67 CPR).") % [int(rec[k]), Idioma.t(String(c["partidas"][k]["nombre"])).to_lower()], 11, Tema.mal()))
	var ex := int(r.get("exceso", 0))
	if ex != 0:
		v.add_child(Tema.etiqueta((Idioma.t("Quedó %d puntos sobre el marco fiscal.") if ex > 0 else Idioma.t("Quedó %d puntos bajo el marco fiscal: ahorro para la caja.")) % absi(ex), 11, Tema.TEXTO_SUAVE))
	var cons := _consecuencias(motor, anio)
	var ms: Dictionary = cons.get("ministros", {})
	for mid in ms:
		var h := HBoxContainer.new()
		h.add_theme_constant_override("separation", 8)
		var alias := String(motor.catalogo_ministros.get(String(mid), {}).get("alias", String(mid)))
		h.add_child(cara(String(mid), alias, "ministro"))
		var lm := Tema.etiqueta((Idioma.t("%s: agradece %d puntos más para su partida.") if int(ms[mid]) > 0 else Idioma.t("%s: reclama por %d puntos menos para su partida.")) % [alias, absi(int(ms[mid]))], 11, Tema.bien() if int(ms[mid]) > 0 else Tema.mal())
		lm.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		h.add_child(lm)
		v.add_child(h)
	var gs: Dictionary = cons.get("gobernadores", {})
	var arriba := 0
	var abajo := 0
	for g in gs:
		if float(gs[g]) > 0.0:
			arriba += 1
		elif float(gs[g]) < 0.0:
			abajo += 1
	if arriba + abajo > 0:
		v.add_child(Tema.etiqueta(Idioma.t("Gobernadores: %d mejoran su relación con el gobierno y %d la empeoran por el reparto.") % [arriba, abajo], 11, Tema.TEXTO_SUAVE))
	cuerpo.add_child(FilasUI.tarjeta(v, Tema.PANEL, Tema.ORO))


static func _consecuencias(motor: MotorTurno, anio: int) -> Dictionary:
	var reg := motor.estado.registro_acciones
	for i in range(reg.size() - 1, -1, -1):
		var a: Dictionary = reg[i]
		if String(a["tipo"]) == "presupuesto_consecuencias" and int(a["detalle"]["anio"]) == anio:
			return a["detalle"]
	return {}
