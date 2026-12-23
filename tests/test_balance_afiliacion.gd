extends SceneTree
## Guardia del balance entre afiliaciones (§EE, dueño 8-dic-2026: «2 b»). Bots Monte Carlo en campaña: fundar, independiente
## y entrar a un partido quedan parejos en cada dificultad, con la independiente un poco más difícil. Rangos anchos (n = 60, §R11).

const N := 60  # §R11: con 30 semillas el resultado dependía del orden del azar (30 → 60)
var _fallos := 0


func _check(cond: bool, msg: String) -> void:
	if not cond:
		_fallos += 1
		print("FALLO DE BALANCE: ", msg)


func _electos(datos: Dictionary, pol: String, dif: String, afi: String) -> float:
	var cfg: Dictionary = datos["leyes"]["afiliacion"]
	var ganadas := 0
	for i in range(N):
		var semilla := 40000 + i
		var rng := RandomNumberGenerator.new()
		rng.seed = semilla * 31 + 7
		var resp: Array[Dictionary] = []
		for p in datos["ideologia"]["preguntas"]:
			resp.append(p["opciones"][rng.randi_range(0, 2)])
		var base: Dictionary = datos["coalicion"][i % datos["coalicion"].size()]
		var ex := afi == "existente"
		var partido := GeneradorPartido.construir_partido_afiliado(afi, base if ex else {}, String(base["nombre"]) if ex else "Mi Partido", String(base["sigla"]) if ex else "MPA", "metropolitana", resp.slice(0, 3) if ex else resp, datos["ideologia"], cfg)
		partido["dificultad"] = dif
		var m := Partida.crear(datos, semilla, partido)
		for _s in range(int(datos["leyes"]["hemiciclo"]["semanas_campana"])):
			Bots.jugar_turno(m, pol, rng)
			m.terminar_turno()
		if Bots.elegir(m, datos, pol, rng):
			ganadas += 1
		m.cerrar()
	return float(ganadas) / N


func _init() -> void:
	var datos := Datos.cargar_todo()
	for pol in ["humano", "codicioso"]:
		for dif in ["normal", "dificil"]:
			var p := _electos(datos, pol, dif, "propio")
			var ind := _electos(datos, pol, dif, "independiente")
			var ex := _electos(datos, pol, dif, "existente")
			print("AFI %s %s: propio=%.2f independiente=%.2f existente=%.2f" % [pol, dif, p, ind, ex])
			_check(absf(p - ex) <= 0.20, "%s %s: fundar y entrar a un partido deben quedar parejos" % [pol, dif])
			_check(ind <= p + 0.04 and ind <= ex + 0.04, "%s %s: la independiente no debe ser la más fácil" % [pol, dif])
			_check(ind >= minf(p, ex) - 0.20, "%s %s: la independiente es un poco más difícil, no imposible" % [pol, dif])
	if _fallos == 0:
		print("BALANCE AFILIACION OK")
	quit(0 if _fallos == 0 else 1)
