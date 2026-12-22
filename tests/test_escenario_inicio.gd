extends SceneTree
## Editor de escenarios, Fase 4 (§FD): inicio directo en el gobierno, bancada propia y gabinete sugerido. Una partida con «inicio»:
## «gobierno» parte en la semana 1 de gobierno con el gabinete por confirmar (como tras ganar la elección), se juega con los bots, el guardado
## valida y se reproduce igual, la instantánea la restaura igual, y un escenario sin «inicio» se comporta exactamente como antes.

var fallos := 0


func _check(cond: bool, msg: String) -> void:
	if not cond:
		fallos += 1
		print("FALLO: ", msg)


func _muestra(id: String) -> Dictionary:
	return Datos.leer_json("res://data/escenarios/%s.json" % id)


func _con(base: Dictionary, campos: Dictionary) -> Dictionary:
	var e := base.duplicate(true)
	e.merge(campos, true)
	return e


func _partido(datos: Dictionary, esc: Variant, previa := true) -> Dictionary:
	## Como una partida nueva de la interfaz (Main._iniciar_campana): con etapa previa y semana del partido.
	var respuestas: Array[Dictionary] = []
	for p in datos["ideologia"]["preguntas"]:
		respuestas.append(p["opciones"][1])
	var partido := GeneradorPartido.construir_partido("Partido Prueba", "PRU", "metropolitana", respuestas, datos["ideologia"])
	if previa:
		partido["previa"] = true
		partido["semana_partido"] = true
	if esc != null:
		partido["escenario"] = esc
	return partido


func _foto(m: MotorTurno, sin_partido := false) -> String:
	## Estado completo pasado por JSON (un entero del partido guardado vuelve como decimal: 15 y 15.0 son el mismo valor).
	var est: Dictionary = JSON.parse_string(JSON.stringify(Instantanea.leer(Instantanea.tomar(m, "h", "s"))["estado"]))
	if sin_partido:
		est.erase("partido")
	return JSON.stringify(est, "", true)


func _jugar(m: MotorTurno, semilla: int, semanas: int) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = semilla
	for _s in range(semanas):
		Bots.jugar_turno(m, "codicioso", rng)
		m.terminar_turno()


func _errores(datos: Dictionary) -> void:
	var base := _muestra("chile_2025")
	var casos := [
		[{"inicio": "presidencia"}, "«inicio» va como"],
		[{"inicio": 1}, "«inicio» va como"],
		[{"bancada_propia": {"senadores": 2, "diputados": 2}}, "solo sirve si el escenario empieza en el gobierno"],
		[{"inicio": "gobierno", "bancada_propia": {"senadores": 7, "diputados": 2}}, "Tu bancada (7 senadores)"],
		[{"inicio": "gobierno", "bancada_propia": {"senadores": 2, "diputados": 7}}, "Tu bancada (7 diputados)"],
		[{"inicio": "gobierno", "bancada_propia": {"senadores": -1, "diputados": 2}}, "«bancada_propia.senadores» va de 0"],
		[{"inicio": "gobierno", "bancada_propia": {"senadores": 2}}, "«bancada_propia.diputados» va de 0"],
		[{"inicio": "gobierno", "bancada_propia": {"senadores": 2, "diputados": 2, "alcaldes": 3}}, "campo desconocido «alcaldes»"],
		[{"inicio": "gobierno", "bancada_propia": [2, 2]}, "lleva «senadores» y «diputados»"],
		[{"gabinete_sugerido": {"min_interior": "min_hacienda"}}, "no es un candidato a «min_interior»"],
		[{"gabinete_sugerido": {"min_inventado": "min_interior"}}, "no es un candidato a «min_inventado»"],
		[{"gabinete_sugerido": ["min_interior"]}, "va como {ministerio: ministro}"],
	]
	for c in casos:
		var errs := Escenario.errores(_con(base, c[0]), datos)
		_check(errs.any(func(t: String) -> bool: return t.contains(String(c[1]))), "error esperado «%s» con %s (hay %s)" % [c[1], str(c[0]), str(errs)])
		_check(not Escenario.errores(_con(base, c[0]), datos, false).is_empty(), "la seguridad también lo rechaza: %s" % str(c[0]))
	_check(not Escenario.forma_valida(_con(base, {"inicio": 3})), "forma: «inicio» debe ser texto")
	_check(not Escenario.forma_valida(_con(base, {"gabinete_sugerido": "x"})), "forma: «gabinete_sugerido» debe ser un objeto")
	_check(Escenario.forma_valida(_con(base, {"inicio": "gobierno", "bancada_propia": {"senadores": 6, "diputados": 6}})), "forma: los campos de inicio válidos pasan")
	var ok := _con(base, {"inicio": "gobierno", "bancada_propia": {"senadores": 6, "diputados": 6}})
	_check(Escenario.errores(ok, datos).is_empty(), "bancada que cabe junto a los partidos: válida (%s)" % str(Escenario.errores(ok, datos)))
	var malo := _con(base, {"inicio": "presidencia"})
	var m := Partida.crear(datos, 5, _partido(datos, malo))
	_check(not m.estado.partido.has("escenario") and m.estado.etapa == "previa", "un escenario con «inicio» no válido no se aplica: la partida empieza como siempre")


func _gobierno(datos: Dictionary) -> void:
	var esc := _con(_muestra("chile_2025"), {"inicio": "gobierno"})
	var m := Partida.crear(datos, 11, _partido(datos, esc))
	var e := m.estado
	_check(e.etapa == "gobierno" and e.turno_actual == 1 and e.dia_actual == 1 and e.ciclo == 1, "empieza en la semana 1 de gobierno (%s, semana %d)" % [e.etapa, e.turno_actual])
	_check(not e.partido.has("previa") and not e.partido.has("semana_partido"), "sin etapa previa ni semana del partido")
	_check(m.gabinete.pendiente_confirmar() and PanelGabinete.transicion_pendiente(m), "el selector del gabinete se abre en la semana 1, como tras ganar la elección")
	_check(PanelGabinete.puede_editar(m), "el gabinete se puede editar en la semana 1")
	_check(not PantallaDesarrolloPartido.corresponde(m), "no pasa por «Arma tu partido» (no hay etapa previa)")
	var umbral := float(datos["leyes"]["hemiciclo"]["umbral_victoria_presidencial"]) + float(m.mandato.nivel()["umbral_delta"])
	var asume: Array = e.registro_acciones.filter(func(a: Dictionary) -> bool: return String(a["tipo"]) == "inicio_gobierno")
	_check(asume.size() == 1 and float(asume[0]["detalle"]["aprobacion"]) >= umbral - 0.01, "asume con al menos la aprobación que pide ganar (%s); luego corre su primera semana" % str(asume))
	var cong: Dictionary = e.extra.get("congreso", {})
	_check(not cong.is_empty() and int(cong["diputados"]) > 0 and not (cong["por_region"] as Dictionary).is_empty(), "el Congreso sale de la elección conjunta de la 1ª vuelta (%s)" % str(cong.get("diputados")))
	_check(LunaDeMiel.intensidad(e, m.catalogo_leyes) > 0.0, "la luna de miel corre desde la semana 1")
	_check(not e.mano.is_empty(), "hay mano en la semana 1")
	var g0: Dictionary = e.exportar_guardado("h")
	var r0 := Partida.reproducir(datos, JSON.parse_string(JSON.stringify(g0)))
	_check(r0 != null and r0.gabinete.pendiente_confirmar() and _foto(r0) == _foto(m), "recargar antes de nombrar el gabinete: misma partida y la transición sigue pendiente")
	_check(bool(m.elegir_gabinete(e.gabinete.duplicate())["ok"]), "confirmar el gabinete preseleccionado")
	_check(not m.gabinete.pendiente_confirmar(), "confirmado el gabinete, la transición se cierra")
	_jugar(m, 11, 6)
	_check(e.etapa == "gobierno" and e.turno_actual == 7, "se juegan 6 semanas de gobierno (%s, semana %d)" % [e.etapa, e.turno_actual])
	_check(not m.gabinete.pendiente_confirmar(), "la transición no vuelve a abrirse")
	var g: Dictionary = e.exportar_guardado("h")
	var gj: Dictionary = JSON.parse_string(JSON.stringify(g))
	_check(ValidarGuardado.guardado_valido(gj), "el guardado valida")
	var r := Partida.reproducir(datos, gj)
	_check(r != null and _foto(r) == _foto(m), "reproducir el guardado da la misma partida")
	_check(r != null and int(r.estado.extra["congreso"]["diputados"]) == int(cong["diputados"]) and int(r.estado.extra["congreso"]["senadores"]) == int(cong["senadores"]), "el Congreso se reproduce igual")
	var inst := Instantanea.leer(Instantanea.tomar(m, "h", "s"))
	var rest := Instantanea.restaurar(datos, int(e.semilla), inst)
	_check(rest != null and _foto(rest) == _foto(m), "la instantánea restaura la misma partida")
	var m2 := Partida.crear(datos, 11, _partido(datos, esc))
	m2.elegir_gabinete(m2.estado.gabinete.duplicate())
	_jugar(m2, 11, 6)
	_check(_foto(m2) == _foto(m), "misma semilla y mismo escenario: misma partida")


func _bancada(datos: Dictionary) -> void:
	var esc := _con(_muestra("chile_2025"), {"inicio": "gobierno", "bancada_propia": {"senadores": 6, "diputados": 6}})
	var m := Partida.crear(datos, 3, _partido(datos, esc))
	var cong: Dictionary = m.estado.extra.get("congreso", {})
	_check(int(cong.get("senadores", -1)) == 6 and int(cong.get("diputados", -1)) == 6, "la bancada propia es la del escenario")
	_check(int(m.legal.composicion(m.estado, false)["propios"]) == 6 and int(m.legal.composicion(m.estado, true)["propios"]) == 6, "el Congreso cuenta esa bancada")
	_check(PantallaCongresoElecto.resumen(m).is_empty(), "sin elección parlamentaria no se muestra un resultado electoral")
	m.elegir_gabinete(m.estado.gabinete.duplicate())
	_jugar(m, 3, 3)
	var r := Partida.reproducir(datos, JSON.parse_string(JSON.stringify(m.estado.exportar_guardado("h"))))
	_check(r != null and _foto(r) == _foto(m), "con bancada propia el replay es idéntico")


func _gabinete(datos: Dictionary) -> void:
	var otro := ""
	var m0 := Partida.crear(datos, 4, _partido(datos, _muestra("chile_2025")))
	for mi in datos["ministros"]:
		if String(mi["ministerio"]) == "min_hacienda" and not m0.estado.gabinete.has(String(mi["id"])):
			otro = String(mi["id"])
			break
	_check(otro != "", "hay un candidato a Hacienda fuera del gabinete por defecto")
	for inicio in ["campana", "gobierno"]:
		var esc := _con(_muestra("chile_2025"), {"inicio": inicio, "gabinete_sugerido": {"min_hacienda": otro}})
		_check(Escenario.errores(esc, datos).is_empty(), "gabinete sugerido válido")
		var m := Partida.crear(datos, 4, _partido(datos, esc))
		var gab := m.estado.gabinete
		var slots := {}
		for id in gab:
			slots[m.gabinete.slot_de(id)] = true
		_check(gab.has(otro) and gab.size() == int(datos["leyes"]["gabinete"]["tamano"]) and slots.size() == gab.size(), "inicio %s: el gabinete trae al sugerido y cubre los 25 ministerios" % inicio)
		var r := Partida.reproducir(datos, JSON.parse_string(JSON.stringify(m.estado.exportar_guardado("h"))))
		_check(r != null and r.estado.gabinete == gab, "inicio %s: el gabinete sugerido se reproduce igual" % inicio)


func _como_antes(datos: Dictionary) -> void:
	## Sin «inicio» (o con «campana») todo sigue como antes de la Fase 4.
	var base := _muestra("chile_2025")
	var m := Partida.crear(datos, 9, _partido(datos, base))
	_check(m.estado.etapa == "previa" and m.estado.partido.has("previa"), "sin «inicio» la partida empieza en la etapa previa")
	_check(not m.gabinete.pendiente_confirmar(), "sin «inicio» no hay gabinete por confirmar al empezar")
	_check(not m.estado.extra.has("congreso"), "sin «inicio» el Congreso sale de la elección, no al empezar")
	var m_c := Partida.crear(datos, 9, _partido(datos, _con(base, {"inicio": "campana"})))
	Bots.jugar_previa(m)
	Bots.jugar_previa(m_c)
	_jugar(m, 9, 3)
	_jugar(m_c, 9, 3)
	_check(_foto(m, true) == _foto(m_c, true), "«inicio»: «campana» es lo mismo que no decir nada")
	var s1 := Partida.crear(datos, 9, _partido(datos, null))
	var s2 := Partida.crear(datos, 9, _partido(datos, null))
	_check(_foto(s1) == _foto(s2) and s1.estado.etapa == "previa", "sin escenario, la partida de siempre")


func _init() -> void:
	var datos := Datos.cargar_todo()
	_errores(datos)
	_gobierno(datos)
	_bancada(datos)
	_gabinete(datos)
	_como_antes(datos)
	if fallos > 0:
		print("test_escenario_inicio: %d fallos" % fallos)
		quit(1)
		return
	print("test_escenario_inicio OK")
	quit(0)
