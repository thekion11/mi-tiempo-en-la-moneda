class_name PantallaCarrera
extends Control
## Modo «Carrera desde cero» (§R15, docs/DISENO_CARRERA_POLITICA.md; dueño, 22-dic-2026: «empezar desde mayor de edad, sacar carreras,
## estudiar y de hay postular a cargos publicos o trabajar en el sector privado, generando una verdadera historia»). Un semestre por toque:
## tu vida (indicadores, situación, evento del semestre, campaña, foco) y tu historia. Las hojas (estudios, trabajo, partido, candidaturas)
## se abren encima con «Volver» (también Atrás). Al inscribir la candidatura presidencial emite `a_presidencia` con el resumen de la vida.

signal guardar
signal a_presidencia(resumen: Dictionary)
signal al_menu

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
var _logros_nuevos: Variant = null  # logros de la vida que el epílogo guardó por primera vez (se calcula una sola vez)
var desde := "adulto"  # §R24: «liceo» (a los 14) o «adulto» (a los 18), elegido en el inicio
var tipo_liceo := "ch"  # §R24: científico-humanista o técnico-profesional
var anuario := false  # §R24: recién graduado, se muestra la página del anuario hasta «Cumplir 18 años»
var ceal_sel: Dictionary = {}  # §R24: rol, propuesta y gesto elegidos para el centro de estudiantes
var foco_liceo := ""  # §R24: foco elegido en el semestre del liceo


func _ready() -> void:
	add_child(FilasUI.capa_opaca())
	var mc := MarginContainer.new()
	mc.set_anchors_preset(Control.PRESET_FULL_RECT)
	for lado in ["left", "right"]:
		mc.add_theme_constant_override("margin_" + lado, Disposicion.lado(16.0, 760.0) if Disposicion.activa() else 16)
	mc.add_theme_constant_override("margin_top", int(Tema.margen_superior(16.0)))
	mc.add_theme_constant_override("margin_bottom", 116)
	add_child(mc)
	var col := FilasUI.col(10)
	mc.add_child(col)
	_cabecera = FilasUI.col(4)
	col.add_child(_cabecera)
	_cuerpo = FilasUI.col(10)
	col.add_child(FilasUI.scroll(_cuerpo))
	_pie = FilasUI.boton_pie("", 760.0)
	_pie.name = "BotonCarrera"
	_pie.pressed.connect(_al_pie)
	add_child(_pie)
	_toast = Toast.new()
	add_child(_toast)
	_redibujar()


func redibujar() -> void:
	## Vuelve a pintar la pantalla con el estado actual (las tarjetas lo piden al elegir foco).
	_redibujar()


func _redibujar() -> void:
	for n in _cabecera.get_children() + _cuerpo.get_children():
		if n == _nombre or n == _region:
			n.get_parent().remove_child(n)  # el formulario de inicio conserva lo escrito al redibujar
		else:
			n.queue_free()
	if vida == null:
		_inicio()
		return
	_cabecera.add_child(Tema.etiqueta(String(vida.inicio["nombre"]) if String(vida.inicio["nombre"]) != "" else Idioma.t("Tu carrera"), 22, Tema.TEXTO, true))
	var liceo := CarreraLiceo.en_liceo(vida) or anuario
	_cabecera.add_child(Tema.etiqueta_corta(CarreraLiceoUI.cabecera(vida) if liceo else CarreraTextos.semestre(vida), 13, Tema.ORO, false, 600))
	var tabs := HBoxContainer.new()
	tabs.add_theme_constant_override("separation", 8)
	for t in [["vida", "Tu vida"], ["historia", "Tu historia"]]:
		var b := Tema.boton_secundario(Idioma.t(String(t[1])), Tema.ORO if _pestana == t[0] else Tema.CREMA)
		b.name = "Pestana_%s" % t[0]
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.pressed.connect(func() -> void:
			_pestana = String(t[0])
			_redibujar())
		tabs.add_child(b)
	_cabecera.add_child(tabs)
	if _pestana == "historia":
		_historia()
	elif liceo:
		_liceo()
	else:
		_vida()
	_pintar_pie()


func _inicio() -> void:
	_cabecera.add_child(Tema.etiqueta(Idioma.t("Carrera desde cero"), FilasUI.TAM_TITULO_PANTALLA, Tema.TEXTO, true))
	if _nombre == null:
		_nombre = Tema.campo(Idioma.t("Nombre y apellido"), int(datos["carrera_vida"]["largo_nombre_max"]))
		_nombre.name = "NombreCarrera"
		_region = CarreraHojas.selector_region(datos)
	for c in CarreraLiceoUI.inicio(self):
		_cuerpo.add_child(c)
	for c in CarreraHojas.inicio(datos, _nombre, _region, func(o: String) -> void:
			_origen = o
			_redibujar(), _origen, desde == "liceo"):
		_cuerpo.add_child(c)
	_pie.text = CarreraLiceoUI.tx("inicio.boton") if desde == "liceo" else Idioma.t("Empezar a los 18 años")
	_pie.disabled = false
	_pie.visible = true


func _vida() -> void:
	if vida.terminada():
		_tarjeta_fin()
	if String(vida.st["pendiente"]) != "":
		_tarjeta(CarreraTarjetas.evento(self), Tema.ORO)
	elif String(vida.st["votacion"]) != "":
		_tarjeta(CarreraTarjetas.votacion(self), Tema.ORO)
	elif not (vida.st["oferta"] as Dictionary).is_empty():
		_tarjeta(CarreraTarjetasVida.oferta(self), Tema.ORO)
	elif String(vida.st["interpelacion"]) != "":
		_tarjeta(CarreraTarjetasVida.interpelacion(self), Tema.ORO)
	var res: Dictionary = vida.st["resultado"]
	if not res.is_empty() and int(res["t"]) >= int(vida.st["t"]) - 1:
		_tarjeta(CarreraTarjetas.resultado(self, res))
	if CarreraPolitica.en_campana(vida) and String(vida.st["pendiente"]) == "":
		_tarjeta(CarreraTarjetas.campana(self), Tema.ORO)
	_tarjeta(CarreraTarjetas.indicadores(self))
	if CarreraTarjetasVida.GOBIERNO.has(String(vida.st["cargo"])):
		_tarjeta(CarreraTarjetasVida.mandato(self))
	elif not (vida.st["mandato"] as Dictionary).is_empty():
		_tarjeta(CarreraTarjetas.mandato(self))
	_tarjeta(CarreraTarjetas.situacion(self))
	if vida.bloqueo() == "":
		_tarjeta(CarreraTarjetas.foco(self))
	var cal := CarreraTextos.tr_f("Próximas inscripciones: municipales y regionales a los %d años; presidencial y parlamentarias a los %d.", [vida.edad(CarreraPolitica.proxima_inscripcion(vida, "municipal")), vida.edad(CarreraPolitica.proxima_inscripcion(vida, "presidencial"))])
	_cuerpo.add_child(Tema.etiqueta(cal, 12, Tema.TEXTO_SUAVE))
	_cuerpo.add_child(FilasUI.nota(Idioma.t("Personas, comunas, montos y rivales ficticios; cifras ilustrativas. Instituciones y requisitos de los cargos, reales.")))


func _liceo() -> void:
	## §R24: el liceo (infancia, semestres, centro de estudiantes, PAES, graduación) y, recién graduado, el anuario.
	if anuario:
		_tarjeta(CarreraLiceoUI.anuario(self), Tema.ORO)
		return
	var L: Dictionary = vida.st["liceo"]
	match String(L["fase"]):
		"infancia":
			_tarjeta(CarreraLiceoUI.escena(self), Tema.ORO)
			return
		"graduacion":
			_tarjeta(CarreraLiceoUI.graduacion(self), Tema.ORO)
			_tarjeta(CarreraLiceoUI.libreta(vida))
			return
	_tarjeta(CarreraLiceoUI.libreta(vida))
	if String(L["evento"]) != "":
		_tarjeta(CarreraLiceoUI.escena(self), Tema.ORO)
	if String(L["pregunta"]) != "":
		_tarjeta(CarreraLiceoUI.pregunta(self, String(L["pregunta"]), CarreraLiceoUI.tx("clase.titulo", vida)), Tema.ORO)
	elif int(L["ultima"].get("sem", -1)) == int(L["sem"]) and not (L["paes"].get("preguntas", []) as Array).has(String(L["ultima"]["id"])):
		_tarjeta([FilasUI.titulo(CarreraLiceoUI.tx("clase.titulo", vida))] + CarreraLiceoUI.explicacion(vida))
	if int(L["sem"]) == int(vida.cat_liceo["ceal"]["semestre"]):
		_tarjeta(CarreraLiceoPaesUI.ceal(self), Tema.ORO)
	if int(L["sem"]) == int(vida.cat_liceo["paes"]["semestre"]):
		_tarjeta(CarreraLiceoPaesUI.paes(self), Tema.ORO)
	_tarjeta(CarreraLiceoUI.puntajes(vida))
	_tarjeta(CarreraLiceoUI.focos(self))
	_cuerpo.add_child(FilasUI.nota(CarreraLiceoUI.tx("nota", vida)))


func pie_boton() -> Button:
	## El botón de abajo (CarreraLiceoUI.pie lo rotula en el liceo).
	return _pie


func _tarjeta(hijos: Array, borde: Color = Color(0, 0, 0, 0)) -> void:
	var col := FilasUI.col(6)
	for h in hijos:
		col.add_child(h)
	_cuerpo.add_child(FilasUI.tarjeta(CarreraHojas._margen(col), Tema.PANEL, borde))


func _tarjeta_fin() -> void:
	var pres := String(vida.st["fin"]) == "presidencia"
	if not pres:  # §R15c: retiro (cuando quisiste o a los 80): epílogo de la vida y sus logros
		var r := CarreraEpilogo.resumen(vida)
		if _logros_nuevos == null:
			_logros_nuevos = CarreraTarjetasVida.registrar_logros(r, datos["carrera_vida"])
		_tarjeta(CarreraTarjetasVida.epilogo(r, datos["carrera_vida"], _logros_nuevos), Tema.ORO)
		return
	var t := Idioma.t("Tu candidatura presidencial está inscrita") if pres else Idioma.t("Tu carrera terminó")
	var d := Idioma.t("Tu historia, tu partido y tu reputación te acompañan a la campaña presidencial. Si ganas, gobiernas el mandato de siempre.") if pres else Idioma.t("Te retiras de la vida pública. Tu historia queda escrita.")
	_tarjeta([Tema.etiqueta(t, 17, Tema.ORO, true), Tema.etiqueta(d, 13, Tema.TEXTO)], Tema.ORO)


func _historia() -> void:
	## Resumen de la vida y los hechos por capítulos (de lo más reciente a lo más antiguo).
	var res: Array = [FilasUI.titulo(Idioma.t("Tu vida en resumen"))]
	for l in CarreraHistoria.resumen(vida, datos):
		res.append(Tema.etiqueta(l, 13, Tema.TEXTO))
	_tarjeta(res, Tema.ORO)
	var h: Array = vida.st["historia"]
	var cap := ""
	for i in range(h.size() - 1, -1, -1):
		var c := CarreraHistoria.capitulo(CarreraTextos.edad_hecho(vida, h[i]))
		if c != cap:
			cap = c
			var et := Tema.etiqueta(c, 15, Tema.ORO, true)
			et.name = "Capitulo"
			_cuerpo.add_child(et)
		_cuerpo.add_child(Tema.etiqueta(CarreraTextos.linea_historia(vida, datos, h[i]), 13, Tema.TEXTO if i == h.size() - 1 else Tema.CREMA))


func _pintar_pie() -> void:
	if CarreraLiceo.en_liceo(vida) or anuario:
		_pie.visible = true
		CarreraLiceoUI.pie(self)
		return
	_pie.visible = not CarreraPolitica.en_campana(vida) or _pestana == "historia" or String(vida.st["pendiente"]) != ""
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


func _al_pie() -> void:
	if vida == null:
		var o: Dictionary = {"nombre": _nombre.text, "region": String(_region.get_item_metadata(_region.selected)), "origen": _origen}
		if desde == "liceo":
			o["desde"] = "liceo"
		vida = CarreraVida.crear(datos["carrera_vida"], datos["coalicion"], semilla, o, datos.get("carrera_liceo", {}))
		if desde == "liceo":
			CarreraLiceo.elegir_tipo(vida, tipo_liceo)
		for n in [_nombre, _region]:
			if n.get_parent() != null:
				n.get_parent().remove_child(n)
			n.queue_free()
		_nombre = null
		guardar.emit()
		_redibujar()
		return
	if anuario:  # §R24: «Cumplir 18 años» cierra el anuario y abre la Carrera de siempre
		anuario = false
		_redibujar()
		return
	if CarreraLiceo.en_liceo(vida):
		hacer(func() -> Dictionary: return CarreraLiceo.cerrar_semestre(vida, foco_liceo))
		return
	if vida.terminada():
		if String(vida.st["fin"]) == "presidencia":
			a_presidencia.emit(CarreraPresidencia.resumen_presidencial(vida, datos["leyes"]))
		else:
			al_menu.emit()
		return
	hacer(func() -> Dictionary: return vida.avanzar_semestre(foco_sel))


func hacer(accion: Callable) -> void:
	## Ejecuta una acción de la simulación; si vale, guarda, cierra la hoja y redibuja; si no, muestra la razón.
	var r: Dictionary = accion.call()
	if not bool(r.get("ok", false)):
		_toast.mostrar(CarreraTextos.razon(vida, String(r.get("razon", ""))))
		return
	guardar.emit()
	cerrar_hoja()
	_redibujar()


func abrir_hoja(tipo: String, a: String = "", b: String = "") -> void:
	## Hoja a pantalla completa (estudios, pagos, trabajo, partido, candidaturas) con «Volver»; Atrás también la cierra.
	cerrar_hoja()
	_hoja = FilasUI.capa_opaca()
	_hoja.name = "HojaCarrera"
	_hoja.set_meta("atras", cerrar_hoja)
	var mc := MarginContainer.new()
	mc.set_anchors_preset(Control.PRESET_FULL_RECT)
	for lado in ["left", "right"]:
		mc.add_theme_constant_override("margin_" + lado, Disposicion.lado(16.0, 760.0) if Disposicion.activa() else 16)
	mc.add_theme_constant_override("margin_top", int(Tema.margen_superior(16.0)))
	mc.add_theme_constant_override("margin_bottom", 24)
	_hoja.add_child(mc)
	var col := FilasUI.col(10)
	mc.add_child(col)
	var titulos := {"estudios": "Estudios", "pagos": "Financiamiento", "trabajo": "Empleo", "partido": "Partido", "candidaturas": "Candidaturas",
		"red": "Tu red", "region": "Región", "comision": "Comisiones", "proyecto": "Proyecto regional", "gobierno": "Gobierno", "fundar": "Tu propio partido",
		"retiro": "Retiro", "distritos": "Distrito"}
	col.add_child(Tema.etiqueta(Idioma.t(String(titulos[tipo])), FilasUI.TAM_TITULO_PANTALLA, Tema.TEXTO, true))
	var lista := FilasUI.col(8)
	col.add_child(FilasUI.scroll(lista))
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
	col.add_child(volver)
	add_child(_hoja)
	move_child(_toast, get_child_count() - 1)


func cerrar_hoja() -> void:
	if _hoja != null and is_instance_valid(_hoja):
		_hoja.queue_free()
	_hoja = null


func _exit_tree() -> void:
	for n in [_nombre, _region]:  # el formulario de inicio puede quedar suelto (fuera del árbol) entre dos redibujos
		if n != null and is_instance_valid(n) and n.get_parent() == null:
			n.free()
