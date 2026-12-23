extends SceneTree
## Contenido escrito que sí sale (R1-contenido, 22-dic-2026; base: tests/analisis_contenido_muerto.gd). En 3 mandatos completos del bot
## «humano» (dificultad normal), cada familia de eventos aleatorios de gobierno que antes casi no salía (ministerio, medios, vecino,
## comisión) debe salir al menos una vez por mandato en promedio, y lo mismo los eventos que abren una cadena (sin contar los programados)
## y la familia «cadena». Antes del cupo propio de la reserva (data/leyes.json › director_eventos › cupo_compartido › reserva) salían
## ministerio 0,4, cadena 1,2, medios 0,6 y vecino 0,8 por mandato. También comprueba que sin la reserva se vuelve a lo de antes (la
## prueba mide algo) y que la reserva respeta su ritmo (nunca dos eventos de reserva a menos de cada_semanas). La reserva es una fuente
## más del cupo compartido y no suma eventos (tests/test_ritmo.gd y tests/test_regiones_voz.gd siguen midiendo el total y las voces).

const FAMILIAS := ["ministerio", "medios", "vecino", "comision", "cadena"]
const PARTIDAS := 3

var _fallos := 0


func _check(c: bool, msg: String) -> void:
	if not c:
		print("FALLO: ", msg)
		_fallos += 1


func _mandato(datos: Dictionary, semilla: int) -> Dictionary:
	## {familia: eventos distintos vistos en gobierno, "raiz": eventos aleatorios distintos que abren una cadena, "brecha": menor distancia entre reservas}
	var rng := RandomNumberGenerator.new()
	rng.seed = semilla
	var resp: Array[Dictionary] = []
	for p in datos["ideologia"]["preguntas"]:
		resp.append(p["opciones"][rng.randi_range(0, 2)])
	var partido := GeneradorPartido.construir_partido("Vivo", "VIV", "metropolitana", resp, datos["ideologia"])
	partido["dificultad"] = "normal"
	var m := Partida.crear(datos, semilla, partido)
	var est := m.estado
	var por_id := {}
	for e in datos["eventos"]:
		por_id[String(e["id"])] = e
	var vistos := {}
	var brecha := 1000
	var ult_r := -1
	var guard := 0
	Bots.jugar_previa(m)
	while guard < 400:
		guard += 1
		if est.etapa == "gobierno":
			for ev in m.ultimos_eventos:
				vistos[String(ev.get("id", ""))] = true
			var r: Dictionary = est.extra.get("ritmo", {})
			if r.has("r") and int(r["r"]) != ult_r:
				if ult_r >= 0:
					brecha = mini(brecha, int(r["r"]) - ult_r)
				ult_r = int(r["r"])
		if est.etapa == "campana" and est.eleccion_pendiente(int(datos["leyes"]["hemiciclo"]["semanas_campana"])):
			if not Bots.elegir(m, datos, "humano", rng):
				break
			continue
		if not MotorTurno.ETAPAS_JUEGO.has(est.etapa):
			break
		Bots.jugar_turno(m, "humano", rng)
		m.terminar_turno()
	var res := {"raiz": 0, "brecha": brecha}
	for f in FAMILIAS:
		res[f] = 0
	for id in vistos:
		var e: Dictionary = por_id.get(id, {})
		if e.is_empty():
			continue
		var fam := String(e.get("familia", ""))
		if res.has(fam):
			res[fam] = int(res[fam]) + 1
		if e["tipo"] == "aleatorio_semilla" and DirectorEventos.abre_cadena(e):
			res["raiz"] = int(res["raiz"]) + 1
	return res


func _medir(datos: Dictionary) -> Dictionary:
	var suma := {"raiz": 0.0, "brecha": 1000}
	for f in FAMILIAS:
		suma[f] = 0.0
	for i in range(PARTIDAS):
		var r := _mandato(datos, 7300 + i * 13)
		for k in r:
			if k == "brecha":
				suma[k] = mini(int(suma[k]), int(r[k]))
			else:
				suma[k] = float(suma[k]) + float(r[k]) / PARTIDAS
	return suma


func _init() -> void:
	var datos := Datos.cargar_todo()
	var cfg: Dictionary = datos["leyes"]["director_eventos"]["cupo_compartido"]
	_check(cfg.has("reserva"), "falta director_eventos › cupo_compartido › reserva en data/leyes.json")
	var con := _medir(datos)
	print("CON reserva (distintos por mandato): ", JSON.stringify(con))
	for f in FAMILIAS:
		_check(float(con[f]) >= 1.0, "la familia «%s» sale %.2f veces por mandato (mínimo 1): contenido escrito que no se ve" % [f, float(con[f])])
	_check(float(con["raiz"]) >= 1.0, "los eventos que abren una cadena salen %.2f veces por mandato (mínimo 1)" % float(con["raiz"]))
	_check(int(con["brecha"]) >= int(cfg["reserva"]["cada_semanas"]), "dos eventos de reserva a %d semanas (mínimo %d)" % [int(con["brecha"]), int(cfg["reserva"]["cada_semanas"])])
	var reserva: Dictionary = cfg["reserva"]
	cfg.erase("reserva")
	var sin := _medir(datos)
	cfg["reserva"] = reserva
	print("SIN reserva (distintos por mandato): ", JSON.stringify(sin))
	_check(float(sin["ministerio"]) < float(con["ministerio"]), "sin la reserva el ministerio debería salir menos (la prueba no mide nada)")
	if _fallos == 0:
		print("CONTENIDO VIVO OK")
	quit(1 if _fallos > 0 else 0)
