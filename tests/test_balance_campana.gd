extends SceneTree
## Balance de la campaña (sim/balance_campana.gd, BalanceCampanaUI). Se juega anotando cuánto se movió la huella con cada acción, y se compara fila a
## fila: acción, semana, región, respuesta, si salió mal y puntos; también en segunda vuelta y en la segunda campaña de la misma partida. Después, las
## cartas y la lista: dicen esas cifras, «te dio» solo si sumó y «te costó» solo si restó, y salen en la noche de la elección.

var _fallos := 0
var _segundas := 0
var _res := {}
var _vistos := {}
const DIBUJOS := {"spot": "spot", "entrevista": "entrevista", "mazo": "decision", "debate": "debate", "partido": "cabildo", "apoyos": "alianza", "alcalde": "alianza", "incidente": "caravana", "maquinaria": "acto", "oposicion": "debate"}  # y el terreno, el de su acción
var _esp: Array = []  # lo que se hizo, en orden: {tipo, sem, id, titulo, opcion, region, puntos, mal}


func _check(c: bool, msg: String) -> void:
	if not c:
		_fallos += 1
		print("FALLO BALANCE DE CAMPAÑA: ", msg)


static func partida(datos: Dictionary, semilla: int) -> MotorTurno:
	var resp: Array[Dictionary] = []
	for p in datos["ideologia"]["preguntas"]:
		resp.append(p["opciones"][semilla % 3])
	if semilla % 2:
		return Partida.crear(datos, semilla, GeneradorPartido.construir_partido_afiliado("existente", datos["coalicion"][0], "Prueba", "PRB", "metropolitana", resp, datos["ideologia"], datos["leyes"]["afiliacion"]))
	return Partida.crear(datos, semilla, GeneradorPartido.construir_partido("Prueba", "PRB", "metropolitana", resp, datos["ideologia"]))


static func jugar(datos: Dictionary, semilla: int) -> MotorTurno:
	## Una campaña con de todo hasta el día de la elección (también la usan las capturas).
	var m := partida(datos, semilla)
	Bots.jugar_previa(m)
	campana(datos, m, semilla, [])
	return m


static func campana(datos: Dictionary, m: MotorTurno, semilla: int, esp: Array) -> void:
	## Spots (la mitad, para las regiones), terreno por todo el país, los debates y todas las decisiones que salgan, hasta que toque votar. Deja en `esp`
	## lo que se hizo y cuánto movió.
	var ca: Dictionary = datos["leyes"]["campana_activa"]
	var sp: Dictionary = ca["spot"]
	var cd := m.mod.campana_dec
	var i := semilla
	while m.estado.etapa == "campana" and not m.estado.eleccion_pendiente(int(datos["leyes"]["hemiciclo"]["semanas_campana"])):
		var w := m.estado.turno_actual
		var a := BalanceCampana.total(m)
		var msj := String(sp["mensajes"][i % sp["mensajes"].size()]["id"])
		var r := m.mod.campana.grabar_spot(String(sp["aperturas"][i % sp["aperturas"].size()]["id"]), msj, String(sp["cierres"][i % sp["cierres"].size()]["id"]), "regiones" if i % 2 else "")
		if bool(r["ok"]):
			esp.append({"tipo": "spot", "sem": w, "id": msj, "mal": r["salio_mal"], "puntos": BalanceCampana.total(m) - a})
		a = BalanceCampana.total(m)
		var ac: Dictionary = ca["terreno"][(i * 5 + 1) % ca["terreno"].size()]
		var reg := String(m.regiones.catalogo[(i * 5) % m.regiones.catalogo.size()]["id"])
		r = m.mod.campana.terreno(String(ac["id"]), reg)
		if bool(r["ok"]):
			esp.append({"tipo": "terreno", "sem": w, "id": ac["id"], "mal": r["salio_mal_terreno"], "region": reg if bool(ac["regional"]) else "", "puntos": BalanceCampana.total(m) - a})
		a = BalanceCampana.total(m)
		var p := cd.pendiente()
		for ev in m.ultimos_eventos:
			if not p.is_empty() and String(ev["id"]) == String(p["id"]):
				var k: int = i % (ev["opciones"] as Array).size()
				var x := {"tipo": p["tipo"], "sem": w, "titulo": ev["titulo"], "opcion": ev["opciones"][k]["texto"], "region": p["region"]}
				m.eventos.decidir(String(p["id"]), k)
				esp.append(x.merged({"puntos": BalanceCampana.total(m) - a}))
				break
		a = BalanceCampana.total(m)
		if not m.mod.debate.pendiente().is_empty() and semilla % 3 != 2:  # si no, la silla vacía
			var tonos: Array = m.mod.debate.cfg()["tonos"]
			while not m.mod.debate.pendiente().is_empty() and semilla % 3 == 0:
				m.mod.debate.responder(String(tonos[i % tonos.size()]["id"]))
			m.mod.debate.rechazar()
			esp.append({"tipo": "debate", "sem": w, "id": String(m.estado.registro_acciones.filter(func(y: Dictionary) -> bool: return y["tipo"] == "debate")[-1]["detalle"]["resultado"]), "puntos": BalanceCampana.total(m) - a})
		i += 1
		var n := cd.historial().size()
		m.terminar_turno()
		solas(m, esp, n)


static func solas(m: MotorTurno, esp: Array, n: int) -> void:
	## Lo que se sumó sin que hicieras nada: la maquinaria, lo que dejó la oposición o la silla vacía.
	if m.estado.etapa == "campana":
		for h: Dictionary in m.mod.campana_dec.historial().slice(n):
			esp.append({"tipo": h["fuente"], "sem": h["sem"], "puntos": h["nac"]})


func _init() -> void:
	_ir.call_deferred()


func _ir() -> void:
	var datos := Datos.cargar_todo()
	var campanas := 0
	for semilla in range(900, 906):
		var m := partida(datos, semilla)
		Bots.jugar_previa(m)
		for vez in range(2 if semilla < 903 else 1):
			_esp = []
			solas(m, _esp, 0)
			campana(datos, m, semilla + vez, _esp)
			campanas += 1
			_comparar(m, "campaña %d-%d" % [semilla, vez])
			_ver(m)
			if semilla == 900:
				_guardado(datos, m)
			var res := m.resolver_eleccion_presidencial()
			if bool(res["balotaje"]):
				var n := m.mod.campana_dec.historial().size()
				m.iniciar_turno()
				solas(m, _esp, n)
				campana(datos, m, semilla + vez + 1, _esp)
				_vistos["segunda"] = true
				_comparar(m, "segunda vuelta %d-%d" % [semilla, vez])
				res = m.resolver_eleccion_presidencial()
			if vez > 0 or semilla >= 903:
				break
			_a_la_siguiente(m, res)
			if m.estado.etapa != "campana":  # perdió la interna una y otra vez: no volvió a competir
				break
			_segundas += 1
		m.cerrar()
	_check(_segundas >= 2, "al menos dos partidas llegan a otra campaña (%d de %d)" % [_segundas, campanas])
	for t in ["spot", "spot_mal", "terreno", "terreno_mal", "debate", "ganado", "rechazo", "silla_vacia", "entrevista", "mazo", "maquinaria", "segunda"]:
		_check(_vistos.has(t), "la prueba pasa por «%s»" % t)
	_bordes(datos)
	await _en_la_noche(datos)
	print("PRUEBA DEL BALANCE DE CAMPAÑA SUPERADA" if _fallos == 0 else "PRUEBA DEL BALANCE DE CAMPAÑA: %d fallos" % _fallos)
	quit(1 if _fallos > 0 else 0)


func _a_la_siguiente(m: MotorTurno, res: Dictionary) -> void:
	## Pasa el gobierno o la oposición sin jugar, hasta la campaña que sigue.
	if bool(res["electo"]):
		m.iniciar_turno()
	for _s in range(700):
		if m.estado.etapa == "campana":
			return
		if m.estado.etapa in ["fin_mandato", "crisis", "derrota_electoral"]:
			m.continuar_carrera()
			m.iniciar_turno()
		elif m.estado.etapa == "previa":
			Bots.jugar_previa(m)
		else:
			m.terminar_turno()


func _comparar(m: MotorTurno, donde: String) -> void:
	var filas := BalanceCampana.filas(m)
	_check(filas.size() == _esp.size(), "%s: una fila por cada cosa (%d de %d)" % [donde, filas.size(), _esp.size()])
	var suma := 0.0
	for i in range(mini(filas.size(), _esp.size())):
		var f := filas[i]
		var e: Dictionary = _esp[i]
		suma += float(f["puntos"])
		_vistos[f["tipo"]] = true
		_vistos[f["id"]] = true
		if bool(f["mal"]):
			_vistos[f["tipo"] + "_mal"] = true
		for k: String in ["tipo", "sem", "id", "titulo", "opcion", "region", "mal"]:
			_check(not e.has(k) or f[k] == e[k], "%s, fila %d: «%s» es %s y se jugó %s" % [donde, i, k, f[k], e.get(k)])
		_check(absf(float(f["puntos"]) - float(e["puntos"])) < 0.03, "%s, fila %d: dice %.3f y movió %.3f" % [donde, i, f["puntos"], e["puntos"]])
		_check(f["propia"] == not f["tipo"] in ["maquinaria", "oposicion"], "%s: «%s» es tuya o no" % [donde, f["tipo"]])
		if f["region"] != "":
			_check(absf(float(f["en_region"]) * float(m.regiones.pesos[f["region"]]) - float(f["puntos"])) < 0.03 or f["tipo"] == "mazo", "%s: lo de su región pesa según su gente" % donde)
			_check(f["tope"] or f["opcion"] != "" or absf(float(f["en_region"])) > 0.0, "%s: y se dice cuánto fue" % donde)
	_check(absf(BalanceCampana.total(m) - suma) < 0.05, "%s: la suma de las filas es el total (%.3f contra %.3f)" % [donde, suma, BalanceCampana.total(m)])


func _textos(n: Node) -> String:
	var s := ""
	for l: Label in n.find_children("*", "Label", true, false):
		s += l.text + "\n"
	return s


static func _dice(t: String, que: String) -> bool:
	return que == "" or t.contains(que)


func _ver(m: MotorTurno) -> void:
	var filas := BalanceCampana.filas(m)
	var x := BalanceCampana.extremos(m)
	_check(x.has("mejor") and x.has("peor"), "hay mejor y peor (%s, etapa %s, ciclo %d, %d filas)" % [x.keys(), m.estado.etapa, m.estado.ciclo, filas.size()])
	if x.size() < 2:
		return
	for f in filas:
		_check(not f["propia"] or (float(f["puntos"]) <= float(x["mejor"]["puntos"]) and float(f["puntos"]) >= float(x["peor"]["puntos"])), "la mejor y la peor lo son")
	_check(x["mejor"]["propia"] and x["peor"]["propia"], "son cosas que decidiste")
	var ui := BalanceCampanaUI.crear(m)
	root.add_child(ui)
	for k: String in ["mejor", "peor"]:
		var t := _textos(ui.find_child("CartaBalance_" + k, true, false))
		_check(t.contains(ui.nombre(x[k])) and t.contains(BalanceCampanaUI.puntos(float(x[k]["puntos"]))) and _dice(t, String(x[k]["opcion"])), "la carta «%s» dice lo suyo (%s)" % [k, t.replace("\n", " | ")])
		_check(t.contains("Salió mal") == bool(x[k]["mal"]), "y si salió mal")
	var resta := float(x["peor"]["puntos"]) < -0.005
	_check(_textos(ui).contains("Lo que más te costó") == resta and _textos(ui).contains("Lo que menos te dio") != resta, "«te costó» solo si restó votos")
	for f in filas:
		_check(ArteCampana.motivo(f) == String(DIBUJOS.get(f["tipo"], f["id"])), "el dibujo de «%s» es el suyo (%s)" % [f["tipo"], ArteCampana.motivo(f)])
	var lista: Control = ui.find_child("ListaBalance", true, false)
	var ver: Button = ui.find_child("VerBalance", true, false)
	_check(not lista.visible, "la lista parte plegada")
	ver.pressed.emit()
	_check(lista.visible and ver.text == "Ocultar la lista", "al tocar aparece y el botón ofrece ocultarla")
	for i in range(filas.size()):
		var f := filas[i]
		var t := _textos(lista.get_child(i))
		_check(ui.nombre(f).strip_edges() != "" and not ui.nombre(f).contains("{") and not ui.nombre(f).begins_with(" ") and not ui.nombre(f).ends_with(": "), "cada fila tiene nombre (%s)" % str(f))
		_check(t.contains(ui.nombre(f)) and _dice(t, String(f["opcion"])) and t.contains("Salió mal") == bool(f["mal"]), "la línea dice qué hiciste (%s)" % t)
		_check(t.contains("−") == (float(f["puntos"]) < -0.005) or t.contains(Tema.dec_signo(float(f["puntos"]))), "y su signo (%s contra %.3f)" % [t, f["puntos"]])
	_check(_textos(ui.find_child("TotalBalance", true, false)).contains(Tema.dec_signo(BalanceCampana.total(m))), "la última línea es el total")
	(ui.find_child("Balance_mejor", true, false) as Button).pressed.emit()
	_check(not lista.visible, "tocar una carta también la abre y la cierra")
	root.remove_child(ui)
	ui.free()


func _guardado(datos: Dictionary, m: MotorTurno) -> void:
	var antes := m.estado.calcular_huella()
	var filas := str(BalanceCampana.filas(m))
	BalanceCampana.extremos(m)
	_check(m.estado.calcular_huella() == antes, "mirar no cambia nada")
	var otra := Partida.reproducir(datos, JSON.parse_string(JSON.stringify(m.estado.exportar_guardado("x"))))
	_check(otra != null and str(BalanceCampana.filas(otra)) == filas, "al cargar la partida, el mismo balance")
	otra.cerrar()


func _bordes(datos: Dictionary) -> void:
	var m := partida(datos, 78)
	Bots.jugar_previa(m)
	_check(BalanceCampana.extremos(m).is_empty() and BalanceCampanaUI.crear(m) == null, "sin campaña no hay cartas")
	_check(BalanceCampanaUI.crear(null) == null, "ni sin partida")
	m.mod.campana_dec.al_debate(-1.0)
	var ui := BalanceCampanaUI.crear(m)
	_check(ui.find_child("Balance_mejor", true, false) == null and _textos(ui).contains("Lo que más te costó") and not _textos(ui).contains("Lo que más te dio"), "si solo restó, no dice que te dio")
	ui.free()
	m.mod.campana_dec.al_debate(3.0)
	var x := BalanceCampana.extremos(m)
	_check(float(x["mejor"]["puntos"]) > 0.0 and float(x["peor"]["puntos"]) < 0.0, "un debate bueno y uno malo")
	Idioma.aplicar("en")
	ui = BalanceCampanaUI.crear(m)
	_check(_textos(ui).contains("What cost you the most") and _textos(ui).contains("Your campaign's total"), "en inglés")
	ui.free()
	Idioma.aplicar("es")
	m.mod.campana_dec.sumar("spot", 50.0)
	_check(BalanceCampana.filas(m)[-1]["tope"] and not BalanceCampana.filas(m)[0]["tope"], "avisa cuál llegó al tope")
	m.cerrar()
	m = partida(datos, 80)
	Bots.jugar_previa(m)
	m.mod.campana_dec.al_debate(2.0)
	x = BalanceCampana.extremos(m)
	_check(x.has("mejor") and not x.has("peor"), "con una sola cosa que sumó, una sola carta")
	m.mod.campana_dec.al_debate(1.0)
	m.mod.campana_dec.sumar("maquinaria", 3.0)
	_check(BalanceCampana.extremos(m)["mejor"]["tipo"] == "debate", "la maquinaria no compite por las cartas")
	ui = BalanceCampanaUI.crear(m)
	_check(_textos(ui).contains("Lo que menos te dio") and not _textos(ui).contains("Lo que más te costó"), "si nada restó, no dice que te costó")
	ui.free()
	m.cerrar()


func _en_la_noche(datos: Dictionary) -> void:
	## La pantalla de la elección lo trae, deslizando el dedo encima se mueve y al abrir la lista queda a la vista.
	var m := jugar(datos, 903)
	var reg: Dictionary = m.estado.aprobacion_regional.duplicate()
	_res = m.resolver_eleccion_presidencial()
	for tam: Vector2i in [Vector2i(360, 640), Vector2i(1280, 720)]:
		await _noche(m, reg, tam)
	m.cerrar()


func _noche(m: MotorTurno, reg: Dictionary, tam: Vector2i) -> void:
	Disposicion.escritorio = tam.x > 700
	root.content_scale_size = tam
	root.size = tam
	var q := PantallaEleccion.crear(m, m.regiones.catalogo, reg, _res, func() -> void: pass)
	root.add_child(q)
	for i in range(4):
		await process_frame
	var b: Control = q.find_child("BalanceCampana", true, false)
	_check(b != null, "la noche de la elección trae el balance")
	var n: Node = b
	while not n is ScrollContainer:
		if n is Control and (n as Control).mouse_filter == Control.MOUSE_FILTER_STOP:
			_check(false, "«%s» no deja deslizar" % n.name)
		n = n.get_parent()
	for nombre in ["Balance_mejor", "Balance_peor", "CartaBalance_mejor", "CartaBalance_peor", "VerDetalle"]:
		_check((q.find_child(nombre, true, false) as Control).mouse_filter != Control.MOUSE_FILTER_STOP, "«%s» no deja deslizar" % nombre)
	var ma: Control = q.find_child("CartaBalance_mejor", true, false)
	var pe: Control = q.find_child("CartaBalance_peor", true, false)
	_check(is_equal_approx(ma.global_position.y, pe.global_position.y) and is_equal_approx(ma.size.y, pe.size.y), "las dos cartas quedan parejas")
	var ver: Button = q.find_child("VerBalance", true, false)
	var arriba: Node = ver.get_parent()
	while arriba != null and not arriba is ScrollContainer:
		arriba = arriba.get_parent()
	_check(arriba != null, "a %d px la tarjeta se puede desplazar" % tam.x)
	_check(Disposicion.activa() == (tam.x > 700), "a %d px va la disposición que toca" % tam.x)
	_check(ver.mouse_filter == Control.MOUSE_FILTER_PASS, "ni el botón frena el dedo")
	ver.pressed.emit()
	for i in range(5):
		await process_frame
	var alto: float = (n as Control).get_global_rect().end.y - (q.find_child("ListaBalance", true, false) as Control).global_position.y
	_check(alto > 60.0, "la lista abierta queda a la vista en una pantalla baja (%.0f px)" % alto)
	q.free()
	Disposicion.escritorio = false
