class_name RecorridoUI
extends RefCounted
## Recorrido de pantallas y paneles para auditorías de interfaz (zonas táctiles, tamaños de letra).
## Llama a `visitar(main, nombre_del_paso)` en cada estado, ya con el diseño asentado. Sin animaciones.
## `alto` emula otros tamaños de pantalla (ALTURAS); al terminar se libera la partida para poder repetir el recorrido.


const ALTURAS := [844, 693, 866, 812, 910]  # alto lógico con ancho 390 (keep_width): 390×844, 360×640, 412×915, 480×1000 y plegable cerrado 280×653 (tablet y plegable abierto: 390×844 con bandas, Main.aspecto_para)


static func real() -> bool:
	return DisplayServer.get_name() != "headless"


static func alturas(lista: Array = ALTURAS) -> Array:
	## Con ventana real (xvfb o un teléfono) no se simula el alto: el único es el de la ventana (Main.base_para).
	if not real():
		return lista
	return [load("res://game/main.gd").base_para(DisplayServer.window_get_size()).y]


static func recorrer(arbol: SceneTree, visitar: Callable, alto: int = 844) -> void:
	arbol.root.content_scale_size = Vector2i(390, alto)  # otros teléfonos: mismo ancho lógico, otro alto
	Movimiento.forzado = 0
	Tutorial.ruta = "user://preferencias_recorrido.json"
	Tutorial.marcar_visto()
	var main: Node = load("res://game/main.tscn").instantiate()
	arbol.root.add_child(main)
	await arbol.process_frame
	var d: Dictionary = main.datos
	var paso := func(nombre: String) -> void:
		for i in range(3):
			await arbol.process_frame
		await visitar.call(main, nombre)  # el visitante puede esperar cuadros (golden_capturar)
	await paso.call("menú")
	main._pantalla._mostrar_creditos()
	await paso.call("créditos")
	main._pantalla.add_child(PantallaAjustes.new())
	await paso.call("ajustes")
	main.mostrar_afiliacion()
	await paso.call("afiliación")
	main._pantalla._elegir("propio")
	await paso.call("afiliación › tu personaje")
	TestIdeologico.semilla_fija = 1  # §R13: el test sortea sus preguntas; para las capturas, siempre el mismo sorteo
	main.mostrar_partido("propio")
	await paso.call("test ideológico")
	main._pantalla._responder(d["ideologia"]["preguntas"][0]["opciones"][0])
	await paso.call("test con brújula")
	var resp: Array[Dictionary] = []
	for p in d["ideologia"]["preguntas"]:
		resp.append(p["opciones"][1])
	var partido := GeneradorPartido.construir_partido("Movimiento Cívico Austral", "MCA", "metropolitana", resp, d["ideologia"])
	main.motor = Partida.crear(d, 20260415, partido)
	main.motor.estado.etapa = "gobierno"  # transición presidencial: el gabinete se elige recién ganada la elección
	main.motor.estado.turno_actual = 1
	main.mostrar_gabinete()
	await paso.call("gabinete (configuración)")
	var puesto: Array = main._pantalla.find_children("*", "Button", true, false).filter(func(b: Button) -> bool: return b is TableroGabinete.Puesto)
	if not puesto.is_empty():  # la ficha de contratación del puesto, abierta encima del tablero
		(puesto[0] as Button).pressed.emit()
		await paso.call("gabinete › ficha del puesto")
	main.motor.estado.etapa = "campana"
	main.motor.estado.turno_actual = 1
	main.mostrar_dia()
	await paso.call("día")
	var ficha := FichaPersonaje.crear(main.motor, func(_t: String) -> void: pass, func() -> void: pass)
	main._pantalla._capa.add_child(ficha)
	await paso.call("ficha del personaje")
	ficha.free()
	var dia: Node = main._pantalla
	for panel in ["comite", "congreso", "gabinete", "nacion"]:
		dia._abrir_panel(panel)
		await paso.call("panel " + panel)
	var cont: Array = dia._zona_panel.find_children("*", "Button", true, false).filter(func(b: Button) -> bool: return b.text == "Continente")
	if not cont.is_empty():  # Nación › Continente: mapa de Sudamérica con las relaciones (PR-06c)
		(cont[0] as Button).pressed.emit()
		await paso.call("panel nación › continente")
	main.motor.estado.etapa = "gobierno"  # lo que solo existe gobernando: agenda legislativa y ayuda del primer día
	dia._abrir_panel("congreso")
	await paso.call("congreso en gobierno (agenda)")
	var cat: Array = main.motor.agenda.agenda_catalogo()
	if not cat.is_empty():
		var tit: Array = dia._zona_panel.find_children("*", "Label", true, false).filter(func(l: Label) -> bool: return l.text == String(cat[0]["titulo"]))
		if not tit.is_empty():
			var cab: Node = tit[0]
			while cab != null and not (cab is Button):
				cab = cab.get_parent()
			if cab != null:
				(cab as Button).pressed.emit()
				await paso.call("agenda › urgencias y Corrector")
	for h in dia._capa.get_children():
		if h is Control and h != dia._toast:
			h.queue_free()
	dia._abrir_panel("mapa")
	dia._refrescar()  # cabecera de gobierno: píldora de la luna de miel, baúl y marca del piso en la barra de aprobación
	await paso.call("día de gobierno (luna de miel y piso)")
	dia._abrir_baul()  # baúl de balas de plata (solo en gobierno)
	await paso.call("baúl de balas de plata")
	for h in dia._capa.get_children():
		if h is Control and h != dia._toast:
			h.queue_free()
	main.motor.mod.prensa.amanecer()  # prensa y encuestas (14-dic-2026): una edición y encuestas para recorrer sus pestañas
	Despacho.ir_nacion(dia, 2)
	for tab in ["PestanaPrensa", "PestanaEncuestas"]:
		var bt: Node = dia._zona_panel.find_child(tab, true, false)
		if bt != null:
			(bt as Button).pressed.emit()
			await paso.call("nación › " + String(tab).trim_prefix("Pestana").to_lower())
	dia._abrir_panel("gabinete")  # menús propios de Gestión: Hacienda (presupuesto, impuestos, empresas), Mundo y Partido
	for h in HojasGestion.disponibles(dia.motor):
		HojasGestion.abrir(dia._zona_panel, String(h[0]), dia.motor, func(_t: String) -> void: pass, func() -> void: pass)
		await paso.call("gestión › " + String(h[0]))
		for c in dia._capa.get_children():
			if c is Control and c != dia._toast:
				c.queue_free()
	var ayuda := Tutorial.new()
	ayuda.pasos = Tutorial.PASOS_GOBIERNO
	ayuda.clave = "ayuda_gobierno"
	ayuda.leyes = main.motor.catalogo_leyes
	dia._capa.add_child(ayuda)
	await paso.call("ayuda del primer día de gobierno")
	ayuda.queue_free()
	main.motor.estado.etapa = "campana"
	dia._abrir_panel("mapa")
	dia._abrir_urbano()  # mapa urbano de Gran Santiago (vista a pantalla completa)
	await paso.call("mapa urbano")
	if dia.motor.mod.lineas.activo():
		PantallaLinea.abrir(dia)  # construcción libre de líneas: el mapa y su análisis
		await paso.call("trazar línea")
		var pl: PantallaLinea = dia._capa.find_children("*", "PantallaLinea", true, false)[-1]
		for q in [Vector2(0.36, 0.12), Vector2(0.38, 0.17), Vector2(0.40, 0.22)]:
			pl.mapa.poner(q)
		await paso.call("línea trazada")
		pl._presentar()
		await paso.call("decisiones de la línea")
	for h in dia._capa.get_children():
		if h is ColorRect:
			h.queue_free()
	var nombres: Dictionary = main.motor.catalogo_leyes["congreso"]["nombres"]
	dia._capa.add_child(OverlaysDia.evento({"titulo": "Debate", "hora": "22:00", "descripcion": "x", "escena": {"nombre": "Debate presidencial final", "ronda": 1, "rondas": 3},
		"opciones": [{"texto": "Una"}, {"texto": "Otra"}]}, func() -> void: pass, nombres, 1, func(_i: int) -> void: pass))
	await paso.call("evento con decisión")
	for h in dia._capa.get_children():
		if h is Control and h != dia._toast:
			h.queue_free()
	var votos := {"aprobada": true, "senado": 27, "camara": 96, "min_senado": 26, "min_camara": 78, "total_senado": 50, "total_camara": 155, "abst_senado": 5, "abst_camara": 21, "contra_senado": 18, "contra_camara": 38}
	dia._capa.add_child(OverlaysDia.evento({"titulo": "Ley", "hora": "16:00", "descripcion": "x", "efectos": [{"ind": "capital", "delta": 4}],
		"votacion": {"origen": "senado", "voto": votos, "tc": {"recurso": false, "cae": false}, "aprobada": true}}, func() -> void: pass, nombres, 36))
	await paso.call("votación")
	for h in dia._capa.get_children():
		if h is Control and h != dia._toast:
			h.queue_free()
	var el: Control = PantallaEleccion.crear(main.motor, d["regiones"], main.motor.estado.aprobacion_regional.duplicate(), PantallaEleccion.con_poblacion(main.motor, {"electo": true, "balotaje": false, "ronda": 1, "voto_final": 57.4, "umbral": 51.0}), func() -> void: pass, dia.geo)
	dia._capa.add_child(el)
	await paso.call("elección")
	el.queue_free()
	var habia_congreso: bool = main.motor.estado.extra.has("congreso")  # §DR: pantalla de la elección parlamentaria
	if not habia_congreso:
		main.motor.estado.extra["congreso"] = PruebaCongreso.simulado(main.motor)
	var ce: Control = PantallaCongresoElecto.crear(main.motor, func() -> void: pass)
	dia._capa.add_child(ce)
	await paso.call("elección parlamentaria")
	ce.queue_free()
	if not habia_congreso:
		main.motor.estado.extra.erase("congreso")
	var ni: Control = PantallaIntermedias.crear(main.motor, d["regiones"], IntermediasUI.simular(main.motor, 1), func() -> void: pass, dia.geo)
	dia._capa.add_child(ni)
	await paso.call("elecciones de mitad de mandato")
	ni.queue_free()
	main.motor.mandato.finalizar("fin_mandato")
	main.mostrar_fin()
	await paso.call("fin de partida")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(Tutorial.ruta))
	DirAccess.remove_absolute(ProjectSettings.globalize_path(main.RUTA_GUARDADO))
	main.queue_free()
	await arbol.process_frame
	arbol.root.content_scale_size = Vector2i(390, 844)
