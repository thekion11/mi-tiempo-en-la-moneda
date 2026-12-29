extends SceneTree
## Terremotos y repeticiones en las épocas (R1-épocas A-G1 y K #317, 29-dic-2026). Jugando 237 partidas, el evento genérico
## evt_terremoto («Terremoto en la zona centro», «Decretar estado de catástrofe y desplegar a las Fuerzas Armadas») salía en todas las
## épocas: 16 veces con Valdivia (1541), 13 con Prieto (1831), 12 con Bulnes (1841), porque en la Colonia y el siglo XIX el sorteo al
## azar es de tres eventos y cada uno vuelve apenas vence su descanso. Y Aguirre Cerda (1938) recibía el terremoto genérico de época
## (esc_g_terremoto) además del de Chillán. Comprueba, con el bot experto y dos semillas, el mandato completo:
## (1) evt_terremoto no sale en un gobierno que empieza antes de su «desde» (indice.json › escenario.eventos_genericos);
## (2) ningún evento al azar sale más veces que su tope, que crece con el largo del gobierno: tope_veces_epoca más tope_veces_epoca por
##     cada semanas_tope_veces_epoca semanas, más una si ya pasaron semanas_sin_azar_epoca sin ninguno (sim/director_eventos.gd › _tope).
##     Con Valdivia (655 semanas) da 13 como máximo: ya no 16;
## (2b) el tope no deja al gobierno sin eventos al azar: el tramo más largo sin ninguno (y sin ningún evento) no pasa de TRAMO_MAX
##     semanas. Un tope fijo de 3 por gobierno dejaba a Valdivia 530 a 560 semanas sin evento al azar y 120 sin ninguno, a Prieto 410 a
##     430 y a Bulnes 375 a 380;
## (3) un gobierno que trae su terremoto real no recibe esc_g_terremoto, y uno que no lo trae, sí;
## (4) una instantánea a mitad del gobierno guarda las veces: restaurada, sigue igual que la partida viva.

const GOBIERNOS := ["gob_valdivia_1541", "gob_prieto_1831", "gob_bulnes_1841"]
const SEMILLAS := [1, 2]
const TERREMOTO := "evt_terremoto"
const GENERICO := "esc_g_terremoto"
## Semanas seguidas sin evento al azar que se aceptan en un gobierno largo de época. En main, sin tope, el tramo más largo era de 36 a 42
## semanas con Valdivia, 34 a 39 con Prieto y 22 a 33 con Bulnes (el revisor midió 30 a 48 en sus partidas): un año (52) deja ese margen
## y queda muy lejos de los 375 a 560 del tope fijo. Con el tope que crece y la vez de más tras semanas_sin_azar_epoca (30) da 30 a 42.
const TRAMO_MAX := 52

var fallos := 0


func _init() -> void:
	_correr.call_deferred()


func _check(cond: bool, msg: String) -> void:
	if not cond:
		fallos += 1
		print("FALLO: ", msg)


func _partida(datos: Dictionary, gob: String, s: int) -> MotorTurno:
	var respuestas: Array[Dictionary] = []
	for p in datos["ideologia"]["preguntas"]:
		respuestas.append(p["opciones"][1])
	var partido := GeneradorPartido.construir_partido("Partido Prueba", "PRU", "metropolitana", respuestas, datos["ideologia"])
	partido["previa"] = true
	partido["semana_partido"] = true
	partido["escenario"] = Epoca.a_escenario(datos, Epoca.epoca_de(gob), gob)
	var m := Partida.crear(datos, s, partido)
	m.elegir_gabinete(m.estado.gabinete.duplicate())
	return m


func _semana(m: MotorTurno, rng: RandomNumberGenerator, antes: Dictionary, cuenta: Dictionary, alea: Dictionary) -> int:
	## Juega una semana y suma cada evento al azar que ocurrió (lo ocurrido guarda la última semana de cada uno: cambia cuando vuelve).
	## Devuelve 2 si hubo algún evento al azar, 1 si hubo solo otros eventos y 0 si no hubo ninguno.
	Bots.jugar_turno(m, "experto", rng)
	m.terminar_turno()
	var oc: Dictionary = m.estado.eventos_ocurridos
	var hubo := 0
	for id in oc:
		if not antes.has(id) or antes[id] != oc[id]:
			hubo = maxi(hubo, 1)
			if alea.has(String(id)):
				hubo = 2
				cuenta[String(id)] = int(cuenta.get(String(id), 0)) + 1
	antes.clear()
	antes.merge(oc)
	return hubo


func _tope_final(cfg: Dictionary, semanas: int) -> int:
	## Lo más que puede llegar a salir un evento al azar en un gobierno de época de `semanas` semanas (sim/director_eventos.gd › _tope).
	var base := int(cfg["tope_veces_epoca"])
	return base + base * maxi(0, semanas - 1) / int(cfg["semanas_tope_veces_epoca"]) + 1


func _correr() -> void:
	var datos := Datos.cargar_todo()
	var alea := {}
	for ev in datos["eventos"]:
		if String(ev["tipo"]) == "aleatorio_semilla":
			alea[String(ev["id"])] = true
	var cfg: Dictionary = datos["leyes"]["director_eventos"]
	var desde := int(((Epoca.indice()["escenario"]["eventos_genericos"] as Dictionary).get("desde", {}) as Dictionary).get(TERREMOTO, 0))
	_check(int(cfg.get("tope_veces_epoca", 0)) > 0 and int(cfg.get("semanas_tope_veces_epoca", 0)) > 0 and int(cfg.get("semanas_sin_azar_epoca", 0)) > 0,
			"leyes.json › director_eventos trae tope_veces_epoca, semanas_tope_veces_epoca y semanas_sin_azar_epoca positivos")
	_check(_tope_final(cfg, 1) == int(cfg["tope_veces_epoca"]) + 1, "al empezar el gobierno el tope es tope_veces_epoca (+1 tras un silencio)")
	_check(desde > 1541, "evt_terremoto tiene «desde» en la clasificación de eventos genéricos (hay %d)" % desde)
	for gob in GOBIERNOS:
		var anio := int(String(Epoca.gobierno(Epoca.epoca_de(gob), gob)["desde"]).left(4))
		for s in SEMILLAS:
			var m := _partida(datos, gob, s)
			var rng := RandomNumberGenerator.new()
			rng.seed = s
			var antes := {}
			var cuenta := {}
			var semanas := 0
			var ult_azar := 0
			var ult_algo := 0
			var tramo_azar := 0
			var tramo_algo := 0
			while m.estado.etapa == "gobierno" and semanas < 2000:
				var hubo := _semana(m, rng, antes, cuenta, alea)
				semanas += 1
				if hubo == 2:
					tramo_azar = maxi(tramo_azar, semanas - ult_azar)
					ult_azar = semanas
				if hubo > 0:
					tramo_algo = maxi(tramo_algo, semanas - ult_algo)
					ult_algo = semanas
			tramo_azar = maxi(tramo_azar, semanas - ult_azar)
			tramo_algo = maxi(tramo_algo, semanas - ult_algo)
			var tope := _tope_final(cfg, semanas)
			var peor := ""
			for id in cuenta:
				if peor == "" or int(cuenta[id]) > int(cuenta[peor]):
					peor = String(id)
			var total := 0
			for id in cuenta:
				total += int(cuenta[id])
			print("%s semilla %d: %d semanas; %d al azar; más repetido %s ×%d (tope %d); evt_terremoto ×%d; sin evento al azar %d semanas, sin ninguno %d" % [
					gob, s, semanas, total, peor, int(cuenta.get(peor, 0)), tope, int(cuenta.get(TERREMOTO, 0)), tramo_azar, tramo_algo])
			_check(tramo_azar <= TRAMO_MAX, "%s semilla %d: %d semanas seguidas sin evento al azar (máximo %d)" % [gob, s, tramo_azar, TRAMO_MAX])
			_check(tramo_algo <= TRAMO_MAX, "%s semilla %d: %d semanas seguidas sin ningún evento (máximo %d)" % [gob, s, tramo_algo, TRAMO_MAX])
			if gob == "gob_valdivia_1541":
				_check(tope < 16, "Valdivia (%d semanas): un evento al azar puede salir a lo más %d veces, menos que las 16 de antes" % [semanas, tope])
			_check(semanas > 200, "%s semilla %d: se juega el mandato largo (%d semanas)" % [gob, s, semanas])
			if anio < desde:
				_check(not cuenta.has(TERREMOTO), "%s semilla %d: «Terremoto en la zona centro» sale %d veces antes de %d" % [gob, s, int(cuenta.get(TERREMOTO, 0)), desde])
			for id in cuenta:
				_check(int(cuenta[id]) <= tope, "%s semilla %d: %s sale %d veces (tope %d en este gobierno)" % [gob, s, id, int(cuenta[id]), tope])
			LiberarMotor.liberar(m)
	_terremoto_propio(datos)
	_instantanea(datos)
	print("test_terremotos_epoca: ", "OK" if fallos == 0 else "%d fallos" % fallos)
	quit(0 if fallos == 0 else 1)


func _ids(esc: Dictionary) -> Array:
	return (esc.get("eventos", []) as Array).map(func(e: Dictionary) -> String: return String(e["id"]))


func _terremoto_propio(datos: Dictionary) -> void:
	## Aguirre Cerda (Chillán 1939) y Jorge Alessandri (Valdivia 1960) traen su terremoto: sin el genérico. Pedro Montt (1906-1910), no.
	var aguirre := _ids(Epoca.a_escenario(datos, Epoca.epoca_de("gob_aguirre_cerda_1938"), "gob_aguirre_cerda_1938"))
	_check(aguirre.has("esc_ev_1939_terremoto_chillan"), "Aguirre Cerda trae el Terremoto de Chillán")
	_check(not aguirre.has(GENERICO), "Aguirre Cerda no recibe además el terremoto genérico de época (%s)" % GENERICO)
	var alessandri := _ids(Epoca.a_escenario(datos, Epoca.epoca_de("gob_alessandri_rodriguez_1958"), "gob_alessandri_rodriguez_1958"))
	_check(not alessandri.has(GENERICO), "Jorge Alessandri (terremoto de 1960) no recibe el terremoto genérico")
	var montt := _ids(Epoca.a_escenario(datos, Epoca.epoca_de("gob_pedro_montt_1906"), "gob_pedro_montt_1906"))
	_check(montt.has(GENERICO), "Pedro Montt, sin terremoto propio, sí recibe el terremoto genérico de época")
	var allende: Dictionary = Epoca.a_escenario(datos, Epoca.epoca_de("gob_allende_1970"), "gob_allende_1970")
	_check(not _ids(allende).has(GENERICO) and not (allende.get("quitar_eventos", []) as Array).has(TERREMOTO),
			"desde 1965 el terremoto es el del juego (evt_terremoto), no el genérico de época: no van los dos")


func _instantanea(datos: Dictionary) -> void:
	## Las veces de cada evento viajan en la instantánea (DirectorEventos.exportar_memoria): restaurada a mitad de Valdivia, sigue igual.
	var m := _partida(datos, "gob_valdivia_1541", 1)
	var rng := RandomNumberGenerator.new()
	rng.seed = 1
	var antes := {}
	var cuenta := {}
	for _w in range(320):
		var _h := _semana(m, rng, antes, cuenta, {})
	var mem := m.eventos.director.exportar_memoria()
	_check(mem.get("veces") is Dictionary and not (mem["veces"] as Dictionary).is_empty(), "la memoria del director lleva las veces en una época")
	var rest := Instantanea.restaurar(datos, int(m.estado.semilla), Instantanea.leer(Instantanea.tomar(m, "h", "s")))
	var r1 := RandomNumberGenerator.new()
	var r2 := RandomNumberGenerator.new()
	r1.seed = 7
	r2.seed = 7
	for _w in range(300):
		if m.estado.etapa != "gobierno":
			break
		Bots.jugar_turno(m, "experto", r1)
		m.terminar_turno()
		Bots.jugar_turno(rest, "experto", r2)
		rest.terminar_turno()
	_check(m.estado.calcular_huella() == rest.estado.calcular_huella(), "Valdivia restaurada de una instantánea sigue igual que la partida viva")
	LiberarMotor.liberar(m)
	LiberarMotor.liberar(rest)
