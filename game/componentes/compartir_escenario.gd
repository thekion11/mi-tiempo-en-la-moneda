class_name CompartirEscenario
extends RefCounted
## Compartir e importar escenarios desde el teléfono (R2-editor, 23-dic-2026; evaluación: «en Android solo se importa pegando; no hay
## código corto, ni compartir nativo, ni importar un .json desde el teléfono»).
## - Compartir nativo: en Android abre el selector del sistema («Compartir con…», intent ACTION_SEND por el complemento AndroidRuntime
##   que trae Godot); en la web, navigator.share si el navegador lo tiene. Si no hay, copia al portapapeles y lo dice.
## - Abrir un .json: el selector de archivos del sistema (DisplayServer.file_dialog_show; en Android usa el Storage Access Framework y
##   devuelve una URI que FileAccess lee). En la web no hay selector nativo: se importa pegando.
## - Guardar un .json: en Android y escritorio con el diálogo del sistema; en la web, descarga del navegador (AlmacenEscenarios).
## - Abrir en Android (semana del 29-dic, ítem 69: «el teléfono no abre un escenario que te mandan»): el selector de Android filtra por tipo
##   MIME, no por extensión, y la app de mensajería o la carpeta de descargas suele marcar un .json recibido como «application/octet-stream»
##   o «text/plain» (o lo guarda como .txt): con solo «application/json» el archivo aparecía gris y no se podía elegir. Al abrir, en Android
##   se aceptan también esos dos tipos; `leer` corta al tamaño máximo y «Revisar e importar» rechaza lo que no sea un escenario. El filtro
##   de guardar y los de escritorio quedan igual (en el escritorio el filtro por extensión ya deja elegir el .json).
## Abrir el .json directo desde otra app («Abrir con…» o «Compartir» hacia el juego) necesita un filtro de intent en el manifiesto, y Godot
## solo lo agrega con la compilación Gradle (export_presets.cfg › gradle_build/use_gradle_build, hoy false; docs/REVISION.md › A1): queda
## pendiente hasta que se active.

const FILTRO := "*.json;Escenario;application/json"  # i18n: no
const FILTRO_ABRIR_ANDROID := "*.json,*.txt;Escenario;application/json,text/plain,application/octet-stream"  # i18n: no

static var _al_compartir: JavaScriptObject  # web: las llamadas de vuelta deben seguir vivas mientras el navegador responde


static func hay_nativo() -> bool:
	if OS.has_feature("android"):
		return Engine.has_singleton("AndroidRuntime")
	if OS.has_feature("web"):
		return bool(JavaScriptBridge.eval("!!(navigator.share)", true))  # i18n: no
	return false


static func compartir(texto: String, titulo: String) -> String:
	## Comparte `texto` con otra app; devuelve "nativo" si abrió el selector del sistema o "copiado" si lo dejó en el portapapeles.
	if OS.has_feature("android") and Engine.has_singleton("AndroidRuntime"):
		var rt: Object = Engine.get_singleton("AndroidRuntime")
		var intent_c: JavaClass = JavaClassWrapper.wrap("android.content.Intent")
		var actividad: Object = rt.call("getActivity")
		if intent_c != null and actividad != null:
			var intent: Object = intent_c.call("Intent")  # i18n: no
			intent.call("setAction", "android.intent.action.SEND")
			intent.call("putExtra", "android.intent.extra.SUBJECT", titulo)
			intent.call("putExtra", "android.intent.extra.TEXT", texto)
			intent.call("setType", "text/plain")
			actividad.call("startActivity", intent_c.call("createChooser", intent, titulo))
			return "nativo"
	if OS.has_feature("web") and hay_nativo():
		var datos: JavaScriptObject = JavaScriptBridge.create_object("Object")  # i18n: no
		datos.title = titulo
		datos.text = texto
		var nav: JavaScriptObject = JavaScriptBridge.get_interface("navigator")
		_al_compartir = JavaScriptBridge.create_callback(func(_a: Array) -> void: pass)
		nav.share(datos).catch(_al_compartir)
		return "nativo"
	DisplayServer.clipboard_set(texto)
	return "copiado"


static func hay_selector() -> bool:
	## true si el sistema tiene un selector de archivos nativo (Android, Windows, macOS, Linux).
	return not OS.has_feature("web") and DisplayServer.has_feature(DisplayServer.FEATURE_NATIVE_DIALOG_FILE)


static func filtros_abrir(android: bool) -> PackedStringArray:
	## Filtro del selector al abrir: en Android, también los tipos con que llega un .json recibido (ver la cabecera); en el resto, el de siempre.
	return PackedStringArray([FILTRO_ABRIR_ANDROID if android else FILTRO])


static func abrir_json(al_leer: Callable) -> bool:
	## Abre el selector de archivos del sistema y llama a `al_leer(texto)` con el contenido del archivo elegido ("" si no se pudo leer).
	if not hay_selector():
		return false
	DisplayServer.file_dialog_show(Idioma.t("Abrir escenario"), OS.get_system_dir(OS.SYSTEM_DIR_DOWNLOADS), "", false, DisplayServer.FILE_DIALOG_MODE_OPEN_FILE,
		filtros_abrir(OS.has_feature("android")), func(ok: bool, rutas: PackedStringArray, _filtro: int) -> void:
			if ok and not rutas.is_empty():
				al_leer.call(leer(rutas[0])))
	return true


static func leer(ruta: String) -> String:
	## El texto de un archivo (ruta o URI del sistema), sin pasar del tamaño máximo de un escenario más un margen; "" si no se pudo.
	var f := FileAccess.open(ruta, FileAccess.READ)
	if f == null:
		return ""
	var tope := int(Escenario.reglas().get("max_bytes", 0)) * 4  # el texto con sangría pesa más que el JSON compacto que mide la regla
	var b := f.get_buffer(mini(int(f.get_length()), tope))
	f.close()
	return b.get_string_from_utf8()


static func guardar_json(esc: Dictionary, al_terminar: Callable) -> void:
	## Guarda el escenario como .json: diálogo del sistema donde lo hay (Android incluido); si no, AlmacenEscenarios.exportar_archivo.
	var nombre := String(esc.get("id", "escenario")) + ".json"
	if hay_selector():
		DisplayServer.file_dialog_show(Idioma.t("Guardar escenario"), OS.get_system_dir(OS.SYSTEM_DIR_DOWNLOADS), nombre, false, DisplayServer.FILE_DIALOG_MODE_SAVE_FILE,
			PackedStringArray([FILTRO]), func(ok: bool, rutas: PackedStringArray, _filtro: int) -> void:
				if not ok or rutas.is_empty():
					return
				var f := FileAccess.open(rutas[0], FileAccess.WRITE)
				if f == null:
					al_terminar.call(Idioma.t("No se pudo guardar el archivo."))
					return
				f.store_string(AlmacenEscenarios.texto(esc))
				f.close()
				al_terminar.call(Idioma.t("Archivo guardado.")))
		return
	var ruta := AlmacenEscenarios.exportar_archivo(esc)
	al_terminar.call(Idioma.t("No se pudo guardar el archivo.") if ruta == "" else Idioma.t("Archivo listo: %s") % ruta)


static func hoja(pe: PantallaEscenarios, e: Dictionary, listo: bool, origen: String) -> Control:
	## Hoja «Compartir» de una tarjeta de la lista: código corto, compartir con otra app, texto completo, archivo, ficha y, en «Míos» e
	## «Importados», borrar. Un borrador (con errores) se comparte igual, pero no trae ficha.
	var capa := ColorRect.new()
	capa.name = "HojaCompartir"
	capa.color = Color(Tema.OCEANO, 0.97)
	capa.set_anchors_preset(Control.PRESET_FULL_RECT)
	capa.set_meta("atras", capa.queue_free)
	pe.add_child(capa)
	var mc := MarginContainer.new()
	mc.set_anchors_preset(Control.PRESET_FULL_RECT)
	for lado in ["left", "right"]:
		mc.add_theme_constant_override("margin_" + lado, 20)
	mc.add_theme_constant_override("margin_top", roundi(Tema.margen_superior(40.0)))
	mc.add_theme_constant_override("margin_bottom", 20)
	capa.add_child(mc)
	var sc := ScrollContainer.new()
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	mc.add_child(sc)
	var c := VBoxContainer.new()
	c.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	c.add_theme_constant_override("separation", 10)
	sc.add_child(c)
	var titulo := Idioma.t(str(e.get("titulo", "")))
	c.add_child(Tema.etiqueta(Idioma.t("Compartir «%s»") % titulo, 18, Tema.TEXTO, true))
	var cod := AlmacenEscenarios.codigo(e)
	var kb := func(n: int) -> String: return Tema.dec(float(n) / 1024.0) + " KB"
	c.add_child(Tema.etiqueta(Idioma.t("El código corto pesa %s y el texto completo %s. Los dos se importan igual: Escenarios › Importar.") % [kb.call(cod.length()), kb.call(FichaEscenario.bytes_texto(e))], 12, Tema.TEXTO_SUAVE))
	var aviso := Tema.etiqueta("", 12, Tema.ORO, false, 600)
	aviso.name = "AvisoCompartir"
	var decir := func(t: String) -> void:
		aviso.text = t
		pe.avisar(t)
	var botones: Array = [["CopiarCodigo", "Copiar código corto", true, func() -> void:
		DisplayServer.clipboard_set(cod)
		decir.call(Idioma.t("Código copiado. Pégalo en un comentario de itch.io o en un mensaje."))]]
	if hay_nativo():
		botones.append(["CompartirNativo", "Compartir con otra app", true, func() -> void:
			if compartir(cod, titulo) == "copiado":
				decir.call(Idioma.t("Código copiado. Pégalo en un comentario de itch.io o en un mensaje."))])
	botones.append(["CopiarTexto", "Copiar texto completo", true, func() -> void:
		AlmacenEscenarios.copiar(e)
		decir.call(Idioma.t("Texto copiado. Pégalo en un comentario o mensaje para compartir el escenario."))])
	botones.append(["DescargarArchivo", "Guardar archivo .json", true, func() -> void: guardar_json(e, decir)])
	botones.append(["CopiarFicha", "Copiar ficha", listo, func() -> void:
		if FichaEscenario.copiar(e, pe.datos):
			decir.call(Idioma.t("Ficha copiada. Mándala junto al código o al texto del escenario para presentarlo."))])
	for b in botones:
		var bt := Tema.boton_secundario(Idioma.t(String(b[1])), Tema.CREMA, 48)
		bt.name = String(b[0])
		bt.disabled = not bool(b[2])
		bt.pressed.connect(b[3])
		c.add_child(bt)
	c.add_child(aviso)
	if origen in ["mios", "importados"]:
		var bo := Tema.boton_secundario(Idioma.t("Borrar"), Tema.BAJA, 48)
		bo.name = "Borrar"
		bo.pressed.connect(func() -> void:
			pe.borrar(str(e.get("id", "")))  # el primer toque pide confirmar; el segundo borra y cierra la hoja
			if is_instance_valid(aviso):
				aviso.text = pe._aviso.text)
		c.add_child(bo)
	var cerrar := Tema.boton(Idioma.t("Cerrar"), Tema.OCEANO.lightened(0.14), Tema.TEXTO, 14, 48)
	cerrar.name = "CerrarCompartir"
	cerrar.pressed.connect(capa.queue_free)
	c.add_child(cerrar)
	return capa
