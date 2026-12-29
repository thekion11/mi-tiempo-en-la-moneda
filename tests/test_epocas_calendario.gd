extends SceneTree
## Motor de épocas, bloque 3 (§FD, docs/EPOCAS.md): un gobierno histórico no se siente como 2026. (1) Calendario de la época: el escenario
## trae `calendario.inicio_mandato` y la cabecera, los hitos, el mes de los eventos de temporada y la Ley de Presupuestos siguen esa fecha;
## las elecciones de mitad de mandato, las vecinas y las cumbres de hoy se apagan. (2) Eventos genéricos de hoy fuera: `quitar_eventos`
## con la clasificación curada (tools/epocas_eventos_genericos.json), sin partir cadenas, y nunca ocurren en una partida larga de 1891 ni
## de 1541. Una partida normal no cambia, el guardado y la instantánea de una época se reproducen igual y los campos malos se rechazan.

const EPOCA_1990 := "transicion_1990_hoy"
const GOB_1990 := "gob_aylwin_1990"
const RETTIG := "esc_ev_1990_rettig"  # 25-abr-1990, día 45
const ANIOS_HOY := ["2025", "2026", "2027", "2028", "2029", "2030"]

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


func _esc(datos: Dictionary, gob: String) -> Dictionary:
	return Epoca.a_escenario(datos, Epoca.epoca_de(gob), gob)


func _foto(m: MotorTurno) -> String:
	return JSON.stringify(JSON.parse_string(JSON.stringify(Instantanea.leer(Instantanea.tomar(m, "h", "s"))["estado"])), "", true)


func _grupos(eventos: Array) -> Array:
	## Cadenas del catálogo (como tools/epocas_eventos_genericos.py): opción con «cadena», «plazo», «requiere» con decisión y escenas.
	var padre := {}
	for ev in eventos:
		padre[String(ev["id"])] = String(ev["id"])
	var raiz := func(x: String) -> String:
		while String(padre[x]) != x:
			x = String(padre[x])
		return x
	var unir := func(a: String, b: String) -> void:
		if padre.has(a) and padre.has(b):
			padre[raiz.call(a)] = raiz.call(b)
	var escenas := {}
	for ev in eventos:
		var id := String(ev["id"])
		for op in ev.get("opciones", []):
			if op.get("cadena") is Dictionary:
				unir.call(id, String(op["cadena"]["evento"]))
		if ev.get("plazo") is Dictionary:
			unir.call(id, String(ev["plazo"]["evento"]))
		if ev.get("requiere") is Dictionary and ev["requiere"].get("decision") is Dictionary:
			unir.call(id, String(ev["requiere"]["decision"]["evento"]))
		if ev.get("escena") is Dictionary:
			var n := String(ev["escena"].get("nombre", ""))
			if escenas.has(n):
				unir.call(id, String(escenas[n]))
			escenas[n] = id
	var comp := {}
	for id in padre.keys():
		var r: String = raiz.call(String(id))
		if not comp.has(r):
			comp[r] = []
		comp[r].append(String(id))
	return comp.values().filter(func(c: Array) -> bool: return c.size() > 1)


func _escenarios(datos: Dictionary) -> void:
	## Los 79 gobiernos: escenario válido, calendario con su fecha de inicio (salvo el de hoy) y eventos de hoy quitados sin partir cadenas.
	var grupos := _grupos(datos["eventos"])
	_check(grupos.size() >= 20, "el catálogo tiene cadenas que revisar (%d)" % grupos.size())
	var hoy := String(datos["leyes"]["calendario"]["fecha_inicio_mandato"])
	var vistos := 0
	for e in Epoca.indice()["epocas"]:
		var p := Epoca.cargar(String(e["id"]))
		for g in p["gobiernos"]:
			var esc := Epoca.a_escenario(datos, p, String(g["id"]))
			var errs := Escenario.errores(esc, datos)
			_check(errs.is_empty(), "%s: escenario válido (%s)" % [g["id"], str(errs)])
			var desde := String(g["desde"])
			var cal: Variant = esc.get("calendario")
			if desde == hoy:
				_check(cal == null and not esc.has("quitar_eventos"), "%s: el gobierno de hoy no cambia el calendario ni quita eventos" % g["id"])
			else:
				_check(cal is Dictionary and (desde.length() < 10 or String(cal["inicio_mandato"]) == desde), "%s: el mandato empieza el %s (%s)" % [g["id"], desde, str(cal)])
			var q := {}
			for id in esc.get("quitar_eventos", []):
				q[id] = true
			for c in grupos:
				var dentro: int = c.filter(func(x: String) -> bool: return q.has(x)).size()
				_check(dentro == 0 or dentro == c.size(), "%s: la cadena %s se quita entera o se queda (%d de %d)" % [g["id"], str(c), dentro, c.size()])
			vistos += 1
	_check(vistos == 79, "79 gobiernos revisados (%d)" % vistos)
	var col := _esc(datos, "gob_valdivia_1541")
	_check((col.get("quitar_eventos", []) as Array).size() == 361 and String(col["calendario"]["inicio_mandato"]) == "1541-06-11", "la Colonia de 1541 quita 361 de los 363 genéricos (con los 15 de rasgo, «Vuelve a arder el mismo cerro» y, desde el 29-dic-2026 también el terremoto de hoy, evt_terremoto desde 1965; con los 7 titulares de la hoja de ruta y los 27 eventos de la vitrina) y empieza el 11-jun-1541")
	_check(String(_esc(datos, "gob_guill_1762")["calendario"]["inicio_mandato"]) == "1762-07-02", "un gobierno con solo el año empieza a mitad de año, como sus hechos")
	var q90: Array = _esc(datos, GOB_1990)["quitar_eventos"]
	_check(q90.has("evt_banos_metro") and q90.has("evt_cad_banos_u_bien") and q90.has("evt_gaffe") and q90.has("evt_min_seguridad") and not q90.has("evt_terremoto") and not q90.has("evt_tc_fallo"), "1990: sin baños del Metro, redes ni Ministerio de Seguridad; con terremotos y Tribunal Constitucional")


func _aylwin(datos: Dictionary) -> MotorTurno:
	var esc := _esc(datos, GOB_1990)
	_check(String(esc["calendario"]["inicio_mandato"]) == "1990-03-11", "el gobierno de 1990 empieza el 11-mar-1990")
	var m := Partida.crear(datos, 21, _partido(datos, esc))
	var e := m.estado
	var l := m.catalogo_leyes
	_check(String(l["calendario"]["fecha_inicio_mandato"]) == "1990-03-11" and String(datos["leyes"]["calendario"]["fecha_inicio_mandato"]) == "2026-03-11", "la copia de las leyes lleva 1990 y los datos siguen en 2026")
	_check(String(l["calendario"]["fecha_inicio_campana"]) == "1989-09-21" and String(l["etapa_previa"]["fecha_inicio"]) == "1989-07-27", "campaña y etapa previa corridas los mismos días (%s, %s)" % [l["calendario"]["fecha_inicio_campana"], l["etapa_previa"]["fecha_inicio"]])
	_check(Barras.fecha_texto(l, "gobierno", 1, 1).ends_with("11 mar 1990"), "la cabecera del día 1 dice 11 mar 1990 (%s)" % Barras.fecha_texto(l, "gobierno", 1, 1))
	var dia_rettig := 0
	for ev in esc["eventos"]:
		if String(ev["id"]) == RETTIG:
			dia_rettig = int(ev["dia_objetivo"])
	# R2-epocas_cascara: el mandato dura lo que duró (calendario.fin_mandato, 1.463 días en semanas enteras), sin comprimir: se ve el 25 de abril
	_check(dia_rettig == 46 and Barras.fecha_iso(l, "gobierno", 7, dia_rettig) == "1990-04-25", "la Comisión Rettig (25-abr-1990) se ve el 25 de abril de 1990 (%s)" % Barras.fecha_iso(l, "gobierno", 7, dia_rettig))
	_check(Barras.fecha_iso(l, "gobierno", 7, 43) == "1990-04-22" and Barras.fecha_texto(l, "gobierno", 7, 43).contains("abr 1990"), "la semana 7 (la de la Comisión Rettig) empieza el 22-abr-1990")
	_check(m.eventos.director.mes_actual() == 3, "el mes de temporada en la semana 1 es marzo")
	_check(m.intermedias.proxima().is_empty() and (l["elecciones_vecinas"]["lista"] as Array).is_empty() and (l["exterior"]["cumbres"] as Array).is_empty(), "sin elecciones de mitad de mandato, vecinas ni cumbres de hoy")
	var removidos := {}
	for id in esc["quitar_eventos"]:
		removidos[id] = true
	_check(not m.catalogo_eventos.any(func(ev: Dictionary) -> bool: return removidos.has(String(ev["id"]))), "el catálogo del motor no trae los eventos quitados")
	_check((datos["eventos"] as Array).any(func(ev: Dictionary) -> bool: return String(ev["id"]) == "evt_banos_metro"), "se quitaron de la copia, no de los datos")
	m.elegir_gabinete(e.gabinete.duplicate())
	var rng := RandomNumberGenerator.new()
	rng.seed = 21
	var anios := {}
	for _s in range(60):
		for h in Hitos.lista(m):
			anios[String(h["fecha_iso"]).left(4)] = true
		var v := m.mod.ley_presupuestos.ventana()
		if bool(v["abierta"]):
			anios["lp" + str(int(v["anio"]))] = true
		Bots.jugar_turno(m, "codicioso", rng)
		m.terminar_turno()
	_check(anios.keys().all(func(a: String) -> bool: return a.begins_with("lp199") or a.begins_with("199")), "hitos y Ley de Presupuestos con años de la época (%s)" % str(anios.keys()))
	_check(anios.has("lp1990"), "la Ley de Presupuestos se abre en septiembre de 1990")
	_check(e.eventos_ocurridos.has(RETTIG) and int(e.eventos_ocurridos[RETTIG]) == 7, "la Comisión Rettig ocurre en la semana 7")
	return m


func _temporada(datos: Dictionary) -> void:
	## El gobierno de 1938 empieza el 24 de diciembre: los eventos de temporada ven diciembre, no el marzo del juego.
	var m := Partida.crear(datos, 5, _partido(datos, _esc(datos, "gob_aguirre_cerda_1938")))
	var pn := _partido(datos, null)
	pn.erase("previa")
	var n := Partida.crear(datos, 5, pn)
	_check(m.eventos.director.mes_actual() == 12, "1938: la semana 1 es de diciembre (%d)" % m.eventos.director.mes_actual())
	_check(Barras.fecha_texto(m.catalogo_leyes, "gobierno", 2, 8).ends_with("31 dic 1938"), "1938: el día 8 es el 31-dic-1938 (%s)" % Barras.fecha_texto(m.catalogo_leyes, "gobierno", 2, 8))
	_check(n.eventos.director.mes_actual() == 9, "una partida normal sigue en el calendario de hoy (campaña de septiembre)")


func _largo(datos: Dictionary, gob: String, semanas: int, semilla: int) -> MotorTurno:
	## Bots juegan un gobierno temprano: ningún evento quitado ocurre y las cadenas que quedan siguen su curso.
	var esc := _esc(datos, gob)
	var quitados := {}
	for id in esc.get("quitar_eventos", []):
		quitados[id] = true
	var m := Partida.crear(datos, semilla, _partido(datos, esc))
	var e := m.estado
	m.elegir_gabinete(e.gabinete.duplicate())
	var rng := RandomNumberGenerator.new()
	rng.seed = semilla
	var vistos := {}
	var jugadas := 0
	for _s in range(semanas):
		if e.etapa != "gobierno":
			break
		jugadas += 1
		for ev in m.ultimos_eventos:
			vistos[String(ev.get("id", ""))] = true
		Bots.jugar_turno(m, "experto", rng)
		m.terminar_turno()
	var mal: Array = vistos.keys().filter(func(id: String) -> bool: return quitados.has(id))
	mal.append_array(e.eventos_ocurridos.keys().filter(func(id: Variant) -> bool: return quitados.has(String(id))))
	_check(mal.is_empty(), "%s: ningún evento quitado ocurre (%s)" % [gob, str(mal)])
	_check(e.eventos_ocurridos.keys().any(func(id: Variant) -> bool: return String(id).begins_with("esc_")), "%s: los hechos de la época sí ocurren" % gob)
	_check(not quitados.is_empty() and jugadas >= mini(semanas, 52), "%s: la partida avanza sin atascarse (%d semanas, %s)" % [gob, jugadas, e.etapa])
	print("%s: %d semanas de gobierno jugadas, %d eventos quitados, %d eventos ocurridos" % [gob, jugadas, quitados.size(), e.eventos_ocurridos.size()])
	return m


func _guardado(datos: Dictionary, m: MotorTurno) -> void:
	var g: Dictionary = JSON.parse_string(JSON.stringify(m.estado.exportar_guardado("h")))
	_check(ValidarGuardado.guardado_valido(g), "el guardado de una época valida")
	var r := Partida.reproducir(datos, g)
	_check(r != null and _foto(r) == _foto(m), "reproducir el guardado de la época da la misma partida")
	var rest := Instantanea.restaurar(datos, int(m.estado.semilla), Instantanea.leer(Instantanea.tomar(m, "h", "s")))
	_check(rest != null and _foto(rest) == _foto(m) and String(rest.catalogo_leyes["calendario"]["fecha_inicio_mandato"]) == String(m.catalogo_leyes["calendario"]["fecha_inicio_mandato"]), "la instantánea restaura la misma partida y el mismo calendario")


func _normal(datos: Dictionary) -> void:
	var m := Partida.crear(datos, 9, _partido(datos, null))
	_check(String(m.catalogo_leyes["calendario"]["fecha_inicio_mandato"]) == "2026-03-11" and not (m.catalogo_leyes["intermedias"]["elecciones"] as Array).is_empty(), "sin escenario, el calendario y las intermedias de hoy")
	var base: Dictionary = Datos.leer_json("res://data/escenarios/chile_2025.json")
	_check(is_same(Escenario.aplicar(datos, base)["leyes"], datos["leyes"]), "un escenario sin calendario no toca las leyes")
	var mismo := base.duplicate(true)
	mismo["calendario"] = {"inicio_mandato": String(datos["leyes"]["calendario"]["fecha_inicio_mandato"])}
	_check(Escenario.errores(mismo, datos).is_empty() and is_same(Escenario.aplicar(datos, mismo)["leyes"], datos["leyes"]), "un calendario con la fecha del juego no cambia nada")
	var jugador := base.duplicate(true)  # un escenario de la comunidad puede quitar eventos del juego
	jugador["quitar_eventos"] = ["evt_banos_metro", "evt_gaffe"]
	_check(Escenario.errores(jugador, datos).is_empty(), "quitar_eventos con ids del juego es válido")
	var ids: Array = Escenario.aplicar(datos, jugador)["eventos"].map(func(ev: Dictionary) -> String: return String(ev["id"]))
	_check(not ids.has("evt_banos_metro") and not ids.has("evt_gaffe") and ids.size() == (datos["eventos"] as Array).size() - 2, "la copia del catálogo no trae los dos eventos quitados")


func _invalidos(datos: Dictionary) -> void:
	var base: Dictionary = Datos.leer_json("res://data/escenarios/chile_2025.json")
	var un_id := String(datos["eventos"][0]["id"])
	var muchos: Array = (datos["eventos"] as Array).map(func(ev: Dictionary) -> String: return String(ev["id"]))
	muchos.append(un_id)  # uno más que el catálogo del juego (el tope ya no está en reglas.json: lo acota el catálogo)
	var casos := [  # [campos de la raíz, texto del error, también lo rechaza la seguridad]
		[{"quitar_eventos": ["evt_no_existe"]}, "No se puede quitar el evento", true],
		[{"quitar_eventos": [un_id, un_id]}, "No se puede quitar el evento", true],
		[{"quitar_eventos": [3]}, "No se puede quitar el evento", true],
		[{"quitar_eventos": ["esc_ev_1990_rettig"]}, "No se puede quitar el evento", true],
		[{"quitar_eventos": muchos}, "y el juego tiene", true],
		[{"calendario": {}}, "inicio_mandato» va como", true],
		[{"calendario": {"inicio_mandato": "1990-02-30"}}, "inicio_mandato» va como", true],
		[{"calendario": {"inicio_mandato": "1990-3-11"}}, "inicio_mandato» va como", true],
		[{"calendario": {"inicio_mandato": 1990}}, "inicio_mandato» va como", true],
		[{"calendario": {"inicio_mandato": "2030-03-11"}}, "inicio_mandato» va como", true],
		[{"calendario": {"inicio_mandato": "0999-03-11"}}, "inicio_mandato» va como", true],
		[{"calendario": {"inicio_mandato": "1000-03-11"}}, "desde el año 1541", true],
		[{"calendario": {"inicio_mandato": "1500-03-11"}}, "inicio_mandato» va como", false],
		[{"calendario": {"inicio_mandato": "1990-03-11", "fin": "1994-03-11"}}, "campo desconocido «fin»", true],
	]
	for c in casos:
		var e := base.duplicate(true)
		e.merge(c[0], true)
		var errs := Escenario.errores(e, datos)
		_check(errs.any(func(t: String) -> bool: return t.contains(String(c[1]))), "error esperado «%s» con %s (hay %s)" % [c[1], str(c[0]).left(80), str(errs)])
		_check(Escenario.errores(e, datos, false).is_empty() != bool(c[2]), "seguridad %s con %s" % ["rechaza" if c[2] else "deja pasar", str(c[0]).left(80)])
	for malo in [{"quitar_eventos": "evt_gaffe"}, {"calendario": "1990-03-11"}, {"calendario": []}]:
		var e := base.duplicate(true)
		e.merge(malo, true)
		_check(not Escenario.forma_valida(e) and not Escenario.errores(e, datos, false).is_empty(), "forma no válida: %s" % str(malo))
		var m := Partida.crear(datos, 5, _partido(datos, e))
		_check(not m.estado.partido.has("escenario") and String(m.catalogo_leyes["calendario"]["fecha_inicio_mandato"]) == "2026-03-11", "Partida.crear no aplica un escenario con %s" % str(malo))


func _cuadros(n: int) -> void:
	for i in range(n):
		await process_frame


func _textos(raiz: Node) -> Array:
	var out: Array = []
	for n in raiz.find_children("*", "Control", true, false):
		if (n is Label or n is Button) and (n as Control).is_visible_in_tree() and not n.is_queued_for_deletion():
			out.append(String(n.get("text")))
	return out


func _ui() -> void:
	## Las primeras semanas de 1990 por la interfaz: la cabecera dice 1990 y ninguna etiqueta visible nombra un año de hoy.
	Tutorial.ruta = "user://preferencias_epocas_calendario.json"
	Tutorial.marcar_visto()
	Tutorial.marcar_visto("tutorial_visto")
	Tutorial.marcar_visto("ayuda_gobierno")
	var main: Node = load("res://game/main.tscn").instantiate()
	root.add_child(main)
	await _cuadros(2)
	var d: Dictionary = main.datos
	var m := Partida.crear(d, 31, _partido(d, _esc(d, GOB_1990)))
	main.motor = m
	m.elegir_gabinete(m.estado.gabinete.duplicate())
	main.mostrar_dia()
	await _cuadros(3)
	var rng := RandomNumberGenerator.new()
	rng.seed = 31
	var revisadas := 0
	for s in range(8):
		var dia: Variant = main._pantalla
		if dia is PantallaDia:
			(dia as PantallaDia)._refrescar()
			await _cuadros(1)
			var textos := _textos(dia)
			_check(String((dia as PantallaDia)._r["fecha"].text).contains("1990") or String((dia as PantallaDia)._r["fecha"].text).begins_with("Crisis"), "semana %d: la cabecera dice 1990 (%s)" % [s + 1, (dia as PantallaDia)._r["fecha"].text])
			for t in textos:
				for a in ANIOS_HOY:
					if String(t).contains(a):
						_check(false, "semana %d: una etiqueta visible nombra %s: «%s»" % [s + 1, a, String(t).left(90)])
			revisadas += 1
		Bots.jugar_turno(m, "codicioso", rng)
		m.terminar_turno()
		main.mostrar_dia()
		await _cuadros(2)
	_check(revisadas >= 6, "se revisaron las pantallas de varias semanas (%d)" % revisadas)
	_check(Hitos.texto(m).contains("1990") or Hitos.texto(m).contains("1991") or Hitos.texto(m) == "", "el próximo hito tiene una fecha de la época (%s)" % Hitos.texto(m))
	main.queue_free()
	DirAccess.remove_absolute(ProjectSettings.globalize_path(Tutorial.ruta))
	await _cuadros(2)


func _init() -> void:
	_correr.call_deferred()


func _correr() -> void:
	var datos := Datos.cargar_todo()
	var huella := Datos.huella(datos)
	_escenarios(datos)
	var m := _aylwin(datos)
	_guardado(datos, m)
	_temporada(datos)
	var m1891 := _largo(datos, "gob_jorge_montt_1891", 208, 77)
	_guardado(datos, m1891)
	_largo(datos, "gob_valdivia_1541", 120, 13)
	_normal(datos)
	_invalidos(datos)
	await _ui()
	_check(Datos.huella(datos) == huella, "los datos y su huella no cambian")
	if fallos > 0:
		print("test_epocas_calendario: %d fallos" % fallos)
		quit(1)
		return
	print("test_epocas_calendario OK")
	quit(0)
