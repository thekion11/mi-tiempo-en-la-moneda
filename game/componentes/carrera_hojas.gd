class_name CarreraHojas
extends RefCounted
## Hojas del modo «Carrera desde cero» (§R15): formulario de inicio, estudios, trabajo y partido (las políticas, en CarreraHojasCargo). Cada una devuelve las filas
## que la pantalla pone en su lista; los toques llaman a `hacer(accion: Callable)`, que ejecuta la acción de la simulación, guarda y redibuja.
## Solo presentación: toda regla vive en CarreraVida y CarreraPolitica.


static func fila(lineas: Array, activa: bool, al_tocar: Callable, alto: float = 64.0, icono: String = "", efectos: Dictionary = {}, elegida: bool = false) -> Button:
	## Fila táctil con su texto entero (CarreraFila); apagada, con candado, si no se puede elegir.
	return CarreraFila.con_lineas(lineas, activa, al_tocar, alto, icono, efectos, elegida)


static func estudios(v: CarreraVida, elegir_pago: Callable) -> Array[Control]:
	## Carreras por institución; al tocar una se elige el financiamiento (elegir_pago(carrera, institucion)).
	var out: Array[Control] = []
	if v.estudiando():
		var e: Dictionary = v.st["estudio"]
		var c := v.carrera(String(e["carrera"]))
		out.append(Tema.etiqueta(CarreraTextos.tr_f("Estudias %s: %d de %d semestres aprobados, promedio %s.", [CarreraTextos.nombre_carrera(v, String(e["carrera"])), int(e["aprobados"]), int(c["semestres"]), Tema.dec(v.promedio(), 1)]), 13, Tema.TEXTO))
		out.append(Tema.etiqueta(Idioma.t("Elige «Estudiar a fondo» como foco del semestre para subir tus notas. Con promedio 6,0 o más desde el segundo semestre, el arancel corre por una beca."), 12, Tema.TEXTO_SUAVE))
		return out
	out.append(Tema.etiqueta(Idioma.t("Notas de 1,0 a 7,0: apruebas el semestre con 4,0. Si repruebas más de tres, pierdes la carrera."), 12, Tema.TEXTO_SUAVE))
	for c in v.cat["carreras"]:
		for inst in c["instituciones"]:
			var i: Dictionary = v.cat["instituciones"][String(inst)]
			var l1 := "%s · %s" % [Idioma.t(String(c["nombre"])), Idioma.t(String(i["nombre"]))]
			var l2 := CarreraTextos.tr_f("%d semestres · arancel %s por semestre", [int(c["semestres"]), CarreraTextos.plata(float(i["arancel"]))])
			var req := String(i.get("requiere", ""))
			var ok := req == "" or (v.cat["niveles"] as Array).find(req) <= (v.cat["niveles"] as Array).find(v.nivel_titulo())
			out.append(fila([[l1, 14, Tema.TEXTO, true], [l2 if ok else CarreraTextos.razon(v, "requiere_titulo_previo"), 12, Tema.TEXTO_SUAVE]], ok, elegir_pago.bind(String(c["id"]), String(inst)), 60.0, "estudios"))
	return out


static func pagos(v: CarreraVida, carrera: String, institucion: String, hacer: Callable) -> Array[Control]:
	var out: Array[Control] = []
	out.append(Tema.etiqueta(CarreraTextos.tr_f("¿Cómo pagas %s?", [CarreraTextos.nombre_carrera(v, carrera)]), 15, Tema.TEXTO, true))
	out.append(Tema.etiqueta(Idioma.t("La gratuidad cubre a estudiantes de hogares del 60 por ciento de menores ingresos en instituciones adscritas, por la duración nominal de la carrera. Montos ilustrativos."), 12, Tema.TEXTO_SUAVE))
	for k in v.cat["pagos"]:
		var p: Dictionary = v.cat["pagos"][k]
		var ok := v.pago_disponible(String(k))
		var l2 := Idioma.t(String(p["texto"])) if ok else CarreraTextos.razon(v, "pago_invalido")
		out.append(fila([[Idioma.t(String(p["nombre"])), 14, Tema.TEXTO, true], [l2, 11, Tema.TEXTO_SUAVE]], ok, hacer.bind(func() -> Dictionary: return v.estudiar(carrera, institucion, String(k))), 60.0, "dinero"))
	return out


static func trabajos(v: CarreraVida, hacer: Callable) -> Array[Control]:
	var out: Array[Control] = []
	if String(v.st["trabajo"]) != "":
		out.append(fila([[Idioma.t("Renunciar a tu trabajo"), 14, Tema.TEXTO, true], [Idioma.t(String(v.trabajo(String(v.st["trabajo"]))["nombre"])), 12, Tema.TEXTO_SUAVE]], true, hacer.bind(func() -> Dictionary: return v.tomar_trabajo("")), 60.0, "puerta"))
	var sectores := {"privado": "Sector privado", "publico": "Sector público", "social": "Organizaciones sociales"}
	for w in v.cat["trabajos"]:
		var id := String(w["id"])
		if id == String(v.st["trabajo"]):
			continue
		var r := v.requisito_trabajo(id)
		var l2 := CarreraTextos.tr_f("%s · sueldo %s por semestre", [Idioma.t(String(sectores.get(String(w["sector"]), w["sector"]))), CarreraTextos.plata(float(w["sueldo"]))])
		out.append(fila([[Idioma.t(String(w["nombre"])), 14, Tema.TEXTO, true], [l2 if r == "" else CarreraTextos.razon(v, r), 12, Tema.TEXTO_SUAVE]], r == "", hacer.bind(func() -> Dictionary: return v.tomar_trabajo(id)), 60.0, "trabajo"))
	return out


static func partidos(v: CarreraVida, datos: Dictionary, hacer: Callable) -> Array[Control]:
	var out: Array[Control] = []
	out.append(Tema.etiqueta(Idioma.t("Militar te da apoyo para que te nominen; como independiente necesitas red de contactos para reunir firmas. Cambiar de partido borra el apoyo acumulado."), 12, Tema.TEXTO_SUAVE))
	if String(v.st["partido"]) != "":
		out.append(fila([[Idioma.t("Ser independiente"), 14, Tema.TEXTO, true], [Idioma.t("Renuncias a tu partido"), 12, Tema.TEXTO_SUAVE]], true, hacer.bind(func() -> Dictionary: return v.afiliar("")), 60.0, "puerta"))
	for p in datos["coalicion"]:
		var id := String(p["id"])
		if id == String(v.st["partido"]):
			continue
		out.append(fila([[CarreraTextos.partido(datos, id), 14, Tema.TEXTO, true], [Idioma.t(String(p["alias_bloque"])), 12, Tema.TEXTO_SUAVE]], true, hacer.bind(func() -> Dictionary: return v.afiliar(id)), 60.0, "partido"))
	out.append(FilasUI.nota(Idioma.t("Partidos ficticios, con cifras ilustrativas.")))
	return out


static func _margen(hijo: Control) -> MarginContainer:
	var m := MarginContainer.new()
	for lado in ["left", "right", "top", "bottom"]:
		m.add_theme_constant_override("margin_" + lado, 12)
	m.add_child(hijo)
	return m


static func inicio(datos: Dictionary, campo: LineEdit, region: OptionButton, elegir_origen: Callable, origen: String, liceo: bool = false) -> Array[Control]:
	## Formulario de inicio: quién eres (con la cara que sale de tu nombre), región y origen familiar (con `liceo`, §R24, sin la presentación de la vida a los 18).
	var cat: Dictionary = datos["carrera_vida"]
	var out: Array[Control] = []
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 14)
	var cara := CarreraCabecera.rostro("jugador|" + campo.text, 18, 3, "medio", "contento")
	if campo.has_meta("_elegida"):
		cara.pistas = cara.pistas.merged({"cara": campo.get_meta("_elegida")})
	cara.name = "RostroInicio"
	h.add_child(CarreraCabecera.marco(cara, true))
	campo.set_meta("_cara", cara.get_instance_id())  # al redibujar hay otra cara: el campo recuerda la vigente
	if not campo.has_meta("_con_cara"):
		campo.set_meta("_con_cara", true)
		campo.text_changed.connect(_cambiar_cara.bind(campo.get_instance_id()))
	if not liceo:
		var intro := Tema.etiqueta(Idioma.t("Tienes 18 años y acabas de terminar el liceo. Estudia, trabaja, milita o no, gana tus primeras elecciones y, desde los 35, postula a La Moneda. Cada decisión queda en tu historia."), 13, Tema.CREMA)
		intro.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		intro.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		h.add_child(intro)
	out.append(h)
	out.append(CarreraTarjetas.linea("personas", Idioma.t("Tu nombre"), 13, Tema.CREMA))
	out.append(campo)
	var elegir := Tema.boton("Elegir tu cara", Tema.OCEANO.lightened(0.14), Tema.TEXTO, 14, 48)
	elegir.name = "ElegirCara"
	var poner := func(c: Dictionary) -> void:
		campo.set_meta("_elegida", c)
		var hoy := int(campo.get_meta("_cara"))
		if is_instance_id_valid(hoy):
			var r := instance_from_id(hoy) as PersonajePixel
			r.pistas = r.pistas.merged({"cara": c}, true)
	elegir.pressed.connect(func() -> void: HojaCara.abrir(elegir, campo.text, campo.get_meta("_elegida", CaraJugador.de(campo.text)), poner, 18))
	out.append(elegir)
	out.append(CarreraTarjetas.linea("region", Idioma.t("Tu región"), 13, Tema.CREMA))
	out.append(region)
	out.append(CarreraTarjetas.linea("hogar", Idioma.t("Tu familia"), 13, Tema.CREMA))
	var iconos := {"bajos": "mano", "medios": "trabajo", "altos": "dinero"}
	for k in cat["origenes"]:
		var o: Dictionary = cat["origenes"][k]
		var sel := String(k) == origen
		var b := fila([[Idioma.t(String(o["nombre"])), 14, Tema.ORO if sel else Tema.TEXTO, true], [Idioma.t(String(o["texto"])), 11, Tema.CREMA if sel else Tema.TEXTO_SUAVE]], true, elegir_origen.bind(String(k)), 60.0, String(iconos.get(String(k), "hogar")), {}, sel)
		b.name = "Origen_%s" % k
		out.append(b)
	out.append(FilasUI.nota(Idioma.t("Personas, comunas, montos y rivales ficticios; cifras ilustrativas. Instituciones y requisitos de los cargos, reales.")))
	return out


static func selector_region(datos: Dictionary) -> OptionButton:
	## Selector con el estilo del juego: mismo fondo y borde que el campo del nombre, flecha dorada y lista con filas altas para el dedo.
	var ob := OptionButton.new()
	ob.name = "RegionCarrera"
	ob.custom_minimum_size = Vector2(0, 48)
	Tema.colorear(ob, Color("#0F2D46"), Tema.CREMA, 10, Color("#5D7A94"), 1)
	ob.add_theme_stylebox_override("focus", Tema.foco())
	ob.add_theme_font_override("font", Tema.fuente_texto(500))
	ob.add_theme_font_size_override("font_size", Tema.tam_corta(14))
	ob.add_theme_icon_override("arrow", _flecha())
	ob.add_theme_constant_override("arrow_margin", 14)
	ob.fit_to_longest_item = false
	ob.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	for r in datos["regiones"]:
		ob.add_item(NombreRegion.largo(String(r["nombre"])))
		ob.set_item_metadata(ob.item_count - 1, String(r["id"]))
		if String(r["id"]) == "metropolitana":
			ob.select(ob.item_count - 1)
	var pm := ob.get_popup()
	pm.add_theme_stylebox_override("panel", Tema.caja(FilasUI.HONDO, 12, Tema.ORO, 1))
	pm.add_theme_stylebox_override("hover", Tema.caja(Tema.PANEL.lightened(0.08), 8))
	pm.add_theme_font_override("font", Tema.fuente_texto(500))
	pm.add_theme_font_size_override("font_size", Tema.tam_corta(14))
	pm.add_theme_color_override("font_color", Tema.CREMA)
	pm.add_theme_color_override("font_hover_color", Tema.ORO)
	pm.add_theme_constant_override("v_separation", 24)
	for i in range(ob.item_count):
		pm.set_item_as_radio_checkable(i, false)
	return ob


static func _flecha() -> Texture2D:
	var img := CarreraIcono.textura("abre", Tema.ORO, 18.0).get_image()
	img.clear_mipmaps()
	img.resize(18, 18, Image.INTERPOLATE_LANCZOS)
	return ImageTexture.create_from_image(img)


static func _cambiar_cara(texto: String, id_campo: int) -> void:
	var id := int(instance_from_id(id_campo).get_meta("_cara"))
	if is_instance_id_valid(id):
		(instance_from_id(id) as PersonajePixel).nombre = "jugador|" + texto.strip_edges()
