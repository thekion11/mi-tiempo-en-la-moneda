class_name PanelVitrina
extends RefCounted
## Gestión › «Vitrina»: lo que pusiste en deporte, ciencia y cultura en este gobierno y lo que ya dejó (dueño, 23-dic-2026: «la inversion
## de deporte, ciencias y cultura debe notarse»; docs/VITRINA.md). Una tarjeta por área: su nivel con el tramo (y el nivel con que partió el
## gobierno marcado en la barra), lo invertido (cartas, decisiones con plata, obras inauguradas y caja usada, y el nivel que dejaron el encargo
## de su ministro, la Ley de Presupuestos y la Hoja de ruta), lo que dejó en su índice
## social (desde el inicio del mandato, más lo que todavía viene en camino por el rezago), los logros de sus temporadas y los últimos hitos.
## En horizontal, las tres tarjetas van en tres columnas. Solo presentación: lee MotorVitrina.vista y MotorIndices.resumen_mandato.

const FONDO := Color("#14405F")


static func crear(motor: MotorTurno, capa: Control) -> Control:
	var col := FilasUI.col(10)
	col.name = "PanelVitrina"
	var v := motor.mod.vitrina.vista()
	if (v["areas"] as Array).is_empty():
		col.add_child(FilasUI.vacio(Idioma.t("Esta partida no trae la vitrina de deporte, ciencia y cultura.")))
		return FilasUI.scroll(col)
	var intro := FilasUI.nota(Idioma.t("Lo que pones en deporte, ciencia y cultura tarda en verse: el nivel de cada área sube con sus cartas, obras y decisiones, y se olvida si no lo mantienes; su índice se mueve meses después."))
	intro.name = "IntroVitrina"
	col.add_child(intro)
	if bool(v["epoca"]):
		var ne := FilasUI.nota(Idioma.t("Gobierno de época: no hay temporadas ni índices de hoy; solo se ve lo invertido y el nivel de cada área."))
		ne.name = "NotaEpocaVitrina"
		col.add_child(ne)
	var filas := {}
	var r := motor.mod.indices.resumen_mandato()
	for f in r.get("filas", []):
		filas[String(f["id"])] = f
	var cuerpo: Container = GridContainer.new() if Disposicion.activa() else FilasUI.col(10)
	if cuerpo is GridContainer:
		(cuerpo as GridContainer).columns = 3
		cuerpo.add_theme_constant_override("h_separation", 12)
		cuerpo.add_theme_constant_override("v_separation", 12)
	for a in v["areas"]:
		cuerpo.add_child(_tarjeta(motor, capa, a, filas.get(String(a["indice"]), {}), bool(v["epoca"])))
	col.add_child(cuerpo)
	col.add_child(FilasUI.nota(Idioma.t("Cifras del juego. La cifra real de Chile de cada índice, con su fuente, está en Indicadores.")))
	var sc := FilasUI.scroll(col)
	sc.name = "ListaVitrina"
	return sc


static func _tarjeta(motor: MotorTurno, capa: Control, a: Dictionary, fila: Dictionary, epoca: bool) -> Control:
	var caja := PanelContainer.new()
	caja.name = "Area_" + String(a["id"])
	caja.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var est := Tema.caja(FONDO, 14)
	for lado in ["left", "right"]:
		est.set("content_margin_" + lado, 14.0)
	est.content_margin_top = 10.0
	est.content_margin_bottom = 12.0
	caja.add_theme_stylebox_override("panel", est)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 6)
	caja.add_child(v)
	var cab := HBoxContainer.new()
	var nom := Tema.etiqueta_corta(Idioma.t(String(a["nombre"])).to_upper(), 13, Tema.ORO, true)
	nom.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	cab.add_child(nom)
	var tramo := Tema.etiqueta_corta(Idioma.t(String(a["tramo"])), 12, Tema.TEXTO, true)
	tramo.name = "Tramo"
	cab.add_child(tramo)
	v.add_child(cab)
	v.add_child(_barra(float(a["nivel"]), float(a["inicio"])))
	var dn := float(a["nivel"]) - float(a["inicio"])
	v.add_child(Tema.etiqueta(Idioma.t("Nivel %d de 100 (%s desde que asumiste).") % [roundi(float(a["nivel"])), ("+%d" % roundi(dn)) if dn >= 0.5 else ("%d" % roundi(dn)) if dn <= -0.5 else Idioma.t("igual")], 12, Tema.TEXTO_SUAVE))
	v.add_child(_titulo(Idioma.t("Lo que pusiste")))
	var inv := Tema.etiqueta(Idioma.t("%s, %s y %s. Caja usada: %s.") % [Tema.cuantos(int(a["cartas"]), "carta", "cartas"),
			Tema.cuantos(int(a["dec"]), "decisión con plata", "decisiones con plata"), Tema.cuantos(int(a["obras"]), "obra inaugurada", "obras inauguradas"),
			Idioma.t("%s puntos") % PanelIndicadores._num(float(a["inv"]), 1)], 12, Tema.TEXTO)
	inv.name = "Invertido"
	v.add_child(inv)
	var ot := float(a.get("otros", 0.0))
	if absf(ot) >= 0.5:  # entrada 4: encargo del ministro, Ley de Presupuestos y Hoja de ruta
		var lo := Tema.etiqueta(Idioma.t("Encargos de su ministro, Ley de Presupuestos y Hoja de ruta: %s de nivel.") % ("%+d" % roundi(ot)), 12, Tema.TEXTO_SUAVE)
		lo.name = "OtrasVias"
		v.add_child(lo)
	v.add_child(_titulo(Idioma.t("Lo que dejó")))
	if epoca or fila.is_empty():
		v.add_child(Tema.etiqueta(Idioma.t("En este gobierno no se mide su índice."), 12, Tema.TEXTO_SUAVE))
	else:
		var h := HBoxContainer.new()
		h.name = "Indice"
		h.add_theme_constant_override("separation", 6)
		var n := Tema.etiqueta(Idioma.t(String(fila["nombre"])), 12, Tema.TEXTO)
		n.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		h.add_child(n)
		h.add_child(Tema.etiqueta_corta("%s → %s" % [PanelIndicadores._num(float(fila["inicio"]), int(fila["decimales"])), PanelIndicadores._num(float(fila["fin"]), int(fila["decimales"]))], 12, Tema.TEXTO_SUAVE))
		h.add_child(Tema.etiqueta_corta(PanelIndicadores._cambio(fila), 12, PanelIndicadores._color(fila), true))
		v.add_child(h)
		var cam := float(a["en_camino"])
		if absf(cam) >= pow(10.0, -int(fila["decimales"])) * 0.5:
			var e := Tema.etiqueta(Idioma.t("Viene más en camino: %s que todavía no llegan por el rezago.") % ("+" + PanelIndicadores._num(cam, int(fila["decimales"])) if cam > 0.0 else PanelIndicadores._num(cam, int(fila["decimales"]))), 12, Tema.TEXTO_SUAVE)
			e.name = "EnCamino"
			v.add_child(e)
		var ver := Tema.boton_secundario(Idioma.t("Ver el índice") + "  ›", Tema.CREMA, 44)
		ver.name = "VerIndice"
		ver.pressed.connect(func() -> void: PanelIndicadores.abrir_ficha(capa, motor, fila))
		v.add_child(ver)
	if String(a["id"]) == "deporte" and not motor.mod.sede.sede_tipos().is_empty():
		v.add_child(_sede(motor, capa))
	var lg := Tema.etiqueta(Idioma.t("%s en este gobierno: %d.") % [Idioma.t(String(a["logros_nombre"])), int(a["logros"])], 12, Tema.TEXTO, true)
	lg.name = "Logros"
	v.add_child(lg)
	v.add_child(_hitos(motor, a["hitos"], epoca))
	return caja


static func _hitos(motor: MotorTurno, hs: Array, epoca: bool) -> Control:
	## Las últimas temporadas e hitos del área (se rearma al postular a una sede).
	var caja := FilasUI.col(6)
	caja.name = "Hitos"
	if hs.is_empty():
		caja.add_child(Tema.etiqueta(Idioma.t("Todavía no hay temporadas en este gobierno.") if not epoca else Idioma.t("Sin temporadas en un gobierno de época."), 12, Tema.TEXTO_SUAVE))
	for h in hs.slice(maxi(0, hs.size() - 3)):
		var tx := motor.mod.vitrina.texto_hito(h)
		var tit := Idioma.t(String(tx.get("titulo", "")))
		if tx.has("nombre"):
			tit = tit % Idioma.t(String(tx["nombre"]))
		var l := Tema.etiqueta(Idioma.t("Semana %d") % int(h["s"]) + " · " + tit, 12, Tema.TEXTO)
		l.name = "Hito"
		caja.add_child(l)
	return caja


static func _rehacer_hitos(motor: MotorTurno, v: Node) -> void:
	var viejo := v.get_node_or_null("Hitos") if v != null else null
	if viejo == null:
		return
	for a in motor.mod.vitrina.vista()["areas"]:
		if String(a["id"]) == "deporte":
			var nuevo := _hitos(motor, a["hitos"], false)
			v.add_child(nuevo)
			v.move_child(nuevo, viejo.get_index())
			viejo.free()


static func _sede(motor: MotorTurno, capa: Control) -> Control:
	## Ser sede: en qué está la candidatura y el botón para abrir la carpeta (HojaSede) cuando se puede postular.
	var caja := VBoxContainer.new()
	caja.name = "Sede"
	caja.add_theme_constant_override("separation", 4)
	caja.add_child(_titulo(Idioma.t("Ser sede")))
	var estado := Tema.etiqueta(_texto_sede(motor), 12, Tema.TEXTO_SUAVE)
	estado.name = "EstadoSede"
	estado.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	caja.add_child(estado)
	var b := Tema.boton_secundario(Idioma.t("Postular a ser sede") + "  ›", Tema.CREMA, 44)
	b.name = "PostularSede"
	b.disabled = not bool(motor.mod.sede.puede_postular()["ok"])
	b.pressed.connect(func() -> void:
		if capa != null:
			capa.add_child(HojaSede.crear(motor, func() -> void:
				estado.text = _texto_sede(motor)
				b.disabled = not bool(motor.mod.sede.puede_postular()["ok"])
				_rehacer_hitos(motor, caja.get_parent()))))
	caja.add_child(b)
	return caja


static func _texto_sede(motor: MotorTurno) -> String:
	## Una línea sobre la candidatura: en curso, ganada, en espera o libre.
	var vit := motor.mod.sede
	var u := vit.sede_en_curso()
	if not u.is_empty():
		var de := Idioma.t(String(motor.catalogo_leyes["vitrina"]["sede"]["tipos"][String(u["tipo"])]["de"]))
		var falta := int(u["res"]) - motor.eventos.semana_abs()
		if falta > 0:
			return Idioma.t("Postulaste a la sede %s. La comisión decide en %s.") % [de, Tema.cuantos(falta, "semana", "semanas")]
		return Idioma.t("Chile es sede %s.") % de
	var pp := vit.puede_postular()
	match String(pp["razon"]):
		"sede_epoca":
			return Idioma.t("En un gobierno de época no se postula a ser sede.")
		"sede_en_curso":
			return Idioma.t("Ya hay una candidatura en marcha.")
		"sede_ya_ganada":
			return Idioma.t("Ya ganaste una sede en este gobierno: una por mandato.")
		"sede_tarde":
			return Idioma.t("Ya no alcanza: la comisión decidiría después de que termine tu mandato.")
		"sede_espera":
			return Idioma.t("Puedes volver a postular en %s.") % Tema.cuantos(int(pp["semanas"]), "semana", "semanas")
		"sede_no_gobierno":
			return Idioma.t("Se postula desde el gobierno.")
	return Idioma.t("Puedes postular a traer unos juegos: eliges cuáles y armas la carpeta.")


static func _titulo(t: String) -> Label:
	return Tema.etiqueta_corta(t, 11, Tema.ORO, false, 600)


static func _barra(nivel: float, inicio: float) -> Control:
	## Barra del nivel (0 a 100) con una marca donde estaba al asumir el gobierno.
	var c := Control.new()
	c.name = "BarraNivel"
	c.custom_minimum_size = Vector2(0, 12)
	c.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	c.draw.connect(func() -> void:
		var w := c.size.x
		c.draw_rect(Rect2(0, 2, w, 8), Color(Tema.TEXTO, 0.12))
		c.draw_rect(Rect2(0, 2, w * clampf(nivel / 100.0, 0.0, 1.0), 8), Tema.bien() if nivel >= inicio else Tema.mal())
		var x := w * clampf(inicio / 100.0, 0.0, 1.0)
		c.draw_line(Vector2(x, 0), Vector2(x, 12), Tema.TEXTO, 2.0))
	return c
