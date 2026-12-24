extends SceneTree
## Candidaturas parlamentarias de la ronda 12 (docs/DECISIONES.md › R12-candidatos): estimación por región (escaños, electos, puntos al
## siguiente escaño, orden por rendimiento), plan recomendado de un toque (listas completas con la cuota pareja, rostros donde más rinden,
## sin pisar lo elegido), listas delegadas en la secretaría general (mantenimiento semanal, penalización con alivio, retomar el control),
## entrada «listas» y reproducción idéntica del guardado. Más el panel de inscripción a 390 px con el cabeza de lista en la fila.

var _fallos := 0


func _check(c: bool, msg: String) -> void:
	if not c:
		_fallos += 1
		print("FALLO LISTAS: ", msg)


func _partido(datos: Dictionary) -> Dictionary:
	var resp: Array[Dictionary] = []
	for p in datos["ideologia"]["preguntas"]:
		resp.append(p["opciones"][1])
	var p := GeneradorPartido.construir_partido_afiliado("propio", {}, "S", "SSS", "metropolitana", resp, datos["ideologia"], datos["leyes"]["afiliacion"])
	p["previa"] = true
	return p


func _replay_igual(datos: Dictionary, m: MotorTurno, msg: String) -> void:
	var g := m.estado.exportar_guardado()
	var json: Dictionary = JSON.parse_string(JSON.stringify(g))
	_check(ValidarGuardado.guardado_valido(json), msg + ": guardado válido")
	var rep := Partida.reproducir(datos, json)
	_check(rep != null and rep.estado.calcular_huella() == m.estado.calcular_huella(), msg + ": replay idéntico")
	_check(rep != null and rep.estado.entradas.size() == m.estado.entradas.size(), msg + ": mismas entradas tras reproducir")
	if rep != null:
		rep.cerrar()


func _init() -> void:
	var datos := Datos.cargar_todo()
	var cfg: Dictionary = datos["leyes"]["etapa_previa"]["delegacion"]
	_check(bool(cfg["activo"]) and float(cfg["penalizacion_bono"]) > 0.0, "fila de delegación en leyes.json")
	# 1) proyección: una fila por región, ordenada por rendimiento, coherente con el D'Hondt
	var m := Partida.crear(datos, 41, _partido(datos))
	var pv := m.mod.previa
	var huella0 := m.estado.calcular_huella()
	var proy := ListasParlamentarias.proyectar(m)
	_check(proy.size() == pv.regiones().size(), "una estimación por región")
	_check(m.estado.calcular_huella() == huella0 and m.estado.entradas.is_empty(), "la proyección es de solo lectura")
	_check(proy.all(func(p: Dictionary) -> bool: return bool(p["hipotetica"])), "sin listas, todas son hipotéticas (lista completa)")
	pv.inscribir("maule", 6, 6)
	proy = ListasParlamentarias.proyectar(m)
	var maule: Dictionary = proy.filter(func(p: Dictionary) -> bool: return String(p["region"]) == "maule")[0]
	_check(not bool(maule["hipotetica"]) and int(maule["escanos"]) == 11 and int(maule["cupos"]) == 12, "maule con lista: 11 escaños y 12 candidatos")
	_check(int(maule["electos"]) >= 0 and int(maule["electos"]) <= int(maule["escanos"]), "electos dentro del rango")
	var ce: Dictionary = datos["leyes"]["congreso_electo"]
	if float(maule["falta"]) >= 0.0:  # sumar justo lo que falta da un escaño más (D'Hondt regional)
		var votos: Array = [float(maule["voto_lista"]) + float(maule["falta"]) + 0.01]
		for w in ce["reparto_rivales"]:
			votos.append((100.0 - float(votos[0])) * float(w))
		_check(EleccionParlamentaria.dhondt(votos, 11)[0] == int(maule["electos"]) + 1, "con los puntos que faltan sale el siguiente escaño")
	_check(int(maule["senadores"]) == 5, "maule renueva el Senado en el ciclo 1 (grupo impar)")
	var claves: Array = proy.map(func(p: Dictionary) -> float: return ListasParlamentarias._clave(p))
	var ordenado := true
	for i in range(1, claves.size()):
		ordenado = ordenado and float(claves[i - 1]) <= float(claves[i])
	_check(ordenado, "regiones ordenadas por dónde más rinde trabajar")
	# 2) plan recomendado: listas completas donde faltan con la cuota pareja, rostros hasta el tope, sin pisar lo elegido
	pv.inscribir("valparaiso", 0, 9)  # lista desbalanceada del jugador: el plan no la toca y compensa en las nuevas
	m.mod.partido.actuar("figura", "maule", "dirigente")
	var capital := m.estado.ind("capital")
	var n_ent := m.estado.entradas.size()
	var r := pv.listas("plan")
	_check(bool(r["ok"]) and pv.regiones_sin_inscribir().is_empty(), "el plan inscribe todas las regiones que faltaban")
	_check(m.estado.entradas.size() == n_ent + 1 and String(m.estado.entradas[-1]["tipo"]) == "listas", "el plan deja una sola entrada «listas»")
	_check(int(pv.lista("valparaiso")["h"]) == 9 and int(pv.lista("valparaiso")["m"]) == 0 and m.mod.partido.figura("maule") == "dirigente", "el plan no pisa lo que eligió el jugador")
	var c := pv.cuota()
	_check(bool(c["ok"]) and absi(int(c["mujeres"]) - int(c["hombres"])) <= 1, "cuota pareja tras el plan")
	var rostros := 0
	var sin_cabeza := 0
	for rid in pv.regiones():
		rostros += 1 if m.mod.partido.figura(String(rid)) == "nacional" else 0
		sin_cabeza += 1 if m.mod.partido.figura(String(rid)) == "" else 0
	var costo := float(datos["leyes"]["partido_estructura"]["figuras"]["nacional"]["costo_capital"])
	_check(rostros == mini(int(datos["leyes"]["partido_estructura"]["max_rostros_nacionales"]), int(capital / costo)) and int(r["rostros"]) == rostros, "rostros nacionales hasta el tope que permite el capital (%d con %s de capital)" % [rostros, capital])
	_check(sin_cabeza == 0, "todas las listas quedan con cabeza de lista")
	_replay_igual(datos, m, "plan")
	m.cerrar()
	# 3) delegación: aplica el plan, lo mantiene cada semana, cuesta calidad (alivia la secretaría) y se puede retomar
	var d := Partida.crear(datos, 42, _partido(datos))
	var dv := d.mod.previa
	dv.inscribir("arica", 2, 2)
	_check(String(dv.listas("retomar").get("razon", "")) == "opcion_invalida", "no se retoma lo que no se delegó")
	_check(bool(dv.listas("delegar")["ok"]) and dv.delegada() and dv.regiones_sin_inscribir().is_empty(), "delegar arma las listas")
	_check(String(dv.listas("delegar").get("razon", "")) == "opcion_invalida", "no se delega dos veces")
	var pen := dv.penalizacion_delegada()
	_check(is_equal_approx(pen, float(cfg["penalizacion_bono"])), "sin secretaría: penalización completa")
	d.estado.extra["partido_org"]["cargos"] = {"secretaria": ["x"]}  # titular sin oficio (figura de prueba)
	_check(dv.penalizacion_delegada() < pen and dv.penalizacion_delegada() > 0.0, "una secretaría con titular alivia la penalización")
	d.estado.extra["partido_org"].erase("cargos")
	dv.inscribir("aysen", 0, 0)  # el jugador retira una lista: la secretaría la repone en el cierre de semana
	_check(dv.lista("aysen").is_empty(), "lista retirada")
	d.terminar_turno()
	_check(not dv.lista("aysen").is_empty(), "la secretaría mantiene las listas cada semana")
	_replay_igual(datos, d, "delegación")
	var b_del := dv.bono("arica")
	_check(bool(dv.listas("retomar")["ok"]) and not dv.delegada() and dv.penalizacion_delegada() == 0.0, "retomar el control quita la penalización")
	_check(is_equal_approx(dv.bono("arica") - b_del, pen), "con las listas delegadas el bono de cada región baja la penalización")
	_check(not d.estado.extra["previa"].has("delegada"), "retomar deja el estado sin la marca (misma huella que sin delegar)")
	dv.listas("delegar")
	for _i in 4:
		d.terminar_turno()
	_check(String(dv.listas("retomar").get("razon", "")) == "inscripcion_cerrada" and dv.delegada(), "tras el cierre la delegación queda fija")
	for _i in 6:
		d.terminar_turno()
	_check(dv.listas_para_eleccion()["arica"]["bono"] < dv.bono_estimado("arica") + 0.001, "la elección usa el bono con la penalización")
	_replay_igual(datos, d, "delegación hasta la campaña")
	d.cerrar()
	_check(not ValidarGuardado.entrada_valida({"tipo": "listas"}), "entrada «listas» sin acción no es válida")
	_check(ValidarGuardado.entrada_valida({"tipo": "listas", "accion": "plan"}), "entrada «listas» válida")
	_panel(datos)


func _panel(datos: Dictionary) -> void:
	# 4) el panel: filas a 390 px, cabeza de lista en la misma fila, botones de plan y delegación
	var m := Partida.crear(datos, 43, _partido(datos))
	m.mod.previa.inscribir("maule", 6, 6)
	var caja := Control.new()
	caja.size = Vector2(390, 844)
	root.add_child(caja)
	var avisos: Array[String] = []
	var p := PanelInscripcion.crear(m, func(t: String) -> void: avisos.append(t))
	p.custom_minimum_size.x = 358
	caja.add_child(p)
	await process_frame
	await process_frame
	_check(p.find_child("PlanRecomendado", true, false) != null and p.find_child("DelegarListas", true, false) != null, "botones de plan y de delegación")
	_check(p.find_child("Figura_maule", true, false) != null, "cabeza de lista en la fila de la región")
	_check(p.size.x <= 390.0, "el panel cabe en 390 px (ancho %d)" % int(p.size.x))
	var fila := p.find_child("Region_maule", true, false) as Control
	_check(fila != null and (fila.find_child("Proyeccion", true, false) as Label).text.contains("11"), "la fila muestra la estimación con los escaños")
	(p.find_child("PlanRecomendado", true, false) as Button).pressed.emit()
	_check(not avisos.is_empty() and m.mod.previa.regiones_sin_inscribir().is_empty(), "el plan desde el botón")
	caja.queue_free()
	m.cerrar()
	print("test_listas_parlamentarias: ", "OK" if _fallos == 0 else "%d FALLOS" % _fallos)
	quit(1 if _fallos > 0 else 0)
