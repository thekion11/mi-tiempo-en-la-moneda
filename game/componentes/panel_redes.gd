class_name PanelRedes
extends RefCounted
## Redes sociales (docs/DECISIONES.md §CR): el muro de la semana con sus publicaciones ficticias y lo que puedes hacer con ellas —responder
## a una o publicar algo tuyo—. Vive dentro del panel «Nación» (tercera vista del selector). Solo presentación: todo lo decide MotorRedes.

const TONOS := {"critica": "Crítica", "apoyo": "Apoyo", "pregunta": "Pregunta", "humor": "Humor"}
const NOMBRES_IND := {"aprobacion": "Aprobación", "capital": "Capital", "cohesion": "Cohesión", "fiscal": "Fiscal", "riesgo_ejecucion": "Riesgo", "tension": "Tensión"}


static func texto_efectos(efectos: Array, region: String = "") -> String:
	## «Aprobación +0,3 · Cohesión +0,3»; con el nombre de una región, lo que solo pasa ahí dice dónde: «Aprobación en Maule +0,8».
	var partes: Array[String] = []
	for ef in efectos:
		var d := float(ef["delta"])
		var ind := Idioma.t(String(NOMBRES_IND.get(ef["ind"], ef["ind"])))
		if region != "" and String(ef.get("alcance", "")) == "regional":
			ind = Idioma.t("Aprobación en %s") % region
		partes.append("%s %s%s" % [ind, "+" if d >= 0.0 else "−", Tema.dec(absf(d))])
	return " · ".join(partes)


static func texto_resultado(r: Dictionary) -> String:
	## Aviso tras una interacción: qué pasó y qué movió.
	if not bool(r.get("ok", false)):
		return Razones.texto(r)
	return "%s %s." % [Idioma.t("Salió mal:") if bool(r["salio_mal"]) else Idioma.t("Funcionó:"), texto_efectos(r["efectos"])]


static func texto_cupo(motor: MotorTurno) -> String:
	var n := motor.redes.restantes()
	if n == 0:
		return Idioma.t("Esta semana ya interactuaste. El muro cambia la próxima semana.")
	var txt := Idioma.t("Te queda %s esta semana: responde a una publicación o publica algo tuyo.") % Tema.cuantos(n, Idioma.t("interacción"), "interacciones")
	if motor.redes.costo_mov() > 0:  # R1-equilibrio: interactuar cuesta movimientos
		txt += " " + Idioma.t("Cada interacción cuesta %s.") % Tema.cuantos(motor.redes.costo_mov(), Idioma.t("movimiento"), Idioma.t("movimientos"))
	return txt


static func pendientes(motor: MotorTurno) -> int:
	## Lo que espera en el muro (globo del botón Redes del mapa): interacciones que quedan y la tendencia del día sin responder.
	var td := motor.mod.tendencia
	return motor.redes.restantes() + (1 if td.activa() and not td.actual().is_empty() and td.respuesta() == "" else 0)


static func crear(motor: MotorTurno, al_cambiar: Callable) -> Control:
	var col := FilasUI.col(10)
	col.name = "PanelRedes"
	col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var sc := FilasUI.scroll(col)
	sc.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_armar(col, motor, al_cambiar)
	return sc


static func _armar(col: VBoxContainer, motor: MotorTurno, al_cambiar: Callable) -> void:
	for h in col.get_children():
		col.remove_child(h)
		h.queue_free()
	if motor.mod.tendencia.activa() and not motor.mod.tendencia.actual().is_empty():  # tendencia del día (15-dic-2026): arriba de todo
		col.add_child(TarjetaTendencia.crear(motor, al_cambiar, func() -> void: _armar(col, motor, al_cambiar)))
	if motor.mod.nemesis.visible():  # rival con nombre (r13): sin prensa (campaña) va su tarjeta; su última publicación queda fijada arriba del muro
		if not motor.mod.prensa.activa():
			col.add_child(TarjetaRival.crear(motor))
		var pub := TarjetaRival.publicacion_muro(motor)
		if pub != null:
			col.add_child(pub)
	if motor.estado.etapa == "gobierno" and motor.catalogo_leyes.has("voceria"):  # P07-03: la vocería va sobre el muro
		col.add_child(SeccionVoceria.crear(motor, func(txt: String) -> void:
			if al_cambiar.is_valid():
				al_cambiar.call(txt)
			_armar(col, motor, al_cambiar)))
	var cfg: Dictionary = motor.catalogo_leyes["redes"]
	var puede := motor.redes.restantes() > 0
	var cupo := Tema.etiqueta(texto_cupo(motor), 12, Tema.ORO if puede else Tema.TEXTO_SUAVE, false, 600)
	cupo.name = "Cupo"
	col.add_child(cupo)
	var hacer := func(idx: int, accion: String) -> void:
		var r := motor.redes.interactuar(idx, accion)
		Feedback.sonar("decision")
		if al_cambiar.is_valid():
			al_cambiar.call(texto_resultado(r))
		_armar(col, motor, al_cambiar)
	for p in motor.redes.muro():
		var cuerpo := FilasUI.col(6)
		var cab := HBoxContainer.new()
		cab.add_theme_constant_override("separation", 8)
		cab.add_child(_avatar(String(p["autor"]), String(p["tipo"])))
		var quien := FilasUI.col(0)
		quien.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		quien.add_child(Tema.etiqueta_corta(String(p["autor"]), 13, Tema.TEXTO, false, 600))
		quien.add_child(Tema.etiqueta_corta(String(p["usuario"]), 11, Tema.TEXTO_SUAVE))
		cab.add_child(quien)
		cab.add_child(_chip(Idioma.t(String(TONOS.get(p["tono"], p["tono"]))), Tema.bien() if p["tono"] == "apoyo" else (Tema.mal() if p["tono"] == "critica" else Tema.ORO)))
		cuerpo.add_child(cab)
		cuerpo.add_child(Tema.etiqueta(Idioma.t(String(p["texto"])), 13, Tema.TEXTO))
		if bool(p["respondida"]):
			cuerpo.add_child(Tema.etiqueta("Ya respondiste a esta publicación.", 11, Tema.TEXTO_SUAVE))
		elif puede:
			for r in cfg["respuestas"]:
				if (r["efectos"] as Dictionary).has(String(p["tono"])):
					cuerpo.add_child(_boton_accion(r, r["efectos"][String(p["tono"])], hacer.bind(int(p["idx"]), String(r["id"]))))
		col.add_child(FilasUI.tarjeta(cuerpo))
	if puede:
		col.add_child(FilasUI.titulo("Publicar algo tuyo"))
		for a in cfg["publicar"]:
			col.add_child(_boton_accion(a, a["efectos"], hacer.bind(-1, String(a["id"]))))
	col.add_child(FilasUI.nota("Cuentas y publicaciones ficticias."))


static func _boton_accion(a: Dictionary, efectos: Array, al_tocar: Callable) -> Button:
	var b := Tema.boton(Idioma.t("%s\n%s · %d %% de riesgo") % [String(a["texto"]), texto_efectos(efectos), roundi(100.0 * float(a["riesgo"]))], FilasUI.HONDO, Tema.TEXTO, 12, 52)
	b.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	b.set_meta("accion", String(a["id"]))
	b.pressed.connect(al_tocar)
	return b


static func _chip(texto: String, color: Color) -> Control:
	var chip := PanelContainer.new()
	chip.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var est := Tema.caja(Color(color, 0.18), 9)
	est.content_margin_left = 8.0
	est.content_margin_right = 8.0
	est.content_margin_top = 2.0
	est.content_margin_bottom = 2.0
	chip.add_theme_stylebox_override("panel", est)
	chip.add_child(Tema.etiqueta_corta(texto, 11, color, false, 600))
	return chip


static func _avatar(nombre: String, tipo: String) -> Control:
	## Círculo con la inicial; el color distingue el tipo de cuenta (ciudadano, medio, opositor, aliado, humor).
	var colores := {"ciudadano": Tema.PANEL, "medio": Tema.CREMA, "opositor": Tema.ROJO, "aliado": Tema.SUBE, "humor": Tema.ORO}
	var fondo: Color = colores.get(tipo, Tema.PANEL)
	var c := Control.new()
	c.custom_minimum_size = Vector2(36, 36)
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var fuente := Tema.fuente_titulo()
	var inicial := nombre.trim_prefix(Idioma.t("El ")).trim_prefix(Idioma.t("La ")).left(1).to_upper()
	c.draw.connect(func() -> void:
		c.draw_circle(Vector2(18, 18), 18.0, Color(Tema.TEXTO, 0.25))
		c.draw_circle(Vector2(18, 18), 16.5, fondo)
		var tinta := Tema.TINTA if fondo in [Tema.CREMA, Tema.ORO, Tema.SUBE] else Tema.TEXTO
		c.draw_string(fuente, Vector2(0, 24), Idioma.t(inicial), HORIZONTAL_ALIGNMENT_CENTER, 36, 18, tinta))
	return c
