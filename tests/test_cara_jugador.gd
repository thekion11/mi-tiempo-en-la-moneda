extends SceneTree
## Elegir la cara de tu personaje (CaraJugador, HojaCara): cada opción cambia lo que se ve, tocar una carta la pone y marca, Atrás no guarda,
## lo elegido sigue al nombre en la carrera, la ficha y la televisión, aguanta un archivo dañado y no toca la partida.

var _fallos := 0


func _check(c: bool, msg: String) -> void:
	if not c:
		print("FALLO CARA: ", msg)
		_fallos += 1


func _init() -> void:
	_correr.call_deferred()


func _cuadros(n: int) -> void:
	for i in range(n):
		await process_frame


func _firma(p: PersonajePixel) -> String:
	return str(p.cuadricula()) + str(p.colores())


func _de(nombre: String, cara: Dictionary) -> String:
	var p := HojaCara.retrato(nombre, cara, 2, "busto")
	var f := _firma(p)
	p.free()
	return f


func _hoja() -> HojaCara:
	var v := root.find_children("HojaCara", "", true, false).filter(func(n: Node) -> bool: return not n.is_queued_for_deletion())
	return v[0] if v.size() == 1 else null


func _tocar(p: Node, que: String) -> void:
	(p.find_child(que, true, false) as Button).pressed.emit()


func _correr() -> void:
	Movimiento.forzado = 0
	CaraJugador.ruta = "user://prueba_caras.json"
	DirAccess.remove_absolute(ProjectSettings.globalize_path(CaraJugador.ruta))
	_opciones()
	_archivo()
	await _la_hoja()
	await _creacion()
	await _carrera()
	await _ficha()
	DirAccess.remove_absolute(ProjectSettings.globalize_path(CaraJugador.ruta))
	print("PRUEBA DE LA CARA SUPERADA" if _fallos == 0 else "PRUEBA DE LA CARA: %d fallos" % _fallos)
	quit(1 if _fallos > 0 else 0)


func _opciones() -> void:
	var base := {"pelo": "corto", "color_pelo": 1, "piel": 1, "forma": "ovalada", "ojos": "almendra", "cejas": "rectas", "nariz": "recta", "boca": "normal", "lentes": "", "barba": "", "ropa": "traje", "color_ropa": 0, "extras": []}
	for k: String in CaraJugador.OPCIONES:
		_check((HojaCara.NOMBRES[k] as Array).size() == (CaraJugador.OPCIONES[k] as Array).size(), "cada opción de «%s» tiene nombre" % k)
		var vistas := {}
		for v: Variant in CaraJugador.OPCIONES[k]:
			var c := base.duplicate(true)
			c[k] = v
			if k == "color_ropa":  # la bata es siempre clara
				c["ropa"] = "sueter"
			vistas[_de("Ana", c)] = v
		_check(vistas.size() == (CaraJugador.OPCIONES[k] as Array).size(), "todas las opciones de «%s» se ven distintas (%d de %d)" % [k, vistas.size(), (CaraJugador.OPCIONES[k] as Array).size()])
	for e in CaraJugador.EXTRAS:
		_check(_de("Ana", base.merged({"extras": [e]}, true)) != _de("Ana", base), "«%s» se nota" % e)
	_check(_de("Ana", base) == _de("Otro nombre", base), "con todo elegido, la cara no depende del nombre")
	_check(_de("Ana", {}) != _de("Otro nombre", {}), "sin elegir, sale del nombre")
	var grises := []
	for i in range(40):  # en la carrera, las canas llegan igual con los años
		var p := CarreraCabecera.rostro("jugador|Persona %d" % i, 70, 2)
		p.pistas = p.pistas.merged({"cara": base})
		var gris_por_nombre := HojaCara.retrato("Persona %d" % i, base, 2, "busto")
		_check(int(gris_por_nombre.rasgos()["color_pelo"]) == 1, "sin una edad de la partida, el color elegido manda (%d)" % i)
		gris_por_nombre.free()
		grises.append(int(p.rasgos()["color_pelo"]) >= 6)
		_check(String(p.rasgos()["pelo"]) == "corto", "con la edad no cambia el peinado")
		p.free()
	_check(grises.has(true), "con los años salen canas aunque hayas elegido el color")


func _archivo() -> void:
	_check(CaraJugador.limpiar({"pelo": "verde", "piel": 99, "lentes": 3, "barba": "candado", "color_pelo": 2.0, "extras": ["aros", "x"], "otra": 1}) == {"barba": "candado", "color_pelo": 2, "extras": ["aros"]}, "solo queda lo que existe")
	_check(CaraJugador.limpiar([1]) == {} and CaraJugador.limpiar(null) == {}, "un dato que no es una cara no rompe nada")
	var f := FileAccess.open(CaraJugador.ruta, FileAccess.WRITE)
	f.store_string("{no es json")
	f.close()
	CaraJugador._leida = ""
	_check(CaraJugador.de("Ana") == {}, "con el archivo dañado se vuelve a la cara del nombre")
	CaraJugador.guardar(" Ana ", {"pelo": "melena", "color_pelo": 5})
	CaraJugador._leida = ""  # como al abrir el juego otra vez
	_check(CaraJugador.de("Ana") == {"pelo": "melena", "color_pelo": 5}, "lo guardado vuelve igual (%s)" % CaraJugador.de("Ana"))
	for i in range(CaraJugador.MAXIMO + 5):
		CaraJugador.guardar("P%d" % i, {"piel": 1})
	_check(CaraJugador._todas().size() == CaraJugador.MAXIMO and CaraJugador.de("Ana") == {}, "se olvidan las más antiguas")
	CaraJugador.guardar("P5", {"piel": 2})
	CaraJugador.guardar("Otra", {"piel": 2})
	_check(CaraJugador.de("P5") == {"piel": 2} and CaraJugador.de("P6") == {}, "guardar de nuevo la vuelve reciente")
	CaraJugador.guardar("Ana  María", {"piel": 3})
	_check(CaraJugador.de("Ana María") == {"piel": 3}, "un espacio de más es la misma persona")
	CaraJugador.guardar("P44", {})
	_check(CaraJugador.de("P44") == {}, "vacía: vuelve la de su nombre")


func _en_todas_partes(m: MotorTurno) -> void:
	## La misma cara en la hoja, la ficha, la televisión y la carrera, para muchos nombres (algunos, de personajes del juego).
	var nombres := ["", "El Teniente Rojas", "La Doctora", "Ana  Pérez", "La Pepa", "El Lalo", "Catalina Fuenzalida", String(Elenco.FICHAS["hacienda"]["nombre"])]
	for i in range(60):
		nombres.append("Persona %d" % i)
	for n: String in nombres:
		m.estado.partido["personaje"]["nombre"] = n
		var h := HojaCara.crear(Animo.nombre_jugador(), {}, func(_c: Dictionary) -> void: pass)
		root.add_child(h)
		h.elegir("pelo", "tomate")
		var ref := _visto(h._busto)
		var dibujo := str(h._busto.rasgos())
		_check(String(h._busto.rasgos()["pelo"]) == "tomate" and h.cara.size() >= CaraJugador.OPCIONES.size(), "elegir una cosa fija toda la cara")
		CaraJugador.guardar(Animo.nombre_jugador(), h.cara)
		h.free()
		for otro in [["jugador", n], ["tv_jugador", "Tú"], ["", CaraJugador.PREFIJO + Animo.nombre_jugador()]]:
			var p := PersonajePixel.new()
			p.id = otro[0]
			p.nombre = otro[1]
			_check(_visto(p) == ref and str(p.rasgos()) == dibujo, "«%s» se ve igual en todas partes (%s)" % [n, otro[0]])
			p.free()


func _visto(p: PersonajePixel) -> Dictionary:
	return CaraJugador.completa(p.rasgos())


func _epoca(m: MotorTurno) -> void:
	## Un gobernante de la época no toma la cara que alguien guardó con su nombre, ni ofrece cambiarla.
	CaraJugador.guardar("Figura de prueba", {"pelo": "melena", "color_pelo": 5})
	m.estado.partido["personaje"]["nombre"] = "Figura de prueba"
	var normal := FichaPersonaje.cara("jugador", "Figura de prueba", "", 2, "busto")
	_check(int(normal.rasgos()["color_pelo"]) == 5, "con ese nombre en una partida normal, sí")
	normal.free()
	m.estado.partido["escenario"] = {"jugador": {"nombre": "Figura de prueba"}}
	var p := FichaPersonaje.cara("jugador", "Figura de prueba", "", 2, "busto")
	_check(CaraJugador.de_la_partida() == {} and not (String(p.rasgos()["pelo"]) == "melena" and int(p.rasgos()["color_pelo"]) == 5), "la figura de la época conserva su cara")
	p.free()
	var f := FichaPersonaje.crear(m, func(_t: String) -> void: pass, func() -> void: pass)
	_check(f.find_child("CambiarCara", true, false) == null, "y su ficha no ofrece cambiarla")
	f.free()
	m.estado.partido.erase("escenario")
	var suyo: Dictionary = m.estado.partido["personaje"]
	m.estado.partido.erase("personaje")
	CaraJugador.guardar(Animo.nombre_jugador(), {"pelo": "melena"})
	_check(CaraJugador.de(Animo.nombre_jugador()).get("pelo") == "melena", "ese nombre tiene una cara guardada")
	_check(CaraJugador.de_la_partida() == {}, "la partida rápida no hereda la cara de quien usó ese partido")
	m.estado.partido["personaje"] = suyo


func _la_hoja() -> void:
	for idioma in ["es", "en"]:
		Idioma.aplicar(idioma)
		var dado := []
		var h := HojaCara.crear("Ana", {}, func(c: Dictionary) -> void: dado.append(c))
		root.add_child(h)
		await _cuadros(2)
		var antes := _firma(h._busto)
		for i in range(HojaCara.MANOS.size()):
			_tocar(h, "Mano%d" % i)
			await _cuadros(2)
			for g: Array in HojaCara.MANOS[i][1]:
				var valores: Array = CaraJugador.EXTRAS if g[0] == "extras" else CaraJugador.OPCIONES[g[0]]
				for k in range(valores.size()):
					var b: Button = h.find_child("Op_%s_%d" % [g[0], k], true, false)
					_check(b != null and b.size.x >= Tema.TACTIL and b.size.y >= Tema.TACTIL and b.accessibility_name.begins_with(Idioma.t(HojaCara.NOMBRES[g[0]][k])), "%s %d se puede tocar y dice qué es (%s, %s)" % [g[0], k, b.size, b.accessibility_name])
				var ultimo := valores.size() - 1 if g[0] != "ropa" else 2  # con la bata, la fila del color no está
				_tocar(h, "Op_%s_%d" % [g[0], ultimo])
				var puesto: Variant = h._busto.rasgos()[g[0]]
				_check((puesto as Array).has(valores[ultimo]) if g[0] == "extras" else puesto == valores[ultimo], "tocar %s se la pone" % g[0])
				_check((h.find_child("Op_%s_%d" % [g[0], ultimo], true, false) as Button).accessibility_name.contains(Idioma.t("Elegida")), "y la carta de %s queda marcada" % g[0])
				for k in range(valores.size()):  # cada carta lleva su opción puesta, y solo la elegida va en dorado
					var c: Button = h.find_child("Op_%s_%d" % [g[0], k], true, false)
					var lleva: Variant = (c.get_child(0) as PersonajePixel).rasgos()[g[0]]
					_check(lleva == [valores[k]] if g[0] == "extras" else lleva == valores[k], "la carta %s %d lleva lo suyo" % [g[0], k])
					var tiene: Variant = h._busto.rasgos()[g[0]]
					_check(((c.get_theme_stylebox("normal") as StyleBoxFlat).border_color == Tema.ORO) == ((tiene as Array).has(valores[k]) if g[0] == "extras" else tiene == valores[k]), "el borde dorado marca la puesta")
		h.elegir("lentes", "")  # sin nada que tape los ojos ni las patillas
		h.elegir("pelo", "corto")
		for rasgo: String in ["ojos", "cejas", "boca", "nariz", "forma", "barba"]:
			var bustos := {}
			for valor: Variant in CaraJugador.OPCIONES[rasgo]:
				h.elegir(rasgo, valor)
				bustos[_firma(h._busto)] = true
			_check(bustos.size() == CaraJugador.OPCIONES[rasgo].size(), "el busto muestra cada opción de %s (%d)" % [rasgo, bustos.size()])
		h.elegir("barba", "")
		h.elegir("pelo", "rizado_largo")
		_tocar(h, "Op_color_ropa_0")
		h.elegir("extras", "aros")
		h.elegir("extras", "aros")
		_check((h.cara["extras"] as Array).has("aros") == false or (h.cara["extras"] as Array).count("aros") == 1, "un detalle se saca tocándolo otra vez")
		h.elegir("extras", "pecas")
		var con_pecas: bool = (h.cara["extras"] as Array).has("pecas")
		h.elegir("extras", "pecas")
		_check((h.cara["extras"] as Array).has("pecas") != con_pecas, "los detalles se ponen y se sacan")
		h.elegir("ropa", "bata")
		_check(h.find_child("Op_color_ropa_0", true, false) == null, "la bata no ofrece colores que no se ven")
		h.elegir("ropa", "sueter")
		_check(_firma(h._busto) != antes and dado.is_empty(), "se prueba sin guardar")
		_tocar(h, "Listo")
		_check(dado.size() == 1 and dado[0]["pelo"] == "rizado_largo" and dado[0]["color_ropa"] == 0, "«Quedarme con esta cara» entrega lo elegido")
		await _cuadros(2)
		var z := HojaCara.crear("Ana", dado[0], func(c: Dictionary) -> void: dado.append(c))
		root.add_child(z)
		await _cuadros(2)
		_tocar(z, "Inicial")
		_check(z.cara == {} and _firma(z._busto) != "", "«La de tu nombre» deshace todo")
		_tocar(z, "AlAzar")
		_check(CaraJugador.limpiar(z.cara) == z.cara and z.cara.size() >= CaraJugador.OPCIONES.size() + 1, "al azar da una cara completa y válida")
		(z.get_meta("atras") as Callable).call()
		await _cuadros(2)
		_check(dado.size() == 1 and _hoja() == null, "Atrás cierra sin guardar")
	Idioma.aplicar("es")


func _creacion() -> void:
	var datos := Datos.cargar_todo()
	CaraJugador.guardar("Ana Pérez", {"pelo": "melena"})
	var main: Node = load("res://game/main.tscn").instantiate()
	root.add_child(main)
	await _cuadros(3)
	main.datos = datos
	main.mostrar_afiliacion()
	await _cuadros(2)
	main._pantalla.paso_personaje("propio", {})
	await _cuadros(2)
	var paso: PasoPersonaje = main._pantalla.find_children("*", "PasoPersonaje", true, false)[0]
	paso._nombre.text = "Ana Pérez"
	paso._nombre.text_changed.emit("Ana Pérez")
	var chica: PersonajePixel = paso._marco.get_child(0)
	_check(String(chica.rasgos()["pelo"]) == "melena", "al escribir un nombre con cara guardada, se ve")
	(paso.find_child("ElegirCara", true, false) as Button).grab_focus()
	_tocar(paso, "ElegirCara")
	_tocar(paso, "ElegirCara")
	await _cuadros(2)
	_check(_hoja() != null, "apretar dos veces abre una sola hoja")
	for i in range(45):
		var tecla := InputEventKey.new()
		tecla.keycode = KEY_TAB
		tecla.pressed = true
		root.push_input(tecla)
		if not _hoja().is_ancestor_of(root.gui_get_focus_owner()):
			_check(false, "el teclado queda en la hoja (Tab %d)" % i)
			break
	_check(String(_hoja()._busto.rasgos()["pelo"]) == "melena", "la hoja parte de la que se ve")
	_tocar(_hoja(), "Inicial")
	_tocar(_hoja(), "Listo")
	await _cuadros(3)
	_check(root.gui_get_focus_owner() == paso.find_child("ElegirCara", true, false), "al cerrar, el foco vuelve al botón (%s)" % root.gui_get_focus_owner())
	_check(_firma(chica) == _de_medio("Ana Pérez", {}), "«La de tu nombre» se respeta aunque hubiera una guardada")
	_tocar(paso, "ElegirCara")
	await _cuadros(2)
	_hoja().elegir("pelo", "tomate")
	_tocar(_hoja(), "Listo")
	_check(String(chica.rasgos()["pelo"]) == "tomate", "la elegida se ve en la creación")
	var volcada := _visto(chica)
	paso._continuar.pressed.emit()
	await _cuadros(3)
	var pp: PantallaPartido = main._pantalla
	_check(JSON.stringify(pp.borrador()).contains("tomate"), "si el teléfono cierra la app a medias, el borrador trae la cara")
	_check(String(CaraJugador.de("Ana Pérez").get("pelo", "")) == "melena", "nada se guarda hasta empezar")
	pp._mostrar_fundacion()
	pp._fundar()
	await _cuadros(3)
	_check(CaraJugador.de("Ana Pérez") == volcada, "al empezar queda con su nombre")
	_check(main.motor != null and not JSON.stringify(main.motor.estado.partido).contains("tomate"), "y no viaja en la partida")
	main._cambiar(Control.new())
	main.queue_free()
	await _cuadros(2)
	var sin := {"nombre": "Mi partido", "personaje": {"nombre": " ", "cara": {"piel": 4}}}
	CaraJugador.al_empezar(sin)
	_check(CaraJugador.de("Mi partido") == {"piel": 4} and not (sin["personaje"] as Dictionary).has("cara"), "sin nombre, con el de su partido (como la cara de siempre)")
	CaraJugador.al_empezar({"nombre": "Mi partido", "personaje": {"nombre": ""}})
	_check(CaraJugador.de("Mi partido") == {"piel": 4}, "sin elegir no se toca la guardada")
	CaraJugador.al_empezar({"nombre": "Mi partido", "personaje": {"nombre": "", "cara": {}}})
	_check(CaraJugador.de("Mi partido") == {}, "elegir «La de tu nombre» borra la guardada")
	var anonimo := PasoPersonaje.crear(datos["leyes"])
	var dado := []
	anonimo.listo.connect(func(x: Dictionary) -> void: dado.append(x))
	anonimo._listo()
	_check(dado[0].get("cara") == {}, "sin nombre ni cara elegida, no hereda la de otra partida")
	anonimo.free()
	var fijo := PasoPersonaje.crear(datos["leyes"], "Gobernante de la época")
	_check(fijo.find_child("ElegirCara", true, false) == null, "a un gobernante de la época no se le cambia la cara")
	fijo.listo.connect(func(x: Dictionary) -> void: dado.append(x))
	fijo._listo()
	_check(dado.size() == 2 and not dado[-1].has("cara"), "y sigue sin mandar ninguna")
	fijo.free()
	var quien := Button.new()  # quien abrió la hoja se va: la hoja también, sin errores
	root.add_child(quien)
	HojaCara.abrir(quien, "Ana", {}, func(_c: Dictionary) -> void: pass)
	quien.queue_free()
	await _cuadros(3)
	_check(_hoja() == null, "la hoja se va con quien la abrió")


func _de_medio(nombre: String, cara: Dictionary) -> String:
	var p := HojaCara.retrato(nombre, cara, 3, "medio")
	var f := _firma(p)
	p.free()
	return f


func _carrera() -> void:
	var p := PantallaCarrera.new()
	p.datos = Datos.cargar_todo()
	root.add_child(p)
	await _cuadros(3)
	p._nombre.text = "Ema Soto"
	_tocar(p, "ElegirCara")
	await _cuadros(2)
	_hoja().elegir("barba", "bigotazo")
	_tocar(_hoja(), "Listo")
	_check(String((p.find_child("RostroInicio", true, false) as PersonajePixel).rasgos()["barba"]) == "bigotazo", "se ve en el comienzo de la carrera")
	p.redibujar()
	await _cuadros(2)
	var afuera: PersonajePixel = instance_from_id(int(p._nombre.get_meta("_cara")))
	_check(String(afuera.rasgos()["barba"]) == "bigotazo", "y sigue ahí al elegir la familia")
	p.find_children("*", "Button", true, false).filter(func(b: Button) -> bool: return b.text == "Elegir tu cara" and b.is_visible_in_tree())[0].pressed.emit()
	await _cuadros(2)
	_check(_visto(_hoja()._busto) == _visto(afuera), "a los 18, la hoja y la pantalla muestran la misma")
	(_hoja().get_meta("atras") as Callable).call()
	await _cuadros(2)
	p._cuadro_pie = -1
	p._al_pie()
	await _cuadros(3)
	_check(p.vida != null and CaraJugador.de(String(p.vida.inicio["nombre"])).get("barba") == "bigotazo", "y queda para toda la vida (%s)" % [CaraJugador.de("Ema Soto")])
	var r := CarreraCabecera.rostro("jugador|Ema Soto", 40, 2)
	_check(String(r.rasgos()["barba"]) == "bigotazo", "la cabecera de la carrera la usa")
	r.free()
	p.queue_free()
	await _cuadros(2)


func _ficha() -> void:
	var m := AyudaRed.con_lineas(Datos.cargar_todo(), 3, 1, 5)
	m.estado.partido["personaje"] = m.mod.personaje.personaje().merged({"nombre": "Ana Pérez"}, true)
	Animo._motor = weakref(m)
	var f := FichaPersonaje.crear(m, func(_t: String) -> void: pass, func() -> void: pass)
	root.add_child(f)
	await _cuadros(2)
	var huella := m.estado.calcular_huella()
	_tocar(f, "CambiarCara")
	await _cuadros(2)
	_check(String(_hoja()._busto.rasgos()["pelo"]) == "tomate", "la ficha parte de la cara guardada")
	var grande: PersonajePixel = f.find_children("*", "PersonajePixel", true, false)[0]
	_hoja().elegir("lentes", "gruesos")
	_tocar(_hoja(), "Listo")
	await _cuadros(2)
	var tv := PersonajePixel.new()
	tv.id = "tv_jugador"
	_check(CaraJugador.de("Ana Pérez") == _visto(tv) and String(tv.rasgos()["lentes"]) == "gruesos" and String(tv.rasgos()["pelo"]) == "tomate" and String(grande.rasgos()["lentes"]) == "gruesos", "lo cambiado en la ficha se ve en la televisión")
	tv.free()
	_check(m.estado.calcular_huella() == huella, "la partida no cambia")
	f.queue_free()
	await _cuadros(2)
	_en_todas_partes(m)
	_epoca(m)
