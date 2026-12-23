extends SceneTree
## Ronda 2, área épocas: mecánica propia de época (sim/escenario_medidor.gd, sim/epoca_mecanica.gd) y ramas de los hechos
## (sim/escenario_ramas.gd, sim/epoca_ramas.gd). Revisa la validación (casos malos y buenos, como tools/validar_escenarios_medidor.py),
## que cada época trae su medidor, que la polarización de la Unidad Popular sube y empuja la inflación sobre el techo de hoy, que la
## rotativa censura a un ministro, que la votación de 1988 se decide por las garantías, que las huelgas y protestas siguen siendo
## decisiones con caminos que llegan en cadena (y ningún aviso de memoria recibe ramas), y que el guardado se reproduce igual.

var _fallos := 0


func _check(cond: bool, msg: String) -> void:
	if not cond:
		_fallos += 1
		print("FALLO: ", msg)


func _partido(datos: Dictionary, esc: Variant) -> Dictionary:
	var respuestas: Array[Dictionary] = []
	for p in datos["ideologia"]["preguntas"]:
		respuestas.append(p["opciones"][1])
	var partido := GeneradorPartido.construir_partido("Partido Prueba", "PRU", "metropolitana", respuestas, datos["ideologia"])
	partido["escenario"] = esc
	return partido


func _esc(datos: Dictionary, gob: String) -> Dictionary:
	return Epoca.a_escenario(datos, Epoca.epoca_de(gob), gob)


func _evento(esc: Dictionary, id: String) -> Dictionary:
	for ev in esc.get("eventos", []):
		if String(ev["id"]) == id:
			return ev
	return {}


func _validacion(datos: Dictionary) -> void:
	var base: Dictionary = Datos.leer_json("res://data/escenarios/chile_2025.json")
	var ev := {"id": "esc_x", "tipo": "programado", "etapa": "gobierno", "dia_objetivo": 10, "titulo": "Hecho", "descripcion": "Algo pasa.",
		"opciones": [{"texto": "Sí", "efectos": [], "cadena": {"evento": "esc_y", "semanas": 3}}, {"texto": "No", "efectos": []}]}
	var rama := {"id": "esc_y", "tipo": "cadena", "etapa": "gobierno", "titulo": "Después", "descripcion": "Sigue.", "opciones": [{"texto": "Ok", "efectos": []}]}
	var ok := {"id": "pol", "rotulo": "Polarización", "inicial": 40, "semanal": 0.5, "desde": 1, "hasta": 10, "sigue": [{"ind": "cohesion", "peso": -0.5}],
		"decisiones": [{"evento": "esc_x", "deltas": [-5, 5]}], "carteras": ["min_interior"], "rebote": 20,
		"tramos": [{"desde": 60, "texto": "Paros", "efectos": [{"ind": "aprobacion", "delta": -0.5}], "economia": {"inflacion": 1}, "censura": true,
			"aviso": {"titulo": "Paros", "descripcion": "$rotulo llega a $valor."}}],
		"votacion": {"semana": 5, "umbral": 50, "si": {"titulo": "Sí", "descripcion": "Gana.", "efectos": [{"ind": "capital", "delta": 2}]}, "no": {"titulo": "No", "descripcion": "Pierde."}},
		"lectura": {"cada": 4, "titulo": "Lectura", "descripcion": "$rotulo: $valor. $estado", "normal": "Calma."}}
	var bueno := base.duplicate(true)
	bueno["eventos"] = [ev, rama]
	bueno["medidor"] = ok
	_check(Escenario.errores(bueno, datos).is_empty(), "un medidor y una rama bien formados son válidos: %s" % str(Escenario.errores(bueno, datos)))
	var malos := [
		{"medidor": []}, {"medidor": {"inicial": 101}}, {"medidor": {"semanal": 9}}, {"medidor": {"otra": 1}}, {"medidor": {"rotulo": ""}},
		{"medidor": {"decisiones": [{"evento": "esc_z", "deltas": [1]}]}}, {"medidor": {"decisiones": [{"evento": "esc_x", "deltas": [1, 2, 3]}]}},
		{"medidor": {"decisiones": [{"evento": "esc_x", "deltas": [99]}]}}, {"medidor": {"sigue": [{"ind": "suerte", "peso": 1}]}},
		{"medidor": {"carteras": ["min_magia"]}}, {"medidor": {"tramos": [{"desde": 70, "hasta": 60, "texto": "x"}]}},
		{"medidor": {"tramos": [{"desde": 60, "texto": "x", "economia": {"pib_magico": 1}}]}}, {"medidor": {"hasta": 999}},
		{"medidor": {"votacion": {"semana": 0, "umbral": 50, "si": {"titulo": "a", "descripcion": "b"}, "no": {"titulo": "a", "descripcion": "b"}}}},
		{"medidor": {"lectura": {"cada": 0, "titulo": "a", "descripcion": "b"}}}, {"medidor": {"lectura": {"cada": 2, "titulo": "a", "descripcion": "b", "otra": 1}}},
	]
	for caso in malos:
		var e := bueno.duplicate(true)
		e["medidor"] = caso["medidor"] if not (caso["medidor"] is Dictionary) else ok.merged(caso["medidor"], true)
		_check(not Escenario.errores(e, datos).is_empty(), "se rechaza: %s" % str(caso).left(120))
	var a_x := ev.merged({"opciones": [{"texto": "a", "efectos": [], "cadena": {"evento": "esc_x", "semanas": 2}}]}, true)
	var cero := ev.merged({"opciones": [{"texto": "a", "efectos": [], "cadena": {"evento": "esc_y", "semanas": 0}}]}, true)
	var sin_cadena := ev.merged({"opciones": [{"texto": "a", "efectos": []}]}, true)
	for evs in [[a_x, rama], [ev, rama.merged({"tipo": "programado"}, true)], [ev, rama.merged({"dia_objetivo": 3}, true)], [cero, rama], [sin_cadena, rama]]:
		var e := base.duplicate(true)
		e["eventos"] = evs
		_check(not Escenario.errores(e, datos).is_empty(), "se rechaza la rama: %s" % str(evs).left(120))


func _epocas(datos: Dictionary) -> void:
	var esperados := {"gob_allende_1970": "polarizacion", "gob_plebiscito_1988": "garantias", "gob_jorge_montt_1891": "rotativa",
		"gob_alessandri_1920": "rotativa", "gob_pinto_1876": "frente", "gob_santa_maria_1881": "frente", "gob_ohiggins_1817": "frente",
		"gob_carrera_1814": "frente", "gob_marco_del_pont_1815": "control", "gob_prieto_1831": ""}
	for gob in esperados:
		var esc := _esc(datos, gob)
		var c := EscenarioMedidor.de(esc)
		_check(String(c.get("id", "")) == String(esperados[gob]), "%s: medidor «%s» (%s)" % [gob, esperados[gob], c.get("id", "")])
		_check(Escenario.errores(esc, datos).is_empty(), "%s: escenario válido" % gob)
		for d in c.get("decisiones", []):
			var ev := _evento(esc, String(d["evento"]))
			_check(not ev.is_empty() and (d["deltas"] as Array).size() <= (ev.get("opciones", []) as Array).size(), "%s: la decisión %s es un evento del escenario" % [gob, d["evento"]])
	var up := _esc(datos, "gob_allende_1970")
	var paro := _evento(up, "esc_ev_1972_paro_octubre")
	_check(String(paro["opciones"][1]["texto"]).ends_with("(Polarización +10)"), "la opción dice cuánto mueve el medidor: %s" % paro["opciones"][1]["texto"])
	var techo := float(up["economia"]["indicadores"]["inflacion"]["max"])
	_check(techo > 15.0, "la Unidad Popular tiene techo propio de inflación (%s)" % techo)


func _unidad_popular(datos: Dictionary) -> void:
	var m := Partida.crear(datos, 13, _partido(datos, _esc(datos, "gob_allende_1970")))
	var e := m.estado
	m.elegir_gabinete(e.gabinete.duplicate())
	var rng := RandomNumberGenerator.new()
	rng.seed = 13
	var lecturas := 0
	var max_inf := 0.0
	var v0 := m.mod.medidor.valor()
	e.decisiones["esc_ev_1972_paro_octubre"] = 1  # requisar camiones: +10 la semana siguiente
	m.mod.medidor.amanecer()
	_check(m.mod.medidor.valor() - v0 >= 9.0, "una decisión mueve el medidor (%s -> %s)" % [v0, m.mod.medidor.valor()])
	e.decisiones.erase("esc_ev_1972_paro_octubre")
	(e.extra["medidor"]["d"] as Dictionary).erase("esc_ev_1972_paro_octubre")
	for _s in range(160):
		Bots.jugar_turno(m, "codicioso", rng)
		m.terminar_turno()
		for ev in m.ultimos_eventos:
			lecturas += 1 if String(ev.get("id", "")).begins_with("medidor_lectura_") else 0
		max_inf = maxf(max_inf, m.economia.valor("inflacion"))
	_check(lecturas >= 8, "cada 13 semanas llega la lectura del medidor (%d)" % lecturas)
	_check(m.mod.medidor.valor() > 55.0, "sin negociar, la polarización sube (%s)" % m.mod.medidor.valor())
	_check(max_inf > 15.0, "la inflación pasa el techo de hoy cuando hay desabastecimiento (%s)" % max_inf)


func _rotativa(datos: Dictionary) -> void:
	var m := Partida.crear(datos, 5, _partido(datos, _esc(datos, "gob_jorge_montt_1891")))
	var e := m.estado
	m.elegir_gabinete(e.gabinete.duplicate())
	m.terminar_turno()
	var antes := m.gabinete.de_ministerio("min_interior")
	e.extra["medidor"]["v"] = 99.0
	m.mod.medidor.amanecer()
	var st: Dictionary = e.extra["medidor"]
	_check(int(st["n"]) >= 1 and m.gabinete.de_ministerio("min_interior") != antes, "la Cámara censura al ministro del Interior (%s -> %s)" % [antes, m.gabinete.de_ministerio("min_interior")])
	_check(float(st["v"]) < 70.0, "después de la censura la hostilidad baja (%s)" % st["v"])
	var avisos := m.mod.medidor.eventos_semana()
	_check(avisos.any(func(a: Dictionary) -> bool: return String(a["titulo"]).begins_with("La Cámara censura") and not String(a["descripcion"]).contains("$")), "el aviso nombra al censurado y a quien asume")


func _plebiscito(datos: Dictionary) -> void:
	for alto in [true, false]:
		var m := Partida.crear(datos, 3, _partido(datos, _esc(datos, "gob_plebiscito_1988")))
		var e := m.estado
		m.elegir_gabinete(e.gabinete.duplicate())
		var rng := RandomNumberGenerator.new()
		rng.seed = 3
		var titulo := ""
		for _s in range(20):
			if e.extra.has("medidor"):
				e.extra["medidor"]["v"] = 90.0 if alto else 10.0
			Bots.jugar_turno(m, "codicioso", rng)
			m.terminar_turno()
			for ev in m.ultimos_eventos:
				if String(ev.get("id", "")).begins_with("medidor_voto"):
					titulo = String(ev["titulo"])
		_check(titulo == ("El conteo es transparente" if alto else "Una noche de incertidumbre"), "1988 con garantías %s: «%s»" % ["altas" if alto else "bajas", titulo])


func _ramas(datos: Dictionary) -> void:
	var esc := _esc(datos, "gob_ibanez_1952")
	var abril := _evento(esc, "esc_ev_1957_abril")
	_check((abril.get("opciones", []) as Array).size() == 3, "1957: la protesta por el pasaje es una decisión de tres caminos")
	_check(String(_evento(esc, "esc_r_h1957_sitio").get("tipo", "")) == "cadena", "1957: el estado de sitio sigue en cadena")
	for gob in ["gob_riesco_1901", "gob_sanfuentes_1915", "gob_balmaceda_1886"]:
		var e2 := _esc(datos, gob)
		_check((e2["eventos"] as Array).any(func(ev: Dictionary) -> bool: return String(ev["id"]).begins_with(EpocaRamas.PREFIJO)), "%s: huelgas con ramas" % gob)
		for ev in e2["eventos"]:
			if bool(ev.get("memoria", false)):
				_check(not ev.has("opciones"), "%s: un aviso de memoria nunca es una decisión" % ev["id"])
	var m := Partida.crear(datos, 8, _partido(datos, esc))
	var e := m.estado
	m.elegir_gabinete(e.gabinete.duplicate())
	var rng := RandomNumberGenerator.new()
	rng.seed = 8
	var decidido := false
	for _s in range(420):  # integración R2: Ibáñez 1952 dura su mandato real (seis años), abril de 1957 cae después de la semana 208
		if not (e.etapa in MotorTurno.ETAPAS_JUEGO):
			break
		for ev in m.ultimos_eventos:
			if String(ev["id"]) == "esc_ev_1957_abril" and not decidido:
				m.eventos.decidir("esc_ev_1957_abril", 0)
				decidido = true
		Bots.jugar_turno(m, "codicioso", rng)
		m.terminar_turno()
		if e.eventos_ocurridos.has("esc_r_h1957_sitio"):
			break
	_check(decidido and e.eventos_ocurridos.has("esc_r_h1957_sitio"), "decidir el estado de sitio trae el evento siguiente de la rama")
	var g: Dictionary = JSON.parse_string(JSON.stringify(e.exportar_guardado("h")))
	var r := Partida.reproducir(datos, g)
	_check(r != null and r.estado.eventos_ocurridos == e.eventos_ocurridos and r.estado.extra.get("medidor") == e.extra.get("medidor"), "el guardado con ramas se reproduce igual")


func _init() -> void:
	var datos := Datos.cargar_todo()
	_validacion(datos)
	_epocas(datos)
	_unidad_popular(datos)
	_rotativa(datos)
	_plebiscito(datos)
	_ramas(datos)
	print("test_epocas_medidor: %s" % ("OK" if _fallos == 0 else "%d fallos" % _fallos))
	quit(1 if _fallos else 0)
