class_name PasoPersonaje
extends VBoxContainer
## V3-20 (sistemas v3, A; docs/DISENO_SISTEMAS_V3.md): paso «Tu personaje» dentro de la afiliación (el único paso nuevo que autoriza el
## diseño). Biografía por 3 etapas, 2 a 3 rasgos con pro y contra y estilo de liderazgo; la trayectoria propone la habilidad y se puede
## cambiar (una sola activa: MotorPersonaje.cambiar_habilidad al fundar). Atrás (meta «atras») y «Volver» regresan a las tarjetas.

signal listo(pj: Dictionary)
signal volver

const ETAPAS := [["formacion", "Formación"], ["oficio", "Primer oficio"], ["politica", "Carrera política"]]
const IND := {"aprobacion": "aprobación", "capital": "capital", "cohesion": "cohesión", "fiscal": "caja fiscal", "riesgo_ejecucion": "riesgo de ejecución"}

var leyes: Dictionary = {}
var pj: Dictionary = {}
var nombre_fijo := ""  # §FD, «Jugar como» un gobernante con nombre: la interfaz te muestra con el suyo (EscenarioModos), no se pide otro
var _botones: Dictionary = {}  # grupo -> {id: Button}
var _nombre: LineEdit
var _propuesta: Label
var _continuar: Button
var _aviso: Label
var _cara := {}  # la elegida en HojaCara ({}: la que sale del nombre)
var _eligio := false  # sin elegir, la guardada para ese nombre
var _marco: PanelContainer


static func crear(p_leyes: Dictionary, p_nombre_fijo := "") -> PasoPersonaje:
	## `p_nombre_fijo`: el nombre del gobernante de «Jugar como» (EscenarioModos.nombre_en); con él, el paso lo muestra en vez del campo.
	var p := PasoPersonaje.new()
	p.leyes = p_leyes
	p.nombre_fijo = p_nombre_fijo
	var cfg: Dictionary = p_leyes["personaje"]
	var hab := String(p_leyes["habilidades"]["defecto"])
	p.pj = {"nombre": "", "etapas": MotorPersonaje.trayectoria_de(hab, cfg), "rasgos": (cfg["rasgos"].keys() as Array).slice(0, int(cfg["rasgos_min"])),
		"estilo": String(cfg["estilo_defecto"]), "habilidad": hab}
	p.size_flags_vertical = Control.SIZE_EXPAND_FILL
	p.add_theme_constant_override("separation", 8)
	p.set_meta("atras", func() -> void: p.volver.emit())
	p._construir()
	return p


static func texto_mods(mods: Dictionary) -> String:
	## «aprobación +3 %, capital -4 %» (fracciones del indicador).
	var partes: Array = []
	for k in mods:
		partes.append("%s %s%d %%" % [Idioma.t(String(IND.get(k, String(k)))), "+" if float(mods[k]) >= 0.0 else "-", absi(roundi(float(mods[k]) * 100.0))])
	return ", ".join(partes)


func _cfg() -> Dictionary:
	return leyes["personaje"]


func _construir() -> void:
	add_child(Tema.etiqueta("Tu personaje", 22, Tema.TEXTO, true))
	add_child(FilasUI.nota("Biografía, rasgos y estilo de un personaje ficticio. Cifras ilustrativas."))
	var col := FilasUI.col(8)
	add_child(FilasUI.scroll(col))
	col.add_child(Tema.etiqueta("Tu nombre", 12, Tema.TEXTO_SUAVE))
	if nombre_fijo != "":  # «Jugar como»: el nombre del gobernante (el campo se ignoraría), largo como sea (no se corta a largo_nombre_max)
		var nf := Tema.etiqueta(nombre_fijo, 15, Tema.ORO, true)
		nf.name = "NombreFijo"
		nf.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		col.add_child(nf)
		col.add_child(FilasUI.nota("Juegas en el papel de quien gobernaba en esa época: su nombre ya está puesto. El resto de tu personaje lo eliges tú."))
	else:
		_nombre = Tema.campo(tr("Nombre en la cédula"), int(_cfg()["largo_nombre_max"]))
		_nombre.custom_minimum_size.y = maxf(_nombre.custom_minimum_size.y, Tema.TACTIL)
		_nombre.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		_nombre.text_changed.connect(func(_t: String) -> void: _mostrar_cara())
		var fila_cara := HBoxContainer.new()
		fila_cara.add_theme_constant_override("separation", 12)
		_marco = CarreraCabecera.marco(HojaCara.retrato("", {}, 3, "medio"), true)
		fila_cara.add_child(_marco)
		var lado := FilasUI.col(6)
		lado.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		lado.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		lado.add_child(_nombre)
		var elegir_cara := Tema.boton("Elegir tu cara", Tema.OCEANO.lightened(0.14), Tema.TEXTO, 14, 48)
		elegir_cara.name = "ElegirCara"
		elegir_cara.pressed.connect(_abrir_cara.bind(elegir_cara))
		lado.add_child(elegir_cara)
		fila_cara.add_child(lado)
		col.add_child(fila_cara)
		_mostrar_cara()
	for et in ETAPAS:
		var ops := {}
		for id in _cfg()["etapas"][et[0]]:
			var o: Dictionary = _cfg()["etapas"][et[0]][id]
			ops[id] = "%s · %s" % [Idioma.t(String(o["nombre"])), Idioma.t(String(o["etiqueta"]))]
		_grupo(col, et[0], String(et[1]), ops)
	var rasgos := {}
	for id in _cfg()["rasgos"]:
		var r: Dictionary = _cfg()["rasgos"][id]
		rasgos[id] = "%s\n%s" % [Idioma.t(String(r["nombre"])), texto_mods((r["pro"] as Dictionary).merged(r["contra"]))]
	_grupo(col, "rasgos", tr("Rasgos (de %d a %d, cada uno con su costo)") % [int(_cfg()["rasgos_min"]), int(_cfg()["rasgos_max"])], rasgos, 60)
	var estilos := {}
	for id in _cfg()["estilos"]:
		estilos[id] = String(_cfg()["estilos"][id]["nombre"])
	_grupo(col, "estilo", tr("Estilo de liderazgo"), estilos)
	_propuesta = Tema.etiqueta("", 12, Tema.ORO)
	_propuesta.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	col.add_child(_propuesta)
	var habs := {}
	var hcfg: Dictionary = leyes["habilidades"]["opciones"]
	for id in hcfg:
		habs[id] = "%s\n%s" % [Idioma.t(String(hcfg[id]["nombre"])), Idioma.t(String(hcfg[id]["descripcion"]))]
	_grupo(col, "habilidad", tr("Habilidad personal (puedes cambiarla; los bonos no se suman)"), habs, 60)
	_aviso = Tema.etiqueta("", 11, FilasUI.ROJO_TEXTO)
	_aviso.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	add_child(_aviso)
	var fila := HBoxContainer.new()
	fila.add_theme_constant_override("separation", 8)
	var atras := Tema.boton("Volver", Tema.OCEANO.lightened(0.14), Tema.TEXTO, 14, 48)
	atras.name = "VolverPersonaje"
	atras.pressed.connect(func() -> void: volver.emit())
	fila.add_child(atras)
	_continuar = Tema.boton("Continuar", Tema.ROJO, Tema.TEXTO, 15, 48)
	_continuar.name = "ContinuarPersonaje"
	_continuar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_continuar.pressed.connect(_listo)
	fila.add_child(_continuar)
	add_child(fila)
	_refrescar()


func _cara_hoy() -> Dictionary:
	return _cara if _eligio else CaraJugador.de(_nombre.text)


func _mostrar_cara() -> void:
	var p: PersonajePixel = _marco.get_child(0)
	p.pistas = {"cara": _cara_hoy()}
	p.nombre = CaraJugador.PREFIJO + _nombre.text.strip_edges()


func _abrir_cara(boton: Button) -> void:
	HojaCara.abrir(boton, _nombre.text, _cara_hoy(), func(c: Dictionary) -> void:
		_cara = c
		_eligio = true
		_mostrar_cara())


func _grupo(col: VBoxContainer, grupo: String, titulo: String, ops: Dictionary, alto: float = 48.0) -> void:
	var t := Tema.etiqueta(titulo, 12, Tema.TEXTO_SUAVE)
	t.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	col.add_child(t)
	_botones[grupo] = {}
	for id in ops:
		var b := Tema.boton(String(ops[id]), Tema.PANEL, Tema.TEXTO, 13, alto)
		b.name = "Personaje_%s_%s" % [grupo, id]
		b.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.pressed.connect(elegir.bind(grupo, String(id)))
		col.add_child(b)
		_botones[grupo][id] = b


func elegir(grupo: String, id: String) -> void:
	## Toque en una opción: etapa (y la habilidad vuelve a la propuesta), rasgo (alterna, hasta el máximo), estilo o habilidad.
	if grupo == "rasgos":
		var r: Array = pj["rasgos"]
		if r.has(id):
			r.erase(id)
		elif r.size() < int(_cfg()["rasgos_max"]):
			r.append(id)
	elif grupo == "estilo" or grupo == "habilidad":
		pj[grupo] = id
	else:
		pj["etapas"][grupo] = id
		pj["habilidad"] = propuesta()
	_refrescar()


func propuesta() -> String:
	return MotorPersonaje.habilidad_propuesta(pj["etapas"], _cfg(), leyes["habilidades"])


func _marcar(b: Button, on: bool) -> void:
	var fondo := Tema.ORO if on else Tema.PANEL
	for st in ["normal", "hover", "pressed", "focus"]:
		b.add_theme_stylebox_override(st, Tema.caja(fondo if st != "hover" else fondo.lightened(0.08), 14))
	for c in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
		b.add_theme_color_override(c, Tema.TINTA if on else Tema.TEXTO)


func _refrescar() -> void:
	for g in _botones:
		for id in _botones[g]:
			var on := false
			match g:
				"rasgos":
					on = (pj["rasgos"] as Array).has(id)
				"estilo", "habilidad":
					on = String(pj[g]) == String(id)
				_:
					on = String(pj["etapas"].get(g, "")) == String(id)
			_marcar(_botones[g][id], on)
	_propuesta.text = tr("Tu trayectoria propone: %s") % leyes["habilidades"]["opciones"][propuesta()]["nombre"]
	var v := MotorPersonaje.validar(pj, _cfg())
	_aviso.text = "" if bool(v["ok"]) else Razones.texto(v)
	_continuar.disabled = not bool(v["ok"])


func _listo() -> void:
	if not bool(MotorPersonaje.validar(pj, _cfg())["ok"]):
		return
	var out := pj.duplicate(true)
	out["nombre"] = "" if _nombre == null else _nombre.text.strip_edges()  # con nombre fijo, vacío: manda el del escenario (Animo.nombre_jugador)
	if _nombre != null and (_eligio or String(out["nombre"]) == ""):  # sin nombre, la que se ve, para que no aparezca la de otra partida
		out["cara"] = _cara_hoy()  # CaraJugador.al_empezar la guarda con su nombre
	listo.emit(out)
