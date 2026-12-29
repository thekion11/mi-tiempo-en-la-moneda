extends SceneTree
## Balance de la campaña (sim/balance_campana.gd, BalanceCampanaUI): la suma de lo que te dio cada cosa es el total de la noche de la elección; cada
## fila tiene su nombre; la mejor y la peor son las de verdad; sigue igual al cargar la partida; y las dos cartas y la lista dicen esas cifras.

var _fallos := 0
var _segundas := 0


func _check(c: bool, msg: String) -> void:
	if not c:
		_fallos += 1
		print("FALLO BALANCE DE CAMPAÑA: ", msg)


static func _partida(datos: Dictionary, semilla: int) -> MotorTurno:
	var resp: Array[Dictionary] = []
	for p in datos["ideologia"]["preguntas"]:
		resp.append(p["opciones"][1])
	return Partida.crear(datos, semilla, GeneradorPartido.construir_partido("Prueba", "PRB", "metropolitana", resp, datos["ideologia"]))


static func jugar(datos: Dictionary, semilla: int) -> MotorTurno:
	## Una campaña con de todo hasta el día de la elección.
	var m := _partida(datos, semilla)
	Bots.jugar_previa(m)
	campana(datos, m, semilla)
	return m


static func campana(datos: Dictionary, m: MotorTurno, semilla: int) -> void:
	## Spots (la mitad, para las regiones), terreno en varias regiones, un debate y todas las decisiones que salgan, hasta que toque votar.
	var ca: Dictionary = datos["leyes"]["campana_activa"]
	var sp: Dictionary = ca["spot"]
	var i := 0
	while m.estado.etapa == "campana" and not m.estado.eleccion_pendiente(int(datos["leyes"]["hemiciclo"]["semanas_campana"])):
		m.mod.campana.grabar_spot(String(sp["aperturas"][i % sp["aperturas"].size()]["id"]), String(sp["mensajes"][(i + semilla) % sp["mensajes"].size()]["id"]), String(sp["cierres"][i % sp["cierres"].size()]["id"]), "regiones" if i % 2 else "")
		m.mod.campana.terreno(String(ca["terreno"][i % ca["terreno"].size()]["id"]), String(m.regiones.catalogo[(i * 5 + semilla) % m.regiones.catalogo.size()]["id"]))
		var p := m.mod.campana_dec.pendiente()
		if not p.is_empty():
			m.mod.campana_dec.decidir(String(p["id"]), (i + semilla) % 2)
		if i == 3:
			m.mod.campana_dec.al_debate(-1.5 if semilla % 2 else 2.0)
		i += 1
		m.terminar_turno()


func _init() -> void:
	_ir.call_deferred()


func _ir() -> void:
	var datos := Datos.cargar_todo()
	var tipos := {}
	for semilla in range(900, 906):
		var m := jugar(datos, semilla)
		var cd := m.mod.campana_dec
		var filas := BalanceCampana.filas(m)
		_check(filas.size() >= 8, "la campaña %d deja filas (%d)" % [semilla, filas.size()])
		_check(absf(BalanceCampana.total(m) - cd.nacional() - cd.equivalente_nacional()) < 0.02, "la suma es el total de la noche (%.3f contra %.3f)" % [BalanceCampana.total(m), cd.nacional() + cd.equivalente_nacional()])
		var ui := BalanceCampanaUI.crear(m)
		var por_sem := {}
		for f in filas:
			tipos[f["tipo"]] = true
			_check(f["tipo"] != "spot_regiones", "el spot para regiones es una sola fila")
			_check(ui.nombre(f).strip_edges() != "" and not ui.nombre(f).contains("{") and not ui.nombre(f).ends_with(": "), "cada fila tiene nombre (%s)" % str(f))
			if f["tipo"] in ["spot", "terreno"]:
				por_sem["%s%d" % [f["tipo"], f["sem"]]] = f["id"]
			if f["propia"] and not f["tipo"] in ["spot", "terreno", "debate"]:
				_check(f["titulo"] != "" and f["opcion"] != "", "la decisión dice su título y tu respuesta (%s)" % f["tipo"])
		for r: Dictionary in m.estado.registro_acciones:
			var clave := {"spot_campana": "spot", "terreno_campana": "terreno"}.get(r["tipo"], "") as String
			if clave != "":
				_check(por_sem.get("%s%d" % [clave, r["turno"]]) == r["detalle"].get("accion", r["detalle"].get("mensaje")), "la fila de la semana %d es la acción de esa semana" % r["turno"])
		var x := BalanceCampana.extremos(m)
		for f in filas:
			_check(not f["propia"] or (float(f["puntos"]) <= float(x["mejor"]["puntos"]) and float(f["puntos"]) >= float(x["peor"]["puntos"])), "la mejor y la peor lo son")
		_check(x["mejor"]["propia"] and x["peor"]["propia"] and x["mejor"] != x["peor"], "son dos cosas que decidiste")
		_ver(ui, x, filas)
		ui.free()
		if semilla == 900:
			var otra := Partida.reproducir(datos, JSON.parse_string(JSON.stringify(m.estado.exportar_guardado("x"))))
			var sin_debate := func(l: Array) -> String: return str(l.filter(func(f: Dictionary) -> bool: return f["tipo"] != "debate").map(func(f: Dictionary) -> Array: return [f["tipo"], f["sem"], f["id"], f["titulo"], f["opcion"]]))
			_check(otra != null and sin_debate.call(BalanceCampana.filas(otra)) == sin_debate.call(filas), "al cargar la partida, el mismo balance")  # el debate se puso a mano
			var antes := str(m.estado.extra)
			BalanceCampana.extremos(m)
			_check(str(m.estado.extra) == antes, "mirar no cambia nada")
		_segunda(datos, m, semilla, filas.size())
	for t in ["spot", "terreno", "debate", "entrevista"]:
		_check(tipos.has(t), "la prueba pasa por %s" % t)
	_check(_segundas > 0, "la prueba pasa por una segunda vuelta")
	_bordes(datos)
	print("PRUEBA DEL BALANCE DE CAMPAÑA SUPERADA" if _fallos == 0 else "PRUEBA DEL BALANCE DE CAMPAÑA: %d fallos" % _fallos)
	quit(1 if _fallos > 0 else 0)


func _segunda(datos: Dictionary, m: MotorTurno, semilla: int, antes: int) -> void:
	## La segunda vuelta sigue la misma cuenta; la campaña siguiente parte de cero.
	if bool(m.resolver_eleccion_presidencial()["balotaje"]):
		m.iniciar_turno()
		campana(datos, m, semilla)
		var filas := BalanceCampana.filas(m)
		_segundas += 1
		_check(filas.size() > antes, "la segunda vuelta suma filas (%d, antes %d)" % [filas.size(), antes])
		_check(absf(BalanceCampana.total(m) - m.mod.campana_dec.nacional() - m.mod.campana_dec.equivalente_nacional()) < 0.02, "y la suma sigue siendo el total")
		for f in filas:
			_check(not f["propia"] or f["tipo"] == "debate" or f["id"] != "" or f["titulo"] != "", "también tienen nombre (%s)" % str(f))
	m.cerrar()


func _textos(n: Node) -> String:
	var s := ""
	for l: Label in n.find_children("*", "Label", true, false):
		s += l.text + "\n"
	return s


func _ver(ui: BalanceCampanaUI, x: Dictionary, filas: Array) -> void:
	root.add_child(ui)
	for k: String in ["mejor", "peor"]:
		var carta: CartaMano = ui.find_child("CartaBalance_" + k, true, false)
		var t := _textos(carta)
		_check(t.contains(ui.nombre(x[k])) and t.contains(BalanceCampanaUI.puntos(float(x[k]["puntos"]))), "la carta «%s» dice lo suyo (%s)" % [k, t.replace("\n", " | ")])
	_check(_textos(ui).contains("Lo que más te costó") == (float(x["peor"]["puntos"]) < -0.004), "«te costó» solo si restó votos")
	var lista: Control = ui.find_child("ListaBalance", true, false)
	_check(not lista.visible, "la lista parte plegada")
	(ui.find_child("VerBalance", true, false) as Button).pressed.emit()
	_check(lista.visible and lista.get_child_count() == filas.size() + 1, "y al tocar aparece entera")
	(ui.find_child("Balance_mejor", true, false) as Button).pressed.emit()
	_check(not lista.visible, "tocar una carta también la abre y la cierra")
	root.remove_child(ui)


func _bordes(datos: Dictionary) -> void:
	var m := _partida(datos, 77)
	Bots.jugar_previa(m)
	_check(BalanceCampana.extremos(m).is_empty() and BalanceCampanaUI.crear(m) == null, "sin campaña no hay cartas")
	_check(BalanceCampanaUI.crear(null) == null, "ni sin partida")
	m.mod.campana_dec.al_debate(2.0)
	var x := BalanceCampana.extremos(m)
	_check(x.has("mejor") and not x.has("peor"), "con una sola cosa, una sola carta")
	var ui := BalanceCampanaUI.crear(m)
	_check(ui.find_child("Balance_peor", true, false) == null, "una carta en pantalla")
	ui.free()
	m.mod.campana_dec.al_debate(-3.0)
	x = BalanceCampana.extremos(m)
	_check(float(x["mejor"]["puntos"]) > 0.0 and float(x["peor"]["puntos"]) < 0.0, "un debate bueno y uno malo")
	Idioma.aplicar("en")
	ui = BalanceCampanaUI.crear(m)
	_check(_textos(ui).contains("What cost you the most"), "en inglés")
	ui.free()
	Idioma.aplicar("es")
