extends SceneTree
## Líneas reales de Metro (sim/lineas_reales.gd, leyes.json › lineas_reales): cada una se inaugura una sola vez, en su fecha o en la
## adelantada por su carta; la carta jugada tarde no abre otra; un gobierno que termina antes no se lleva la inauguración; la fecha de
## los datos coincide con la del mapa (data/geo/metro_futuro.json).

var _fallos: int = 0
var _datos: Dictionary


func _check(cond: bool, msg: String) -> void:
	if not cond:
		_fallos += 1
		print("FALLO LINEAS REALES: ", msg)


func _init() -> void:
	_datos = Datos.cargar_todo()
	_fechas_del_mapa()
	_sin_jugar()
	_ceremonia()
	_acelerada()
	_region_de_la_linea()
	_tardia()
	_gobierno_termina_antes()
	_partida_vieja()
	_adelanto_sin_pasado()
	_promesa()
	_guardado_nuevo()
	print("LINEAS REALES %s" % ("OK" if _fallos == 0 else "CON %d FALLOS" % _fallos))
	quit(0 if _fallos == 0 else 1)


func _motor() -> MotorTurno:
	return AyudaV2.gobierno(_datos, 20261227)


func _semanas(m: MotorTurno, hasta_iso: String) -> void:
	## Pasa semanas de gobierno (aprobación sostenida para que no caiga) hasta la fecha o el fin del mandato.
	while m.estado.etapa == "gobierno" and EscenarioCalendario.iso(LineasReales.hoy(m)) < hasta_iso:
		m.estado.indicadores["aprobacion"] = 55.0
		m.estado.indicadores["fiscal"] = 60.0
		m.terminar_turno()


func _inauguraciones(m: MotorTurno, id: String) -> int:
	var n := 0
	for o in m.estado.obras_terminadas:
		if String(o.get("linea_real", "")) == id:
			n += 1
	for a in m.estado.registro_acciones:
		if String(a["tipo"]) == "linea_real_abierta" and String(a["detalle"]["linea"]) == id:
			n += 1
	return n


func _jugar(m: MotorTurno, carta_id: String, region := "metropolitana") -> Dictionary:
	var carta: Dictionary = m._cartas_por_id[carta_id]
	m.estado.mano.append(carta.duplicate(true))
	m.estado.pa_actual = 30
	return m.jugar_carta(m.estado.mano.size() - 1, "", region)


func _fechas_del_mapa() -> void:
	var fut: Dictionary = Datos.leer_json("res://data/geo/metro_futuro.json")["lineas"]
	for l in _datos["leyes"]["lineas_reales"]["lineas"]:
		var id := String(l["id"])
		if fut.has(id):
			_check(String(fut[id]["apertura_fecha"]) == String(l["apertura"]), "%s abre en el mapa el %s y en las reglas el %s" % [id, fut[id]["apertura_fecha"], l["apertura"]])
		else:
			_check(bool(l.get("sin_trazado", false)), "%s no tiene trazado en el mapa y no lo dice" % id)
		_check(_datos["cartas"].any(func(c: Dictionary) -> bool: return String(c["id"]) == String(l["carta"])), "falta la carta %s" % l["carta"])


func _sin_jugar() -> void:
	## Nadie juega las cartas: L7 (dic-2028) y L9 (ene-2030) abren dentro del mandato, una vez y no antes de su fecha.
	var m := _motor()
	_semanas(m, "2030-03-01")
	for id in ["L7", "L9"]:
		_check(_inauguraciones(m, id) == 1, "%s se inaugura una vez sin jugar su carta (%d)" % [id, _inauguraciones(m, id)])
	var st: Dictionary = m.estado.extra.get("lineas_reales", {})
	_check(String(st.get("L7", {}).get("abierta", "")) == "2028-12-01", "L7 abre el 1-dic-2028 (%s)" % st.get("L7", {}).get("abierta", ""))
	_check(_inauguraciones(m, "L8") == 0 and _inauguraciones(m, "A") == 0, "L8 y la Línea A no abren antes de 2032")
	_check(not m.estado.obras_terminadas.any(func(o: Dictionary) -> bool: return String(o.get("linea_real", "")) != ""), "sin tu carta, la línea no cuenta como obra tuya (ni puntaje ni aprobación)")
	_check(m.estado.cartas_ejecutadas.has("real_obra_metro_linea_7"), "abierta la L7, su carta deja de repartirse")
	var ap := LineasReales.aperturas(m)
	_check(String(ap["L8"]) == "2032-01-01" and String(ap["L7"]) == "2028-12-01", "el mapa abre cada línea en la fecha de la partida")
	m.cerrar()


func _acelerada() -> void:
	## La carta «Acelerar» de la L7 en 2027: sin obra de 90 días, la línea abre 180 días antes y trae la aprobación de la carta.
	var m := _motor()
	_semanas(m, "2027-06-01")
	var r := _jugar(m, "real_obra_metro_linea_7")
	_check(bool(r.get("ok", false)), "se juega la carta de la L7 (%s)" % r)
	_check(not m.estado.obras_en_curso.any(func(o: Dictionary) -> bool: return String(o["carta_id"]) == "real_obra_metro_linea_7"), "la carta ya no abre una obra")
	_check(_inauguraciones(m, "L7") == 0, "jugar la carta en 2027 no la inaugura")
	var pend := LineasReales.pendientes(m)
	_check(pend.size() == 1 and String(pend[0]["apertura"]) == "2028-06-04", "Obras en curso muestra la L7 impulsada con su fecha nueva (%s)" % [pend])
	var aviso := ObrasVista.aviso_linea_real(m, 0)
	_check(aviso.find("2028") >= 0 or aviso.find("jun") >= 0, "el aviso al jugar dice cuándo abre: «%s»" % aviso)
	_semanas(m, "2028-12-31")
	_check(LineasReales.pendientes(m).is_empty(), "abierta, ya no figura entre las que esperan")
	_check(_inauguraciones(m, "L7") == 1, "la L7 se inaugura una sola vez (%d)" % _inauguraciones(m, "L7"))
	var st: Dictionary = m.estado.extra["lineas_reales"]["L7"]
	_check(String(st["abierta"]) == "2028-06-04", "la L7 acelerada abre el 4-jun-2028, 180 días antes (%s)" % st["abierta"])
	for o in m.estado.obras_terminadas:
		if String(o.get("linea_real", "")) == "L7":
			var ap := 0.0
			for ef in o["efectos_final"]:
				ap += float(ef["delta"]) if String(ef["ind"]) == "aprobacion" else 0.0
			_check(ap > 0.0 and String(o["carta_id"]) == "real_obra_metro_linea_7", "la inauguración trae la aprobación de la carta (%.2f)" % ap)
			_check(int(o["dias_totales"]) > 300, "la ceremonia cuenta la obra desde que la impulsaste, no «1 semana» (%d días)" % int(o["dias_totales"]))
			_check(FamiliaObra.nombre_linea(o) == Idioma.t("Línea %s") % "7", "{linea} de la ceremonia es «Línea 7», traducible (%s)" % FamiliaObra.nombre_linea(o))
	_check(String(LineasReales.aperturas(m)["L7"]) == "2028-06-04", "el mapa abre la L7 el día que se inauguró")
	m.cerrar()


func _region_de_la_linea() -> void:
	## La ceremonia y la aprobación de la L7 caen en la Metropolitana aunque el jugador tenga tocada otra región (Aysén) o ninguna,
	## también en una partida guardada que anotó la región tocada.
	for tocada in ["aysen", ""]:
		var m := _motor()
		_semanas(m, "2027-06-01")
		var r := _jugar(m, "real_obra_metro_linea_7", tocada)
		_check(bool(r.get("ok", false)), "se juega la L7 con la región «%s» tocada (%s)" % [tocada, r])
		(m.estado.extra["lineas_reales"]["L7"] as Dictionary)["region"] = tocada  # como una partida guardada antes del arreglo
		_semanas(m, "2028-12-31")
		for o in m.estado.obras_terminadas:
			if String(o.get("linea_real", "")) == "L7":
				_check(String(o["region"]) == "metropolitana", "la ceremonia de la L7 es en la Metropolitana, no en «%s» (%s)" % [tocada, o["region"]])
		m.cerrar()


func _tardia() -> void:
	## La carta que queda en la mano después de que la línea abrió no la vuelve a inaugurar.
	var m := _motor()
	_semanas(m, "2029-01-15")
	var r := _jugar(m, "real_obra_metro_linea_7")
	_check(not bool(r.get("ok", true)) and String(r.get("razon", "")) == "ya_ejecutada", "la carta de una línea ya abierta no se juega (%s)" % r)
	var antes := float(m.estado.indicadores["aprobacion"])
	_check(LineasReales.jugar(m, m._cartas_por_id["real_obra_metro_linea_7"], [{"ind": "aprobacion", "delta": 1.0}], "metropolitana"), "LineasReales reconoce la carta")
	_check(float(m.estado.indicadores["aprobacion"]) > antes, "jugada igual, la aprobación llega de inmediato")
	_semanas(m, "2029-06-01")
	_check(_inauguraciones(m, "L7") == 1, "la L7 sigue con una sola inauguración (%d)" % _inauguraciones(m, "L7"))
	m.cerrar()


func _gobierno_termina_antes() -> void:
	## La L8 se impulsa en 2027 y abre en 2031: el gobierno terminó; abre sin ceremonia ni aprobación, una vez.
	var m := _motor()
	_semanas(m, "2027-03-01")
	var antes_l8 := float(m.estado.indicadores["aprobacion"])
	_check(bool(_jugar(m, "real_obra_metro_linea_8").get("ok", false)), "se juega la carta de la L8")
	_check(float(m.estado.indicadores["aprobacion"]) > antes_l8, "la L8 abre después del mandato: su aprobación llega al anunciarla")
	_check((m.estado.extra["lineas_reales"]["L8"]["efectos"] as Array).is_empty(), "y no se cobra otra vez al inaugurarla")
	_semanas(m, "2031-01-01")
	_check(m.estado.etapa != "gobierno", "el mandato terminó (%s)" % m.estado.etapa)
	_check(_inauguraciones(m, "L8") == 0, "la L8 no abre dentro del mandato")
	m.estado.etapa = "oposicion"
	m.estado.ciclo = 2
	m.estado.turno_actual = 1
	m.estado.dias_carrera = EscenarioCalendario.dias("2031-08-01") - EscenarioCalendario.dias(String(m.catalogo_leyes["calendario"]["fecha_inicio_mandato"]))
	var antes := float(m.estado.indicadores["aprobacion"])
	var obras := m.estado.obras_terminadas.size()
	LineasReales.revisar(m)
	LineasReales.revisar(m)
	_check(_inauguraciones(m, "L8") == 1, "la L8 abre una vez en la oposición (%d)" % _inauguraciones(m, "L8"))
	_check(String(m.estado.extra["lineas_reales"]["L8"]["abierta"]) == "2031-07-05", "la L8 acelerada abre el 5-jul-2031")
	_check(m.estado.obras_terminadas.size() == obras and is_equal_approx(float(m.estado.indicadores["aprobacion"]), antes), "fuera del gobierno no hay ceremonia ni aprobación")
	m.cerrar()


func _partida_vieja() -> void:
	## Estado de una versión anterior (la carta de la L7 ya había abierto su obra de 90 días): la obra pasa a ser un impulso y la L7 se
	## inaugura una sola vez; si la obra vieja ya había terminado, esa fue su inauguración.
	var m := _motor()
	_semanas(m, "2027-06-01")
	m.estado.cartas_ejecutadas["real_obra_metro_linea_7"] = true
	m.obras.iniciar(m.estado, "Nueva Línea 7 Metro de Santiago (Renca-Vitacura)", 90, "metropolitana", "real_obra_metro_linea_7", [{"ind": "aprobacion", "delta": 2.5}])
	LineasReales.olvidar(m.estado)  # como si el estado se acabara de restaurar
	_semanas(m, "2029-03-01")
	var n := 0
	for o in m.estado.obras_terminadas:
		if String(o["carta_id"]) == "real_obra_metro_linea_7":
			n += 1
	_check(n == 1 and _inauguraciones(m, "L7") == 1, "la obra vieja de la L7 no suma otra inauguración (%d, %d)" % [n, _inauguraciones(m, "L7")])
	m.cerrar()
	var v := _motor()
	_semanas(v, "2027-06-01")
	var o := v.obras.iniciar(v.estado, "Nueva Línea 7 Metro de Santiago (Renca-Vitacura)", 90, "metropolitana", "real_obra_metro_linea_7", [])
	v.estado.obras_en_curso.erase(o)
	o["fase"] = 5
	v.estado.obras_terminadas.append(o)  # terminada en la versión anterior
	LineasReales.olvidar(v.estado)
	_semanas(v, "2029-03-01")
	_check(_inauguraciones(v, "L7") == 0 and String(v.estado.extra["lineas_reales"]["L7"].get("abierta", "")) != "", "la L7 ya inaugurada por la obra vieja no se vuelve a inaugurar")
	v.cerrar()


func _guardado_nuevo() -> void:
	## Una partida real (con partido) se guarda y se reproduce igual: misma inauguración de la L7, misma huella.
	var datos := _datos
	var m := Bots.partida_completa(datos, 9105, "experto>experto")
	var g: Dictionary = JSON.parse_string(JSON.stringify(m.estado.exportar_guardado(Datos.huella(datos))))
	var r := Partida.reproducir(datos, g)
	_check(r != null and r.estado.calcular_huella() == m.estado.calcular_huella(), "la partida se reproduce igual")
	if r != null:
		_check(_inauguraciones(r, "L7") == _inauguraciones(m, "L7") and _inauguraciones(m, "L7") <= 1, "la L7 se inaugura a lo más una vez (%d)" % _inauguraciones(m, "L7"))
		r.cerrar()
	m.cerrar()


func _ceremonia() -> void:
	## La semana en que abre la L7 sin carta, la ceremonia la muestra como inauguración de Metro, sin aprobación.
	var m := _motor()
	_semanas(m, "2028-11-20")
	var vista: Array[Dictionary] = []
	while vista.is_empty() and m.estado.etapa == "gobierno" and EscenarioCalendario.iso(LineasReales.hoy(m)) < "2028-12-31":
		m.estado.indicadores["aprobacion"] = 55.0
		m.terminar_turno()
		vista = ObrasVista.inauguradas(m).filter(func(o: Dictionary) -> bool: return String(o.get("linea_real", "")) == "L7")
	_check(vista.size() == 1, "la semana que abre la L7 tiene su ceremonia (%d)" % vista.size())
	if vista.size() == 1:
		_check(FamiliaObra.de(vista[0], m).begins_with("metro"), "la ceremonia de la L7 es de Metro (%s)" % FamiliaObra.de(vista[0], m))
		_check(Inauguracion.detalles(m, vista[0]).is_empty(), "sin tu carta no promete aprobación ni promesa cumplida")
	m.terminar_turno()
	_check(ObrasVista.inauguradas(m).filter(func(o: Dictionary) -> bool: return String(o.get("linea_real", "")) == "L7").is_empty(), "la semana siguiente no se repite")
	m.cerrar()


func _adelanto_sin_pasado() -> void:
	## Acelerar la L7 cuando faltan menos de 180 días no la abre en el pasado: abre al cerrar esa misma semana.
	var m := _motor()
	_semanas(m, "2028-09-10")
	var semana := EscenarioCalendario.iso(LineasReales.hoy(m) - m.estado.dias_por_turno + 1)
	_check(bool(_jugar(m, "real_obra_metro_linea_7").get("ok", false)), "se juega la carta de la L7 en septiembre de 2028")
	_check(String(LineasReales.aperturas(m)["L7"]) == semana, "la L7 abre el primer día de esta semana (%s), no antes (%s)" % [semana, LineasReales.aperturas(m)["L7"]])
	m.terminar_turno()
	_check(_inauguraciones(m, "L7") == 1, "y se inaugura al cerrar la semana")
	m.cerrar()


func _promesa() -> void:
	## Prometiste la L7 en campaña y abrió en tu gobierno sin que jugaras su carta: la promesa queda cumplida.
	var m := _motor()
	_semanas(m, "2028-11-20")
	m.estado.promesas_campana.append({"carta_id": "real_obra_metro_linea_7", "cumplida": false})
	_semanas(m, "2028-12-31")
	_check(bool(m.estado.promesas_campana.back()["cumplida"]), "la promesa de la L7 se cumple al abrir en tu gobierno")
	m.cerrar()
