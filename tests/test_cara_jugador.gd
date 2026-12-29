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
	CaraJugador.guardar("P44", {})
	_check(CaraJugador.de("P44") == {}, "vacía: vuelve la de su nombre")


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
				var ultimo := valores.size() - 1
				_tocar(h, "Op_%s_%d" % [g[0], ultimo])
				var puesto: Variant = h._busto.rasgos()[g[0]]
				_check((puesto as Array).has(valores[ultimo]) if g[0] == "extras" else puesto == valores[ultimo], "tocar %s se la pone" % g[0])
				_check((h.find_child("Op_%s_%d" % [g[0], ultimo], true, false) as Button).accessibility_name.contains(Idioma.t("Elegida")), "y la carta de %s queda marcada" % g[0])
				_check(_firma((h.find_child("Op_%s_%d" % [g[0], ultimo], true, false) as Button).get_child(0)) != "", "la carta muestra tu cara")
		_tocar(h, "Op_color_ropa_0")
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
		_check(CaraJugador.limpiar(z.cara) == z.cara and z.cara.size() == CaraJugador.OPCIONES.size() + 1, "al azar da una cara completa y válida")
		(z.get_meta("atras") as Callable).call()
		await _cuadros(2)
		_check(dado.size() == 1 and _hoja() == null, "Atrás cierra sin guardar")
	Idioma.aplicar("es")


func _creacion() -> void:
	var datos := Datos.cargar_todo()
	var paso := PasoPersonaje.crear(datos["leyes"])
	root.add_child(paso)
	await _cuadros(2)
	paso._nombre.text = "Ana Pérez"
	paso._nombre.text_changed.emit("Ana Pérez")
	_check(_firma(paso._marco.get_child(0)) == _firma(HojaCara.retrato("Ana Pérez", {}, 3, "medio")), "al escribir se ve la cara de ese nombre")
	_tocar(paso, "ElegirCara")
	await _cuadros(2)
	_hoja().elegir("pelo", "tomate")
	_tocar(_hoja(), "Listo")
	_check(String((paso._marco.get_child(0) as PersonajePixel).rasgos()["pelo"]) == "tomate", "la elegida se ve en la creación")
	paso._continuar.pressed.emit()
	CaraJugador.al_empezar({"nombre": "Mi partido", "personaje": {"nombre": "Ana Pérez"}}, false)
	_check(CaraJugador.de("Ana Pérez") == {"pelo": "tomate"} and CaraJugador.en_espera == {}, "al empezar queda con su nombre")
	CaraJugador.en_espera = {"piel": 4}
	CaraJugador.al_empezar({"nombre": "Mi partido", "personaje": {"nombre": ""}}, false)
	_check(CaraJugador.de("Mi partido") == {"piel": 4}, "sin nombre, con el de su partido (como la cara de siempre)")
	CaraJugador.en_espera = {"piel": 2}
	CaraJugador.al_empezar({"nombre": "Mi partido", "personaje": {}}, true)
	_check(CaraJugador.de("Mi partido") == {"piel": 4} and CaraJugador.en_espera == {}, "una partida rápida no hereda una cara a medio elegir")
	paso.queue_free()
	await _cuadros(1)
	var fijo := PasoPersonaje.crear(datos["leyes"], "Gobernante de la época")
	_check(fijo.find_child("ElegirCara", true, false) == null, "a un gobernante de la época no se le cambia la cara")
	fijo.free()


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
	p._cuadro_pie = -1
	p._al_pie()
	await _cuadros(3)
	_check(p.vida != null and CaraJugador.de(String(p.vida.inicio["nombre"])) == {"barba": "bigotazo"}, "y queda para toda la vida (%s)" % [CaraJugador.de("Ema Soto")])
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
	_hoja().elegir("lentes", "gruesos")
	_tocar(_hoja(), "Listo")
	await _cuadros(2)
	var tv := PersonajePixel.new()
	tv.id = "tv_jugador"
	_check(CaraJugador.de("Ana Pérez") == {"pelo": "tomate", "lentes": "gruesos"} and String(tv.rasgos()["lentes"]) == "gruesos", "lo cambiado en la ficha se ve en la televisión")
	tv.free()
	_check(m.estado.calcular_huella() == huella, "la partida no cambia")
	f.queue_free()
	await _cuadros(2)
