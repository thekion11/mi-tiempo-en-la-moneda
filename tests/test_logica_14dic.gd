extends SceneTree
## Auditoría de lógica (14-dic-2026): reglas que se contradecían.
## 1) El epílogo no contradice el tramo de legado: «El mandato del estadista» y «El presidente constructor» piden al menos un
##    «Gobierno correcto» (finales › tramo_min); antes salían junto a «Gobierno sin huella».

var _fallos := 0


func _check(c: bool, msg: String) -> void:
	if not c:
		print("FALLO: ", msg)
		_fallos += 1


func _fin_mandato(m: MotorTurno, apr: float, obras: int, puntaje: int) -> void:
	var e := m.estado
	e.etapa = "fin_mandato"
	e.indicadores["aprobacion"] = apr
	e.indicadores["fiscal"] = 50.0
	e.promesas_campana.clear()
	for i in range(4):
		e.promesas_campana.append({"carta_id": "p%d" % i, "titulo": "p%d" % i, "cumplida": true})
	e.obras_terminadas.clear()
	for i in range(obras):
		e.obras_terminadas.append({"id": "o%d" % i, "nombre": "o%d" % i})
	e.resultado_final = {"motivo": "fin_mandato", "puntaje": puntaje}


func _epilogos(datos: Dictionary) -> void:
	var m := AyudaV2.gobierno(datos, 9)
	var cfg: Dictionary = datos["leyes"]["legado_carrera"]
	var correcto := 0
	for t in cfg["tramos"]:
		if String(t["id"]) == "correcto":
			correcto = int(t["min_puntaje"])
	_fin_mandato(m, 65.0, 3, correcto - 623)  # el caso de la prueba: estadista con 1.377 puntos
	var tramo := LegadoCarrera.tramo({"resultado": "fin_mandato", "puntaje": correcto - 623}, cfg)
	_check(String(tramo["id"]) == "sin_huella", "1.377 puntos es «sin huella»")
	_check(String(m.mandato.epilogo()["id"]) != "estadista", "sin huella no hay «El mandato del estadista»")
	_fin_mandato(m, 65.0, 3, correcto + 1)
	_check(String(m.mandato.epilogo()["id"]) == "estadista", "con un gobierno correcto sí hay epílogo de estadista")
	_fin_mandato(m, 45.0, 30, correcto - 1)
	_check(String(m.mandato.epilogo()["id"]) != "constructor", "sin huella no hay «El presidente constructor»")
	_fin_mandato(m, 45.0, 30, correcto)
	_check(String(m.mandato.epilogo()["id"]) == "constructor", "con 30 obras y un gobierno correcto, constructor")
	# toda pareja epílogo + tramo que la pantalla de fin muestra junta es coherente
	for f in datos["leyes"]["finales"]["lista"]:
		if f.has("tramo_min"):
			_check(LegadoCarrera.alcanza({"resultado": "fin_mandato", "puntaje": 999999}, String(f["tramo_min"]), cfg), "tramo_min %s existe en legado_carrera" % f["tramo_min"])
	_check(not LegadoCarrera.alcanza({"resultado": "crisis", "puntaje": 999999}, "sin_huella", cfg), "un gobierno caído no alcanza ningún tramo")


func _init() -> void:
	var datos := Datos.cargar_todo()
	_epilogos(datos)
	print("test_logica_14dic: ", "OK" if _fallos == 0 else "FALLO (%d)" % _fallos)
	quit(1 if _fallos > 0 else 0)
