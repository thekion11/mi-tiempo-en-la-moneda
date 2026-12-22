extends SceneTree
## Hechos documentados de derechos humanos, economía y sociedad por época (pedido del dueño del 22-dic-2026, docs/EPOCAS.md › «Hechos
## documentados», tools/epocas_contenido_ddhh.json): cada hecho mejorado o nuevo llega al escenario de su gobierno con su fuente; los
## sensibles son avisos de memoria sin opciones ni efectos (en todos los gobiernos); las decisiones nuevas traen opciones dentro de los
## límites; ningún texto nombra a una persona no utilizable; los 79 escenarios de época validan; las caídas del PIB de 1975 y 1982 están en
## los gobiernos de esos años y en su fecha; los bots juegan 52 semanas del gobierno de 1981 sin errores y el guardado se reproduce igual.

const CONTENIDO := "res://tools/epocas_contenido_ddhh.json"
const RM := "regimen_militar"
const GOB_1975 := "gob_reformas_1975"
const GOB_1981 := "gob_crisis_1981"

var fallos := 0


func _check(cond: bool, msg: String) -> void:
	if not cond:
		fallos += 1
		print("FALLO: ", msg)


func _partido(datos: Dictionary, esc: Dictionary, corta := false) -> Dictionary:
	var respuestas: Array[Dictionary] = []
	for p in datos["ideologia"]["preguntas"]:
		respuestas.append(p["opciones"][1])
	var partido := GeneradorPartido.construir_partido("Partido Prueba", "PRU", "metropolitana", respuestas, datos["ideologia"])
	partido["escenario"] = esc
	if corta:
		partido["duracion"] = "corta"
	return partido


func _vetados() -> Array:
	## Las mismas expresiones que tests/test_epocas.gd: formas completas de tools/epocas_no_utilizables.json y apellidos sueltos curados.
	var out: Array = []
	var lista: Variant = Datos.leer_json("res://tools/epocas_no_utilizables.json")
	var neutros: Variant = Datos.leer_json("res://tools/epocas_neutros.json")
	_check(lista is Dictionary and neutros is Dictionary, "existen las listas de nombres no utilizables")
	if not (lista is Dictionary) or not (neutros is Dictionary):
		return out
	var letra := "[\\wÁÉÍÓÚÑáéíóúñü]"
	for forma in lista["formas"]:
		var re := RegEx.new()
		re.compile("(?<!%s)%s(?!%s)" % [letra, _escapar(String(forma)), letra])
		out.append([re, String(forma)])
	for ap in neutros["apellidos_sueltos"]:
		var antes := ""
		for x in neutros["apellidos_sueltos"][ap].get("no_tras", []):
			antes += "(?<!%s)" % _escapar(String(x))
		var re := RegEx.new()
		re.compile("%s(?<!%s)%s(?!%s)" % [antes, letra, _escapar(String(ap)), letra])
		out.append([re, String(ap)])
	return out


func _escapar(t: String) -> String:
	var out := ""
	for c in t:
		out += ("\\" + c) if ".^$*+?()[]{}|\\-".contains(c) else c
	return out


func _textos(x: Variant, out: Array) -> void:
	if x is Dictionary:
		for k in x:
			if String(k) != "id" and String(k) != "basado_en":
				_textos(x[k], out)
	elif x is Array:
		for v in x:
			_textos(v, out)
	elif x is String:
		out.append(x)


func _foto(m: MotorTurno) -> String:
	return JSON.stringify(JSON.parse_string(JSON.stringify(Instantanea.leer(Instantanea.tomar(m, "h", "s"))["estado"])), "", true)


func _evento(esc: Dictionary, id: String) -> Dictionary:
	for ev in esc.get("eventos", []):
		if String(ev["id"]) == id:
			return ev
	return {}


func _gobierno_de(id: String) -> Array:
	## [época, gobierno] del hecho con ese id en los paquetes (ids importados).
	for e in Epoca.indice()["epocas"]:
		var p := Epoca.cargar(String(e["id"]))
		for g in p["gobiernos"]:
			for ev in g["eventos"]:
				if String(ev["id"]) == id:
					return [String(e["id"]), String(g["id"])]
	return []


func _hechos(datos: Dictionary, c: Dictionary) -> int:
	## Cada hecho del contenido está en el escenario de su gobierno, con su fuente; sensible = aviso de memoria; decisión = opciones válidas.
	var r := Escenario.reglas(datos)
	var nuevos := 0
	var ids: Array = (c["mejoras"] as Dictionary).keys()
	for n in c["eventos"]:
		ids.append(String(n["id"]))
	for id in ids:
		var donde := _gobierno_de(String(id))
		_check(donde.size() == 2, "%s está en un paquete de época" % id)
		if donde.size() != 2:
			continue
		var esc := Epoca.a_escenario(datos, Epoca.cargar(donde[0]), donde[1])
		var ev := _evento(esc, "esc_" + String(id))
		if ev.is_empty():
			_check(EpocaEventos.fuera(_hecho(donde, String(id)), Epoca.gobierno(Epoca.cargar(donde[0]), donde[1]), "2025-12-22"), "%s: en el escenario de %s (o fuera por reciente)" % [id, donde[1]])
			continue
		nuevos += 1
		_check(String(ev.get("fuente", "")).length() > 3 and String(ev.get("historia", "")) != "" and String(ev["meta"].get("fecha_real", "")) != "", "%s: trae fuente, lo que pasó y fecha real" % id)
		_check(String(ev["titulo"]).length() <= int(r["max_titulo_evento"]) and not String(ev["descripcion"]).ends_with("…") and not String(ev["historia"]).ends_with("…"), "%s: textos enteros, sin cortar" % id)
		var sensible := bool(_hecho(donde, String(id)).get("sensible", false))
		if sensible:
			_check(bool(ev.get("memoria", false)) and not ev.has("opciones") and (ev.get("efectos_base", []) as Array).is_empty(), "%s: aviso de memoria sin opciones ni efectos" % id)
		else:
			var ops: Array = ev.get("opciones", [])
			_check(ops.size() >= 2 and not ev.has("memoria"), "%s: decisión con al menos dos opciones" % id)
			for op in ops:
				for ef in op["efectos"]:
					_check(absf(float(ef["delta"])) <= float(r["max_delta_evento"]) and EstadoSimulacion.IND_DEFECTO.has(String(ef["ind"])), "%s: efecto dentro de los límites (%s)" % [id, str(ef)])
	return nuevos


func _hecho(donde: Array, id: String) -> Dictionary:
	for ev in Epoca.gobierno(Epoca.cargar(donde[0]), donde[1])["eventos"]:
		if String(ev["id"]) == id:
			return ev
	return {}


func _todos(datos: Dictionary, c: Dictionary) -> void:
	## Los 79 escenarios validan; todo hecho sensible es un aviso de memoria; ningún texto nombra a una persona no utilizable.
	var vetados := _vetados()
	var esperados := 17
	for n in c["eventos"]:
		esperados += 1 if bool(n.get("sensible", false)) else 0
	for m in (c["mejoras"] as Dictionary).values():
		esperados += 1 if bool(m.get("sensible", false)) else 0  # matanzas del dataset que eran decisiones (revisión de PR #262)
	var sensibles := 0
	var escenarios := 0
	for e in Epoca.indice()["epocas"]:
		var p := Epoca.cargar(String(e["id"]))
		for g in p["gobiernos"]:
			var esc := Epoca.a_escenario(datos, p, String(g["id"]))
			escenarios += 1
			var errs := Escenario.errores(esc, datos, true)
			_check(errs.is_empty(), "%s: el escenario valida (%s)" % [g["id"], str(errs.slice(0, 2))])
			for ev in g["eventos"]:
				if bool(ev.get("sensible", false)):
					sensibles += 1
					_check((ev.get("opciones", []) as Array).is_empty(), "%s: el paquete no guarda opciones para un hecho sensible" % ev["id"])
			for ev in esc.get("eventos", []):
				if bool(ev.get("memoria", false)):
					_check(not ev.has("opciones") and (ev.get("efectos_base", []) as Array).is_empty(), "%s: memoria sin opciones ni efectos" % ev["id"])
			var textos: Array = []
			_textos(esc.get("eventos", []), textos)
			for t in textos:
				for v in vetados:
					_check((v[0] as RegEx).search(String(t)) == null, "%s: «%s» nombra a una persona no utilizable" % [g["id"], v[1]])
	_check(escenarios == 79, "79 escenarios de época (%d)" % escenarios)
	_check(sensibles == esperados, "hechos sensibles: los 17 del dataset, las matanzas pasadas a memoria y los nuevos (%d de %d)" % [sensibles, esperados])


func _matanzas(c: Dictionary) -> void:
	## Ninguna matanza llega como decisión (docs/EPOCAS.md: «nunca una masacre como decisión»): las de «memoria» son avisos sin opciones.
	var lista: Array = c.get("memoria", [])
	_check(lista.size() >= 8, "la lista de matanzas tiene al menos las 8 de la revisión (%d)" % lista.size())
	for id in lista:
		var donde := _gobierno_de(String(id))
		var h := _hecho(donde, String(id)) if donde.size() == 2 else {}
		_check(bool(h.get("sensible", false)) and (h.get("opciones", []) as Array).is_empty(), "%s: aviso de memoria, sin opciones" % id)


func _pib(datos: Dictionary) -> void:
	## Las caídas del PIB de 1975 y 1982 están en los gobiernos de esos años, en su fecha y con las cifras de cada fuente.
	var p := Epoca.cargar(RM)
	var e75 := Epoca.a_escenario(datos, p, GOB_1975)
	var rec := _evento(e75, "esc_ev_1975_recesion")
	var dia := int(rec.get("dia_objetivo", -1))
	_check(String(rec.get("meta", {}).get("fecha_real", "")) == "1975-12" and String(rec.get("descripcion", "")).contains("12,3") and String(rec["descripcion"]).contains("12,9"), "1975: la caída del PIB con las cifras del Banco Mundial y de Cieplan")
	_check(dia > int(_evento(e75, "esc_ev_1975_condor")["dia_objetivo"]) and dia < int(_evento(e75, "esc_ev_1976_letelier")["dia_objetivo"]), "1975: la caída del PIB llega entre la Operación Cóndor (nov-1975) y el caso Letelier (sep-1976): día %d" % dia)
	var e81 := Epoca.a_escenario(datos, p, GOB_1981)
	var cri := _evento(e81, "esc_ev_1982_crisis")
	var g81 := Epoca.gobierno(p, GOB_1981)
	var esperado := 1 + DesafioSemanal.dias_civiles(1982, 6, 1) - DesafioSemanal.dias_civiles(1981, 3, 11)
	_check(int(cri.get("dia_objetivo", -1)) == esperado and String(g81["desde"]) == "1981-03-11", "1982: la crisis cae el 1-jun-1982, día %d del mandato (da %d)" % [esperado, int(cri.get("dia_objetivo", -1))])
	_check(String(cri.get("descripcion", "")).contains("14,1") and String(cri["descripcion"]).contains("11,5") and String(cri.get("historia", "")).contains("34,6"), "1982: la caída del PIB con las cifras de cada serie y el desempleo con PEM y POJH")
	var m := Partida.crear(datos, 75, _partido(datos, e75, true))
	m.elegir_gabinete(m.estado.gabinete.duplicate())
	var rng := RandomNumberGenerator.new()
	rng.seed = 75
	for _s in range(m.mandato.turnos_mandato()):
		if m.estado.etapa != "gobierno":
			break
		Bots.jugar_turno(m, "experto", rng)
		m.terminar_turno()
	var e := m.estado
	_check(e.eventos_ocurridos.has("esc_ev_1975_recesion") and e.decisiones.has("esc_ev_1975_recesion"), "1975 (partida corta): la caída del PIB ocurre y se decide")
	_check(e.eventos_ocurridos.has("esc_ev_1975_condor") and not e.decisiones.has("esc_ev_1975_condor"), "1975 (partida corta): la Operación Cóndor es un aviso, sin decisión")


func _bots(datos: Dictionary) -> void:
	## 52 semanas del gobierno de 1981 con bots: sin atascos, el asesinato de Tucapel Jiménez (semana 51) es un aviso y el guardado se
	## reproduce igual.
	var esc := Epoca.a_escenario(datos, Epoca.cargar(RM), GOB_1981)
	var m := Partida.crear(datos, 81, _partido(datos, esc))
	var e := m.estado
	m.elegir_gabinete(e.gabinete.duplicate())
	var rng := RandomNumberGenerator.new()
	rng.seed = 81
	var jugadas := 0
	for _s in range(52):
		if e.etapa != "gobierno":
			break
		jugadas += 1
		Bots.jugar_turno(m, "experto", rng)
		m.terminar_turno()
	_check(jugadas == 52 and e.etapa == "gobierno", "52 semanas de gobierno jugadas (%d, %s)" % [jugadas, e.etapa])
	_check(e.eventos_ocurridos.has("esc_ev_1982_tucapel") and not e.decisiones.has("esc_ev_1982_tucapel"), "el asesinato de Tucapel Jiménez llega como aviso de memoria, sin decisión")
	var g: Dictionary = JSON.parse_string(JSON.stringify(e.exportar_guardado("h")))
	_check(ValidarGuardado.guardado_valido(g), "el guardado valida")
	var r := Partida.reproducir(datos, g)
	_check(r != null and _foto(r) == _foto(m), "el guardado se reproduce igual")
	print("gob_crisis_1981: %d semanas, %d eventos ocurridos, %d decisiones" % [jugadas, e.eventos_ocurridos.size(), e.decisiones.size()])


func _init() -> void:
	var datos := Datos.cargar_todo()
	var huella := Datos.huella(datos)
	var c: Variant = Datos.leer_json(CONTENIDO)
	_check(c is Dictionary and (c["eventos"] as Array).size() > 0 and (c["mejoras"] as Dictionary).size() > 0, "existe el contenido curado")
	if c is Dictionary:
		var n := _hechos(datos, c)
		print("hechos del contenido en sus escenarios: %d" % n)
		_todos(datos, c)
		_matanzas(c)
	_pib(datos)
	_bots(datos)
	_check(Datos.huella(datos) == huella, "los datos y su huella no cambian")
	if fallos > 0:
		print("test_epocas_ddhh: %d fallos" % fallos)
		quit(1)
		return
	print("test_epocas_ddhh OK")
	quit(0)
