extends SceneTree
## Construcción libre de líneas (dueño, 27-dic-2026): se aprueban seis líneas y más, trazadas desde cero, sin tope; el análisis responde a lo
## que se traza; los límites reales frenan; una línea abierta se amplía; el guardado se reproduce idéntico, también si lo tocaron a mano.

var _fallos := 0
var _datos: Dictionary
var _partido: Dictionary


func _check(c: bool, m: String) -> void:
	if not c:
		_fallos += 1
		print("FALLO LINEAS LIBRES: ", m)


func _init() -> void:
	_datos = Datos.cargar_todo()
	var resp: Array[Dictionary] = []
	for p in _datos["ideologia"]["preguntas"]:
		resp.append(p["opciones"][1])
	_partido = GeneradorPartido.construir_partido("P", "P", "metropolitana", resp, _datos["ideologia"])
	_analisis()
	_limites()
	_seis_y_guardado()
	_fuera_de_etapa()
	if _fallos == 0:
		print("LINEAS LIBRES OK")
	quit(0 if _fallos == 0 else 1)


func _gobierno(semilla: int) -> MotorTurno:
	## Partida jugada con el bot hasta el gobierno: solo juego legítimo, para que el guardado se reproduzca.
	for s in range(semilla, semilla + 12):
		var m := Partida.crear(_datos, s, _partido)
		var rng := RandomNumberGenerator.new()
		rng.seed = s
		Bots.jugar_previa(m)
		for _i in range(int(_datos["leyes"]["hemiciclo"]["semanas_campana"])):
			Bots.jugar_turno(m, "codicioso", rng)
			m.terminar_turno()
		if Bots.elegir(m, _datos, "codicioso", rng):
			return m
	return null


func _suelto() -> MotorTurno:
	## Motor en el gobierno con recursos de sobra: para lo que no necesita guardado.
	var m := Partida.crear(_datos, 7, _partido)
	m.estado.etapa = "gobierno"
	_llenar(m)
	return m


func _llenar(m: MotorTurno) -> void:
	m.estado.pa_actual = 10
	m.estado.indicadores["fiscal"] = 95.0
	m.estado.indicadores["capital"] = 90.0


func _analisis() -> void:
	var m := _suelto()
	var l := m.mod.lineas
	var est := AyudaLineas.proponer(l, "metro", 7)
	var a := l.estudiar({"modo": "metro", "est": est})
	_check(float(a["km"]) > 4.0 and float(a["km"]) < 14.0, "7 estaciones a ~1 km dan entre 4 y 14 km (%.1f)" % a["km"])
	_check(float(a["hab_nuevos"]) > 20000.0 and float(a["hab_nuevos"]) <= float(a["hab"]), "sirve a gente nueva (%d de %d)" % [a["hab_nuevos"], a["hab"]])
	_check((a["combinaciones"] as Array).size() >= 1, "parte de una estación existente: combina")
	_check(float(a["nota"]) >= 1.0 and float(a["nota"]) <= 7.0 and not (a["obs"] as Array).is_empty(), "trae nota y recomendación")
	var b := l.estudiar({"modo": "buses", "est": est})
	var v := l.estudiar({"modo": "viaducto", "est": est})
	_check(float(b["costo"]) < float(v["costo"]) and float(v["costo"]) < float(a["costo"]), "buses < viaducto < bajo tierra")
	_check(int(v["expropiaciones"]) > int(a["expropiaciones"]) and float(v["riesgo"]) > float(a["riesgo"]), "el viaducto expropia más y arriesga más")
	var r := l.estudiar({"modo": "metro", "est": est, "ritmo": "rapido"})
	_check(float(r["plazo"]) < float(a["plazo"]) and float(r["costo"]) > float(a["costo"]), "más rápido, más caro")
	var l1 := PackedVector2Array([Vector2(.40, .385), Vector2(.44, .375), Vector2(.48, .365), Vector2(.52, .35), Vector2(.56, .33)])
	var copia := l.estudiar({"modo": "metro", "est": l1})
	_check(float(copia["superpuesta"]) > 0.35 and float(copia["hab_nuevos"]) < float(copia["hab"]) * 0.3, "una línea junto a la L1 se reconoce como repetida (%.2f)" % copia["superpuesta"])
	_check(float(copia["nota"]) < float(a["nota"]), "y su nota es peor")
	_check(l.estudiar({"modo": "metro", "est": PackedVector2Array([Vector2(.5, .5)])}).is_empty(), "una estación no es una línea")
	_repaso(m, est, float(a["nota"]))


func _repaso(m: MotorTurno, est: PackedVector2Array, nota: float) -> void:
	## Lo que encontró el repaso del 27-dic: calcar una línea, trocear, devolverse y prometer plazos que no se cumplen.
	var l := m.mod.lineas
	for lid in ["L1", "L4"]:
		var ps: Array = []
		for e in l.mapa().geo["red"]["estaciones"]:
			if (e["l"] as Array).has(lid):
				ps.append(Vector2(e["p"][0], e["p"][1]))
		ps.sort_custom(func(x: Vector2, y: Vector2) -> bool: return x.x < y.x if lid == "L1" else x.y < y.y)
		var v := l.verificar({"modo": "metro", "est": PackedVector2Array(ps)})
		_check(v["razon"] == "linea_repetida" and float(v["estudio"]["nota"]) < 3.0, "calcar la %s no se aprueba ni es buena (%s, %s)" % [lid, v["razon"], v["estudio"].get("nota")])
	_check(l.verificar({"modo": "buses", "est": PackedVector2Array([Vector2(.5, .5), Vector2(.513, .5), Vector2(.526, .5)])})["razon"] == "linea_corta", "un corredor de 700 m no es una línea")
	var zig := est.duplicate()
	zig[2] = est[4]
	zig[4] = est[2]
	var z := l.estudiar({"modo": "metro", "est": zig})
	_check((z["obs"] as Array).any(func(o: Dictionary) -> bool: return o["clave"] == "vuelta") and float(z["nota"]) < nota - 1.0, "devolverse se avisa y baja la nota (%.1f)" % z["nota"])
	for modo in ["tranvia", "buses", "viaducto"]:
		var rectos := 0
		var tramos := 0
		for salto in range(0, 40, 5):
			var a := l.estudiar({"modo": modo, "est": AyudaLineas.proponer(l, modo, 7, salto)})
			rectos += int(a["rectos"])
			tramos += int(a["n"]) - 1
		_check(rectos * 3 < tramos, "%s va por calles (%d de %d tramos cortan derecho)" % [modo, rectos, tramos])
	for ln in l.propias() + [{}]:
		_check(ln.is_empty() or float(ln["km"]) > 0.0, "las propias traen su largo")
	var v2 := l.verificar({"modo": "tranvia", "est": AyudaLineas.proponer(l, "tranvia", 7)})
	var dice := int(TextosLinea.obra(m, v2["estudio"])["semanas"])
	_check(bool(l.aprobar(v2["plan"])["ok"]), "se aprueba para medir su plazo")
	var suma := 0
	var riesgo := float(m.estado.indicadores["riesgo_ejecucion"])
	for k in range(20):  # la misma obra con 20 suertes distintas: el promedio es lo que se prometió. El riesgo baja cada semana, como en MotorTurno
		m.estado.indicadores["riesgo_ejecucion"] = riesgo
		var o: Dictionary = m.estado.obras_en_curso[m.estado.obras_en_curso.size() - 1].duplicate()
		var rng := RandomNumberGenerator.new()
		rng.seed = k
		while int(o["dias_avanzados"]) < int(o["dias_totales"]):
			suma += 1
			if rng.randf() >= ObrasVista.prob_semana(m, o):
				o["dias_avanzados"] = int(o["dias_avanzados"]) + roundi(7.0 * float(m.obras.leyes["obras"]["ritmo"]))
			m.estado.indicadores["riesgo_ejecucion"] = maxf(0.0, float(m.estado.indicadores["riesgo_ejecucion"]) - float(m.catalogo_leyes["dinamica"]["riesgo_regen_semanal"]))
	m.estado.indicadores["riesgo_ejecucion"] = riesgo
	_check(absf(suma / 20.0 - dice) <= 0.06 * dice, "el plazo prometido es el que se cumple (%d semanas; en promedio %.1f)" % [dice, suma / 20.0])
	var chicas := EstadoSimulacion.new()
	chicas.lineas_jugador.append({"id": "P1", "libre": true})
	for k in range(7):
		chicas.obras_terminadas.append({"cuenta": 0.3})
	chicas.obras_terminadas.append({"nombre": "otra"})
	_check(LineasLibres.obras_menores(chicas, 0) == 5, "siete corredores chicos valen por dos obras")
	var cerro := PackedVector2Array([Vector2(.655, .262), Vector2(.625, .235), Vector2(.60, .21), Vector2(.57, .185), Vector2(.54, .16)])
	_check(l.verificar({"modo": "buses", "est": cerro})["razon"] == "linea_cerro", "los buses no pasan por arriba del San Cristóbal (%s)" % l.verificar({"modo": "buses", "est": cerro}))
	_check(l.verificar({"modo": "metro", "est": cerro})["razon"] != "linea_cerro", "el metro sí, por debajo")
	var avenida := PackedVector2Array()
	for q in [Vector2(.5487, .285), Vector2(.545, .25), Vector2(.54, .21), Vector2(.535, .17), Vector2(.53, .13)]:
		avenida.append(LineasLibres.ajustar(CallesCerca.punto(q)))  # como en la pantalla: cada toque cae en la calle más cercana
	var recoleta := l.verificar({"modo": "buses", "est": avenida})
	_check(recoleta["razon"] != "linea_cerro", "por una avenida al pie del cerro sí se puede (%s)" % recoleta["razon"])
	var cumbre := PackedVector2Array([Vector2(.5896, .2934), Vector2(.601, .2124), Vector2(.5828, .113)])
	_check(l.verificar({"modo": "buses", "est": cumbre})["razon"] == "linea_cerro", "una estación arriba del cerro no abre el paso")
	var mitad := l.verificar({"modo": "buses", "est": PackedVector2Array([Vector2(.5594, .1574), Vector2(.5756, .1915), Vector2(.5864, .2306)])})
	_check(mitad["razon"] == "linea_cerro" and int(mitad["i"]) >= 0, "no se deja una estación en el cerro para seguir después con una ampliación (%s)" % mitad["razon"])
	var chicas_calles := PackedVector2Array([Vector2(.8796, .7211), Vector2(.8947, .7082), Vector2(.9126, .7043), Vector2(.9407, .7014), Vector2(.9691, .7059)])
	_check(l.verificar({"modo": "buses", "est": chicas_calles})["razon"] != "linea_cerro", "por una calle chica que sube la ladera sí se puede")
	var an := l.mapa()
	for k in range(12):  # probar otras variantes antes no cambia el recorrido: al rehacer la partida sale la misma línea
		var va: String = ["metro", "viaducto", "tranvia", "tren", "buses", "buses"][k % 6]
		var base := AyudaLineas.proponer(l, va, 6, k * 5)
		an._tramos.clear()
		var limpio: Dictionary = an.recorrido(base, va)
		for j in range(1, base.size() - 1):
			for d in [Vector2(.01, .012), Vector2(-.012, .008), Vector2(.008, -.014)]:
				var otra := base.duplicate()
				otra[j] = LineasLibres.ajustar(base[j] + d)
				an.recorrido(otra, va)
		_check(an.recorrido(base, va)["pts"] == limpio["pts"], "%s: el recorrido depende de lo que se probó antes" % va)
	for k in range(6):  # el dibujo pasa por cada estación
		var modo: String = ["metro", "viaducto", "tranvia", "tren", "buses", "tren"][k]
		var a := l.estudiar({"modo": modo, "est": AyudaLineas.proponer(l, modo, 8, k * 9)})
		var ps: PackedVector2Array = a["est"]
		var esc := Transform2D(Vector2(l.mapa().esc.x, 0.0), Vector2(0.0, l.mapa().esc.y), Vector2.ZERO)
		var curva := UrbanoTrazo.redondear(esc * (a["pts"] as PackedVector2Array), 300.0, 5, esc * ps)
		var peor := 0.0
		for q in esc * ps:
			peor = maxf(peor, UrbanoTrazo.mas_cercano(q, curva).distance_to(q))
		_check(peor < 32.0, "%s: el recorrido dibujado pasa por sus estaciones (la peor, a %.0f m)" % [modo, peor])


func _limites() -> void:
	var m := _suelto()
	var l := m.mod.lineas
	var est := AyudaLineas.proponer(l, "metro", 7)
	var plan := {"modo": "metro", "est": est}
	_check(bool(l.verificar(plan)["ok"]), "con recursos se puede aprobar")
	m.estado.indicadores["fiscal"] = 0.5
	_check(l.verificar(plan)["razon"] == "fiscal_insuficiente", "sin caja no")
	_check(l.verificar(plan).has("estudio"), "y el análisis igual se ve")
	_llenar(m)
	m.estado.pa_actual = 1
	_check(l.verificar(plan)["razon"] == "linea_sin_movimientos", "sin movimientos no")
	_llenar(m)
	m.estado.indicadores["capital"] = 0.0
	_check(l.verificar(plan)["razon"] == "linea_sin_capital", "sin capital no")
	_llenar(m)
	_check(l.verificar({"modo": "metro", "est": PackedVector2Array([Vector2(.5, .5), Vector2(.501, .5), Vector2(.55, .5)])})["razon"] == "linea_estaciones_juntas", "dos estaciones juntas no")
	_check(l.verificar({"modo": "nave", "est": est})["razon"] == "linea_invalida", "un modo que no existe no")
	_check(l.verificar({"modo": "metro", "est": est, "linea": "P9"})["razon"] == "linea_invalida", "ampliar una línea que no existe no")
	var primero := l.estudiar(plan)
	for k in range(4):
		_llenar(m)
		_check(bool(l.aprobar({"modo": "buses", "est": AyudaLineas.proponer(l, "buses", 5, k * 3)})["ok"]), "línea %d aprobada" % (k + 1))
	var quinto := l.estudiar(plan)
	_check(float(quinto["costo"]) > float(primero["costo"]) and float(quinto["plazo"]) > float(primero["plazo"]), "con muchas obras a la vez cuesta y tarda más")
	_check(float(quinto["aprobacion"]) < float(primero["aprobacion"]), "cada línea nueva del periodo entusiasma menos")
	_check(l.verificar({"modo": "buses", "est": est, "linea": "P1"})["razon"] == "linea_no_ampliable", "una línea en obras aún no se amplía")


func _semanas(m: MotorTurno, n: int, rng: RandomNumberGenerator, construye: bool) -> void:
	for _i in range(n):
		if m.estado.etapa != "gobierno" or m.estado.eleccion_pendiente(int(_datos["leyes"]["hemiciclo"]["semanas_campana"])):
			return
		if construye and m.mod.lineas.en_obras() < 8:
			AyudaLineas.construir(m, 3.0)
		Bots.jugar_turno(m, "codicioso", rng)
		m.terminar_turno()


func _seis_y_guardado() -> void:
	var m := _gobierno(1)
	_check(m != null, "alguna semilla llega al gobierno")
	if m == null:
		return
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	_semanas(m, 45, rng, true)
	var libres := m.estado.lineas_jugador.filter(func(x: Dictionary) -> bool: return x.has("libre"))
	_check(libres.size() >= 6, "un gobierno aprueba seis líneas o más trazadas desde cero (%d)" % libres.size())
	var ids := {}
	for x in m.estado.lineas_jugador:
		ids[x["id"]] = true
	_check(ids.size() == m.estado.lineas_jugador.size(), "cada línea tiene su propio id")
	var l := m.mod.lineas
	for _i in range(130):
		if l.ampliables().is_empty():
			_semanas(m, 1, rng, false)
	var abiertas := l.ampliables()
	_check(not abiertas.is_empty(), "alguna línea abrió en ese tiempo")
	_check(abiertas.size() < m.estado.lineas_jugador.size() or l.en_obras() == 0, "abre la línea de cada obra, no todas las del mismo modo")
	var amplio := ""
	for ln in abiertas:
		for n in [3, 2, 1]:
			if amplio == "":
				var antes: int = (ln["estaciones"] as Array).size()
				var r := l.aprobar(AyudaLineas.ampliar(l, String(ln["id"]), n), {"estaciones": ["Nueva {punta} 100%"]})
				if bool(r["ok"]):
					amplio = String(ln["id"])
					_check((l.linea(amplio)["estaciones"] as Array).size() == antes, "hasta abrir, la ampliación no suma estaciones")
					_ampliada(m, rng, amplio, antes, n)
	_check(amplio != "", "se pudo ampliar una línea abierta")
	_reproduce(m)


func _ampliada(m: MotorTurno, rng: RandomNumberGenerator, id: String, antes: int, n: int) -> void:
	for _i in range(60):
		if (m.mod.lineas.linea(id).get("ampliaciones", []) as Array).is_empty():
			break
		_semanas(m, 1, rng, false)
	var ln := m.mod.lineas.linea(id)
	if (ln.get("ampliaciones", []) as Array).is_empty():
		_check((ln["estaciones"] as Array).size() == antes + n and (ln["nombres_estaciones"] as Array).size() == antes + n, "al abrir, la línea tiene sus estaciones nuevas y sus nombres")
		_check(String(ln["estado"]) == "operativa", "y sigue operativa")


func _reproduce(m: MotorTurno) -> void:
	var g: Dictionary = JSON.parse_string(JSON.stringify(m.estado.exportar_guardado(Datos.huella(_datos))))
	var rep := Partida.reproducir(_datos, g)
	_check(rep != null and rep.estado.calcular_huella() == m.estado.calcular_huella(), "el guardado con líneas libres se reproduce idéntico")
	_check(rep != null and JSON.stringify(rep.estado.lineas_jugador) == JSON.stringify(m.estado.lineas_jugador), "y las líneas quedan iguales")
	for malo in ["", "{", "[]", "{\"m\":\"metro\"}", "{\"m\":\"metro\",\"r\":\"normal\",\"e\":[1,\"x\",3,4]}", "{\"m\":5,\"r\":[],\"e\":[1e30,-4,0,0,9,9]}"]:
		var antes := rep.estado.lineas_jugador.size()
		rep.mod.lineas.reproducir({"accion": "aprobar", "a": malo, "b": "{{"})
		_check(rep.estado.lineas_jugador.size() == antes, "una entrada tocada a mano no crea una línea (%s)" % malo)


func _fuera_de_etapa() -> void:
	var m := Partida.crear(_datos, 7, _partido)
	_check(m.mod.lineas.verificar({"modo": "metro", "est": PackedVector2Array([Vector2(.3, .3), Vector2(.4, .4)])})["razon"] == "linea_no_disponible", "en campaña no se construye")
