class_name ImagenFinal
extends RefCounted
## Imagen para compartir al terminar el periodo (idea 11 del dueño, 15-dic-2026): 1080 × 1350 (retrato de redes sociales),
## dibujada fuera de pantalla en un SubViewport. Lleva el nombre del juego, el mapa de Chile con la aprobación por región
## (mismas mallas que MapaChile, MapaGeometria), un titular satírico del diario ficticio «El Vocero Nacional» (datos en
## data/leyes.json › compartir_final), el final del periodo y las cifras clave. Paleta congelada y fuentes del juego.
## «Guardar imagen»: en escritorio, diálogo del sistema (o la carpeta Imágenes); en la web, descarga; en Android, la carpeta
## Imágenes y, si el sistema no deja, la carpeta del juego. Sin un complemento de Android no hay «Compartir» del sistema.

const TAM := Vector2i(1080, 1350)
const ESTIRAR := 1.7  # licencia gráfica de MapaChile (allí 2,3): Chile es muy angosto para una columna
const TITULOS := {"fin_mandato": "Fin del mandato", "crisis": "Caída del gobierno", "derrota_electoral": "Derrota electoral"}
static var _geo: Dictionary = {}
static var _malla: Dictionary = {}  # MapaGeometria.triangular: se calcula una vez


static func categoria(etapa: String, aprobacion: float, cfg: Dictionary) -> String:
	## Grupo de titulares según cómo terminó: fin_alta, fin_media o fin_baja (por aprobación), crisis o derrota_electoral.
	if etapa in ["crisis", "derrota_electoral"]:
		return etapa
	if aprobacion >= float(cfg["aprobacion_alta"]):
		return "fin_alta"
	return "fin_baja" if aprobacion <= float(cfg["aprobacion_baja"]) else "fin_media"


static func contenido(motor: MotorTurno, datos: Dictionary) -> Dictionary:
	## Todo lo que se escribe en la imagen (también lo leen las pruebas): titular, final, cifras, regiones extremas y desafío.
	var est := motor.estado
	var cfg: Dictionary = datos["leyes"]["compartir_final"]
	var r := est.resultado_final
	var aprob := float(r.get("aprobacion", est.ind("aprobacion")))
	var valores: Dictionary = est.aprobacion_regional.duplicate()
	var nombres := {}
	for reg in datos["regiones"]:
		nombres[String(reg["id"])] = String(reg["nombre"])
	var ids: Array = valores.keys()
	ids.sort_custom(func(a: String, b: String) -> bool: return float(valores[a]) > float(valores[b]) or (float(valores[a]) == float(valores[b]) and a < b))
	var mejor := String(ids[0]) if not ids.is_empty() else ""
	var peor := String(ids[-1]) if not ids.is_empty() else ""
	var leyes := Desenlaces.leyes_del_periodo(motor).size()
	var lista: Array = cfg["titulares"][categoria(est.etapa, aprob, cfg)]
	var huella := est.calcular_huella()
	var titular := Idioma.t(String(lista[DesafioSemanal.fnv32(huella) % lista.size()])).format({"region_mejor": String(nombres.get(mejor, mejor)),
		"region_peor": String(nombres.get(peor, peor)), "aprobacion": Tema.pct(aprob), "leyes": str(leyes), "obras": str(est.obras_terminadas.size())})
	var epi := motor.mandato.epilogo()
	var total := est.promesas_campana.size()
	var c := {"diario": String(cfg["diario"]), "titular": titular, "final": Idioma.t(String(TITULOS.get(est.etapa, "Fin de partida"))),
		"epilogo": Idioma.t(String(epi.get("titulo", ""))), "valores": valores, "nombres": nombres, "mejor": mejor, "peor": peor,
		"cifras": [[Tema.pct(aprob), Idioma.t("aprobación final")], [Tema.miles(int(r.get("puntaje", 0))), Idioma.t("puntaje del legado")],
			[str(leyes), Idioma.t("leyes aprobadas")], [str(est.obras_terminadas.size()), Idioma.t("obras terminadas")],
			[Idioma.t("%d de %d") % [total - est.promesas_pendientes().size(), total], Idioma.t("promesas cumplidas")], [str(int(r.get("turnos", est.turno_actual))), Idioma.t("semanas de gobierno")]],
		"desafio": ""}
	if est.partido.get("desafio") is Dictionary:
		var d: Dictionary = est.partido["desafio"]
		var mod := DesafioSemanal.modificador(datos["leyes"], String(d["modificador"]))
		var cr: Dictionary = DesafioSemanal.crisis_programada(est.partido)  # v2: la crisis de la semana; el código entero va en el texto, no en la imagen
		c["desafio"] = Idioma.t("Desafío de la semana %s · %s") % [String(d["semana"]), Idioma.t(String(mod.get("nombre", d["modificador"])))] \
			+ ((" · " + CodigoDesafio.nombre_crisis(String(cr["tipo"]), datos["leyes"])) if not cr.is_empty() else "")
	return c


static func _texto(t: String, tam: int, color: Color, fuente: Font, pos: Vector2, ancho: float) -> Label:
	var l := Label.new()  # tamaños fijos (la imagen no sigue «Texto grande»): no usa Tema.etiqueta
	l.text = t
	l.add_theme_font_override("font", fuente)
	l.add_theme_font_size_override("font_size", tam)
	l.add_theme_color_override("font_color", color)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.position = pos
	l.size = Vector2(ancho, 0.0)
	return l


static func armar(c: Dictionary) -> Control:
	## Lienzo de 1080 × 1350 con todo el contenido (fondo, mapa, diario, cifras y pie).
	var raiz := Control.new()
	raiz.size = Vector2(TAM)
	var mapa := Control.new()
	mapa.size = Vector2(TAM)
	mapa.draw.connect(func() -> void: _dibujar(mapa, c))
	raiz.add_child(mapa)
	var tit := Tema.fuente_titulo()
	raiz.add_child(_texto(Idioma.t("MIS AÑOS EN LA MONEDA"), 52, Tema.ORO, tit, Vector2(48, 34), 984))
	raiz.add_child(_texto(Idioma.t("SIMULADOR POLÍTICO POR TURNOS · CHILE"), 20, Tema.TEXTO_SUAVE, tit, Vector2(50, 102), 900))
	var col := VBoxContainer.new()  # columna derecha: el diario, el final y las cifras
	col.position = Vector2(470, 176)
	col.size = Vector2(566, 1040)
	col.add_theme_constant_override("separation", 18)
	raiz.add_child(col)
	var diario := PanelContainer.new()
	var caja := Tema.caja(Tema.CREMA, 10)
	for lado in ["left", "right", "top", "bottom"]:
		caja.set("content_margin_" + lado, 26.0)
	diario.add_theme_stylebox_override("panel", caja)
	var dv := VBoxContainer.new()
	dv.add_theme_constant_override("separation", 10)
	diario.add_child(dv)
	var cab := _texto(c["diario"], 30, Tema.TINTA, TitularDiario.fuente_cabecera(), Vector2.ZERO, 0)
	cab.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	dv.add_child(cab)
	var regla := ColorRect.new()
	regla.color = Tema.TINTA
	regla.custom_minimum_size = Vector2(0, 3)
	dv.add_child(regla)
	dv.add_child(_texto(Idioma.t(String(c["titular"])).to_upper(), 46, Tema.TINTA, TitularDiario.fuente_titular(), Vector2.ZERO, 0))
	var baj := String(c["final"]) + ((": " + String(c["epilogo"])) if String(c["epilogo"]) not in ["", String(c["final"])] else "")
	dv.add_child(_texto(baj, 24, Tema.ROJO, TitularDiario.fuente_bajada(), Vector2.ZERO, 0))
	col.add_child(diario)
	var grilla := GridContainer.new()
	grilla.columns = 2
	grilla.add_theme_constant_override("h_separation", 16)
	grilla.add_theme_constant_override("v_separation", 14)
	for par in c["cifras"]:
		var v := VBoxContainer.new()
		v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		v.add_theme_constant_override("separation", 0)
		v.add_child(_texto(String(par[0]), 50, Tema.ORO, tit, Vector2.ZERO, 0))
		v.add_child(_texto(String(par[1]), 22, Tema.TEXTO_SUAVE, Tema.fuente_texto(500), Vector2.ZERO, 0))
		grilla.add_child(v)
	col.add_child(grilla)
	var nombres: Dictionary = c["nombres"]
	var valores: Dictionary = c["valores"]
	if String(c["mejor"]) != "":
		var reg := Idioma.t("Donde más te quieren: %s (%s)\nDonde menos: %s (%s)") % [String(nombres.get(c["mejor"], c["mejor"])), Tema.pct(float(valores[c["mejor"]])),
			String(nombres.get(c["peor"], c["peor"])), Tema.pct(float(valores[c["peor"]]))]
		col.add_child(_texto(reg, 24, Tema.TEXTO, Tema.fuente_texto(500), Vector2.ZERO, 0))
	if String(c["desafio"]) != "":
		col.add_child(_texto(String(c["desafio"]), 22, Tema.CREMA, tit, Vector2.ZERO, 0))
	var pie := VBoxContainer.new()  # pie anclado abajo: si el aviso ocupa dos líneas (inglés), sube en vez de pisar el enlace
	pie.add_theme_constant_override("separation", 6)
	pie.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	pie.offset_left = 48.0
	pie.offset_right = -48.0
	pie.offset_bottom = -30.0
	pie.grow_vertical = Control.GROW_DIRECTION_BEGIN
	raiz.add_child(pie)
	for par in [[Idioma.t("Obra de ficción satírica: diario, titular y personajes ficticios; cifras ilustrativas de una partida."), 16, Tema.TEXTO_SUAVE, Tema.fuente_texto(400)],
			[ReporteFallo.URL_ITCH.trim_prefix("https://"), 20, Tema.ORO, tit]]:
		var l := _texto(String(par[0]), int(par[1]), par[2], par[3], Vector2.ZERO, 0)
		l.custom_minimum_size.x = float(TAM.x - 96)
		pie.add_child(l)
	return raiz


static func _dibujar(ci: Control, c: Dictionary) -> void:
	## Fondo, cinta tricolor y mapa de Chile coloreado por la aprobación de cada región, con su escala.
	ci.draw_polygon(PackedVector2Array([Vector2.ZERO, Vector2(TAM.x, 0), Vector2(TAM), Vector2(0, TAM.y)]),
		PackedColorArray([Tema.OCEANO, Tema.OCEANO, Color("#071827"), Color("#071827")]))
	for i in range(3):
		ci.draw_rect(Rect2(50 + 70 * i, 140, 70, 8), [Tema.ROJO, Tema.CREMA, Tema.PANEL][i])
	if _geo.is_empty():
		_geo = Datos.leer_json("res://data/geo/regiones_mapa.json")
	if not (_geo is Dictionary) or not _geo.has("regiones"):
		return
	if _malla.is_empty():
		_malla = MapaGeometria.triangular(_geo, float(_geo["ancho_rel"]))
	var mallas: Dictionary = _malla["mallas"]
	var piezas: Dictionary = _malla["piezas"]
	var alto := 1000.0
	var ancho := float(_geo["ancho_rel"]) * alto * ESTIRAR
	var origen := Vector2(240.0 - ancho * 0.5, 180.0)
	var escala := Transform2D(0.0, Vector2(alto * ESTIRAR, alto), 0.0, origen)
	var valores: Dictionary = c["valores"]
	ci.draw_set_transform_matrix(Transform2D(0.0, Vector2(alto * ESTIRAR, alto), 0.0, origen + Vector2(6, 7)))
	for id in mallas:  # primero todas las sombras: una sombra no cae sobre la región vecina
		ci.draw_mesh(mallas[id], null, Transform2D.IDENTITY, Color(0, 0, 0, 0.35))
	ci.draw_set_transform_matrix(escala)
	for id in mallas:
		ci.draw_mesh(mallas[id], null, Transform2D.IDENTITY, Tema.color_aprobacion(float(valores.get(id, 50.0))))
	ci.draw_set_transform_matrix(Transform2D.IDENTITY)
	for id in piezas:
		for pieza in piezas[id]:
			var pts := PackedVector2Array()
			for p in pieza:
				pts.append(escala * p)
			if pts.size() > 1:
				pts.append(pts[0])
				ci.draw_polyline(pts, Color(1, 0.97, 0.9, 0.6), 1.5, true)
	for id in [c["mejor"], c["peor"]]:  # las dos regiones extremas, con filo dorado
		for pieza in piezas.get(id, []):
			var pts := PackedVector2Array()
			for p in pieza:
				pts.append(escala * p)
			if pts.size() > 1:
				pts.append(pts[0])
				ci.draw_polyline(pts, Tema.ORO, 3.0, true)
	var y := 1206.0  # escala de aprobación bajo el mapa (30 % a 60 %, como Tema.color_aprobacion)
	for k in range(60):
		ci.draw_rect(Rect2(60 + k * 6, y, 6, 14), Tema.color_aprobacion(30.0 + 30.0 * float(k) / 59.0))
	var f := Tema.fuente_texto(500)
	ci.draw_string(f, Vector2(60, y - 8), Idioma.t("Aprobación por región"), HORIZONTAL_ALIGNMENT_LEFT, -1, 18, Tema.TEXTO_SUAVE)
	ci.draw_string(f, Vector2(60, y + 34), "30 %", HORIZONTAL_ALIGNMENT_LEFT, -1, 16, Tema.TEXTO_SUAVE)
	ci.draw_string(f, Vector2(340, y + 34), "60 %", HORIZONTAL_ALIGNMENT_RIGHT, 80, 16, Tema.TEXTO_SUAVE)


static func generar(padre: Node, motor: MotorTurno, datos: Dictionary) -> Image:
	## La imagen del final del periodo (corrutina: usar con await).
	return await pintar(padre, armar(contenido(motor, datos)))


static func pintar(padre: Node, lienzo: Control, escala: float = 1.0) -> Image:
	## Dibuja `lienzo` fuera de pantalla y lo devuelve como imagen de TAM (corrutina: usar con await). `escala`: el lienzo mide TAM / escala
	## y se dibuja agrandado, con la letra nítida. Sin renderizador (modo headless) devuelve una imagen del tamaño correcto con el color de fondo.
	var vp := SubViewport.new()
	vp.size = TAM
	if escala != 1.0:
		vp.size_2d_override = Vector2i(Vector2(TAM) / escala)
		vp.size_2d_override_stretch = true
	vp.disable_3d = true
	vp.transparent_bg = false
	vp.gui_disable_input = true
	vp.render_target_update_mode = SubViewport.UPDATE_DISABLED
	vp.add_child(lienzo)
	padre.add_child(vp)
	var arbol := padre.get_tree()
	await arbol.process_frame  # los contenedores se ordenan antes de dibujar
	if is_instance_valid(vp):  # si el jugador dejó la pantalla mientras se dibujaba, el viewport ya no existe: imagen de fondo
		vp.render_target_update_mode = SubViewport.UPDATE_ONCE
		await arbol.process_frame
		await arbol.process_frame
	var vivo := is_instance_valid(vp)
	var con_render := vivo and DisplayServer.get_name() != "headless" and vp.get_texture() != null  # headless: renderizador vacío, sin píxeles que leer
	var img: Image = vp.get_texture().get_image() if con_render else null
	if vivo:
		vp.queue_free()
	if img == null or img.is_empty() or img.get_size() != TAM:
		img = Image.create(TAM.x, TAM.y, false, Image.FORMAT_RGBA8)
		img.fill(Tema.OCEANO)
	return img


static func nombre_archivo(base: String = "mis_anos_en_la_moneda") -> String:
	return base + "_%s.png" % Time.get_datetime_string_from_system(false).replace(":", "-").replace("T", "_")


static func guardar_en(img: Image, carpeta: String, nombre: String) -> String:
	## Guarda la imagen en `carpeta` (la crea si falta); devuelve la ruta o "" si no se pudo.
	if img == null or carpeta == "" or DirAccess.make_dir_recursive_absolute(carpeta) not in [OK, ERR_ALREADY_EXISTS]:
		return ""
	var ruta := carpeta.path_join(nombre)
	return ruta if img.save_png(ruta) == OK else ""


static func guardar(img: Image, avisar: Callable, base: String = "mis_anos_en_la_moneda") -> void:
	## «Guardar imagen» según la plataforma: web, descarga del navegador; Windows, diálogo del sistema; si no, la carpeta Imágenes
	## o, como último recurso, la carpeta del juego (user://imagenes).
	if img == null or not avisar.is_valid():  # la pantalla se cerró mientras se dibujaba: no queda una imagen vacía en el disco
		return
	var nombre := nombre_archivo(base)
	if OS.has_feature("web"):
		JavaScriptBridge.download_buffer(img.save_png_to_buffer(), nombre, "image/png")
		avisar.call(Idioma.t("Imagen descargada: búscala en las descargas del navegador."))
		return
	if OS.has_feature("pc") and DisplayServer.has_feature(DisplayServer.FEATURE_NATIVE_DIALOG_FILE):
		DisplayServer.file_dialog_show(Idioma.t("Guardar imagen"), OS.get_system_dir(OS.SYSTEM_DIR_PICTURES), nombre, false, DisplayServer.FILE_DIALOG_MODE_SAVE_FILE,
			PackedStringArray([Idioma.t("*.png ; Imagen PNG")]), func(ok: bool, rutas: PackedStringArray, _filtro: int) -> void:
				if ok and not rutas.is_empty():
					var r := rutas[0] if rutas[0].ends_with(".png") else rutas[0] + ".png"
					avisar.call(Idioma.t("Imagen guardada.") if img.save_png(r) == OK else Idioma.t("No se pudo guardar la imagen ahí. Prueba otra carpeta.")))
		return
	var ruta := guardar_en(img, OS.get_system_dir(OS.SYSTEM_DIR_PICTURES).path_join("Mis Años en La Moneda") if OS.get_system_dir(OS.SYSTEM_DIR_PICTURES) != "" else "", nombre)
	if ruta == "":
		ruta = guardar_en(img, "user://imagenes", nombre)
	avisar.call((Idioma.t("Imagen guardada en ") + ProjectSettings.globalize_path(ruta)) if ruta != "" else Idioma.t("No se pudo guardar la imagen."))


static func boton(padre: Node, motor: MotorTurno, datos: Dictionary, avisar: Callable) -> Button:
	## Botón «Guardar imagen» de la pantalla de fin: genera la imagen y la guarda.
	var b := Tema.boton(Idioma.t("Guardar imagen para compartir"), Tema.ORO, Tema.TINTA, 14, 48)
	b.name = "GuardarImagen"
	b.pressed.connect(func() -> void:
		b.disabled = true
		var img: Image = await generar(padre, motor, datos)
		if is_instance_valid(b):
			guardar(img, avisar)
			b.disabled = false)
	return b
