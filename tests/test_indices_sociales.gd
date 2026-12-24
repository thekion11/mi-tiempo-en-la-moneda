extends SceneTree
## Índices sociales y apartado «Indicadores» (docs/INDICES_SOCIALES.md; dueño, 23-dic-2026: «nos faltan índices sociales en el juego, un
## apartado solo de los indicadores generales»). Comprueba: cada índice parte de su cifra oficial con fuente y fecha, y su ficha cumple el
## contrato con el informe del legado (estado.extra["indices_sociales"], nombre, unidad, mejor y area); mirar en campaña no escribe nada;
## en el gobierno se mueven con rezago y sin azar (dos partidas iguales y el replay dan lo mismo); una carta empuja su índice semanas después;
## efectos_carta da {"ind", "delta"}; el resumen del mandato trae inicio, fin y cambio; un gobierno de época no los calcula ni los muestra;
## y el apartado se arma a 390 px y en horizontal con toques de 44 px y su ficha se abre y se cierra.

const SEMILLA := 31

var _fallos := 0


func _check(c: bool, msg: String) -> void:
	if not c:
		_fallos += 1
		print("FALLO INDICES SOCIALES: ", msg)


func _init() -> void:
	_correr.call_deferred()


func _partido(datos: Dictionary, esc: Variant = null) -> Dictionary:
	var resp: Array[Dictionary] = []
	for p in datos["ideologia"]["preguntas"]:
		resp.append(p["opciones"][1])
	var partido := GeneradorPartido.construir_partido("Partido Prueba", "PRU", "metropolitana", resp, datos["ideologia"])
	if esc != null:
		partido["previa"] = true
		partido["semana_partido"] = true
		partido["escenario"] = esc
	return partido


func _hasta_gobierno(datos: Dictionary, semilla: int) -> MotorTurno:
	## Campaña jugada por un bot codicioso hasta el gobierno; null si pierde. En la campaña se mira el apartado y no debe escribir nada.
	var rng := RandomNumberGenerator.new()
	rng.seed = semilla
	var m := Partida.crear(datos, semilla, _partido(datos))
	Bots.jugar_previa(m)
	for _s in range(int(datos["leyes"]["hemiciclo"]["semanas_campana"])):
		Bots.jugar_turno(m, "codicioso", rng)
		m.terminar_turno()
	var h := m.estado.calcular_huella()
	var r := m.mod.indices.resumen_mandato()
	m.mod.indices.foto()
	IndicesVista.secciones(m)
	_check(not r.is_empty() and not m.estado.extra.has(MotorIndices.CLAVE) and not m.estado.extra.has(MotorIndices.CLAVE_VALORES), "mirar en campaña no escribe en la partida")
	_check(m.estado.calcular_huella() == h, "mirar en campaña no cambia la huella")
	return m if Bots.elegir(m, datos, "codicioso", rng) else null


func _jugar(m: MotorTurno, semanas: int, semilla: int) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = semilla * 7 + 3
	for _s in range(semanas):
		if m.estado.etapa != "gobierno":
			return
		Bots.jugar_turno(m, "experto", rng)
		m.terminar_turno()


func _datos_y_fuentes(datos: Dictionary) -> void:
	var cfg: Dictionary = datos["leyes"]["indices_sociales"]
	var reales: Dictionary = FuenteIndicador.datos()["indicadores"]
	var ids: Array = []
	for ind in cfg["indices"]:
		var id := String(ind["id"])
		ids.append(id)
		var x: Dictionary = reales.get(id, {})
		_check(not x.is_empty(), "%s: tiene cifra real" % id)
		var f := FuenteIndicador.fuente(String(x.get("fuente", "")))
		_check(not f.is_empty() and not bool(f.get("es_ilustrativa", true)) and String(f.get("fecha_corte", "")).begins_with("20"), "%s: fuente oficial con fecha" % id)
		_check(String(x.get("nombre", "")) == String(ind["nombre"]) and String(x.get("unidad", "")) == String(ind["unidad"]), "%s: nombre y unidad del contrato" % id)
		_check(String(x.get("mejor", "")) == ("alto" if bool(ind["bueno_si_sube"]) else "bajo") and String(x.get("area", "")) in ["social", "cultural", "economico"], "%s: mejor y area del contrato" % id)
	_check(ids.size() >= 6 and ids.size() <= 10, "entre 6 y 10 índices (%d)" % ids.size())
	_check(reales.values().any(func(x: Dictionary) -> bool: return String(x.get("area", "")) == "cultural"), "al menos uno cultural")
	var esperado := {"pobreza_multi": 17.7, "gini": 0.488, "informalidad": 26.4, "deficit_habitacional": 491.804, "victimizacion": 37.7, "inseguridad": 82.9,
			"confianza_gobierno": 17.0, "participacion_cultural": 75.4, "actividad_fisica": 44.9, "gasto_id": 0.38}  # los dos últimos: docs/VITRINA.md
	for ind in cfg["indices"]:
		_check(is_equal_approx(float(ind["inicial"]), float(esperado.get(String(ind["id"]), -1.0))), "%s: parte de la cifra oficial verificada" % ind["id"])


func _gobierno(datos: Dictionary) -> MotorTurno:
	var m := _hasta_gobierno(datos, SEMILLA)
	_check(m != null, "el bot llega al gobierno")
	if m == null:
		return null
	var mi := m.mod.indices
	_check(mi.activo() and not mi.epoca(), "una partida de hoy calcula los índices")
	var v0: Dictionary = m.estado.extra.get(MotorIndices.CLAVE_VALORES, {}).duplicate()
	_check(v0.size() == mi.ids().size(), "estado.extra[\"indices_sociales\"] con todos los ids al asumir")
	var ini: Dictionary = m.estado.extra[MotorIndices.CLAVE]["inicio"]["v"]
	for id in mi.ids():
		_check(is_equal_approx(float(ini.get(id, -1.0)), float(mi._def(id)["inicial"])), "%s: al asumir vale su cifra oficial" % id)
	_check(int(mi.resumen_mandato()["semanas"]) <= 1, "al asumir el resumen parte de cero")
	_jugar(m, 60, SEMILLA)
	var v: Dictionary = m.estado.extra[MotorIndices.CLAVE_VALORES]
	var movidos := 0
	for id in mi.ids():
		var d := mi._def(id)
		_check(float(v[id]) >= float(d["min"]) and float(v[id]) <= float(d["max"]), "%s: dentro de sus límites" % id)
		movidos += 1 if absf(float(v[id]) - float(v0[id])) > 1e-6 else 0
	_check(movidos >= mi.ids().size() - 1, "en 60 semanas se mueven casi todos (%d de %d)" % [movidos, mi.ids().size()])
	_check((m.estado.extra[MotorIndices.CLAVE]["serie"] as Array).size() >= 6, "la serie del mandato guarda un punto cada semanas_serie")
	var r := mi.resumen_mandato()
	var ids_r: Array = (r["filas"] as Array).map(func(f: Dictionary) -> String: return String(f["id"]))
	_check(ids_r.size() == IndicesVista.visibles(m).size() and mi.ids().all(func(id: String) -> bool: return ids_r.has(id)), "el resumen trae todos los indicadores visibles")
	_check(int(r["semanas"]) >= 55, "el resumen cuenta las semanas del mandato (%d)" % int(r["semanas"]))
	for f in r["filas"]:
		var dec := int(f["decimales"])
		_check(is_equal_approx(float(f["cambio"]), snappedf(float(f["fin"]), pow(10.0, -dec)) - snappedf(float(f["inicio"]), pow(10.0, -dec))), "%s: cambio = fin - inicio" % f["id"])
		var bueno: bool = (float(f["cambio"]) > 0.0) == bool(f["bueno_si_sube"])
		_check(int(f["mejora"]) == 0 or (int(f["mejora"]) == 1) == bueno, "%s: mejora con el signo correcto" % f["id"])
	for id in mi.ids():
		_check(IndicesVista.serie(m, id).size() >= 6 and IndicesVista.serie(m, id)[0].x == 0.0, "%s: serie desde el inicio del mandato" % id)
	_check(IndicesVista.serie(m, "desempleo").size() >= 3, "la economía usa su serie trimestral")
	return m


func _determinismo(datos: Dictionary, m: MotorTurno) -> void:
	var m2 := _hasta_gobierno(datos, SEMILLA)
	_jugar(m2, 60, SEMILLA)
	_check(JSON.stringify(m2.estado.extra.get(MotorIndices.CLAVE_VALORES)) == JSON.stringify(m.estado.extra.get(MotorIndices.CLAVE_VALORES)), "misma semilla y mismas jugadas: mismos índices")
	var g: Dictionary = JSON.parse_string(JSON.stringify(m.estado.exportar_guardado(Datos.huella(datos))))
	var rep := Partida.reproducir(datos, g)
	_check(rep != null and rep.estado.calcular_huella() == m.estado.calcular_huella(), "el replay da la misma partida")
	_check(rep != null and JSON.stringify(rep.estado.extra.get(MotorIndices.CLAVE_VALORES)) == JSON.stringify(m.estado.extra.get(MotorIndices.CLAVE_VALORES)), "el replay da los mismos índices")


func _impulso(datos: Dictionary) -> void:
	## Una carta de vivienda baja el déficit, pero recién tras su rezago; y efectos_carta lo dice con el formato del contrato.
	var a := _hasta_gobierno(datos, SEMILLA)
	var b := _hasta_gobierno(datos, SEMILLA)
	var rez := int(a.mod.indices._def("deficit_habitacional")["rezago"])
	for _i in range(5):
		b.mod.indices.carta_jugada("vivienda", 1.0, true)
	for s in range(rez + 12):
		a.mod.indices.amanecer()
		b.mod.indices.amanecer()
		var da := a.mod.indices.valor("deficit_habitacional")
		var db := b.mod.indices.valor("deficit_habitacional")
		if s < rez - 1:
			_check(is_equal_approx(da, db), "antes del rezago la carta aún no se nota (semana %d)" % s)
	_check(b.mod.indices.valor("deficit_habitacional") < a.mod.indices.valor("deficit_habitacional") - 0.5, "tras el rezago la carta baja el déficit")
	var efs := a.mod.indices.efectos_carta("vivienda", true)
	_check(not efs.is_empty() and efs.all(func(e: Dictionary) -> bool: return e.has("ind") and e.has("delta") and a.mod.indices.ids().has(String(e["ind"]))), "efectos_carta con {ind, delta}")
	var ley := efs.filter(func(e: Dictionary) -> bool: return String(e["ind"]) == "deficit_habitacional")
	var sin := a.mod.indices.efectos_carta("vivienda", false).filter(func(e: Dictionary) -> bool: return String(e["ind"]) == "deficit_habitacional")
	_check(float(ley[0]["delta"]) < float(sin[0]["delta"]) and float(sin[0]["delta"]) < 0.0, "una ley pesa más que una carta suelta")


func _epoca(datos: Dictionary) -> void:
	var esc := Epoca.a_escenario(datos, Epoca.epoca_de("gob_aylwin_1990"), "gob_aylwin_1990")
	var m := Partida.crear(datos, 11, _partido(datos, esc))
	m.elegir_gabinete(m.estado.gabinete.duplicate())
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	for _s in range(20):
		if m.estado.etapa != "gobierno":
			break
		Bots.jugar_turno(m, "experto", rng)
		m.terminar_turno()
	var mi := m.mod.indices
	_check(mi.epoca() and not mi.activo(), "1990: gobierno de época")
	_check(not m.estado.extra.has(MotorIndices.CLAVE_VALORES), "1990: sin valores en vivo (el informe del legado no los muestra)")
	_check(mi.efectos_carta("vivienda").is_empty(), "1990: las cartas no mueven índices")
	var vis := IndicesVista.visibles(m)
	_check(not mi.ids().any(func(id: String) -> bool: return vis.has(id)), "1990: los índices de hoy no se muestran")
	_check(vis.has("aprobacion") and not vis.has("pobreza") and not vis.has("desempleo"), "1990: solo lo que tiene cifra de la época")


func _ui(m: MotorTurno) -> void:
	for tam in [Vector2i(390, 693), Vector2i(1280, 720)]:
		root.size = tam
		Disposicion.escritorio = tam.x > tam.y
		var capa := HojasGestion.crear("indicadores", m, func(_t: String) -> void: pass, func() -> void: pass)
		root.add_child(capa)
		await process_frame
		await process_frame
		var panel := capa.find_child("PanelIndicadores", true, false)
		_check(panel != null and capa.find_child("BalanceIndicadores", true, false) != null, "%s: el apartado con su balance" % tam)
		for id in ["aprobacion", "desempleo", "pobreza_multi", "participacion_cultural", "confianza_gobierno"]:
			var fila := capa.find_child("Fila_" + id, true, false) as Control
			_check(fila != null, "%s: fila de %s" % [tam, id])
			if fila != null:
				var b := fila.get_node("Ver") as Button
				_check(b.size.y >= 44.0 and fila.get_global_rect().end.x <= float(tam.x) + 0.5, "%s: %s se toca (44 px) y cabe" % [tam, id])
		for b: Button in capa.find_children("Ir_*", "Button", true, false):
			_check(b.size.y >= 44.0, "%s: atajo %s de 44 px" % [tam, b.name])
		var fila_p := capa.find_child("Fila_pobreza_multi", true, false)
		if fila_p != null:
			(fila_p.get_node("Ver") as Button).pressed.emit()
			await process_frame
			var ficha := root.get_node_or_null("FichaDeIndicador")
			_check(ficha != null and ficha.find_child("GraficoIndicador", true, false) != null, "%s: la ficha trae el gráfico" % tam)
			_check(ficha != null and ficha.find_child("AbrirFuente", true, false) != null, "%s: la ficha trae la fuente" % tam)
			if ficha != null:
				(ficha.find_child("Cerrar", true, false) as Button).pressed.emit()
				await process_frame
				_check(root.get_node_or_null("FichaDeIndicador") == null, "%s: la ficha se cierra" % tam)
		capa.queue_free()
		await process_frame
	Disposicion.escritorio = false
	root.size = Vector2i(390, 844)


func _correr() -> void:
	var datos := Datos.cargar_todo()
	_datos_y_fuentes(datos)
	var m := _gobierno(datos)
	if m != null:
		_determinismo(datos, m)
		var h := m.estado.calcular_huella()
		await _ui(m)
		_check(m.estado.calcular_huella() == h, "mirar el apartado no cambia la partida")
	_impulso(datos)
	_epoca(datos)
	print("ÍNDICES SOCIALES: %s (%d fallos)" % ["OK" if _fallos == 0 else "FALLO", _fallos])
	quit(1 if _fallos > 0 else 0)
