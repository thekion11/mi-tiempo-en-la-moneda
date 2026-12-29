extends SceneTree
## Semana 29-dic, punto 28: las noticias de «Después de La Moneda» (qué hizo el nuevo gobierno con lo tuyo) no se repiten en los 8
## trimestres de una misma etapa, y hay textos de sobra para eso aunque no hayas dejado leyes ni obras. Mismo resultado al pedirla otra vez.

var _fallos := 0


func _check(c: bool, msg: String) -> void:
	if not c:
		print("FALLO: ", msg)
		_fallos += 1


func _terminada(datos: Dictionary) -> MotorTurno:
	## Una partida corta (1 año de gobierno) jugada por un bot hasta el final del mandato (como test_expresidente).
	var resp: Array[Dictionary] = []
	for pr in datos["ideologia"]["preguntas"]:
		resp.append(pr["opciones"][1])
	var rng := RandomNumberGenerator.new()
	for sd in range(8100, 8130):
		rng.seed = sd
		var p := GeneradorPartido.construir_partido("Exp", "EXP", "metropolitana", resp, datos["ideologia"])
		p["duracion"] = "corta"
		var m := Partida.crear(datos, sd, p)
		for _s in range(int(datos["leyes"]["hemiciclo"]["semanas_campana"])):
			Bots.jugar_turno(m, "codicioso", rng)
			m.terminar_turno()
		if not Bots.elegir(m, datos, "codicioso", rng) or m.estado.etapa != "gobierno":
			continue
		var t := 0
		while m.estado.etapa == "gobierno" and t < 80:
			Bots.jugar_turno(m, "codicioso", rng)
			m.terminar_turno()
			t += 1
		if m.estado.etapa in ["fin_mandato", "crisis"]:
			return m
	return null


func _init() -> void:
	var datos := Datos.cargar_todo()
	var cfg: Dictionary = datos["leyes"]["expresidente"]
	var n := int(cfg["trimestres"])
	var nt: Dictionary = cfg["noticias"]
	_check((nt["cualquiera"] as Array).size() >= n, "hay al menos un texto «cualquiera» por trimestre (sin leyes ni obras tampoco se repite)")
	var total := 0
	var vistos := {}
	for k in nt:
		for x in nt[k]:
			total += 1
			_check(not vistos.has(x), "texto repetido en los datos: " + String(x))
			vistos[x] = true
	_check(total >= 15, "las noticias tienen los 9 textos de antes y al menos 6 más (hay %d)" % total)
	var m := _terminada(datos)
	_check(m != null, "un bot termina un gobierno corto")
	if m == null:
		quit(1)
		return
	var ex := m.mod.expres
	var textos := {}
	for t in range(n):
		var no := ex.noticia(t)
		var s := String(no.get("texto", ""))
		_check(s != "", "el trimestre %d trae noticia" % t)
		_check(not textos.has(s), "el trimestre %d repite la noticia del %s: %s" % [t, str(textos.get(s, "")), s])
		textos[s] = t
		_check(ex.noticia(t) == no, "pedir la noticia otra vez da la misma")
	print("noticias distintas en %d trimestres: %d" % [n, textos.size()])
	if _fallos == 0:
		print("OK test_expresidente_noticias")
	quit(1 if _fallos > 0 else 0)
