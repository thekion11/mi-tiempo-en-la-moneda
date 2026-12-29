extends SceneTree
## Pantalla de la hoja de ruta (§HR) a 390×693 (con letra ×1,5) y 1280×720: la pastilla «Ruta» del día lleva a Gestión › Hoja de ruta;
## las cuatro tarjetas de camino; la ficha de un paso; «Elegir este camino» deja el árbol con los otros cerrados; «Cambiar de camino» pide
## dos toques; todo botón mide al menos 44 px y nada se sale a lo ancho; en inglés no queda español; en una época no hay pestaña.

const MARCAS := ["de", "del", "que", "por", "para", "con", "una", "las", "los", "semana", "semanas", "cuesta", "más", "sin", "desde", "tu", "tus",
	"ganas", "camino", "paso", "elige", "aprobación", "caja", "obras"]

var _fallos := 0


func _check(c: bool, msg: String) -> void:
	if not c:
		print("FALLO: ", msg)
		_fallos += 1


func _init() -> void:
	_correr.call_deferred()


func _gobierno(datos: Dictionary) -> MotorTurno:
	var resp: Array[Dictionary] = []
	for pr in datos["ideologia"]["preguntas"]:
		resp.append(pr["opciones"][1])
	var rng := RandomNumberGenerator.new()
	for sd in range(8200, 8220):
		rng.seed = sd
		var m := Partida.crear(datos, sd, GeneradorPartido.construir_partido("Ruta", "RUT", "metropolitana", resp, datos["ideologia"]))
		Bots.jugar_previa(m)
		for _s in range(int(datos["leyes"]["hemiciclo"]["semanas_campana"])):
			Bots.jugar_turno(m, "codicioso", rng)
			m.terminar_turno()
		if Bots.elegir(m, datos, "codicioso", rng) and m.estado.etapa == "gobierno":
			while m.estado.etapa == "gobierno" and not m.mod.ruta.abierta():
				Bots.jugar_turno(m, "codicioso", rng)
				m.terminar_turno()
			return m
	return null


func _auditar(raiz: Node, donde: String, ancho: float) -> void:
	for n in raiz.find_children("*", "BaseButton", true, false):
		var b := n as BaseButton
		if not b.is_visible_in_tree():
			continue
		var r := b.get_global_rect()
		_check(r.size.x >= Tema.TACTIL - 0.5 and r.size.y >= Tema.TACTIL - 0.5, "%s: «%s» mide %s" % [donde, String(b.name), r.size])
		_check(r.position.x >= -0.5 and r.end.x <= ancho + 0.5, "%s: «%s» se sale a lo ancho (%s)" % [donde, String(b.name), r])
	for n in raiz.find_children("*", "Label", true, false):
		var l := n as Label
		if l.is_visible_in_tree() and l.text != "":
			_check(l.get_global_rect().end.x <= ancho + 0.5, "%s: el texto «%s» se sale a lo ancho" % [donde, l.text.left(30)])


func _textos(raiz: Node) -> Array[String]:
	var res: Array[String] = []
	for n in raiz.find_children("*", "Label", true, false) + raiz.find_children("*", "Button", true, false):
		if (n as CanvasItem).is_visible_in_tree():
			var t := String(n.text)
			if t != "":
				res.append(String(TranslationServer.translate(t)) if (n as Node).can_auto_translate() else t)
	return res


func _espanol(textos: Array[String]) -> Array[String]:
	var malos: Array[String] = []
	for t in textos:
		for w in t.to_lower().replace("«", " ").replace("»", " ").replace(".", " ").replace(",", " ").replace(":", " ").split(" ", false):
			if MARCAS.has(w):
				malos.append(t.left(60))
				break
	return malos


func _esperar(n: int = 3) -> void:
	for _i in range(n):
		await process_frame


func _probar(horizontal: bool, datos: Dictionary) -> void:
	var donde := "1280×720" if horizontal else "390×693"
	Disposicion.escritorio = horizontal
	root.size = Vector2i(1280, 720) if horizontal else Vector2i(390, 693)
	root.content_scale_aspect = Window.CONTENT_SCALE_ASPECT_EXPAND
	root.content_scale_size = Vector2i(1280, 720) if horizontal else Vector2i(390, 693)
	Ajustes.escala_prueba = 1.0 if horizontal else 1.5
	var ancho := root.get_visible_rect().size.x
	var main: Node = load("res://game/main.tscn").instantiate()
	root.add_child(main)
	await process_frame
	Idioma.aplicar("es")
	var m := _gobierno(main.datos)
	_check(m != null, "%s: se llegó al gobierno" % donde)
	if m == null:
		main.queue_free()
		return
	main.motor = m
	main.mostrar_dia()
	await _esperar()
	var dia: PantallaDia = main._pantalla
	var pas := dia.find_child("AccesoRuta", true, false) as Button
	_check(pas != null and pas.is_visible_in_tree(), "%s: la pastilla Ruta está en el día" % donde)
	if pas == null:
		main.queue_free()
		return
	_check(pas.get_global_rect().size.y >= Tema.TACTIL and pas.get_global_rect().end.x <= ancho + 0.5, "%s: la pastilla mide 44 px y cabe" % donde)
	pas.pressed.emit()
	await _esperar()
	var sec := dia.find_child("SeccionRuta", true, false) as Control
	_check(sec != null, "%s: la pastilla abre Gestión › Hoja de ruta" % donde)
	if sec == null:
		main.queue_free()
		return
	for c in ["estado", "emprende", "regiones", "acuerdo"]:
		_check(sec.find_child("Tarjeta_" + c, true, false) != null, "%s: tarjeta del camino %s" % [donde, c])
	_check(sec.find_child("Rama_vida", true, false) != null, "%s: las ramas abiertas" % donde)
	_auditar(sec, donde + " tarjetas", ancho)
	(sec.find_child("Camino_estado", true, false) as Button).pressed.emit()
	await _esperar()
	var det := dia.find_child("DetalleRuta", true, false) as Control
	_check(det != null, "%s: la ficha del paso se abre" % donde)
	if det != null:
		_auditar(det, donde + " ficha", ancho)
		var acc := det.find_child("Accion", true, false) as Button
		_check(acc != null and acc.text == "Elegir este camino", "%s: el primer paso dice «Elegir este camino»" % donde)
		_check(det.find_child("Aviso", true, false) != null, "%s: la ficha avisa que se cierran los otros" % donde)
		acc.pressed.emit()
		await _esperar()
	_check(m.mod.ruta.camino() == "estado" and m.mod.ruta.activo() == "est_1", "%s: el toque elige el camino y empieza el paso" % donde)
	sec = dia.find_child("SeccionRuta", true, false) as Control
	_check(sec != null and sec.find_child("CaminoElegido", true, false) != null and sec.find_child("Cerrados", true, false) != null, "%s: el árbol del camino con los otros cerrados" % donde)
	_check(sec != null and sec.find_child("Arbol_estado", true, false) != null and sec.find_child("Paso_est_3a", true, false) != null and sec.find_child("Paso_est_3b", true, false) != null, "%s: el nivel 3 con sus dos pasos" % donde)
	if sec != null:
		_auditar(sec, donde + " árbol", ancho)
	dia.accion_hecha.emit()
	var lbl := ""
	for l in pas.find_children("*", "Label", true, false):
		if (l as Label).name != "Pendientes" and lbl == "":
			lbl = (l as Label).text
	var hr := m.mod.ruta
	_check(lbl == ("%d sem" if BotonPastilla.compacta else "Ruta · %d sem") % hr.semanas_restantes(hr.activo()), "%s: la pastilla muestra las semanas del paso («%s»)" % [donde, lbl])
	_check(pas.accessibility_name.begins_with("Hoja de ruta: "), "%s: y su descripción dice de qué son (%s)" % [donde, pas.accessibility_name])
	var cam := sec.find_child("CambiarCamino", true, false) as Button if sec != null else null
	_check(cam != null, "%s: botón Cambiar de camino" % donde)
	if cam != null:
		cam.pressed.emit()
		await _esperar()
		var cr := dia.find_child("CambioRuta", true, false) as Control
		_check(cr != null, "%s: se abre el cambio de camino" % donde)
		if cr != null:
			_auditar(cr, donde + " cambio", ancho)
			var b := cr.find_child("A_acuerdo", true, false) as Button
			b.pressed.emit()
			_check(m.mod.ruta.camino() == "estado", "%s: el primer toque solo pide confirmar" % donde)
			b.pressed.emit()
			await _esperar()
			_check(m.mod.ruta.camino() == "acuerdo", "%s: el segundo toque cambia de camino" % donde)
	# Inglés: sin español a la vista.
	Idioma.aplicar("en")
	PanelGestion.pestana = "ruta"
	dia._abrir_panel("mapa")
	await _esperar()
	dia._abrir_panel("gabinete")
	await _esperar()
	sec = dia.find_child("SeccionRuta", true, false) as Control
	_check(sec != null, "%s: en inglés también abre" % donde)
	if sec != null:
		var malos := _espanol(_textos(sec))
		_check(malos.is_empty(), "%s: textos en español en inglés: %s" % [donde, str(malos.slice(0, 6))])
		(sec.find_child("Paso_acu_1", true, false) as Button).pressed.emit()
		await _esperar()
		var d2 := dia.find_child("DetalleRuta", true, false) as Control
		if d2 != null:
			var malos2 := _espanol(_textos(d2))
			_check(malos2.is_empty(), "%s: ficha en inglés con español: %s" % [donde, str(malos2.slice(0, 6))])
			d2.queue_free()
	Idioma.aplicar("es")
	main.queue_free()
	await _esperar()


func _correr() -> void:
	Tutorial.ruta = "user://preferencias_test_ruta.json"
	Tutorial.marcar_visto()
	Movimiento.forzado = 0
	var datos := Datos.cargar_todo()
	await _probar(false, datos)
	await _probar(true, datos)
	# Época histórica: sin pestaña.
	var m := AyudaV2.gobierno(datos, 5)
	m.estado.partido["escenario"] = {"id": Epoca.PREFIJO + "prueba", "titulo": "x"}
	PanelGestion.pestana = "ruta"
	var g := PanelGestion.crear(m, func(_t: String) -> void: pass, func() -> void: pass)
	var hay := false
	for b in g.find_children("*", "Button", true, false):
		hay = hay or (b as Button).text == "Hoja de ruta"
	_check(not hay and PanelGestion.pestana != "ruta", "en una época histórica no hay pestaña Hoja de ruta")
	g.free()
	Ajustes.escala_prueba = 0.0
	print("test_hoja_de_ruta_ui: ", "OK" if _fallos == 0 else "FALLO")
	quit(1 if _fallos > 0 else 0)
