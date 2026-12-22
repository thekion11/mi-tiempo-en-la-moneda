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
var _foco := ""
var _origen := "medios"
var _cuerpo: VBoxContainer
var _cabecera: VBoxContainer
var _pie: Button
var _hoja: Control
var _nombre: LineEdit
var _region: OptionButton
var _toast: Toast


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
	_cabecera.add_child(Tema.etiqueta_corta(CarreraTextos.semestre(vida), 13, Tema.ORO, false, 600))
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
	else:
		_vida()
	_pintar_pie()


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
	if String(vida.st["pendiente"]) != "":
		_tarjeta_evento()
	var res: Dictionary = vida.st["resultado"]
	if not res.is_empty() and int(res["t"]) >= int(vida.st["t"]) - 1:
		_tarjeta_resultado(res)
	if CarreraPolitica.en_campana(vida) and String(vida.st["pendiente"]) == "":
		_tarjeta_campana()
	_tarjeta_indicadores()
	_tarjeta_situacion()
	if vida.bloqueo() == "":
		_tarjeta_foco()
	var cal := CarreraTextos.tr_f("Próximas inscripciones: municipales a los %d años; presidencial a los %d.", [vida.edad(CarreraPolitica.proxima_inscripcion(vida, "municipal")), vida.edad(CarreraPolitica.proxima_inscripcion(vida, "presidencial"))])
	_cuerpo.add_child(Tema.etiqueta(cal, 12, Tema.TEXTO_SUAVE))
	_cuerpo.add_child(FilasUI.nota(Idioma.t("Personas, comunas, montos y rivales ficticios; cifras ilustrativas. Instituciones y requisitos de los cargos, reales.")))


func _tarjeta(hijos: Array, borde: Color = Color(0, 0, 0, 0)) -> void:
	var col := FilasUI.col(6)
	for h in hijos:
		col.add_child(h)
	_cuerpo.add_child(FilasUI.tarjeta(CarreraHojas._margen(col), Tema.PANEL, borde))


func _tarjeta_indicadores() -> void:
	var filas: Array = []
	var stats := [["reputacion", "Reputación"], ["red", "Red de contactos"], ["bienestar", "Bienestar"]]
	if String(vida.st["partido"]) != "":
		stats.append(["apoyo_partido", "Apoyo de tu partido"])
	if String(vida.st["cargo"]) != "":
		stats.append(["gestion", "Gestión en el cargo"])
	for s in stats:
		var h := HBoxContainer.new()
		var et := Tema.etiqueta_corta(Idioma.t(String(s[1])), 13, Tema.TEXTO)
		et.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		h.add_child(et)
		h.add_child(Tema.etiqueta_corta("%d" % roundi(float(vida.st[s[0]])), 13, Tema.ORO, true))
		filas.append(h)
		filas.append(FilasUI.chip_barra(float(vida.st[s[0]]), Tema.color_aprobacion(float(vida.st[s[0]]))))
	filas.append(Tema.etiqueta(CarreraTextos.tr_f("Ahorros %s · Deuda %s", [CarreraTextos.plata(float(vida.st["ahorros"])), CarreraTextos.plata(float(vida.st["deuda"]))]), 13, Tema.CREMA))
	_tarjeta(filas)


func _tarjeta_situacion() -> void:
	var l: Array = []
	if vida.estudiando():
		var e: Dictionary = vida.st["estudio"]
		l.append(CarreraTextos.tr_f("Estudias %s (%s): %d de %d semestres, promedio %s.", [CarreraTextos.nombre_carrera(vida, String(e["carrera"])), CarreraTextos.nombre_institucion(vida, String(e["institucion"])), int(e["aprobados"]), int(vida.carrera(String(e["carrera"]))["semestres"]), Tema.dec(vida.promedio(), 1)]))
	for ti in vida.st["titulos"]:
		l.append(CarreraTextos.tr_f("Título: %s (promedio %s).", [CarreraTextos.nombre_carrera(vida, String(ti["carrera"])), Tema.dec(float(ti["promedio"]), 1)]))
	var w := String(vida.st["trabajo"])
	l.append(Idioma.t("Sin trabajo.") if w == "" else CarreraTextos.tr_f("Trabajas: %s.", [Idioma.t(String(vida.trabajo(w)["nombre"]))]))
	l.append(CarreraTextos.tr_f("Militancia: %s.", [CarreraTextos.partido(datos, String(vida.st["partido"]))]))
	var c := String(vida.st["cargo"])
	if c != "":
		l.append(CarreraTextos.tr_f("Eres %s hasta los %d años.", [CarreraTextos.nombre_cargo(vida, c).to_lower(), vida.edad(int(vida.st["cargo_hasta"]))]))
	var hijos: Array = [FilasUI.titulo(Idioma.t("Tu situación"))]
	for t in l:
		hijos.append(Tema.etiqueta(t, 13, Tema.TEXTO))
	var grilla := GridContainer.new()
	grilla.columns = 2
	grilla.add_theme_constant_override("h_separation", 8)
	grilla.add_theme_constant_override("v_separation", 8)
	for a in [["estudios", "Estudios"], ["trabajo", "Empleo"], ["partido", "Partido"], ["candidaturas", "Candidaturas"]]:
		var b := Tema.boton_secundario(Idioma.t(String(a[1])), Tema.ORO if a[0] == "candidaturas" else Tema.CREMA)
		b.name = "Hoja_%s" % a[0]
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.disabled = vida.terminada()
		b.pressed.connect(abrir_hoja.bind(String(a[0])))
		grilla.add_child(b)
	hijos.append(grilla)
	_tarjeta(hijos)


func _tarjeta_foco() -> void:
	var fv := vida.focos_validos()
	if not fv.has(_foco):
		_foco = String(fv.keys()[0])
	var hijos: Array = [FilasUI.titulo(Idioma.t("Tu foco este semestre"))]
	for k in fv:
		var sel := String(k) == _foco
		var b := CarreraHojas.fila([[Idioma.t(String(fv[k]["nombre"])), 14, Tema.ORO if sel else Tema.TEXTO, true], [Idioma.t(String(fv[k]["texto"])), 11, Tema.TEXTO_SUAVE]], true, func() -> void:
			_foco = String(k)
			_redibujar(), 56)
		b.name = "Foco_%s" % k
		if sel:
			Tema.colorear(b, FilasUI.HONDO, Tema.ORO, 14, Tema.ORO, 2)
		hijos.append(b)
	_tarjeta(hijos)


func _tarjeta_evento() -> void:
	var id := String(vida.st["pendiente"])
	var e := vida.evento(id)
	var hijos: Array = [Tema.etiqueta(Idioma.t(String(e["titulo"])), 17, Tema.ORO, true), Tema.etiqueta(Idioma.t(String(e["texto"])), 13, Tema.TEXTO)]
	var ops: Array = e["opciones"]
	for i in range(ops.size()):
		var b := CarreraHojas.fila([[Idioma.t(String(ops[i]["texto"])), 14, Tema.TEXTO, true], [CarreraTextos.efectos(ops[i]["efectos"]), 11, Tema.TEXTO_SUAVE]], true, hacer.bind(func() -> Dictionary: return vida.decidir(id, i)), 60)
		b.name = "Opcion_%d" % i
		hijos.append(b)
	_tarjeta(hijos, Tema.ORO)


func _tarjeta_campana() -> void:
	var cand: Dictionary = vida.st["candidatura"]
	var cargo := String(cand["cargo"])
	var tuyo := CarreraPolitica.voto(vida, cargo, false)
	var meta := CarreraPolitica.meta(vida, cargo, false)
	var umbral := (vida.cat["campana"][cargo] as Dictionary).has("umbral")
	var hijos: Array = [Tema.etiqueta(CarreraTextos.tr_f("Campaña a %s · semana %d de %d", [CarreraTextos.nombre_cargo(vida, cargo).to_lower(), int(cand["semana"]) + 1, int(vida.cat["campana"]["semanas"])]), 16, Tema.ORO, true)]
	var proy := CarreraTextos.tr_f("Proyección: %s. Para un escaño necesitas cerca de %s." if umbral else "Proyección: %s. Tu rival principal anda en %s.", [CarreraTextos.votos(tuyo), CarreraTextos.votos(meta)])
	hijos.append(Tema.etiqueta(proy, 13, Tema.TEXTO))
	hijos.append(FilasUI.chip_barra(tuyo / maxf(meta * 1.5, 1.0) * 100.0, Tema.SUBE if tuyo >= meta else Tema.BAJA))
	var acciones: Dictionary = vida.cat["campana"]["acciones"]
	for k in acciones:
		var a: Dictionary = acciones[k]
		var ok := float(vida.st["ahorros"]) >= float(a.get("costo", 0.0))
		var b := CarreraHojas.fila([[Idioma.t(String(a["nombre"])), 14, Tema.TEXTO, true], [Idioma.t(String(a["texto"])) if ok else CarreraTextos.razon(vida, "sin_ahorros"), 11, Tema.TEXTO_SUAVE]], ok, hacer.bind(func() -> Dictionary: return CarreraPolitica.campana(vida, String(k))), 56)
		b.name = "Accion_%s" % k
		hijos.append(b)
	hijos.append(FilasUI.nota(Idioma.t("Encuestas, votos y rivales ilustrativos.")))
	_tarjeta(hijos, Tema.ORO)


func _tarjeta_resultado(res: Dictionary) -> void:
	var cargo := CarreraTextos.nombre_cargo(vida, String(res["cargo"])).to_lower()
	var titulo := CarreraTextos.tr_f("Ganaste: eres %s" if bool(res["gano"]) else "Perdiste la elección a %s", [cargo])
	var umbral := (vida.cat["campana"][String(res["cargo"])] as Dictionary).has("umbral")
	var det := CarreraTextos.tr_f("Sacaste %s; el escaño pedía %s." if umbral else "Sacaste %s; tu rival, %s.", [CarreraTextos.votos(float(res["tuyo"])), CarreraTextos.votos(float(res["meta"]))])
	_tarjeta([Tema.etiqueta(titulo, 17, Tema.SUBE if bool(res["gano"]) else Tema.BAJA, true), Tema.etiqueta(det, 13, Tema.TEXTO)])


func _tarjeta_fin() -> void:
	var pres := String(vida.st["fin"]) == "presidencia"
	var t := Idioma.t("Tu candidatura presidencial está inscrita") if pres else Idioma.t("Tu carrera terminó")
	var d := Idioma.t("Tu historia, tu partido y tu reputación te acompañan a la campaña presidencial. Si ganas, gobiernas el mandato de siempre.") if pres else Idioma.t("Te retiras de la vida pública. Tu historia queda escrita.")
	_tarjeta([Tema.etiqueta(t, 17, Tema.ORO, true), Tema.etiqueta(d, 13, Tema.TEXTO)], Tema.ORO)


func _historia() -> void:
	var h: Array = vida.st["historia"]
	for i in range(h.size() - 1, -1, -1):
		_cuerpo.add_child(Tema.etiqueta(CarreraTextos.linea_historia(vida, datos, h[i]), 13, Tema.TEXTO if i == h.size() - 1 else Tema.CREMA))


func _pintar_pie() -> void:
	_pie.visible = not CarreraPolitica.en_campana(vida) or _pestana == "historia" or String(vida.st["pendiente"]) != ""
	_pie.disabled = false
	match vida.bloqueo():
		"fin":
			_pie.text = Idioma.t("Ir a la campaña presidencial") if String(vida.st["fin"]) == "presidencia" else Idioma.t("Volver al menú")
		"decision_pendiente":
			_pie.text = Idioma.t("Decide primero qué hacer")
			_pie.disabled = true
		"en_campana":
			_pie.text = Idioma.t("Juega tu campaña")
			_pie.disabled = true
		_:
			_pie.text = Idioma.t("Siguiente semestre")


func _al_pie() -> void:
	if vida == null:
		var o: Dictionary = {"nombre": _nombre.text, "region": String(_region.get_item_metadata(_region.selected)), "origen": _origen}
		vida = CarreraVida.crear(datos["carrera_vida"], (datos["coalicion"] as Array).map(func(p: Dictionary) -> String: return String(p["id"])), semilla, o)
		for n in [_nombre, _region]:
			if n.get_parent() != null:
				n.get_parent().remove_child(n)
			n.queue_free()
		_nombre = null
		guardar.emit()
		_redibujar()
		return
	if vida.terminada():
		if String(vida.st["fin"]) == "presidencia":
			a_presidencia.emit(CarreraPolitica.resumen_presidencial(vida, datos["leyes"]))
		else:
			al_menu.emit()
		return
	hacer(func() -> Dictionary: return vida.avanzar_semestre(_foco))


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
	var titulos := {"estudios": "Estudios", "pagos": "Financiamiento", "trabajo": "Empleo", "partido": "Partido", "candidaturas": "Candidaturas"}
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
			filas = CarreraHojas.trabajos(vida, hacer)
		"partido":
			filas = CarreraHojas.partidos(vida, datos, hacer)
		"candidaturas":
			filas = CarreraHojas.candidaturas(vida, hacer)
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
