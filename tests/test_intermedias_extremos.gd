extends SceneTree
## Guardia de las intermedias (§R13, 23-dic-2026): el resultado no debe ser todo o nada. Con las rondas 7 a 11 juntas, 14 de 24
## partidas terminaban con 0-1 o 16 de 16 gobernadores (el experto sacaba 16 de 16 en 9 de 12). Ahora la aprobación de la región pesa
## con leyes.json › intermedias.pendiente_regional y el candidato local pesa más. Con 24 partidas (12 del bot humano y 12 del experto):
## a lo más 3 extremos, y gobernar mejor sigue rindiendo. Integración de las rondas 12 a 14: con la deuda que cuesta (§R12) el experto, que gasta
## hasta la deuda, ya no gobierna mejor que el humano a mitad de mandato (9,3 contra 9,8 gobernadores); se compara el bot «sistemas», el que
## mejor gobierna desde §R12 (11,9), contra el humano.

const N := 12
const N_COMPARA := 60  # sistemas contra humano: 12 semillas era ruido (cambiaba de signo al mover el azar); 60 seguidas, mismo umbral
const SEMILLA0 := 300
var _fallos := 0


func _check(cond: bool, msg: String) -> void:
	if not cond:
		_fallos += 1
		print("FALLO DE BALANCE: ", msg)


func _gobernadores(datos: Dictionary, pol: String, n: int = N, desde: int = 0) -> Array[int]:
	## Gobernadores del oficialismo (de 16) en las intermedias del primer gobierno, por partida que llega a votarlas.
	var res: Array[int] = []
	for i in range(desde, n):
		var semilla := SEMILLA0 + i
		var rng := RandomNumberGenerator.new()
		rng.seed = semilla * 31 + 7
		var resp: Array[Dictionary] = []
		for p in datos["ideologia"]["preguntas"]:
			resp.append(p["opciones"][rng.randi_range(0, 2)])
		var m := Partida.crear(datos, semilla, GeneradorPartido.construir_partido("Partido Prueba", "PRU", "metropolitana", resp, datos["ideologia"]))
		Bots.jugar_previa(m)
		for _s in range(int(datos["leyes"]["hemiciclo"]["semanas_campana"])):
			Bots.jugar_turno(m, pol, rng)
			m.terminar_turno()
		if Bots.elegir(m, datos, pol, rng):
			while m.estado.etapa == "gobierno":
				Bots.jugar_turno(m, pol, rng)
				m.terminar_turno()
				var it: Dictionary = m.estado.intermedias
				if not it.is_empty() and not bool(it.get("segunda_pendiente", true)):
					res.append(int(it["gobernadores_oficialismo"]))
					break
		m.cerrar()
	return res


func _media(a: Array[int]) -> float:
	var t := 0.0
	for x in a:
		t += float(x)
	return t / maxf(1.0, float(a.size()))


func _init() -> void:
	var datos := Datos.cargar_todo()
	var hum := _gobernadores(datos, "humano")
	var exp := _gobernadores(datos, "experto")
	var extremos := 0
	for x in hum + exp:
		if x <= 1 or x >= 16:
			extremos += 1
	print("INTERMEDIAS: humano %s (media %.1f), experto %s (media %.1f), extremos %d" % [str(hum), _media(hum), str(exp), _media(exp), extremos])
	_check(hum.size() + exp.size() >= 18, "al menos 18 de 24 partidas llegan a votar las intermedias (%d)" % (hum.size() + exp.size()))
	_check(extremos <= 3, "a lo más 3 partidas con 0-1 o 16 de 16 gobernadores (%d)" % extremos)
	var sis := _gobernadores(datos, "sistemas", N_COMPARA)
	var hum60: Array[int] = hum + _gobernadores(datos, "humano", N_COMPARA, N)  # las 12 primeras ya están jugadas
	print("INTERMEDIAS: sistemas media %.2f, humano media %.2f (%d semillas)" % [_media(sis), _media(hum60), N_COMPARA])
	_check(_media(sis) > _media(hum60), "gobernar mejor da más gobernadores (sistemas %.2f, humano %.2f, %d semillas)" % [_media(sis), _media(hum60), N_COMPARA])
	if _fallos == 0:
		print("INTERMEDIAS EXTREMOS OK")
	quit(0 if _fallos == 0 else 1)
