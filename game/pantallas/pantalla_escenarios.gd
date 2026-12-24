class_name PantallaEscenarios
extends Control
## §FD, Fase 2: elegir, copiar, compartir e importar escenarios (maqueta recursos/maquetas/editor_escenarios.html, pantallas 1 y 7).
## Tres pestañas: los del juego (solo lectura: se editan como copia), los míos y los importados de otros jugadores.

signal jugar(escenario: Dictionary)
signal editar(escenario: Dictionary, origen: String)
signal volver

const PESTANAS := [["juego", "Del juego"], ["epocas", "Épocas"], ["mios", "Míos"], ["importados", "Importados"]]
const AVISO_COMUNIDAD := "Escenario de la comunidad: Mis Años en La Moneda no lo respalda. Puede contener nombres reales."

static var pestana := "juego"  # se recuerda al volver del editor
static var busqueda := ""  # lo escrito en el buscador de «Del juego», «Míos» e «Importados» (R2-editor)

var datos: Dictionary = {}
var _col: VBoxContainer
var _lista: VBoxContainer
var _fichas: HBoxContainer
var _aviso: Label
var _buscar: LineEdit
var _borrar_pendiente := ""  # id del escenario que pide un segundo toque para borrarse
var _vista := ""  # pestaña (y época abierta): al cambiar, la lista vuelve arriba; al rearmar la misma (borrar, importar), no


func _ready() -> void:
	var mc := MarginContainer.new()
	mc.set_anchors_preset(Control.PRESET_FULL_RECT)
	for lado in ["left", "right"]:
		mc.add_theme_constant_override("margin_" + lado, 20)
	mc.add_theme_constant_override("margin_top", roundi(Tema.margen_superior(40.0)))
	mc.add_theme_constant_override("margin_bottom", 20)
	add_child(mc)
	set_meta("atras", func() -> void:
		if pestana == "epocas" and ListaEpocas.abierta != "":  # dentro de una época, Atrás vuelve a la lista de épocas
			ListaEpocas.abierta = ""
			_llenar()
		else:
			volver.emit())
	_col = VBoxContainer.new()
	_col.add_theme_constant_override("separation", 10)
	mc.add_child(_col)
	_col.add_child(Tema.etiqueta("Escenarios", 22, Tema.TEXTO, true))
	_col.add_child(Tema.etiqueta("Juega con otros partidos, otro Congreso u otro gabinete, o vive un gobierno de otra época.", 12, Tema.TEXTO_SUAVE))
	_fichas = HBoxContainer.new()
	_fichas.add_theme_constant_override("separation", 6)
	for p in PESTANAS:
		var b := Tema.boton_secundario(String(p[1]), Tema.CREMA, 44)
		b.name = "Pestana_" + String(p[0])
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.pressed.connect(_ir.bind(String(p[0])))
		_fichas.add_child(b)
	_col.add_child(_fichas)
	_aviso = Tema.etiqueta("", 12, Tema.ORO, false, 600)
	_aviso.visible = false
	_col.add_child(_aviso)
	_buscar = Tema.campo(tr("Buscar por título, autor o tema"), 40, busqueda)  # R2-editor: la pestaña Épocas trae su propio buscador
	_buscar.name = "BuscarEscenario"
	_buscar.text_changed.connect(func(t: String) -> void:
		busqueda = t
		_llenar())
	_col.add_child(_buscar)
	var sc := ScrollContainer.new()
	sc.size_flags_vertical = Control.SIZE_EXPAND_FILL
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_lista = VBoxContainer.new()
	_lista.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_lista.add_theme_constant_override("separation", 10)
	sc.add_child(_lista)
	_col.add_child(sc)
	var pie := HBoxContainer.new()
	pie.add_theme_constant_override("separation", 8)
	var nuevo := Tema.boton_secundario(tr("Nuevo escenario"), Tema.ORO)
	nuevo.name = "NuevoEscenario"
	nuevo.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	nuevo.pressed.connect(_nuevo)
	pie.add_child(nuevo)
	var imp := Tema.boton_secundario(tr("Importar"), Tema.CREMA)
	imp.name = "Importar"
	imp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	imp.pressed.connect(_abrir_importar)
	pie.add_child(imp)
	_col.add_child(pie)
	var vb := Tema.boton("Volver", Tema.OCEANO.lightened(0.14), Tema.TEXTO, 14, 48)
	vb.name = "Volver"
	vb.pressed.connect(func() -> void: volver.emit())
	_col.add_child(vb)
	_ir(pestana)


func _ir(p: String) -> void:
	pestana = p
	_borrar_pendiente = ""
	for b in _fichas.get_children():
		var activa := String(b.name) == "Pestana_" + p
		Tema.colorear(b as Button, Tema.ORO if activa else Color(Tema.PANEL, 0.78), Tema.TINTA if activa else Tema.CREMA, 14, Color("#2A6290"), 1)
	_llenar()


func escenarios() -> Array[Dictionary]:
	if pestana == "epocas":
		return []
	return AlmacenEscenarios.del_juego() if pestana == "juego" else AlmacenEscenarios.propios(pestana)


func refrescar() -> void:
	_llenar()


func _llenar() -> void:
	for h in _lista.get_children():
		h.queue_free()
	var vista := pestana + "/" + (ListaEpocas.abierta if pestana == "epocas" else "")
	if vista != _vista and _lista.get_parent() is ScrollContainer:
		_vista = vista
		(_lista.get_parent() as ScrollContainer).scroll_vertical = 0
	_buscar.visible = pestana != "epocas"  # la pestaña Épocas trae su propio buscador (gobernante o año) y el filtro por década
	if pestana == "epocas":  # §FD, Fase 6: gobiernos de Chile desde la Colonia (ListaEpocas)
		ListaEpocas.llenar(self, _lista)
		Movimiento.escalonar(_lista, 0.0, 0.03, 10)
		return
	var todos := escenarios()
	var hallados := todos.filter(func(e: Dictionary) -> bool: return coincide(e, busqueda))
	if not todos.is_empty() and hallados.is_empty():
		_lista.add_child(Tema.etiqueta(tr("Ningún escenario coincide con «%s».") % busqueda.strip_edges(), 13, Tema.TEXTO_SUAVE))
	if todos.is_empty():
		var vacio := tr("Aún no tienes escenarios propios. Copia uno del juego o crea uno nuevo.") if pestana == "mios" \
			else tr("Aún no importas escenarios. Pega el texto que te compartió otro jugador con «Importar».")
		_lista.add_child(Tema.etiqueta(vacio, 13, Tema.TEXTO_SUAVE))
	for e in hallados:
		_lista.add_child(_tarjeta(e))
	Movimiento.escalonar(_lista, 0.0, 0.03, 10)


static func coincide(e: Dictionary, texto: String) -> bool:
	## true si el título, el autor o la descripción traen lo buscado (sin distinguir mayúsculas ni tildes).
	var q := ListaFiguras._plano(texto.strip_edges())
	if q == "":
		return true
	for k in ["titulo", "autor", "descripcion"]:
		if ListaFiguras._plano(Idioma.t(str(e.get(k, "")))).contains(q) or ListaFiguras._plano(str(e.get(k, ""))).contains(q):
			return true
	return false


func _tarjeta(e: Dictionary) -> Control:
	var id := String(e.get("id", ""))
	var panel := PanelContainer.new()
	panel.name = "Escenario_" + id
	panel.add_theme_stylebox_override("panel", Tema.caja(Color("#123A58"), 14, Color("#2E6490"), 1))
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 6)
	panel.add_child(v)
	var m := MarginContainer.new()
	for lado in ["left", "right", "top"]:
		m.add_theme_constant_override("margin_" + lado, 12)
	var cab := VBoxContainer.new()
	cab.add_theme_constant_override("separation", 4)
	m.add_child(cab)
	v.add_child(m)
	cab.add_child(Tema.etiqueta(Idioma.t(str(e.get("titulo", id))), 16, Tema.ORO, true))
	var errs := Escenario.errores(e, datos)  # revisado: el catálogo de partidos basta para contarlos (aplicar armaría también eventos y mazo)
	var autor := str(e.get("autor", ""))
	var resumen := resumen_tarjeta(e, datos) if errs.is_empty() else tr("Borrador: %d cosas por corregir en «Revisar»") % errs.size()
	var meta := Tema.etiqueta(resumen + ((" · " + tr("de %s") % autor) if autor != "" else ""), 11, Tema.TEXTO_SUAVE if errs.is_empty() else Tema.BAJA)
	meta.name = "Resumen"
	cab.add_child(meta)
	var desc := str(e.get("descripcion", ""))
	if desc != "":
		var d := Tema.etiqueta(Idioma.t(desc), 12, Tema.TEXTO)
		d.max_lines_visible = 3  # tarjetas compactas: la descripción entera está en la ficha
		d.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		cab.add_child(d)
	var dil := DilemaEntrada.linea(e)  # §C5-4: la decisión con la que abre
	if dil != null:
		cab.add_child(dil)
	if pestana == "importados":
		cab.add_child(Tema.etiqueta(AVISO_COMUNIDAD, 11, Tema.CREMA))
	var mb := MarginContainer.new()
	for lado in ["left", "right", "bottom"]:
		mb.add_theme_constant_override("margin_" + lado, 12)
	var acciones := HBoxContainer.new()
	acciones.add_theme_constant_override("separation", 6)
	mb.add_child(acciones)
	v.add_child(mb)
	var j := Tema.boton(tr("Jugar"), Tema.ORO, Tema.TINTA, 14, 44)
	j.name = "Jugar"
	j.disabled = not errs.is_empty()  # un borrador se corrige antes de jugarlo
	j.pressed.connect(elegir_inicio.bind(e))
	acciones.add_child(j)
	var ed := Tema.boton_secundario(tr("Editar"), Tema.CREMA, 44)  # en «Del juego» e «Importados» se edita una copia
	ed.name = "Editar"
	ed.pressed.connect(func() -> void:
		if pestana == "mios":
			editar.emit(e, "mios")
		else:
			editar.emit(AlmacenEscenarios.copia(e), "nuevo"))
	acciones.add_child(ed)
	var cm := Tema.boton_secundario(tr("Compartir"), Tema.CREMA, 44)  # código corto, texto, archivo, ficha y borrar (CompartirEscenario.hoja)
	cm.name = "Compartir"
	cm.pressed.connect(func() -> void: CompartirEscenario.hoja(self, e, errs.is_empty(), pestana))
	acciones.add_child(cm)
	for b in acciones.get_children():
		(b as Control).size_flags_horizontal = Control.SIZE_EXPAND_FILL
	return panel


static func resumen_tarjeta(e: Dictionary, d: Dictionary) -> String:
	## «Dificultad · semanas · partidos · modos»: lo que hace falta para elegir sin abrir la ficha.
	var dif := DificultadEscenario.nivel(e, d)
	var partes: Array[String] = []
	partes.append((Idioma.t("Dificultad: %s") if bool(dif["medida"]) else Idioma.t("Dificultad estimada: %s")) % Idioma.t(String(DificultadEscenario.NIVELES[dif["nivel"]])))
	partes.append(Idioma.t("%d semanas") % int(DificultadEscenario.semanas(e, d)["gobierno"]))
	partes.append(Idioma.t("%d partidos") % Escenario.catalogo_partidos(d, e).size())
	if InicioEscenario.es_gobierno(e):
		partes.append(Idioma.t("sugiere empezar en el gobierno"))
	if EscenarioModos.jugador(e).size() > 0:
		partes.append(Idioma.t("con personaje"))
	return " · ".join(partes)


func elegir_inicio(e: Dictionary, modos: Dictionary = {}) -> void:
	## «Jugar»: el jugador elige si parte en la campaña o en el gobierno (HojaInicio) o, en una época, un modo (EpocaModos); la copia elegida sigue como siempre.
	HojaInicio.abrir(self, e, func(c: Dictionary) -> void: jugar.emit(c), modos)


func borrar(id: String) -> void:
	if _borrar_pendiente != id:  # un segundo toque confirma: borrar no se deshace
		_borrar_pendiente = id
		avisar(tr("Toca «Borrar» otra vez para borrar este escenario. No se puede deshacer."))
		return
	AlmacenEscenarios.borrar(id, pestana)
	_borrar_pendiente = ""
	avisar(tr("Escenario borrado."))
	_llenar()
	var hoja := find_child("HojaCompartir", false, false)
	if hoja != null:
		hoja.queue_free()


func avisar(t: String) -> void:
	_aviso.text = t
	_aviso.visible = true


func _nuevo() -> void:
	## Un escenario nuevo parte de Chile 2025 tal cual, con id y título propios.
	var base: Dictionary = {}
	for e in AlmacenEscenarios.del_juego():
		if String(e.get("id", "")) == "chile_2025":
			base = e
	if base.is_empty():
		return
	var e := AlmacenEscenarios.copia(base)
	e["id"] = AlmacenEscenarios.id_libre("mi_escenario")
	e["titulo"] = tr("Mi escenario")
	e["descripcion"] = ""
	editar.emit(e, "nuevo")


func _abrir_importar() -> void:
	## Hoja para pegar el texto de un escenario: se revisa con las mismas reglas que el editor y se guarda en «Importados».
	var capa := ColorRect.new()
	capa.name = "HojaImportar"
	capa.color = Color(Tema.OCEANO, 0.97)
	capa.set_anchors_preset(Control.PRESET_FULL_RECT)
	capa.set_meta("atras", capa.queue_free)
	add_child(capa)
	var mc := MarginContainer.new()
	mc.set_anchors_preset(Control.PRESET_FULL_RECT)
	for lado in ["left", "right"]:
		mc.add_theme_constant_override("margin_" + lado, 20)
	mc.add_theme_constant_override("margin_top", roundi(Tema.margen_superior(40.0)))
	mc.add_theme_constant_override("margin_bottom", 20)
	capa.add_child(mc)
	var c := VBoxContainer.new()
	c.add_theme_constant_override("separation", 10)
	mc.add_child(c)
	c.add_child(Tema.etiqueta("Importar un escenario", 20, Tema.TEXTO, true))
	c.add_child(Tema.etiqueta(AVISO_COMUNIDAD, 12, Tema.CREMA))
	c.add_child(Tema.etiqueta("Pega el código corto (empieza con MAM1:) o el texto completo del escenario, o abre el archivo .json.", 12, Tema.TEXTO_SUAVE))
	var te := TextEdit.new()
	te.name = "TextoEscenario"
	te.size_flags_vertical = Control.SIZE_EXPAND_FILL
	te.custom_minimum_size = Vector2(0, 160)
	te.wrap_mode = TextEdit.LINE_WRAPPING_BOUNDARY
	te.add_theme_font_override("font", Tema.fuente_texto(400))
	te.add_theme_font_size_override("font_size", 12)
	te.add_theme_color_override("font_color", Tema.CREMA)
	te.add_theme_stylebox_override("normal", Tema.caja(Color("#0F2D46"), 10, Color("#5D7A94"), 1))
	te.add_theme_stylebox_override("focus", Tema.caja(Color("#0F2D46"), 10, Tema.ORO, 2))
	c.add_child(te)
	var errores := Tema.etiqueta("", 12, Tema.BAJA)
	errores.name = "ErroresImportar"
	c.add_child(errores)
	var fila := HBoxContainer.new()
	fila.add_theme_constant_override("separation", 8)
	var pegar := Tema.boton_secundario(tr("Pegar"), Tema.CREMA, 48)
	pegar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	pegar.pressed.connect(func() -> void: _pegar(te))
	fila.add_child(pegar)
	if CompartirEscenario.hay_selector():  # R2-editor: un .json desde el teléfono (Android: selector del sistema) o el escritorio
		var arch := Tema.boton_secundario(tr("Abrir archivo"), Tema.CREMA, 48)
		arch.name = "AbrirArchivo"
		arch.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var al_leer := func(t: String) -> void:
			if is_instance_valid(te):
				te.text = t
				errores.text = tr("No se pudo leer el archivo.") if t == "" else ""
		arch.pressed.connect(func() -> void: CompartirEscenario.abrir_json(al_leer))
		fila.add_child(arch)
	var ok := Tema.boton(tr("Revisar e importar"), Tema.ORO, Tema.TINTA, 14, 48)
	ok.name = "RevisarImportar"
	ok.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	ok.pressed.connect(func() -> void:
		var r := importar(te.text)
		if bool(r["ok"]):
			capa.queue_free()
		else:
			errores.text = "\n".join((r["errores"] as Array).slice(0, 6).map(func(x: Variant) -> String: return "• " + ErroresEscenario.texto(String(x)))))
	fila.add_child(ok)
	c.add_child(fila)
	var cerrar := Tema.boton("Cancelar", Tema.OCEANO.lightened(0.14), Tema.TEXTO, 14, 48)
	cerrar.pressed.connect(capa.queue_free)
	c.add_child(cerrar)


var _al_leer: JavaScriptObject  # web: la llamada de vuelta del portapapeles debe seguir viva hasta que el navegador responda


func _pegar(te: TextEdit) -> void:
	## En la web el portapapeles del navegador se lee con su propia API (pide permiso); en el resto, el del sistema.
	if OS.has_feature("web") and bool(JavaScriptBridge.eval("!!(navigator.clipboard && navigator.clipboard.readText)", true)):  # i18n: no
		_al_leer = JavaScriptBridge.create_callback(func(args: Array) -> void:
			if is_instance_valid(te) and not args.is_empty():
				te.text = str(args[0]))
		var nav: JavaScriptObject = JavaScriptBridge.get_interface("navigator")
		nav.clipboard.readText().then(_al_leer)
		return
	te.text = DisplayServer.clipboard_get()


func importar(texto: String) -> Dictionary:
	## Importa el texto pegado; si sirve, cambia a la pestaña «Importados» para mostrarlo.
	var r := AlmacenEscenarios.importar(texto, datos)
	if bool(r["ok"]):
		_ir("importados")
		avisar(tr("Importado: %s") % String((r["escenario"] as Dictionary).get("titulo", "")))
	elif (r["errores"] as Array).is_empty():
		r["errores"] = [tr("No se pudo guardar el escenario en este equipo.")]
	return r
