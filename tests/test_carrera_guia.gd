extends SceneTree
## La guía de la Carrera (registro de contenido perdido, entrada 29; game/componentes/carrera_guia.gd): un paso a la vez según tu vida, no
## vuelve a pedir lo que ya hiciste, explica lo que vives por primera vez, no tapa lo que hay que decidir, se oculta y «Repetir tutorial»
## la devuelve; no toca la vida ni el guardado; los botones miden 44 px, caben y llevan donde dicen.

var _fallos := 0


func _check(c: bool, msg: String) -> void:
	if not c:
		print("FALLO: ", msg)
		_fallos += 1


func _init() -> void:
	_correr.call_deferred()


func _cuadros(n: int) -> void:
	for _i in range(n):
		await process_frame


func _titulo(p: PantallaCarrera) -> String:
	var t := CarreraGuia.tarjeta(p)
	if t.is_empty():
		return ""
	var res := ""
	for m in CarreraGuia.PASOS.map(func(s: Array) -> String: return String(s[1])) + CarreraGuia.MOMENTOS.values().map(func(x: Array) -> String: return String(x[0])):
		for l in (t[0] as Node).find_children("*", "Label", true, false):
			if (l as Label).text == String(m):
				res = String(m)
	for n in t:
		(n as Node).free()
	return res


func _correr() -> void:
	Movimiento.forzado = 0
	Tutorial.ruta = "user://preferencias_carrera_guia.json"
	Tutorial.reiniciar()
	Tutorial.marcar_visto("tutorial_visto")
	for ancho in [390, 1280]:
		Disposicion.escritorio = ancho == 1280
		root.content_scale_size = Vector2i(ancho, 844 if ancho == 390 else 720)
		var main: Node = load("res://game/main.tscn").instantiate()
		root.add_child(main)
		await _cuadros(2)
		FlujoCarrera.nueva(main)
		await _cuadros(2)
		var p: PantallaCarrera = main._pantalla
		p._nombre.text = "Camila Fuentes"
		p._al_pie()
		await _cuadros(3)
		var v := p.vida
		var P: Array = CarreraGuia.PASOS
		var foto := JSON.stringify(v.st)
		_check(_titulo(p) == String(P[0][1]), "%d: parte por estudiar o trabajar" % ancho)
		_check(JSON.stringify(v.st) == foto, "%d: la guía no toca la vida" % ancho)
		for b in ["GuiaIr", "GuiaOcultar"]:
			var bt := p.find_child(b, true, false) as Button
			_check(bt != null and bt.size.y >= Tema.TACTIL - 0.5 and bt.get_global_rect().end.x <= ancho, "%d: %s mide 44 px y cabe" % [ancho, b])
		(p.find_child("GuiaIr", true, false) as Button).pressed.emit()
		await _cuadros(2)
		_check(p._hoja != null, "%d: el botón abre la hoja de estudios" % ancho)
		p.hacer(func() -> Dictionary: return v.estudiar("derecho", "universidad", "gratuidad"))
		await _cuadros(2)
		_check(_titulo(p) == String(P[1][1]), "%d: sigue con el foco y el semestre" % ancho)
		(p.find_child("GuiaIr", true, false) as Button).pressed.emit()
		await _cuadros(2)
		var foco := p._cuerpo.find_child("Foco_*", true, false) as Control
		_check(foco != null and foco.global_position.y < root.content_scale_size.y - 100, "%d: «Ver los focos» los deja a la vista" % ancho)
		v.st["t"] = 1
		_check(_titulo(p) == String(P[2][1]), "%d: después, el partido" % ancho)
		v.st["pendiente"] = String((v.cat["eventos"] as Array)[0]["id"])
		_check(_titulo(p) == "", "%d: con algo que decidir, la guía espera" % ancho)
		v.st["pendiente"] = ""
		v.st["partido"] = v.partidos[0]
		_check(_titulo(p) == String(P[3][1]), "%d: después, la primera candidatura" % ancho)
		v.st["cargos"] = [{"cargo": "concejal", "t": 1}]
		v.st["cargo"] = "concejal"
		_check(_titulo(p) == String(CarreraGuia.MOMENTOS["cargo"][0]), "%d: explica el primer cargo" % ancho)
		v.st["t"] = 2
		_check(_titulo(p) == "", "%d: hechos los pasos, no estorba" % ancho)
		v.st["cargos"].append({"cargo": "ministro", "t": 2})
		v.st["cargo"] = "ministro"
		_check(_titulo(p) == String(CarreraGuia.MOMENTOS["ministerio"][0]), "%d: explica el primer ministerio" % ancho)
		PrimeraVez.marcar_panel(CarreraGuia.CLAVE)
		_check(_titulo(p) == "", "%d: oculta, no vuelve" % ancho)
		Tutorial.reiniciar()
		Tutorial.marcar_visto("tutorial_visto")
		_check(_titulo(p) != "", "%d: «Repetir tutorial» la devuelve" % ancho)
		main.queue_free()
		await _cuadros(3)
	Disposicion.escritorio = false
	if _fallos == 0:
		print("test_carrera_guia OK")
	quit(1 if _fallos > 0 else 0)
