extends SceneTree
## Mazo por época (§FD, docs/EPOCAS.md › «Mazo por época»): un gobierno histórico no juega con las cartas de 2026. (1) Los años de las
## cartas (disponibilidad.anio_desde/anio_hasta) son años del mandato (1 a 4), no del calendario: no sirven para la época. (2) La
## clasificación (tools/epocas_cartas.json, copiada en indice.json › escenario.cartas) da el campo autocontenido `quitar_cartas` de los 79
## escenarios, con las cartas posteriores al inicio del gobierno y las que dependen de un evento que se quita, y el piso del mazo
## (EscenarioCartas: la mano siempre se llena). (3) Se aplica sobre una copia de la lista de cartas con sus propios índices; los datos y
## una partida normal no cambian. (4) Bots juegan 120 semanas de 1541 y 208 de 1891 sin que ninguna carta quitada llegue a la mano, al
## mazo, al descarte ni a la mesa, con la mano siempre llena, y la oposición también llena su mano. (5) El guardado y la instantánea de una
## época se reproducen igual, también sin data/epocas. (6) Campos malos rechazados en GDScript (y en Python, que lo corre la prueba).
## (7) La ficha de la galería cuenta las cartas quitadas igual en el juego y en tools/ficha_escenario.py.
## Con la revisión independiente (rama feat/fix-mazo) cada época escribe la lista más corta (`quitar_cartas` o la lista blanca
## `conservar_cartas`); el resto de la revisión está en tests/test_epocas_mazo_revision.gd.

const MUESTRA := [1541, 1833, 1891, 1938, 1970, 1990, 2010]

var fallos := 0


func _check(cond: bool, msg: String) -> void:
	if not cond:
		fallos += 1
		print("FALLO: ", msg)


func _partido(datos: Dictionary, esc: Variant) -> Dictionary:
	var respuestas: Array[Dictionary] = []
	for p in datos["ideologia"]["preguntas"]:
		respuestas.append(p["opciones"][1])
	var partido := GeneradorPartido.construir_partido("Partido Prueba", "PRU", "metropolitana", respuestas, datos["ideologia"])
	partido["previa"] = true
	partido["semana_partido"] = true
	if esc != null:
		partido["escenario"] = esc
	return partido


func _foto(m: MotorTurno) -> String:
	return JSON.stringify(JSON.parse_string(JSON.stringify(Instantanea.leer(Instantanea.tomar(m, "h", "s"))["estado"])), "", true)


func _anios_relativos(datos: Dictionary) -> void:
	## (1) anio_desde y anio_hasta van de 1 a anios_mandato: son años del mandato, y un gobierno de 1990 está en el año 1 en su semana 1.
	var anios := int(datos["leyes"]["gabinete"]["anios_mandato"])
	var fuera_de_rango := 0
	for c in datos["cartas"]:
		var d: Variant = c.get("disponibilidad")
		if d is Dictionary:
			for k in ["anio_desde", "anio_hasta"]:
				if d.get(k) != null and (int(d[k]) < 1 or int(d[k]) > anios):
					fuera_de_rango += 1
	_check(fuera_de_rango == 0, "los años de disponibilidad de las cartas son años del mandato, de 1 a %d (%d fuera)" % [anios, fuera_de_rango])
	var m := Partida.crear(datos, 3, _partido(datos, Epoca.a_escenario(datos, Epoca.epoca_de("gob_aylwin_1990"), "gob_aylwin_1990")))
	_check(m.gabinete.anio_gobierno() == 1 and String(m.catalogo_leyes["calendario"]["fecha_inicio_mandato"]) == "1990-03-11",
			"en 1990 la semana 1 es el año 1 del mandato, no un año del calendario")


func _escenarios(datos: Dictionary) -> Dictionary:
	## (2) Los 79 gobiernos: campo válido, años respetados, dependientes de eventos quitados fuera y piso del mazo; devuelve año -> quedan.
	var desde: Dictionary = Epoca.indice()["escenario"]["cartas"]["desde"]
	var con_congreso: Array = Epoca.indice()["escenario"]["cartas"].get("con_congreso", [])  # salen sin Congreso (repaso conjunto 2)
	_check(desde.size() > 1900 and desde.size() < (datos["cartas"] as Array).size(), "indice.json trae los años de las cartas (%d)" % desde.size())
	var por_id := {}
	for c in datos["cartas"]:
		por_id[String(c["id"])] = c
	var muestra := {}
	var tamanos: Array = []
	var maximo := int(Escenario.reglas(datos)["max_bytes"])
	var n := 0
	for ep in Epoca.indice()["epocas"]:
		var p := Epoca.cargar(String(ep["id"]))
		for g in p["gobiernos"]:
			n += 1
			var esc := Epoca.a_escenario(datos, p, String(g["id"]))
			var anio := int(String(esc.get("calendario", {}).get("inicio_mandato", "2026")).left(4))
			var q: Array = EscenarioCartas.quitadas(datos, esc)
			var fuera := {}
			for x in q:
				fuera[String(x)] = true
			var cp := EscenarioCartas.campo(esc)
			var lista: Array = esc.get(cp, []) if cp != "" else []
			var sin_rep := {}
			for x in lista:
				sin_rep[String(x)] = true
			_check(Escenario.errores(esc, datos).is_empty() and sin_rep.size() == lista.size(), "%s: escenario válido y sin cartas repetidas" % g["id"])
			_check(not (esc.has(EscenarioCartas.CAMPO) and esc.has(EscenarioCartas.CONSERVAR)), "%s: un solo campo del mazo" % g["id"])
			_check(cp == "" or lista.size() <= mini(q.size(), (datos["cartas"] as Array).size() - q.size()), "%s: escribe la lista más corta (%s, %d)" % [g["id"], cp, lista.size()])
			tamanos.append(JSON.stringify(esc).length())
			_check(JSON.stringify(esc).length() <= maximo, "%s: cabe en %d bytes" % [g["id"], maximo])
			_check(EscenarioCartas.faltan(datos, q, EscenarioCartasPropias.pozos(esc, datos["leyes"])).is_empty(), "%s: el mazo queda sobre el piso (contando las cartas propias, ronda 2)" % g["id"])
			var quitados_ev := {}
			for x in esc.get("quitar_eventos", []):
				quitados_ev[String(x)] = true
			for c in datos["cartas"]:
				var id := String(c["id"])
				var ev: Variant = (c["disponibilidad"] as Dictionary).get("evento") if c.get("disponibilidad") is Dictionary else null
				if desde.has(id) and int(desde[id]) > anio and not fuera.has(id) and not EscenarioCartas.libre(c):
					_check(false, "%s: «%s» es de %d y no se quita" % [g["id"], id, int(desde[id])])
				if bool(esc.get(EscenarioCamaras.SIN, false)) and con_congreso.has(id) and not fuera.has(id):
					_check(false, "%s: sin Congreso, «%s» supone uno y queda (el piso no la devuelve)" % [g["id"], id])
				if ev != null and quitados_ev.has(String(ev)) and not fuera.has(id):
					_check(false, "%s: «%s» se desbloquea con «%s», que se quita, y la carta queda" % [g["id"], id, String(ev)])
				if fuera.has(id) and (not desde.has(id) or int(desde[id]) <= anio) and ev == null and not (bool(esc.get(EscenarioCamaras.SIN, false)) and con_congreso.has(id)):
					_check(false, "%s: «%s» (%s) se quita sin ser posterior a %d" % [g["id"], id, str(desde.get(id)), anio])
			for id in q:  # las que vuelven por el piso son de uso libre y de su pozo
				_check(por_id.has(String(id)), "%s: «%s» es una carta del juego" % [g["id"], id])
	_check(n == 79, "los 79 gobiernos (%d)" % n)
	tamanos.sort()
	print("los 79 escenarios: el más grande pesa %d bytes y la mediana %d (de %d)" % [tamanos[-1], tamanos[tamanos.size() / 2], maximo])
	_check(int(tamanos[-1]) * 3 < maximo * 2, "con la lista más corta, el escenario más grande pesa menos de dos tercios de max_bytes (%d)" % int(tamanos[-1]))
	var esc_1541 := Epoca.a_escenario(datos, Epoca.epoca_de("gob_valdivia_1541"), "gob_valdivia_1541")
	var sin_piso: Array = []
	for c in datos["cartas"]:
		if desde.has(String(c["id"])) and int(desde[String(c["id"])]) > 1541:
			sin_piso.append(String(c["id"]))
	_check(not EscenarioCartas.faltan(datos, sin_piso).is_empty(), "sin el piso, la Colonia se quedaría sin mano: el piso hace falta")
	var q_1541 := EscenarioCartas.quitadas(datos, esc_1541)
	var vuelven: Array = sin_piso.filter(func(id: String) -> bool: return not q_1541.has(id))
	_check(vuelven.size() < 2 * int(datos["leyes"]["mano"]["tamano"]) and vuelven.all(func(id: String) -> bool: return EscenarioCartas.libre(por_id[id]) and not EscenarioCartas._gasto(por_id[id], datos["leyes"])),
			"en la Colonia las cartas propias llenan casi todo el piso (ronda 2): vuelven pocas cartas del juego, de uso libre y ninguna de gasto: %s" % str(vuelven))
	_check(esc_1541.has(EscenarioCartas.CONSERVAR) and not esc_1541.has(EscenarioCartas.CAMPO), "la Colonia usa la lista blanca (%d cartas)" % (esc_1541.get(EscenarioCartas.CONSERVAR, []) as Array).size())
	_check(Epoca.a_escenario(datos, Epoca.epoca_de("gob_valdivia_1541"), "gob_valdivia_1541") == esc_1541, "el escenario es determinista")
	var cfg: Dictionary = Epoca.indice()["escenario"]
	for a in MUESTRA:  # un gobierno que empezara ese año (sin la regla del largo del mandato)
		muestra[a] = (datos["cartas"] as Array).size() - Epoca.cartas_fuera(datos, cfg, a, Epoca.genericos_fuera(datos, cfg, a)).size()
		print("mazo de un gobierno de %d: quedan %d cartas" % [a, int(muestra[a])])
	_check(int(muestra.get(1541, 0)) < int(muestra.get(1891, 0)) and int(muestra.get(1891, 0)) < int(muestra.get(1990, 0)) and int(muestra.get(1990, 0)) < int(muestra.get(2010, 0)),
			"el mazo crece con la época (%s)" % str(muestra))
	return muestra


func _copia(datos: Dictionary) -> void:
	## (3) Copia sin mutar: los datos, sus índices y una partida normal no cambian; la lista armada se reutiliza.
	var n := (datos["cartas"] as Array).size()
	var ix: IndicesCartas = datos["indices_cartas"]
	var esc := Epoca.a_escenario(datos, Epoca.epoca_de("gob_jorge_montt_1891"), "gob_jorge_montt_1891")
	esc.erase(EscenarioCartasPropias.CAMPO)  # solo las cartas del juego (las propias: tests/test_epocas_cartas_propias.gd)
	var d := Escenario.aplicar(datos, esc)
	var q: Array = EscenarioCartas.quitadas(datos, esc)
	_check((d["cartas"] as Array).size() == n - q.size() and not is_same(d["cartas"], datos["cartas"]), "la partida usa una lista nueva sin las quitadas")
	_check((datos["cartas"] as Array).size() == n and is_same(datos["indices_cartas"], ix) and ix.n == n, "los datos y sus índices no cambian")
	_check((d["indices_cartas"] as IndicesCartas).n == (d["cartas"] as Array).size() and not (d["indices_cartas"] as IndicesCartas).por_id.has(String(q[0])), "índices propios de la lista")
	var ix_d: IndicesCartas = d["indices_cartas"]
	_check((d["cartas"] as Array).all(func(c: Dictionary) -> bool: return is_same(c, ix.por_id[String(c["id"])])), "las cartas son las mismas (no se copian ni se cambian)")
	_check(ix_d.n < ix.n and ix_d.por_id.size() == ix_d.n, "los índices de la partida son de su lista")
	var d2 := Escenario.aplicar(datos, esc.duplicate(true))
	_check(is_same(d2["cartas"], d["cartas"]) and is_same(d2["indices_cartas"], d["indices_cartas"]), "la misma lista se reutiliza (reproducciones)")
	var normal := Partida.crear(datos, 9, _partido(datos, null))
	_check(normal.catalogo_cartas.size() == n and is_same(normal.indices, ix), "una partida sin escenario usa el catálogo y los índices de siempre")
	var base: Dictionary = Datos.leer_json("res://data/escenarios/chile_2025.json")
	_check(is_same(Escenario.aplicar(datos, base)["cartas"], datos["cartas"]), "un escenario sin quitar_cartas no toca las cartas")


func _largo(datos: Dictionary, gob: String, semanas: int, semilla: int) -> MotorTurno:
	## (4) Bots juegan la época: ninguna carta quitada aparece y la mano siempre se llena.
	var esc := Epoca.a_escenario(datos, Epoca.epoca_de(gob), gob)
	var quitadas := {}
	for id in EscenarioCartas.quitadas(datos, esc):
		quitadas[String(id)] = true
	var m := Partida.crear(datos, semilla, _partido(datos, esc))
	var e := m.estado
	m.elegir_gabinete(e.gabinete.duplicate())
	var rng := RandomNumberGenerator.new()
	rng.seed = semilla
	var tamano := int(datos["leyes"]["mano"]["tamano"])
	var vistas := {}
	var jugadas := 0
	var cortas := 0
	for _s in range(semanas):
		if not (e.etapa in MotorTurno.ETAPAS_JUEGO):
			break
		jugadas += 1
		if e.mano.size() < tamano:
			cortas += 1
		for c in e.mano:
			vistas[String(c["id"])] = true
		Bots.jugar_turno(m, "experto", rng)
		for c in e.mano:
			vistas[String(c["id"])] = true
		for id in e.mazo + e.descarte:
			vistas[String(id)] = true
		m.terminar_turno()
	for a in e.registro_acciones:
		var det: Dictionary = a.get("detalle", {}) if a.get("detalle") is Dictionary else {}
		for k in ["id", "carta", "carta_id"]:
			if det.get(k) is String:
				vistas[String(det[k])] = true
		for id in det.get("ids", []):
			vistas[String(id)] = true
	var mal: Array = vistas.keys().filter(func(id: String) -> bool: return quitadas.has(id))
	mal.append_array(e.cartas_ejecutadas.keys().filter(func(id: Variant) -> bool: return quitadas.has(String(id))))
	_check(mal.is_empty(), "%s: ninguna carta quitada se roba, se ofrece ni se juega (%s)" % [gob, str(mal.slice(0, 5))])
	_check(m.catalogo_cartas.all(func(c: Dictionary) -> bool: return not quitadas.has(String(c["id"]))), "%s: el catálogo del motor no trae quitadas" % gob)
	_check(jugadas >= mini(semanas, 100) and cortas == 0, "%s: %d semanas sin atascarse, con la mano llena (%d semanas cortas, %s)" % [gob, jugadas, cortas, e.etapa])
	var jugadas_cartas := e.registro_acciones.filter(func(a: Dictionary) -> bool: return String(a.get("tipo", "")) == "carta").size()
	_check(jugadas_cartas > 0, "%s: los bots sí juegan cartas (%d)" % [gob, jugadas_cartas])
	print("%s: %d semanas, %d cartas quitadas, %d cartas en el catálogo, %d jugadas" % [gob, jugadas, quitadas.size(), m.catalogo_cartas.size(), jugadas_cartas])
	return m


func _oposicion(datos: Dictionary) -> void:
	## (4) En la oposición circulan solo sus cartas: la Colonia también llena la mano con las del piso.
	var esc := Epoca.a_escenario(datos, Epoca.epoca_de("gob_valdivia_1541"), "gob_valdivia_1541")
	var m := Partida.crear(datos, 21, _partido(datos, esc))
	var e := m.estado
	for c in e.mano:
		e.descarte.append(String(c["id"]))
	e.mano.clear()
	e.etapa = "oposicion"
	m.mazo.robar(int(datos["leyes"]["mano"]["tamano"]))
	var q: Array = EscenarioCartas.quitadas(datos, esc)
	var buenas := e.mano.filter(func(c: Dictionary) -> bool: return String(c["categoria"]) == "oposicion" and not q.has(String(c["id"])))
	_check(e.mano.size() == int(datos["leyes"]["mano"]["tamano"]) and buenas.size() == e.mano.size(), "la oposición de 1541 llena su mano con sus cartas (%d)" % e.mano.size())


func _guardado(datos: Dictionary, m: MotorTurno) -> void:
	## (5) Guardado e instantánea iguales, también sin el índice de las épocas (el campo viaja en el escenario).
	var g: Dictionary = JSON.parse_string(JSON.stringify(m.estado.exportar_guardado("h")))
	_check(ValidarGuardado.guardado_valido(g), "el guardado de la época valida")
	var inst := Instantanea.leer(Instantanea.tomar(m, "h", "s"))
	var guardado_indice: Variant = Epoca._cache.get("indice")
	Epoca._cache["indice"] = {}  # como si data/epocas no estuviera
	var r := Partida.reproducir(datos, g)
	_check(r != null and _foto(r) == _foto(m) and r.catalogo_cartas.size() == m.catalogo_cartas.size(), "reproducir el guardado da la misma partida y el mismo mazo")
	var rest := Instantanea.restaurar(datos, int(m.estado.semilla), inst)
	_check(rest != null and _foto(rest) == _foto(m) and rest.catalogo_cartas.size() == m.catalogo_cartas.size(), "la instantánea restaura la misma partida y el mismo mazo")
	Epoca._cache["indice"] = guardado_indice


func _invalidos(datos: Dictionary) -> void:
	## (6) Campos malos: rechazados por la política y por la seguridad; Partida.crear no aplica uno inseguro. La comunidad puede usarlo.
	var base: Dictionary = Datos.leer_json("res://data/escenarios/chile_2025.json")
	var ids: Array = (datos["cartas"] as Array).map(func(c: Dictionary) -> String: return String(c["id"]))
	var libres_pol: Array = []
	var opo: Array = []
	for c in datos["cartas"]:
		if EscenarioCartas.libre(c):
			if String(c["categoria"]) == "oposicion":
				opo.append(String(c["id"]))
			elif EscenarioCartas._pozos(c, datos["leyes"]).has(1):
				libres_pol.append(String(c["id"]))
	var tamano := int(datos["leyes"]["mano"]["tamano"])
	var muchos := ids.duplicate()
	muchos.append(ids[0])
	var casos := [
		[{"quitar_cartas": ["carta_que_no_existe"]}, "No se puede quitar la carta"],
		[{"quitar_cartas": [ids[0], ids[0]]}, "No se puede quitar la carta"],
		[{"quitar_cartas": [3]}, "No se puede quitar la carta"],
		[{"quitar_cartas": [null]}, "No se puede quitar la carta"],
		[{"quitar_cartas": muchos}, "y el juego tiene"],
		[{"quitar_cartas": ids}, "la mano necesita"],
		[{"quitar_cartas": libres_pol}, "año 1 del mandato"],
		[{"quitar_cartas": libres_pol.slice(0, libres_pol.size() - tamano + 1)}, "año 1 del mandato"],
		[{"quitar_cartas": opo}, "para la oposición"],
	]
	for c in casos:
		var e := base.duplicate(true)
		e.merge(c[0], true)
		var errs := Escenario.errores(e, datos)
		_check(errs.any(func(t: String) -> bool: return t.contains(String(c[1]))), "error esperado «%s» con %s (hay %s)" % [c[1], str(c[0]).left(60), str(errs.slice(0, 2))])
		_check(not Escenario.errores(e, datos, false).is_empty(), "la seguridad también lo rechaza: %s" % str(c[0]).left(60))
	for malo in [{"quitar_cartas": "pol_dialogo"}, {"quitar_cartas": {"pol_dialogo": true}}]:
		var e := base.duplicate(true)
		e.merge(malo, true)
		_check(not Escenario.forma_valida(e) and not Escenario.errores(e, datos, false).is_empty(), "forma no válida: %s" % str(malo))
		var m := Partida.crear(datos, 5, _partido(datos, e))
		_check(not m.estado.partido.has("escenario") and m.catalogo_cartas.size() == ids.size(), "Partida.crear no aplica un escenario con %s" % str(malo))
	var bien := base.duplicate(true)
	bien["quitar_cartas"] = libres_pol.slice(0, libres_pol.size() - tamano)
	bien["quitar_cartas"].append(String((datos["cartas"] as Array).filter(func(c: Dictionary) -> bool: return not EscenarioCartas.libre(c))[0]["id"]))
	_check(Escenario.errores(bien, datos).is_empty(), "un escenario de la comunidad puede quitar cartas dejando el piso: %s" % str(Escenario.errores(bien, datos)))
	var m := Partida.crear(datos, 6, _partido(datos, bien))
	_check(m.catalogo_cartas.size() == ids.size() - (bien["quitar_cartas"] as Array).size() and m.estado.partido.has("escenario"), "y la partida lo aplica")
	_check(EscenarioCartas.reservar(datos, ids, {}).size() < ids.size() and EscenarioCartas.faltan(datos, EscenarioCartas.reservar(datos, ids, {})).is_empty(),
			"reservar devuelve las cartas que hacen falta aunque se pidan quitar todas")


func _fichas(datos: Dictionary) -> void:
	## (7) La ficha cuenta las cartas quitadas, igual en el juego y en Python.
	DirAccess.make_dir_recursive_absolute("user://epocas_mazo")
	for gob in ["gob_valdivia_1541", "gob_jorge_montt_1891", "gob_presidencia_2026"]:
		var esc: Dictionary = JSON.parse_string(JSON.stringify(Epoca.a_escenario(datos, Epoca.epoca_de(gob), gob)))  # como un archivo importado
		var t := FichaEscenario.texto(esc, datos)
		var linea := ("- Cartas del juego que conserva: %d\n" % (esc[EscenarioCartas.CONSERVAR] as Array).size()) if esc.has(EscenarioCartas.CONSERVAR) \
				else ("- Cartas del juego que quita: %d\n" % (esc.get(EscenarioCartas.CAMPO, []) as Array).size())
		_check(t.contains(linea), "%s: la ficha cuenta las cartas quitadas o conservadas («%s»)" % [gob, linea.strip_edges()])
		var ruta := "user://epocas_mazo/%s.json" % gob
		var f := FileAccess.open(ruta, FileAccess.WRITE)
		f.store_string(JSON.stringify(esc))
		f.close()
		var salida: Array = []
		var rc := OS.execute("python3", [ProjectSettings.globalize_path("res://tools/ficha_escenario.py"), ProjectSettings.globalize_path(ruta)], salida, true)
		_check(rc == 0 and "".join(salida) == t, "%s: la ficha es la misma en Python (código %d)\n%s" % [gob, rc, "".join(salida).left(300)])
		DirAccess.remove_absolute(ruta)
	var salida2: Array = []
	var rc2 := OS.execute("python3", [ProjectSettings.globalize_path("res://tools/validar_escenarios.py")], salida2, true)
	_check(rc2 == 0, "tools/validar_escenarios.py y sus pruebas negativas de quitar_cartas pasan: %s" % "".join(salida2).left(400))
	var plantillas := ["«quitar_cartas» debe ser una lista de ids de cartas del juego.", "«quitar_cartas» deja %d cartas para la oposición y la mano necesita %d.",
		"«conservar_cartas» deja %d cartas para la oposición y la mano necesita %d.", "«quitar_cartas» y «conservar_cartas» no pueden ir juntos: usa uno solo."]
	_check(plantillas.all(func(p: String) -> bool: return ErroresEscenario.PLANTILLAS.has(p)), "los mensajes nuevos tienen plantilla traducible")


func _init() -> void:
	_correr.call_deferred()


func _correr() -> void:
	var datos := Datos.cargar_todo()
	var huella := Datos.huella(datos)
	_anios_relativos(datos)
	_escenarios(datos)
	_copia(datos)
	_largo(datos, "gob_valdivia_1541", 120, 13)
	var m1891 := _largo(datos, "gob_jorge_montt_1891", 208, 77)
	_guardado(datos, m1891)
	_oposicion(datos)
	_invalidos(datos)
	_fichas(datos)
	_check(Datos.huella(datos) == huella, "los datos y su huella no cambian")
	if fallos > 0:
		print("test_epocas_mazo: %d fallos" % fallos)
		quit(1)
		return
	print("test_epocas_mazo OK")
	quit(0)
