extends SceneTree
## r12 (dueño, 16-dic-2026: «las empresas del estado son practicamente puros numeros, sin profundidad y sin estetica»; §R12-EMP):
## cada empresa tiene identidad (emblema de la paleta, qué hace, regiones válidas); recortar puede abrir una huelga y la respuesta
## es una entrada reproducible con efectos legibles (caja, dotación); el plazo vencido aplica «ignorar»; expandir suma empleo en
## las regiones de la empresa; la gerencia de carrera baja el riesgo de huelga; la ficha muestra emblema, gerencia con rostro,
## candidatos, conflicto con tres respuestas e historia; los botones miden ≥ 44 px y el replay es idéntico.

var _fallos := 0


func _check(c: bool, msg: String) -> void:
	if not c:
		print("FALLO: ", msg)
		_fallos += 1


func _init() -> void:
	_correr.call_deferred()


func _cuadros(n: int) -> void:
	for i in range(n):
		await process_frame


func _datos(datos: Dictionary) -> void:
	var regiones := {}
	for r in datos["regiones"]:
		regiones[String(r["id"])] = true
	for e in datos["empresas_estado"]["empresas"]:
		var p := PerfilEmpresa.de(e)
		_check(String(p.get("icono", "")) in EmblemaEmpresa.ICONOS, "%s: ícono válido" % e["id"])
		_check(String(p.get("que_hace", "")).length() > 20 and String(p["que_hace"]).length() <= 260, "%s: «qué hace» en palabras simples (≤ 260)" % e["id"])
		_check(EmblemaEmpresa.color_de(String(p["color"])) != Color(), "%s: color de la paleta" % e["id"])
		_check(e.has("regiones"), "%s: trae regiones" % e["id"])
		for r in e.get("regiones", []):
			_check(regiones.has(String(r)), "%s: región «%s» existe" % [e["id"], r])
	var g := PerfilEmpresa.gerente("codelco", "tecnico")
	_check(String(g["nombre"]) != "" and g == PerfilEmpresa.gerente("codelco", "tecnico"), "la gerencia ficticia es determinista")


func _gobierno(datos: Dictionary) -> MotorTurno:
	var resp: Array[Dictionary] = []
	for pr in datos["ideologia"]["preguntas"]:
		resp.append(pr["opciones"][1])
	var rng := RandomNumberGenerator.new()
	var m: MotorTurno = null
	for sd in range(5652, 5670):
		rng.seed = sd
		m = Partida.crear(datos, sd, GeneradorPartido.construir_partido("Emp", "EMP", "metropolitana", resp, datos["ideologia"]))
		for _s in range(int(datos["leyes"]["hemiciclo"]["semanas_campana"])):
			Bots.jugar_turno(m, "codicioso", rng)
			m.terminar_turno()
		if Bots.elegir(m, datos, "codicioso", rng) and m.estado.etapa == "gobierno":
			break
	return m


func _correr() -> void:
	Movimiento.forzado = 0
	Tutorial.ruta = "user://preferencias_empresas_profundidad.json"
	Tutorial.marcar_visto()
	var datos := Datos.cargar_todo()
	_datos(datos)
	var m := _gobierno(datos)
	_check(m.estado.etapa == "gobierno", "un bot llega al gobierno")
	var me: MotorEmpresas = m.mod.empresas
	m.estado.indicadores["fiscal"] = maxf(m.estado.ind("fiscal"), 40.0)
	# Empleo regional: expandir Codelco sube más en Antofagasta (opera ahí) que en Aysén (no opera).
	var ar: Dictionary = m.estado.aprobacion_regional
	var antes_a := float(ar.get("antofagasta", 0.0))
	var antes_y := float(ar.get("aysen", 0.0))
	_check(bool(me.actuar("expandir", "codelco")["ok"]), "Codelco se expande")
	ar = m.estado.aprobacion_regional
	_check(float(ar["antofagasta"]) - antes_a > float(ar["aysen"]) - antes_y + 0.01, "expandir suma empleo en las regiones de la empresa")
	# Huelga: recortar en todas las de control total abre al menos una huelga (azar sembrado, prob 35 %).
	var con_huelga := ""
	for e in me.empresas():
		if String(e["control"]) == "total" and String(e["id"]) != "codelco" and bool(me.actuar("dotacion", String(e["id"]), "menos")["ok"]) and con_huelga == "" and not me.epi.de(String(e["id"])).is_empty():
			con_huelga = String(e["id"])
	_check(con_huelga != "", "algún recorte termina en huelga")
	_check(me.epi.abiertos().size() >= 1, "la huelga queda abierta como conflicto")
	# La ficha: emblema, qué hace, gerencia con rostro, candidatos y el conflicto con tres respuestas.
	root.content_scale_size = Vector2i(390, 844)
	var pe := PantallaEmpresas.crear(m)
	root.add_child(pe)
	await _cuadros(3)
	_check(pe.find_child("ConflictoAbierto", true, false) != null, "la lista marca la empresa con conflicto")
	_check(pe.find_child("Emblema", true, false) != null, "cada fila tiene emblema")
	if con_huelga != "":
		var f := PantallaEmpresas.ficha(m, me.buscar(con_huelga))
		pe.add_child(f)
		await _cuadros(3)
		_check(f.find_child("Emblema", true, false) != null and f.find_child("QueHace", true, false) != null, "la ficha trae emblema y «qué hace»")
		_check(f.find_child("Gerencia", true, false) != null and not f.find_children("*", "PersonajePixel", true, false).is_empty(), "la gerencia tiene rostro")
		_check(f.find_child("Accion_nombrar_carrera", true, false) != null, "hay candidata o candidato de carrera")
		_check(f.find_child("Accion_episodio_negociar", true, false) != null and f.find_child("Accion_episodio_mantener", true, false) != null, "el conflicto ofrece respuestas")
		for b in f.find_children("*", "BaseButton", true, false):
			var r := (b as Control).get_global_rect()
			_check(r.size.x >= Tema.TACTIL - 0.5 and r.size.y >= Tema.TACTIL - 0.5, "botón «%s» mide ≥ 44 px (%s)" % [String(b.get("text")), r.size])
			_check(r.end.x <= 390.5, "botón «%s» cabe a lo ancho" % String(b.get("text")))
		var caja0 := m.estado.ind("fiscal")
		var dot0 := float(me.estado_de(con_huelga)["dot"])
		(f.find_child("Accion_episodio_negociar", true, false) as Button).pressed.emit()
		await _cuadros(3)
		var f2 := pe.find_child("FichaEmpresa", true, false) as Control
		_check(f2 != null and f2.find_child("AvisoEmpresa", true, false) != null, "responder rehace la ficha con el resultado")
		_check(me.epi.de(con_huelga).is_empty(), "negociar cierra el conflicto")
		_check(m.estado.ind("fiscal") < caja0 and float(me.estado_de(con_huelga)["dot"]) > dot0, "negociar cuesta caja y reintegra personal")
		_check(not bool(me.actuar("episodio", con_huelga, "negociar")["ok"]), "un conflicto cerrado no se responde dos veces")
		_check(f2 != null and (f2.find_child("HistoriaEmpresa", true, false) as Control).get_child_count() >= 3, "la historia muestra los hechos de la empresa")
	pe.queue_free()
	await _cuadros(2)
	# Gerencia de carrera: menos huelgas en los números.
	var efe := PerfilEmpresa.efecto_gerente(m, "carrera")
	_check(efe.any(func(x: Array) -> bool: return String(x[0]).contains("Huelgas")), "la gerencia de carrera muestra menos huelgas")
	m.terminar_turno()
	_check(bool(me.actuar("nombrar", "enap", "carrera")["ok"]), "se nombra una gerencia de carrera")
	# Plazo: los conflictos que quedan se aplican solos como «ignorar».
	var n_abiertos := me.epi.abiertos().size()
	for _s in range(int(datos["leyes"]["empresas_estado"]["episodios"]["plazo_semanas"]) + 1):
		m.terminar_turno()
	_check(me.epi.abiertos().is_empty(), "vencido el plazo no quedan conflictos abiertos (%d antes)" % n_abiertos)
	# Replay idéntico (expansión, recortes, respuesta, nombramiento y conflictos vencidos).
	var g: Dictionary = JSON.parse_string(JSON.stringify(m.estado.exportar_guardado(Datos.huella(datos))))
	var rep := Partida.reproducir(datos, g)
	_check(rep != null and rep.estado.calcular_huella() == m.estado.calcular_huella(), "el replay con conflictos de empresas es idéntico")
	if _fallos == 0:
		print("PRUEBA DE PROFUNDIDAD DE EMPRESAS SUPERADA")
	quit(1 if _fallos > 0 else 0)
