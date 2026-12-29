extends SceneTree
## Capturas de la semana del 29-dic (puntos 45 y 65; tests/test_presupuesto_fechas_epoca.gd): el reparto de la Ley de Presupuestos en
## un gobierno de 1938 (sin citar la ley de 2026) y la página de la Enciclopedia de Valdivia (1541) con sus fechas «hacia».
## Herramienta de revisión visual, no una prueba.
## Uso: XDG_DATA_HOME=$(mktemp -d) xvfb-run -a godot --path . --rendering-method gl_compatibility --resolution 390x844 -s tests/captura_presupuesto_fechas.gd -- /tmp/capturas
## (en horizontal: --resolution 1280x720 y «horizontal» después de la carpeta).

var _dir := "/tmp"
var _sufijo := "390"


func _init() -> void:
	var a := OS.get_cmdline_user_args()
	if a.size() > 0:
		_dir = a[0]
	Disposicion.escritorio = a.size() > 1 and a[1] == "horizontal"
	_sufijo = "1280" if Disposicion.escritorio else "390"
	_correr.call_deferred()


func _guardar(nombre: String) -> void:
	for i in range(6):
		await process_frame
	await create_timer(1.0).timeout
	root.get_texture().get_image().save_png("%s/%s_%s.png" % [_dir, nombre, _sufijo])
	print("captura ", nombre)


func _correr() -> void:
	var main: Node = load("res://game/main.tscn").instantiate()
	root.add_child(main)
	await process_frame
	Idioma.aplicar("es")
	var datos: Dictionary = main.datos
	var respuestas: Array[Dictionary] = []
	for p in datos["ideologia"]["preguntas"]:
		respuestas.append(p["opciones"][1])
	var partido := GeneradorPartido.construir_partido("Partido Prueba", "PRU", "metropolitana", respuestas, datos["ideologia"])
	partido["escenario"] = Epoca.a_escenario(datos, Epoca.epoca_de("gob_aguirre_cerda_1938"), "gob_aguirre_cerda_1938")
	var m := Partida.crear(datos, 13, partido)
	m.elegir_gabinete(m.estado.gabinete.duplicate())
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	var tope := 70
	while tope > 0 and m.estado.etapa == "gobierno" and not bool(m.mod.ley_presupuestos.ventana()["abierta"]):
		tope -= 1
		Bots.jugar_turno(m, "codicioso", rng)
		m.terminar_turno()
	var rep := PantallaReparto.crear(m)
	root.add_child(rep)
	await _guardar("reparto_1938_ingreso")
	(rep.find_child("Ingresar_manual", true, false) as Button).pressed.emit()
	await _guardar("reparto_1938_partidas")
	rep.queue_free()
	await process_frame
	var enc := PantallaEnciclopedia.abrir(root, datos)
	await process_frame
	enc.abrir_pagina(enc.cat.pagina("gobierno:gob_valdivia_1541"))
	await _guardar("enciclopedia_valdivia_1541")
	quit(0)
