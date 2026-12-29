class_name PanelMundo
extends RefCounted
## El mundo (docs/DECISIONES.md §CX): los 193 Estados Miembros de la ONU por continente, con la relación de cada uno con Chile, y las visitas
## de Estado como misiones con objetivo. Vive en el panel «Nación» (vista «Mundo») y en la hoja «Mundo» de Gestión (HojasGestion). Solo presentación: todo lo decide MotorMundo.

const CON_THE := ["United ", "Netherlands", "Philippines", "Bahamas", "Maldives", "Gambia", "Islands", "Republic", "Congo", "Comoros"]  # nombres que en inglés llevan artículo
const CONTINENTES := ["América", "Europa", "Asia", "África", "Oceanía"]
const MODOS := [["paises", "Países"], ["vecinos", "Vecinos"], ["organismos", "Organismos"], ["consejo", "Consejo ONU"], ["acuerdos", "Acuerdos"]]


static func color_relacion(v: float) -> Color:
	return Tema.bien() if v >= 55.0 else (Tema.ORO if v >= 40.0 else Tema.mal())


static func texto_cupo(motor: MotorTurno) -> String:
	if motor.estado.etapa != "gobierno":
		return Idioma.t("Las visitas de Estado se hacen desde el gobierno. Aquí puedes ver la relación de Chile con cada país.")
	var s := motor.mod.mundo.semanas_para_visita()
	var v: Dictionary = motor.catalogo_leyes["mundo"]["visita"]
	return Idioma.t("Puedes hacer una visita de Estado: cuesta %s y %s de capital. Elige un país.") % [Tema.cuantos(int(v["costo_movimientos"]), "movimiento", "movimientos"), Tema.dec(float(v["costo_capital"]))] if s == 0 else Idioma.t("Próxima visita de Estado en %s.") % Tema.cuantos(s, "semana", "semanas")


static func en_frase(p: Dictionary) -> String:
	## El país dentro de una frase: en español, su nombre oficial (§EF punto 9); en inglés, el corto, con «the» si lo lleva.
	var corto := Idioma.t(String(p.get("nombre", "")))
	if not Idioma.ingles():
		return String(p.get("nombre_oficial", corto))
	return "the " + corto if CON_THE.any(func(c: String) -> bool: return corto.contains(c)) else corto


static func texto_resultado(r: Dictionary) -> String:
	if not bool(r.get("ok", false)):
		return Razones.texto(r)
	return Idioma.t("%s %s · relación %d/100.") % [Idioma.t(String(r["plantilla"])).replace("{pais}", en_frase(r["ficha"])), PanelRedes.texto_efectos(r["efectos"]), roundi(float(r["relacion"]))]


static func crear(motor: MotorTurno, al_cambiar: Callable) -> Control:
	var col := FilasUI.col(8)
	col.name = "PanelMundo"
	col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var sc := FilasUI.scroll(col)
	sc.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_armar(col, motor, al_cambiar, {"continente": "América", "pais": "", "modo": "paises"})
	return sc


static func migas(motor: MotorTurno, sel: Dictionary) -> Array:
	## Tramos de las migas (#17) después de «Mundo»: el modo (si no es la lista de países) o el continente y el país elegido.
	if String(sel["modo"]) != "paises":
		for par in MODOS:
			if String(par[0]) == String(sel["modo"]):
				return [["modo", String(par[1])]]
		return []
	var r: Array = [["continente_mundo", Idioma.t(String(sel["continente"]))]]
	if String(sel["pais"]) != "":
		r.append(["pais", String(motor.mod.mundo.pais(String(sel["pais"])).get("nombre", ""))])
	return r


static func _armar(col: VBoxContainer, motor: MotorTurno, al_cambiar: Callable, sel: Dictionary) -> void:
	for h in col.get_children():
		col.remove_child(h)
		h.queue_free()
	var rearmar := func() -> void: _armar(col, motor, al_cambiar, sel)
	var cupo := Tema.etiqueta(texto_cupo(motor), 12, Tema.ORO if motor.estado.etapa == "gobierno" and motor.mod.mundo.semanas_para_visita() == 0 else Tema.TEXTO_SUAVE, false, 600)
	cupo.name = "Cupo"
	col.add_child(cupo)
	Migas.avisar(col, "mundo", migas(motor, sel))  # #17: «Mundo › América › Perú» o «Mundo › Organismos»
	if String(sel["pais"]) != "":
		_ficha(col, motor, al_cambiar, sel, rearmar)
		return
	var modos := GridContainer.new()
	modos.columns = 3
	modos.add_theme_constant_override("h_separation", 6)
	modos.add_theme_constant_override("v_separation", 6)
	for par in MODOS:
		var activo: bool = String(sel["modo"]) == String(par[0])
		var bm := Tema.boton(String(par[1]), Tema.CREMA if activo else Tema.PANEL, Tema.TINTA if activo else Tema.TEXTO, 12, 44)
		bm.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		bm.set_meta("modo", String(par[0]))
		bm.pressed.connect(func() -> void:
			sel["modo"] = String(par[0])
			rearmar.call())
		modos.add_child(bm)
	col.add_child(modos)
	if String(sel["modo"]) != "paises":  # §CY: organismos internacionales y Consejo de Seguridad
		cupo.visible = false
		var avisar := func(accion: String, r: Dictionary) -> void:
			Feedback.sonar("decision")
			if al_cambiar.is_valid():
				al_cambiar.call(PanelDiplomacia.texto_resultado(motor, accion, r))
			rearmar.call()
		if String(sel["modo"]) == "vecinos":  # cumbres, tratados y tensiones con los vecinos (15-dic-2026)
			PanelExterior.crear(col, motor, func(t: String) -> void:
				Feedback.sonar("decision")
				if al_cambiar.is_valid():
					al_cambiar.call(t)
				rearmar.call())
		elif String(sel["modo"]) == "acuerdos":  # V3-13, V3-14, P07-08
			PanelAcuerdos.crear(col, motor, func(t: String) -> void:
				Feedback.sonar("decision")
				if al_cambiar.is_valid():
					al_cambiar.call(t)
				rearmar.call())
		elif String(sel["modo"]) == "organismos":
			PanelDiplomacia.organismos(col, motor, avisar)
		else:
			PanelDiplomacia.consejo(col, motor, avisar)
		return
	var chips := HFlowContainer.new()
	chips.add_theme_constant_override("h_separation", 6)
	chips.add_theme_constant_override("v_separation", 6)
	for c in CONTINENTES:
		var elegido: bool = String(sel["continente"]) == String(c)
		var b := Tema.boton(c, Tema.ORO if elegido else Tema.PANEL, Tema.TINTA if elegido else Tema.TEXTO, 12, 44)
		b.set_meta("continente", c)
		b.pressed.connect(func() -> void:
			sel["continente"] = c
			rearmar.call())
		chips.add_child(b)
	col.add_child(chips)
	var lista := motor.mod.mundo.paises(String(sel["continente"]))
	col.add_child(Tema.etiqueta("%s · %s · %s" % [Idioma.t(String(sel["continente"])), Tema.cuantos(lista.size(), Idioma.t("país"), Idioma.t("países")), Idioma.t("la cifra es tu relación (0 a 100)")], 11, Tema.TEXTO_SUAVE))  # F37
	var destino: Container = col
	if Disposicion.activa():  # escritorio: la lista de países en dos columnas (filas de 600 px en vez de 1240)
		var grilla := GridContainer.new()
		grilla.columns = 2
		grilla.add_theme_constant_override("h_separation", 8)
		grilla.add_theme_constant_override("v_separation", 6)
		grilla.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		col.add_child(grilla)
		destino = grilla
	var ancho_nombre := (Disposicion.lienzo().x - 40.0) / (2.0 if Disposicion.activa() else 1.0) - 72.0  # fila menos márgenes y la cifra de la derecha
	for p in lista:
		var rel := float(p["relacion"])
		var mostrado := nombre_visible(p, ancho_nombre, 13)
		var corto := Idioma.t(String(p["nombre"]))  # F37: la lista va por nombre corto; si se ve el oficial, el corto va debajo para ubicarlo
		var tramo := Idioma.t(motor.mod.mundo.tramo(rel))
		var detalle := ("%s · " % corto if mostrado != corto else "") + "%s · %s" % [Idioma.t(String(p["subregion"])), tramo]
		if Tema.fuente_texto(400).get_string_size(detalle, HORIZONTAL_ALIGNMENT_LEFT, -1, roundi(11.0 * Ajustes.escala_texto())).x > ancho_nombre:
			detalle = "%s · %s" % [corto if mostrado != corto else Idioma.t(String(p["subregion"])), tramo]  # no cabe junto a la cifra: sin la subregión
		var b := FilasUI.fila_boton([[mostrado, 13, Tema.TEXTO, true], [detalle, 11, Tema.TEXTO_SUAVE]], FilasUI.HONDO, 52.0)
		b.set_meta("pais", String(p["iso"]))
		var cifra := Tema.etiqueta_corta("%d" % roundi(rel), 15, color_relacion(rel), true)
		cifra.set_anchors_preset(Control.PRESET_CENTER_RIGHT)
		cifra.offset_left = -44.0
		cifra.offset_right = -12.0
		cifra.offset_top = -12.0
		cifra.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		cifra.mouse_filter = Control.MOUSE_FILTER_IGNORE
		cifra.draw.connect(func() -> void:  # la relación también como barra bajo la cifra: se comparan los países de un vistazo
			cifra.draw_rect(Rect2(0, cifra.size.y + 1.0, cifra.size.x, 3), Color("#274A66"))
			cifra.draw_rect(Rect2(0, cifra.size.y + 1.0, cifra.size.x * clampf(rel / 100.0, 0.0, 1.0), 3), color_relacion(rel)))
		b.add_child(cifra)
		b.pressed.connect(func() -> void:
			sel["pais"] = String(p["iso"])
			rearmar.call())
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		destino.add_child(b)
	col.add_child(FilasUI.nota("Países y grupos: Naciones Unidas. La relación con Chile (0 a 100) es una cifra ilustrativa del juego."))


static func _ficha(col: VBoxContainer, motor: MotorTurno, al_cambiar: Callable, sel: Dictionary, rearmar: Callable) -> void:
	var mundo := motor.mod.mundo
	var iso := String(sel["pais"])
	var p := mundo.pais(iso)
	var rel := mundo.relacion(iso)
	var volver := Tema.boton("Volver a la lista", Tema.PANEL, Tema.TEXTO, 12, 44)
	volver.name = "VolverLista"
	volver.pressed.connect(func() -> void:
		sel["pais"] = ""
		rearmar.call())
	col.add_child(volver)
	var cuerpo := FilasUI.col(6)
	cuerpo.add_child(Tema.etiqueta(String(p.get("nombre_oficial", p["nombre"])), 18, Tema.TEXTO, true))  # nombre oficial largo (§EF punto 9); el título ajusta en varias líneas
	cuerpo.add_child(Tema.etiqueta(Idioma.t("%s · %s · grupo de la ONU: %s") % [Idioma.t(String(p["continente"])), Idioma.t(String(p["subregion"])), Idioma.t(String(p["grupo_onu"])).replace("GRULAC", Idioma.t("América Latina y el Caribe"))], 11, Tema.TEXTO_SUAVE))
	TextosMundo.agregar_pais(cuerpo, iso)  # §R10: vínculo con Chile, temas y tono (data/textos_mundo.json)
	var barra := FilasUI.chip_barra(rel, color_relacion(rel))
	cuerpo.add_child(barra)
	var estado := Tema.etiqueta(Idioma.t("Relación con Chile: %d/100 · %s") % [roundi(rel), Idioma.t(mundo.tramo(rel))], 13, color_relacion(rel), false, 600)
	estado.name = "RelacionPais"
	cuerpo.add_child(estado)
	col.add_child(FilasUI.tarjeta(cuerpo))
	if motor.estado.etapa != "gobierno":
		return
	col.add_child(FilasUI.titulo("Visita de Estado"))
	for o in motor.catalogo_leyes["mundo"]["visita"]["objetivos"]:
		var v := mundo.verificar_visita(iso, String(o["id"]))
		var b := Tema.boton(Idioma.t("%s · %d %% de éxito\n%s %s") % [Idioma.t(String(o["nombre"])), roundi(100.0 * mundo.prob_exito(iso, String(o["id"]))), Idioma.t(String(o["descripcion"])), PanelRedes.texto_efectos(o["exito"])], FilasUI.HONDO, Tema.TEXTO, 12, 64)
		b.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		b.set_meta("objetivo", String(o["id"]))
		b.disabled = not bool(v["ok"])
		b.pressed.connect(func() -> void:
			var r := mundo.visitar(iso, String(o["id"]))
			Feedback.sonar("multitud")  # ítem 69: la multitud que recibe la visita de Estado
			if al_cambiar.is_valid():
				al_cambiar.call(texto_resultado(r))
			rearmar.call())
		col.add_child(b)
	var primero := mundo.verificar_visita(iso, String(motor.catalogo_leyes["mundo"]["visita"]["objetivos"][0]["id"]))
	if not bool(primero["ok"]):
		col.add_child(Tema.etiqueta(Razones.texto(primero), 11, Tema.TEXTO_SUAVE))


## Nombre oficial largo del país (dueño, 8-dic-2026, §EF punto 9: «9 b»); si a ese tamaño no cabe en `ancho` px en una línea, el nombre corto (solo respaldo visual).
static func nombre_visible(p: Dictionary, ancho: float, tam: int) -> String:
	var oficial := Idioma.t(String(p.get("nombre_oficial", p["nombre"])))
	var f := Tema.fuente_titulo()
	return oficial if f.get_string_size(oficial, HORIZONTAL_ALIGNMENT_LEFT, -1, roundi(float(tam) * Ajustes.escala_texto())).x <= ancho else Idioma.t(String(p["nombre"]))
