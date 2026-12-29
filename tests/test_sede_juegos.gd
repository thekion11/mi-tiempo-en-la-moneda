extends SceneTree
## Ser sede desde Gestión › Vitrina (docs/VITRINA.md › «Ser sede»; dueño, 26-dic-2026, «Las tres»: postular a unos juegos cuando quieras,
## eligiendo el tipo y llenando la carpeta). Comprueba: los datos (tres tipos de sede con sus preguntas y opciones, en inglés); la carpeta
## se puede abrir en el gobierno y no en campaña ni en un gobierno de época; postular cobra el capital, decide el voto y deja el resultado
## programado; una sola a la vez y 26 semanas entre postulaciones; si se gana, la cadena de siempre (obras, apertura…) y la caja se cobra
## en dos partes con sobrecosto, con una parte de vuelta en impuestos; los Juegos Universales los inaugura otro gobierno; la línea del
## legado; dos partidas iguales y el replay dan lo mismo; y la hoja se arma a 390 px y en horizontal con toques de 44 px, también en inglés.

const SEMILLA := 41

var _fallos := 0


func _check(c: bool, msg: String) -> void:
	if not c:
		_fallos += 1
		print("FALLO SEDE: ", msg)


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


func _gobierno(datos: Dictionary, semilla: int) -> MotorTurno:
	## Una partida que empieza en el gobierno (sin campaña), con el gabinete de partida.
	var esc: Dictionary = Datos.leer_json("res://data/escenarios/chile_2025.json")
	esc["inicio"] = "gobierno"
	var p := _partido(datos)
	p["escenario"] = esc
	var m := Partida.crear(datos, semilla, p)
	m.elegir_gabinete(m.estado.gabinete.duplicate())
	return m


func _jugar(m: MotorTurno, semanas: int, semilla: int) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = semilla * 7 + 3
	for _s in range(semanas):
		if m.estado.etapa != "gobierno":
			return
		Bots.jugar_turno(m, "experto", rng)
		m.terminar_turno()


func _carpeta(m: MotorTurno, tipo: String, cual: int = 0) -> Dictionary:
	var c := {}
	for t in m.mod.sede.sede_tipos():
		if String(t["id"]) == tipo:
			for q in t["pregunta"]:
				var ops: Array = m.mod.sede.sede_opciones(String(q))
				c[String(q)] = String(ops[mini(cual, ops.size() - 1)]["id"])
	return c


func _datos(datos: Dictionary) -> void:
	var s: Dictionary = datos["leyes"]["vitrina"]["sede"]
	_check(s["orden"] == ["juvenil", "continental", "universal"], "tres tipos de sede, en orden")
	for id in s["orden"]:
		var t: Dictionary = s["tipos"][id]
		for q in t["pregunta"]:
			_check(s["carpeta"].has(q) and not (s["carpeta"][q]["orden"] as Array).is_empty(), "%s: la pregunta %s tiene opciones" % [id, q])
			_check(s["preguntas"].has(q), "%s: la pregunta %s tiene nombre" % [id, q])
	_check(not (s["tipos"]["juvenil"]["pregunta"] as Array).has("villa"), "el mundial juvenil no pide villa")
	var juv: Dictionary = s["tipos"]["juvenil"]
	if (juv["pregunta"] as Array).has("recintos"):  # se puede elegir construir todo nuevo: el texto no promete estadios que ya existen
		_check(not String(juv["texto"]).contains("ya existen") and not String(juv["gana_texto"]["texto"]).contains("ya existen"), "el juvenil no dice «estadios que ya existen» si la carpeta deja construir")
	for e in datos["eventos"]:
		if String(e["id"]) == String(s["gana"]):  # la villa puede ir a la venta o ser residencias: la cadena del jugador no da su destino
			_check(not (e["opciones"] as Array).any(func(o: Dictionary) -> bool: return String(o["texto"]).contains("vivienda social")), "la cadena del jugador no promete vivienda social")
	var cfg: Dictionary = s
	_check(float(cfg["voto"]["umbral"]) == 55.0 and float(cfg["vuelve_en_impuestos"]) == 0.11, "umbral 55 y 11 % de vuelta, como el diseño")


func _postular(datos: Dictionary) -> void:
	var m := _gobierno(datos, SEMILLA)
	var vit := m.mod.sede
	_check(bool(vit.puede_postular()["ok"]), "en el gobierno se puede postular (%s)" % str(vit.puede_postular()))
	var pj := vit.sede_previa("juvenil", _carpeta(m, "juvenil"))
	var pu := vit.sede_previa("universal", _carpeta(m, "universal"))
	_check(float(pj["prob"]) > float(pu["prob"]), "el mundial juvenil es más fácil de ganar que los Universales (%.2f, %.2f)" % [pj["prob"], pu["prob"]])
	_check(float(pu["gasto"]) > float(pj["gasto"]) * 5.0, "los Universales cuestan mucho más")
	var malo := vit.postular("juvenil", {"recintos": "palacio"})
	_check(not bool(malo["ok"]) and String(malo["razon"]) == "sede_carpeta_invalida", "una carpeta con opciones inventadas no se presenta")
	var cap := m.estado.ind("capital")
	var r := vit.postular("continental", _carpeta(m, "continental"))
	_check(bool(r["ok"]), "se presenta la candidatura (%s)" % str(r))
	_check(absf(m.estado.ind("capital") - (cap - float(vit.sede_previa("continental", _carpeta(m, "continental"))["capital"]))) < 0.01, "cobra el capital de la carpeta")
	_check(String(vit.puede_postular()["razon"]) == "sede_en_curso", "una sola candidatura a la vez")
	var u: Dictionary = vit.sede_en_curso()
	_check(not u.is_empty() and int(u["res"]) == m.eventos.semana_abs() + 6, "el resultado se conoce en 6 semanas")
	var ev := String(datos["leyes"]["vitrina"]["sede"]["gana" if bool(u["gana"]) else "pierde"])
	_check(m.estado.pendientes.any(func(p: Dictionary) -> bool: return String(p.get("evento", "")) == ev and int(p["semana"]) == int(u["res"])), "queda programado %s" % ev)
	if bool(u["gana"]):
		var cobros := m.estado.pendientes.filter(func(p: Dictionary) -> bool: return String(p.get("tipo", "")) == "efecto" and String(p["origen"]) == "evt_vit_sede_carpeta")
		_check(cobros.size() == 3, "ganada: dos cobros y la vuelta en impuestos (%d)" % cobros.size())
	print("SEDE: continental voto %.1f, %s, costo %.2f" % [u["voto"], "gana" if u["gana"] else "pierde", u["costo"]])
	_check(vit.linea_legado(m.estado.ciclo) == "", "antes del resultado, el legado no dice nada")
	_jugar(m, 8, SEMILLA)
	var gano := m.estado.eventos_ocurridos.has("evt_vit_sede_gana_j")
	var perdio := m.estado.eventos_ocurridos.has("evt_vit_sede_pierde")
	_check(gano or perdio, "a las 6 semanas llega el resultado")
	_check(vit.linea_legado(m.estado.ciclo).begins_with(String(datos["leyes"]["vitrina"]["sede"]["legado"]["gana" if bool(u["gana"]) else "pierde"])), "el legado lo cuenta (%s)" % vit.linea_legado(m.estado.ciclo))
	if not bool(u["gana"]):
		var pp := vit.puede_postular()
		_check(String(pp["razon"]) == "sede_espera" and int(pp["semanas"]) > 0 and int(pp["semanas"]) <= 26, "después de perder, se espera hasta 26 semanas (%s)" % str(pp))
	LiberarMotor.liberar(m)


func _ganar(datos: Dictionary) -> void:
	## Con el umbral bajado en la copia de la partida: el juvenil se paga entero sin cadena; los Continentales siguen la cadena del jugador
	## (sin la rama de poco capital ni un segundo cobro); los Universales, sin cadena; una sede ganada por gobierno.
	var m := _gobierno(datos, SEMILLA + 1)
	m.catalogo_leyes["vitrina"]["sede"]["voto"]["umbral"] = -1000.0
	var fis := m.estado.ind("fiscal")
	var r := m.mod.sede.postular("juvenil", _carpeta(m, "juvenil", 1))
	_check(bool(r["ok"]) and bool(r["gana"]), "con el umbral en el suelo se gana")
	_check(not m.estado.pendientes.any(func(p: Dictionary) -> bool: return String(p.get("evento", "")).begins_with("evt_vit_sede")), "el juvenil no abre la cadena de villa y velódromo")
	_jugar(m, 8, SEMILLA)
	_check(m.estado.ind("fiscal") < fis, "la sede se paga")
	_check(String(m.mod.sede.puede_postular()["razon"]) == "sede_ya_ganada", "una sede ganada por gobierno (%s)" % str(m.mod.sede.puede_postular()))
	_check(m.mod.sede.linea_legado(m.estado.ciclo) == "Ganaste la sede %s.|del Mundial juvenil", "el legado con su artículo (%s)" % m.mod.sede.linea_legado(m.estado.ciclo))
	var mc := _gobierno(datos, SEMILLA + 5)
	mc.catalogo_leyes["vitrina"]["sede"]["voto"]["umbral"] = -1000.0
	var rc := mc.mod.sede.postular("continental", _carpeta(mc, "continental"))
	_check(bool(rc["ok"]) and bool(rc["gana"]), "los Continentales se ganan")
	mc.fx.aplicar_efecto({"ind": "capital", "delta": -100.0}, 1.0, "")
	_jugar(mc, 8, SEMILLA)
	_check(mc.estado.eventos_ocurridos.has("evt_vit_sede_gana_j") and not mc.estado.eventos_ocurridos.has("evt_vit_sede_pierde"), "ganada es ganada, aunque falte capital")
	_check(mc.mod.vitrina.es_sede(), "con la sede del jugador, Chile juega de local")
	var gj: Dictionary = {}
	for e in datos["eventos"]:
		if String(e["id"]) == "evt_vit_sede_gana_j":
			gj = e
	_check(not gj.has("ramas") and not (gj["opciones"] as Array).any(func(o: Dictionary) -> bool: return (o["efectos"] as Array).any(func(x: Dictionary) -> bool: return String(x["ind"]) == "fiscal")), "la cadena del jugador no vuelve a cobrar la obra")
	LiberarMotor.liberar(mc)
	var m2 := _gobierno(datos, SEMILLA + 2)
	m2.catalogo_leyes["vitrina"]["sede"]["voto"]["umbral"] = -1000.0
	var pv2 := m2.mod.sede.sede_previa("universal", _carpeta(m2, "universal"))
	var r2 := m2.mod.sede.postular("universal", _carpeta(m2, "universal"))
	_check(bool(r2["ok"]) and bool(r2["gana"]), "los Universales también se pueden ganar")
	var u2: Dictionary = m2.mod.sede.sede_en_curso()
	var cobro := 0.0
	for p in m2.estado.pendientes:
		if String(p.get("tipo", "")) == "efecto" and String(p.get("titulo", "")) == String(datos["leyes"]["vitrina"]["sede"]["tipos"]["universal"]["gana_texto"]["titulo"]):
			for x in p["efectos"]:
				cobro += -float(x["delta"]) if String(x["ind"]) == "fiscal" else 0.0
	var mostrado := float(pv2.get("gasto_mandato", pv2["gasto"]))
	_check(cobro > 0.0 and absf(cobro - mostrado * (1.0 + float(u2["sobrecosto"]))) < 0.01 and mostrado < float(pv2["gasto"]), "Universales: la hoja muestra lo que cobra este gobierno (%.2f mostrado, %.2f cobrado, %.2f en total)" % [mostrado, cobro, float(pv2["gasto"])])
	_check(not m2.estado.pendientes.any(func(p: Dictionary) -> bool: return String(p.get("evento", "")).begins_with("evt_vit_sede")), "los Universales no abren la cadena: los inaugura otro")
	_jugar(m2, 8, SEMILLA)
	_check(m2.mod.sede.linea_legado(m2.estado.ciclo).begins_with(String(datos["leyes"]["vitrina"]["sede"]["legado"]["lejana"])), "el legado dice que los inaugura otro")
	_check(String(m2.mod.sede.puede_postular()["razon"]) == "sede_ya_ganada", "con los Universales ganados no se vuelve a postular en el mandato")
	LiberarMotor.liberar(m)
	LiberarMotor.liberar(m2)


func _sin_huella(datos: Dictionary) -> void:
	## Mirar si se puede postular (abrir el panel) no cambia la partida; el ministro no pide otra candidatura; tarde no se postula.
	var a := _gobierno(datos, SEMILLA + 6)
	var b := _gobierno(datos, SEMILLA + 6)
	for _i in range(3):
		a.mod.sede.puede_postular()
	_check(a.estado.calcular_huella() == b.estado.calcular_huella() and not a.estado.extra.has("vitrina_sede"), "abrir el panel no toca la partida")
	var md: Dictionary = {}
	for e in datos["eventos"]:
		if String(e["id"]) == "evt_min_deporte":
			md = e
	_check(a.eventos._cumple_requisitos(md), "sin candidatura, el ministro puede pedir la suya")
	a.mod.sede.postular("juvenil", _carpeta(a, "juvenil"))
	_check(not a.eventos._cumple_requisitos(md), "con la candidatura del jugador, el ministro no pide otra")
	b.estado.eventos_ocurridos["evt_min_deporte"] = b.eventos.semana_abs()
	_check(String(b.mod.sede.puede_postular()["razon"]) == "sede_en_curso", "la semana en que el ministro pide su candidatura, se decide esa primero")
	b.estado.eventos_ocurridos.erase("evt_min_deporte")
	var fin := b.turnos_mandato()
	b.estado.turno_actual = fin - 20
	_check(bool(b.mod.sede.puede_postular()["ok"]) and not b.mod.sede.a_tiempo("continental") and b.mod.sede.a_tiempo("juvenil"), "a 20 semanas del final, los Continentales ya no alcanzan a abrir")
	_check(String(b.mod.sede.postular("continental", _carpeta(b, "continental"))["razon"]) == "sede_tarde", "y no se presentan")
	b.estado.turno_actual = fin - 3
	_check(String(b.mod.sede.puede_postular()["razon"]) == "sede_tarde", "a 3 semanas del final, no hay tiempo ni para el resultado")
	LiberarMotor.liberar(a)
	LiberarMotor.liberar(b)


func _elefante(datos: Dictionary) -> void:
	## Construir todo nuevo deja el riesgo de elefante blanco (evt_vit_sede_medias › ramas) por la carpeta de la sede del jugador; una
	## decisión vieja de la candidatura del ministro no lo decide; en la cadena del ministro, sí su carpeta.
	for caso in [["nuevos", -1, "evt_vit_sede_elefante"], ["remodelar", 1, "evt_vit_sede_medias"], ["desmontables", -1, ""], ["desmontables", 1, ""]]:
		var m := _gobierno(datos, SEMILLA + 7)
		m.catalogo_leyes["vitrina"]["sede"]["voto"]["umbral"] = -1000.0
		if int(caso[1]) >= 0:  # antes, el ministro perdió su candidatura con «Construir todo nuevo»
			m.estado.decisiones["evt_vit_sede_carpeta"] = int(caso[1])
		var c := _carpeta(m, "continental")
		c["recintos"] = String(caso[0])
		_check(bool(m.mod.sede.postular("continental", c)["gana"]), "%s: se gana" % caso[0])
		m.estado.eventos_ocurridos["evt_vit_sede_gana_j"] = m.eventos.semana_abs()
		m.eventos._indice()
		var llega := String(CrisisLargas.rama(m, m.eventos._por_id, "evt_vit_sede_medias").get("id", ""))
		_check(llega == String(caso[2]), "recintos %s: a los municipios llega «%s» (%s)" % [caso[0], caso[2], llega])
		if String(caso[0]) == "desmontables":  # los recintos se desarman: el capítulo pendiente no llega y no rompe la semana
			m.estado.pendientes.append({"tipo": "evento", "semana": m.eventos.semana_abs(), "origen": "prueba", "evento": "evt_vit_sede_medias"})
			var antes := int(m.estado.eventos_ocurridos.get("evt_vit_sede_medias", -1))
			m.eventos._cumplir_pendientes()
			_check(int(m.estado.eventos_ocurridos.get("evt_vit_sede_medias", -1)) == antes and not m.estado.pendientes.any(func(p: Dictionary) -> bool: return String(p.get("evento", "")) == "evt_vit_sede_medias"), "desmontables: «Tres recintos llenos» no llega y sale de los pendientes")
		LiberarMotor.liberar(m)
	for idx in [1, 0]:
		var mm := _gobierno(datos, SEMILLA + 8)
		mm.estado.decisiones["evt_vit_sede_carpeta"] = idx
		mm.estado.eventos_ocurridos["evt_vit_sede_gana"] = mm.eventos.semana_abs()
		mm.eventos._indice()
		var esperado := "evt_vit_sede_elefante" if idx == 1 else "evt_vit_sede_medias"
		_check(String(CrisisLargas.rama(mm, mm.eventos._por_id, "evt_vit_sede_medias")["id"]) == esperado, "cadena del ministro, carpeta %d: %s" % [idx, esperado])
		LiberarMotor.liberar(mm)
	var nuevos: Dictionary = datos["leyes"]["vitrina"]["sede"]["carpeta"]["recintos"]["opciones"]["nuevos"]
	var dn := HojaSede._detalle(nuevos, true)
	_check(dn.contains("elefante blanco") and not HojaSede._detalle(nuevos, false).contains("elefante blanco"), "la hoja avisa del elefante blanco cuando los juegos se abren en el mandato")
	_check(dn.contains(". Si después no hay quién los use") and dn.ends_with("elefante blanco.") and not dn.contains(", si después"), "el aviso del elefante blanco es una oración aparte (%s)" % dn)
	_check(HojaSede._detalle({"elefante": true}, true) == "Si después no hay quién los use, pueden quedar como elefante blanco.", "sin otras partes, el aviso queda solo")


func _no_se_puede(datos: Dictionary) -> void:
	var m := Partida.crear(datos, 5, _partido(datos))
	_check(String(m.mod.sede.puede_postular()["razon"]) == "sede_no_gobierno", "en la previa no se postula")
	LiberarMotor.liberar(m)
	var esc := Epoca.a_escenario(datos, Epoca.epoca_de("gob_aguirre_cerda_1938"), "gob_aguirre_cerda_1938")
	var me := Partida.crear(datos, 5, _partido(datos, esc))
	me.elegir_gabinete(me.estado.gabinete.duplicate())
	_check(String(me.mod.sede.puede_postular()["razon"]) == "sede_epoca", "en un gobierno de época no se postula")
	LiberarMotor.liberar(me)


func _replay(datos: Dictionary) -> MotorTurno:
	var m := _gobierno(datos, SEMILLA + 3)
	var m2 := _gobierno(datos, SEMILLA + 3)
	_jugar(m, 3, SEMILLA)
	_jugar(m2, 3, SEMILLA)
	m.mod.sede.postular("continental", _carpeta(m, "continental", 1))
	m2.mod.sede.postular("continental", _carpeta(m2, "continental", 1))
	_jugar(m, 30, SEMILLA)
	_jugar(m2, 30, SEMILLA)
	var st: Variant = m.estado.extra.get("vitrina_sede")
	_check(JSON.stringify(st) == JSON.stringify(m2.estado.extra.get("vitrina_sede")), "misma semilla y mismas jugadas: misma sede")
	var g: Dictionary = JSON.parse_string(JSON.stringify(m.estado.exportar_guardado(Datos.huella(datos))))
	var rep := Partida.reproducir(datos, g)
	_check(rep != null and rep.estado.calcular_huella() == m.estado.calcular_huella(), "el replay da la misma partida")
	_check(rep != null and JSON.stringify(rep.estado.extra.get("vitrina_sede")) == JSON.stringify(st), "el replay da la misma sede")
	LiberarMotor.liberar(m2)
	return m


func _primera_parte(datos: Dictionary) -> void:
	## El cobro de la primera parte sigue a la villa elegida: con residencias universitarias que ya existen no dice que la villa empieza.
	var tx: Dictionary = datos["leyes"]["vitrina"]["sede"]["textos"]
	for villa in ["vivienda_social", "residencias"]:
		var m := _gobierno(datos, SEMILLA + 9)
		m.catalogo_leyes["vitrina"]["sede"]["voto"]["umbral"] = -1000.0
		var c := _carpeta(m, "continental")
		c["villa"] = villa
		_check(bool(m.mod.sede.postular("continental", c)["gana"]), "villa %s: se gana" % villa)
		var textos: Array = m.estado.pendientes.map(func(p: Dictionary) -> String: return String(p.get("texto", "")))
		var esperado := String(tx["primera_parte_sin_villa"] if villa == "residencias" else tx["primera_parte"])
		_check(textos.has(esperado), "villa %s: la primera parte dice «%s»" % [villa, esperado])
		_check(villa != "residencias" or not textos.any(func(t: String) -> bool: return t.contains("la villa empiezan")), "residencias: no dice que la villa empieza")
		LiberarMotor.liberar(m)


func _ui(datos: Dictionary) -> void:
	for idioma in ["es", "en"]:
		Idioma.aplicar(idioma)
		for tam in [Vector2i(390, 693), Vector2i(1280, 720)]:
			root.size = tam
			Disposicion.escritorio = tam.x > tam.y
			var m := _gobierno(datos, SEMILLA + 4)
			var capa := HojasGestion.crear("vitrina", m, func(_t: String) -> void: pass, func() -> void: pass)
			root.add_child(capa)
			await process_frame
			await process_frame
			var b := capa.find_child("PostularSede", true, false) as Button
			_check(b != null and not b.disabled and b.size.y >= 44.0, "%s %s: botón para postular de 44 px" % [idioma, tam])
			if b != null:
				b.pressed.emit()
			await process_frame
			await process_frame
			var h := capa.find_child("HojaSede", true, false) as HojaSede
			_check(h != null, "%s %s: se abre la carpeta" % [idioma, tam])
			if h != null:
				var tar := h.find_child("Tarjeta", true, false) as Control
				_check(tar != null and tar.get_global_rect().end.x <= float(tam.x) + 0.5, "%s %s: la carpeta cabe" % [idioma, tam])
				var ub := h.find_child("Tipo_universal", true, false) as Button
				_check(ub != null and ub.size.y >= 44.0, "%s %s: botones de 44 px" % [idioma, tam])
				ub.pressed.emit()
				await process_frame
				_check(h.find_child("Opcion_villa_vivienda_social", true, false) != null, "%s %s: los Universales preguntan por la villa" % [idioma, tam])
				var pu := m.mod.sede.sede_previa("universal", _carpeta(m, "universal"))
				var ru := h.find_child("Resumen", true, false) as Label
				var rt := ru.text if ru else ""
				_check(rt.contains(Tema.dec(float(pu.get("gasto_mandato", -1.0)), 1)) and rt.contains(Tema.dec(float(pu["gasto"]), 1)) and rt.contains(Tema.dec(float(pu["gasto"]) - float(pu["gasto_mandato"]), 1)), "%s %s: los Universales muestran el total, lo de tu mandato y el resto (%s)" % [idioma, tam, rt])
				for falso in ["gobierno que los inaugura", "government that opens them", "lo paga", "is paid by"]:  # el juego no cobra el resto a nadie
					_check(not rt.contains(falso), "%s %s: el resto no se promete a otro gobierno («%s»)" % [idioma, tam, falso])
				if idioma == "en":
					_check(rt.begins_with("Cost of the games") and rt.contains("Your term pays") and rt.contains("outside this term"), "en: el costo de los Universales en inglés (%s)" % rt)
				var j := h.find_child("Tipo_juvenil", true, false) as Button
				j.pressed.emit()
				await process_frame
				j = h.find_child("Tipo_juvenil", true, false) as Button  # la hoja se rearma al cambiar el tipo
				_check(h.find_child("Opcion_villa_vivienda_social", true, false) == null, "%s %s: el juvenil no pregunta por la villa" % [idioma, tam])
				var res := h.find_child("Resumen", true, false) as Label
				if idioma == "en":
					_check(res != null and res.text.begins_with("Estimated cost"), "en: el resumen en inglés (%s)" % (res.text if res else ""))
					_check(j.text.contains("Youth World Cup"), "en: el tipo en inglés (%s)" % j.text)
				var pres := h.find_child("Presentar", true, false) as Button
				pres.pressed.emit()
				await process_frame
				await process_frame
				_check(not m.mod.sede.sede_en_curso().is_empty(), "%s %s: presentar deja la candidatura en curso" % [idioma, tam])
				var est := capa.find_child("EstadoSede", true, false) as Label
				_check(est != null and b.disabled, "%s %s: el panel se pone al día" % [idioma, tam])
				if idioma == "en" and est != null:
					_check(est.text.begins_with("You bid to host the Youth World Cup"), "en: el estado en inglés (%s)" % est.text)
			capa.free()
			LiberarMotor.liberar(m)
	Idioma.aplicar("es")


func _correr() -> void:
	var datos := Datos.cargar_todo()
	_datos(datos)
	_postular(datos)
	_ganar(datos)
	_no_se_puede(datos)
	_sin_huella(datos)
	_elefante(datos)
	_primera_parte(datos)
	var m := _replay(datos)
	await _ui(datos)
	LiberarMotor.liberar(m)
	print("SEDE: ", "OK" if _fallos == 0 else "FALLO", " (%d fallos)" % _fallos)
	quit(1 if _fallos > 0 else 0)
