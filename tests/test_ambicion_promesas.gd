extends SceneTree
## §R13 (23-dic-2026): ambición de las promesas de campaña (sim/ambicion_promesas.gd, leyes.json › promesas_ambicion). Comprueba:
## - sin elegir, medianas: la misma aprobación que antes por promesa;
## - grandes rinden más aprobación en la campaña y pequeñas menos, en la misma partida y semana;
## - cada promesa guarda su ambición y el costo de las pendientes se pondera (grande 1,8, pequeña 0,5);
## - el cobro del legado de una pendiente grande es mayor que el de una mediana;
## - solo se elige en campaña; la elección se reproduce desde el guardado (misma huella).

var _fallos := 0


func _check(c: bool, msg: String) -> void:
	if not c:
		_fallos += 1
		print("FALLO: ", msg)


func _partida(datos: Dictionary) -> MotorTurno:
	var resp: Array[Dictionary] = []
	for p in datos["ideologia"]["preguntas"]:
		resp.append(p["opciones"][2])
	return Partida.crear(datos, 4242, GeneradorPartido.construir_partido("R", "RRR", "metropolitana", resp, datos["ideologia"]))


func _aprob_promesa(datos: Dictionary, nivel: String) -> float:
	var m := _partida(datos)
	if nivel != "":
		_check(bool(m.mod.campana_dec.ambicion(nivel)["ok"]), "en campaña se puede elegir «%s»" % nivel)
	var a0 := m.estado.ind("aprobacion")
	m.jugar_carta(0)
	var d := m.estado.ind("aprobacion") - a0
	if nivel != "":
		_check(String(m.estado.promesas_campana[-1].get("ambicion", "")) == nivel, "la promesa guarda su ambición (%s)" % nivel)
	m.cerrar()
	return d


func _init() -> void:
	var datos := Datos.cargar_todo()
	var cfg: Dictionary = datos["leyes"]["promesas_ambicion"]
	var base := _aprob_promesa(datos, "")
	var media := _aprob_promesa(datos, "media")
	var grande := _aprob_promesa(datos, "grande")
	var chica := _aprob_promesa(datos, "pequena")
	print("PROMESAS: aprobación por promesa — sin elegir %.3f, mediana %.3f, grande %.3f, pequeña %.3f" % [base, media, grande, chica])
	_check(is_equal_approx(base, media), "sin elegir es igual que medianas")
	_check(grande > media and media > chica, "grandes rinden más y pequeñas menos")

	# costo ponderado de las pendientes
	var m := _partida(datos)
	m.mod.campana_dec.ambicion("grande")
	m.jugar_carta(0)
	m.mod.campana_dec.ambicion("pequena")
	m.jugar_carta(0)
	_check(is_equal_approx(AmbicionPromesas.peso_pendientes(m), float(cfg["niveles"]["grande"]["costo"]) + float(cfg["niveles"]["pequena"]["costo"])),
			"el peso de las pendientes suma el costo de cada ambición (%.2f)" % AmbicionPromesas.peso_pendientes(m))
	_check(PanelCampana.texto_promesas(m).contains("2 promesas"), "el panel dice cuántas promesas llevas: %s" % PanelCampana.texto_promesas(m))
	# replay: la ambición se reproduce desde el guardado
	var hd := Datos.huella(datos)
	var g: Dictionary = JSON.parse_string(JSON.stringify(m.estado.exportar_guardado(hd)))
	var re := Partida.reproducir(datos, g)
	_check(re.estado.calcular_huella() == m.estado.calcular_huella(), "el replay da la misma huella con la ambición elegida")
	_check(AmbicionPromesas.nivel(re) == "pequena", "el replay deja la ambición elegida")
	re.cerrar()
	m.cerrar()

	# cobro del legado: una pendiente grande cuesta más que una mediana
	var cobros := {}
	for nivel in ["media", "grande"]:
		var mg := _partida(datos)
		mg.mod.campana_dec.ambicion(nivel)
		mg.jugar_carta(0)
		mg.estado.etapa = "gobierno"
		mg.estado.legado_evaluado.clear()
		mg.estado.turno_actual = int(mg.mandato.turnos_legado()[0])
		var c0 := mg.estado.ind("capital")
		mg.mandato.evaluar_legado()
		cobros[nivel] = c0 - mg.estado.ind("capital")
		mg.cerrar()
	print("PROMESAS: cobro de capital por una pendiente — mediana %.2f, grande %.2f" % [cobros["media"], cobros["grande"]])
	_check(cobros["grande"] > cobros["media"] and cobros["media"] > 0.0, "una pendiente grande cuesta más capital que una mediana")
	# solo en campaña
	var mo := _partida(datos)
	mo.estado.etapa = "gobierno"
	_check(not bool(mo.mod.campana_dec.ambicion("grande")["ok"]), "fuera de la campaña no se elige")
	mo.cerrar()
	if _fallos == 0:
		print("PROMESAS OK")
	quit(0 if _fallos == 0 else 1)
