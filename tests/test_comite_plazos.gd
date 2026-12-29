extends SceneTree
## La ficha del Comité promete lo que después llega (repaso del 29-dic-2026: «el tren rápido dice 8 años y +7 de aprobación; llega en 4,6 años y
## da +2,8»): el plazo entero con el ritmo de las obras, y efectos recortados a lo que la caja alcanza a pagar, en las 15 variantes. Y la misma
## línea cuesta y tarda casi lo mismo por el Comité o trazada a mano (Mario, 29-dic-2026, opción 1: «Sí a las tres»).

var _fallos := 0


func _check(c: bool, m: String) -> void:
	if not c:
		_fallos += 1
		print("FALLO COMITE PLAZOS: ", m)


func _init() -> void:
	_correr.call_deferred()


func _correr() -> void:
	var datos := Datos.cargar_todo()
	var resp: Array[Dictionary] = []
	for p in datos["ideologia"]["preguntas"]:
		resp.append(p["opciones"][1])
	var partido := GeneradorPartido.construir_partido("P", "P", "metropolitana", resp, datos["ideologia"])
	var n := 0
	var orden := {}
	for p in datos["propuestas"]:
		for v in p["variantes"]:
			n += 1
			var quien := "%s %s" % [p["id"], v["id"]]
			var m := Partida.crear(datos, 5, partido)
			m.estado.etapa = "gobierno"
			m.estado.pa_actual = 10
			m.estado.indicadores["fiscal"] = 95.0
			m.estado.indicadores["capital"] = 90.0
			m.estado.propuestas_abiertas.append(String(p["id"]))
			var dice := PanelComite.lo_que_llega(m, m.catalogo_propuestas[p["id"]], p["id"], v)
			var antes := {"fiscal": float(m.estado.indicadores["fiscal"]), "riesgo_ejecucion": float(m.estado.indicadores["riesgo_ejecucion"])}
			var r := m.aprobar_propuesta(p["id"], v["id"])
			_check(bool(r["ok"]) and is_equal_approx(float(r["ratio"]), float(dice["parte"])), "%s: la parte que se construye es la que dice" % quien)
			if not bool(r["ok"]):
				continue
			var ob: Dictionary = m.estado.obras_en_curso[-1]
			var sem := int(ObrasVista.estimacion(m, ob)["semanas"])
			_check(absf(float(dice["obra"]["anios"]) - float(v["plazo_anios"])) < 0.2, "%s: la carpeta dice %.1f años y de verdad son %.1f" % [quien, v["plazo_anios"], dice["obra"]["anios"]])
			_check(int(r["dias"]) == LineasJugador.dias_de_obra(m.estado, v, 0.1, m.catalogo_leyes), "%s: el plazo es entero aunque la caja alcance a pagar solo una parte" % quien)
			_check(absi(sem - int(dice["obra"]["semanas"])) <= maxi(2, sem / 50), "%s: dice %d semanas y la obra parte con %d" % [quien, dice["obra"]["semanas"], sem])
			var llega := 0.0
			for ef in ob["efectos_final"]:
				llega += float(ef["delta"])
			for ef in dice["efectos"]:
				if ef["ind"] == "aprobacion":
					_check(is_equal_approx(llega, float(ef["delta"])), "%s: dice %.2f de aprobación y llega %.2f" % [quien, ef["delta"], llega])
				elif absf(float(ef["delta"])) < 20.0:
					_check(absf(float(m.estado.indicadores[ef["ind"]]) - float(antes[ef["ind"]]) - float(ef["delta"])) < 0.6, "%s: %s mueve lo que dice" % [quien, ef["ind"]])
			orden[quien] = float(dice["obra"]["anios"])
			var frase := TextosLinea.cuando_abre(dice["obra"])
			_check(frase != "" and not frase.contains("%"), "%s: dice cuándo abre (%s)" % [quien, frase])
			print("%s: %.1f años en la carpeta, %.1f de verdad; %s" % [quien, v["plazo_anios"], dice["obra"]["anios"], frase])
	var tren := {"id": "obra_x", "nombre": "Tren rápido Santiago–Valparaíso · Alta velocidad completa", "propuesta": "prop_tren_valparaiso", "variante": "A"}
	_check(FamiliaObra.de(tren) == "tren_rapido" and FamiliaObra.de(tren.merged({"primer_tramo": true})) == "tren", "el primer tramo del tren no celebra la llegada al mar")
	_igual_que_a_mano(Partida.crear(datos, 5, partido))
	_muchas_obras(datos, partido)
	_por_tramos(datos)
	_corta(datos, partido)
	_sin_repetir(datos)
	_check(n == 15, "se revisaron las 15 variantes")
	if _fallos == 0:
		print("COMITE PLAZOS OK")
	quit(0 if _fallos == 0 else 1)


func _igual_que_a_mano(m: MotorTurno) -> void:
	## Las variantes que el trazado libre también ofrece, con sus mismas estaciones y su mismo tipo de línea.
	m.estado.etapa = "gobierno"
	_check(m.grafo.listo(), "sin el mapa no hay qué comparar")
	for x in [["prop_metro_norte", "A"], ["prop_metro_norte", "B"], ["prop_buses_maipu", "A"], ["prop_tranvia_oriente", "A"], ["prop_metro_suroriente", "A"], ["prop_metro_suroriente", "B"]]:
		var v: Dictionary = m.catalogo_propuestas[x[0]]["variantes"].filter(func(y: Dictionary) -> bool: return y["id"] == x[1])[0]
		var est := PackedVector2Array()
		for id in v["estaciones"]:
			est.append(m.grafo.pos[id])
		var a := m.mod.lineas.estudiar({"modo": m.mod.lineas.modo_comite(x[0], x[1]), "est": est})
		var quien := "%s %s" % x
		_check(absf(float(a["costo"]) / float(v["costo_musd"]) - 1.0) < 0.05, "%s: US$%d M por el Comité y %.0f a mano" % [quien, v["costo_musd"], a["costo"]])
		_check(absf(float(a["plazo"]) - float(v["plazo_anios"])) < 0.2, "%s: %.1f años por el Comité y %.1f a mano" % [quien, v["plazo_anios"], a["plazo"]])
		print("%s: Comité %d y %.1f años; a mano %.0f y %.1f" % [quien, v["costo_musd"], v["plazo_anios"], a["costo"], a["plazo"]])


func _muchas_obras(datos: Dictionary, partido: Dictionary) -> void:
	## Con más obras que equipos el riesgo crece cada semana: la fecha que dice la ficha lo cuenta (promedio de 12 partidas).
	var m := Partida.crear(datos, 9, partido)
	m.estado.etapa = "gobierno"
	var d: Dictionary = m.catalogo_leyes["dinamica"]
	var tranquila := int(TextosLinea.apertura_obra(m, 900, "metropolitana", 0.0, "prop_x")["semanas"])
	for i in 5:
		m.obras.iniciar(m.estado, "Obra %d" % i, 1500, "biobio", "", [])
	var dice := TextosLinea.apertura_obra(m, 900, "metropolitana", 0.0, "prop_x")
	_check(int(dice["a_la_vez"]) == 6 and TextosLinea.cuando_abre(dice).contains("6 obras a la vez"), "avisa que faltan equipos")
	_check(int(dice["semanas"]) > tranquila, "con seis obras a la vez tarda más (%d y %d semanas)" % [dice["semanas"], tranquila])
	_check(int(TextosLinea.apertura_obra(m, 900, "metropolitana", 0.0, "libre_metro")["a_la_vez"]) == 0, "las líneas trazadas a mano no ocupan esos equipos")
	var suma := 0
	for sd in 12:
		var x := Partida.crear(datos, 9, partido)
		x.estado.etapa = "gobierno"
		x.obras.rng.seed = 700 + sd
		for i in 5:
			x.obras.iniciar(x.estado, "Obra %d" % i, 1500, "biobio", "", [])
		var o := x.obras.iniciar(x.estado, "Línea", 900, "metropolitana", "", [])
		var sem := 0
		while x.estado.obras_en_curso.has(o) and sem < 900:
			x.obras.avanzar(x.estado, x.estado.dias_por_turno, func(_a: Variant, _b: Variant, _c: Variant) -> void: pass, func(_a: Variant) -> void: pass)
			var extra := maxi(0, x.estado.obras_en_curso.size() - int(d["max_obras_concurrentes"]))
			x.estado.indicadores["riesgo_ejecucion"] = clampf(x.estado.ind("riesgo_ejecucion") + extra * float(d["riesgo_por_obra_extra"]) - float(d["riesgo_regen_semanal"]), 0.0, 100.0)
			sem += 1
		suma += sem
	_check(absf(suma / 12.0 - float(dice["semanas"])) < 0.08 * float(dice["semanas"]), "dice %d semanas y tarda %.0f" % [dice["semanas"], suma / 12.0])


func _sin_repetir(datos: Dictionary) -> void:
	## Lo que terminó en la semana 1 de un gobierno no se vuelve a celebrar en la semana 2 del siguiente.
	var m := AyudaV2.gobierno(datos, 77)
	var e := m.estado
	RelojPeriodos.marcar(e)
	e.turno_actual = 1
	m.obras.iniciar(e, "Plaza", 7, "metropolitana", "", [])
	m.obras.avanzar(e, 70, func(_a: Variant, _b: Variant, _c: Variant) -> void: pass, func(_a: Variant) -> void: pass)
	e.turno_actual = 2
	_check(ObrasVista.inauguradas(m).size() == 1, "se celebra la semana en que terminó")
	RelojPeriodos.marcar(e)
	_check(ObrasVista.inauguradas(m).is_empty(), "y no otra vez en el gobierno siguiente")


func _corta(datos: Dictionary, partido: Dictionary) -> void:
	## En una partida corta (52 semanas) no se promete «en tu mandato» lo que tarda dos años.
	var m := Partida.crear(datos, 5, partido.merged({"duracion": "corta"}))
	m.estado.etapa = "gobierno"
	var o := TextosLinea.apertura_obra(m, 550, "metropolitana", 0.0, "prop_buses_maipu")
	_check(int(o["semanas"]) > m.turnos_mandato() and not bool(o["en_mandato"]), "partida corta: %d semanas no caben en %d" % [o["semanas"], m.turnos_mandato()])


func _por_tramos(datos: Dictionary) -> void:
	## Las dos ceremonias de una obra por tramos suman lo prometido, y dicen las semanas que pasaron.
	var m := AyudaV2.gobierno(datos, 77)
	var o := m.obras.iniciar(m.estado, "Tren", 700, "valparaiso", "", [{"ind": "aprobacion", "delta": 5.0}], {"propuesta": "prop_tren_valparaiso", "variante": "C"})
	var llega := [0.0]
	var frases: Array[String] = []
	var sem := 0
	while m.estado.obras_en_curso.has(o):
		m.obras.avanzar(m.estado, m.estado.dias_por_turno, func(ef: Dictionary, k: float, _r: String) -> void: llega[0] += float(ef["delta"]) * k, func(_a: Variant) -> void: pass)
		sem += 1
		m.estado.turno_actual += 1  # pasa la semana, como en MotorTurno
		m.estado.dia_actual += m.estado.dias_por_turno
		if o.has("tramo") and frases.is_empty():
			var prim := o.merged({"primer_tramo": true})
			frases.append(Inauguracion.detalles(m, prim)[0])
			_check(ObrasVista.semanas_de_obra(m, prim) == sem, "el primer tramo dice las semanas que tomó (%d y %d)" % [ObrasVista.semanas_de_obra(m, prim), sem])
			o["dias_avanzados"] = int(o["dias_avanzados"]) + 100  # acelerada: tarda menos y la ceremonia lo dice
	frases.append(Inauguracion.detalles(m, o)[0])
	_check(frases[0].contains("+2 ") or frases[0].contains("+2,0"), "el primer tramo celebra el 40 %% (%s)" % frases[0])
	_check(frases[1].contains("+3 ") or frases[1].contains("+3,0"), "al completarla, el resto (%s)" % frases[1])
	_check(is_equal_approx(llega[0], 5.0), "y juntas llega lo prometido")
	_check(ObrasVista.semanas_de_obra(m, o) == sem, "la ceremonia final también dice las semanas reales (%d y %d)" % [ObrasVista.semanas_de_obra(m, o), sem])
	Idioma.aplicar("en")
	_check(NombreCompuesto.traducir("Tren rápido Santiago–Valparaíso · Trazado propio").ends_with("Your own route"), "la variante a mano se traduce en el nombre de la obra")
	Idioma.aplicar("es")
