extends SceneTree
## Auditoría de lógica (14-dic-2026): reglas que se contradecían.
## 1) El epílogo no contradice el tramo de legado: «El mandato del estadista» y «El presidente constructor» piden al menos un
##    «Gobierno correcto» (finales › tramo_min); antes salían junto a «Gobierno sin huella».
## 2) «rival» (aprobación del gobierno rival) solo existe en la oposición: ninguna carta de gobierno lo mueve y la campaña de reelección
##    tras tu propio gobierno no regala voto por un rival en 0.
## 3) La «Red estatal de farmacias» crea la Farmacia Nacional como las demás leyes de empresas: no se presenta si ya existe.
## 4) La hoja de Hacienda dice cuándo llega el primer informe económico con economia › semanas_informe (antes «13» fijo en el texto).
## 5) Con la reforma de reelección aprobada, el fin de mandato no anuncia «Sucesión: tu candidato ganó…» o «la oposición ganó…»
##    mientras ofrece postularte o seguir gobernando: la sucesión la decide tu reelección.

var _fallos := 0


func _check(c: bool, msg: String) -> void:
	if not c:
		print("FALLO: ", msg)
		_fallos += 1


func _fin_mandato(m: MotorTurno, apr: float, obras: int, puntaje: int) -> void:
	var e := m.estado
	e.etapa = "fin_mandato"
	e.indicadores["aprobacion"] = apr
	for r in e.aprobacion_regional:  # §R13: país parejo (con regiones muy distintas el final más destacado sería «regional»)
		e.aprobacion_regional[r] = apr
	e.indicadores["fiscal"] = 20.0  # §R13: caja neutra (entre «endeudado» y «austero»; con 50 el final más destacado sería «austero»)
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
	_fin_mandato(m, 65.0, 3, correcto - 623)  # el caso de la prueba: estadista 623 puntos bajo «correcto» (1.377 con el umbral de entonces)
	var tramo := LegadoCarrera.tramo({"resultado": "fin_mandato", "puntaje": correcto - 623}, cfg)
	_check(String(tramo["id"]) == "sin_huella", "%d puntos (623 bajo «correcto») es «sin huella»" % (correcto - 623))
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


func _rival(datos: Dictionary) -> void:
	for c in datos["cartas"]:
		if String(c["categoria"]) == "oposicion":
			continue
		var partes: Array = [c["efectos"], c.get("riesgo", {}).get("efectos", []), c.get("diferido", {}).get("efectos", [])]
		for p in partes:
			for ef in p:
				_check(String(ef["ind"]) != "rival", "la carta de gobierno %s mueve al rival (solo existe en la oposición)" % c["id"])
	var opo: Dictionary = datos["leyes"]["oposicion"]
	var m := Bots.partida_completa(datos, 1, "codicioso")
	_check(m.estado.etapa == "fin_mandato", "el bot termina el mandato (%s)" % m.estado.etapa)
	if m.estado.etapa != "fin_mandato":
		return
	m.estado.indicadores.erase("rival")
	m.estado.cartas_ejecutadas["reforma_reeleccion"] = true
	var r := m.continuar_carrera() if m.has_method("continuar_carrera") else m.mandato.continuar_carrera()
	_check(bool(r["ok"]) and m.estado.etapa == "campana", "la reforma de reelección lleva a campaña")
	_check(is_equal_approx(m.estado.ind("rival"), float(opo["rival_neutro"])), "en la reelección el rival queda neutro (%s)" % m.estado.ind("rival"))
	var bono := float(opo["peso_rival_voto"]) * (float(opo["rival_neutro"]) - m.estado.ind("rival"))
	_check(is_zero_approx(bono), "la reelección no regala votos por un gobierno rival que no existe (%s)" % bono)
	var m2 := Bots.partida_completa(datos, 2, "codicioso")
	if m2.estado.etapa == "fin_mandato":
		m2.estado.cartas_ejecutadas.erase("reforma_reeleccion")
		m2.mandato.continuar_carrera()
		_check(m2.estado.etapa == "oposicion" and is_equal_approx(m2.estado.ind("rival"), float(opo["rival_inicial"])), "sin reforma, a la oposición con el rival de partida")


func _farmacias(datos: Dictionary) -> void:
	var resp: Array[Dictionary] = []
	for pr in datos["ideologia"]["preguntas"]:
		resp.append(pr["opciones"][1])
	var m := Partida.crear(datos, 7, GeneradorPartido.construir_partido("Aud", "AUD", "metropolitana", resp, datos["ideologia"]))
	m.estado.etapa = "gobierno"
	var prop := m.mod.empresas.prop
	_check(prop.sector_de_carta("estado_empresa_farmacias") == "farmacia", "la red estatal de farmacias crea la Farmacia Nacional")
	_check(not prop.carta_repetida("estado_empresa_farmacias"), "sin la empresa la ley de farmacias se puede presentar")
	m.estado.indicadores["fiscal"] = 80.0
	m.estado.indicadores["capital"] = 80.0
	var r := m.mod.empresas.actuar("crear", "farmacia", "servicio")
	_check(bool(r.get("ok", false)), "se crea la Farmacia Nacional (%s)" % r)
	_check(prop.carta_repetida("estado_empresa_farmacias"), "con la Farmacia Nacional creada, la ley de farmacias queda repetida")
	var carta: Dictionary = m._cartas_por_id.get("estado_empresa_farmacias", {})
	_check(not carta.is_empty() and m.agenda._bloqueo_carta(carta) == "empresa_ya_existe", "la agenda no presenta la ley de una empresa que ya existe")


func _informe(datos: Dictionary) -> void:
	var m := AyudaV2.gobierno(datos, 11)
	var eco: Dictionary = m.catalogo_leyes["economia"]
	var antes := int(eco["semanas_informe"])
	eco["semanas_informe"] = antes + 4
	var hoja := HojasGestion.crear("hacienda", m, func(_t: String) -> void: pass, func() -> void: pass)
	var b := hoja.find_child("BotonInformeEconomico", true, false) as Button
	_check(b != null and b.tooltip_text.contains("%d semanas" % (antes + 4)), "el aviso del primer informe sale de los datos (%s)" % (b.tooltip_text if b != null else "sin botón"))
	eco["semanas_informe"] = antes
	hoja.free()


func _sucesion(datos: Dictionary) -> void:
	var m := AyudaV2.gobierno(datos, 13)
	_fin_mandato(m, 40.0, 3, 500)
	_check(m.mandato.sucesion() != "", "sin reforma, el fin de mandato anuncia la sucesión")
	m.estado.cartas_ejecutadas["reforma_reeleccion"] = true
	_check(m.mandato.sucesion() == "", "con la reforma de reelección no hay sucesión anunciada (%s)" % m.mandato.sucesion())
	_check(String((m.mandato.epilogo()["reeleccion"] as Dictionary).get("id", "")) in ["reelegido", "reeleccion_fallida"], "el epílogo habla de la reelección (línea aparte, repaso 29-dic)")


func _init() -> void:
	var datos := Datos.cargar_todo()
	_epilogos(datos)
	_rival(datos)
	_farmacias(datos)
	_informe(datos)
	_sucesion(datos)
	print("test_logica_14dic: ", "OK" if _fallos == 0 else "FALLO (%d)" % _fallos)
	quit(1 if _fallos > 0 else 0)
