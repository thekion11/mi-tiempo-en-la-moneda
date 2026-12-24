extends SceneTree
## Guardia de la dificultad de la campaña (§R13, 23-dic-2026). La integración de las rondas 7 a 11 dejó la campaña regalada (normal,
## humano sin hacer campaña: 23 de 24 ganadas; fácil al azar sin hacer campaña: 19 de 24). Con 24 semillas fijas:
## - normal, bot humano que no hace campaña: gana entre el 50 y el 75 % (meta 55-70 %);
## - normal, bot humano con campaña activa (terreno seis semanas y dos spots): gana entre el 78 y el 96 % (meta 80-90 %);
## - fácil, bot al azar que no hace campaña: gana menos de la mitad.
## Los rangos dejan ±1 partida de holgura sobre la meta: con 24 semillas cada partida mueve 4 puntos. Cifras en
## leyes.json › campana_r9.dificultad_campana y campana.ruido_eleccion.

const N := 24
const SEMILLA0 := 900
var _fallos := 0


func _check(cond: bool, msg: String) -> void:
	if not cond:
		_fallos += 1
		print("FALLO DE BALANCE: ", msg)


func _campana(m: MotorTurno, datos: Dictionary, pol: String, rng: RandomNumberGenerator, activo: bool) -> bool:
	## Juega la campaña (y la segunda vuelta si toca) y devuelve si salió electo.
	Bots.jugar_previa(m)
	var nsem := int(datos["leyes"]["hemiciclo"]["semanas_campana"])
	for s in range(nsem):
		Bots.jugar_turno(m, pol, rng)
		if activo:
			var pobl: Array = m.regiones.catalogo.duplicate()
			pobl.sort_custom(func(x: Dictionary, y: Dictionary) -> bool: return float(m.regiones.pesos[x["id"]]) > float(m.regiones.pesos[y["id"]]))
			if s in [2, 5]:
				m.mod.campana.grabar_spot("calle", "contraste", "plan")
			if s < 6:
				m.mod.campana.terreno("puerta" if s % 2 == 0 else "acto", String(pobl[s % 3]["id"]))
		m.terminar_turno()
	var r := m.resolver_eleccion_presidencial()
	if bool(r["balotaje"]):
		m.iniciar_turno()
		for _s in range(int(datos["leyes"]["hemiciclo"]["semanas_balotaje"])):
			Bots.jugar_turno(m, pol, rng)
			m.terminar_turno()
		r = m.resolver_eleccion_presidencial()
	return bool(r["electo"])


func _ganadas(datos: Dictionary, dif: String, pol: String, activo: bool) -> int:
	var n := 0
	for i in range(N):
		var semilla := SEMILLA0 + i
		var rng := RandomNumberGenerator.new()
		rng.seed = semilla * 31 + 7
		var resp: Array[Dictionary] = []
		for p in datos["ideologia"]["preguntas"]:
			resp.append(p["opciones"][rng.randi_range(0, 2)])
		var partido := GeneradorPartido.construir_partido("Partido Prueba", "PRU", "metropolitana", resp, datos["ideologia"])
		partido["dificultad"] = dif
		var m := Partida.crear(datos, semilla, partido)
		if _campana(m, datos, pol, rng, activo):
			n += 1
		m.cerrar()
	return n


func _init() -> void:
	var datos := Datos.cargar_todo()
	var pasivo := _ganadas(datos, "normal", "humano", false)
	var activo := _ganadas(datos, "normal", "humano", true)
	var facil := _ganadas(datos, "facil", "azar", false)
	print("DIFICULTAD CAMPAÑA (de %d): normal humano pasivo %d, activo %d; fácil azar pasivo %d" % [N, pasivo, activo, facil])
	_check(pasivo >= 12 and pasivo <= 18, "normal, humano sin campaña: entre 12 y 18 de 24 (%d)" % pasivo)
	_check(activo >= 19 and activo <= 23, "normal, humano con campaña: entre 19 y 23 de 24 (%d)" % activo)
	_check(activo > pasivo, "hacer campaña debe ganar más que no hacerla")
	_check(facil < N / 2, "fácil, azar sin campaña: menos de la mitad (%d)" % facil)
	if _fallos == 0:
		print("DIFICULTAD CAMPAÑA OK")
	quit(0 if _fallos == 0 else 1)
