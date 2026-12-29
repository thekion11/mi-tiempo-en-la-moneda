class_name PantallaReto
extends PantallaLinea
## Reto semanal de transporte: la misma mesa y las mismas cartas de «Construir una línea», con dos comunas que unir y un presupuesto fijo. Se
## juega desde «Desafío de la semana», fuera de la partida: arma su propia ciudad de hoy y no toca nada guardado (RetoLinea, RegistroReto).

var reto: Dictionary = {}
var juicio: Dictionary = {}  # RetoLinea.revisar del trazado en pantalla
var _fin: HojaReto


static func crear_reto(datos: Dictionary, clave: String) -> PantallaReto:
	## Lista para agregar encima de todo.
	var p := PantallaReto.new()
	p.name = "PantallaReto"
	p.set_meta("reto", true)
	p.motor = ciudad(datos)
	p.l = p.motor.mod.lineas
	p.reto = FichaReto.de(clave)
	if p.reto.is_empty():
		p.reto = RetoLinea.de_semana(clave, p.l)
	p.modo = String(p.reto["regla"]["modos"][0])
	Tapa.cubrir(p)
	return p


static func ciudad(datos: Dictionary) -> MotorTurno:
	## Un Santiago de hoy sin líneas tuyas ni límites de caja: solo para trazar.
	var resp: Array[Dictionary] = []
	for p in datos["ideologia"]["preguntas"]:
		resp.append(p["opciones"][0])
	var m := Partida.crear(datos, 1, GeneradorPartido.construir_partido("R", "R", "metropolitana", resp, datos["ideologia"]), true)  # solo lee las leyes: compartirlas ahorra copiarlas
	m.estado.etapa = "gobierno"
	m.estado.pa_actual = 99
	for k in ["fiscal", "capital"]:
		m.estado.indicadores[k] = 100.0
	return m


func _ready() -> void:
	super()
	mapa.metas = reto.duplicate()
	mapa.ver_zonas = true
	var p := RegistroReto.plan(String(reto["clave"]))
	if not p.is_empty() and not (p["est"] as PackedVector2Array).is_empty() and (reto["regla"]["modos"] as Array).has(p["modo"]):
		modo = p["modo"]
		mapa.aplicar(p["est"])
		_ir_a("traza")
	_encuadrar.call_deferred()


func _ir_a(f: String) -> void:
	super(f)
	if f == "traza" and is_node_ready() and mapa.est.is_empty():
		_encuadrar.call_deferred()


func _encuadrar() -> void:
	var a: Vector2 = reto["a"]["p"]
	var b: Vector2 = reto["b"]["p"]
	mapa.encuadrar(PackedVector2Array([a.lerp(b, -0.25), a.lerp(b, 1.25)]))  # con aire: los nombres no quedan bajo los botones


func analizar() -> void:
	## Como siempre, más lo que pide el reto. Sin consejos: encontrarla es el juego.
	super()
	set_process(false)


func _pintar() -> void:
	juicio = _juzgar()
	if fase != "tipo":
		super()
		if mesa.vivo != null and not estudio.is_empty():  # en el computador, el avance del reto: la carta de la partida no vale aquí
			_vaciar_vivo()
			mesa.vivo.add_child(HojaReto.avance(self))
		return
	var sel := mesa.mano.seleccion()
	mesa.mostrar({"titulo": tr("De %s a %s") % [reto["a"]["n"], reto["b"]["n"]], "frase": tr("Mueve la mayor cantidad de viajes al día con US$ %s M. %s.") % [Tema.miles(roundi(float(reto["tope"]))), tr(String(reto["regla"]["nombre"]))],
			"cartas": CartasDeLinea.tipos(l, color_actual()).filter(func(c: Dictionary) -> bool: return (reto["regla"]["modos"] as Array).has(String(c["id"]))),
			"sel": sel, "en_mesa": true, "boton": tr("Elige una carta") if sel == "" else tr("Trazar en el mapa"), "activo": sel != ""})
	_botones.pintar()
	_vaciar_vivo()


func _vaciar_vivo() -> void:
	if mesa.vivo != null:
		for h in mesa.vivo.get_children():
			mesa.vivo.remove_child(h)
			h.queue_free()


func _al_arrastrar() -> void:
	## Junto al dedo, los viajes en vez de la nota: es lo que decide aquí.
	var a := l.estudiar(plan())
	if a.is_empty():
		return
	mapa.recorrido = a["pts"]
	mapa.globo = TextosLinea.globo(a, mapa._arrastre + (0 if mapa.punta == Vector2.INF else 1), 0.0, GenteLinea.en(l, mapa.est[mapa._arrastre], modo), tr("%s viajes al día") % Tema.miles(_redondo(a["viajes"])))


func _juzgar() -> Dictionary:
	## Primero lo que impide construirla en cualquier parte (un cerro, estaciones juntas); después, lo que pide el reto.
	var razon := String(veredicto.get("razon", ""))
	if TextosLinea.por_que_no(self) != "" and (MejorasLinea.TRAZADO.has(razon) or razon in ["linea_pocas_estaciones", "linea_invalida"]):
		return {"ok": false, "razon": razon}
	return RetoLinea.revisar(l, reto, mapa.est, estudio)


func por_que_no() -> String:
	## Qué le falta a la línea para cumplir el reto; vacío si ya se puede entregar.
	match String(juicio.get("razon", "")):
		"":
			return ""
		"reto_sale":
			return tr("Una punta tiene que quedar en %s.") % juicio["comuna"]
		"reto_llega":
			return tr("Falta llegar a %s.") % juicio["comuna"]
		"reto_caro":
			return tr("Te pasas por US$ %s M: acórtala, quita estaciones o cambia de tipo.") % Tema.miles(ceili(float(juicio["falta"])))
	return super()


func _pintar_traza(_sel: String) -> void:
	var falta := por_que_no()
	mapa.resalte = {}
	if estudio.is_empty():
		mesa.mostrar({"frase": tr("Parte en %s o en %s. Lo más rojo es gente sin Metro cerca.") % [reto["a"]["n"], reto["b"]["n"]], "cartas": [_meta()], "boton": tr("Toca el mapa para partir") if mapa.est.is_empty() else falta, "activo": false})
		return
	var queda := float(reto["tope"]) - float(estudio["costo"])
	var frase := tr("%s viajes al día. Te quedan US$ %s M.") % [Tema.miles(_redondo(estudio["viajes"])), Tema.miles(floori(queda))]
	frase += " " + proxima_estrella(float(estudio["viajes"]))
	mesa.mostrar({"frase": falta if falta != "" else frase, "malo": falta != "" and String(juicio["razon"]) != "reto_llega", "cartas": [_mia()], "sel": "proyecto",
			"boton": tr("Entregar"), "activo": falta == ""})


func _mia() -> Dictionary:
	## La carta de tu línea: en vez de la nota del análisis, las estrellas que lleva.
	var c := CartasDeLinea.proyecto(estudio, tr("Mi línea"), color_actual())
	var n := RetoLinea.estrellas(l, reto, float(estudio["viajes"])) if por_que_no() == "" else 0
	c.merge({"gema": "%d/3" % n, "gema_color": Tema.ORO if n > 0 else Tema.BORDE_CLARO, "cinta": tr("RETO")}, true)
	return c


func _meta() -> Dictionary:
	## Antes de la primera estación: la carta de lo que hay que igualar.
	return {"id": "meta", "titulo": tr("La meta"), "dibujo": CartasDeLinea.ARTE % ("modo_" + modo), "color": color_actual(),
			"fichas": [[tr("US$ %s M") % Tema.miles(roundi(float(reto["tope"]))), 0], [tr("%s viajes/día") % Tema.miles(_redondo(reto["meta"])), 0]]}


func proxima_estrella(viajes: float) -> String:
	## Cuánto falta para la estrella que sigue; vacío si ya tiene las tres.
	var n := RetoLinea.estrellas(l, reto, viajes)
	if n >= 3:
		return ""
	var pide := float(l.cfg()["reto"]["estrellas"][n]) * float(reto["meta"])
	return tr("Con %s viajes más ganas otra estrella.") % Tema.miles(maxi(100, ceili((pide - viajes) / 100.0) * 100))


func _guardar() -> void:
	if not reto.is_empty() and mapa != null:
		RegistroReto.guardar_plan(String(reto["clave"]), modo, mapa.est)


func _notification(que: int) -> void:
	if que in [NOTIFICATION_APPLICATION_PAUSED, NOTIFICATION_WM_CLOSE_REQUEST, NOTIFICATION_APPLICATION_FOCUS_OUT]:
		_guardar()


func _exit_tree() -> void:
	_guardar()  # también si la pantalla se rearma al cambiar el tamaño de la ventana
	LiberarMotor.liberar(motor)


static func _redondo(viajes: Variant) -> int:
	return roundi(float(viajes) / 100.0) * 100


func _presentar() -> void:
	if not bool(juicio["ok"]) or _fin != null:
		return
	var n := RetoLinea.estrellas(l, reto, float(estudio["viajes"]))
	var antes := RegistroReto.de(String(reto["clave"]))
	_guardar()
	var marca := RegistroReto.anotar(String(reto["clave"]), estudio, n)
	_fin = HojaReto.crear(self, n, float(antes.get("viajes", 0.0)), marca)
	mesa.hide()
	add_child(_fin)
	Feedback.vibrar(20)


func seguir_trazando() -> void:
	## Cierra el resultado y vuelve al mapa a mejorarla.
	if _fin != null:
		_fin.queue_free()
		remove_child(_fin)
		_fin = null
	mesa.show()
	_pintar()


func _atras() -> void:
	if _fin != null:
		seguir_trazando()
	else:
		super()


func _salir() -> void:
	cerrada.emit()
	queue_free()
