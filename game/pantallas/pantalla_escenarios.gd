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

var datos: Dictionary = {}
var _col: VBoxContainer
var _lista: VBoxContainer
var _fichas: HBoxContainer
var _aviso: Label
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
	if pestana == "epocas":  # §FD, Fase 6: gobiernos de Chile desde la Colonia (ListaEpocas)
		ListaEpocas.llenar(self, _lista)
		Movimiento.escalonar(_lista, 0.0, 0.03, 10)
		return
	var todos := escenarios()
	if todos.is_empty():
		var vacio := tr("Aún no tienes escenarios propios. Copia uno del juego o crea uno nuevo.") if pestana == "mios" \
			else tr("Aún no importas escenarios. Pega el texto que te compartió otro jugador con «Importar».")
		_lista.add_child(Tema.etiqueta(vacio, 13, Tema.TEXTO_SUAVE))
	for e in todos:
		_lista.add_child(_tarjeta(e))
	Movimiento.escalonar(_lista, 0.0, 0.03, 10)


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
	var resumen := (tr("%d partidos") % Escenario.catalogo_partidos(datos, e).size()) if errs.is_empty() else tr("Borrador: %d cosas por corregir en «Revisar»") % errs.size()
	cab.add_child(Tema.etiqueta(resumen + ((" · " + tr("de %s") % autor) if autor != "" else ""), 11, Tema.TEXTO_SUAVE if errs.is_empty() else Tema.BAJA))
	var desc := str(e.get("descripcion", ""))
	if desc != "":
		cab.add_child(Tema.etiqueta(Idioma.t(desc), 12, Tema.TEXTO))
	if pestana == "importados":
		cab.add_child(Tema.etiqueta(AVISO_COMUNIDAD, 11, Tema.CREMA))
	var mb := MarginContainer.new()
	for lado in ["left", "right", "bottom"]:
		mb.add_theme_constant_override("margin_" + lado, 12)
	var acciones := GridContainer.new()
	acciones.columns = 2
	acciones.add_theme_constant_override("h_separation", 6)
	acciones.add_theme_constant_override("v_separation", 6)
	mb.add_child(acciones)
	v.add_child(mb)
	var j := Tema.boton(tr("Jugar"), Tema.ORO, Tema.TINTA, 14, 44)
	j.name = "Jugar"
	j.disabled = not errs.is_empty()  # un borrador se corrige antes de jugarlo
	j.pressed.connect(elegir_inicio.bind(e))
	acciones.add_child(j)
	var ed := Tema.boton_secundario(tr("Editar") if pestana == "mios" else tr("Editar una copia"), Tema.CREMA, 44)
	ed.name = "Editar"
	ed.pressed.connect(func() -> void:
		if pestana == "mios":
			editar.emit(e, "mios")
		else:
			editar.emit(AlmacenEscenarios.copia(e), "nuevo"))
	acciones.add_child(ed)
	var cp := Tema.boton_secundario(tr("Copiar texto"), Tema.CREMA, 44)
	cp.name = "CopiarTexto"
	cp.pressed.connect(func() -> void:
		AlmacenEscenarios.copiar(e)
		avisar(tr("Texto copiado. Pégalo en un comentario o mensaje para compartir el escenario.")))
	acciones.add_child(cp)
	var ar := Tema.boton_secundario(tr("Descargar archivo"), Tema.CREMA, 44)
	ar.name = "DescargarArchivo"
	ar.pressed.connect(func() -> void:
		var ruta := AlmacenEscenarios.exportar_archivo(e)
		avisar(tr("No se pudo guardar el archivo.") if ruta == "" else tr("Archivo listo: %s") % ruta))
	ar.visible = not OS.has_feature("android")  # en Android la carpeta del juego es privada: se comparte con «Copiar texto»
	acciones.add_child(ar)
	if pestana != "juego":
		var fi := Tema.boton_secundario(tr("Copiar ficha"), Tema.CREMA, 44)  # tarjeta para la galería o para mandar junto al texto
		fi.name = "CopiarFicha"
		fi.disabled = not errs.is_empty()
		fi.pressed.connect(func() -> void:
			if FichaEscenario.copiar(e, datos):
				avisar(tr("Ficha copiada. Mándala junto al texto del escenario para presentarlo.")))
		acciones.add_child(fi)
		var bo := Tema.boton_secundario(tr("Borrar"), Tema.BAJA, 44)
		bo.name = "Borrar"
		bo.pressed.connect(_borrar.bind(id))
		acciones.add_child(bo)
	for b in acciones.get_children():
		(b as Control).size_flags_horizontal = Control.SIZE_EXPAND_FILL
	return panel


func elegir_inicio(e: Dictionary, modos: Dictionary = {}) -> void:
	## «Jugar»: el jugador elige si parte en la campaña o en el gobierno (HojaInicio) o, en una época, un modo (EpocaModos); la copia elegida sigue como siempre.
	HojaInicio.abrir(self, e, func(c: Dictionary) -> void: jugar.emit(c), modos)


func _borrar(id: String) -> void:
	if _borrar_pendiente != id:  # un segundo toque confirma: borrar no se deshace
		_borrar_pendiente = id
		avisar(tr("Toca «Borrar» otra vez para borrar este escenario. No se puede deshacer."))
		return
	AlmacenEscenarios.borrar(id, pestana)
	_borrar_pendiente = ""
	avisar(tr("Escenario borrado."))
	_llenar()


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
	c.add_child(Tema.etiqueta("Pega el texto completo del escenario, desde la primera llave hasta la última.", 12, Tema.TEXTO_SUAVE))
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
