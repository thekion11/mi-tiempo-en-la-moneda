class_name PantallaEditorEscenario
extends Control
## §FD, Fase 2: editor de un escenario (maqueta recursos/maquetas/editor_escenarios.html, pantallas 2 a 6; R2-editor, 23-dic-2026).
## Ocho pestañas en una fila deslizable: General (vista previa de la ficha, título, autor, descripción con contador y cómo empieza),
## Época (EditorEpoca: calendario, Congreso, economía, personajes e historia), Partidos (EditorPartidos), Congreso (EditorCongreso),
## Gabinete (EditorGabinete: ministro sugerido por ministerio con buscador, alias y partido), Eventos (EditorEventos), Cartas
## (EditorCartas) y Revisar (Escenario.errores, guardar y jugar). Abajo, siempre a la vista, «Volver» y «Revisar (N)» con los errores
## que quedan. Se edita una copia del escenario: los cambios de un partido del juego van a partidos.cambiar y solo quedan los que
## difieren del original; los de un partido agregado por el escenario van a su entrada de partidos.agregar.

signal salir
signal jugar(escenario: Dictionary)

const PESTANAS := [["general", "General"], ["epoca", "Época"], ["partidos", "Partidos"], ["congreso", "Congreso"], ["gabinete", "Gabinete"],
	["eventos", "Eventos"], ["cartas", "Cartas"], ["revisar", "Revisar"]]

var datos: Dictionary = {}
var escenario: Dictionary = {}
var origen := "nuevo"  # «nuevo» (aún no guardado) o «mios»
var pestana := "general"
var partido_abierto := ""  # id del partido cuyo formulario está abierto en la pestaña Partidos
var ministerio := ""  # ministerio abierto en la pestaña Gabinete (EditorGabinete)
var item_abierto := -1  # evento o carta abiertos en las pestañas Eventos y Cartas (-1 = la lista)
var cambios_quitados: Dictionary = {}  # id -> cambios (color, nombre…) de un partido del juego quitado: «Devolver» los repone
var sucio := false
var _aviso_salir := false
var cuerpo: VBoxContainer  # contenido de la pestaña abierta (lo llenan también EditorPartidos y EditorCongreso)
var _fichas: HBoxContainer  # las pestañas, en una sola fila que se desliza
var _barra: ScrollContainer
var _revisar: Button  # «Revisar (N)», fijo abajo
var _contando := false
var _aviso: Label
var _sc: ScrollContainer
var _vista := ""  # pestaña y partido abiertos: al cambiar de vista el contenido vuelve arriba (al rearmar la misma, no)


func _ready() -> void:
	escenario = escenario.duplicate(true)
	if not escenario.has("partidos"):
		escenario["partidos"] = {}
	set_meta("atras", volver)
	var mc := MarginContainer.new()
	mc.set_anchors_preset(Control.PRESET_FULL_RECT)
	for lado in ["left", "right"]:
		mc.add_theme_constant_override("margin_" + lado, 20)
	mc.add_theme_constant_override("margin_top", roundi(Tema.margen_superior(40.0)))
	mc.add_theme_constant_override("margin_bottom", 20)
	add_child(mc)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 10)
	mc.add_child(col)
	col.add_child(Tema.etiqueta("Editar escenario", 20, Tema.TEXTO, true))
	_barra = ScrollContainer.new()  # una sola fila: en un teléfono de 360 de ancho se desliza con el dedo
	_barra.name = "BarraPestanas"
	_barra.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_barra.custom_minimum_size = Vector2(0, 48)
	_fichas = HBoxContainer.new()
	_fichas.add_theme_constant_override("separation", 4)
	for p in PESTANAS:
		var b := Tema.boton_secundario(String(p[1]), Tema.CREMA, 44)
		b.name = "Pestana_" + String(p[0])
		b.pressed.connect(ir.bind(String(p[0])))
		_fichas.add_child(b)
	_barra.add_child(_fichas)
	col.add_child(_barra)
	_aviso = Tema.etiqueta("", 12, Tema.ORO, false, 600)
	_aviso.visible = false
	col.add_child(_aviso)
	_sc = ScrollContainer.new()
	_sc.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	cuerpo = VBoxContainer.new()
	cuerpo.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	cuerpo.add_theme_constant_override("separation", 8)
	_sc.add_child(cuerpo)
	col.add_child(_sc)
	var pie := HBoxContainer.new()
	pie.add_theme_constant_override("separation", 8)
	var vb := Tema.boton("Volver", Tema.OCEANO.lightened(0.14), Tema.TEXTO, 14, 48)
	vb.name = "Volver"
	vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	vb.pressed.connect(volver)
	pie.add_child(vb)
	_revisar = Tema.boton("", Tema.PANEL, Tema.CREMA, 14, 48)
	_revisar.name = "RevisarFijo"
	_revisar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_revisar.pressed.connect(ir.bind("revisar"))
	pie.add_child(_revisar)
	col.add_child(pie)
	ir(pestana)
	contar()


func ir(p: String) -> void:
	if p != pestana:
		item_abierto = -1
	pestana = p
	for b in _fichas.get_children():
		var activa := String(b.name) == "Pestana_" + p
		Tema.colorear(b as Button, Tema.ORO if activa else Color(Tema.PANEL, 0.78), Tema.TINTA if activa else Tema.CREMA, 14, Color("#2A6290"), 1)
		if activa and _barra.is_inside_tree():
			_barra.ensure_control_visible.call_deferred(b)
	for h in cuerpo.get_children():
		cuerpo.remove_child(h)
		h.queue_free()
	var vista := "%s/%s/%d" % [p, partido_abierto, item_abierto]
	if vista != _vista:
		_vista = vista
		_sc.scroll_vertical = 0
	match p:
		"general":
			_general()
		"epoca":
			EditorEpoca.construir(self)
		"partidos":
			if partido_abierto == "":
				EditorPartidos.lista(self)
			else:
				EditorPartidos.formulario(self, partido_abierto)
		"congreso":
			EditorCongreso.construir(self)
		"gabinete":
			EditorGabinete.construir(self)
		"eventos":
			EditorEventos.construir(self)
		"cartas":
			EditorCartas.construir(self)
		_:
			_revisar_pestana()


func contar() -> void:
	## «Revisar (N)»: los errores que quedan, siempre a la vista (en rojo si hay alguno).
	_contando = false
	if not is_instance_valid(_revisar):
		return
	var n := errores().size()
	_revisar.text = tr("Revisar (%d)") % n
	Tema.colorear(_revisar, Tema.PANEL if n == 0 else Tema.mal().darkened(0.35), Tema.CREMA, 18)


func volver() -> void:
	## Atrás: del formulario de un partido a la lista; con cambios sin guardar, un primer toque avisa y el segundo sale.
	if pestana == "partidos" and partido_abierto != "":
		partido_abierto = ""
		ir("partidos")
		return
	if pestana in ["eventos", "cartas"] and item_abierto >= 0:
		item_abierto = -1
		ir(pestana)
		return
	if sucio and not _aviso_salir:
		_aviso_salir = true
		avisar(tr("Tienes cambios sin guardar. Toca «Volver» otra vez para salir sin guardarlos, o guárdalos en «Revisar»."))
		return
	salir.emit()


func avisar(t: String) -> void:
	_aviso.text = t
	_aviso.visible = t != ""


func cambio() -> void:
	sucio = true
	_aviso_salir = false
	if not _contando and is_inside_tree():  # el conteo de errores se rehace una vez por ráfaga de cambios (al escribir, una vez por pausa)
		_contando = true
		get_tree().create_timer(0.3).timeout.connect(contar)


# --- General ---

func _general() -> void:
	var vp := PanelContainer.new()  # vista previa de la ficha: lo que verá quien reciba el escenario
	vp.name = "VistaPrevia"
	vp.add_theme_stylebox_override("panel", Tema.caja(Color("#123A58"), 12, Tema.ORO, 1))
	var vt := Tema.etiqueta(FichaEscenario.vista_previa(escenario, datos), 12, Tema.CREMA)
	vt.name = "TextoVistaPrevia"
	vp.add_child(vt)
	cuerpo.add_child(vp)
	var lim := Escenario.reglas(datos)
	_campo_texto("Título", "titulo", int(lim.get("max_titulo", 60)), true)
	_campo_texto("Autor (opcional)", "autor", int(lim.get("max_autor", 40)), false)
	EditorCampos.parrafo(cuerpo, "Campo_descripcion", "Descripción (opcional)", String(escenario.get("descripcion", "")), int(lim.get("max_descripcion", 280)),
		func(t: String) -> void: _poner_raiz("descripcion", t, false), "De qué trata el escenario")
	cuerpo.add_child(Tema.etiqueta("Los nombres que escribas aparecen tal cual en tu partida. Si compartes el escenario, quien lo importe verá un aviso de que es de la comunidad.", 11, Tema.TEXTO_SUAVE))
	EditorInicio.construir(self, escenario, cambio)  # §FD, Fase 4: empezar en campaña o directo en el gobierno


func _campo_texto(rotulo: String, clave: String, maximo: int, obligatorio: bool) -> void:
	cuerpo.add_child(Tema.etiqueta(rotulo, 12, Tema.TEXTO_SUAVE))
	var c := Tema.campo("", maximo, String(escenario.get(clave, "")))
	c.name = "Campo_" + clave
	c.text_changed.connect(func(t: String) -> void: _poner_raiz(clave, t, obligatorio))
	cuerpo.add_child(c)


func _poner_raiz(clave: String, t: String, obligatorio: bool) -> void:
	if t.strip_edges() == "" and not obligatorio:
		escenario.erase(clave)
	else:
		escenario[clave] = t
	cambio()


# --- Partidos ---

func catalogo() -> Array:
	## Los partidos como quedan con el escenario. Si el escenario tiene algo por corregir (un nombre vacío mientras se escribe), la
	## lista igual muestra los partidos que se agregaron y quitaron, siempre que cada agregado se base en un partido del juego.
	if Escenario.errores(escenario, datos, false).is_empty():  # no pasa por Escenario.aplicar: con un error avisaría en el registro en cada toque
		return Escenario.catalogo_partidos(datos, escenario)
	var bases := {}
	for p in datos.get("coalicion", []):
		bases[String(p["id"])] = true
	var ps: Variant = escenario.get("partidos")
	if ps is Dictionary and (ps.get("agregar", []) as Array).all(func(a: Variant) -> bool: return a is Dictionary and bases.has(str(a.get("basado_en", "")))):
		return Escenario.catalogo_partidos(datos, escenario)
	return datos.get("coalicion", []) as Array


func partido(id: String) -> Dictionary:
	for p in catalogo():
		if String(p["id"]) == id:
			return p
	return {}


func poner_partido(id: String, campo: String, valor: Variant) -> void:
	## Guarda un cambio de un partido en el escenario: en su entrada de «agregar» si el escenario lo agregó; si no, en «cambiar»,
	## donde un valor igual al del juego se quita (el archivo solo lleva lo que cambia).
	var ps: Dictionary = escenario["partidos"]
	for a in ps.get("agregar", []):
		if String(a.get("id", "")) == id:
			a[campo] = valor
			cambio()
			return
	var cambiar: Dictionary = ps.get("cambiar", {})
	var c: Dictionary = cambiar.get(id, {})
	if valor == _original(id, campo):
		c.erase(campo)
	else:
		c[campo] = valor
	if c.is_empty():
		cambiar.erase(id)
	else:
		cambiar[id] = c
	if cambiar.is_empty():
		ps.erase("cambiar")
	else:
		ps["cambiar"] = cambiar
	cambio()


func valor(id: String, campo: String) -> Variant:
	## Valor actual de un campo del partido según el escenario que se edita (aunque el escenario tenga algo por corregir).
	var ps: Dictionary = escenario["partidos"]
	for a in ps.get("agregar", []):
		if String(a.get("id", "")) == id:
			if a.has(campo):
				return a[campo]
			return {"escanos_senado": 0, "escanos_camara": 0}.get(campo, _original(String(a.get("basado_en", "")), campo))
	var c: Dictionary = (ps.get("cambiar", {}) as Dictionary).get(id, {})
	if campo == "ideologia" and c.get("ideologia") is Dictionary:  # el escenario puede traer solo un eje: el otro es el del juego
		var ide: Dictionary = _original(id, "ideologia")
		ide.merge(c["ideologia"], true)
		return ide
	return c[campo] if c.has(campo) else _original(id, campo)


func _original(id: String, campo: String) -> Variant:
	for p in datos.get("coalicion", []):
		if String(p["id"]) == id:
			if campo == "lider_nombre":
				return String((p.get("lider", {}) as Dictionary).get("nombre", ""))
			if campo == "ideologia":
				var ide: Dictionary = p.get("ideologia", {})
				return {"eco": float(ide.get("eco", 0.0)), "inst": float(ide.get("inst", 0.0))}
			return p.get(campo)
	return null


# --- Gabinete (EditorGabinete) ---

func poner_ministro(mid: String, campo: String, valor: String) -> void:
	var mins: Dictionary = escenario.get("ministros", {})
	var c: Dictionary = mins.get(mid, {})
	var orig: Variant = null
	for m in datos.get("ministros", []):
		if String(m["id"]) == mid:
			orig = m.get(campo)
	if valor == str(orig) or (campo == "alias" and valor.strip_edges() == ""):
		c.erase(campo)
	else:
		c[campo] = valor
	if c.is_empty():
		mins.erase(mid)
	else:
		mins[mid] = c
	if mins.is_empty():
		escenario.erase("ministros")
	else:
		escenario["ministros"] = mins
	cambio()


# --- Revisar ---

func errores() -> Array[String]:
	return Escenario.errores(escenario, datos)


func _revisar_pestana() -> void:
	var errs := errores()
	if errs.is_empty():
		cuerpo.add_child(Tema.etiqueta("Todo en orden: el escenario se puede jugar y compartir.", 14, Tema.SUBE, false, 600))
		var dif := Tema.etiqueta(DificultadEscenario.linea_dificultad(escenario, datos).trim_prefix("- ") + "\n" + DificultadEscenario.linea_duracion(escenario, datos).trim_prefix("- "), 12, Tema.CREMA)
		dif.name = "DificultadRevisar"  # R2-editor: lo que dirá la ficha, antes de guardar
		cuerpo.add_child(dif)
	else:
		cuerpo.add_child(Tema.etiqueta(tr("Hay %d cosas por corregir antes de jugar:") % errs.size(), 14, Tema.BAJA, false, 600))
		for e in errs.slice(0, 12):
			cuerpo.add_child(Tema.etiqueta("• " + ErroresEscenario.texto(e), 12, Tema.TEXTO))
		if errs.size() > 12:
			cuerpo.add_child(Tema.etiqueta(tr("… y %d más.") % (errs.size() - 12), 12, Tema.TEXTO_SUAVE))
	EditorCongreso.resumen_escanos(self)  # los escaños de cada cámara, siempre a la vista (en rojo si no caben)
	var g := Tema.boton(tr("Guardar"), Tema.PANEL, Tema.CREMA, 15, 50)
	g.name = "Guardar"
	g.pressed.connect(guardar)
	cuerpo.add_child(g)
	var j := Tema.boton(tr("Guardar y jugar"), Tema.ORO, Tema.TINTA, 15, 50)
	j.name = "GuardarJugar"
	j.disabled = not errs.is_empty()
	j.pressed.connect(func() -> void:
		if guardar():
			jugar.emit(escenario.duplicate(true)))
	cuerpo.add_child(j)


func guardar() -> bool:
	## Guarda en «Míos» aunque falte corregir algo (queda como borrador); jugar exige que no haya errores.
	if not Escenario.forma_valida(escenario) or not AlmacenEscenarios.guardar(escenario, "mios"):
		avisar(tr("No se pudo guardar el escenario en este equipo."))
		return false
	origen = "mios"
	PantallaEscenarios.pestana = "mios"  # al volver, la lista muestra el escenario recién guardado
	sucio = false
	_aviso_salir = false
	avisar(tr("Guardado en «Míos»."))
	return true
