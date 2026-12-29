extends SceneTree
## Ternas de las Cortes de Apelaciones con nombre y consecuencias (registro de contenido perdido, entrada 27): cada terna trae tres
## nombres distintos que no se repiten en el gobierno; a quien nombras le llega un fallo unas semanas después, con efecto en su región;
## la terna, el reparo y el informe cuentan en los pendientes de «Congreso» y solo frenan la semana cuando es la última; la ventana de la
## ADP también avisa (antes nunca salía); el panel muestra a quién nombraste; la instantánea y el replay conservan los nombres.

var _fallos := 0


func _check(c: bool, msg: String) -> void:
	if not c:
		print("FALLO: ", msg)
		_fallos += 1


func _init() -> void:
	_correr.call_deferred()


func _abrir(m: MotorTurno, k: int) -> Dictionary:
	m.estado.turno_actual = int(InstitucionesNuevas.evento_def(m, "terna_apelaciones")["semanas"][k])
	m.mod.nom.amanecer()
	var l := m.mod.nom.pendientes().filter(func(e: Dictionary) -> bool: return String(e["id"]).contains("terna_apelaciones"))
	return {} if l.is_empty() else l[0]


func _reglas(datos: Dictionary) -> void:
	var salio := {}
	for semilla in range(8300, 8330):
		var m := AyudaV2.gobierno(datos, semilla)
		var ev := InstitucionesNuevas.evento_def(m, "terna_apelaciones")
		var vistos := {}
		for k in range(4):
			var t := _abrir(m, k)
			_check(not t.is_empty(), "%d: llega la terna %d" % [semilla, k])
			if t.is_empty():
				continue
			for n in InstitucionesNuevas.ternados(m, ev, int(m.mod.nom.leer()["nue"]["pend"]["k"])):
				_check(not vistos.has(n), "%d: %s no se repite en el gobierno" % [semilla, n])
				vistos[n] = true
				_check((t["opciones"] as Array).any(func(o: Dictionary) -> bool: return String(o["texto"]).begins_with(n + ":")), "la opción trae el nombre")
			var op := k % 3
			_check(bool(m.eventos.decidir(String(t["id"]), op)["ok"]), "se elige")
			var j: Dictionary = InstitucionesNuevas.jueces(m.mod.nom).back()
			_check(int(j["op"]) == op and not j.has("bien"), "queda anotado y todavía no falla")
			var antes := JSON.stringify(m.estado.indicadores) + JSON.stringify(m.estado.aprobacion_regional)
			m.estado.turno_actual = int(j["sem"]) - m.estado.dias_carrera / m.estado.dias_por_turno
			m.mod.nom.eventos_semana()
			m.mod.nom.amanecer()
			var titulo := String(ev["fallos"][op]["bien" if bool(j.get("bien", false)) else "mal"]["titulo"])
			_check(m.fx._motivos.keys().any(func(c: String) -> bool: return c.contains(titulo)) and m.fx.causa_en_curso == "", "el cambio queda con su motivo")
			_check(j.has("bien"), "a las %d semanas llega su fallo" % int(ev["fallo_semanas"]))
			_check(JSON.stringify(m.estado.indicadores) + JSON.stringify(m.estado.aprobacion_regional) != antes, "el fallo se siente")
			var avisos := m.mod.nom.eventos_semana().filter(func(e: Dictionary) -> bool: return String(e["id"]).begins_with("nom_fallo"))
			_check(avisos.size() == 1 and not String(avisos[0]["descripcion"]).contains("{"), "llega un aviso con el texto completo")
			m.mod.nom.amanecer()
			_check(m.mod.nom.eventos_semana().filter(func(e: Dictionary) -> bool: return String(e["id"]).begins_with("nom_fallo")).is_empty(), "falla una sola vez")
			salio["%d:%s" % [op, j["bien"]]] = true
	_check(salio.size() == 6, "los seis desenlaces salen (%s)" % str(salio.keys()))


func _pendientes(datos: Dictionary) -> void:
	var m := AyudaV2.gobierno(datos, 8301)
	var de_congreso := func() -> Array: return Pendientes.lista(m).filter(func(p: Dictionary) -> bool: return String(p["pestana"]) == "congreso")
	_check((de_congreso.call() as Array).is_empty(), "sin terna no hay pendiente en Congreso")
	var t := _abrir(m, 0)
	_check((de_congreso.call() as Array).size() == 1 and Pendientes.por_pestana(m, "congreso") == 1, "la terna cuenta en Congreso")
	_check(bool(de_congreso.call()[0]["puede_esperar"]) and not Pendientes.resumen(m).contains(String(t["titulo"])), "con plazo por delante no frena la semana")
	m.estado.turno_actual = int(t["vence"])
	_check(not bool(de_congreso.call()[0]["puede_esperar"]) and Pendientes.resumen(m).contains(String(t["titulo"])), "la última semana sí pide confirmar")
	m.estado.propuestas_abiertas.append({"id": "x"})
	m.estado.internos_actual = 1
	_check(Pendientes.resumen(m).contains(String(t["titulo"])), "lo que vence esta semana se nombra primero")
	m.estado.propuestas_abiertas.clear()
	var simple := Ajustes.leer("modo_simple")
	Ajustes.poner("modo_simple", true)
	_check((de_congreso.call() as Array).is_empty(), "«Modo simple» no pide lo que oculta")
	Ajustes.poner("modo_simple", simple)
	m.eventos.decidir(String(t["id"]), 0)
	_check((de_congreso.call() as Array).is_empty(), "respondida, deja de contar")
	var con_adp: Array[int] = []
	for w in range(1, 20):
		m.estado.turno_actual = w
		for p in Pendientes.lista(m):
			if String(p["texto"]).contains("ADP"):
				con_adp.append(w)
				_check(not String(p["texto"]).contains("1 semanas"), "sin «1 semanas»")
	_check(con_adp == [1, 11, 12, 13], "la ventana de la ADP avisa al empezar y las tres últimas semanas (%s)" % str(con_adp)) 


func _carrera(datos: Dictionary) -> void:
	## En tres gobiernos no vuelve ningún nombre.
	var ns: Array = datos["leyes"]["instituciones"]["nuevas"]["eventos"][0]["nombres"]
	var unicos := {}
	for n in ns:
		unicos[n] = true
	_check(unicos.size() == ns.size() and ns.size() >= 36, "36 nombres distintos")
	var m := AyudaV2.gobierno(datos, 8304)
	var vistos := {}
	for g in range(3):
		for k in range(4):
			var t := _abrir(m, k)
			m.eventos.decidir(String(t["id"]), k % 3)
			for n in InstitucionesNuevas.ternados(m, InstitucionesNuevas.evento_def(m, "terna_apelaciones"), int(InstitucionesNuevas.jueces(m.mod.nom).back()["k"])):
				_check(not vistos.has(n), "%s no vuelve en la carrera" % n)
				vistos[n] = true
		m.estado.dias_carrera += 208 * m.estado.dias_por_turno


func _panel(datos: Dictionary) -> void:
	for ancho in [390, 1280]:
		root.content_scale_size = Vector2i(ancho, 844 if ancho == 390 else 720)
		var m := AyudaV2.gobierno(datos, 8302)
		var t := _abrir(m, 0)
		var caja := Control.new()
		caja.custom_minimum_size.x = ancho - 32
		root.add_child(caja)
		var p := PanelDecisionesInst.crear(m, Callable(), func() -> void: pass)
		p.custom_minimum_size.x = ancho - 32
		caja.add_child(p)
		for _i in range(3):
			await process_frame
		var bs := p.find_children("*", "Button", true, false)
		_check(bs.size() == 3 and bs.all(func(b: Button) -> bool: return b.size.y >= Tema.TACTIL - 0.5 and b.get_global_rect().end.x <= ancho), "%d: tres botones que caben" % ancho)
		_check(p.find_child("JuecesNombrados", true, false) == null, "%d: sin nombrados no hay tarjeta" % ancho)
		m.eventos.decidir(String(t["id"]), 1)
		var p2 := PanelDecisionesInst.crear(m, Callable(), func() -> void: pass)
		_check(p2.find_child("JuecesNombrados", true, false) != null, "%d: muestra a quién nombraste" % ancho)
		p2.free()
		caja.free()


func _instantanea(datos: Dictionary) -> void:
	var m := AyudaV2.gobierno(datos, 8303)
	var t := _abrir(m, 1)
	m.eventos.decidir(String(t["id"]), 2)
	var e: Dictionary = Instantanea.leer(Instantanea.tomar(m, "h", "s"))["estado"]
	_check(JSON.stringify(e).contains("\"jueces\""), "la instantánea guarda a quién nombraste")


func _correr() -> void:
	Movimiento.forzado = 0
	var datos := Datos.cargar_todo()
	_reglas(datos)
	_pendientes(datos)
	_carrera(datos)
	await _panel(datos)
	_instantanea(datos)
	if _fallos == 0:
		print("test_terna_apelaciones OK")
	quit(1 if _fallos > 0 else 0)
