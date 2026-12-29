extends SceneTree
## Abrir el Metro por tramos (dueño, 24-dic-2026, canal mis-anos: «Sí a las dos»). Una obra de una propuesta de leyes.json › obras ›
## tramos abre su primer tramo al llegar al umbral de avance: llega esa fracción de lo prometido, y al terminar llega el resto, sin que la
## suma cambie. Las demás obras siguen igual. La ceremonia de esa semana lista el tramo con su remate «primer_tramo».

var _fallos := 0


func _check(c: bool, msg: String) -> void:
	if not c:
		_fallos += 1
		print("FALLO METRO TRAMOS: ", msg)


func _init() -> void:
	_correr.call_deferred()


func _avanzar(m: MotorTurno, aplicados: Array) -> void:
	m.obras.avanzar(m.estado, m.estado.dias_por_turno, func(ef: Dictionary, f: float, _r: String) -> void: aplicados.append([String(ef["ind"]), float(ef["delta"]) * f]), func(_c: String) -> void: pass)
	m.estado.turno_actual += 1  # la semana se cierra: la ceremonia mira la anterior


func _correr() -> void:
	Idioma.aplicar("es")
	var d := Datos.cargar_todo()
	var tr: Dictionary = d["leyes"]["obras"]["tramos"]
	var umbral := float(tr["umbral"])
	var fraccion := float(tr["fraccion"])
	_check(umbral > 0.0 and umbral < 1.0 and fraccion > 0.0 and fraccion < 1.0, "umbral y fracción entre 0 y 1")
	for p in tr["propuestas"]:
		var hay := false
		for q in d["propuestas"] if d["propuestas"] is Array else d["propuestas"].values():
			hay = hay or String(q.get("id", "")) == String(p)
		_check(hay or (String(p).begins_with("libre_") and d["leyes"]["lineas_libres"]["modos"].has(String(p).trim_prefix("libre_"))) or (d["propuestas"] is Dictionary and d["propuestas"].has(p)), "la propuesta %s existe" % p)

	var m := AyudaV2.gobierno(d, 20261224)
	m.estado.indicadores["riesgo_ejecucion"] = 0.0  # sin retrasos: el avance es el mismo cada semana
	var metro := m.obras.iniciar(m.estado, "Línea de prueba", 700, "metropolitana", "", [{"ind": "aprobacion", "delta": 10.0}], {"propuesta": String(tr["propuestas"][0])})
	var otra := m.obras.iniciar(m.estado, "Hospital de prueba", 700, "maule", "", [{"ind": "aprobacion", "delta": 10.0}])
	var aplicados: Array = []
	var semana_tramo := -1
	var n := 0
	while not m.estado.obras_en_curso.is_empty() and n < 400:
		var antes := aplicados.size()
		_avanzar(m, aplicados)
		n += 1
		if semana_tramo < 0 and metro.has("tramo"):
			semana_tramo = n
			_check(aplicados.size() == antes + 1 and is_equal_approx(float(aplicados[-1][1]), 10.0 * fraccion), "al abrir el tramo llega %s de lo prometido (%s)" % [fraccion, aplicados.slice(antes)])
			_check(float(metro["dias_avanzados"]) >= umbral * float(metro["dias_totales"]), "el tramo abre al llegar al umbral")
			var lista := ObrasVista.inauguradas(m)
			_check(lista.size() == 1 and bool(lista[0].get("primer_tramo", false)) and String(lista[0]["id"]) == String(metro["id"]), "la ceremonia de la semana es la del primer tramo (%d)" % lista.size())
			if lista.is_empty():
				continue
			var rem := FamiliaObra.remate(lista[0], m, false)
			_check(rem == FamiliaObra.llenar(Idioma.t(String(FamiliaObra.datos()["remates"]["primer_tramo"])), FamiliaObra.valores(lista[0], m)), "el remate es el del primer tramo (%s)" % rem)
			_check(not otra.has("tramo"), "una obra fuera de la lista no abre por tramos")
	_check(semana_tramo > 0, "el tramo se abrió")
	var suma_metro := 0.0
	var suma_otra := 0.0
	# El orden de aplicación es: tramo del metro, y al final las dos obras (misma duración, terminan la misma semana).
	_check(aplicados.size() == 3, "tres aplicaciones: el tramo y el final de cada obra (%d)" % aplicados.size())
	if aplicados.size() == 3:
		suma_metro = float(aplicados[0][1]) + float(aplicados[1][1])
		suma_otra = float(aplicados[2][1])
		_check(is_equal_approx(suma_metro, 10.0), "lo prometido del metro suma lo mismo que sin tramos (%s)" % suma_metro)
		_check(is_equal_approx(suma_otra, 10.0), "la otra obra entrega todo al terminar (%s)" % suma_otra)
	_check(metro["fase"] == 5 and metro.has("tramo"), "la obra del metro termina y conserva el día de su tramo")

	# Partida guardada con el Metro a medias, después de su primer tramo: al continuarla no se paga de nuevo el tramo y el total es el mismo.
	var m2 := AyudaV2.gobierno(d, 20261225)
	m2.estado.indicadores["riesgo_ejecucion"] = 0.0
	var met2 := m2.obras.iniciar(m2.estado, "Línea guardada", 700, "metropolitana", "", [{"ind": "aprobacion", "delta": 10.0}], {"propuesta": String(tr["propuestas"][0])})
	var ap2: Array = []
	var k := 0
	while not met2.has("tramo") and k < 400:
		_avanzar(m2, ap2)
		k += 1
	var foto := Instantanea.leer(Instantanea.tomar(m2, "h", "s"))
	_check(not foto.is_empty(), "la instantánea con el Metro a medias se puede leer")
	var m3 := Instantanea.restaurar(d, m2.estado.semilla, foto)
	_check(m3 != null and m3.estado.obras_en_curso.size() == 1 and (m3.estado.obras_en_curso[0] as Dictionary).has("tramo"), "al cargarla, la obra sigue a medias con su tramo abierto")
	if m3 != null and not m3.estado.obras_en_curso.is_empty():
		k = 0
		while not m3.estado.obras_en_curso.is_empty() and k < 400:
			_avanzar(m3, ap2)
			k += 1
		var total := 0.0
		for a in ap2:
			total += float(a[1])
		_check(ap2.size() == 2 and is_equal_approx(total, 10.0), "tras cargar: un tramo y un final, y lo prometido suma 10 (%s)" % [ap2])
		m3.cerrar()
	# Guardado de antes de esta regla: obra pasada del umbral y sin tramo; abre su tramo una vez y el total es el mismo.
	var m4 := AyudaV2.gobierno(d, 20261226)
	m4.estado.indicadores["riesgo_ejecucion"] = 0.0
	var met4 := m4.obras.iniciar(m4.estado, "Línea antigua", 700, "metropolitana", "", [{"ind": "aprobacion", "delta": 10.0}], {"propuesta": String(tr["propuestas"][0])})
	met4["dias_avanzados"] = int(0.6 * float(met4["dias_totales"]))
	var ap4: Array = []
	k = 0
	while not m4.estado.obras_en_curso.is_empty() and k < 400:
		_avanzar(m4, ap4)
		k += 1
	var tot4 := 0.0
	for a in ap4:
		tot4 += float(a[1])
	_check(ap4.size() == 2 and is_equal_approx(tot4, 10.0), "obra antigua pasada del umbral: un tramo y un final, suma 10 (%s)" % [ap4])

	if _fallos == 0:
		print("PRUEBA DEL METRO POR TRAMOS SUPERADA")
	else:
		print("PRUEBA DEL METRO POR TRAMOS: %d fallos" % _fallos)
	quit(0 if _fallos == 0 else 1)
