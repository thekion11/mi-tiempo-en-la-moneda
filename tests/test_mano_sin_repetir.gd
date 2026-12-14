extends SceneTree
## #154 (docs/MEJORAS_PRUEBA_03DIC.md): una carta que sale de la mano al cerrar la semana no se vuelve a robar la semana siguiente
## (data/leyes.json › mano.semanas_sin_repetir), salvo que no quede otra carta: la mano nunca queda corta. Determinista y reproducible.

var _fallos := 0

func _check(c: bool, msg: String) -> void:
	if not c:
		print("FALLO: ", msg)
		_fallos += 1


func _ids(m: MotorTurno) -> Array[String]:
	var r: Array[String] = []
	for c in m.estado.mano:
		r.append(String(c["id"]))
	return r


func _init() -> void:
	var datos := Datos.cargar_todo()
	var lm: Dictionary = datos["leyes"]["mano"]
	var tam := int(lm["tamano"])
	_check(int(lm.get("semanas_sin_repetir", 0)) >= 1, "la regla está encendida en los datos")
	var resp: Array[Dictionary] = []
	for p in datos["ideologia"]["preguntas"]:
		resp.append(p["opciones"][1])
	var partido := GeneradorPartido.construir_partido("Repite", "REP", "metropolitana", resp, datos["ideologia"])
	var m := Partida.crear(datos, 154, partido)
	var e := m.estado
	_check(e.mano.size() == tam, "mano inicial llena")
	# 1) al cerrar la semana las más antiguas salen y quedan anotadas con su semana
	var salen: Array[String] = [String(e.mano[0]["id"]), String(e.mano[1]["id"])]
	m.cartas.descartar_mano()
	var rec: Dictionary = e.extra.get("mano_rec", {})
	_check(rec.has(salen[0]) and rec.has(salen[1]), "las descartadas quedan anotadas")
	_check(int(rec.get(salen[0], -1)) == m.eventos.semana_abs(), "con la semana absoluta del cierre")
	# 2) aunque estén en el tope del mazo, no vuelven: entran otras
	for id in salen:
		e.descarte.erase(id)
		e.mazo.append(id)
	m.mazo.robar(tam)
	var ids := _ids(m)
	_check(ids.size() == tam, "la mano se rellena (%d)" % ids.size())
	_check(not ids.has(salen[0]) and not ids.has(salen[1]), "las recién descartadas no vuelven a la mano")
	_check(e.descarte.has(salen[0]) and e.descarte.has(salen[1]), "las aplazadas esperan en el descarte")
	# 3) si no queda otra carta, entran igual: la mano nunca queda corta
	var m2 := Partida.crear(datos, 155, partido)
	var e2 := m2.estado
	var salen2: Array[String] = [String(e2.mano[0]["id"]), String(e2.mano[1]["id"])]
	m2.cartas.descartar_mano()
	var quedan := _ids(m2)
	for c in m2.catalogo_cartas:
		var cid := String(c["id"])
		if not salen2.has(cid) and not quedan.has(cid):
			e2.cartas_ejecutadas[cid] = true  # nada más disponible
	e2.mazo.clear()
	e2.descarte.assign(salen2)
	m2.mazo.robar(tam)
	var ids2 := _ids(m2)
	_check(ids2.size() == quedan.size() + 2 and ids2.has(salen2[0]) and ids2.has(salen2[1]), "sin otra carta, las aplazadas entran (mano %d)" % ids2.size())
	_check(not e2.descarte.has(salen2[0]) and not e2.mazo.has(salen2[0]), "la aplazada que entra sale del descarte y del mazo")
	# 4) dos semanas después la regla ya no aplica (la anotación caduca)
	e.turno_actual += int(lm["semanas_sin_repetir"]) + 1
	_check(m.mazo._recientes().is_empty(), "la anotación caduca después de semanas_sin_repetir semanas")
	e.turno_actual -= int(lm["semanas_sin_repetir"]) + 1
	# 5) partidas jugadas por el bot: ninguna carta descartada vuelve la semana siguiente si había otras, y el replay es idéntico
	var repetidas := 0
	for sd in range(3):
		var mm := Partida.crear(datos, 300 + sd, partido)
		var rng := RandomNumberGenerator.new()
		rng.seed = 300 + sd
		for _i in range(8):
			Bots.jugar_turno(mm, "codicioso", rng)
			mm.terminar_turno()
		Bots.elegir(mm, datos, "codicioso", rng)
		var t := 0
		while mm.estado.etapa == "gobierno" and t < 60:
			Bots.jugar_turno(mm, "codicioso", rng)
			var sale := {}
			for i in range(mini(int(lm["descartes_por_turno"]), mm.estado.mano.size())):
				sale[String(mm.estado.mano[i]["id"])] = true
			mm.terminar_turno()
			for c in mm.estado.mano:
				if sale.has(String(c["id"])) and mm.estado.mazo.size() + mm.estado.descarte.size() > 2 * tam:
					repetidas += 1
			t += 1
		var g: Dictionary = JSON.parse_string(JSON.stringify(mm.estado.exportar_guardado(Datos.huella(datos))))
		_check(Partida.reproducir(datos, g).estado.calcular_huella() == mm.estado.calcular_huella(), "replay idéntico (partida %d)" % sd)
	_check(repetidas == 0, "ninguna descartada vuelve la semana siguiente con mazo de sobra (%d)" % repetidas)
	print("test_mano_sin_repetir: ", "OK" if _fallos == 0 else "%d fallos" % _fallos)
	quit(1 if _fallos > 0 else 0)
