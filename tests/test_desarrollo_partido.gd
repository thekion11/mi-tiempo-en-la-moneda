extends SceneTree
## §EP (dueño, 8-dic-2026): pantalla de desarrollo del partido ANTES de la pantalla de juego, internos ocultos hasta gobernar y
## tutorial ordenado que nombra todo lo nuevo. Las acciones de la pantalla son las de §EB/§DZ: entran al guardado y el replay es idéntico.

var _fallos := 0


func _check(c: bool, msg: String) -> void:
	if not c:
		_fallos += 1
		print("FALLO DESARROLLO PARTIDO: ", msg)


func _boton(raiz: Node, nombre: String) -> Button:
	return raiz.find_child(nombre, true, false) as Button


func _init() -> void:
	Tutorial.ruta = "user://prefs_test_desarrollo.json"
	Tutorial.marcar_visto()
	var main: Node = load("res://game/main.tscn").instantiate()
	root.add_child(main)
	await process_frame
	var datos: Dictionary = main.datos
	var resp: Array[Dictionary] = []
	for q in datos["ideologia"]["preguntas"]:
		resp.append(q["opciones"][1])
	var partido := GeneradorPartido.construir_partido_afiliado("propio", {}, "Partido de Prueba", "PDP", "maule", resp, datos["ideologia"], datos["leyes"]["afiliacion"])
	# 1) tras fundar se abre la pantalla del partido, no el juego
	main._iniciar_campana(partido)
	await process_frame
	var p: Node = main._pantalla
	_check(p is PantallaDesarrolloPartido, "tras fundar debe abrirse la pantalla de desarrollo del partido")
	if not (p is PantallaDesarrolloPartido):
		_fin(main)
		return
	_check(main.motor.estado.etapa == "previa" and main.motor.estado.turno_actual == 1, "la pantalla va antes de la primera semana")
	for n in ["Identidad", "PanelCargos", "PanelPartido", "PanelInscripcion", "Continuar"]:
		_check(p.find_child(n, true, false) != null, "la pantalla debe mostrar «%s»" % n)
	var txt := " ".join(p.find_children("*", "Label", true, false).map(func(l: Label) -> String: return l.text))
	_check(txt.contains("Partido de Prueba") and txt.contains("PDP"), "la identidad muestra nombre y sigla")
	# 2) asignar puestos: directiva y listas + un cabeza de lista, con las acciones existentes
	_boton(p, "Directiva_territorial").pressed.emit()
	await process_frame
	_check(main.motor.mod.partido.directiva() == "territorial", "elegir la directiva desde la pantalla")
	_boton(p, "InscribirTodas").pressed.emit()
	await process_frame
	_check(not main.motor.mod.previa.lista("maule").is_empty(), "inscribir las listas desde la pantalla")
	var fila: Node = p.find_child("Figura_maule", true, false)
	_check(fila != null, "con listas inscritas aparece el cabeza de lista por región")
	if fila != null:
		var loc: Array = fila.find_children("*", "Button", true, false).filter(func(b: Button) -> bool: return b.text == "Local")
		(loc[0] as Button).pressed.emit()
		await process_frame
	_check(main.motor.mod.partido.figura("maule") == "local", "asignar un cabeza de lista")
	_check(main.motor.estado.exportar_json().contains("partido_org"), "las decisiones quedan como entradas del guardado")
	# 2b) §ER: la pantalla ocurre en la semana del partido y asigna los cargos de la directiva
	_check(main.motor.mod.previa.es_semana_partido(), "la pantalla ocurre en la semana del partido")
	var bp := _boton(p, "Cargo_presidencia_valdes")
	_check(bp != null, "hay un botón para poner una figura en la presidencia")
	if bp != null:
		bp.pressed.emit()
		await process_frame
	_check(main.motor.mod.partido.cargo("presidencia") == ["valdes"], "asignar la presidencia desde la pantalla")
	# 3) continuar lleva al juego
	_boton(p, "Continuar").pressed.emit()
	await process_frame
	_check(main._pantalla is PantallaDia, "continuar lleva a la pantalla de juego")
	# 4) replay idéntico desde el guardado
	var otro := Partida.reproducir(datos, JSON.parse_string(main.motor.estado.exportar_json()))
	_check(otro != null and otro.mod.partido.directiva() == "territorial" and otro.mod.partido.figura("maule") == "local", "el replay reproduce la directiva y el cabeza de lista")
	if otro != null:
		otro.cerrar()
	# 5) internos: ocultos antes de gobernar, visibles gobernando
	var gest := PanelGestion.crear(main.motor, func(_t: String) -> void: pass, func() -> void: pass)
	var tiene := func(g2: Node) -> bool: return g2.find_children("*", "Button", true, false).any(func(b: Button) -> bool: return b.text == "Internos")
	_check(not tiene.call(gest), "Internos no aparece en la etapa previa")
	gest.free()
	main.motor.estado.etapa = "campana"
	gest = PanelGestion.crear(main.motor, func(_t: String) -> void: pass, func() -> void: pass)
	_check(not tiene.call(gest), "Internos no aparece en campaña")
	gest.free()
	main.motor.estado.etapa = "gobierno"
	gest = PanelGestion.crear(main.motor, func(_t: String) -> void: pass, func() -> void: pass)
	_check(tiene.call(gest) or not Desbloqueos.visible(main.motor, "internos"), "Internos aparece al gobernar")
	gest.free()
	# 6) la partida rápida no pasa por la pantalla
	main._iniciar_campana(partido, true)
	await process_frame
	_check(main._pantalla is PantallaDia, "la partida rápida va directo al juego")
	# 7) tutorial de la primera semana (ronda 9): corto, en el orden del juego y diciendo qué tocar
	var titulos := " | ".join(Tutorial.PASOS.map(func(x: Array) -> String: return String(x[0]) + " " + String(x[1])))
	for clave in ["partido", "cargos", "promesa", "Movimientos", "Campaña", "cuenta regresiva", "Terminar semana", "gabinete"]:
		_check(titulos.to_lower().contains(clave.to_lower()), "el tutorial debe explicar «%s»" % clave)
	_check(titulos.find("partido") < titulos.find("promesa") and titulos.find("promesa") < titulos.find("Terminar semana") and titulos.find("Terminar semana") < titulos.find("La meta"), "el tutorial va en el orden del juego")
	for i in range(Tutorial.PASOS.size()):
		_check(String(Tutorial.PASOS[i][0]).begins_with("%d." % (i + 1)), "el paso %d está numerado" % (i + 1))
	var gob := " | ".join(Tutorial.PASOS_GOBIERNO.map(func(x: Array) -> String: return String(x[0]) + " " + String(x[1])))
	for clave in ["promesas", "Delegación", "Internos", "Agenda legislativa", "crisis"]:
		_check(gob.contains(clave), "la ayuda de gobierno debe explicar «%s»" % clave)
	_check(Tutorial._bono_rapidez(datos["leyes"], "aprobacion") > 0.0, "el bono por rapidez sale de leyes.json")
	_fin(main)


func _fin(main: Node) -> void:
	main.queue_free()
	await process_frame
	DirAccess.remove_absolute(ProjectSettings.globalize_path(Tutorial.ruta))
	print("test_desarrollo_partido: ", "OK" if _fallos == 0 else "%d fallos" % _fallos)
	quit(1 if _fallos > 0 else 0)
