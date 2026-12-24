class_name PanelEstadisticas
extends Control
## Pantalla «Estadísticas» (punto 10 de la lista para el Fondo Audiovisual, docs/ESTADISTICAS_ANONIMAS.md): los conteos anónimos de
## Estadisticas (partidas empezadas y terminadas, mandatos cerrados, desenlaces y logros alcanzados, cuántas veces cada uno) y un botón
## para exportarlos como JSON (al portapapeles y a un archivo) para la postulación. Se abre desde la galería «Finales y logros» y desde
## Ajustes. En Ajustes va además el interruptor «Compartir estadísticas anónimas», que solo se enciende tras aceptar una tarjeta de
## consentimiento que dice qué se enviaría. Los finales no alcanzados no se nombran (sin adelantar sorpresas). Solo presentación.

var leyes: Dictionary = {}
var _aviso: Toast
static var _vistas: Dictionary = {}  # rótulo -> cifra que se mostró la última vez en esta sesión


static func crear(p_leyes: Dictionary = {}) -> PanelEstadisticas:
	var p := PanelEstadisticas.new()
	p.name = "PanelEstadisticas"
	p.leyes = p_leyes
	p.set_meta("atras", p.queue_free)  # botón Atrás de Android
	return p


static func leyes_de(n: Node) -> Dictionary:
	## Las leyes de la partida abierta en Main (Ajustes se abre sin ellas) o, si no hay Main, las del archivo.
	var principal: Node = n.get_tree().current_scene if n != null and n.is_inside_tree() else null
	var d: Variant = principal.get("datos") if principal != null else null
	if d is Dictionary and (d as Dictionary).get("leyes") is Dictionary:
		return d["leyes"]
	return Datos.leer_json("res://data/leyes.json")


static func filas(d: Dictionary, p_leyes: Dictionary) -> Dictionary:
	## {desenlaces: [{id, titulo, veces}], logros: [...], gobierno: [...]} con solo lo alcanzado, en el orden del catálogo.
	var res := {"desenlaces": [], "logros": [], "gobierno": []}
	for f in Desenlaces.catalogo(p_leyes):
		if int(d["desenlaces"].get(f["id"], 0)) > 0:
			res["desenlaces"].append({"id": f["id"], "titulo": f["titulo"], "veces": int(d["desenlaces"][f["id"]])})
	for l in LogrosCarrera.catalogo(p_leyes):
		var id := String(l["id"])
		if int(d["logros"].get(id, 0)) > 0:
			res["logros"].append({"id": id, "titulo": LogrosCarrera.texto(l)["nombre"], "veces": int(d["logros"][id])})
	for l in p_leyes.get("logros", {}).get("catalogo", []):
		var id := String(l["id"])
		if int(d["logros_gobierno"].get(id, 0)) > 0:
			res["gobierno"].append({"id": id, "titulo": String(l["nombre"]), "veces": int(d["logros_gobierno"][id])})
	return res


func _ready() -> void:
	if leyes.is_empty():
		leyes = leyes_de(self)
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	var velo := ColorRect.new()
	velo.color = Color(0.02, 0.07, 0.12, 0.92)
	velo.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(velo)
	var r := Estadisticas.resumen(leyes)
	var col := FilasUI.col(10)
	col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	col.add_child(Tema.etiqueta("TU ACTIVIDAD", 10, Tema.ORO, true))
	col.add_child(Tema.etiqueta("Estadísticas", 20, Tema.TEXTO, true))
	col.add_child(Tema.etiqueta("Solo conteos, guardados en este equipo: sin nombres ni datos personales. Las partidas con trucos no suman.", 11, Tema.TEXTO_SUAVE))
	var cifras := HBoxContainer.new()
	cifras.add_theme_constant_override("separation", 8)
	for c in [[r["partidas_empezadas"], tr("Partidas empezadas")], [r["partidas_terminadas"], tr("Partidas terminadas")], [r["mandatos_cerrados"], tr("Mandatos completos")]]:
		cifras.add_child(_cifra(int(c[0]), String(c[1])))
	col.add_child(cifras)
	var d := filas(Estadisticas.cargar(), leyes)
	var secciones := [[tr("Finales alcanzados: %d de %d") % [r["desenlaces_distintos"], r["desenlaces_total"]], d["desenlaces"]],
		[tr("Logros para rejugar: %d de %d") % [r["logros_distintos"], r["logros_total"]], d["logros"]],
		[tr("Logros del gobierno: %d de %d") % [r["logros_gobierno_distintos"], r["logros_gobierno_total"]], d["gobierno"]]]
	for s in secciones:
		col.add_child(FilasUI.titulo(String(s[0])))
		if (s[1] as Array).is_empty():
			col.add_child(Tema.etiqueta("Todavía ninguno.", 11, Tema.TEXTO_SUAVE))
		for f in s[1]:
			col.add_child(_fila(f))
	col.add_child(Tema.etiqueta(tr("Compartir estadísticas anónimas: %s") % (tr("activado") if Ajustes.compartir_estadisticas else tr("desactivado")), 11, Tema.TEXTO_SUAVE))
	var sc := FilasUI.scroll(col)
	var v := FilasUI.col(8)
	v.add_child(sc)
	var botones := HBoxContainer.new()
	botones.add_theme_constant_override("separation", 8)
	var exp := Tema.boton_secundario("Exportar (JSON)", Tema.ORO, 48.0)
	exp.name = "Exportar"
	exp.pressed.connect(_exportar)
	var cerrar := Tema.boton("Cerrar", Tema.ROJO, Tema.TEXTO, 14, 48)
	cerrar.name = "Cerrar"
	cerrar.pressed.connect(queue_free)
	for b in [exp, cerrar]:
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.custom_minimum_size.x = 0.0
		botones.add_child(b)
	v.add_child(botones)
	var tarjeta := FilasUI.tarjeta(v)
	tarjeta.set_anchors_preset(Control.PRESET_FULL_RECT)
	tarjeta.offset_left = Disposicion.lado(12.0, 760.0)
	tarjeta.offset_right = -Disposicion.lado(12.0, 760.0)
	tarjeta.offset_top = Tema.margen_superior(24.0)
	tarjeta.offset_bottom = -maxf(12.0, Tema.margen_inferior(12.0))
	add_child(tarjeta)
	_aviso = Toast.new()
	add_child(_aviso)


func _cifra(n: int, texto: String) -> Control:
	var v := FilasUI.col(0)
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var num := Tema.etiqueta_corta(Tema.miles(n), 26, Tema.ORO, true)
	num.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var previo := int(_vistas.get(texto, n))  # si jugaste desde la última vez que la abriste, la cifra cuenta desde la de entonces
	_vistas[texto] = n
	if previo != n:
		Movimiento.contar(num, float(n), func(x: float) -> String: return Tema.miles(roundi(x)), float(previo), Movimiento.ENFASIS, 0.1)
	v.add_child(num)
	var t := Tema.etiqueta(texto, 11, Tema.TEXTO_SUAVE)
	t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(t)
	var c := FilasUI.tarjeta(v, FilasUI.HONDO)
	c.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	return c


func _fila(f: Dictionary) -> Control:
	var h := HBoxContainer.new()
	h.name = "Fila_" + String(f["id"])
	h.add_theme_constant_override("separation", 8)
	var t := Tema.etiqueta(Idioma.t(String(f["titulo"])), 13, Tema.TEXTO)
	t.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	h.add_child(t)
	h.add_child(Tema.etiqueta_corta(Tema.cuantos(int(f["veces"]), "vez", "veces"), 12, Tema.ORO, true))
	return h


func _exportar() -> void:
	## Copia el JSON al portapapeles y lo deja en un archivo junto a los del juego (para adjuntarlo a la postulación).
	var t := Estadisticas.exportar(leyes)
	DisplayServer.clipboard_set(t)
	var ruta := Estadisticas.guardar_exportacion(leyes)
	Feedback.sonar("toque")
	if _aviso != null:
		_aviso.mostrar(Idioma.t("Estadísticas copiadas y guardadas en: ") + ruta if ruta != "" else Idioma.t("Estadísticas copiadas al portapapeles."))


static func filas_ajustes(padre: Control, avisar: Callable) -> VBoxContainer:
	## Ajustes: explicación, interruptor «Compartir estadísticas anónimas» (pide consentimiento al encender) y «Ver estadísticas».
	var v := FilasUI.col(8)
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	v.add_child(Tema.etiqueta("Estadísticas: el juego cuenta en este equipo las partidas que empiezas y terminas y los finales y logros que alcanzas. Solo conteos, sin datos personales. Puedes verlos y exportarlos.", 11, Tema.TEXTO_SUAVE))
	var cb := CheckButton.new()
	cb.name = "CompartirEstadisticas"
	Interruptor.aplicar(cb)
	cb.text = Idioma.t("Compartir estadísticas anónimas")
	cb.custom_minimum_size = Vector2(0, 52)
	cb.add_theme_font_size_override("font_size", 14)
	cb.button_pressed = Ajustes.compartir_estadisticas
	cb.toggled.connect(func(on: bool) -> void:
		if not on:
			Ajustes.poner("compartir_estadisticas", false)
			Ajustes.guardar()
			return
		if Ajustes.compartir_estadisticas:
			return
		cb.set_pressed_no_signal(false)  # se enciende solo si el jugador acepta en la tarjeta
		padre.add_child(consentimiento(func() -> void:
			Ajustes.poner("compartir_estadisticas", true)
			Ajustes.guardar()
			cb.set_pressed_no_signal(true)
			avisar.call(Idioma.t("Gracias. Sin un servidor configurado no se envía nada.") if Estadisticas.url_envio() == "" else Idioma.t("Gracias. Se enviarán solo los conteos al terminar cada partida.")))))
	v.add_child(cb)
	var ver := Tema.boton("Ver estadísticas", Tema.PANEL, Tema.TEXTO, 14, 52)
	ver.name = "VerEstadisticas"
	ver.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	ver.pressed.connect(func() -> void: padre.add_child(PanelEstadisticas.crear()))
	v.add_child(ver)
	return v


static func consentimiento(al_aceptar: Callable) -> Control:
	## Tarjeta de consentimiento explícito: dice qué se enviaría y qué no; «Acepto» llama a `al_aceptar`, «No, gracias» solo cierra.
	var capa := Control.new()
	capa.name = "ConsentimientoEstadisticas"
	capa.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	capa.mouse_filter = Control.MOUSE_FILTER_STOP
	capa.set_meta("atras", capa.queue_free)
	var velo := ColorRect.new()
	velo.color = Color(0.02, 0.07, 0.12, 0.9)
	velo.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	capa.add_child(velo)
	var v := FilasUI.col(10)
	v.add_child(Tema.etiqueta("¿Compartir estadísticas anónimas?", 18, Tema.TEXTO, true))
	v.add_child(Tema.etiqueta("Si aceptas, al terminar cada partida el juego enviaría solo estos conteos: partidas empezadas y terminadas, mandatos completos, y cuántas veces viste cada final y cumpliste cada logro, con la versión del juego.", 12, Tema.TEXTO))
	v.add_child(Tema.etiqueta("No se envía tu nombre, tu partido, tus partidas guardadas, la semilla, la fecha ni ningún identificador de tu equipo. Puedes desactivarlo cuando quieras en Ajustes.", 12, Tema.TEXTO))
	if Estadisticas.url_envio() == "":
		v.add_child(Tema.etiqueta("Por ahora esta versión no tiene un servidor configurado: aunque aceptes, no se envía nada.", 11, Tema.CREMA))
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 8)
	var no := Tema.boton("No, gracias", Tema.PANEL, Tema.TEXTO, 14, 52)
	no.name = "Rechazar"
	no.pressed.connect(capa.queue_free)
	var si := Tema.boton("Acepto compartir", Tema.ORO, Tema.TINTA, 14, 52)
	si.name = "Aceptar"
	si.pressed.connect(func() -> void:
		al_aceptar.call()
		capa.queue_free())
	for b in [no, si]:
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.custom_minimum_size.x = 0.0
		h.add_child(b)
	v.add_child(h)
	var t := FilasUI.tarjeta(v)
	t.set_anchors_preset(Control.PRESET_CENTER)
	t.anchor_left = 0.0
	t.anchor_right = 1.0
	t.offset_left = Disposicion.lado(16.0, 560.0)
	t.offset_right = -Disposicion.lado(16.0, 560.0)
	t.grow_vertical = Control.GROW_DIRECTION_BOTH
	capa.add_child(t)
	return capa
