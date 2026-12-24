extends SceneTree
## Animaciones del modo «Carrera desde cero» (CarreraAnimar, CarreraIndicadores, CarreraSemestre): cada entrada termina en lo mismo que se ve
## sin animaciones; apagadas, nada se mueve ni un cuadro; con «Reducir movimiento» solo hay fundidos; el cambio que se muestra es el del motor
## (también al abrir un guardado); volver a dibujar no repite nada; y un doble toque no decide ni avanza dos veces.

var _fallos := 0
var _main: Node


func _check(c: bool, msg: String) -> void:
	if not c:
		print("FALLO ANIMAR CARRERA: ", msg)
		_fallos += 1


func _init() -> void:
	_correr.call_deferred()


func _cuadros(n: int) -> void:
	for i in range(n):
		await process_frame


func _controles(p: PantallaCarrera) -> Array:
	## Lo que dibuja la pantalla en la cabecera y el cuerpo, sin lo que ya se va.
	var r: Array = []
	for raiz in [p._cabecera, p._cuerpo]:
		for n in (raiz as Node).find_children("*", "Control", true, false):
			if (n as Control).is_visible_in_tree():
				r.append(n)
	return r


func _estado(p: PantallaCarrera) -> Array:
	## Estado final visible: textos, transparencia, desplazamiento del dibujo, medidores y barras.
	var r: Array = []
	for c: Control in _controles(p):
		var e: Array = [c.get_class(), snappedf(c.modulate.a, 0.01), snappedf(c.self_modulate.g, 0.01), c.offset_transform_enabled]
		if c is Label:
			e.append((c as Label).text)
		elif c is CarreraMedidor:
			e.append(snappedf((c as CarreraMedidor)._vista, 0.1))
		elif c is Range:
			e.append(snappedf((c as Range).value, 0.1))
		r.append(e)
	return r


func _animando(p: PantallaCarrera, movido: bool = false) -> int:
	var n := 0
	for c: Control in _controles(p):
		if c.offset_transform_enabled or (not movido and c.modulate.a < 0.05):
			n += 1
	return n


func _ver_todo(p: PantallaCarrera) -> void:
	## Recorre la lista completa (lo que no se ve no se anima) y espera a que termine todo.
	var alto := int(p._cuerpo.size.y)
	for y in range(0, alto + 200, 200):
		p._desliza.scroll_vertical = y
		await create_timer(0.15).timeout
	await create_timer(1.6).timeout


func _igual_que_quieta(p: PantallaCarrera, ctx: String) -> void:
	await _ver_todo(p)
	var con := _estado(p)
	Movimiento.forzado = 0
	p._redibujar()
	var sin := _estado(p)
	_check(con.size() == sin.size(), "%s: mismos elementos con y sin animación (%d y %d)" % [ctx, con.size(), sin.size()])
	for i in range(mini(con.size(), sin.size())):
		if con[i] != sin[i]:
			_check(false, "%s: termina en %s y sin animación es %s" % [ctx, con[i], sin[i]])
			break
	Movimiento.forzado = 1


func _vida(semilla: int) -> CarreraVida:
	return CarreraVida.crear(_main.datos["carrera_vida"], _main.datos["coalicion"], semilla, {"nombre": "Camila Fuentes", "region": "biobio", "origen": "medios"})


func _abrir(v: CarreraVida) -> PantallaCarrera:
	FlujoCarrera.nueva(_main)
	var p: PantallaCarrera = _main._pantalla
	p.vida = v
	p._redibujar()
	return p


func _cambio_del_motor(p: PantallaCarrera, antes: Dictionary, ctx: String) -> void:
	for k in CarreraSemestre.CLAVES:
		var l := p._cuerpo.find_child("Cambio_" + String(k), true, false) as Label
		if l == null or not l.is_visible_in_tree():
			continue
		var d := float(p.vida.st[k]) - float(antes[k])
		_check(absf(p.semestre.cambio(p.vida, k) - d) < 0.001, "%s: el cambio de %s es el del motor" % [ctx, k])
		if k != "ahorros" and k != "deuda":
			_check(l.text == ("=" if absf(d) < CifraViva.MINIMO else Tema.dec_signo(d)), "%s: %s muestra «%s» y cambió %.2f" % [ctx, k, l.text, d])


func _correr() -> void:
	Movimiento.forzado = 0
	Ajustes.reducir = false
	Tutorial.marcar_visto()
	_main = load("res://game/main.tscn").instantiate()
	root.add_child(_main)
	await _cuadros(2)
	Idioma.aplicar("es")
	FlujoCarrera.borrar(Ajustes.ranura)
	await _semestres()
	await _momentos()
	await _reducido_y_apagado()
	await _doble_toque()
	await _confeti_y_foco()
	Movimiento.forzado = -1
	Ajustes.reducir = false
	FlujoCarrera.borrar(Ajustes.ranura)
	if _fallos == 0:
		print("OK: animaciones de la carrera (final igual, sin repetir, cambio del motor, reducir, doble toque)")
	quit(1 if _fallos > 0 else 0)


func _semestres() -> void:
	Movimiento.forzado = 1
	var p := _abrir(_vida(101))
	p.hacer(func() -> Dictionary: return p.vida.estudiar("derecho", "universidad", "gratuidad"))
	await _ver_todo(p)
	for i in range(3):
		var antes := CarreraSemestre.foto(p.vida)
		p._pie.pressed.emit()
		_check(p.find_child("Barrido", true, false) != null, "cerrar el semestre se nota: cruza la franja de luz")
		_check((p.find_child("Barrido", true, false) as Control).mouse_filter == Control.MOUSE_FILTER_IGNORE, "la franja no recibe toques")
		_cambio_del_motor(p, antes, "semestre %d" % i)
		var l := p._cuerpo.find_child("Ind_bienestar", true, false).find_child("Valor", true, false) as Label
		if absf(float(p.vida.st["bienestar"]) - float(antes["bienestar"])) >= 1.0:
			_check(l.text == "%d" % roundi(float(antes["bienestar"])), "la cifra parte de su valor anterior (%s)" % l.text)
		await _igual_que_quieta(p, "semestre %d" % i)
		p._redibujar()
		_check(_animando(p) == 0, "volver a dibujar no repite el semestre (%d en movimiento)" % _animando(p))
		await _cuadros(2)
		if String(p.vida.st["pendiente"]) != "":
			(p.find_child("Opcion_0", true, false) as Button).pressed.emit()
			_cambio_del_motor(p, antes, "tras decidir")
	# Al abrir un guardado, el cambio del último semestre se recupera de las entradas.
	var otra := CarreraSemestre.new()
	for k in CarreraSemestre.CLAVES:
		_check(absf(otra.cambio(p.vida, k) - p.semestre.cambio(p.vida, k)) < 0.001, "guardado: mismo cambio de %s" % k)


func _momentos() -> void:
	## Campaña, resultado, oferta, nombramiento, interpelación y epílogo: entran, terminan igual y no se repiten.
	var bot: GDScript = load("res://tests/test_carrera_fase2.gd")
	var v := _vida(303)
	bot.bot(v, "gobernador", 64, 0, func(x: CarreraVida) -> bool: return x.bloqueo() == "en_campana" and String(x.st["candidatura"]["cargo"]) == "gobernador")
	var p := _abrir(v)
	await _momento(p, "campaña")
	var g := 0
	while CarreraPolitica.en_campana(v) and g < 12:
		g += 1
		p.hacer(func() -> Dictionary: return CarreraPolitica.campana(v, "puerta"))
		await _cuadros(2)
	_check(not (v.st["resultado"] as Dictionary).is_empty(), "la campaña termina con un resultado")
	await _momento(p, "resultado", false)
	var o := _vida(31)
	o.estudiar("derecho", "universidad", "gratuidad")
	o.st["t"] = CarreraGobierno.inicio(o, 1)
	o.st["oferta"] = {"cargo": "ministro", "cartera": "salud", "k": 1}
	p = _abrir(o)
	await _momento(p, "oferta")
	(p.find_child("Oferta_aceptar", true, false) as Button).pressed.emit()
	await _momento(p, "nombramiento")
	o.st["interpelacion"] = "salud"
	p._redibujar()
	await _momento(p, "interpelación")
	(p.find_child("Interpelacion_datos", true, false) as Button).pressed.emit()
	CarreraEpilogo.retirarse(o)
	p._redibujar()
	await _momento(p, "epílogo")


func _momento(p: PantallaCarrera, ctx: String, entra: bool = true) -> void:
	if entra:
		_check(_animando(p) > 0, "%s: tiene entrada propia" % ctx)
	await _igual_que_quieta(p, ctx)
	p._redibujar()
	_check(_animando(p) == 0, "%s: volver a dibujar no repite la entrada (%d)" % [ctx, _animando(p)])
	await _cuadros(2)  # se van las tarjetas viejas: sus botones ya no deciden


func _reducido_y_apagado() -> void:
	for modo in ["reducir", "apagado"]:
		Movimiento.forzado = 0 if modo == "apagado" else 1
		Ajustes.reducir = modo == "reducir"
		var o := _vida(31)
		o.st["t"] = CarreraGobierno.inicio(o, 1)
		o.st["oferta"] = {"cargo": "ministro", "cartera": "salud", "k": 1}
		var p := _abrir(o)
		_check(_animando(p, true) == 0, "%s: la oferta no se desplaza" % modo)
		var alfa := (p._cuerpo.get_children().filter(func(n: Node) -> bool: return (n as Control).visible)[0] as Control).modulate.a
		_check(alfa > 0.99 if modo == "apagado" else alfa < 0.5, "%s: transparencia inicial %.2f" % [modo, alfa])
		(p.find_child("Oferta_rechazar", true, false) as Button).pressed.emit()
		await _cuadros(2)
		p._pie.pressed.emit()
		_check(_animando(p, true) == 0 and p.find_child("Barrido", true, false) == null, "%s: el semestre pasa sin movimiento" % modo)
		if modo == "apagado":
			_check(_animando(p) == 0, "apagado: el estado final sale de inmediato")
		else:
			await _igual_que_quieta(p, "reducir")
	Ajustes.reducir = false
	Movimiento.forzado = 1


func _doble_toque() -> void:
	var p := _abrir(_vida(101))
	await _cuadros(2)
	var t := int(p.vida.st["t"])
	p._pie.pressed.emit()
	p._pie.pressed.emit()
	_check(int(p.vida.st["t"]) == t + 1, "dos toques en el mismo cuadro cierran un solo semestre")
	var o := _vida(31)
	o.st["t"] = CarreraGobierno.inicio(o, 1)
	o.st["oferta"] = {"cargo": "ministro", "cartera": "salud", "k": 1}
	p = _abrir(o)
	var n := o.entradas.size()
	var b := p.find_child("Oferta_aceptar", true, false) as Button
	b.pressed.emit()  # responde desde el primer cuadro, sin esperar la entrada
	_check(o.entradas.size() == n + 1 and String(o.st["cargo"]) == "ministro", "el botón decide aunque la tarjeta esté entrando")
	b.pressed.emit()
	_check(o.entradas.size() == n + 1 and not p._toast.visible, "un segundo toque no decide otra vez ni muestra un error")
	await _cuadros(3)


func _confeti() -> Array:
	return root.find_children("*", "Particulas", false, false)


func _confeti_y_foco() -> void:
	## El confeti de una victoria se apaga al pasar a otra cosa, y en escritorio enfocar el nombre no mueve la lista si ya se ve.
	Movimiento.forzado = 1
	for paso in ["hoja", "foco", "semestre"]:
		var p := _abrir(_vida(101))
		await _cuadros(2)
		Particulas.lanzar(self, "eleccion", 40, 2.0)
		await _cuadros(2)
		_check(_confeti().size() == 1, "%s: el confeti cae mientras se lee el resultado" % paso)
		match paso:
			"hoja":
				p.abrir_hoja("estudios")
			"foco":
				p.elegir_foco("ahorrar")
			"semestre":
				p._pie.pressed.emit()
		await create_timer(0.1).timeout
		_check(_confeti().is_empty() or (_confeti()[0] as Control).modulate.a > 0.0, "%s: se apaga suave" % paso)
		await create_timer(0.7).timeout
		_check(_confeti().is_empty(), "%s: el confeti ya no cae sobre lo nuevo" % paso)
	var antes := Disposicion.escritorio
	for escritorio in [false, true]:
		Disposicion.escritorio = escritorio
		FlujoCarrera.nueva(_main)
		var p: PantallaCarrera = _main._pantalla
		await _cuadros(4)
		p._marco.add_theme_constant_override("margin_bottom", int(p.size.y - p._desliza.get_global_rect().position.y - 260.0))  # lista baja: hay de dónde desplazar
		p._desliza.scroll_vertical = 0
		await _cuadros(3)
		_check(p._cuerpo.size.y > p._desliza.size.y + 100.0, "la prueba tiene de dónde desplazar")
		var visto := p._desliza.get_global_rect().encloses(p._nombre.get_global_rect())
		p._nombre.grab_focus()
		await _cuadros(6)
		_check(p._desliza.get_global_rect().grow(1.0).encloses(p._nombre.get_global_rect()), "el nombre se ve al enfocarlo")
		_check(visto, "el nombre está a la vista antes de enfocarlo")
		if escritorio:
			_check(p._desliza.scroll_vertical == 0, "escritorio: enfocar el nombre no desplaza la lista (%d)" % p._desliza.scroll_vertical)
		else:
			_check(p._desliza.scroll_vertical > 0, "teléfono: el nombre sube sobre el teclado")
	Disposicion.escritorio = antes
