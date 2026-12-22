class_name PantallaEditorEscenario
extends Control
## §FD, Fase 2: editor mínimo de un escenario (maqueta recursos/maquetas/editor_escenarios.html, pantallas 2 a 6).
## Cinco pestañas: General (título, autor, descripción), Partidos (EditorPartidos: agregar, quitar y cambiar cada partido),
## Congreso (EditorCongreso: escaños fijos o elegidos por la fuerza en cada región, con el hemiciclo), Gabinete (alias y partido
## de cada ministro) y Revisar (Escenario.errores, guardar y jugar). Se edita una copia del escenario: los cambios de un partido
## del juego van a partidos.cambiar y solo quedan los que difieren del original; los de un partido agregado por el escenario van
## a su entrada de partidos.agregar.

signal salir
signal jugar(escenario: Dictionary)

const PESTANAS := [["general", "General"], ["partidos", "Partidos"], ["congreso", "Congreso"], ["gabinete", "Gabinete"], ["revisar", "Revisar"]]

var datos: Dictionary = {}
var escenario: Dictionary = {}
var origen := "nuevo"  # «nuevo» (aún no guardado) o «mios»
var pestana := "general"
var partido_abierto := ""  # id del partido cuyo formulario está abierto en la pestaña Partidos
var ministerio := ""  # ministerio elegido en la pestaña Gabinete
var cambios_quitados: Dictionary = {}  # id -> cambios (color, nombre…) de un partido del juego quitado: «Devolver» los repone
var sucio := false
var _aviso_salir := false
var cuerpo: VBoxContainer  # contenido de la pestaña abierta (lo llenan también EditorPartidos y EditorCongreso)
var _fichas: GridContainer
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
	_fichas = GridContainer.new()  # cinco pestañas en dos filas: en un teléfono de 360 de ancho no caben en una
	_fichas.columns = 3
	_fichas.add_theme_constant_override("h_separation", 4)
	_fichas.add_theme_constant_override("v_separation", 4)
	for p in PESTANAS:
		var b := Tema.boton_secundario(String(p[1]), Tema.CREMA, 44)
		b.name = "Pestana_" + String(p[0])
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.clip_text = true
		b.pressed.connect(ir.bind(String(p[0])))
		_fichas.add_child(b)
	col.add_child(_fichas)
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
	var vb := Tema.boton("Volver", Tema.OCEANO.lightened(0.14), Tema.TEXTO, 14, 48)
	vb.name = "Volver"
	vb.pressed.connect(volver)
	col.add_child(vb)
	ir(pestana)


func ir(p: String) -> void:
	pestana = p
	for b in _fichas.get_children():
		var activa := String(b.name) == "Pestana_" + p
		Tema.colorear(b as Button, Tema.ORO if activa else Color(Tema.PANEL, 0.78), Tema.TINTA if activa else Tema.CREMA, 14, Color("#2A6290"), 1)
	for h in cuerpo.get_children():
		cuerpo.remove_child(h)
		h.queue_free()
	var vista := p + "/" + partido_abierto
	if vista != _vista:
		_vista = vista
		_sc.scroll_vertical = 0
	if p == "general":
		_general()
	elif p == "partidos" and partido_abierto == "":
		EditorPartidos.lista(self)
	elif p == "partidos":
		EditorPartidos.formulario(self, partido_abierto)
	elif p == "congreso":
		EditorCongreso.construir(self)
	elif p == "gabinete":
		_gabinete()
	else:
		_revisar()


func volver() -> void:
	## Atrás: del formulario de un partido a la lista; con cambios sin guardar, un primer toque avisa y el segundo sale.
	if pestana == "partidos" and partido_abierto != "":
		partido_abierto = ""
		ir("partidos")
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


# --- General ---

func _general() -> void:
	_campo_texto("Título", "titulo", 60, true)
	_campo_texto("Autor (opcional)", "autor", 40, false)
	cuerpo.add_child(Tema.etiqueta("Descripción (opcional)", 12, Tema.TEXTO_SUAVE))
	var d := Tema.campo(tr("De qué trata el escenario"), 280, String(escenario.get("descripcion", "")))
	d.name = "Campo_descripcion"
	d.text_changed.connect(func(t: String) -> void: _poner_raiz("descripcion", t, false))
	cuerpo.add_child(d)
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


# --- Gabinete ---

func _gabinete() -> void:
	var mins: Array = datos.get("ministros", []) as Array
	var cambios: Dictionary = escenario.get("ministros", {})
	var carteras: Array[String] = []
	for m in mins:
		if not carteras.has(String(m["ministerio"])):
			carteras.append(String(m["ministerio"]))
	if ministerio == "" and not carteras.is_empty():
		ministerio = carteras[0]
	cuerpo.add_child(Tema.etiqueta("Ministerio", 12, Tema.TEXTO_SUAVE))
	var op := OptionButton.new()
	op.fit_to_longest_item = false  # el nombre más largo no ensancha la pantalla
	op.name = "Ministerio"
	op.custom_minimum_size = Vector2(0, 48)
	op.clip_text = true  # un nombre largo no ensancha la pestaña (ni corre las pestañas de arriba)
	for k in carteras:
		var nombre := k
		for m in mins:
			if String(m["ministerio"]) == k:
				nombre = Idioma.t(String(m["cartera"]))
				break
		op.add_item(nombre)
		op.set_item_metadata(op.item_count - 1, k)
		if k == ministerio:
			op.select(op.item_count - 1)
	op.item_selected.connect(func(i: int) -> void:
		ministerio = String(op.get_item_metadata(i))
		ir("gabinete"))
	cuerpo.add_child(op)
	var partidos := catalogo()
	for m in mins:
		if String(m["ministerio"]) != ministerio:
			continue
		var mid := String(m["id"])
		var caja := PanelContainer.new()
		caja.name = "Ministro_" + mid
		caja.add_theme_stylebox_override("panel", Tema.caja(Color("#123A58"), 12, Color("#2E6490"), 1))
		var v := VBoxContainer.new()
		v.add_theme_constant_override("separation", 6)
		caja.add_child(v)
		v.add_child(Tema.etiqueta(Idioma.t(String(m.get("rasgo", ""))), 11, Tema.TEXTO_SUAVE))
		var c: Dictionary = cambios.get(mid, {})
		var al := Tema.campo(tr("Alias"), 60, String(c.get("alias", m.get("alias", ""))))
		al.name = "Alias"
		al.text_changed.connect(func(t: String) -> void: poner_ministro(mid, "alias", t))
		v.add_child(al)
		var pp := OptionButton.new()
		pp.fit_to_longest_item = false  # el nombre más largo no ensancha la pantalla
		pp.name = "PartidoMinistro"
		pp.custom_minimum_size = Vector2(0, 48)
		pp.clip_text = true
		pp.add_item(tr("Independiente"))
		pp.set_item_metadata(0, Escenario.SIN_MILITANCIA)
		for p in partidos:
			pp.add_item("%s · %s" % [String(p["sigla"]), Idioma.t(String(p["nombre"]))])
			pp.set_item_metadata(pp.item_count - 1, String(p["id"]))
			if String(p["id"]) == String(c.get("partido", m.get("partido", ""))):
				pp.select(pp.item_count - 1)
		pp.item_selected.connect(func(i: int) -> void: poner_ministro(mid, "partido", String(pp.get_item_metadata(i))))
		v.add_child(pp)
		cuerpo.add_child(caja)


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


func _revisar() -> void:
	var errs := errores()
	if errs.is_empty():
		cuerpo.add_child(Tema.etiqueta("Todo en orden: el escenario se puede jugar y compartir.", 14, Tema.SUBE, false, 600))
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
