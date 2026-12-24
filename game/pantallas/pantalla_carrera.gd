class_name PantallaCarrera
extends Control
## Modo «Carrera desde cero» (§R15, docs/DISENO_CARRERA_POLITICA.md; dueño, 22-dic-2026: «empezar desde mayor de edad, sacar carreras,
## estudiar y de hay postular a cargos publicos o trabajar en el sector privado, generando una verdadera historia»). Un semestre por toque:
## tu vida (indicadores, situación, evento del semestre, campaña, foco) y tu historia. Las hojas (estudios, trabajo, partido, candidaturas)
## se abren encima con «Volver» (también Atrás). Al inscribir la candidatura presidencial emite `a_presidencia` con el resumen de la vida.

signal guardar
signal a_presidencia(resumen: Dictionary)
signal al_menu

const CANAL := 8  # ancho reservado a la derecha para la barra de desplazamiento

var datos: Dictionary = {}
var vida: CarreraVida  # null: formulario de inicio
var semilla: int = 0
var _pestana := "vida"
var foco_sel := ""  # foco elegido en la tarjeta del semestre
var _origen := "medios"
var _cuerpo: VBoxContainer
var _cabecera: VBoxContainer
var _pie: Button
var _hoja: Control
var _nombre: LineEdit
var _region: OptionButton
var _toast: Toast
var semestre := CarreraSemestre.new()  # foto de antes del último semestre: el cambio que se muestra
var _desliza: ScrollContainer
var _marco: MarginContainer
var _vistas: Dictionary = {}  # entradas que ya se animaron: volver a dibujar no las repite
var _foco_tocado := ""
var _cuadro_pie := -1  # cuadro del último toque del pie: dos toques en el mismo cuadro cuentan como uno
var _logros_nuevos: Variant = null  # logros de la vida que el epílogo guardó por primera vez (se calcula una sola vez)


func _ready() -> void:
	add_child(FilasUI.capa_opaca())
	var mc := MarginContainer.new()
	mc.set_anchors_preset(Control.PRESET_FULL_RECT)
	_margenes(mc, 116)
	add_child(mc)
	_marco = mc
	var col := FilasUI.col(10)
	mc.add_child(col)
	_cabecera = FilasUI.col(4)
	col.add_child(_con_canal(_cabecera))
	_cuerpo = FilasUI.col(10)
	_desliza = _lista(_cuerpo)
	col.add_child(_desliza)
	_pie = FilasUI.boton_pie("", 760.0)
	_pie.name = "BotonCarrera"
	_pie.pressed.connect(_al_pie)
	add_child(_pie)
	_toast = Toast.new()
	add_child(_toast)
	_redibujar()


static func _margenes(mc: MarginContainer, abajo: int) -> void:
	## Márgenes de la columna; a la derecha queda un canal (CANAL) para la barra de desplazamiento, fuera de las tarjetas.
	var lado := int(Disposicion.lado(16.0, 760.0)) if Disposicion.activa() else 16
	mc.add_theme_constant_override("margin_left", lado)
	mc.add_theme_constant_override("margin_right", lado - CANAL)
	mc.add_theme_constant_override("margin_top", int(Tema.margen_superior(16.0)))
	mc.add_theme_constant_override("margin_bottom", abajo)


static func _con_canal(c: Control) -> MarginContainer:
	var m := MarginContainer.new()
	m.add_theme_constant_override("margin_right", CANAL)
	m.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	m.add_child(c)
	return m


static func _lista(contenido: Control) -> ScrollContainer:
	## Lista con la barra delgada, del color del panel y en su canal (la gris de fábrica tapaba el borde de las tarjetas).
	var sc := FilasUI.scroll(_con_canal(contenido))
	var vb := sc.get_v_scroll_bar()
	vb.custom_minimum_size.x = 4.0
	vb.add_theme_stylebox_override("scroll", StyleBoxEmpty.new())
	for e in ["grabber", "grabber_highlight", "grabber_pressed"]:
		var sb := Tema.caja(Tema.PANEL.lightened(0.18), 2)
		sb.content_margin_left = 2
		sb.content_margin_right = 2
		vb.add_theme_stylebox_override(e, sb)
	return sc


func es_nueva(clave: String) -> bool:
	## Verdadero la primera vez que se muestra algo en esta pantalla.
	if _vistas.has(clave):
		return false
	_vistas[clave] = true
	return true


func elegir_foco(k: String) -> void:
	if k == foco_sel:
		return
	foco_sel = k
	_foco_tocado = k
	_redibujar()


func redibujar() -> void:
	## Vuelve a pintar la pantalla con el estado actual (las tarjetas lo piden al elegir foco).
	_redibujar()


func _redibujar() -> void:
	for n in _cabecera.get_children() + _cuerpo.get_children():
		if n == _nombre or n == _region:
			n.get_parent().remove_child(n)  # el formulario de inicio conserva lo escrito al redibujar
		else:
			(n as Control).visible = false  # lo que se va no ocupa lugar ni recibe otro toque en este cuadro
			n.queue_free()
	if vida == null:
		_inicio()
		return
	for c in CarreraCabecera.crear(self):
		_cabecera.add_child(c)
	var tabs := HBoxContainer.new()
	tabs.name = "Pestanas"
	tabs.add_theme_constant_override("separation", 8)
	for t in [["vida", "Tu vida", "personas"], ["historia", "Tu historia", "libro"]]:
		tabs.add_child(_boton_pestana(String(t[0]), Idioma.t(String(t[1])), String(t[2])))
	_cabecera.add_child(tabs)
	if _pestana == "historia":
		_historia()
	else:
		_vida()
	_foco_tocado = ""
	_pintar_pie()


func _boton_pestana(id: String, texto: String, icono: String) -> Button:
	var activa := _pestana == id
	var b := Tema.boton_secundario("", Tema.ORO if activa else Tema.CREMA)
	b.name = "Pestana_%s" % id
	b.accessibility_name = texto
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var h := HBoxContainer.new()
	h.set_anchors_preset(Control.PRESET_FULL_RECT)
	h.alignment = BoxContainer.ALIGNMENT_CENTER
	h.mouse_filter = Control.MOUSE_FILTER_IGNORE
	h.add_theme_constant_override("separation", 8)
	var ic := CarreraIcono.crear(icono, Tema.ORO if activa else Tema.TEXTO_SUAVE, 18.0)
	h.add_child(ic)
	h.add_child(Tema.etiqueta_corta(texto, Tema.tam_corta(14), Tema.ORO if activa else Tema.CREMA, true))
	b.add_child(h)
	if activa:
		for e in ["normal", "hover"]:
			b.add_theme_stylebox_override(e, Tema.caja(Tema.PANEL, 14, Tema.ORO, 1))
	b.pressed.connect(func() -> void:
		if _pestana == id:
			return
		_pestana = id
		_desliza.scroll_vertical = 0
		_redibujar()
		CarreraAnimar.pestana(_cabecera.get_node("Pestanas/Pestana_%s" % id) as Control)
		Movimiento.escalonar(_cuerpo, 0.0, 0.03, 8))
	return b


func _inicio() -> void:
	_cabecera.add_child(Tema.etiqueta(Idioma.t("Carrera desde cero"), FilasUI.TAM_TITULO_PANTALLA, Tema.TEXTO, true))
	if _nombre == null:
		_nombre = Tema.campo(Idioma.t("Nombre y apellido"), int(datos["carrera_vida"]["largo_nombre_max"]))
		_nombre.name = "NombreCarrera"
		_region = CarreraHojas.selector_region(datos)
	for c in CarreraHojas.inicio(datos, _nombre, _region, func(o: String) -> void:
			_origen = o
			_redibujar(), _origen):
		_cuerpo.add_child(c)
	_pie.text = Idioma.t("Empezar a los 18 años")
	_pie.disabled = false
	_pie.visible = true


func _vida() -> void:
	if vida.terminada():
		_tarjeta_fin()
	var t := int(vida.st["t"])
	if String(vida.st["pendiente"]) != "":
		_tarjeta(CarreraTarjetas.evento(self), Tema.ORO, "evento", "%s_%d" % [String(vida.st["pendiente"]), t])
	elif String(vida.st["votacion"]) != "":
		_tarjeta(CarreraTarjetas.votacion(self), Tema.ORO, "votacion", "%s_%d" % [String(vida.st["votacion"]), t])
	elif not (vida.st["oferta"] as Dictionary).is_empty():
		_tarjeta(CarreraTarjetasVida.oferta(self), Tema.ORO, "oferta", str(t))
	elif String(vida.st["interpelacion"]) != "":
		_tarjeta(CarreraTarjetasVida.interpelacion(self), Tema.BAJA, "interpelacion", str(t))
	var res: Dictionary = vida.st["resultado"]
	if not res.is_empty() and int(res["t"]) >= t - 1:
		var gano := bool(res["gano"])
		var clave := "%s_%d_%s" % [String(res["cargo"]), int(res["t"]), str(res.has("segunda"))]
		if _tarjeta(CarreraTarjetas.resultado(self, res), Tema.bien() if gano else Tema.PANEL.lightened(0.2), "resultado", clave) and is_inside_tree():
			Feedback.sonar("urna")
			if gano and not vida.terminada():
				Particulas.lanzar(get_tree(), "eleccion", 70, 2.2)
	if CarreraPolitica.en_campana(vida) and String(vida.st["pendiente"]) == "":
		_tarjeta(CarreraTarjetas.campana(self), Tema.ORO, "campana", "%d_%d" % [t, int(vida.st["candidatura"].get("vuelta", 1))])
	_tarjeta(CarreraIndicadores.tarjeta(self))
	_novedades()
	if CarreraTarjetasVida.GOBIERNO.has(String(vida.st["cargo"])):
		_tarjeta(CarreraTarjetasVida.mandato(self), Color(0, 0, 0, 0), "mandato", String(vida.st["cargo"]) + str(vida.st["cargo_hasta"]))
	elif not (vida.st["mandato"] as Dictionary).is_empty():
		_tarjeta(CarreraTarjetas.mandato(self), Color(0, 0, 0, 0), "mandato", String(vida.st["cargo"]) + str(vida.st["cargo_hasta"]))
	_tarjeta(CarreraTarjetas.situacion(self))
	if vida.bloqueo() == "":
		_tarjeta(CarreraTarjetas.foco(self))
		if _foco_tocado != "":
			var fb := _cuerpo.find_child("Foco_" + _foco_tocado, true, false)
			CarreraAnimar.golpe(fb.find_child("Medallon", true, false) as Control if fb != null else null)
	var cal := CarreraTextos.tr_f("Próximas inscripciones: municipales y regionales a los %d años; presidencial y parlamentarias a los %d.", [vida.edad(CarreraPolitica.proxima_inscripcion(vida, "municipal")), vida.edad(CarreraPolitica.proxima_inscripcion(vida, "presidencial"))])
	_cuerpo.add_child(Tema.etiqueta(cal, 12, Tema.TEXTO_SUAVE))
	_cuerpo.add_child(FilasUI.nota(Idioma.t("Personas, comunas, montos y rivales ficticios; cifras ilustrativas. Instituciones y requisitos de los cargos, reales.")))


func _novedades() -> void:
	var hijos := CarreraTarjetas.novedades(self)
	if hijos.is_empty():
		return
	_tarjeta(hijos)
	var n := (vida.st["historia"] as Array).size()
	var i := 0
	for h in hijos:  # la más nueva es la 0: solo entran las que aún no se habían visto
		if not String((h as Node).name).begins_with("Novedad_"):
			continue
		if es_nueva("hecho_%d_%d" % [vida.get_instance_id(), n - 1 - i]):
			CarreraAnimar.novedad(h as Control, float(i) * 0.07, bool((h as Node).get_meta("hito")))
		i += 1


func _tarjeta(hijos: Array, borde: Color = Color(0, 0, 0, 0), tipo: String = "", clave: String = "") -> bool:
	## Agrega una tarjeta. Con `tipo` y `clave` tiene entrada propia, una sola vez; devuelve si esta era la primera.
	var col := FilasUI.col(8)
	col.name = "Contenido"
	for h in hijos:
		col.add_child(h)
	var t := FilasUI.tarjeta(CarreraHojas._margen(col), Tema.PANEL, borde)
	_cuerpo.add_child(t)
	if tipo == "" or not es_nueva("%d_%s_%s" % [vida.get_instance_id(), tipo, clave]):
		return false
	if tipo != "mandato":
		_desliza.scroll_vertical = 0  # lo nuevo está arriba: se ve su entrada
	CarreraAnimar.tarjeta(t, tipo)
	return true


func _tarjeta_fin() -> void:
	var pres := String(vida.st["fin"]) == "presidencia"
	if not pres:  # §R15c: retiro (cuando quisiste o a los 80): epílogo de la vida y sus logros
		var r := CarreraEpilogo.resumen(vida)
		if _logros_nuevos == null:
			_logros_nuevos = CarreraTarjetasVida.registrar_logros(r, datos["carrera_vida"])
		var hijos := CarreraTarjetasVida.epilogo(r, datos["carrera_vida"], _logros_nuevos)
		var cara := CarreraCabecera.marco(CarreraCabecera.rostro("jugador|" + String(vida.inicio["nombre"]), vida.edad(), 3, "busto", "contento"), true)
		cara.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		hijos.push_front(cara)
		if _tarjeta(hijos, Tema.ORO, "epilogo") and is_inside_tree():
			Feedback.sonar("logro")
			Particulas.lanzar(get_tree(), "legado", 50, 2.6)
		return
	var d := Tema.etiqueta(Idioma.t("Tu historia, tu partido y tu reputación te acompañan a la campaña presidencial. Si ganas, gobiernas el mandato de siempre."), 13, Tema.TEXTO)
	if _tarjeta([CarreraTarjetas.titular("reputacion", Idioma.t("Camino a La Moneda"), Idioma.t("Tu candidatura presidencial está inscrita")), d], Tema.ORO, "resultado", "presidencia") and is_inside_tree():
		Feedback.sonar("fanfarria")
		Particulas.lanzar(get_tree(), "tricolor", 70, 2.4)


func _historia() -> void:
	## Resumen de la vida y los hechos por capítulos (de lo más reciente a lo más antiguo).
	var res: Array = [CarreraTarjetas.titular("libro", "", Idioma.t("Tu vida en resumen"))]
	for l in CarreraHistoria.resumen(vida, datos):
		res.append(CarreraTarjetas.linea("mirar", l))
	_tarjeta(res, Tema.ORO)
	var h: Array = vida.st["historia"]
	var cap := ""
	for i in range(h.size() - 1, -1, -1):
		var c := CarreraHistoria.capitulo(vida.edad(int(h[i]["t"])))
		if c != cap:
			cap = c
			var et := Tema.etiqueta(c, 15, Tema.ORO, true)
			et.name = "Capitulo"
			_cuerpo.add_child(et)
		_cuerpo.add_child(CarreraHistoriaUI.hecho(CarreraTextos.linea_historia(vida, datos, h[i]), h[i], i == h.size() - 1, i == 0))


func _pintar_pie() -> void:
	_pie.visible = not CarreraPolitica.en_campana(vida) or _pestana == "historia" or String(vida.st["pendiente"]) != ""
	_marco.add_theme_constant_override("margin_bottom", 116 if _pie.visible else 24)
	_pie.disabled = false
	match vida.bloqueo():
		"fin":
			_pie.text = Idioma.t("Ir a la campaña presidencial") if String(vida.st["fin"]) == "presidencia" else Idioma.t("Volver al menú")
		"decision_pendiente":
			_pie.text = Idioma.t("Decide primero qué hacer")
			_pie.disabled = true
		"votacion_pendiente":
			_pie.text = Idioma.t("Vota primero el proyecto en sala")
			_pie.disabled = true
		"oferta_pendiente":
			_pie.text = Idioma.t("Responde la oferta del gobierno")
			_pie.disabled = true
		"interpelacion_pendiente":
			_pie.text = Idioma.t("Responde la interpelación")
			_pie.disabled = true
		"en_campana":
			_pie.text = Idioma.t("Juega tu campaña")
			_pie.disabled = true
		_:
			_pie.text = Idioma.t("Siguiente semestre")
	if _pie.has_meta("_halo_panel"):  # apagado no llama la atención
		(_pie.get_meta("_halo_panel") as Control).visible = not _pie.disabled


func _al_pie() -> void:
	if _cuadro_pie == Engine.get_process_frames():
		return
	_cuadro_pie = Engine.get_process_frames()
	if vida == null:
		var o: Dictionary = {"nombre": _nombre.text, "region": String(_region.get_item_metadata(_region.selected)), "origen": _origen}
		vida = CarreraVida.crear(datos["carrera_vida"], datos["coalicion"], semilla, o)
		for n in [_nombre, _region]:
			if n.get_parent() != null:
				n.get_parent().remove_child(n)
			n.queue_free()
		_nombre = null
		_desliza.scroll_vertical = 0
		guardar.emit()
		_redibujar()
		return
	if vida.terminada():
		if String(vida.st["fin"]) == "presidencia":
			a_presidencia.emit(CarreraPresidencia.resumen_presidencial(vida, datos["leyes"]))
		else:
			al_menu.emit()
		return
	var antes := CarreraSemestre.foto(vida)
	hacer(func() -> Dictionary:
		var r := vida.avanzar_semestre(foco_sel)
		if bool(r["ok"]):
			semestre.fijar(vida, antes)
			_desliza.scroll_vertical = 0
			Feedback.sonar("pagina")
		return r)
	if semestre.recien(vida):
		CarreraAnimar.paso(self, _cabecera)


func hacer(accion: Callable) -> void:
	## Ejecuta una acción de la simulación; si vale, guarda, cierra la hoja y redibuja; si no, muestra la razón.
	var r: Dictionary = accion.call()
	if not bool(r.get("ok", false)):
		_avisar(CarreraTextos.razon(vida, String(r.get("razon", ""))))
		return
	guardar.emit()
	cerrar_hoja()
	_redibujar()


func _avisar(texto: String) -> void:
	## El aviso va abajo, sobre el botón: arriba tapaba el título de la tarjeta que pide decidir. Muestra la razón entera.
	_toast.mostrar(texto)
	_toast.max_lines_visible = -1
	_toast.text_overrun_behavior = TextServer.OVERRUN_NO_TRIMMING
	_toast.size = Vector2(350, 30)
	_toast.position = Vector2((size.x - 350.0) * 0.5, size.y - 118.0 - _toast.get_combined_minimum_size().y)


func abrir_hoja(tipo: String, a: String = "", b: String = "") -> void:
	## Hoja a pantalla completa (estudios, pagos, trabajo, partido, candidaturas) con «Volver»; Atrás también la cierra.
	cerrar_hoja()
	_hoja = FilasUI.capa_opaca()
	_hoja.name = "HojaCarrera"
	_hoja.set_meta("atras", cerrar_hoja)
	var mc := MarginContainer.new()
	mc.set_anchors_preset(Control.PRESET_FULL_RECT)
	_margenes(mc, 24)
	_hoja.add_child(mc)
	var col := FilasUI.col(10)
	mc.add_child(col)
	var titulos := {"estudios": "Estudios", "pagos": "Financiamiento", "trabajo": "Empleo", "partido": "Partido", "candidaturas": "Candidaturas",
		"red": "Tu red", "region": "Región", "comision": "Comisiones", "proyecto": "Proyecto regional", "gobierno": "Gobierno", "fundar": "Tu propio partido",
		"retiro": "Retiro", "distritos": "Distrito"}
	var iconos := {"pagos": "dinero", "comision": "personas", "proyecto": "obra", "fundar": "partido", "distritos": "region"}
	var cab := HBoxContainer.new()
	cab.add_theme_constant_override("separation", 12)
	cab.add_child(CarreraIcono.medallon(String(iconos.get(tipo, tipo)), Tema.ORO, 38.0, true))
	var tit := Tema.etiqueta(Idioma.t(String(titulos[tipo])), FilasUI.TAM_TITULO_PANTALLA, Tema.TEXTO, true)
	tit.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tit.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	cab.add_child(tit)
	col.add_child(cab)
	var lista := FilasUI.col(8)
	col.add_child(_lista(lista))
	var filas: Array[Control] = []
	match tipo:
		"estudios":
			filas = CarreraHojas.estudios(vida, func(c: String, i: String) -> void: abrir_hoja("pagos", c, i))
		"pagos":
			filas = CarreraHojas.pagos(vida, a, b, hacer)
		"trabajo":
			filas = CarreraHojasVida.empresa(vida, hacer)
			filas.append_array(CarreraHojas.trabajos(vida, hacer))
		"partido":
			filas = CarreraHojasVida.partido(vida, hacer, abrir_hoja)
			filas.append_array(CarreraHojas.partidos(vida, datos, hacer))
		"candidaturas":
			filas = CarreraHojasCargo.candidaturas(vida, hacer)
		"red":
			filas = CarreraHojasCargo.red(vida, datos)
		"region":
			filas = CarreraHojasCargo.region(vida, datos, hacer, abrir_hoja)
		"distritos":
			filas = CarreraHojasVida.distritos(vida, datos, a, hacer)
		"gobierno":
			filas = CarreraHojasVida.gobierno(vida, datos, hacer)
		"fundar":
			filas = CarreraHojasVida.fundar(vida, hacer)
		"retiro":
			filas = CarreraHojasVida.retiro(vida, datos, hacer)
		"comision":
			filas = CarreraHojasCargo.comisiones(vida, hacer)
		"proyecto":
			filas = CarreraHojasCargo.proyectos(vida, hacer)
	for f in filas:
		lista.add_child(f)
	var volver := Tema.boton(Idioma.t("Volver"), Tema.OCEANO.lightened(0.14), Tema.TEXTO, 14, 48)
	volver.name = "VolverHoja"
	volver.pressed.connect(cerrar_hoja)
	col.add_child(_con_canal(volver))
	add_child(_hoja)
	move_child(_toast, get_child_count() - 1)
	Feedback.sonar("panel")
	Movimiento.deslizar(mc, Vector2(0, 22))
	Movimiento.escalonar(lista, 0.04, 0.03, 9)
	CarreraAnimar.golpe(cab.get_child(0) as Control, 0.05)


func cerrar_hoja() -> void:
	if _hoja != null and is_instance_valid(_hoja):
		_hoja.queue_free()
	_hoja = null


func _exit_tree() -> void:
	for n in [_nombre, _region]:  # el formulario de inicio puede quedar suelto (fuera del árbol) entre dos redibujos
		if n != null and is_instance_valid(n) and n.get_parent() == null:
			n.free()
