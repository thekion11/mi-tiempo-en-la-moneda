extends SceneTree
## Motor de épocas, bloque 2 (§FD, docs/EPOCAS.md): los hechos de un gobierno llegan como eventos programados que viajan dentro del
## escenario (sim/escenario_eventos.gd, sim/epoca_eventos.gd). Una partida con el gobierno de 1990 empieza en el gobierno, sus hechos
## ocurren en su día mientras juegan los bots, una opción aplica sus efectos y deja ver lo que pasó, los hechos sensibles son avisos sin
## puntos, el guardado se reproduce igual y la instantánea lo restaura igual (aunque data/epocas cambie después). Una partida sin escenario
## no cambia, el índice de eventos no se reusa entre catálogos del mismo largo y un escenario importado con eventos inválidos se rechaza.

const GOB_1990 := "gob_aylwin_1990"
const EPOCA_1990 := "transicion_1990_hoy"
const DECIDE := "esc_ev_1990_enlace"  # 19-dic-1990: opciones (la segunda: riesgo de ejecución +6)
const SENSIBLE := "esc_ev_1990_rettig"  # 25-abr-1990: Comisión Rettig, sensible: aviso sin opciones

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
	partido["previa"] = true  # como una partida nueva de la interfaz: el inicio en el gobierno la quita
	partido["semana_partido"] = true
	if esc != null:
		partido["escenario"] = esc
	return partido


func _foto(m: MotorTurno) -> String:
	return JSON.stringify(JSON.parse_string(JSON.stringify(Instantanea.leer(Instantanea.tomar(m, "h", "s"))["estado"])), "", true)


func _evento(esc: Dictionary, id: String) -> Dictionary:
	for ev in esc.get("eventos", []):
		if String(ev["id"]) == id:
			return ev
	return {}


func _escenario(datos: Dictionary) -> Dictionary:
	var esc := Epoca.a_escenario(datos, Epoca.cargar(EPOCA_1990), GOB_1990)
	_check(Escenario.errores(esc, datos).is_empty(), "el escenario de 1990 con eventos es válido: %s" % str(Escenario.errores(esc, datos)))
	_check(String(esc.get("inicio", "")) == "gobierno" and bool(esc.get("quitar_eventos_reales", false)), "empieza en el gobierno y sin los eventos con fecha de hoy")
	var paquete := Epoca.gobierno(Epoca.cargar(EPOCA_1990), GOB_1990)
	var hechos := (esc.get("eventos", []) as Array).filter(func(ev: Dictionary) -> bool: return not String(ev["id"]).begins_with(EpocaPropias.PREFIJO_EVENTO) and not String(ev["id"]).begins_with(EpocaRamas.PREFIJO))
	_check(hechos.size() == (paquete["eventos"] as Array).size(), "un evento por cada hecho del gobierno (sin los genéricos «esc_g_» ni las ramas «esc_r_»)")
	var r := _evento(esc, SENSIBLE)
	_check(int(r.get("dia_objetivo", 0)) == 45 and String(r.get("meta", {}).get("fecha_real", "")) == "1990-04-25", "la Comisión Rettig cae el día 45 (1990-03-11 a 1990-04-25, comprimido a 4 años del juego): %s" % str(r.get("dia_objetivo")))
	_check(not r.has("opciones") and (r.get("efectos_base", []) as Array).is_empty() and String(r.get("historia", "")) != "", "un hecho sensible es un aviso con lo que pasó, sin opciones ni efectos")
	var d := _evento(esc, DECIDE)
	_check((d.get("opciones", []) as Array).size() == 2 and String(d.get("historia", "")) != "" and String(d.get("fuente", "")) != "", "un hecho con opciones las trae tal cual, con lo que pasó y su fuente")
	var dur := int(datos["leyes"]["hemiciclo"]["duracion_mandato_dias"])
	var sensibles := 0
	var todos := 0
	for e in Epoca.indice()["epocas"]:
		var p := Epoca.cargar(String(e["id"]))
		for g in p["gobiernos"]:
			var esc_g := Epoca.a_escenario(datos, p, String(g["id"]))
			for ev in esc_g.get("eventos", []):
				if String(ev.get("tipo", "")) == "cadena":
					continue  # ramas (esc_r_, ronda 2): sin día, llegan por una opción
				todos += 0 if String(ev["id"]).begins_with(EpocaPropias.PREFIJO_EVENTO) else 1  # los genéricos de la época (esc_g_) no son hechos
				_check(int(ev["dia_objetivo"]) >= 1 and int(ev["dia_objetivo"]) <= dur, "%s: día dentro del mandato" % ev["id"])
			for ev in g["eventos"]:
				if bool(ev.get("sensible", false)):
					sensibles += 1
					_check(not _evento(esc_g, "esc_" + String(ev["id"])).has("opciones"), "%s: sensible sin opciones" % ev["id"])
			_check(_ordenados(g, esc_g), "%s: los hechos conservan su orden cronológico" % g["id"])
	_check(sensibles == 36 and todos == 499, "36 hechos sensibles (17 del dataset, 7 matanzas del dataset pasadas a memoria y 12 nuevos de tools/epocas_contenido_ddhh.json) y 499 eventos en los 79 gobiernos (506 menos los 7 posteriores a la fecha de corte; %d, %d)" % [sensibles, todos])
	return esc


func _ordenados(g: Dictionary, esc: Dictionary) -> bool:
	## Los hechos con fecha completa (AAAA-MM-DD) en orden de fecha tienen días que no bajan.
	var pares: Array = []
	for ev in g["eventos"]:
		var f: Variant = ev.get("fecha")
		if f is String and (f as String).length() == 10:
			pares.append([String(f), int(_evento(esc, "esc_" + String(ev["id"])).get("dia_objetivo", 0))])
	pares.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0])
	for i in range(1, pares.size()):
		if int(pares[i][1]) < int(pares[i - 1][1]):
			return false
	return true


func _partida(datos: Dictionary, esc: Dictionary) -> void:
	var m := Partida.crear(datos, 21, _partido(datos, esc))
	var e := m.estado
	_check(e.etapa == "gobierno" and e.turno_actual == 1 and e.dia_actual == 1, "la partida de 1990 empieza en la semana 1 de gobierno (%s, %d)" % [e.etapa, e.turno_actual])
	var ids := {}
	for ev in m.catalogo_eventos:
		ids[String(ev["id"])] = ev
	_check(ids.has(SENSIBLE) and ids.has(DECIDE), "el catálogo del motor trae los hechos de 1990")
	_check(not m.catalogo_eventos.any(func(ev: Dictionary) -> bool: return String(ev["id"]).begins_with("evt_real_")), "sin los eventos con fecha real de 2025-2026")
	_check((datos["eventos"] as Array).any(func(ev: Dictionary) -> bool: return String(ev["id"]).begins_with("evt_real_")), "se quitaron de la copia, no de los datos")
	m.elegir_gabinete(e.gabinete.duplicate())
	var rng := RandomNumberGenerator.new()
	rng.seed = 21
	var vio_sensible := false
	var decidido := false
	for _s in range(45):
		for ev in m.ultimos_eventos:
			if String(ev["id"]) == SENSIBLE:
				vio_sensible = not ev.has("opciones") and String(ev.get("historia", "")) != "" and (ev.get("efectos", []) as Array).is_empty()
			if String(ev["id"]) == DECIDE and not e.decisiones.has(DECIDE):
				_check(not ev.has("historia"), "con opciones, lo que pasó no se muestra antes de decidir")
				var antes := float(e.ind("riesgo_ejecucion"))
				var res := m.eventos.decidir(DECIDE, 1)
				var limite := float(datos["leyes"]["limites_indicadores"]["max"])
				_check(bool(res.get("ok", false)) and String(res.get("historia", "")) != "", "decidir responde con lo que pasó: %s" % str(res))
				_check(is_equal_approx(float(e.ind("riesgo_ejecucion")), minf(antes + 6.0, limite)), "la opción aplica su efecto (riesgo %s -> %s)" % [antes, e.ind("riesgo_ejecucion")])
				_check(int(e.decisiones.get(DECIDE, -1)) == 1, "la decisión queda registrada")
				decidido = true
		if decidido and e.turno_actual > 42:
			break
		Bots.jugar_turno(m, "codicioso", rng)
		m.terminar_turno()
	_check(e.eventos_ocurridos.has(SENSIBLE) and int(e.eventos_ocurridos[SENSIBLE]) == 7, "la Comisión Rettig ocurre en la semana 7 (día 45): %s" % str(e.eventos_ocurridos.get(SENSIBLE)))
	_check(vio_sensible, "el aviso de la Comisión Rettig trae lo que pasó y no tiene opciones ni efectos")
	_check(decidido and e.eventos_ocurridos.has(DECIDE), "el ejercicio de enlace ocurrió y se decidió")
	var g: Dictionary = e.exportar_guardado("h")
	var gj: Dictionary = JSON.parse_string(JSON.stringify(g))
	_check(ValidarGuardado.guardado_valido(gj), "el guardado con eventos de época valida")
	var r := Partida.reproducir(datos, gj)
	_check(r != null and _foto(r) == _foto(m), "reproducir el guardado da la misma partida")
	var inst := Instantanea.leer(Instantanea.tomar(m, "h", "s"))
	var rest := Instantanea.restaurar(datos, int(e.semilla), inst)
	_check(rest != null and _foto(rest) == _foto(m), "la instantánea restaura la misma partida")
	var otro := gj.duplicate(true)  # el guardado no lee data/epocas: con los eventos del paquete cambiados, se reproduce igual
	Epoca._cache.clear()
	Epoca._cache[EPOCA_1990] = {}
	var r2 := Partida.reproducir(datos, otro)
	Epoca._cache.clear()
	_check(r2 != null and _foto(r2) == _foto(m), "sin el paquete de la época el guardado se reproduce igual (los eventos viajan en el escenario)")


func _normal(datos: Dictionary) -> void:
	var m := Partida.crear(datos, 9, _partido(datos, null))
	_check(m.catalogo_eventos.size() >= (datos["eventos"] as Array).size(), "sin escenario el catálogo es el de los datos (más las agendas)")
	for i in range((datos["eventos"] as Array).size()):
		if not is_same(m.catalogo_eventos[i], datos["eventos"][i]):
			_check(false, "sin escenario los eventos son los mismos objetos, en el mismo orden (índice compartido)")
			break
	var esc_sin: Variant = Datos.leer_json("res://data/escenarios/chile_2025.json")
	var aplicado := Escenario.aplicar(datos, esc_sin)
	_check(is_same(aplicado["eventos"], datos["eventos"]), "un escenario sin eventos no toca el catálogo de eventos")
	# índice: otro catálogo del mismo largo no reusa el índice (MotorEventos._al_dia)
	m.eventos._indice()
	var n := m.catalogo_eventos.size()
	var nuevo := {"id": "esc_prueba_indice", "tipo": "programado", "dia_objetivo": 3, "hora_etiqueta": "10:00", "peso_sorteo": 0.0, "titulo": "x",
		"descripcion": "x", "votacion": null, "efectos_base": [], "etapa": "gobierno", "fuente": "", "familia": "politica"}
	m.catalogo_eventos[n - 1] = nuevo
	m.eventos._indice()
	_check(m.catalogo_eventos.size() == n and m.eventos._por_id.has("esc_prueba_indice"), "un catálogo distinto del mismo largo rearma el índice")


func _invalidos(datos: Dictionary) -> void:
	var base: Dictionary = Datos.leer_json("res://data/escenarios/chile_2025.json")
	var ev := {"id": "esc_x", "tipo": "programado", "etapa": "gobierno", "dia_objetivo": 10, "titulo": "Hecho", "descripcion": "Algo pasa.",
		"opciones": [{"texto": "Sí", "efectos": [{"ind": "capital", "delta": 2}]}], "historia": "Pasó.", "meta": {"fecha_real": "1990-01-01"}}
	var ok := base.duplicate(true)
	ok["eventos"] = [ev]
	_check(Escenario.errores(ok, datos).is_empty(), "un evento bien formado pasa: %s" % str(Escenario.errores(ok, datos)))
	var casos := [  # [cambios del evento, texto del error, también lo rechaza la seguridad]
		[{"id": "evt_x"}, "el id debe empezar con «esc_»", true],
		[{"id": "esc_"}, "el id debe empezar", true],
		[{"tipo": "aleatorio_semilla"}, "el tipo debe ser «programado»", true],
		[{"etapa": "colonia"}, "etapa desconocida", true],
		[{"dia_objetivo": 0}, "«dia_objetivo» va de 1 a", true],
		[{"dia_objetivo": 99999}, "«dia_objetivo» va de 1 a", true],
		[{"dia_objetivo": 2.5}, "«dia_objetivo» va de 1 a", true],
		[{"titulo": 3}, "«titulo» debe ser texto", true],
		[{"titulo": "<b>x</b>"}, "«titulo» no puede llevar", false],
		[{"descripcion": "Mira http://x"}, "«descripcion» no puede llevar", false],
		[{"historia": "x".repeat(400)}, "«historia» tiene más de", false],
		[{"opciones": []}, "al menos una opción", true],
		[{"opciones": [{"texto": "a", "efectos": [{"ind": "suerte", "delta": 1}]}]}, "indicador del juego", true],
		[{"opciones": [{"texto": "a", "efectos": [{"ind": "capital", "delta": 500}]}]}, "indicador del juego", true],
		[{"opciones": [{"texto": "a", "efectos": [{"ind": "capital", "delta": 9}]}]}, "delta de -8 a 8", false],
		[{"opciones": [{"texto": "a", "efectos": [{"ind": "capital", "delta": 1, "region": "maule"}]}]}, "indicador del juego", true],
		[{"opciones": [{"texto": "a", "efectos": [], "votar": true}]}, "solo «texto» y «efectos»", true],
		[{"opciones": [{"texto": "a", "efectos": []}, {"texto": "b", "efectos": []}, {"texto": "c", "efectos": []}, {"texto": "d", "efectos": []}, {"texto": "e", "efectos": []}]}, "más de 4 opciones", false],
		[{"votacion": {"tipo_ley": "simple"}}, "no lleva votación", true],
		[{"plazo": {"semanas": 2}}, "campo desconocido «plazo»", true],
		[{"meta": {"fecha_real": "ayer"}}, "«meta» solo lleva", true],
		[{"meta": {"fecha_real": "1990-01-01", "fuentes": []}}, "«meta» solo lleva", true],
		[{"hora_etiqueta": "25h"}, "la hora va como", true],
		[{"familia": "magia"}, "familia desconocida", false],
	]
	for c in casos:
		var e := base.duplicate(true)
		var evc := ev.duplicate(true)
		evc.merge(c[0], true)
		e["eventos"] = [evc]
		var errs := Escenario.errores(e, datos)
		_check(errs.any(func(t: String) -> bool: return t.contains(String(c[1]))), "error esperado «%s» con %s (hay %s)" % [c[1], str(c[0]), str(errs)])
		_check(Escenario.errores(e, datos, false).is_empty() != bool(c[2]), "seguridad %s con %s (%s)" % ["rechaza" if c[2] else "deja pasar", str(c[0]), str(Escenario.errores(e, datos, false))])
	var dos := base.duplicate(true)
	dos["eventos"] = [ev, ev.duplicate(true)]
	_check(Escenario.errores(dos, datos, false).any(func(t: String) -> bool: return t.contains("sin repetirse")), "dos eventos con el mismo id se rechazan")
	var choca := base.duplicate(true)
	var evj: Dictionary = ev.duplicate(true)
	evj["id"] = String(datos["eventos"][0]["id"])
	choca["eventos"] = [evj]
	_check(not Escenario.errores(choca, datos, false).is_empty(), "un id del juego se rechaza")
	var muchos := base.duplicate(true)
	muchos["eventos"] = []
	for i in range(int(Escenario.reglas(datos)["max_eventos"]) + 1):
		var x: Dictionary = ev.duplicate(true)
		x["id"] = "esc_x%d" % i
		muchos["eventos"].append(x)
	_check(Escenario.errores(muchos, datos).any(func(t: String) -> bool: return t.contains("el máximo es")), "más eventos que el máximo de reglas.json: se rechaza al importar")
	for malo in [{"eventos": "x"}, {"eventos": {}}, {"quitar_eventos_reales": "si"}]:
		var e := base.duplicate(true)
		e.merge(malo, true)
		_check(not Escenario.forma_valida(e) and not Escenario.errores(e, datos, false).is_empty(), "forma no válida: %s" % str(malo))
		var m := Partida.crear(datos, 5, _partido(datos, e))
		_check(not m.estado.partido.has("escenario"), "Partida.crear no aplica un escenario con %s" % str(malo))
	var e_malo := base.duplicate(true)
	var ev_malo: Dictionary = ev.duplicate(true)
	ev_malo["opciones"] = []
	e_malo["eventos"] = [ev_malo]
	var m2 := Partida.crear(datos, 5, _partido(datos, e_malo))
	_check(not m2.estado.partido.has("escenario") and m2.catalogo_eventos.size() >= (datos["eventos"] as Array).size(), "un escenario importado con eventos inseguros no se aplica")


func _textos_ui(n: Node, out: Array) -> void:
	if n is Label:
		out.append((n as Label).text)
	for h in n.get_children():
		_textos_ui(h, out)


func _ui(datos: Dictionary) -> void:
	## La hoja del evento muestra «Lo que pasó» (aviso de un hecho sin opciones, y la hoja que sigue a una decisión, sin descripción).
	var nombres: Dictionary = datos["leyes"]["congreso"]["nombres"]
	for ev in [{"id": "esc_x", "titulo": "Hecho", "descripcion": "Algo.", "hora": "10:00", "votacion": null, "efectos": [], "historia": "Pasó así."},
			{"id": "esc_x_historia", "titulo": "Hecho", "descripcion": "", "hora": "10:00", "votacion": null, "efectos": [], "historia": "Pasó así."}]:
		var capa := OverlaysDia.evento(ev, func() -> void: pass, nombres, 45)
		root.add_child(capa)
		var textos: Array = []
		_textos_ui(capa, textos)
		_check(textos.has("Lo que pasó: Pasó así."), "la hoja muestra lo que pasó (%s)" % str(textos))
		_check(not textos.has(""), "sin descripción no queda una línea vacía")
		capa.queue_free()
		await process_frame


func _init() -> void:
	var datos := Datos.cargar_todo()
	var huella := Datos.huella(datos)
	var n_eventos := (datos["eventos"] as Array).size()
	var esc := _escenario(datos)
	_partida(datos, esc)
	_normal(datos)
	_invalidos(datos)
	await _ui(datos)
	_check(Datos.huella(datos) == huella and (datos["eventos"] as Array).size() == n_eventos, "los datos y su huella no cambian")
	if fallos > 0:
		print("test_epocas_eventos: %d fallos" % fallos)
		quit(1)
		return
	print("test_epocas_eventos OK")
	quit(0)
