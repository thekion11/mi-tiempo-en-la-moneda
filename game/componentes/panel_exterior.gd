class_name PanelExterior
extends RefCounted
## Vecinos (Mundo › «Vecinos», 15-dic-2026): Perú, Bolivia y Argentina con su líder ficticio (cara de PersonajePixel y lo que dice según
## la tensión), el medidor de tensión, la relación, los gestos (llamar o endurecer el tono), los tratados por rondas con su postura y las
## cumbres del año con la situación real de Chile en cada foro. Solo presentación: todo lo decide MotorExterior.

const MESES := ["enero", "febrero", "marzo", "abril", "mayo", "junio", "julio", "agosto", "septiembre", "octubre", "noviembre", "diciembre"]
const COLOR_NIVEL := {"roce": Tema.ORO, "crisis": Tema.ROJO}  # calma y tensión: Tema.bien() y Tema.mal() (cambian con daltonismo)


static func crear(col: VBoxContainer, motor: MotorTurno, avisar: Callable) -> void:
	var ex := motor.mod.exterior
	if ex.cfg().is_empty():
		return
	var tx: Dictionary = ex.cfg()["textos"]
	var gob := ex.activo()
	col.add_child(Tema.etiqueta(Idioma.t("Tensión con los vecinos, de 0 (calma) a 100 (crisis). Cada punto sobre lo normal resta relación; la tensión alta cuesta capital e inversión cada semana.")
			if gob else Idioma.t("La política exterior se maneja desde el gobierno: aquí ves a los vecinos y sus líderes."), 12, Tema.TEXTO_SUAVE))
	for iso in ex.vecinos():
		col.add_child(_vecino(motor, String(iso), tx, gob, avisar))
	col.add_child(FilasUI.titulo(Idioma.t("Cumbres del año")))
	for cu in ex.cfg()["cumbres"]:
		var t: Dictionary = tx["cumbres"][String(cu["id"])]
		var v := FilasUI.col(2)
		v.add_child(Tema.etiqueta("%s · %s" % [Idioma.t(String(t["nombre"])), Idioma.t(MESES[mini(11, int(float(cu["dia_anio"]) / 30.5))])], 13, Tema.TEXTO, false, 600))
		v.add_child(Tema.etiqueta(String(t["descripcion"]), 11, Tema.TEXTO_SUAVE))
		col.add_child(FilasUI.tarjeta(v, Color(Tema.PANEL, 0.55)))
	col.add_child(FilasUI.nota(Idioma.t("Líderes, incidentes y tratados ficticios; tensiones ilustrativas. Membresías de Chile según fuentes oficiales.")))


static func _vecino(motor: MotorTurno, iso: String, tx: Dictionary, gob: bool, avisar: Callable) -> Control:
	var ex := motor.mod.exterior
	var l := ex.lider(iso)
	var nv := ex.nivel(iso)
	var v := FilasUI.col(6)
	v.name = "Vecino_" + iso
	var cab := HBoxContainer.new()
	cab.add_theme_constant_override("separation", 10)
	var cara := PersonajePixel.new()
	cara.nombre = String(l["nombre"])
	cara.rol = "presidente"
	cara.pistas = {"retrato": l["retrato"]}
	cara.escala = 3
	cara.encuadre = "medio"
	cara.emocion({"calma": "contento", "roce": "neutral", "tension": "preocupado", "crisis": "molesto"}[nv])
	cara.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	cab.add_child(cara)
	var quien := FilasUI.col(2)
	quien.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	quien.add_child(Tema.etiqueta(Idioma.t(String(motor.mod.mundo.pais(iso).get("nombre", iso))).to_upper(), 11, Tema.ORO, true))
	quien.add_child(Tema.etiqueta(String(l["nombre"]), 15, Tema.TEXTO, true))
	quien.add_child(Tema.etiqueta(String(l["cargo"]), 11, Tema.TEXTO_SUAVE))
	var chip := PanelRedes._chip(String(tx["niveles"][nv]), color_nivel(nv))
	chip.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	quien.add_child(chip)
	cab.add_child(quien)
	v.add_child(cab)
	var lineas: Array = tx["lineas"][iso][nv]
	v.add_child(Tema.etiqueta("«%s»" % Idioma.t(String(lineas[Huella.fnv32(iso + nv) % lineas.size()])), 13, Tema.CREMA, false, 600))
	var t := ex.tension(iso)
	var rel := motor.eventos.relacion_exterior(iso, float(motor.catalogo_leyes["mundo"]["relaciones_iniciales"].get(iso, 50.0)))
	var med := Tema.etiqueta(Idioma.t("Tensión %d/100 · relación %d/100") % [roundi(t), roundi(rel)], 12, Tema.TEXTO, false, 600)
	med.name = "Tension_" + iso
	v.add_child(med)
	v.add_child(_barra(t, color_nivel(nv)))
	if gob:
		var falta := ex.semanas_para_gesto(iso)
		if falta > 0:
			v.add_child(Tema.etiqueta(Idioma.t("Próximo gesto con %s en %s.") % [Idioma.t(String(motor.mod.mundo.pais(iso).get("nombre", iso))), Tema.cuantos(falta, "semana", "semanas")], 11, Tema.TEXTO_SUAVE))
		else:
			var fila := HBoxContainer.new()
			fila.add_theme_constant_override("separation", 6)
			for g in ex.cfg()["gestos"]:
				var id := String(g["id"])
				var partes: Array[String] = []
				if int(g["costo_movimientos"]) > 0:
					partes.append(Tema.cuantos(int(g["costo_movimientos"]), "movimiento", "movimientos"))
				var efs: Array = (g["efectos"] as Array).duplicate()
				if float(g["costo_capital"]) > 0.0:
					efs.append({"ind": "capital", "delta": -float(g["costo_capital"])})
				efs.append({"ind": "tension", "delta": float(g["tension"])})
				partes.append(PanelRedes.texto_efectos(efs))
				var titulo := Idioma.t(String(tx["gestos"][id])).replace("{nombre}", AgendasElenco.nombre_corto(String(l["nombre"]))).replace("{pais}", Idioma.t(String(motor.mod.mundo.pais(iso).get("nombre", iso))))
				var b := Tema.boton("%s\n%s" % [titulo, " · ".join(partes)], FilasUI.HONDO, Tema.TEXTO, 11, 64)
				b.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
				b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
				b.set_meta("gesto", id)
				b.tooltip_text = String(tx["gestos_desc"][id])
				b.pressed.connect(func() -> void:
					var r := ex.gesto(iso, id)
					avisar.call(Razones.texto(r) if not bool(r.get("ok", false)) else Idioma.t("%s: tensión con %s %d/100.") % [titulo, Idioma.t(String(motor.mod.mundo.pais(iso).get("nombre", iso))), roundi(float(r["tension"]))]))
				fila.add_child(b)
			v.add_child(fila)
	for tra in ex.tratados.lista(iso):
		v.add_child(_tratado(motor, tra, tx, gob, avisar))
	return FilasUI.tarjeta(v, Tema.PANEL, Color(color_nivel(nv), 0.6))


static func _tratado(motor: MotorTurno, tr: Dictionary, tx: Dictionary, gob: bool, avisar: Callable) -> Control:
	var ex := motor.mod.exterior
	var id := String(tr["id"])
	var t: Dictionary = tx["tratados"][id]
	var v := FilasUI.col(4)
	v.name = "Tratado_" + id
	var cab := HBoxContainer.new()
	var nom := Tema.etiqueta("%s · %s" % [Idioma.t(String(tx["tipos_tratado"][String(tr["tipo"])])), Idioma.t(String(t["nombre"]))], 12, Tema.TEXTO, false, 600)
	nom.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	cab.add_child(nom)
	var est := String(tr["estado"])
	var chips := {"libre": [Idioma.t("Sin negociar"), Tema.TEXTO_SUAVE], "negociando": [Idioma.t("Negociando"), Tema.ORO], "vigente": [Idioma.t("Vigente"), Tema.bien()], "fracaso": [Idioma.t("Se cayó"), Tema.mal()], "rechazado": [Idioma.t("Rechazado"), Tema.mal()]}
	cab.add_child(PanelRedes._chip(String(chips[est][0]), chips[est][1]))
	v.add_child(cab)
	v.add_child(Tema.etiqueta(String(t["descripcion"]), 11, Tema.TEXTO_SUAVE))
	var c: Dictionary = ex.cfg()["tratado"]
	if est == "negociando":
		var neg := ex.tratados.negociacion()
		var faltan := maxi(0, int(neg["fin"]) - motor.eventos.semana_abs())
		v.add_child(Tema.etiqueta(Idioma.t("Ronda %d de %d · cierra en %s · %d %% de cerrarla con acuerdo") % [int(neg["ronda"]), int(tr["rondas"]), Tema.cuantos(faltan, "semana", "semanas"),
				roundi(100.0 * ex.tratados.prob_ronda())], 12, Tema.ORO, false, 600))
		var fila := HBoxContainer.new()
		fila.add_theme_constant_override("separation", 6)
		for p in c["posturas"]:
			var elegida := String(neg["post"]) == String(p)
			var b := Tema.boton("%s\n%d %%" % [Idioma.t(String(tx["posturas"][p])), roundi(100.0 * ex.tratados.prob_ronda(String(p)))], Tema.CREMA if elegida else Tema.PANEL,
					Tema.TINTA if elegida else Tema.TEXTO, 12, 52)
			b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			b.tooltip_text = String(tx["posturas_desc"][p])
			b.set_meta("postura", String(p))
			b.pressed.connect(func() -> void:
				var r := ex.tratados.postura(String(p))
				avisar.call(Razones.texto(r) if not bool(r.get("ok", false)) else Idioma.t("Postura en la negociación: %s. %s") % [Idioma.t(String(tx["posturas"][p])).to_lower(), Idioma.t(String(tx["posturas_desc"][p]))]))
			fila.add_child(b)
		v.add_child(fila)
	elif est != "vigente" and gob and not ex.tratados.negociacion().is_empty():
		v.add_child(Tema.etiqueta(Idioma.t("Hay otra negociación en curso: termina esas rondas antes de abrir esta."), 11, Tema.TEXTO_SUAVE))
	elif est != "vigente" and gob:
		var b := Tema.boton(Idioma.t("Negociar: %s, capital −%s · %d rondas de %d semanas y luego el Congreso") % [Tema.cuantos(int(c["costo_movimientos"]), "movimiento", "movimientos"),
				Tema.dec(float(c["costo_capital"])), int(tr["rondas"]), int(c["semanas_ronda"])], Tema.PANEL, Tema.TEXTO, 11, 52)
		b.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		b.set_meta("negociar", id)
		b.pressed.connect(func() -> void:
			var r := ex.tratados.negociar(id)
			avisar.call(Razones.texto(r) if not bool(r.get("ok", false)) else Idioma.t("Empezó la negociación de «%s»: primera ronda en %s.") % [Idioma.t(String(t["nombre"])), Tema.cuantos(int(c["semanas_ronda"]), "semana", "semanas")]))
		v.add_child(b)
	return FilasUI.tarjeta(v, FilasUI.HONDO)


static func _barra(t: float, color: Color) -> Control:
	var c := Control.new()
	c.custom_minimum_size = Vector2(0, 10)
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	c.draw.connect(func() -> void:
		c.draw_rect(Rect2(0, 0, c.size.x, 10), Color(Tema.TEXTO, 0.15))
		c.draw_rect(Rect2(0, 0, c.size.x * clampf(t / 100.0, 0.0, 1.0), 10), color))
	return c


static func color_nivel(nv: String) -> Color:
	## Color del nivel de tensión: calma y tensión siguen Ajustes › daltonismo como todo «sube/baja» del juego.
	if nv == "calma":
		return Tema.bien()
	if nv == "tension":
		return Tema.mal()
	return COLOR_NIVEL.get(nv, Tema.TEXTO_SUAVE)
