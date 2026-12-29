extends SceneTree
## Ronda 16 (dueño, 22-dic-2026: «tambien profunidzar en mecanicas»): (a) facciones de tu partido: lealtad que se mueve con tus cartas,
## leyes, giras y socios; díscolos que dejan de contarse como tuyos en el Congreso; demandas; quiebre y reconciliación; decisiones con
## costo y enfriamiento. (b) Banco Central: el gasto mueve las expectativas y la inflación; la tasa trimestral sigue a la regla y al sesgo
## del Consejo; presión pública, reunión reservada, ancla fiscal (cumplida y rota) y nombramiento de consejeros con voto del Senado.
## Replay idéntico, prensa y rival leen los hechos nuevos, y las hojas caben a 390 y 1280 px.

var _fallos := 0


func _check(c: bool, msg: String) -> void:
	if not c:
		print("FALLO FACCIONES_BANCO: ", msg)
		_fallos += 1


func _init() -> void:
	var datos := Datos.cargar_todo()
	_facciones_basico(datos)
	_facciones_lideres(datos)
	_facciones_discolos(datos)
	_facciones_decisiones(datos)
	_facciones_quiebre(datos)
	_facciones_demanda(datos)
	_banco_expectativas(datos)
	_banco_presion_reunion(datos)
	_banco_ancla(datos)
	_banco_consejo(datos)
	_prensa_rival(datos)
	_replay(datos)
	await _interfaz(datos)
	print("test_facciones_banco: ", "OK" if _fallos == 0 else "%d fallos" % _fallos)
	quit(1 if _fallos > 0 else 0)


func _gob(datos: Dictionary, semilla: int, hasta_turno: int) -> MotorTurno:
	var m := AyudaV2.gobierno(datos, semilla)
	m.mod.agendas.cargar(datos["elenco_ampliado"])
	while m.estado.turno_actual < hasta_turno and m.estado.etapa == "gobierno":
		m.terminar_turno()
	return m


func _carta_de(m: MotorTurno, cat: String) -> Dictionary:
	for c in m.catalogo_cartas:
		if String(c["categoria"]) == cat:
			return c
	return {}


func _facciones_basico(datos: Dictionary) -> void:
	var m := _gob(datos, 161, 3)
	var fc := m.mod.facc
	_check(fc.activo() and not fc.estado().is_empty(), "las facciones existen en gobierno con escaños propios")
	var s := FaccionesPartido.escanos_propios(m.estado, m.catalogo_leyes)
	var suma := PackedInt32Array([0, 0])
	for i in range(3):
		var e := fc.escanos(i)
		suma[0] += e[0]
		suma[1] += e[1]
	_check(suma == s and s[1] > 0, "las tres facciones se reparten tus escaños propios (%s = %s)" % [str(suma), str(s)])
	var lista := fc.lista()
	_check(lista.size() == 3 and lista.all(func(f: Dictionary) -> bool: return float(f["l"]) > 0.0), "la lista trae las tres facciones con su lealtad")
	var st := fc.estado()
	var cat_doc := String((fc.gustos(0)["gusta"] as Array)[0])
	var cat_mal := String((fc.gustos(0)["disgusta"] as Array)[0])
	var l0 := float(st["f"][0]["l"])
	var c_bien := _carta_de(m, cat_doc)
	for _i in range(3):
		m.estado.registrar_accion("carta", {"id": c_bien["id"], "costo": 1, "ministro": "", "region": "", "delegada": false})
	m.terminar_turno()
	var l1 := float(fc.estado()["f"][0]["l"])
	var c_mal := _carta_de(m, cat_mal)
	for _i in range(3):
		m.estado.registrar_accion("carta", {"id": c_mal["id"], "costo": 1, "ministro": "", "region": "", "delegada": false})
	m.terminar_turno()
	var l2 := float(fc.estado()["f"][0]["l"])
	_check(l1 - l0 > (l2 - l1) and l2 < l1, "la doctrinaria sube con cartas de %s y baja con las de %s (%.1f → %.1f → %.1f)" % [cat_doc, cat_mal, l0, l1, l2])
	var p0 := float(fc.estado()["f"][1]["l"])
	m.estado.registrar_accion("votacion", {"carta": c_bien["id"], "aprobada": false})
	m.estado.registrar_accion("votacion", {"carta": c_bien["id"], "aprobada": false})
	m.terminar_turno()
	_check(float(fc.estado()["f"][1]["l"]) < p0, "la pragmática baja con leyes rechazadas")


func _facciones_lideres(datos: Dictionary) -> void:
	## n.º 52: los líderes salen por sorteo con la semilla; estables en la partida, distintos entre partidas y sin repetir a nadie.
	var nombres := {}
	for l in datos["leyes"]["facciones"]["lideres"].values():
		for f in l:
			_check((f as Array).size() >= 5 and (f as Array).filter(func(x: Dictionary) -> bool: return x["genero"] == "f").size() in [2, 3], "varias personas por facción, parejo entre mujeres y hombres")
			for x in f:
				_check(not nombres.has(x["nombre"]), "%s sale una sola vez" % x["nombre"])
				nombres[x["nombre"]] = true
	var m := _gob(datos, 1601, 1)
	var fc := m.mod.facc
	var vistos: Array[Dictionary] = [{}, {}, {}]
	for semilla in 60:
		m.estado.semilla = semilla
		for i in 3:
			vistos[i][fc.lider(i)["nombre"]] = true
			_check(fc.lider(i) == fc.lider(i), "estable")
			var cara := PersonajePixel.new()
			PanelFacciones.vestir_cara(cara, fc.lider(i))
			var fem := String(fc.lider(i)["genero"]) == "f"
			_check(RostroRasgos.presentacion(cara.pistas) == (1 if fem else 0), "el retrato sigue el género del líder")
			cara.free()
	_check(vistos.all(func(v: Dictionary) -> bool: return v.size() == 5), "todas las personas pueden salir (%s)" % str(vistos.map(func(v: Dictionary) -> int: return v.size())))
	m.estado.partido[ReglasGuardado.MARCA] = ReglasGuardado.GABINETE - 1
	_check(fc.lider(0) == datos["leyes"]["facciones"]["lideres"][fc.lado()][0][0], "una partida de antes conserva a sus líderes")


func _facciones_discolos(datos: Dictionary) -> void:
	var m := _gob(datos, 162, 3)
	var fc := m.mod.facc
	var b0 := m.legal._bases(m.estado)
	var cam0 := m.legal.composicion(m.estado, true)
	var st := fc.estado()
	for f in st["f"]:
		f["l"] = 10.0
	fc._recalcular(st)
	var d := fc.total_discolos()
	_check(d[0] > 0 and d[1] > 0, "con lealtad baja hay díscolos en las dos cámaras (%s)" % str(d))
	var b1 := m.legal._bases(m.estado)
	_check(int(b1["sen"]) < int(b0["sen"]) and int(b1["dip"]) < int(b0["dip"]), "los díscolos restan votos esperados (%s → %s)" % [str(b0), str(b1)])
	var cam1 := m.legal.composicion(m.estado, true)
	_check(int(cam1["propios"]) == int(cam0["propios"]) - d[0], "la composición de la Cámara los saca de tu bancada")
	_check(FaccionesPartido.discolos(m.estado, 1) == d[1], "MotorLegal lee los díscolos del Senado")
	m.estado.etapa = "oposicion"
	_check(FaccionesPartido.discolos(m.estado, 0) == 0, "fuera del gobierno no hay díscolos")
	m.estado.etapa = "gobierno"


func _facciones_decisiones(datos: Dictionary) -> void:
	var cfg: Dictionary = datos["leyes"]["facciones"]["acciones"]
	var m := _gob(datos, 163, 3)
	var fc := m.mod.facc
	m.estado.pa_actual = 5
	var l0 := float(fc.estado()["f"][2]["l"])
	var r := fc.decidir("territorial", "escuchar")
	_check(bool(r["ok"]) and m.estado.pa_actual == 5 - int(cfg["escuchar"]["movimientos"]), "escuchar cuesta movimientos: %s" % str(r))
	_check(float(fc.estado()["f"][2]["l"]) > l0, "escuchar sube la lealtad")
	_check(String(fc.decidir("territorial", "escuchar")["razon"]) == "faccion_reciente", "escuchar tiene enfriamiento")
	m.estado.indicadores["capital"] = 50.0
	var otros0 := float(fc.estado()["f"][0]["l"])
	var c0 := m.estado.ind("capital")
	r = fc.decidir("pragmatica", "cargo")
	_check(bool(r["ok"]) and m.estado.ind("capital") < c0, "un cargo cuesta capital")
	_check(float(fc.estado()["f"][0]["l"]) < otros0, "un cargo para una facción pone celosas a las demás")
	var st := fc.estado()
	st["f"][0]["l"] = 20.0
	fc._recalcular(st)
	var d0 := fc.discolos_de(0)
	r = fc.decidir("doctrinaria", "disciplinar")
	_check(bool(r["ok"]), "se puede disciplinar")
	var d1 := fc.discolos_de(0)
	_check(d1[0] < d0[0] or d0[0] == 0, "disciplinar alinea a parte de los díscolos por unas semanas (%s → %s)" % [str(d0), str(d1)])
	_check(String(fc.decidir("doctrinaria", "reconciliar")["razon"]) == "faccion_sin_quiebre", "no se reconcilia sin quiebre")
	_check(String(fc.decidir("nada", "escuchar")["razon"]) == "faccion_no_disponible", "facción inexistente")


func _facciones_quiebre(datos: Dictionary) -> void:
	var q: Dictionary = datos["leyes"]["facciones"]["quiebre"]
	var m := _gob(datos, 164, 3)
	var fc := m.mod.facc
	var co0 := m.estado.ind("cohesion")
	for _i in range(int(q["semanas_bajo"]) + 1):
		fc.estado()["f"][0]["l"] = 0.0
		m.terminar_turno()
	var st := fc.estado()
	_check(int(st["f"][0]["q"]) > m.eventos.semana_abs(), "bajo el umbral por %d semanas la facción rompe" % int(q["semanas_bajo"]))
	_check(fc.discolos_de(0) == fc.escanos(0), "tras el quiebre todos sus escaños son díscolos")
	_check(m.estado.ind("cohesion") < co0, "el quiebre baja la cohesión")
	var qa: Array = m.estado.registro_acciones.filter(func(a: Dictionary) -> bool: return String(a["tipo"]) == "faccion" and String(a["detalle"]["fase"]) == "quiebre")
	_check(qa.size() == 1 and String(qa[0]["detalle"]["prensa"]) == "ruptura_coalicion", "el quiebre queda como noticia")
	_check(String(fc.decidir("doctrinaria", "escuchar")["razon"]) == "faccion_rota", "con la facción rota no se la puede escuchar")
	m.estado.indicadores["capital"] = 50.0
	var r := fc.decidir("doctrinaria", "reconciliar")
	_check(bool(r["ok"]) and int(fc.estado()["f"][0]["q"]) == 0, "reconciliar termina el quiebre")
	_check(fc.discolos_de(0)[0] < fc.escanos(0)[0], "tras reconciliarse vuelve parte de la bancada")


func _facciones_demanda(datos: Dictionary) -> void:
	var dm: Dictionary = datos["leyes"]["facciones"]["demandas"]
	var m := _gob(datos, 165, 2)
	var fc := m.mod.facc
	var abierta := false
	for _i in range(int(dm["cada"]) + 2):
		m.terminar_turno()
		if fc.lista().any(func(f: Dictionary) -> bool: return not (f["dem"] as Dictionary).is_empty()):
			abierta = true
			break
	_check(abierta, "alguna facción hace una demanda en %d semanas" % int(dm["cada"]))
	var f: Dictionary = {}
	for x in fc.lista():
		if not (x["dem"] as Dictionary).is_empty():
			f = x
	var i := FaccionesPartido.IDS.find(String(f["id"]))
	var l0 := float(fc.estado()["f"][i]["l"])
	fc.estado()["f"][i]["dem"]["hasta"] = m.eventos.semana_abs() - 1  # vence ya, sin cumplirse
	fc.estado()["f"][i]["dem"]["t"] = "region"
	m.terminar_turno()
	_check(float(fc.estado()["f"][i]["l"]) < l0, "una demanda vencida baja la lealtad")
	_check(m.estado.registro_acciones.any(func(a: Dictionary) -> bool: return String(a["tipo"]) == "faccion" and String(a["detalle"]["fase"]) == "demanda_vencida"), "queda registrada como vencida")


func _banco_expectativas(datos: Dictionary) -> void:
	var m := _gob(datos, 171, 3)
	var bc := m.mod.bc
	_check(bc.activo() and not bc.estado().is_empty(), "el Banco Central existe desde la segunda semana de gobierno")
	var e0 := float(bc.estado()["exp"])
	var cara := {}
	for c in m.catalogo_cartas:
		if m.legal.costo_fiscal_carta(c) >= 2.0:
			cara = c
			break
	for _i in range(4):
		m.estado.registrar_accion("carta", {"id": cara["id"], "costo": 1, "ministro": "", "region": "", "delegada": false})
	var inf0 := m.economia.valor("inflacion")
	m.terminar_turno()
	_check(float(bc.estado()["exp"]) > e0, "gastar mucho en una semana sube las expectativas (%.2f → %.2f)" % [e0, float(bc.estado()["exp"])])
	bc.estado()["exp"] = 2.5
	_check(bc.paso_regla() > 0.0, "con expectativas desancladas la regla sube la tasa (%.2f)" % bc.paso_regla())
	bc.estado()["exp"] = 0.0
	m.economia.ajustar({"inflacion": 1.5 - m.economia.valor("inflacion"), "tasa": 6.0 - m.economia.valor("tasa")})
	_check(bc.paso_regla() < 0.0, "con inflación bajo la meta y tasa alta la regla baja la tasa")
	_check(inf0 > 0.0, "inflación leída")
	var ap0 := m.estado.ind("aprobacion")
	var t0 := m.economia.valor("tasa")
	var semanas := 0
	var hubo := false
	while semanas < 15 and not hubo:
		m.terminar_turno()
		semanas += 1
		hubo = (bc.estado()["rpm"] as Array).size() > 0
	_check(hubo, "hay reunión de tasa con el informe trimestral")
	var u: Dictionary = bc.estado()["rpm"][-1]
	_check(float(u["paso"]) < 0.0 and m.economia.valor("tasa") < t0, "el Consejo baja la tasa cuando la regla lo pide (%s)" % str(u))
	_check(ap0 > -1.0, "aprobación leída")


func _banco_presion_reunion(datos: Dictionary) -> void:
	var cfg: Dictionary = datos["leyes"]["banco_central"]["acciones"]
	var m := _gob(datos, 172, 3)
	var bc := m.mod.bc
	m.estado.pa_actual = 5
	var r := bc.decidir("reunion")
	_check(bool(r["ok"]) and not (bc.estado()["senal"] as Dictionary).is_empty(), "la reunión reservada adelanta la decisión del Consejo")
	_check(m.estado.pa_actual == 5 - int(cfg["reunion"]["movimientos"]), "la reunión cuesta un movimiento")
	_check(String(bc.decidir("reunion")["razon"]) == "bc_reciente", "una reunión por trimestre")
	var cr0 := float(bc.estado()["cred"])
	var dol0 := m.economia.valor("dolar")
	var ap0 := m.estado.ind("aprobacion")
	r = bc.decidir("presion")
	_check(bool(r["ok"]) and float(bc.estado()["cred"]) < cr0, "presionar baja tu credibilidad ante el Banco")
	_check(m.economia.valor("dolar") > dol0 and m.estado.ind("aprobacion") > ap0, "la presión aplaude hoy y sube el dólar")
	for k in bc.estado()["cons"]:
		k["p"] = "paloma"
	var base := bc.paso_regla()
	_check(is_equal_approx(bc.paso_con_presion(base), base - float(cfg["presion"]["baja_palomas"])), "un Consejo de palomas cede ante la presión")
	for k in bc.estado()["cons"]:
		k["p"] = "halcon"
	_check(is_equal_approx(bc.paso_con_presion(base), base + float(cfg["presion"]["sube_halcones"])), "un Consejo halcón sube para mostrar independencia")


func _banco_ancla(datos: Dictionary) -> void:
	var cfg: Dictionary = datos["leyes"]["banco_central"]["acciones"]["ancla"]
	var m := _gob(datos, 173, 3)
	var bc := m.mod.bc
	m.estado.indicadores["capital"] = 50.0
	var e0 := float(bc.estado()["exp"])
	var r := bc.decidir("ancla")
	_check(bool(r["ok"]) and float(bc.estado()["exp"]) < e0 + 1e-9, "el ancla fiscal baja las expectativas")
	_check(String(bc.decidir("ancla")["razon"]) in ["bc_reciente", "bc_ancla_vigente"], "no hay dos anclas a la vez")
	var cara := {}
	for c in m.catalogo_cartas:
		if m.legal.costo_fiscal_carta(c) > float(cfg["tope_gasto"]):
			cara = c
			break
	m.estado.registrar_accion("carta", {"id": cara["id"], "costo": 1, "ministro": "", "region": "", "delegada": false})
	var cr0 := float(bc.estado()["cred"])
	m.terminar_turno()
	_check((bc.estado()["ancla"] as Dictionary).is_empty() and float(bc.estado()["cred"]) < cr0, "gastar sobre el tope rompe el ancla y cuesta credibilidad")
	_check(m.estado.registro_acciones.any(func(a: Dictionary) -> bool: return String(a["tipo"]) == "banco_central" and String(a["detalle"]["fase"]) == "ancla_rota"), "el ancla rota queda registrada")
	var m2 := _gob(datos, 174, 3)
	m2.estado.indicadores["capital"] = 50.0
	m2.mod.bc.decidir("ancla")
	m2.mod.bc.estado()["ancla"]["hasta"] = m2.eventos.semana_abs()
	m2.mod.bc.estado()["ancla"]["tope"] = 1000.0
	m2.terminar_turno()
	_check((m2.mod.bc.estado()["ancla"] as Dictionary).is_empty() and m2.estado.registro_acciones.any(func(a: Dictionary) -> bool: return String(a["tipo"]) == "banco_central" and String(a["detalle"]["fase"]) == "ancla_cumplida"), "llegar al plazo cumple el ancla")


func _banco_consejo(datos: Dictionary) -> void:
	var m := _gob(datos, 175, 3)
	var bc := m.mod.bc
	_check(String(bc.verificar("nombrar", "tecnico")["razon"]) == "bc_sin_vacante", "sin cupo vencido no se nombra")
	bc.estado()["cons"][0]["fin"] = m.eventos.semana_abs()
	m.terminar_turno()
	var vac: Dictionary = bc.estado()["vac"]
	_check(not vac.is_empty() and (vac["cands"] as Dictionary).size() == 3, "al vencer un consejero se abre el cupo con tres candidaturas")
	m.estado.indicadores["capital"] = 50.0
	var p := bc.prob_senado()
	_check(p > 0.0 and p <= 1.0, "el Senado tiene una probabilidad de aprobarlo (%.2f)" % p)
	var r := bc.decidir("nombrar", "paloma")
	_check(bool(r["ok"]), "se propone a la paloma: %s" % str(r))
	if bool(r["aprobado"]):
		_check(String(bc.estado()["cons"][0]["p"]) == "paloma" and (bc.estado()["vac"] as Dictionary).is_empty(), "aprobada, la paloma ocupa el cupo")
	else:
		_check((bc.estado()["vac"]["probados"] as Array).has("paloma") and String(bc.verificar("nombrar", "paloma")["razon"]) == "bc_perfil_invalido", "rechazada, no se puede volver a proponer")
	var m3 := _gob(datos, 176, 3)
	m3.mod.bc.estado()["cons"][1]["fin"] = m3.eventos.semana_abs()
	m3.terminar_turno()
	for _i in range(int(datos["leyes"]["banco_central"]["consejo"]["plazo_nombrar"]) + 2):
		m3.terminar_turno()
	_check((m3.mod.bc.estado()["vac"] as Dictionary).is_empty() and String(m3.mod.bc.estado()["cons"][1]["p"]) == "tecnico", "sin propuesta en el plazo, lo ocupa un técnico")
	var m4 := _gob(datos, 177, 3)
	m4.mod.bc.estado()["cons"][0]["fin"] = m4.eventos.semana_abs()
	m4.terminar_turno()
	var st4 := m4.mod.facc.estado()
	for f in st4["f"]:
		f["l"] = 0.0
	m4.mod.facc._recalcular(st4)
	_check(m4.mod.bc.prob_senado() <= p + 1e-9, "tus díscolos no suben la probabilidad del Senado")


func _prensa_rival(datos: Dictionary) -> void:
	var m := _gob(datos, 178, 3)
	var desde := m.estado.registro_acciones.size()
	m.estado.registrar_accion("banco_central", {"fase": "presion", "prensa": "traspie", "ref": "@bc_presion"})
	m.estado.registrar_accion("faccion", {"fase": "quiebre", "f": "doctrinaria", "prensa": "ruptura_coalicion", "ref": "Ala doctrinaria"})
	var hs := HechosPrensa.leer(m, desde, {})
	_check(hs.any(func(h: Dictionary) -> bool: return String(h["tipo"]) == "traspie" and String(h["ref"]) == "@bc_presion"), "la prensa lee la presión al Banco")
	_check(hs.any(func(h: Dictionary) -> bool: return String(h["tipo"]) == "ruptura_coalicion"), "la prensa lee el quiebre de una facción")
	var f0 := m.mod.nemesis.fuerza()
	m.terminar_turno()
	var causas: Array = m.mod.nemesis.causas()
	_check(causas.any(func(c: Dictionary) -> bool: return String(c["clave"]) == "quiebre") and causas.any(func(c: Dictionary) -> bool: return String(c["clave"]) == "presion_bc"), "el rival lee el quiebre y la presión: %s" % str(causas))
	_check(m.mod.nemesis.fuerza() > f0 - 5.0, "el rival no cae con tus errores")
	var lin: Dictionary = FichasPersonajes.lineas()["nemesis"]
	_check(lin["prensa"].has("quiebre") and lin["muro"].has("presion_bc") and lin["muro"].has("ancla_rota"), "el rival tiene frases para los hechos nuevos")


func _replay(datos: Dictionary) -> void:
	var resp: Array[Dictionary] = []
	for pr in datos["ideologia"]["preguntas"]:
		resp.append(pr["opciones"][0])
	var rng := RandomNumberGenerator.new()
	var m: MotorTurno = null
	for s in range(6600, 6620):
		rng.seed = s
		var x := Partida.crear(datos, s, GeneradorPartido.construir_partido("Fac", "FAC", "metropolitana", resp, datos["ideologia"]))
		Bots.jugar_previa(x)
		for _s in range(int(datos["leyes"]["hemiciclo"]["semanas_campana"])):
			Bots.jugar_turno(x, "codicioso", rng)
			x.terminar_turno()
		if Bots.elegir(x, datos, "codicioso", rng) and x.estado.etapa == "gobierno":
			m = x
			break
	_check(m != null, "llega al gobierno para el replay")
	if m == null:
		return
	var hechas := 0
	for i in range(60):
		if m.estado.etapa != "gobierno":
			break
		if i == 3:
			hechas += 1 if bool(m.mod.bc.decidir("reunion")["ok"]) else 0
		if i == 5:
			hechas += 1 if bool(m.mod.facc.decidir("territorial", "escuchar")["ok"]) else 0
		if i == 7:
			hechas += 1 if bool(m.mod.bc.decidir("ancla")["ok"]) else 0
		if i == 20:
			hechas += 1 if bool(m.mod.bc.decidir("presion")["ok"]) else 0
		if i == 24:
			hechas += 1 if bool(m.mod.facc.decidir("doctrinaria", "disciplinar")["ok"]) else 0
		if i == 45:
			for p in BancoCentral.PERFILES:
				if bool(m.mod.bc.verificar("nombrar", p)["ok"]):
					hechas += 1 if bool(m.mod.bc.decidir("nombrar", p)["ok"]) else 0
					break
		Bots.jugar_turno(m, "humano", rng)
		m.terminar_turno()
	_check(hechas >= 4, "la partida tomó decisiones de facciones y del Banco (%d)" % hechas)
	var g: Dictionary = JSON.parse_string(JSON.stringify(m.estado.exportar_guardado(Datos.huella(datos))))
	_check(ValidarGuardado.guardado_valido(g), "el guardado es válido")
	var re := Partida.reproducir(datos, g)
	_check(re != null and re.estado.calcular_huella() == m.estado.calcular_huella(), "el replay con facciones y Banco Central es idéntico")
	if re != null:
		_check(str(re.estado.extra.get("facc", {})) == str(m.estado.extra.get("facc", {})), "mismas facciones tras el replay")
		_check(str(re.estado.extra.get("bc", {})) == str(m.estado.extra.get("bc", {})), "mismo Banco Central tras el replay")


func _interfaz(datos: Dictionary) -> void:
	var m := _gob(datos, 179, 6)
	var st := m.mod.facc.estado()
	st["f"][0]["l"] = 20.0
	m.mod.facc._recalcular(st)
	m.mod.bc.estado()["cons"][0]["fin"] = m.eventos.semana_abs()
	m.terminar_turno()
	for tam in [Vector2(390, 844), Vector2(1280, 720)]:
		root.size = Vector2i(tam)
		for panel in [PanelFacciones.crear(m, Callable()), PanelBancoCentral.crear(m, Callable())]:
			root.add_child(panel)
			await process_frame
			await process_frame
			var t := (panel as Control).find_child("Tarjeta", true, false) as Control
			_check(t != null and t.get_combined_minimum_size().x <= tam.x, "%s cabe en %d px (%.0f)" % [panel.name, int(tam.x), t.get_combined_minimum_size().x if t != null else -1.0])
			for b in (panel as Control).find_children("*", "Button", true, false):
				if (b as Button).visible:
					_check((b as Button).get_combined_minimum_size().y >= 44.0, "botón táctil en %s: %s" % [panel.name, (b as Button).name])
			panel.queue_free()
			await process_frame
	var pf := PanelFacciones.crear(m, Callable())
	root.add_child(pf)
	await process_frame
	m.estado.pa_actual = 5
	var l0 := float(m.mod.facc.estado()["f"][2]["l"])
	(pf.find_child("Escuchar_territorial", true, false) as Button).pressed.emit()
	await process_frame
	_check(float(m.mod.facc.estado()["f"][2]["l"]) > l0, "el botón «Escuchar» de la hoja escucha a la facción")
	pf.queue_free()
	var pb := PanelBancoCentral.crear(m, Callable())
	root.add_child(pb)
	await process_frame
	_check(pb.find_child("Nombrar_tecnico", true, false) != null, "con un cupo abierto la hoja ofrece las candidaturas")
	_check(pb.find_child("Expectativas", true, false) != null, "la hoja muestra las expectativas")
	pb.queue_free()
	var areas := Despacho.areas(m)
	_check(areas.any(func(a: Dictionary) -> bool: return String(a["id"]) == "facciones") and areas.any(func(a: Dictionary) -> bool: return String(a["id"]) == "banco_central"), "el Despacho ofrece facciones y Banco Central")
	_check(not Despacho.frases(m, "facciones").is_empty() and not Despacho.frases(m, "banco_central").is_empty(), "el Despacho tiene frases para las dos áreas")
