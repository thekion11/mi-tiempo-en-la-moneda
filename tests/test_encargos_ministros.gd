extends SceneTree
## Ministros con cartas propias (26-dic-2026; docs/DECISIONES.md › «Ministros con cartas propias»): cada ministerio trae un encargo que
## solo hace su ministro, por delegación (cupo de la semana y un movimiento), con espera, riesgo de fallo y remate según su estilo.
## También: el replay con encargos es idéntico, la pestaña Gestión › Encargos los muestra y el bot los usa.

var _fallos := 0


func _check(c: bool, msg: String) -> void:
	if not c:
		print("FALLO: ", msg)
		_fallos += 1


func _gobierno(datos: Dictionary) -> MotorTurno:
	var resp: Array[Dictionary] = []
	for pr in datos["ideologia"]["preguntas"]:
		resp.append(pr["opciones"][1])
	var m: MotorTurno = null
	var rng := RandomNumberGenerator.new()
	for sd in range(6150, 6170):
		rng.seed = sd
		m = Partida.crear(datos, sd, GeneradorPartido.construir_partido("Enc", "ENC", "metropolitana", resp, datos["ideologia"]))
		for _s in range(int(datos["leyes"]["hemiciclo"]["semanas_campana"])):
			Bots.jugar_turno(m, "codicioso", rng)
			m.terminar_turno()
		if Bots.elegir(m, datos, "codicioso", rng) and m.estado.etapa == "gobierno":
			break
	return m


func _init() -> void:
	Idioma.aplicar("es")
	var datos := Datos.cargar_todo()
	var cfg: Dictionary = datos["leyes"]["encargos_ministros"]
	_check(bool(cfg["activo"]), "los encargos están activos en leyes.json")
	# 1. Cada ministerio del catálogo tiene su encargo, y cada estilo su remate.
	var por_min: Dictionary = cfg["por_ministerio"]
	for mi in datos["ministros"]:
		_check(por_min.has(String(mi["ministerio"])), "%s tiene encargo" % mi["ministerio"])
		_check((cfg["estilos"] as Dictionary).has(String(mi["estilo"])), "el estilo %s tiene remate" % mi["estilo"])
	for k in por_min:
		var e: Dictionary = por_min[k]
		_check(String(e["titulo"]) != "" and String(e["texto"]) != "" and not (e["efectos"] as Array).is_empty(), "%s: título, texto y efectos" % k)
	var m := _gobierno(datos)
	_check(m != null and m.estado.etapa == "gobierno", "hay un gobierno para probar")
	var enc := m.mod.encargos
	var id := String(m.estado.gabinete[0])
	var d := enc.de_ministro(id)
	_check(not d.is_empty() and String(d["titulo"]) == String(por_min[m.catalogo_ministros[id]["ministerio"]]["titulo"]), "el encargo sale de su ministerio")
	# 2. Solo lo hace un ministro del gabinete.
	var fuera := ""
	for mi in datos["ministros"]:
		if not m.estado.gabinete.has(String(mi["id"])):
			fuera = String(mi["id"])
			break
	var h0 := m.estado.calcular_huella()
	_check(String(enc.encargar(fuera).get("razon", "")) == "ministro_fuera_del_gabinete" and m.estado.calcular_huella() == h0, "fuera del gabinete no hay encargo y nada cambia")
	# 3. Usa el cupo de delegaciones y un movimiento; después espera.
	var deleg0 := m.estado.delegadas_turno
	var pa0 := m.estado.pa_actual  # sin tocar los movimientos a mano: el replay de abajo debe dar lo mismo
	var r := enc.encargar(id)
	_check(bool(r["ok"]) and m.estado.delegadas_turno == deleg0 + 1 and m.estado.pa_actual == pa0 - int(cfg["costo_mov"]), "encargar usa una delegación y un movimiento (%s)" % r)
	_check(String(enc.verificar(id).get("razon", "")) == "encargo_en_espera" and enc.espera(id) == int(cfg["espera_semanas"]), "después espera %d semanas" % int(cfg["espera_semanas"]))
	_check(not enc.disponibles().has(id), "ya no aparece entre los disponibles")
	_check(Razones.texto(enc.verificar(id)).contains("encargo"), "Razones explica la espera")
	# 4. El cupo de la semana manda.
	var maximo := int(datos["leyes"]["delegacion"]["max_por_turno"])
	for otro in m.estado.gabinete:
		if m.estado.delegadas_turno >= maximo:
			break
		enc.encargar(String(otro))
	_check(m.estado.delegadas_turno == maximo, "se encargan hasta llenar el cupo de la semana")
	_check(enc.disponibles().is_empty() and String(enc.verificar(String(m.estado.gabinete[-1])).get("razon", "")) in ["limite_delegaciones", "encargo_en_espera"], "con el cupo lleno no se encarga más")
	# 5. La pestaña Gestión › Encargos los muestra, con su botón.
	var hoja := PanelEncargos.crear(m, func(_t: String) -> void: pass, func() -> void: pass)
	root.add_child(hoja)
	var etiquetas := hoja.find_children("", "Label", true, false)
	_check(etiquetas.any(func(l: Label) -> bool: return l.text == String(d["titulo"])), "la hoja muestra el encargo")
	_check(hoja.find_children("Encargar", "Button", true, false).size() == m.estado.gabinete.size(), "un botón por ministro del gabinete")
	hoja.queue_free()
	# 6. El replay con encargos es idéntico.
	var rng := RandomNumberGenerator.new()
	rng.seed = 77
	for _s in range(14):
		Bots.jugar_turno(m, "codicioso", rng)
		m.terminar_turno()
	var n_enc := m.estado.registro_acciones.filter(func(a: Dictionary) -> bool: return String(a["tipo"]) == "encargo").size()
	_check(n_enc > 6, "el bot usa los encargos (%d en 14 semanas)" % n_enc)
	var g: Dictionary = JSON.parse_string(JSON.stringify(m.estado.exportar_guardado(Datos.huella(datos))))
	var rep := Partida.reproducir(datos, g)
	_check(rep != null and rep.estado.calcular_huella() == m.estado.calcular_huella(), "el replay con encargos es idéntico")
	# 7. Apagados, no hay encargos (y panel_gestion saca la pestaña cuando activo() es false).
	m.catalogo_leyes["encargos_ministros"]["activo"] = false
	_check(enc.disponibles().is_empty() and not bool(enc.encargar(String(m.estado.gabinete[1]))["ok"]), "apagados no se encarga nada")
	m.catalogo_leyes["encargos_ministros"]["activo"] = true
	_fallos_y_epoca(_gobierno(datos), cfg)
	print("ENCARGOS: %d encargos del bot en 14 semanas" % n_enc)
	if _fallos == 0:
		print("TODO OK test_encargos_ministros")
	quit(1 if _fallos > 0 else 0)


func _fallos_y_epoca(m: MotorTurno, cfg: Dictionary) -> void:  # m: un gobierno recién asumido, sin encargos hechos
	## 8 (repaso del 27-dic-2026). Bien hecho mueve delta × escala × (1 + bono_ejecucion), como dice la tarjeta; mal hecho, × escala_si_falla;
	## con escándalo, el aviso lo dice; anulado, no mueve nada. En una época histórica los encargos se apagan.
	var deleg: Dictionary = m.catalogo_leyes["delegacion"]
	var guardado := deleg.duplicate()
	var enc := m.mod.encargos
	var listos := enc.disponibles()
	_check(listos.size() >= 3, "hay al menos tres ministros con su encargo listo (%d)" % listos.size())
	if listos.size() < 3:
		return
	var casos := [["bien", 0.0, 0.0, 0.0], ["mal", 1.0, 0.0, 0.0], ["anulado", 1.0, 0.0, 1.0]]
	for i in range(3):
		var c: Array = casos[i]
		deleg["prob_fallo_min"] = float(c[1])
		deleg["prob_fallo_max"] = float(c[1])
		deleg["prob_escandalo_si_falla"] = float(c[2])
		deleg["prob_anula_si_falla"] = float(c[3])
		var id := String(listos[i])
		var mi: Dictionary = m.catalogo_ministros[id]
		var esperado := float(cfg["escala"]) * (1.0 + float(mi["bono_ejecucion"]))
		if c[0] == "mal":
			esperado *= float(deleg["escala_si_falla"])
		elif c[0] == "anulado":
			esperado = 0.0
		var r := enc.encargar(id)
		_check(bool(r["ok"]) and bool(r["fallo"]) == (c[0] != "bien"), "%s: el encargo sale %s (%s)" % [id, c[0], r])
		_check(absf(float(r["escala"]) - esperado) < 1e-6, "%s %s: mueve × %.3f (esperado %.3f)" % [id, c[0], float(r["escala"]), esperado])
		_check(bool(r.get("anulada", false)) == (c[0] == "anulado"), "%s: anulada solo en el caso anulado" % id)
	deleg["prob_fallo_min"] = 1.0
	deleg["prob_fallo_max"] = 1.0
	deleg["prob_escandalo_si_falla"] = 1.0
	deleg["prob_anula_si_falla"] = 0.0
	m.terminar_turno()
	var otro := enc.disponibles()
	if not otro.is_empty():
		var aprob0 := m.estado.ind("aprobacion")
		var r := enc.encargar(String(otro[0]))
		_check(bool(r["escandalo"]), "con escándalo el resultado lo dice (%s)" % r)
		_check(m.estado.registro_acciones.any(func(a: Dictionary) -> bool: return String(a["tipo"]) == "escandalo_ministro"), "el escándalo queda en el registro (aprobación %.1f → %.1f)" % [aprob0, m.estado.ind("aprobacion")])
	for k in guardado:
		deleg[k] = guardado[k]
	var esc0: Variant = m.estado.partido.get("escenario")
	m.estado.partido["escenario"] = {"id": Epoca.PREFIJO + "prueba"}
	_check(not enc.activo() and enc.disponibles().is_empty(), "en una época histórica no hay encargos (nombran instituciones de hoy)")
	m.estado.partido["escenario"] = esc0 if esc0 != null else {}
