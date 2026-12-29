extends SceneTree
## Corrientes (facciones) de tu partido en los gobiernos de época (revisión del 29-dic-2026; sim/facciones_partido.gd,
## game/componentes/panel_facciones.gd). Un revisor vio las alas de tu bancada, con sus líderes de hoy, en 1541, 1841, 1938 y 1970:
## - Sin Congreso que funcione (1541, la Colonia; 1973, la Junta) no hay bancada que se divida: el módulo no se enciende y no aparece.
## - Con Congreso antes de 1990 (1841, 1938, 1970) las alas son genéricas: sin líder con nombre (ni cara) en la hoja ni en la API.
## - Desde 1990 (Aylwin) y en una partida de hoy, todo como antes: las alas con sus líderes ficticios de leyes.json › facciones.

const SIN_CONGRESO := ["gob_valdivia_1541", "gob_junta_1973"]
const GENERICAS := ["gob_bulnes_1841", "gob_aguirre_cerda_1938", "gob_allende_1970"]
const SEMANAS := 3

var _fallos := 0


func _check(c: bool, msg: String) -> void:
	if not c:
		print("FALLO CORRIENTES_EPOCA: ", msg)
		_fallos += 1


func _init() -> void:
	_correr.call_deferred()


func _correr() -> void:
	var datos := Datos.cargar_todo()
	var nombres := _nombres(datos)
	for gob in SIN_CONGRESO:
		_sin_congreso(datos, gob)
	for gob in GENERICAS:
		await _genericas(datos, gob, nombres)
	await _con_lideres(datos, _epoca(datos, "gob_aylwin_1990"), "1990 (Aylwin)", nombres)
	await _con_lideres(datos, AyudaV2.gobierno(datos, 161), "partida de hoy", nombres)
	print("test_corrientes_epoca: ", "OK" if _fallos == 0 else "%d fallos" % _fallos)
	quit(1 if _fallos > 0 else 0)


func _nombres(datos: Dictionary) -> PackedStringArray:
	## Todos los líderes de las facciones (los dos lados ideológicos).
	var res := PackedStringArray()
	for lado in datos["leyes"]["facciones"]["lideres"]:
		for ala: Array in datos["leyes"]["facciones"]["lideres"][lado]:  # quienes pueden encabezar cada ala
			for l: Dictionary in ala:
				res.append(String(l["nombre"]))
	return res


func _epoca(datos: Dictionary, gob: String) -> MotorTurno:
	var respuestas: Array[Dictionary] = []
	for p in datos["ideologia"]["preguntas"]:
		respuestas.append(p["opciones"][1])
	var partido := GeneradorPartido.construir_partido("Partido Prueba", "PRU", "metropolitana", respuestas, datos["ideologia"])
	partido["escenario"] = Epoca.a_escenario(datos, Epoca.epoca_de(gob), gob)
	var m := Partida.crear(datos, 13, partido)
	m.elegir_gabinete(m.estado.gabinete.duplicate())
	for _i in range(SEMANAS):
		if m.estado.etapa == "gobierno":
			m.terminar_turno()
	return m


func _textos(n: Node, out: PackedStringArray) -> void:
	if n is Label and (n as Control).is_visible_in_tree():
		out.append((n as Label).text)
	elif n is PersonajePixel and (n as Control).is_visible_in_tree():
		out.append((n as PersonajePixel).nombre)
	for c in n.get_children():
		_textos(c, out)


func _hoja(m: MotorTurno) -> String:
	## Todo el texto visible de la hoja de las facciones (y el nombre de cada cara que se ve).
	var panel := PanelFacciones.crear(m, Callable())
	root.add_child(panel)
	await process_frame
	await process_frame
	var tx := PackedStringArray()
	_textos(panel, tx)
	panel.queue_free()
	await process_frame
	return "\n".join(tx)


func _sin_congreso(datos: Dictionary, gob: String) -> void:
	var m := _epoca(datos, gob)
	var fc := m.mod.facc
	_check(m.estado.etapa == "gobierno" and EscenarioCamaras.sin_congreso(m.catalogo_leyes), "%s: gobierno sin Congreso" % gob)
	_check(not fc.activo(), "%s: sin Congreso no hay facciones de tu bancada" % gob)
	_check(fc.estado().is_empty() and fc.lista().is_empty(), "%s: tras %d semanas el módulo no creó facciones" % [gob, SEMANAS])
	_check(FaccionesPartido.discolos(m.estado, 0) + FaccionesPartido.discolos(m.estado, 1) == 0, "%s: sin díscolos" % gob)
	_check(not bool(fc.verificar("doctrinaria", "escuchar")["ok"]), "%s: no se puede tratar con una facción" % gob)


func _genericas(datos: Dictionary, gob: String, nombres: PackedStringArray) -> void:
	var m := _epoca(datos, gob)
	var fc := m.mod.facc
	_check(FinEpoca.antigua(m) and not EscenarioCamaras.sin_congreso(m.catalogo_leyes), "%s: época anterior a 1990 con Congreso" % gob)
	_check(fc.activo() and fc.lista().size() == FaccionesPartido.IDS.size(), "%s: con Congreso tu bancada sigue en tres alas" % gob)
	for i in range(FaccionesPartido.IDS.size()):
		_check(String(fc.lider(i)["nombre"]) == "", "%s: el ala %d no tiene líder con nombre (%s)" % [gob, i, fc.lider(i)["nombre"]])
		_check(fc.lider(i).has("genero"), "%s: el líder del ala %d conserva sus otros campos" % [gob, i])
	var hoja := await _hoja(m)
	_check(hoja.contains(fc.nombre(0)) and hoja.contains("dip. y"), "%s: la hoja muestra las alas y sus escaños" % gob)
	for n in nombres:
		_check(not hoja.contains(n), "%s: la hoja no nombra a «%s»" % [gob, n])
	_check(not hoja.contains(" · "), "%s: la línea de escaños no queda con un nombre vacío delante" % gob)


func _con_lideres(datos: Dictionary, m: MotorTurno, quien: String, nombres: PackedStringArray) -> void:
	var fc := m.mod.facc
	_check(not FinEpoca.antigua(m) and fc.activo(), "%s: facciones activas" % quien)
	var lado := fc.lado()
	for i in range(FaccionesPartido.IDS.size()):
		var posibles: Array = (datos["leyes"]["facciones"]["lideres"][lado][i] as Array).map(func(l: Dictionary) -> String: return l["nombre"])
		_check(String(fc.lider(i)["nombre"]) in posibles and String(fc.lider(i)["nombre"]) in nombres, "%s: el ala %d tiene su líder (%s)" % [quien, i, fc.lider(i)["nombre"]])
	if fc.estado().is_empty():
		m.terminar_turno()
	var hoja := await _hoja(m)
	_check(hoja.contains(String(fc.lider(0)["nombre"]) + " · "), "%s: la hoja nombra al líder del ala con sus escaños" % quien)
