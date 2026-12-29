extends SceneTree
## A quién le sirve la línea mientras se dibuja (semana del 29-dic, n.º 41): los puntos del mapa suman lo que dice el análisis, cambian con el
## tipo y con cada estación, y quedan junto a la línea.

const Cap := preload("res://tests/captura_lineas_libres.gd")
var _fallos := 0


func _check(c: bool, m: String) -> void:
	if not c:
		_fallos += 1
		print("FALLO GENTE LINEA: ", m)


func _init() -> void:
	_correr.call_deferred()


func _correr() -> void:
	var datos := Datos.cargar_todo()
	var resp: Array[Dictionary] = []
	for p in datos["ideologia"]["preguntas"]:
		resp.append(p["opciones"][1])
	var m := Partida.crear(datos, 7, GeneradorPartido.construir_partido("P", "P", "metropolitana", resp, datos["ideologia"]))
	m.estado.etapa = "gobierno"
	var l := m.mod.lineas
	var est := Cap.puntos(Cap.SEXTA)
	var antes := JSON.stringify([m.estado.indicadores, m.estado.entradas.size(), m.estado.extra])
	_check(GenteLinea.puntos(l, PackedVector2Array(), "metro")[0].is_empty(), "sin estaciones no hay puntos")
	var n := {}
	for modo in ["metro", "tranvia", "tren", "buses", "viaducto"]:
		var a := l.estudiar({"modo": modo, "est": est})
		var pts := GenteLinea.puntos(l, est, modo)
		var nuevos := pts[0].size() * GenteLinea.HABITANTES
		_check(absf(nuevos - float(a["hab_nuevos"])) < maxf(8000.0, 0.08 * float(a["hab_nuevos"])), "%s: %d puntos por %d personas sin otra cerca" % [modo, pts[0].size(), a["hab_nuevos"]])
		var todos := nuevos + pts[1].size() * GenteLinea.HABITANTES
		_check(absf(todos - float(a["hab"])) < maxf(8000.0, 0.08 * float(a["hab"])), "%s: %d puntos por %d personas en total" % [modo, todos / 1000.0, a["hab"]])
		var lejos := 0.0
		for g in pts:
			for p in g:
				var d := INF
				for e in est:
					d = minf(d, l.mapa().metros(p, e))
				lejos = maxf(lejos, d)
		_check(lejos < float(l.cfg()["modos"][modo]["radio_m"]) + 700.0, "%s: ningún punto queda lejos de una estación (%d m)" % [modo, lejos])
		n[modo] = pts[0].size() + pts[1].size()
	_check(int(n["buses"]) < int(n["tranvia"]) and int(n["tranvia"]) < int(n["metro"]) and int(n["metro"]) < int(n["tren"]), "a un tren se camina más que a un bus (%s)" % n)
	var otra_vez := GenteLinea.puntos(l, est, "metro")
	_check(GenteLinea.puntos(l, est, "metro") == otra_vez, "los puntos no bailan al repintar")
	var corta := GenteLinea.puntos(l, est.slice(0, 4), "metro")
	_check(corta[0].size() + corta[1].size() < int(n["metro"]), "quitar estaciones apaga puntos")
	var fija := {}
	for p in corta[0]:
		fija[p] = true
	var siguen := 0
	for p in GenteLinea.puntos(l, est, "metro")[0]:
		siguen += 1 if fija.has(p) else 0
	_check(siguen > corta[0].size() * 0.8, "y los demás no se mueven (%d de %d)" % [siguen, corta[0].size()])
	var sola := GenteLinea.en(l, est[4], "metro")
	_check(sola > 5000.0 and sola < 80000.0, "una estación dice cuánta gente tiene cerca (%d)" % sola)
	var a2 := l.estudiar({"modo": "metro", "est": est})
	_check(TextosLinea.globo(a2, 4, 5.0, sola).contains("personas cerca"), "y se lee junto al dedo")
	_check(JSON.stringify([m.estado.indicadores, m.estado.entradas.size(), m.estado.extra]) == antes, "mirar no cambia la partida")
	var t := Time.get_ticks_usec()
	for i in 20:
		GenteLinea.puntos(l, est, "metro")
	print("puntos: %.2f ms" % ((Time.get_ticks_usec() - t) / 20000.0))
	if _fallos == 0:
		print("GENTE LINEA OK")
	quit(0 if _fallos == 0 else 1)
