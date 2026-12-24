extends SceneTree
## Economía de la época (§FD, docs/EPOCAS.md › «Economía de la época»; sim/epoca_economia.gd y sim/escenario_economia.gd): los gobiernos con
## serie de inflación verificada parten de su inflación (acotada a los topes del juego, con la cifra real en el texto), los anteriores a 1960
## no publican el informe trimestral y muestran el contexto en Hacienda, la hiperinflación de 1973 no rompe nada en 52 semanas de bots, el
## guardado y la instantánea se reproducen igual, los campos malos se rechazan (GDScript y Python) y una partida normal no cambia.

const GOB_1938 := "gob_aguirre_cerda_1938"
const GOB_1973 := "gob_junta_1973"
const GOB_1990 := "gob_aylwin_1990"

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


func _ind(datos: Dictionary, id: String) -> Dictionary:
	for ind in datos["leyes"]["economia"]["indicadores"]:
		if String(ind["id"]) == id:
			return ind
	return {}


func _inicial(m: MotorTurno, id: String) -> float:
	## Valor con que partió la economía (el primer punto de la serie: Partida.crear ya juega el amanecer de la primera semana).
	return float(m.estado.economia["serie"][0]["valores"][id])


func _textos(n: Node, out: Array[String]) -> void:
	if n is Label:
		out.append((n as Label).text)
	elif n is Button:
		out.append((n as Button).text)
	for h in n.get_children():
		_textos(h, out)


func _todos(datos: Dictionary) -> void:
	## Los 79 escenarios de época: válidos, el campo solo con datos del paquete, informe oculto antes de 1960 y contexto dentro del largo.
	var r := Escenario.reglas(datos)
	var maxi := float(_ind(datos, "inflacion")["max"])
	var n := 0
	var sembrados := 0
	var sin_informe := 0
	for ep in Epoca.indice()["epocas"]:
		var p := Epoca.cargar(String(ep["id"]))
		for g in p["gobiernos"]:
			n += 1
			var esc := Epoca.a_escenario(datos, p, String(g["id"]))
			_check(Escenario.errores(esc, datos).is_empty(), "%s: válido con su economía" % g["id"])
			var eco: Dictionary = esc.get("economia", {})
			var anio := int(String(g["desde"]).left(4))
			_check((eco.get("informe", true) == false) == (anio < 1960), "%s: informe oculto solo antes de 1960" % g["id"])
			sin_informe += 1 if eco.get("informe", true) == false else 0
			_check(String(eco.get("contexto", "")).length() <= int(r["max_contexto_economia"]), "%s: contexto dentro del largo" % g["id"])
			var serie: Variant = (g["economia"] as Dictionary).get("inflacion_anual")
			var baja := String(g["economia"].get("inflacion_confiabilidad", "") if g["economia"].get("inflacion_confiabilidad") is String else "").begins_with("baja")
			var inds: Dictionary = eco.get("indicadores", {})
			_check((anio < 2026) == (inds.has("desempleo") and inds["desempleo"]["inicial"] == inds["desempleo"]["media"]), "%s: antes de hoy el desempleo parte en su media, no con el dato de hoy" % g["id"])
			if inds.has("inflacion"):
				sembrados += 1
				var x: Dictionary = eco["indicadores"]["inflacion"]
				if x.has("max"):  # ronda 2: la mecánica de la época (tools/epocas_mecanicas.json) le da su propio techo (la Unidad Popular)
					_check(float(x["max"]) > maxi and float(x["inicial"]) <= float(x["max"]) and esc.has(EscenarioMedidor.CAMPO), "%s: inflación con techo propio de la mecánica de época" % g["id"])
				else:
					_check(serie is Dictionary and not baja and float(x["inicial"]) == float(x["media"]) and float(x["inicial"]) <= maxi, "%s: inflación sembrada de una serie verificada" % g["id"])
			else:
				_check(not (serie is Dictionary) or baja or (serie as Dictionary).keys().all(func(k: Variant) -> bool: return int(String(k)) < anio), "%s: sin semilla solo si no hay serie verificada" % g["id"])
	print("épocas: %d gobiernos, %d con inflación sembrada, %d sin informe trimestral" % [n, sembrados, sin_informe])
	_check(n == 79 and sembrados >= 40 and sin_informe > 0, "79 gobiernos, la mayoría con inflación sembrada")


func _semilla(datos: Dictionary, gob: String, esperado: float) -> MotorTurno:
	var esc := _esc(datos, gob)
	var m := Partida.crear(datos, 11, _partido(datos, esc))
	_check(is_equal_approx(_inicial(m, "inflacion"), esperado) and is_equal_approx(m.economia.media("inflacion"), esperado), "%s: parte con inflación %.2f (tiene %.2f)" % [gob, esperado, _inicial(m, "inflacion")])
	_check(is_equal_approx(_inicial(m, "subyacente"), float(_ind(datos, "subyacente")["inicial"])), "%s: los indicadores sin dato quedan con el valor del juego" % gob)
	_check(m.economia.contexto() == String(esc["economia"]["contexto"]) and m.economia.contexto() != "", "%s: el contexto llega al motor" % gob)
	return m


func _anio_1938(datos: Dictionary) -> void:
	## Antes de 1960: inflación de 1938 (Wagner y Díaz) y sin informe trimestral ni su botón; el contexto se lee en Hacienda.
	var m := _semilla(datos, GOB_1938, 2.22)
	_check(m.economia.contexto().contains("2,22") and m.economia.contexto().contains("Wagner"), "1938: la cifra y su fuente en el texto")
	_check(not m.economia.informe_visible(), "1938: sin informe trimestral")
	m.elegir_gabinete(m.estado.gabinete.duplicate())
	var rng := RandomNumberGenerator.new()
	rng.seed = 38
	var informes := 0
	for _s in range(28):
		Bots.jugar_turno(m, "experto", rng)
		m.terminar_turno()
		informes += m.ultimos_eventos.filter(func(ev: Dictionary) -> bool: return String(ev.get("id", "")) == "eco_informe").size()
	_check(informes == 0 and (m.estado.economia["serie"] as Array).size() > 1, "1938: dos trimestres sin aviso de informe (la serie sigue)")
	var capa := Control.new()
	root.add_child(capa)
	var panel: Control = HojasGestion._hacienda(capa, m, func(_t: String) -> void: pass, func() -> void: pass)
	capa.add_child(panel)
	var boton := panel.find_child("BotonInformeEconomico", true, false) as Button
	var ctx := panel.find_child("ContextoEconomico", true, false) as Label
	_check(boton != null and not boton.visible, "1938: Hacienda no ofrece el informe económico")
	_check(ctx != null and ctx.text.contains(m.economia.contexto()), "1938: Hacienda muestra la economía de la época")
	capa.queue_free()


func _anio_1973(datos: Dictionary) -> MotorTurno:
	## Hiperinflación (352,8 % en 1973): en el máximo del juego, con la cifra real en el texto; 52 semanas de bots sin romper el informe.
	var maxi := float(_ind(datos, "inflacion")["max"])
	var m := _semilla(datos, GOB_1973, maxi)
	_check(m.economia.contexto().contains("352,8") and m.economia.contexto().contains("máximo"), "1973: la cifra real y el tope en el texto")
	_check(m.economia.informe_visible(), "1973: informe trimestral visible (desde 1960)")
	m.elegir_gabinete(m.estado.gabinete.duplicate())
	var rng := RandomNumberGenerator.new()
	rng.seed = 73
	var informes := 0
	var rango := true
	for _s in range(52):
		if m.estado.etapa != "gobierno":
			break
		Bots.jugar_turno(m, "codicioso", rng)
		m.terminar_turno()
		var v := m.economia.valor("inflacion")
		rango = rango and is_finite(v) and v >= float(_ind(datos, "inflacion")["min"]) and v <= maxi
		for ev in m.ultimos_eventos:
			if String(ev.get("id", "")) == "eco_informe":
				informes += 1
				var inf: Dictionary = ev["informe"]
				m.economia.completar_informe(inf)
				var ui := InformeEconomico.crear(inf)
				var ts: Array[String] = []
				_textos(ui, ts)
				var rx := RegEx.create_from_string("(?i)\\b(nan|inf)\\b|e\\+")
				var malos := ts.filter(func(t: String) -> bool: return rx.search(t) != null)
				_check(not ts.is_empty() and malos.is_empty(), "1973: el informe se dibuja sin cifras rotas (%s)" % str(malos.slice(0, 3)))
				ui.free()
	_check(rango, "1973: la inflación queda dentro de los topes del juego")
	_check(informes >= 3 and m.estado.ind("aprobacion") > 0.0, "1973: 52 semanas con %d informes y la partida sigue (aprobación %.1f)" % [informes, m.estado.ind("aprobacion")])
	_check(int(m.estado.turno_actual) >= 52 or m.estado.etapa == "gobierno", "1973: avanza las 52 semanas")
	return m


func _guardado(datos: Dictionary, m: MotorTurno) -> void:
	var g: Dictionary = JSON.parse_string(JSON.stringify(m.estado.exportar_guardado("h")))
	_check(ValidarGuardado.guardado_valido(g), "el guardado de una época con economía valida")
	var r := Partida.reproducir(datos, g)
	_check(r != null and _foto(r) == _foto(m), "reproducir el guardado da la misma partida")
	var rest := Instantanea.restaurar(datos, int(m.estado.semilla), Instantanea.leer(Instantanea.tomar(m, "h", "s")))
	_check(rest != null and _foto(rest) == _foto(m) and is_equal_approx(rest.economia.media("inflacion"), m.economia.media("inflacion")), "la instantánea restaura la misma partida y la misma economía")


func _normal(datos: Dictionary) -> void:
	var m := Partida.crear(datos, 9, _partido(datos, null))
	var ini := float(_ind(datos, "inflacion")["inicial"])
	_check(is_equal_approx(_inicial(m, "inflacion"), ini) and m.economia.informe_visible() and m.economia.contexto() == "", "sin escenario, la economía de siempre")
	var base: Dictionary = Datos.leer_json("res://data/escenarios/chile_2025.json")
	_check(is_same(Escenario.aplicar(datos, base)["leyes"], datos["leyes"]), "un escenario sin economía no toca las leyes")
	var e := base.duplicate(true)
	e["economia"] = {"indicadores": {"inflacion": {"inicial": 7.5}}, "informe": false}
	var d := Escenario.aplicar(datos, e)
	var copia: Dictionary = (d["leyes"]["economia"]["indicadores"] as Array).filter(func(x: Dictionary) -> bool: return String(x["id"]) == "inflacion")[0]
	_check(float(copia["inicial"]) == 7.5 and float(copia["media"]) == float(_ind(datos, "inflacion")["media"]), "la copia cambia solo lo pedido")
	_check(float(_ind(datos, "inflacion")["inicial"]) == ini and not datos["leyes"]["economia"].has(EscenarioEconomia.VISIBLE), "los datos del juego no cambian")
	_check(is_same(d["leyes"]["economia"]["indicadores"][0], datos["leyes"]["economia"]["indicadores"][0]) and is_same(d["leyes"]["calendario"], datos["leyes"]["calendario"]), "lo que no cambia se comparte (copia mínima)")


func _invalidos(datos: Dictionary) -> void:
	var base: Dictionary = Datos.leer_json("res://data/escenarios/chile_2025.json")
	var ind := _ind(datos, "inflacion")
	var r := Escenario.reglas(datos)
	var malos: Array = [[], {"tasa": 1}, {"informe": "no"}, {"contexto": 3}, {"contexto": "x".repeat(int(r["max_contexto_economia"]) + 1)},
		{"contexto": "ver www.x.cl"}, {"indicadores": []}, {"indicadores": {"suerte": {"inicial": 1}}}, {"indicadores": {"inflacion": {}}},
		{"indicadores": {"inflacion": 5}}, {"indicadores": {"inflacion": {"inicial": float(ind["max"]) + 1.0}}},
		{"indicadores": {"inflacion": {"media": float(ind["min"]) - 1.0}}}, {"indicadores": {"inflacion": {"inicial": "5"}}},
		{"indicadores": {"inflacion": {"inicial": true}}}, {"indicadores": {"inflacion": {"inicial": NAN}}}, {"indicadores": {"inflacion": {"tope": 5}}}]
	for malo in malos:
		var e := base.duplicate(true)
		e["economia"] = malo
		var err := Escenario.errores(e, datos)
		_check(not err.is_empty(), "economía mala rechazada: %s" % str(malo))
	var seg := base.duplicate(true)
	seg["economia"] = {"indicadores": {"inflacion": {"inicial": float(ind["max"]) + 1.0}}}
	var m := Partida.crear(datos, 5, _partido(datos, seg))
	_check(is_equal_approx(_inicial(m, "inflacion"), float(ind["inicial"])), "Partida.crear no aplica una economía fuera de los topes")
	var salida: Array = []
	var rc := OS.execute("python3", [ProjectSettings.globalize_path("res://tools/validar_escenarios.py")], salida, true)
	_check(rc == 0, "tools/validar_escenarios.py pasa con sus pruebas negativas de «economia» (código %d): %s" % [rc, "".join(salida).left(400)])


func _init() -> void:
	_correr.call_deferred()


func _correr() -> void:
	var datos := Datos.cargar_todo()
	var huella := Datos.huella(datos)
	_todos(datos)
	_semilla(datos, GOB_1990, float(_ind(datos, "inflacion")["max"]))
	_anio_1938(datos)
	var m := _anio_1973(datos)
	_guardado(datos, m)
	_normal(datos)
	_invalidos(datos)
	_check(Datos.huella(datos) == huella, "los datos y su huella no cambian")
	if fallos > 0:
		print("test_epocas_economia: %d fallos" % fallos)
		quit(1)
		return
	print("test_epocas_economia OK")
	quit(0)
