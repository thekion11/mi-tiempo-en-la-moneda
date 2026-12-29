extends SceneTree
## §R11: accesibilidad. Nombres para el lector de pantalla en lo que se dibuja (chips de la cabecera, hemiciclo, mapa, botones de ícono),
## motivo de los botones deshabilitados de la oposición, y foco con teclado (Tab sin nada enfocado enfoca el primer control usable).

var _fallos := 0


func _check(c: bool, msg: String) -> void:
	if not c:
		_fallos += 1
		print("FALLO ACCESIBILIDAD R11: ", msg)


func _init() -> void:
	_correr.call_deferred()


func _correr() -> void:
	var datos := Datos.cargar_todo()
	# 1) Indicadores con nombre completo y cambio.
	var a := Accesible.indicador("capital", 41.0, 38.0)
	_check(String(a["nombre"]).contains("Capital político") and String(a["nombre"]).contains("41") and String(a["descripcion"]).contains("3"), "chip: nombre, valor y cambio (%s)" % str(a))
	_check(String(Accesible.indicador("aprobacion", 50.0, 50.0)["descripcion"]).contains("Sin cambio"), "chip sin cambio")
	# 2) Resumen del mapa de norte a sur.
	var aprob := {}
	for r in datos["regiones"]:
		aprob[String(r["id"])] = 40.0
	var res := Accesible.region_resumen(aprob, datos["regiones"])
	_check(res.contains(String(datos["regiones"][0]["nombre"])) and res.find(String(datos["regiones"][0]["nombre"])) < res.find(String(datos["regiones"][-1]["nombre"])), "el mapa se resume de norte a sur")
	# 3) Hemiciclo con escaños por bloque.
	var h := Hemiciclo.new()
	root.add_child(h)
	h.configurar_bloques(155, [[60, Tema.ORO], [40, Tema.TEXTO], [55, Tema.mal()]], -1, "Cámara")
	_check(h.accessibility_name.contains("155") and h.accessibility_description.contains("60 · 40 · 55"), "hemiciclo: total y bloques (%s / %s)" % [h.accessibility_name, h.accessibility_description])
	h.configurar_votos(50, 30, 2, 18)
	_check(h.accessibility_name.contains("30") and h.accessibility_name.contains("18"), "votación: a favor y en contra")
	h.queue_free()
	# 3b) Mapas: el que se toca lo dice; el que solo se mira conserva el nombre que le puso quien lo creó, también al volver a pintarse.
	var geo: Dictionary = Datos.leer_json("res://data/geo/regiones_mapa.json")
	var tocable := MapaChile.new()
	tocable.cargar_geo(geo)
	tocable.actualizar(aprob)
	_check(tocable.accessibility_name.contains("toca una región"), "el mapa del día dice que se toca")
	var mirado := PantallaEleccion._mapa_ganador(geo, datos["regiones"], [])
	mirado.actualizar(aprob)
	_check(mirado.accessibility_name.contains("quién gana") and not mirado.accessibility_name.contains("toca"), "el mapa de la elección y de las intermedias dice qué muestra, también tras el recuento (%s)" % mirado.accessibility_name)
	tocable.free()
	mirado.free()
	# 4) Botón de ícono: el nombre sale de su pista.
	var b := Button.new()
	b.tooltip_text = "Buscar cartas"
	Accesible.etiquetar_boton(b)
	_check(b.accessibility_name == "Buscar cartas", "botón de ícono con nombre accesible")
	var b2 := Button.new()
	b2.text = "Jugar"
	b2.tooltip_text = "Juega la carta elegida"
	Accesible.etiquetar_boton(b2)
	_check(b2.accessibility_name == "" and b2.accessibility_description == "Juega la carta elegida", "botón con texto: la pista va a la descripción")
	b.free()
	b2.free()
	# 5) Foco con teclado: Tab sin foco enfoca el primer control usable (salta el deshabilitado y el oculto).
	var caja := VBoxContainer.new()
	root.add_child(caja)
	var oculto := Button.new()
	oculto.visible = false
	var apagado := Button.new()
	apagado.disabled = true
	var bueno := Button.new()
	bueno.text = "Seguir"
	for x in [oculto, apagado, bueno]:
		caja.add_child(x)
	await process_frame
	_check(Accesible.primero(caja) == bueno, "el primero usable salta ocultos y deshabilitados")
	var tab := InputEventKey.new()
	tab.keycode = KEY_TAB
	tab.pressed = true
	_check(Accesible.foco_con_teclado(tab, caja) and bueno.has_focus(), "Tab sin foco enfoca el primer control")
	_check(not Accesible.foco_con_teclado(tab, caja), "con algo enfocado, Tab sigue su curso normal")
	var letra := InputEventKey.new()
	letra.keycode = KEY_A
	letra.pressed = true
	bueno.release_focus()
	_check(not Accesible.foco_con_teclado(letra, caja), "otras teclas no mueven el foco")
	caja.queue_free()
	# 6) Oposición: los botones deshabilitados dicen por qué (descripción y pista).
	var resp: Array[Dictionary] = []
	for pr in datos["ideologia"]["preguntas"]:
		resp.append(pr["opciones"][1])
	var m := Partida.crear(datos, 501, GeneradorPartido.construir_partido("Acc", "ACC", "metropolitana", resp, datos["ideologia"]))
	for _i in range(int(datos["leyes"]["hemiciclo"]["semanas_campana"])):
		m.terminar_turno()
	m.resolver_eleccion_presidencial()
	m.continuar_carrera()
	m.iniciar_turno()
	if m.estado.etapa == "oposicion":
		var panel := PanelOposicion.crear(m, func(_t: String) -> void: pass)
		root.add_child(panel)
		var apagados := panel.find_children("", "Button", true, false).filter(func(x: Node) -> bool: return (x as Button).disabled)
		_check(not apagados.is_empty(), "hay acciones no disponibles al empezar (la alianza, por ejemplo)")
		for x in apagados:
			_check((x as Button).tooltip_text != "" and (x as Button).accessibility_description.contains((x as Button).tooltip_text), "botón deshabilitado con su motivo: %s" % (x as Button).accessibility_name)
		panel.queue_free()
	m.cerrar()
	print("ACCESIBILIDAD R11: %s" % ("OK" if _fallos == 0 else "%d fallos" % _fallos))
	quit(1 if _fallos > 0 else 0)
