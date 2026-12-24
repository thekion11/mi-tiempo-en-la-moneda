class_name HojaTablaDesafio
extends ColorRect
## Desafío de la semana v2 (24-dic-2026): hoja para pegar el código del resultado de un amigo (o el texto entero que publicó en Reddit) y
## agregarlo a la tabla de la semana. El código se comprueba aquí, reproduciendo la partida (TablaDesafio.agregar): tarda un momento, así
## que primero se dice «Comprobando…». El apodo lo escribe quien pega y queda solo en este dispositivo.

var pantalla: PantallaDesafio
var _texto: TextEdit
var _alias: LineEdit
var _estado: Label
var _ok: Button
var _al_leer: JavaScriptObject  # web: la llamada de vuelta del portapapeles debe seguir viva hasta que el navegador responda


static func crear(pd: PantallaDesafio) -> HojaTablaDesafio:
	var h := HojaTablaDesafio.new()
	h.pantalla = pd
	return h


func _ready() -> void:
	name = "HojaTablaDesafio"
	color = Color(Tema.OCEANO, 0.97)
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	set_meta("atras", queue_free)
	var mc := MarginContainer.new()
	mc.set_anchors_preset(Control.PRESET_FULL_RECT)
	for lado in ["left", "right"]:
		mc.add_theme_constant_override("margin_" + lado, roundi(Disposicion.lado(20.0, 760.0)))
	mc.add_theme_constant_override("margin_top", roundi(Tema.margen_superior(40.0)))
	mc.add_theme_constant_override("margin_bottom", 20)
	add_child(mc)
	var c := FilasUI.col(10)
	mc.add_child(c)
	c.add_child(Tema.etiqueta(Idioma.t("Agregar el resultado de un amigo"), 20, Tema.TEXTO, true))
	c.add_child(Tema.etiqueta(Idioma.t("Pega su código (empieza con MAM1:) o todo el texto que publicó. El juego reproduce su partida en este teléfono para comprobarla: un código alterado, de otra semana o de otra versión no entra."), 12, Tema.TEXTO_SUAVE))
	_texto = TextEdit.new()
	_texto.name = "TextoCodigo"
	_texto.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_texto.custom_minimum_size = Vector2(0, 140)
	_texto.wrap_mode = TextEdit.LINE_WRAPPING_BOUNDARY
	_texto.add_theme_font_override("font", Tema.fuente_texto(400))
	_texto.add_theme_font_size_override("font_size", 12)
	_texto.add_theme_color_override("font_color", Tema.CREMA)
	_texto.add_theme_stylebox_override("normal", Tema.caja(Color("#0F2D46"), 10, Color("#5D7A94"), 1))
	_texto.add_theme_stylebox_override("focus", Tema.caja(Color("#0F2D46"), 10, Tema.ORO, 2))
	c.add_child(_texto)
	_alias = Tema.campo(Idioma.t("Apodo (solo lo ves tú)"), TablaDesafio.ALIAS_MAX)
	_alias.name = "AliasAmigo"
	c.add_child(_alias)
	_estado = Tema.etiqueta("", 12, Tema.CREMA, false, 600)
	_estado.name = "EstadoCodigo"
	c.add_child(_estado)
	var fila := HBoxContainer.new()
	fila.add_theme_constant_override("separation", 8)
	var pegar := Tema.boton_secundario(Idioma.t("Pegar"), Tema.CREMA, 48)
	pegar.name = "PegarCodigo"
	pegar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	pegar.pressed.connect(_pegar)
	fila.add_child(pegar)
	_ok = Tema.boton(Idioma.t("Comprobar y agregar"), Tema.ORO, Tema.TINTA, 14, 48)
	_ok.name = "ComprobarCodigo"
	_ok.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_ok.pressed.connect(comprobar)
	fila.add_child(_ok)
	c.add_child(fila)
	var cerrar := Tema.boton(Idioma.t("Cerrar"), Tema.OCEANO.lightened(0.14), Tema.TEXTO, 14, 48)
	cerrar.name = "CerrarHojaTabla"
	cerrar.pressed.connect(queue_free)
	c.add_child(cerrar)


func comprobar() -> void:
	## Comprueba el texto pegado: primero avisa (reproducir una partida corta tarda un momento) y luego agrega o explica el rechazo.
	if _texto.text.strip_edges() == "":
		_estado.text = Idioma.t("Pega primero el código de tu amigo.")
		return
	_ok.disabled = true
	_estado.add_theme_color_override("font_color", Tema.CREMA)
	_estado.text = Idioma.t("Comprobando: el juego está reproduciendo la partida…")
	await get_tree().process_frame
	await get_tree().process_frame
	var r := TablaDesafio.agregar(_texto.text, _alias.text, pantalla.datos, String(pantalla.semana["clave"]))
	if not is_instance_valid(self):
		return
	_ok.disabled = false
	if bool(r["ok"]):
		var f: Dictionary = r["fila"]
		pantalla.refrescar_tabla()
		pantalla.avisar(Idioma.t("Comprobado: %s, %s puntos.") % [String(f["alias"]), Tema.miles(int(f["puntaje"]))] if not bool(r["repetido"]) else Idioma.t("Ese resultado ya estaba en la tabla: se actualizó el apodo."))
		queue_free()
		return
	_estado.add_theme_color_override("font_color", Tema.BAJA_TEXTO)
	_estado.text = String(r["texto"])


func _pegar() -> void:
	## En la web el portapapeles del navegador se lee con su propia API (pide permiso); en el resto, el del sistema.
	if OS.has_feature("web") and bool(JavaScriptBridge.eval("!!(navigator.clipboard && navigator.clipboard.readText)", true)):  # i18n: no
		_al_leer = JavaScriptBridge.create_callback(func(args: Array) -> void:
			if is_instance_valid(_texto) and not args.is_empty():
				_texto.text = str(args[0]))
		var nav: JavaScriptObject = JavaScriptBridge.get_interface("navigator")
		nav.clipboard.readText().then(_al_leer)
		return
	_texto.text = DisplayServer.clipboard_get()
