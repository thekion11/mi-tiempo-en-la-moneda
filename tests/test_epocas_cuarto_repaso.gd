extends SceneTree
## Repaso conjunto 2, segundo revisor de épocas (R1 · E5, E6 y lo que vio jugando; 29-dic-2026). Cinco errores confirmados:
## (1) E5 · Plebiscito de 1988: en la semana 6 salían juntos «La noche del 5 de octubre» (53,3 % para el No) y «El conteo es transparente»
##     («El No gana con el 56 %»), y si la legitimidad cerraba la semana en 72 o más la pantalla final decía «en tu partida ganó el Sí»:
##     «Reconocer la derrota» (+6) era lo que hacía ganar al Sí. Ahora el final se decide al empezar su semana (finales › al_amanecer) y
##     lo que elijas esa semana no lo da vuelta; la noche y el aviso del medidor ya no afirman quién ganó. El Sí sigue siendo posible.
## (2) E6 · «En cuatro semanas se elige a quien te sucede» (evt_elecciones_a4, día 1321 fijo) caía con 6,4 años por delante con Bulnes,
##     Montt y Pérez, y con 2,4 a 2,7 en otros: ahora se cuenta desde el fin real del mandato (eventos_genericos › desde_el_fin).
## (3) Obras de hoy (data/regiones_voz.json: la desaladora del valle de Azapa, el parque inundable de Santiago poniente) que gobernadores
##     y alcaldes piden en 1833: antes de 1990 la época no trae obras de voz (cáscara › ocultar «obras_voz»).
## (4) Frei Montalva (1964-1970): el terremoto genérico de época llega hasta 1964 y evt_terremoto empieza en 1965, así que tenía uno el
##     primer mes y ninguno en seis años. Ahora evt_terremoto le llega desde el 1 de enero de 1965 (eventos_genericos › en_curso), con
##     el tope de veces de época (director_eventos › _tope).
## (5) En 1541 la ficha de la región decía «0,0 mil habitantes»: en una época, sin dato de población para esa fecha se dice «sin datos».

const PLEB := "gob_plebiscito_1988"
const ELECCION := "evt_elecciones_a4"
const TERREMOTO := "evt_terremoto"

var fallos := 0


func _init() -> void:
	_correr.call_deferred()


func _check(c: bool, msg: String) -> void:
	if not c:
		fallos += 1
		print("FALLO: ", msg)


func _partida(datos: Dictionary, esc: Variant, s: int) -> MotorTurno:
	var respuestas: Array[Dictionary] = []
	for p in datos["ideologia"]["preguntas"]:
		respuestas.append(p["opciones"][1])
	var partido := GeneradorPartido.construir_partido("Partido Prueba", "PRU", "metropolitana", respuestas, datos["ideologia"])
	if esc is Dictionary:
		partido["previa"] = true
		partido["semana_partido"] = true
		partido["escenario"] = esc
	var m := Partida.crear(datos, s, partido)
	m.elegir_gabinete(m.estado.gabinete.duplicate())
	return m


func _esc(datos: Dictionary, gob: String) -> Dictionary:
	return Epoca.a_escenario(datos, Epoca.epoca_de(gob), gob)


func _correr() -> void:
	var datos := Datos.cargar_todo()
	_plebiscito(datos)
	_eleccion(datos)
	_obras(datos)
	_terremoto_frei(datos)
	await _poblacion(datos)
	print("test_epocas_cuarto_repaso: ", "OK" if fallos == 0 else "%d fallos" % fallos)
	quit(0 if fallos == 0 else 1)


# ---------------------------------------------------------------- (1) E5 plebiscito

func _semana_final(datos: Dictionary, umbral_amanecer: float, umbral_cierre: float) -> Dictionary:
	## Juega el plebiscito hasta la semana del final con el umbral `umbral_amanecer` al empezarla y `umbral_cierre` al cerrarla (lo que
	## cambia dentro de la semana: reconocer la derrota suma legitimidad). Devuelve {final, alternativo, eventos de la semana}.
	var esc := _esc(datos, PLEB)
	var m := _partida(datos, esc, 7)
	var e := m.estado
	var f: Dictionary = (e.partido["escenario"]["finales"] as Array)[0]
	var semana := EscenarioFinales.semana_de(m, f)
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	var evs: Array = []
	while e.etapa == "gobierno" and e.turno_actual < semana:
		Bots.jugar_turno(m, "experto", rng)
		if e.turno_actual == semana - 1:
			f["si"][0]["bajo"] = umbral_amanecer
		m.terminar_turno()
	if e.turno_actual == semana:
		evs = m.ultimos_eventos.duplicate()
		f["si"][0]["bajo"] = umbral_cierre
		for ev in m.ultimos_eventos:
			if String(ev["id"]) == "esc_ev_1988_noche":
				m.eventos.decidir("esc_ev_1988_noche", 0)  # reconocer el resultado (+6 de legitimidad)
		m.terminar_turno()
	var r := {"final": String(e.resultado_final.get("final_historico", "")), "alternativo": String(e.resultado_final.get("final_alternativo", "")),
		"eventos": evs, "etapa": e.etapa}
	LiberarMotor.liberar(m)
	return r


func _plebiscito(datos: Dictionary) -> void:
	var esc := _esc(datos, PLEB)
	var fs := EscenarioFinales.de(esc)
	_check(fs.size() == 1 and fs[0].get("al_amanecer") == true, "el final del plebiscito se decide al empezar su semana (al_amanecer)")
	_check(Escenario.errores(esc, datos, true).is_empty(), "el escenario del plebiscito es válido: %s" % str(Escenario.errores(esc, datos, true)))
	var umbral := float(fs[0]["si"][0]["bajo"]) if not fs.is_empty() else 0.0
	_check(umbral > 50.0 and umbral < 100.0, "el Sí pide una legitimidad alta pero alcanzable (umbral %s)" % str(umbral))
	for ev in esc.get("eventos", []):
		if String(ev["id"]) == "esc_ev_1988_noche":
			var txt := String(ev["descripcion"]) + " " + " ".join((ev["opciones"] as Array).map(func(o: Dictionary) -> String: return String(o["texto"])))
			_check(not txt.contains("53,3") and not txt.contains("derrota") and not txt.contains("No gana"), "la noche del 5 de octubre no afirma quién ganó: %s" % txt)
	var vot: Dictionary = esc["medidor"]["votacion"]
	for lado in ["si", "no"]:
		var d := String(vot[lado]["descripcion"])
		_check(not d.contains("gana") and not d.contains("56"), "el aviso «%s» del medidor no dice quién ganó: %s" % [String(vot[lado]["titulo"]), d])
	# El caso del revisor: al empezar la semana la legitimidad no alcanza (gana el No); reconocerlo la sube por sobre el umbral al cerrar.
	var r := _semana_final(datos, 100.0, 1.0)
	_check(r["final"] == "plebiscito_1988" and r["alternativo"] == "", "lo de la semana no da vuelta el plebiscito: gana el No (final %s, alternativo %s)" % [r["final"], r["alternativo"]])
	var titulos: Array = (r["eventos"] as Array).map(func(ev: Dictionary) -> String: return String(ev["titulo"]))
	_check(titulos.has("La noche del 5 de octubre"), "la noche del 5 de octubre llega en la semana del final (%s)" % str(titulos))
	for ev in r["eventos"]:
		_check(not String(ev["descripcion"]).contains("No gana") and not String(ev["descripcion"]).contains("53,3"), "«%s» no afirma un resultado: %s" % [String(ev["titulo"]), String(ev["descripcion"])])
	# El Sí sigue siendo posible: con la legitimidad sobre el umbral al empezar la semana, gana aunque baje después.
	var s := _semana_final(datos, 1.0, 100.0)
	_check(s["alternativo"] == "plebiscito_1988" and s["final"] == "", "con legitimidad alta al empezar la semana gana el Sí (alternativo %s, final %s)" % [s["alternativo"], s["final"]])
	var malo := esc.duplicate(true)
	malo["finales"][0]["al_amanecer"] = "si"
	_check(Escenario.errores(malo, datos, false).any(func(t: String) -> bool: return t.contains("al_amanecer")), "la seguridad rechaza «al_amanecer» que no es true o false")


# ---------------------------------------------------------------- (2) E6 elección presidencial

func _eleccion(datos: Dictionary) -> void:
	var dia_juego := 0
	for ev in datos["eventos"]:
		if String(ev["id"]) == ELECCION:
			dia_juego = int(ev["dia_objetivo"])
	var antes_del_fin := int(datos["leyes"]["hemiciclo"]["duracion_mandato_dias"]) - dia_juego
	var vistos := 0
	var largos := 0
	for ep in Epoca.indice().get("epocas", []):
		for g in ep["gobiernos"]:
			var gid := String(g["id"])
			var esc := _esc(datos, gid)
			if not esc.has("calendario") or (esc.get("quitar_eventos", []) as Array).has(ELECCION):
				continue
			var dur := int(EscenarioCalendario.datos_con(datos, esc)["leyes"]["hemiciclo"]["duracion_mandato_dias"])
			var dia := int((esc.get("mover_eventos", {}) as Dictionary).get(ELECCION, dia_juego))
			vistos += 1
			largos += 1 if dur > int(datos["leyes"]["hemiciclo"]["duracion_mandato_dias"]) + 30 else 0
			_check(dur - dia == antes_del_fin, "%s: «En cuatro semanas se elige…» el día %d de %d: quedan %d días (en el juego, %d)" % [gid, dia, dur, dur - dia, antes_del_fin])
			if gid == "gob_bulnes_1841":
				_check(Escenario.errores(esc, datos, true).is_empty(), "el escenario de Bulnes es válido: %s" % str(Escenario.errores(esc, datos, true)))
	_check(vistos > 20 and largos > 5, "se revisan los gobiernos con elección (%d, %d de más de 4 años)" % [vistos, largos])


# ---------------------------------------------------------------- (3) obras de hoy

func _obras(datos: Dictionary) -> void:
	var todas := {}
	for r in (datos["regiones_voz"]["regiones"] as Dictionary).values():
		for o in r.get("obras", []):
			todas[String(o)] = true
	for a in datos["regiones_voz"]["alcaldes"]:
		if String(a.get("obra", "")) != "":
			todas[String(a["obra"])] = true
	var m := _partida(datos, _esc(datos, "gob_prieto_1831"), 3)
	var v := m.mod.voz
	_check(v.activo() and (v.obras_de as Array).all(func(l: Array) -> bool: return l.is_empty()), "1831: los gobernadores no piden obras de hoy")
	var pide := ""
	for reg in ["arica", "metropolitana", "biobio"]:
		var vista: Dictionary = v.eventos.vista(reg)
		for a in [vista.get("gobernador", {})] + (vista.get("alcaldes", []) as Array):
			pide += String((a as Dictionary).get("pide", ""))
	_check(pide == "", "1831: en la ficha nadie pide una obra de hoy (%s)" % pide)
	var rng := RandomNumberGenerator.new()
	rng.seed = 3
	var vistas := ""
	for i in range(78):
		Bots.jugar_turno(m, "experto", rng)
		for ev in m.ultimos_eventos:
			for o in todas.keys():
				if String(ev.get("descripcion", "")).contains(String(o)) or String(ev.get("titulo", "")).contains(String(o)):
					vistas += " «%s» (%s)" % [o, String(ev["titulo"])]
		m.terminar_turno()
		if m.estado.etapa != "gobierno":
			break
	_check(vistas == "", "1831-1832: ningún evento pide una obra de hoy:%s" % vistas)
	LiberarMotor.liberar(m)
	for caso in [[null, "hoy"], [_esc(datos, "gob_aylwin_1990"), "1990"]]:
		var mh := _partida(datos, caso[0], 3)
		_check((mh.mod.voz.obras_de as Array).any(func(l: Array) -> bool: return not l.is_empty()), "%s: los gobernadores sí piden obras" % caso[1])
		LiberarMotor.liberar(mh)


# ---------------------------------------------------------------- (4) terremoto con Frei Montalva

func _terremoto_frei(datos: Dictionary) -> void:
	var esc := _esc(datos, "gob_frei_1964")
	_check(not (esc.get("quitar_eventos", []) as Array).has(TERREMOTO), "Frei Montalva (1964) conserva el terremoto de hoy")
	var inicio := String(esc["calendario"]["inicio_mandato"])
	var dia_1965 := EscenarioCalendario.dias("1965-01-01") - EscenarioCalendario.dias(inicio) + 1
	_check(int((esc.get("mover_eventos", {}) as Dictionary).get(TERREMOTO, 0)) == dia_1965, "el terremoto de hoy puede salir desde el 1-ene-1965 (día %d)" % dia_1965)
	_check(Escenario.errores(esc, datos, true).is_empty(), "el escenario de Frei es válido: %s" % str(Escenario.errores(esc, datos, true)))
	for gob in ["gob_alessandri_rodriguez_1958", "gob_valdivia_1541", "gob_prieto_1831"]:
		var e2 := _esc(datos, gob)
		_check((e2.get("quitar_eventos", []) as Array).has(TERREMOTO) and not (e2.get("mover_eventos", {}) as Dictionary).has(TERREMOTO), "%s sigue sin el terremoto de hoy" % gob)
	var m := _partida(datos, esc, 5)
	var ev: Dictionary = {}
	for x in m.catalogo_eventos:
		if String(x["id"]) == TERREMOTO:
			ev = x
	_check(not ev.is_empty() and int((ev.get("requiere", {}) as Dictionary).get("dia_min", 0)) == dia_1965, "en la partida de Frei el terremoto pide el día %d" % dia_1965)
	if not ev.is_empty():
		m.estado.dia_actual = dia_1965 - 1
		_check(not m.eventos._cumple_requisitos(ev), "en 1964 el terremoto de hoy no puede salir")
		m.estado.dia_actual = dia_1965
		_check(m.eventos._cumple_requisitos(ev), "desde 1965 sí puede salir")
	var alea := false
	for x in m.catalogo_eventos:
		alea = alea or (String(x["id"]) == TERREMOTO and String(x["tipo"]) == "aleatorio_semilla" and String(x["etapa"]) == "gobierno")
	_check(alea, "el terremoto de hoy está en el sorteo al azar del gobierno de Frei")
	LiberarMotor.liberar(m)
	# Jugado entero: nunca antes de 1965 y nunca más veces que el tope de época (su peso de sorteo es bajo: no tiene por qué salir).
	var cfg: Dictionary = datos["leyes"]["director_eventos"]
	var total := 0
	for s in [1, 2, 3]:
		var mf := _partida(datos, esc, s)
		var rng := RandomNumberGenerator.new()
		rng.seed = s
		var veces := 0
		var ult := -1
		var semanas := 0
		while mf.estado.etapa == "gobierno" and semanas < 400:
			Bots.jugar_turno(mf, "experto", rng)
			var oc := int(mf.estado.eventos_ocurridos.get(TERREMOTO, -1))
			if oc != ult and oc >= 0:
				veces += 1
				ult = oc
				_check(mf.estado.dia_actual >= dia_1965, "semilla %d: el terremoto de hoy sale el día %d, antes de 1965" % [s, mf.estado.dia_actual])
			mf.terminar_turno()
			semanas += 1
		var tope := int(cfg["tope_veces_epoca"]) + int(cfg["tope_veces_epoca"]) * semanas / int(cfg["semanas_tope_veces_epoca"]) + 1
		_check(veces <= tope, "semilla %d: el terremoto sale %d veces (tope %d)" % [s, veces, tope])
		print("Frei semilla %d: %d semanas, evt_terremoto ×%d" % [s, semanas, veces])
		total += veces
		LiberarMotor.liberar(mf)
	print("Frei: evt_terremoto ×%d en tres mandatos (peso de sorteo bajo, como en los demás gobiernos desde 1965)" % total)


# ---------------------------------------------------------------- (5) población en 1541

func _poblacion(datos: Dictionary) -> void:
	var m := _partida(datos, _esc(datos, "gob_valdivia_1541"), 11)
	for reg in ["arica", "metropolitana"]:
		_check(bool(FichaRegion.datos_region(m, reg).get("pob_sin_datos", false)), "1541, %s: sin dato de población para esa fecha" % reg)
	var hoy := _partida(datos, null, 11)
	_check(not bool(FichaRegion.datos_region(hoy, "arica").get("pob_sin_datos", false)), "la partida de hoy sigue mostrando la población")
	var f := FichaRegion.crear(m, "arica")
	root.add_child(f)
	await process_frame
	var textos := ""
	for n in f.find_children("*", "Label", true, false):
		textos += (n as Label).text + " | "
	_check(not textos.contains("mil habitantes") and textos.contains("sin datos"), "1541: la ficha de Arica no dice «0,0 mil habitantes»: %s" % textos.left(200))
	f.queue_free()
	await process_frame
	var fh := FichaRegion.crear(hoy, "arica")
	root.add_child(fh)
	await process_frame
	var th := ""
	for n in fh.find_children("*", "Label", true, false):
		th += (n as Label).text + " | "
	_check(th.contains("mil habitantes"), "hoy la ficha muestra la población")
	fh.queue_free()
	LiberarMotor.liberar(m)
	LiberarMotor.liberar(hoy)
