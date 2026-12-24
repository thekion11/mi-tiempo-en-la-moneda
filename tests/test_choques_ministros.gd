extends SceneTree
## Gabinete vivo (dueño, 16-dic-2026, «Súmalas todas»: «que los ministros renuncien o se peleen entre ellos según tu aprobación, para que
## el gabinete se sienta vivo»): presión de la aprobación baja sobre la lealtad de los ministros (y arcos de renuncia que sí llegan);
## choques entre dos ministros más probables con la aprobación baja y con más partidos; nada antes de primera_semana; el aviso trae las
## dos caras y cinco cartas; consecuencias de respaldar (y portazo si es duro), mediar, sacar a ambos y dejarlo pasar (también al vencer
## el plazo, que cuenta como golpe para la crisis de gabinete); replay idéntico; partidas de bots sin romperse; la escena se arma con las
## dos caras y sin desbordes a 390 y 1280 px.
## R14-equilibrio (23-dic-2026): los umbrales de aprobación de los choques son relativos al equilibrio del juego (EquilibrioAprobacion.nivel),
## así que la prueba fija la aprobación relativa a ese nivel: «alta» = equilibrio + 30 o + 20, «baja» = equilibrio − 18 (antes 25 y 22
## con el equilibrio cerca de 55 y umbrales absolutos), y la de la partida del replay, equilibrio − 13 sobre la línea de crisis (antes 35).

var _fallos := 0


func _check(c: bool, msg: String) -> void:
	if not c:
		print("FALLO CHOQUES_MINISTROS: ", msg)
		_fallos += 1


func _init() -> void:
	var datos := Datos.cargar_todo()
	_probabilidad(datos)
	_presion(datos)
	_abre_y_aviso(datos)
	_opciones(datos)
	_vence(datos)
	_replay(datos)
	_bots(datos)
	await _interfaz(datos)
	print("test_choques_ministros: ", "OK" if _fallos == 0 else "%d fallos" % _fallos)
	quit(1 if _fallos > 0 else 0)


func _cfg(datos: Dictionary) -> Dictionary:
	return datos["leyes"]["choques_ministros"]


func _gob(datos: Dictionary, semilla: int, hasta_turno: int) -> MotorTurno:
	var m := AyudaV2.gobierno(datos, semilla)
	while m.estado.turno_actual < hasta_turno and m.estado.etapa == "gobierno":
		_aprobacion(m, _eq(m, 20.0))
		m.terminar_turno()
	return m


func _aprobacion(m: MotorTurno, v: float) -> void:
	m.fx.sumar_ind("aprobacion", v - m.estado.ind("aprobacion"))


func _eq(m: MotorTurno, rel: float) -> float:
	## Aprobación a `rel` puntos del equilibrio del juego, nunca bajo la línea de crisis + 3: con el ancla de main (19, PR #276) el
	## equilibrio queda en 26 y «−18» caería en crisis, donde el gobierno ya no tiene gabinete que choque.
	return maxf(EquilibrioAprobacion.umbral(m.catalogo_leyes, rel), m.piso.umbral_crisis(float(m.catalogo_leyes["dinamica"]["umbral_crisis_aprobacion"])) + 3.0)


func _hasta_choque(m: MotorTurno, aprob: float, max_semanas: int = 40) -> Dictionary:
	## Pasa semanas con la aprobación fija hasta que se abre un choque.
	for _i in range(max_semanas):
		if not m.mod.choques.pendiente().is_empty() or m.estado.etapa != "gobierno":
			break
		_aprobacion(m, aprob)
		m.terminar_turno()
	return m.mod.choques.pendiente()


func _probabilidad(datos: Dictionary) -> void:
	var m := _gob(datos, 41, 3)
	var ch := m.mod.choques
	_aprobacion(m, _eq(m, 30.0))
	var alta := ch.probabilidad()
	_aprobacion(m, _eq(m, -18.0))
	var baja := ch.probabilidad()
	_check(baja > alta * 3.0, "con la aprobación baja los choques son mucho más probables (%.3f vs %.3f)" % [baja, alta])
	_check(baja <= float(_cfg(datos)["prob"]["tope"]) + 1e-9, "la probabilidad respeta su tope")
	_check(ch.partidos_en_gabinete() >= 1, "el gabinete tiene ministros con partido")
	# nada antes de primera_semana aunque la aprobación esté por el suelo
	var m2 := AyudaV2.gobierno(datos, 42)
	for _i in range(int(_cfg(datos)["primera_semana"]) - 2):
		_aprobacion(m2, _eq(m2, -18.0))
		m2.terminar_turno()
	_check(m2.mod.choques.pendiente().is_empty() and not m2.estado.registro_acciones.any(func(a: Dictionary) -> bool: return String(a["tipo"]) == "choque_ministros"),
		"no hay choques antes de la semana %d" % int(_cfg(datos)["primera_semana"]))
	# duro: con la aprobación muy baja siempre; entre partidos distintos ya con la aprobación algo baja
	var cand := ch.candidatos()
	_check(not cand.is_empty(), "hay parejas posibles para chocar (%s)" % str(cand.keys()))
	_check(cand.has("presupuesto") and String(cand["presupuesto"][0]) == m.gabinete.de_ministerio("min_hacienda"), "Hacienda es uno de los del choque por presupuesto")
	if cand.has("coalicion"):
		var a := String(cand["coalicion"][0])
		var b := String(cand["coalicion"][1])
		_check(ch.distintos(a, b), "la pareja de coalición es de partidos distintos")
		_aprobacion(m, (ch.umbral_duro(false) + ch.umbral_duro(true)) * 0.5)
		_check(ch.es_duro(a, b), "entre partidos distintos el choque es duro antes")
	_aprobacion(m, ch.umbral_duro(true) + 5.0)
	_check(not ch.es_duro(String(cand["presupuesto"][0]), String(cand["presupuesto"][1])), "con la aprobación aceptable el choque es leve")


func _presion(datos: Dictionary) -> void:
	## La aprobación baja desgasta la lealtad y la relación de los ministros; con la aprobación alta, no.
	var sube := _gob(datos, 51, 6)
	var baja := _gob(datos, 51, 6)
	for _i in range(16):
		_aprobacion(sube, _eq(sube, 20.0))
		_aprobacion(baja, _eq(baja, -18.0))
		sube.terminar_turno()
		baja.terminar_turno()
	var ls := 0.0
	var lb := 0.0
	var rs := 0.0
	var rb := 0.0
	for id in baja.estado.gabinete:
		if not sube.estado.gabinete.has(id):
			continue
		ls += float(sube.mod.profundidad.estado_de(id)["lealtad"])
		lb += float(baja.mod.profundidad.estado_de(id)["lealtad"])
		rs += float(sube.mod.profundidad.estado_de(id)["relacion"])
		rb += float(baja.mod.profundidad.estado_de(id)["relacion"])
	_check(lb < ls - 10.0, "la aprobación baja desgasta la lealtad del gabinete (%.0f vs %.0f)" % [lb, ls])
	_check(rb < rs - 20.0, "y su relación contigo (%.0f vs %.0f)" % [rb, rs])
	# las renuncias por lealtad llegan de verdad con la aprobación por el suelo
	var ren := 0
	for sd in [61, 62, 63]:
		var m := _gob(datos, sd, 6)
		for _i in range(60):
			if m.estado.etapa != "gobierno":
				break
			_aprobacion(m, _eq(m, -18.0))
			m.terminar_turno()
		ren += m.estado.registro_acciones.filter(func(a: Dictionary) -> bool: return String(a["tipo"]) == "personaje_arco" and String(a["detalle"].get("arco", "")) == "renuncia" and String(a["detalle"].get("fase", "")) == "abre").size()
	_check(ren >= 2, "con la aprobación hundida los ministros presentan su renuncia (%d en 3 partidas)" % ren)


func _abre_y_aviso(datos: Dictionary) -> void:
	var m := _gob(datos, 71, int(_cfg(datos)["primera_semana"]))
	var p := _hasta_choque(m, _eq(m, -18.0))
	_check(not p.is_empty(), "con la aprobación baja se abre un choque")
	if p.is_empty():
		return
	_check(m.estado.gabinete.has(String(p["a"])) and m.estado.gabinete.has(String(p["b"])) and p["a"] != p["b"], "dos ministros distintos del gabinete")
	_check(bool(p["duro"]), "con la aprobación hundida (equilibrio − 18) el choque es duro")
	var ev: Dictionary = {}
	for e in m.ultimos_eventos:
		if String(e.get("id", "")) == String(p["id"]):
			ev = e
	_check(not ev.is_empty(), "el choque llega como aviso de la semana")
	if ev.is_empty():
		return
	_check((ev["opciones"] as Array).size() == 5, "cinco cartas: respaldar a uno u otro, mediar, sacar a ambos, dejarlo pasar")
	_check(String(ev["choque"]["a"]["id"]) == String(p["a"]) and String(ev["choque"]["b"]["nombre"]) != "", "la escena trae a los dos con nombre")
	_check(String(ev["choque"]["a"]["linea"]) != "" and String(ev["choque"]["b"]["linea"]) != "", "cada uno dice algo")
	_check(not String(ev["titulo"]).contains("{") and not String(ev["descripcion"]).contains("{"), "sin marcadores sin llenar: %s" % ev["titulo"])
	_check(String(ev["descripcion"]).length() <= 260 and String(ev["choque"]["nota"]).length() <= 260, "textos de a lo más 260 caracteres")
	_check(String(ev["opciones"][0]["texto"]).contains(String(ev["choque"]["a"]["nombre"])), "la primera carta respalda al primero por su nombre")
	var leve := m.mod.choques.efectos_opcion("respaldar_a", false)
	var duro := m.mod.choques.efectos_opcion("respaldar_a", true)
	_check(float(duro[1]["delta"]) < float(leve[1]["delta"]) and float(duro[0]["delta"]) < float(leve[0]["delta"]), "si es duro lo malo pesa más y lo bueno rinde menos")


func _opciones(datos: Dictionary) -> void:
	var nombres := ["respaldar_a", "mediar", "sacar"]
	for k in range(nombres.size()):
		var m := _gob(datos, 81 + k, int(_cfg(datos)["primera_semana"]))
		var p := _hasta_choque(m, _eq(m, -18.0))
		if p.is_empty():
			_check(false, "se abre un choque para probar «%s»" % nombres[k])
			continue
		var a := String(p["a"])
		var b := String(p["b"])
		var la := float(m.mod.profundidad.estado_de(a)["lealtad"])
		var lb := float(m.mod.profundidad.estado_de(b)["lealtad"])
		var cap := m.estado.ind("capital")
		var coh := m.estado.ind("cohesion")
		var idx := ChoquesMinistros.OPCIONES.find(nombres[k])
		var r := m.eventos.decidir(String(p["id"]), idx)
		_check(bool(r.get("ok", false)), "se responde «%s»" % nombres[k])
		_check(m.mod.choques.pendiente().is_empty(), "responder cierra el choque")
		_check(not bool(m.eventos.decidir(String(p["id"]), idx).get("ok", true)), "no se responde dos veces")
		match nombres[k]:
			"respaldar_a":
				_check(float(m.mod.profundidad.estado_de(a)["lealtad"]) > la, "el respaldado gana lealtad")
				var lb2 := float(m.mod.profundidad.estado_de(b)["lealtad"])
				_check(lb2 < lb, "el desautorizado pierde lealtad")
				var umbral := float(_cfg(datos)["opciones"]["respaldar"]["portazo_lealtad"])
				_check(m.estado.gabinete.has(b) == (lb2 > umbral), "con choque duro y lealtad bajo %.0f renuncia de un portazo (lealtad %.1f)" % [umbral, lb2])
			"mediar":
				_check(m.estado.ind("capital") < cap, "mediar cuesta capital")
				_check(m.estado.ind("cohesion") > coh - 0.01 or m.estado.ind("cohesion") >= 99.0, "mediar no baja la cohesión")
				_check(m.estado.gabinete.has(a) and m.estado.gabinete.has(b), "mediando los dos siguen")
			"sacar":
				_check(not m.estado.gabinete.has(a) and not m.estado.gabinete.has(b), "sacar a ambos los saca del gabinete")
				_check(m.estado.gabinete.size() == AyudaV2.gobierno(datos, 81).estado.gabinete.size(), "asumen reemplazos: el gabinete no queda con huecos")
				_check(m.estado.registro_acciones.filter(func(x: Dictionary) -> bool: return String(x["tipo"]) == "renuncia").size() >= 2, "quedan las dos salidas en el registro")
		_check(m.estado.registro_acciones.any(func(x: Dictionary) -> bool: return String(x["tipo"]) == "choque_ministros" and String(x["detalle"].get("fase", "")) == "cierra"), "el cierre queda en el registro")


func _vence(datos: Dictionary) -> void:
	## Sin respuesta, al vencer el plazo se deja pasar: los dos resentidos y, si era duro, un golpe para la crisis de gabinete.
	var m := _gob(datos, 91, int(_cfg(datos)["primera_semana"]))
	var p := _hasta_choque(m, _eq(m, -18.0))
	if p.is_empty():
		_check(false, "se abre un choque para dejarlo vencer")
		return
	var a := String(p["a"])
	var ra := float(m.mod.profundidad.estado_de(a)["relacion"])
	for _i in range(int(_cfg(datos)["plazo_semanas"])):
		_aprobacion(m, _eq(m, -18.0))
		m.terminar_turno()
	_check(m.mod.choques.pendiente().is_empty() or String(m.mod.choques.pendiente()["id"]) != String(p["id"]), "el choque vence a las %d semanas" % int(_cfg(datos)["plazo_semanas"]))
	_check(m.estado.registro_acciones.any(func(x: Dictionary) -> bool: return String(x["tipo"]) == "choque_ministros" and String(x["detalle"].get("opcion", "")) == "pasar"), "vencido se deja pasar")
	_check(m.estado.registro_acciones.any(func(x: Dictionary) -> bool: return String(x["tipo"]) == "choque_sin_respuesta"), "un choque duro sin respuesta cuenta como golpe")
	_check((datos["leyes"]["crisis_gabinete"]["detonantes"]["golpes"] as Array).has("choque_sin_respuesta"), "la crisis de gabinete lo cuenta entre sus golpes")
	if m.estado.gabinete.has(a):
		_check(float(m.mod.profundidad.estado_de(a)["relacion"]) < ra, "dejarlo pasar enfría la relación")


func _replay(datos: Dictionary) -> void:
	## La aprobación se fija con la consola de trucos en equilibrio − 13, sin bajar de 2 puntos sobre la línea de crisis de esa partida (el
	## piso ideológico la sube; R14-equilibrio). Los choques comparten el cupo de eventos (cuota «choque») y salen menos: se toma la primera
	## semilla que responde al menos 2 en 150 semanas (antes 3 en 60 con la primera que llegaba al gobierno).
	var resp: Array[Dictionary] = []
	for pr in datos["ideologia"]["preguntas"]:
		resp.append(pr["opciones"][0])
	var rng := RandomNumberGenerator.new()
	var m: MotorTurno = null
	var respondidos := 0
	for s in range(6300, 6340):
		rng.seed = s
		var x := Partida.crear(datos, s, GeneradorPartido.construir_partido("Cho", "CHO", "metropolitana", resp, datos["ideologia"]))
		Bots.jugar_previa(x)
		for _s in range(int(datos["leyes"]["hemiciclo"]["semanas_campana"])):
			Bots.jugar_turno(x, "codicioso", rng)
			x.terminar_turno()
		if not (Bots.elegir(x, datos, "codicioso", rng) and x.estado.etapa == "gobierno"):
			x.cerrar()
			continue
		m = x
		respondidos = 0
		var meta := maxf(_eq(m, -13.0), m.piso.umbral_crisis(float(datos["leyes"]["dinamica"]["umbral_crisis_aprobacion"])) + 2.0)
		for i in range(150):
			if m.estado.etapa != "gobierno":
				break
			if absf(m.estado.ind("aprobacion") - meta) > 3.0:  # con la consola de trucos: queda en el guardado y el replay la repite
				m.mod.trucos.aplicar("aprobacion", meta - m.estado.ind("aprobacion"))
			var p := m.mod.choques.pendiente()
			if not p.is_empty() and i % 3 != 2:  # responde casi siempre (todas las opciones, en orden) y a veces lo deja vencer
				m.eventos.decidir(String(p["id"]), respondidos % ChoquesMinistros.OPCIONES.size())
				respondidos += 1
			m.terminar_turno()
		if respondidos >= 2:
			break
	_check(m != null, "llega al gobierno para el replay")
	if m == null:
		return
	_check(respondidos >= 2, "la partida respondió varios choques (%d)" % respondidos)
	var huella := Datos.huella(datos)
	var g: Dictionary = JSON.parse_string(JSON.stringify(m.estado.exportar_guardado(huella)))
	_check(ValidarGuardado.guardado_valido(g), "el guardado con choques es válido")
	var re := Partida.reproducir(datos, g)
	_check(re != null and re.estado.calcular_huella() == m.estado.calcular_huella(), "el replay con choques es idéntico")
	if re != null:
		_check(str(re.estado.extra.get("choques", {})) == str(m.estado.extra.get("choques", {})), "mismo estado de choques tras el replay")


func _bots(datos: Dictionary) -> void:
	var choques := 0
	for par in [[3, "codicioso"], [5, "humano"], [11, "azar"]]:
		var m := Bots.partida_completa(datos, int(par[0]), String(par[1]))
		var slots := {}
		for mid in m.estado.gabinete:
			slots[m.gabinete.slot_de(mid)] = true
		_check(slots.size() == m.estado.gabinete.size(), "gabinete sin ministerios repetidos tras los choques (%s)" % par[1])
		choques += m.estado.registro_acciones.filter(func(a: Dictionary) -> bool: return String(a["tipo"]) == "choque_ministros" and String(a["detalle"].get("fase", "")) == "abre").size()
	_check(choques > 0, "en partidas de bots hay choques (%d)" % choques)


func _interfaz(datos: Dictionary) -> void:
	var m := _gob(datos, 71, int(_cfg(datos)["primera_semana"]))
	var p := _hasta_choque(m, _eq(m, -18.0))
	var ev: Dictionary = {}
	for e in m.ultimos_eventos:
		if String(e.get("id", "")) == String(p.get("id", "-")):
			ev = e
	_check(not ev.is_empty(), "hay un aviso de choque para la interfaz")
	if ev.is_empty():
		return
	for ancho in [390, 1280]:
		get_root().size = Vector2i(ancho, 844 if ancho == 390 else 720)
		var hoja := OverlaysDia.evento(ev, func() -> void: pass, {}, 0, func(_k: int) -> void: pass)
		get_root().add_child(hoja)
		await process_frame
		await process_frame
		var esc := hoja.find_children("EscenaChoque", "", true, false)
		_check(esc.size() == 1, "la hoja del evento trae la escena del choque (%d px)" % ancho)
		_check(hoja.find_children("Cara", "PersonajePixel", true, false).size() == 2, "con las dos caras (%d px)" % ancho)
		_check(hoja.find_children("Duro", "", true, false).size() == 1, "y la insignia de choque duro (%d px)" % ancho)
		for c in hoja.find_children("*", "Control", true, false):
			if (c as Control).is_visible_in_tree() and (c as Control).get_global_rect().end.x > float(ancho) + 1.0:
				_check(false, "desborde a %d px: %s %s" % [ancho, (c as Control).name, str((c as Control).get_global_rect())])
				break
		for b in hoja.find_children("*", "Button", true, false):
			if (b as Control).is_visible_in_tree():
				_check((b as Control).size.y >= 44.0, "carta táctil de al menos 44 px: %s" % (b as Control).name)
		hoja.queue_free()
		await process_frame
