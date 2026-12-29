extends SceneTree
## Terremotos y repeticiones en las épocas (R1-épocas A-G1 y K #317, 29-dic-2026). Jugando 237 partidas, el evento genérico
## evt_terremoto («Terremoto en la zona centro», «Decretar estado de catástrofe y desplegar a las Fuerzas Armadas») salía en todas las
## épocas: 16 veces con Valdivia (1541), 13 con Prieto (1831), 12 con Bulnes (1841), porque en la Colonia y el siglo XIX el sorteo al
## azar es de tres eventos y cada uno vuelve apenas vence su descanso. Y Aguirre Cerda (1938) recibía el terremoto genérico de época
## (esc_g_terremoto) además del de Chillán. Comprueba, con el bot experto y dos semillas, el mandato completo:
## (1) evt_terremoto no sale en un gobierno que empieza antes de su «desde» (indice.json › escenario.eventos_genericos);
## (2) ningún evento al azar sale más de director_eventos › tope_veces_epoca veces en el gobierno;
## (3) un gobierno que trae su terremoto real no recibe esc_g_terremoto, y uno que no lo trae, sí;
## (4) una instantánea a mitad del gobierno guarda las veces: restaurada, sigue igual que la partida viva.

const GOBIERNOS := ["gob_valdivia_1541", "gob_prieto_1831", "gob_bulnes_1841"]
const SEMILLAS := [1, 2]
const TERREMOTO := "evt_terremoto"
const GENERICO := "esc_g_terremoto"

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


func _semana(m: MotorTurno, rng: RandomNumberGenerator, antes: Dictionary, cuenta: Dictionary, alea: Dictionary) -> void:
	## Juega una semana y suma cada evento al azar que ocurrió (lo ocurrido guarda la última semana de cada uno: cambia cuando vuelve).
	Bots.jugar_turno(m, "experto", rng)
	m.terminar_turno()
	var oc: Dictionary = m.estado.eventos_ocurridos
	for id in oc:
		if alea.has(String(id)) and (not antes.has(id) or antes[id] != oc[id]):
			cuenta[String(id)] = int(cuenta.get(String(id), 0)) + 1
	antes.clear()
	antes.merge(oc)


func _correr() -> void:
	var datos := Datos.cargar_todo()
	var alea := {}
	for ev in datos["eventos"]:
		if String(ev["tipo"]) == "aleatorio_semilla":
			alea[String(ev["id"])] = true
	var tope := int(datos["leyes"]["director_eventos"].get("tope_veces_epoca", 0))
	var desde := int(((Epoca.indice()["escenario"]["eventos_genericos"] as Dictionary).get("desde", {}) as Dictionary).get(TERREMOTO, 0))
	_check(tope > 0, "leyes.json › director_eventos.tope_veces_epoca existe y es positivo")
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
			while m.estado.etapa == "gobierno" and semanas < 2000:
				_semana(m, rng, antes, cuenta, alea)
				semanas += 1
			var peor := ""
			for id in cuenta:
				if peor == "" or int(cuenta[id]) > int(cuenta[peor]):
					peor = String(id)
			print("%s semilla %d: %d semanas; más repetido %s ×%d; evt_terremoto ×%d" % [gob, s, semanas, peor, int(cuenta.get(peor, 0)), int(cuenta.get(TERREMOTO, 0))])
			_check(semanas > 200, "%s semilla %d: se juega el mandato largo (%d semanas)" % [gob, s, semanas])
			if anio < desde:
				_check(not cuenta.has(TERREMOTO), "%s semilla %d: «Terremoto en la zona centro» sale %d veces antes de %d" % [gob, s, int(cuenta.get(TERREMOTO, 0)), desde])
			for id in cuenta:
				_check(int(cuenta[id]) <= tope, "%s semilla %d: %s sale %d veces (tope %d por gobierno)" % [gob, s, id, int(cuenta[id]), tope])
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
		_semana(m, rng, antes, cuenta, {})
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
