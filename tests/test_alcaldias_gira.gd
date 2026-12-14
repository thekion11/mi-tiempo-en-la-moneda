extends SceneTree
## Issues #110 y #111 (docs/MEJORAS_PRUEBA_03DIC.md críticas 8 y 10, ítems 138 y 139): carta «Gira presidencial a la región»,
## dos cartas de alcaldes y la línea de alcaldías en la ficha regional.

var _fallos := 0


func _check(c: bool, msg: String) -> void:
	if not c:
		_fallos += 1
		print("FALLO ALCALDÍAS Y GIRA: ", msg)


func _init() -> void:
	var d := Datos.cargar_todo()
	var resp: Array[Dictionary] = []
	for p in d["ideologia"]["preguntas"]:
		resp.append(p["opciones"][1])
	var partido := GeneradorPartido.construir_partido("Gira", "GIR", "metropolitana", resp, d["ideologia"])
	for cid in ["pol_gira_presidencial", "des_alcalde_fondos", "des_alcalde_coalicion"]:
		var m := Partida.crear(d, 777, partido)
		m.estado.etapa = "gobierno"
		var carta: Dictionary = {}
		for c in m.catalogo_cartas:
			if String(c["id"]) == cid:
				carta = c
		_check(not carta.is_empty(), "%s está en el catálogo" % cid)
		if carta.is_empty():
			continue
		m.estado.mano[0] = carta.duplicate(true)
		m.estado.pa_actual = 10
		var antes := float(m.estado.aprobacion_regional["maule"])
		var otra := float(m.estado.aprobacion_regional["aysen"])
		var r := m.jugar_carta(0, "", "maule")
		_check(bool(r.get("ok", false)), "%s se juega sobre una región (%s)" % [cid, r])
		_check(float(m.estado.aprobacion_regional["maule"]) > antes, "%s sube la aprobación del Maule" % cid)
		_check(float(m.estado.aprobacion_regional["maule"]) - antes > float(m.estado.aprobacion_regional["aysen"]) - otra, "%s es regional: sube más en la región elegida" % cid)
	# alcaldías en la ficha regional
	var m2 := Partida.crear(d, 778, partido)
	m2.estado.etapa = "gobierno"
	var total := int(d["leyes"]["intermedias"]["alcaldias"]["maule"])
	var antes_txt := AlcaldiasTexto.linea(m2, "maule")
	_check(antes_txt.begins_with("%d comunas" % total), "antes de las municipales se ven las comunas (%s)" % antes_txt)
	_check(antes_txt.contains("municipales en"), "y cuánto falta para las municipales (%s)" % antes_txt)
	m2.estado.intermedias = {"vuelta": 1, "regiones": [{"id": "maule", "alcaldias_oficialismo": 12, "alcaldias_total": total}]}
	var tras := AlcaldiasTexto.linea(m2, "maule")
	_check(tras == "Alcaldías: 12 de %d afines" % total, "tras las municipales: «%s»" % tras)
	m2.estado.intermedias["regiones"][0]["alcaldias_oficialismo"] = 1
	_check(AlcaldiasTexto.linea(m2, "maule").ends_with("1 de %d afín" % total), "singular con 1 alcaldía")
	_check(AlcaldiasTexto.linea(m2, "region_inexistente") == "", "una región desconocida no muestra nada")
	_check(AlcaldiasTexto.gobernador(m2, "maule") == "", "sin dato de gobernador no se muestra nada (#137)")
	m2.estado.intermedias["regiones"][0]["gobernador"] = "oposicion"
	_check(AlcaldiasTexto.gobernador(m2, "maule") == "Gobernación regional: la gana la oposición", "gobernador en la ficha (#137)")
	m2.estado.intermedias["regiones"][0]["gobernador"] = "segunda_vuelta"
	_check(AlcaldiasTexto.gobernador(m2, "maule").ends_with("segunda vuelta"), "gobernador en segunda vuelta (#137)")
	for r in d["regiones"]:  # lista de bots #8: alcaldes ilustrativos en todas las regiones, rotulados
		var al := AlcaldiasTexto.alcaldes(String(r["id"]))
		_check(al.begins_with("Alcaldes: ") and al.count(" · ") == 1, "alcaldes de %s: «%s»" % [r["id"], al])
	_check(AlcaldiasTexto.alcaldes("region_inexistente") == "", "sin alcaldes para una región desconocida")
	if _fallos == 0:
		print("ALCALDÍAS Y GIRA OK")
	quit(1 if _fallos > 0 else 0)
