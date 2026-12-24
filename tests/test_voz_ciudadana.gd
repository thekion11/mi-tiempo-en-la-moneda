extends SceneTree
## Cartas de los vecinos y contingencias (sim/voz_ciudadana.gd, data/voz_ciudadana.json, game/componentes/panel_ciudadanos.gd; docs/DECISIONES.md
## §VC). Datos: comunas, regiones, sectores, medios y cartas que existen, textos que caben e inglés completo. Reglas: plazos y silencio,
## compromisos cumplidos y rotos, derivar bien y mal, averiguar, nombres propios limpios, coherencia y contradicción una sola vez, cambiar de
## opinión, tribunales; replay idéntico, nada en las épocas; y la hoja no desborda en vertical ni horizontal.

var _fallos := 0


func _check(c: bool, msg: String) -> void:
	if not c:
		_fallos += 1
		print("FALLO VOZ CIUDADANA: ", msg)


func _ef(datos: Dictionary, ef: Dictionary, donde: String) -> void:
	var sect: Array = datos["leyes"]["cadena_debates"]["sectores"]["lista"]
	for k in ef:
		_check(k in ["regional", "nacional", "fiscal", "capital", "sectores"], "%s: efecto desconocido %s" % [donde, k])
	for s in ef.get("sectores", {}):
		_check(sect.has(s) and absf(float(ef["sectores"][s])) <= 2.0, "%s: sector %s" % [donde, s])
	for k in ["regional", "nacional", "fiscal", "capital"]:
		_check(absf(float(ef.get(k, 0.0))) <= 1.8, "%s: %s fuera de rango" % [donde, k])


func _datos(datos: Dictionary) -> void:
	var d: Dictionary = datos["leyes"]["voz_ciudadana"]
	var regiones := (datos["regiones"] as Array).map(func(r: Dictionary) -> String: return String(r["id"]))
	var cartas := {}
	for c in datos["cartas"]:
		cartas[String(c["id"])] = String(c.get("categoria", ""))
	_check((d["concretas"] as Dictionary).size() == 12 and (d["nombres"] as Dictionary).size() == 8 and (d["ambiguas"] as Dictionary).size() == 10 and (d["contingencias"] as Dictionary).size() == 20, "12 exigencias, 8 lugares, 10 cartas ambiguas y 20 contingencias")
	for g in VozCiudadana.GRUPOS:
		for id in d[g]:
			var x: Dictionary = d[g][id]
			_check(regiones.has(x["region"]) and String(x["comuna"]) != "" and String(x["texto"]).length() <= 220, "%s: región, comuna y texto que cabe" % id)
			_check(x.get("opciones", [1, 2, 3]).size() == 3, "%s: tres salidas" % id)
			for o in x.get("opciones", []):
				_ef(datos, o["efectos"], String(id))
				_check(String(o["texto"]).length() <= 48 and String(o["remate"]) != "", "%s: opción larga o sin remate" % id)
	for id in d["concretas"]:
		_check(cartas.values().has(String(d["concretas"][id]["categoria"])) and TextosCiudadanos.AREAS.has(String(d["concretas"][id]["categoria"])), "%s: hay cartas de esa área" % id)
	for id in d["contingencias"]:
		var x: Dictionary = d["contingencias"][id]
		_check(not TextosPrensa.medio(String(x["medio"])).is_empty() and (d["reglas"]["contingencias"]["no_corresponde"] as Dictionary).has(x["tipo"]), "%s: medio o tipo" % id)
		_check((x["cartas_a_favor"] as Array).all(func(c: String) -> bool: return cartas.has(c)), "%s: carta que no existe" % id)
		for p in ["favor", "contra", "matiz"]:
			_ef(datos, x["posturas"][p]["efectos"], String(id))
	var en: Dictionary = Datos.leer_json("res://data/i18n/en/voz_ciudadana.json")["textos"]
	for ruta in en:
		_check(IdiomaDatos._en_ruta(d, ruta) is String and String(en[ruta]) != "", "inglés de una ruta que no existe: " + ruta)
		_check(String(en[ruta]).contains("{jugador}") == String(IdiomaDatos._en_ruta(d, ruta)).contains("{jugador}"), "marca perdida: " + ruta)


func _limpio(m: MotorTurno) -> Dictionary:
	var s := m.mod.ciudadanos.estado()
	s["ab"] = []
	s["comp"] = []
	s["op"] = {}
	s["h"] = []
	s["px"] = 9999
	s["pc"] = 9999
	return s


func _abrir(m: MotorTurno, t: String, id: String) -> void:
	m.mod.ciudadanos._abrir(m, m.mod.ciudadanos.estado(), t, id, m.eventos.semana_abs(), 3)
	m.estado.pa_actual = 3


func _semana(m: MotorTurno) -> void:
	for k in ["aprobacion", "cohesion", "fiscal", "capital"]:
		m.estado.indicadores[k] = 50.0
	m.terminar_turno()


func _jugada(m: MotorTurno, id: String, region: String = "") -> void:
	m.estado.registrar_accion("carta", {"id": id, "costo": 1, "ministro": "", "region": region, "delegada": false}, true)


func _ultimo(m: MotorTurno) -> String:
	var h: Array = m.mod.ciudadanos.estado()["h"]
	return "" if h.is_empty() else String(h[-1]["r"])


func _reglas(datos: Dictionary) -> void:
	var m := AyudaV2.gobierno(datos, 7, [])
	m.terminar_turno()
	var c := m.mod.ciudadanos
	var s := _limpio(m)
	_check(c.activo() and is_equal_approx(c.palabra(), 50.0) and c.tramo() == "media", "tu palabra empieza en la mitad")
	_abrir(m, "concretas", "agua_martes")  # le toca al gobierno
	_check(String(c.actuar("derivar", "agua_martes")["r"]) == "derivar_mal" and c.palabra() < 50.0, "derivar lo tuyo sale mal")
	_check(not bool(c.actuar("derivar", "agua_martes")["ok"]), "no se responde dos veces")
	_abrir(m, "concretas", "semaforo_rojo")
	_check(String(c.actuar("derivar", "semaforo_rojo")["r"]) == "derivar_bien", "lo del municipio, al municipio")
	_abrir(m, "concretas", "pasarela_rio")
	var ap := float(m.estado.aprobacion_regional["losrios"])
	_check(bool(c.actuar("resolver", "pasarela_rio")["ok"]) and m.estado.pa_actual == 2 and float(m.estado.aprobacion_regional["losrios"]) > ap, "resolver cuesta un movimiento y la región lo nota")
	_abrir(m, "concretas", "ultima_micro")
	m.estado.pa_actual = 0
	_check(String(c.revisar("resolver", "ultima_micro")["razon"]) == "pa_insuficiente", "sin movimientos no se resuelve")
	for _k in range(3):
		_semana(m)
	_check(_ultimo(m) == "silencio" and c.abiertas().is_empty() and c.noticias().size() == 1, "vence en silencio y se avisa")
	c.leer()
	_check(c.noticias().is_empty(), "leída, deja de avisar")
	_compromisos(datos, m, s)
	_opiniones(m)
	_ambiguas_y_nombres(m)
	LiberarMotor.liberar(m)


func _compromisos(datos: Dictionary, m: MotorTurno, s: Dictionary) -> void:
	var c := m.mod.ciudadanos
	for id in ["ultima_micro", "posta_sin_medico", "ambulancia_ferry"]:
		_abrir(m, "concretas", id)
		_check(bool(c.actuar("comprometer", id)["ok"]), "comprometerse con " + String(id))
	_abrir(m, "concretas", "humo_julio")
	_check(String(c.revisar("comprometer", "humo_julio")["razon"]) == "ciudadanos_muchos_compromisos", "tres compromisos como máximo")
	c.actuar("explicar", "humo_julio")
	var salud := (datos["cartas"] as Array).filter(func(x: Dictionary) -> bool: return String(x.get("categoria", "")) == "salud")
	var regional := (datos["cartas"] as Array).filter(func(x: Dictionary) -> bool: return String(x.get("categoria", "")) == "salud" and FichaCarta.alcance(x) == Idioma.t("aprobación regional"))
	if not regional.is_empty():  # una carta regional jugada en otra parte no llega al vecino que la pidió
		_jugada(m, String(regional[0]["id"]), "arica")
		_semana(m)
		_check(_ultimo(m) != "cumplido" and (s["comp"] as Array).size() == 3, "una carta para otra región no cumple")
	_jugada(m, String(salud[0]["id"]))
	_semana(m)
	_check(_ultimo(m) == "cumplido" and (s["comp"] as Array).size() == 2, "una carta de salud cumple uno solo")
	var pal := c.palabra()
	for _k in range(int(c.cfg()["reglas"]["exigencias"]["comprometer"]["plazo_semanas"])):
		_semana(m)
	_check((s["comp"] as Array).is_empty() and _ultimo(m) == "incumplido" and c.palabra() <= pal - 12.0, "lo que no cumples se cobra")


func _opiniones(m: MotorTurno) -> void:
	var c := m.mod.ciudadanos
	_limpio(m)
	for par in [["congelar_luz", "favor", "coherente"], ["bombilla_papel", "contra", "contradiccion"], ["mas_colegio", "matiz", ""]]:
		_abrir(m, "contingencias", par[0])
		c.actuar("opinar", par[0], par[1])
		var h := (c.estado()["h"] as Array).size()
		var cid := String(c.ficha("contingencias", par[0])["cartas_a_favor"][0])
		_check((VozCiudadanaLectura.contra(m, cid) == 0) == (par[1] == "contra"), "la mano avisa solo si te contradices: %s" % par[0])
		for _k in range(2):  # la misma carta dos veces: solo se nota la primera
			_jugada(m, cid)
		_semana(m)
		_check((c.estado()["h"] as Array).size() == h + (0 if par[2] == "" else 1) and (par[2] == "" or _ultimo(m) == par[2]), "%s con postura %s" % [par[0], par[1]])
	var con := VozCiudadanaLectura.contradicciones(m)
	_check(con.size() == 1 and String(con[0]["titulo"]) == "La bombilla de papel" and VozCiudadanaLectura.contra(m, "cur_medioambiente_plastico_un_uso") < 0, "la contradicción queda para el debate y deja de avisar")
	_abrir(m, "contingencias", "camaras_barrio")
	c.actuar("opinar", "camaras_barrio", "contra")
	_check(bool(c.actuar("cambiar", "camaras_barrio")["ok"]) and m.estado.pa_actual == 2, "reconocer que cambiaste cuesta un movimiento")
	_check(not bool(c.actuar("cambiar", "camaras_barrio")["ok"]), "se cambia una sola vez")
	_jugada(m, "cur_seguridad_camaras_barrios")
	_semana(m)
	_check(_ultimo(m) == "coherente", "después de reconocerlo, la carta ya no te contradice")
	_abrir(m, "contingencias", "camaras_barrio")
	_check(c.actuar("opinar", "camaras_barrio", "contra").has("cambio"), "si vuelven a preguntar y dices lo contrario, lo notan")
	var cap := m.estado.ind("capital")
	_abrir(m, "contingencias", "caso_empresario")
	c.actuar("opinar", "caso_empresario", "favor")
	_check(m.estado.ind("capital") < cap, "opinar de un caso en tribunales cuesta capital")
	var pal := c.palabra()
	_abrir(m, "contingencias", "fallo_incomodo")
	c.actuar("opinar", "fallo_incomodo", "no_corresponde")
	_check(c.palabra() > pal, "no opinar de un fallo es prudente")


func _ambiguas_y_nombres(m: MotorTurno) -> void:
	var c := m.mod.ciudadanos
	_limpio(m)
	_abrir(m, "ambiguas", "el_mural")
	_check(bool(c.actuar("averiguar", "el_mural")["ok"]) and bool(c.abiertas()[0]["av"]) and not bool(c.actuar("averiguar", "el_mural")["ok"]), "averiguar una vez y la carta sigue abierta")
	_check(not bool(c.actuar("elegir", "el_mural", "2")["ciegas"]), "si averiguaste, no falta nada")
	var ciegas := 0
	for id in c.cfg()["ambiguas"]:
		_abrir(m, "ambiguas", id)
		ciegas += int(bool(c.actuar("elegir", id, "0")["ciegas"]))
	_check(ciegas >= 1 and ciegas <= 7, "a ciegas falla a veces: %d de 10" % ciegas)
	for t in ["", "   ", "Calle <b>", "Un nombre larguísimo que no cabe", "ruta|1", "a\nb"]:
		_check(VozCiudadana.nombre_limpio(t, 24) == "", "nombre que no va en un letrero: «%s»" % t)
	_check(VozCiudadana.nombre_limpio("  Plaza  Doña Ñusta 2.° ", 24) == "Plaza Doña Ñusta 2.°", "se limpian los espacios")
	_abrir(m, "nombres", "puente_nuevo")
	_check(String(c.revisar("nombrar", "puente_nuevo", "=<x>")["razon"]) == "ciudadanos_nombre", "nombre inválido")
	m.estado.partido["desafio"] = {}
	_check(not bool(c.revisar("nombrar", "puente_nuevo", "=Puente de la Abuela")["ok"]) and bool(c.revisar("nombrar", "puente_nuevo", "0")["ok"]), "en el desafío no se escribe el nombre")
	m.estado.partido.erase("desafio")
	var r := c.actuar("nombrar", "puente_nuevo", "=Puente de la Abuela")
	_check(String(r["r"]) == "rechazado" or String(c.estado()["nom"][-1]["nombre"]) == "Puente de la Abuela", "tu nombre queda guardado")
	_abrir(m, "nombres", "plaza_puerto")
	_check(int(c.actuar("votar", "plaza_puerto")["k"]) == 0 and int(c.estado()["nom"][-1]["k"]) == 0, "los vecinos eligen el que más quieren")
	_check(VozCiudadanaLectura.nombres(m, "valparaiso").size() == 1 and TextosCiudadanos.lugar(m, VozCiudadanaLectura.nombres(m, "valparaiso")[0]).contains("Estibadores"), "el nombre queda en su región")
	for x in c.estado()["h"]:
		_check(TextosCiudadanos.resumen(m, x).length() > 12, "resumen vacío")


func _gobierno(datos: Dictionary, sd: int, rng: RandomNumberGenerator) -> MotorTurno:
	var resp: Array[Dictionary] = []
	for pr in datos["ideologia"]["preguntas"]:
		resp.append(pr["opciones"][1])
	var m := Partida.crear(datos, sd, GeneradorPartido.construir_partido("Prueba", "PRU", "metropolitana", resp, datos["ideologia"]))
	Bots.jugar_previa(m)
	while m.estado.etapa != "gobierno" and m.estado.turno_actual <= int(datos["leyes"]["hemiciclo"]["semanas_campana"]):
		Bots.jugar_turno(m, "humano", rng)
		m.terminar_turno()
	return m if Bots.elegir(m, datos, "humano", rng) else null


func _mandato(datos: Dictionary, sd: int) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = sd
	var m := _gobierno(datos, sd, rng)
	if m == null:
		_check(false, "la semilla %d no llega a gobernar" % sd)
		return
	var c := m.mod.ciudadanos
	var vistas := {}
	var max_ab := 0
	while m.estado.etapa == "gobierno" and m.estado.turno_actual <= 208:
		for x in c.abiertas():
			if not vistas.has("%s:%d" % [x["id"], int(x["sem"])]):
				vistas["%s:%d" % [x["id"], int(x["sem"])]] = String(x["t"])
				if String(x["t"]) == "nombres" and not vistas.values().has("propio"):
					vistas["propio"] = "propio"
					c.actuar("nombrar", String(x["id"]), "=Los Ñandúes 2")
		max_ab = maxi(max_ab, c.abiertas().size())
		Bots.jugar_turno(m, "humano", rng)
		m.terminar_turno()
	var tipos := vistas.values()
	print("  semilla %d: semana %d · concretas %d, ambiguas %d, nombres %d, contingencias %d · palabra %d" % [sd, m.estado.turno_actual, tipos.count("concretas"), tipos.count("ambiguas"),
			tipos.count("nombres"), tipos.count("contingencias"), roundi(c.palabra())])
	_check(max_ab <= 3, "a lo más dos exigencias y una contingencia a la vez")
	if m.estado.turno_actual > 200:
		_check(tipos.count("concretas") >= 10 and tipos.count("ambiguas") >= 6 and tipos.count("nombres") >= 5 and tipos.count("contingencias") >= 18, "un mandato trae de todo")
	var g: Dictionary = JSON.parse_string(JSON.stringify(m.estado.exportar_guardado(Datos.huella(datos))))
	_check(ValidarGuardado.guardado_valido(g), "guardado válido")
	var m2 := Partida.reproducir(datos, g)
	_check(m2 != null and m2.estado.calcular_huella() == m.estado.calcular_huella(), "replay idéntico")
	LiberarMotor.liberar(m2)
	LiberarMotor.liberar(m)


func _epoca(datos: Dictionary) -> void:
	var ep := Epoca.epoca_de("gob_aylwin_1990")
	var esc: Variant = Epoca.a_escenario(datos, ep, "gob_aylwin_1990") if not ep.is_empty() else null
	var m := AyudaV2.gobierno(datos, 3, [])
	m.estado.partido["escenario"] = esc
	m.estado.extra.erase("ciudadanos")
	m.mod.ciudadanos.amanecer()
	_check(esc != null and not m.mod.ciudadanos.activo(), "en una época no llegan cartas de hoy")
	LiberarMotor.liberar(m)


func _cabe(p: Control, que: String) -> void:
	var t: Control = p.get_node("Tarjeta")
	_check(t.size.x <= root.get_visible_rect().size.x and t.size.y <= root.get_visible_rect().size.y, que + " desborda")


func _hoja(datos: Dictionary) -> void:
	for tam in [Vector2i(390, 693), Vector2i(1280, 720)]:
		root.size = tam
		var m := AyudaV2.gobierno(datos, 7, [])
		m.terminar_turno()
		_limpio(m)
		for par in [["concretas", "agua_martes"], ["ambiguas", "perros_sueltos"], ["nombres", "estacion_metro"], ["contingencias", "licencias_medicas"]]:
			_abrir(m, par[0], par[1])
			var p := PanelCiudadanos.crear(m, Callable())
			root.add_child(p)
			await process_frame
			_cabe(p, "la bandeja")
			(p.find_child("Carta_" + String(par[1]), true, false) as Button).pressed.emit()
			await process_frame
			_cabe(p, String(par[1]))
			var ops := p.find_children("CartaOpcion*", "", true, false)
			_check(ops.size() == 4, "%s: cuatro respuestas a la vista (%d)" % [par[1], ops.size()])
			if String(par[0]) == "ambiguas":  # averiguar deja la carta abierta, sin esa opción
				(ops[0] as CartaOpcion).pressed.emit()
				await process_frame
				ops = p.find_children("CartaOpcion*", "", true, false)
				_check(ops.size() == 3, "después de averiguar quedan tres salidas")
			if String(par[0]) == "nombres":
				var le := p.find_child("Nombre", true, false) as LineEdit
				le.text_changed.emit("Los Copihues")
				_check(not (p.find_child("Proponer", true, false) as Button).disabled, "un nombre propio se puede proponer")
			(ops[-1] as CartaOpcion).pressed.emit()
			await process_frame
			_cabe(p, "el resultado")
			_check(String(par[0]) != "concretas" or p.find_child("Timbre", true, false) != null, "la exigencia respondida lleva su timbre")
			_check(m.mod.ciudadanos.abiertas().is_empty(), "%s: la carta decide" % par[1])
			(p.find_child("Seguir", true, false) as Button).pressed.emit()
			await process_frame
		LiberarMotor.liberar(m)


func _init() -> void:
	_correr.call_deferred()


func _correr() -> void:
	var datos := Datos.cargar_todo()
	_datos(datos)
	_reglas(datos)
	for sd in [501, 502, 503]:
		_mandato(datos, sd)
	_epoca(datos)
	await _hoja(datos)
	print("test_voz_ciudadana: ", "OK" if _fallos == 0 else "%d fallos" % _fallos)
	quit(0 if _fallos == 0 else 1)
