class_name PanelSillasTC
extends RefCounted
## Las diez sillas del Tribunal Constitucional a la vista (§IN paso 2; art. 92): quién designa cada una, cuáles te son favorables, cuánto
## pesan en tus requerimientos y cuándo se renuevan; si te toca designar una, las dos opciones. Debajo, el decreto que la Contraloría
## está revisando, si hay. Vive en la pestaña de instituciones. Solo presentación: todo lo decide SillasTC (y TomaRazon).

const COLUMNAS := 5
const COLUMNAS_VERTICAL := 3  # 27-dic-2026: en el teléfono 5 columnas medían 443 px (más en inglés) y ensanchaban la pestaña Congreso
const LADO := Vector2(62, 46)


static func crear(motor: MotorTurno, al_cambiar: Callable, rearmar: Callable) -> Control:
	var nom := motor.mod.nom
	var col := FilasUI.col(6)
	col.name = "PanelSillasTC"
	if not SillasTC.activo(motor, nom):
		return col
	var c := SillasTC.cfg(motor)
	col.add_child(Tema.etiqueta_corta(Idioma.t("TRIBUNAL CONSTITUCIONAL: LAS DIEZ SILLAS"), 10, Tema.ORO, true))
	var ss := SillasTC.sillas(motor, nom)
	var fav := ss.filter(func(x: Dictionary) -> bool: return bool(x["favorable"])).size()
	var ap := SillasTC.aporte(motor, nom)
	var l := Tema.etiqueta(Idioma.t("%d de %d te son favorables. Ante un requerimiento, el Tribunal falla a tu favor %s.") % [fav, ss.size(), Idioma.t("igual que siempre") if is_zero_approx(ap)
		else (Idioma.t("un %d %% más seguido") % roundi(100.0 * ap) if ap > 0.0 else Idioma.t("un %d %% menos seguido") % roundi(-100.0 * ap))], 11, Tema.TEXTO_SUAVE)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	col.add_child(l)
	var g := GridContainer.new()
	g.name = "SillasTC"
	g.columns = COLUMNAS if Disposicion.activa() else COLUMNAS_VERTICAL
	g.add_theme_constant_override("h_separation", 6)
	g.add_theme_constant_override("v_separation", 6)
	var nombres: Dictionary = c["textos"]["origenes"]
	for x in ss:
		var caja := PanelContainer.new()
		caja.custom_minimum_size = LADO
		caja.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var f := bool(x["favorable"])
		caja.add_theme_stylebox_override("panel", Tema.caja(FilasUI.HONDO, 8, Tema.bien() if f else Tema.TEXTO_SUAVE, 2))
		var v := FilasUI.col(0)
		for t in [Tema.etiqueta_corta(Idioma.t("Favorable") if f else Idioma.t("No favorable"), 10, Tema.bien() if f else Tema.TEXTO_SUAVE, true),
				Tema.etiqueta_corta(Idioma.t({"presidente": "Presidente", "congreso": "Congreso", "suprema": "Suprema"}.get(String(x["origen"]), String(x["origen"]))), 10, Tema.TEXTO)]:
			if not Disposicion.activa():  # solo en el teléfono la caja no crece con un texto largo; en horizontal cabe entero («Supreme Court»)
				(t as Label).clip_text = true
				(t as Label).text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
			v.add_child(t)
		if int(x["renueva"]) > 0:
			v.add_child(Tema.etiqueta_corta(Idioma.t("Sem. %d") % int(x["renueva"]), 10, Tema.ORO))
		caja.add_child(v)
		caja.tooltip_text = Idioma.t(String(nombres.get(String(x["origen"]), "")))
		g.add_child(caja)
	col.add_child(g)
	var p := SillasTC.pendiente(motor, nom)
	if not p.is_empty():
		var t := Tema.etiqueta(Idioma.t("Te toca designar una silla (sin Senado). Quedan %s.") % Tema.cuantos(int(p["quedan"]), "semana", "semanas"), 12, Tema.ORO)
		t.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		col.add_child(t)
		for o in c["opciones_presidente"]:
			var op := String(o["id"])
			var b := Tema.boton(Idioma.t("%s\n%s · %s") % [Idioma.t(String(o["titulo"])), Idioma.t(String(o["detalle"])), PanelRedes.texto_efectos(o["efectos"])], FilasUI.HONDO, Tema.TEXTO, 12, 60)
			b.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			b.set_meta("silla_tc", op)
			b.disabled = not bool(SillasTC.verificar(motor, nom, op)["ok"])
			b.pressed.connect(func() -> void:
				var r := SillasTC.designar(motor, nom, op)
				Feedback.sonar("decision")
				if al_cambiar.is_valid():
					al_cambiar.call(Idioma.t("Designaste la silla del Tribunal Constitucional.") if bool(r.get("ok", false)) else Razones.texto(r))
				rearmar.call())
			col.add_child(b)
	var d := TomaRazon.pendiente(nom)
	if not d.is_empty():
		var tx := Idioma.t("La Contraloría revisa tu decreto «%s»: responde arriba, en «Te toca responder».") % Idioma.t(String(motor._cartas_por_id.get(String(d["carta"]), {}).get("titulo", d["carta"])))
		if String(d["fase"]) == "corrige":
			tx = Idioma.t("Corregiste el decreto «%s»: rige en %s.") % [Idioma.t(String(motor._cartas_por_id.get(String(d["carta"]), {}).get("titulo", d["carta"]))), Tema.cuantos(maxi(0, int(d["ejec"]) - motor.eventos.semana_abs()), "semana", "semanas")]
		var e := Tema.etiqueta(tx, 11, Tema.TEXTO)
		e.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		e.name = "TomaRazon"
		col.add_child(e)
	col.add_child(FilasUI.nota(Idioma.t("Regla real: art. 92 y art. 99 de la Constitución. La inclinación de cada silla y su efecto son ilustrativos del juego.")))
	return FilasUI.tarjeta(col)
