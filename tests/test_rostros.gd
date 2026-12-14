extends SceneTree
## Caras de los personajes (RostroRasgos, RostroPixel, PersonajePixel, Animo): cada ministro, asesor y personaje del Elenco tiene
## una cara propia (ninguna se repite y dos caras difieren en al menos RostroRasgos.DISTANCIA_MIN rasgos mayores); la misma clave
## da siempre la misma cara y el alias la encuentra sin id; las 4 expresiones se distinguen; la expresión sale de la línea o del
## ánimo de la partida (estado.extra["personajes"][id]["animo"]); las pistas `retrato` de los datos mandan; la boca se mueve al
## hablar salvo con «Reducir movimiento»; los retratos de las listas caben en su marco y las caras de botones y cartas respetan
## el tamaño táctil y la letra mínima.

var _fallos := 0


func _check(c: bool, msg: String) -> void:
	if not c:
		print("FALLO: ", msg)
		_fallos += 1


func _init() -> void:
	_correr.call_deferred()


func _firma(p: PersonajePixel) -> String:
	return str(p.cuadricula()) + str(p.colores())


func _cara(id: String, nombre: String = "", rol: String = "") -> PersonajePixel:
	var p := PersonajePixel.new()
	p.id = id
	p.nombre = nombre
	p.rol = rol
	return p


func _probar_catalogo(datos: Dictionary) -> void:
	var cat := RostroRasgos.catalogo()
	var ids: Array = []
	for m in datos["ministros"]:
		ids.append(String(m["id"]))
	for a in datos["asesores"]:
		ids.append(String(a["id"]))
	for rol in Elenco.FICHAS:
		ids.append("elenco:" + String(rol))
	for k in ids:
		_check(cat.has(k), "el catálogo de caras tiene a %s" % k)
	var claves: Array = cat.keys()
	var cerca := 0
	for i in range(claves.size()):
		for j in range(i + 1, claves.size()):
			if RostroRasgos.distancia(cat[claves[i]], cat[claves[j]]) < RostroRasgos.DISTANCIA_MIN:
				cerca += 1
				if cerca <= 5:
					print("  parecidas: %s y %s" % [claves[i], claves[j]])
	_check(cerca == 0, "dos caras del catálogo difieren en al menos %d rasgos mayores (%d pares muy parecidos)" % [RostroRasgos.DISTANCIA_MIN, cerca])
	var vistas := {}
	for k in claves:
		var clave := String(k)
		var p := _cara("" if clave.begins_with("elenco:") else clave, String(Elenco.FICHAS[clave.substr(7)]["nombre"]) if clave.begins_with("elenco:") else "", clave.substr(7) if clave.begins_with("elenco:") else "")
		_check(p.clave() == clave, "la cara de %s sale del catálogo (clave %s)" % [clave, p.clave()])
		vistas[_firma(p)] = clave
		p.free()
	_check(vistas.size() == claves.size(), "ninguna cara se repite: %d distintas de %d personajes" % [vistas.size(), claves.size()])
	var formas := {}
	var pelos := {}
	for k in claves:
		formas[cat[k]["forma"]] = true
		pelos[cat[k]["pelo"]] = true
	_check(formas.size() >= 5 and pelos.size() >= 12, "hay variedad de cabezas (%d) y peinados (%d)" % [formas.size(), pelos.size()])
	var m0: Dictionary = datos["ministros"][0]
	var a := _cara(String(m0["id"]))
	var b := _cara("", String(m0["alias"]), "hacienda")
	_check(_firma(a) == _firma(b), "el alias encuentra la misma cara que el id (diálogos que solo traen el nombre)")
	var c := _cara(String(m0["id"]))
	_check(_firma(a) == _firma(c), "la misma clave da siempre la misma cara")
	for p in [a, b, c]:
		p.free()
	for m in datos["ministros"]:
		var r: Dictionary = cat[String(m["id"])]
		if String(m["alias"]).begins_with("La "):
			_check(String(r["barba"]) == "" and RostroRasgos.PELOS_FEM.has(String(r["pelo"])), "%s («La …») sin barba y con peinado de su lista" % m["id"])
		if bool(m.get("retrato", {}).get("canas", false)):
			_check(int(r["color_pelo"]) >= 6, "%s tiene canas como dicen los datos" % m["id"])


func _probar_expresiones(datos: Dictionary) -> void:
	for m in (datos["ministros"] as Array).slice(0, 12):
		var p := _cara(String(m["id"]))
		var vistas := {}
		for e in RostroPixel.EXPRESIONES:
			p.emocion(e)
			_check(p.emocion_actual() == e, "la expresión %s queda puesta" % e)
			vistas[str(p.cuadricula())] = e
		_check(vistas.size() == 4, "%s: las 4 expresiones se ven distintas (%d)" % [m["id"], vistas.size()])
		p.free()
	_check(RostroPixel.expresion("feliz") == "contento" and RostroPixel.expresion("enojado") == "molesto" and RostroPixel.expresion("triste") == "preocupado",
		"los sinónimos de ánimo llegan a su expresión")
	_check(RostroPixel.expresion("eufórico") == "neutral", "un ánimo desconocido es neutral")
	var h := _cara("", "Ana Rojas")
	root.add_child(h)
	h.emocion("neutral")
	var cerrada := h.cuadricula()
	Movimiento.forzado = 1
	h.hablando = true
	h._process(PersonajePixel.BOCA_CADA + 0.01)
	_check(h.cuadricula() != cerrada, "al hablar la boca se abre")
	h.hablando = false
	_check(h.cuadricula() == cerrada, "al callar la boca se cierra")
	Ajustes.reducir = true
	h.hablando = true
	h._process(PersonajePixel.BOCA_CADA + 0.01)
	_check(h.cuadricula() == cerrada, "con «Reducir movimiento» la boca no se mueve")
	Ajustes.reducir = false
	h.hablando = false
	Movimiento.forzado = -1
	h.free()


func _probar_pistas() -> void:
	var r := RostroRasgos.calcular("prueba_per3", {"alias": "El Alcalde de Prueba", "retrato": {"pelo": "calvo", "lentes": true, "barba": true, "edad": 70, "piel": "morena"}}, 0)
	_check(r["pelo"] == "calvo" and r["lentes"] != "" and r["barba"] != "" and int(r["edad"]) == 2 and int(r["piel"]) == 3, "las pistas de retrato mandan (%s)" % r)
	var r2 := RostroRasgos.calcular("prueba_per3b", {"alias": "La Concejala de Prueba", "retrato": {"pelo": "largo canoso", "barba": true}}, 0)
	_check(r2["pelo"] == "largo" and int(r2["color_pelo"]) >= 6 and r2["barba"] == "", "pelo y color en una pista; con «La» no hay barba")
	var r3 := RostroRasgos.calcular("prueba_per3c", {"alias": "El Médico de Prueba"}, 0)
	_check(r3["ropa"] == "bata" and r3["accesorio"] == "estetoscopio", "el guiño del alias viste al médico")
	var ruta := "res://data/elenco_ampliado.json"
	if FileAccess.file_exists(ruta):
		var cat := RostroRasgos.catalogo()
		for e in RostroRasgos._leer(ruta):
			_check(cat.has(String(e["id"])), "el elenco ampliado tiene cara: %s" % e["id"])


func _probar_animo(datos: Dictionary) -> void:
	var motor := AyudaV2.gobierno(datos, 77)
	Animo.usar(motor)
	var id := String(motor.estado.gabinete[0])
	var p := _cara(id)
	_check(p.emocion_de_estado() == "neutral", "sin la clave «personajes» la cara es neutral")
	motor.estado.extra["personajes"] = {id: {"animo": "molesto"}, "elenco:hacienda": {"animo": "contento"}, "as_jurista": "preocupado"}
	_check(p.emocion_de_estado() == "molesto", "la cara lee el ánimo de la partida (molesto)")
	var alias := _cara("", String(motor.catalogo_ministros[id]["alias"]), "ministro")
	_check(alias.emocion_de_estado() == "molesto", "por el alias también llega al ánimo del ministro")
	var hac := _cara("", String(Elenco.de("hacienda")["nombre"]), "hacienda")
	_check(hac.emocion_de_estado() == "contento", "el Elenco lee su ánimo por su clave")
	var jur := _cara("as_jurista")
	_check(jur.emocion_de_estado() == "preocupado", "el ánimo también puede venir como texto")
	motor.estado.extra["personajes"][id] = {"animo": "rarísimo"}
	_check(p.emocion_de_estado() == "neutral", "un ánimo desconocido se ve neutral")
	motor.estado.extra["personajes"][id] = {"animo": "preocupado"}
	var capa := Control.new()
	capa.size = Vector2(390, 844)
	root.add_child(capa)
	var l := Elenco.linea("ministro", "Hay que hablar.", String(motor.catalogo_ministros[id]["alias"]))
	l["id"] = id
	var d := DialogoPersonaje.abrir(capa, [l, Elenco.linea("hacienda", "Y yo contenta."), {"quien": "X", "rol": "", "texto": "Sí.", "emocion": "molesto"}])
	_check(d.personaje().emocion_actual() == "preocupado", "el diálogo muestra el ánimo de la partida si la línea no dice nada")
	d.tocar()
	_check(d.personaje().emocion_actual() == "contento", "la segunda voz muestra su propio ánimo")
	d.tocar()
	_check(d.personaje().emocion_actual() == "molesto", "la emoción de la línea manda sobre el ánimo")
	d.cerrar()
	AvisoPersonaje.en_pruebas = true
	var av := AvisoPersonaje.mostrar(capa, l)
	await process_frame
	_check(av != null and av.busto().emocion_actual() == "preocupado", "el aviso del personaje también lee su ánimo")
	var del := AvisoPersonaje.linea_delegacion({"ok": true, "ministro_id": id, "ministro_alias": "X"})
	_check(String(del["id"]) == id and String(del["emocion"]) == "contento", "la delegación lleva el id del ministro y una cara contenta")
	AvisoPersonaje.en_pruebas = false
	var ret := TableroGabinete.Retrato.new(id, "tecnico", String(motor.catalogo_ministros[id]["alias"]))
	ret.size = Vector2(56, 60)
	capa.add_child(ret)
	await process_frame
	_check(ret.cara != null and ret.cara.id == id and ret.cara.emocion_actual() == "preocupado", "el retrato de la lista es la cara del ministro con su ánimo")
	_check(Rect2(Vector2.ZERO, ret.size).encloses(Rect2(ret.cara.position, ret.cara.size)) and ret.cara.escala >= 2, "la cara cabe en el retrato de 56 × 60 a 2 px por pixel")
	var pu := TableroGabinete.Puesto.new("min_hacienda", "Hacienda")
	capa.add_child(pu)
	pu.pintar("elegido", false, id)
	await process_frame
	_check(pu.size.y >= Tema.TACTIL and pu._cara.visible and pu._cara.id == id, "el puesto muestra la cara de quien lo ocupa y mide al menos %d px" % int(Tema.TACTIL))
	var f := FichaPersonaje.crear(motor, func(_t: String) -> void: pass, func() -> void: pass)
	capa.add_child(f)
	await process_frame
	await process_frame
	_check(f.find_children("*", "PersonajePixel", true, false).size() >= 1, "la ficha del personaje muestra su cara")
	for lab in f.find_children("*", "Label", true, false):
		_check((lab as Label).get_theme_font_size("font_size") >= 10, "letra de al menos 10 en la ficha (%s)" % (lab as Label).text.left(20))
	capa.queue_free()
	p.free()
	alias.free()
	hac.free()
	jur.free()
	Animo.usar(null)
	_check(Animo.motor() == null and Animo.de([id]) == "neutral", "sin partida, neutral")


func _probar_tactil(datos: Dictionary) -> void:
	var capa := Control.new()
	capa.size = Vector2(390, 844)
	root.add_child(capa)
	var ops := [{"texto": "Hacienda", "detalle": "Caja fiscal 60 de 100.", "cara": {"nombre": Elenco.de("hacienda")["nombre"], "rol": "hacienda"}}]
	var d := DialogoPersonaje.abrir(capa, [Elenco.linea("jefe_gabinete", "¿Con quién?")], ops)
	d.saltar()
	await process_frame
	await process_frame
	var cartas := d.find_children("Tarjeta*", "PanelContainer", true, false)
	_check(cartas.size() == 1 and cartas[0].find_children("*", "PersonajePixel", true, false).size() == 1, "la carta de opción lleva la cara de su personaje")
	var b := d.find_children("Opcion*", "Button", true, false)
	_check(b.size() == 1 and (b[0] as Button).size.y >= Tema.TACTIL, "la carta con cara sigue siendo tocable (≥ %d px)" % int(Tema.TACTIL))
	d.cerrar()
	var cara := PersonajePixel.new()
	cara.encuadre = "cara"
	cara.escala = 2
	_check(cara.custom_minimum_size == Vector2(48, 48), "la cabeza del botón del Despacho mide 48 px y cabe en su botón de 54")
	cara.free()
	capa.queue_free()
	await process_frame


func _correr() -> void:
	var datos := Datos.cargar_todo()
	RostroRasgos.olvidar()
	await _probar_catalogo(datos)
	await _probar_expresiones(datos)
	await _probar_pistas()
	await _probar_animo(datos)
	await _probar_tactil(datos)
	if _fallos == 0:
		print("ROSTROS OK")
	quit(1 if _fallos > 0 else 0)
