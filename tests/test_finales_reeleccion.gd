extends SceneTree
## Repaso conjunto del 29-dic-2026, G-G1 y G-G2 (con segundo revisor). 1) Con la reforma de reelección aprobada, el final del gobierno se
## elige por los mismos ejes que sin ella; la reelección es una línea aparte del epílogo (`reeleccion` y un párrafo antes del legado), y
## solo si de verdad puedes ir a ella: con el tope de mandatos o la reforma derogada no sale. «Una reelección cuesta arriba» no dice que no
## puedas seguir. 2) Si el periodo no tuvo campaña (segundo mandato seguido, gobierno de época que parte en La Moneda), no se pudo prometer:
## no sale «Un presidente intrascendente» por eso y el legado de promesas no se exige; con campaña y sin promesas sigue saliendo (U3).
## 3) La colección guarda también la línea de reelección. 4) Nada de esto toca el estado.

var _fallos := 0
var datos: Dictionary


func _check(c: bool, msg: String) -> void:
	if not c:
		print("FALLO: ", msg)
		_fallos += 1


func _aprobacion(m: MotorTurno, v: float) -> void:
	for id in m.estado.aprobacion_regional.keys():
		m.estado.aprobacion_regional[id] = v
	m.estado.indicadores["aprobacion"] = v


func _puntaje(tramo: String) -> int:
	var tr: Array = datos["leyes"]["legado_carrera"]["tramos"]
	for i in range(tr.size()):
		if String(tr[i]["id"]) == tramo:
			return int(tr[i]["min_puntaje"]) + (1 if i == 0 else (int(tr[i - 1]["min_puntaje"]) - int(tr[i]["min_puntaje"])) / 2)
	return 0


func _cerrar(m: MotorTurno, ap: float, tramo: String, promesas: int) -> void:
	## Deja el periodo recién cerrado: aprobación pareja, caja 20, `promesas` promesas (la mitad cumplidas), sin leyes, obras ni sobresaltos.
	var e := m.estado
	e.etapa = "fin_mandato"
	e.registro_acciones.clear()
	e.extra.erase("personajes_arcos")
	e.extra.erase("empresas_prop")
	_aprobacion(m, ap)
	e.indicadores["fiscal"] = 20.0
	e.indicadores["cohesion"] = 60.0
	e.promesas_campana.clear()
	for i in range(promesas):
		e.promesas_campana.append({"carta_id": "p%d" % i, "titulo": "p%d" % i, "cumplida": i < promesas / 2})
	e.extra["obras_base"] = e.obras_terminadas.size()
	if not e.economia.has("valores"):
		m.economia.valor("crecimiento")
	e.economia["valores"]["crecimiento"] = m.economia.media("crecimiento")
	e.turno_actual = 209
	e.resultado_final = {"motivo": "fin_mandato", "puntaje": _puntaje(tramo)}


func _base(semilla: int, ap: float, tramo: String = "sin_huella", promesas: int = 4) -> MotorTurno:
	var m := AyudaV2.gobierno(datos, semilla)
	m.estado.extra.erase("mandatos_seguidos")
	_cerrar(m, ap, tramo, promesas)
	return m


func _reforma() -> void:
	var leyes: Dictionary = datos["leyes"]
	var vistos := {}
	for ap in [25.0, 40.0, 50.7, 54.9, 55.0, 62.0, 70.0, 85.0]:
		for tramo in ["sin_huella", "correcto", "recordado"]:
			for fiscal in [8.0, 20.0, 36.0]:
				var m := _base(110, ap, tramo)
				m.estado.indicadores["fiscal"] = fiscal
				var sin := Desenlaces.elegir(Desenlaces.resumen(m), leyes)
				m.estado.cartas_ejecutadas["reforma_reeleccion"] = 1
				var antes := m.estado.calcular_huella()
				var fin := m.mandato.epilogo()
				_check(m.estado.calcular_huella() == antes, "calcular el final con la reforma no toca el estado")
				var id := String(fin["id"])
				vistos[id] = true
				_check(id == sin, "%.1f %%, %s, caja %d: con la reforma el final es el mismo que sin ella (%s, sin reforma %s)" % [ap, tramo, fiscal, id, sin])
				_check(not (id in ["reelegido", "reeleccion_fallida"]), "la reelección no es el final del gobierno (%s)" % id)
				var sec: Dictionary = fin.get("reeleccion", {})
				var esperado := "reelegido" if ap >= float(_cond("reelegido")["aprobacion_min"]) else "reeleccion_fallida"
				_check(String(sec.get("id", "")) == esperado, "%.1f %%: la línea de reelección es «%s» (%s)" % [ap, esperado, sec.get("id", "")])
				var p: Array = fin["parrafos"]
				_check(p.size() >= 2 and String(p[p.size() - 2]) == String(sec.get("texto", "-")), "la línea de reelección va como párrafo antes del legado")
				_check(not String(sec.get("texto", "")).contains("{"), "la línea de reelección llena sus marcas")
				_check(m.mod.reeleccion.podra_postular(), "en estos casos sí puedes ir a la reelección")
	_check(vistos.size() >= 4, "con la reforma salen finales distintos (%s)" % [vistos.keys()])
	var fallida := String(Desenlaces.textos()["finales"]["reeleccion_fallida"]["apertura"])
	_check(not fallida.contains("no alcanzó para seguir") and fallida.to_lower().contains("puedes postular"), "«cuesta arriba» no dice que no puedas seguir, porque la pantalla ofrece postular")
	# con el tope de mandatos seguidos o la reforma derogada no hay línea de reelección (ni «Con la reelección permitida…» a su lado)
	for caso in ["tope", "derogada"]:
		for ap in [40.0, 70.0]:
			var m := _base(111, ap)
			m.estado.cartas_ejecutadas["reforma_reeleccion"] = 1
			if caso == "tope":
				m.estado.extra["mandatos_seguidos"] = m.mod.reeleccion.mandatos_max()
			else:
				m.estado.extra["reeleccion_derogada"] = true
			var fin := m.mandato.epilogo()
			_check((fin.get("reeleccion", {}) as Dictionary).is_empty(), "%s, %d %%: sin línea de reelección (%s)" % [caso, ap, fin.get("reeleccion", {})])
			_check(not (String(fin["id"]) in ["reelegido", "reeleccion_fallida"]), "%s: el final no habla de reelección (%s)" % [caso, fin["id"]])
			_check(not "\n".join(fin["parrafos"]).contains("reelección"), "%s: el relato no habla de reelección" % caso)


func _cond(id: String) -> Dictionary:
	for f in datos["leyes"]["desenlaces"]["lista"]:
		if String(f["id"]) == id:
			return f
	return {}


func _segundo_mandato() -> void:
	var leyes: Dictionary = datos["leyes"]
	for ap in [40.0, 50.0, 63.8, 70.0]:
		var m := _base(120, 70.0)
		m.estado.cartas_ejecutadas["reforma_reeleccion"] = 1
		_check(m.mandato.puede_segundo_mandato(), "se ofrece seguir gobernando")
		_check(bool(m.mandato.continuar_segundo_mandato()["ok"]), "sigue el segundo mandato")
		_cerrar(m, ap, "sin_huella", 0)  # _abrir_periodo borra las promesas: en el segundo mandato no hubo campaña
		var r := Desenlaces.resumen(m)
		_check(int(r.get("hubo_campana", -1)) == 0 and int(r["mandatos"]) == 2, "el segundo mandato seguido no tuvo campaña (%s)" % r.get("hubo_campana", -1))
		var id := String(m.mandato.epilogo()["id"])
		_check(id != "intrascendente", "%d %%: el segundo mandato sin campaña no es «intrascendente» por no prometer (%s)" % [ap, id])
		if ap >= float(_cond("dinastia")["aprobacion_min"]):
			_check(id == "dinastia", "%d %%: dos mandatos seguidos con buen respaldo son «Una década en La Moneda» (%s)" % [ap, id])
		_check((m.mandato.epilogo().get("reeleccion", {}) as Dictionary).is_empty(), "con el tope de dos mandatos no hay línea de reelección")
	# con campaña y sin promesas, «intrascendente» sigue saliendo (U3: quien llega a la elección sin promesas)
	var u3 := _base(121, 50.0, "sin_huella", 0)
	_check(int(Desenlaces.resumen(u3).get("hubo_campana", -1)) == 1, "un primer gobierno sí tuvo campaña")
	_check(String(u3.mandato.epilogo()["id"]) == "intrascendente", "con campaña y sin promesas sigue siendo «intrascendente»")


func _epoca() -> void:
	var gob := "gob_prieto_1831"
	var esc := Epoca.a_escenario(datos, Epoca.epoca_de(gob), gob)
	_check(InicioEscenario.es_gobierno(esc), "el gobierno de época parte en La Moneda")
	var respuestas: Array[Dictionary] = []
	for p in datos["ideologia"]["preguntas"]:
		respuestas.append(p["opciones"][1])
	var partido := GeneradorPartido.construir_partido("Partido Prueba", "PRU", "metropolitana", respuestas, datos["ideologia"])
	partido["escenario"] = esc
	for ap in [25.0, 45.0, 62.0, 88.0]:
		var m := Partida.crear(datos, 7, partido.duplicate(true))
		_cerrar(m, ap, "sin_huella", 0)
		var r := Desenlaces.resumen(m)
		_check(int(r.get("hubo_campana", -1)) == 0, "un gobierno de época no tuvo campaña")
		var id := Desenlaces.elegir(r, datos["leyes"])
		_check(id != "" and id != "intrascendente", "%d %%: el gobierno de época no es «intrascendente» por no prometer (%s)" % [ap, id])
		if ap >= float(_cond("popular")["aprobacion_min"]):
			_check(id == "popular", "%d %%: un gobierno de época muy aprobado es popular (%s)" % [ap, id])
	# sin campaña no se exige el legado de promesas: un gobierno correcto con buen respaldo y obras puede ser estadista
	var est := Partida.crear(datos, 7, partido.duplicate(true))
	_cerrar(est, 66.0, "correcto", 0)
	for i in range(int(_cond("estadista")["obras_min"])):
		est.estado.obras_terminadas.append({"id": "o%d" % i, "nombre": "Hospital %d" % i})
	var ide := Desenlaces.elegir(Desenlaces.resumen(est), datos["leyes"])
	_check(ide == "estadista", "sin campaña, estadista es posible sin promesas que cumplir (%s)" % ide)


func _coleccion() -> void:
	Coleccion.prefijo = "user://prueba_finales_reeleccion_"
	DirAccess.remove_absolute(ProjectSettings.globalize_path(Coleccion.ruta()))
	var m := _base(130, 64.0)
	m.estado.cartas_ejecutadas["reforma_reeleccion"] = 1
	var fin := m.mandato.epilogo()
	var n := Coleccion.registrar_partida(m)
	var c := Coleccion.cargar()
	_check((c["finales"] as Dictionary).has(String(fin["id"])) and (c["finales"] as Dictionary).has("reelegido"), "la colección guarda el final y la línea de reelección (%s)" % [c["finales"].keys()])
	_check((n["finales"] as Array) == [String(fin["id"])], "el aviso de lo nuevo nombra solo el final principal (%s)" % [n["finales"]])
	DirAccess.remove_absolute(ProjectSettings.globalize_path(Coleccion.ruta()))


func _init() -> void:
	datos = Datos.cargar_todo()
	_reforma()
	_segundo_mandato()
	_epoca()
	_coleccion()
	print("test_finales_reeleccion: ", "OK" if _fallos == 0 else "FALLO (%d)" % _fallos)
	quit(1 if _fallos > 0 else 0)
