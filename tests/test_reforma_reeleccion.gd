extends SceneTree
## §R19: la reforma de reelección como carta interactiva. Elegir la versión cobra su costo una vez y se reproduce igual; el tope de
## mandatos seguidos ya no se salta postulando (antes continuar_carrera borraba la racha); la versión sin límite castiga cada campaña de
## reelección y el Congreso la deroga si terminas débil; sin elegir nada, todo es como antes (versión «una»).

var _fallos := 0


func _check(c: bool, msg: String) -> void:
	if not c:
		print("FALLO: ", msg)
		_fallos += 1


func _gobierno(datos: Dictionary) -> MotorTurno:
	var resp: Array[Dictionary] = []
	for pr in datos["ideologia"]["preguntas"]:
		resp.append(pr["opciones"][1])
	var rng := RandomNumberGenerator.new()
	for sd in range(7100, 7130):
		rng.seed = sd
		var p := GeneradorPartido.construir_partido("Ree", "REE", "metropolitana", resp, datos["ideologia"])
		p["duracion"] = "corta"
		var m := Partida.crear(datos, sd, p)
		for _s in range(int(datos["leyes"]["hemiciclo"]["semanas_campana"])):
			Bots.jugar_turno(m, "codicioso", rng)
			m.terminar_turno()
		if Bots.elegir(m, datos, "codicioso", rng) and m.estado.etapa == "gobierno":
			return m
	return null


func _fin(m: MotorTurno, aprobacion: float) -> void:
	## Lleva la partida al final del mandato con esa aprobación (sin jugar semanas: las reglas no dependen de ellas).
	m.estado.etapa = "fin_mandato"
	m.estado.resultado_final = {"motivo": "fin_mandato", "puntaje": 0}
	m.estado.indicadores["aprobacion"] = aprobacion


func _init() -> void:
	var datos := Datos.cargar_todo()
	var cfg: Dictionary = datos["leyes"]["reforma_reeleccion"]
	_check((cfg["orden"] as Array) == ["una", "indefinida"], "dos versiones, en orden")
	var m := _gobierno(datos)
	_check(m != null, "un bot llega al gobierno")
	if m == null:
		quit(1)
		return
	var rr := m.mod.reeleccion
	_check(rr.version() == "una" and rr.mandatos_max() == 2, "sin elegir vale una sola reelección (2 mandatos seguidos)")
	_check(rr.pide_eleccion("reforma_reeleccion") and not rr.pide_eleccion("otra_carta"), "solo la reforma pide elegir")
	_check(not bool(rr.elegir("otra")["ok"]), "una versión que no existe se rechaza")
	var cap := m.estado.ind("capital")
	var coh := m.estado.ind("cohesion")
	_check(bool(rr.elegir("indefinida")["ok"]), "se elige la reelección sin límite")
	_check(is_equal_approx(m.estado.ind("capital"), clampf(cap - 2.0, 0.0, 100.0)) and m.estado.ind("cohesion") < coh, "su costo extra se cobra al elegirla")
	_check(not rr.pide_eleccion("reforma_reeleccion"), "ya elegida no se vuelve a preguntar")
	var cap2 := m.estado.ind("capital")
	rr.elegir("indefinida")
	_check(is_equal_approx(m.estado.ind("capital"), cap2), "cambiar de idea no cobra otra vez")
	_check(rr.mandatos_max() == 99, "sin límite: el tope es el de los datos")
	var g: Dictionary = JSON.parse_string(JSON.stringify(m.estado.exportar_guardado(Datos.huella(datos))))
	var re := Partida.reproducir(datos, g)
	_check(re.estado.calcular_huella() == m.estado.calcular_huella() and re.mod.reeleccion.version() == "indefinida", "el replay reproduce la elección")
	# sin reforma: la carrera sigue en la oposición, como siempre
	_fin(m, 60.0)
	_check(not rr.vigente() and not rr.permite_postular(), "sin la carta aprobada no rige")
	# una sola reelección: postulas una vez y después te vas (antes la racha se borraba y se podía seguir para siempre)
	m.estado.extra["reeleccion_version"] = "una"
	m.estado.cartas_ejecutadas["reforma_reeleccion"] = true
	_check(rr.vigente() and rr.permite_postular(), "aprobada: puedes ir a la reelección")
	var r1 := m.continuar_carrera()
	_check(bool(r1["ok"]) and m.estado.etapa == "campana", "al terminar vas a la campaña de reelección")
	m.mandato.asumir_gobierno()
	_check(rr.mandatos_seguidos() == 2, "ganar la reelección suma un mandato seguido (%d)" % rr.mandatos_seguidos())
	_fin(m, 70.0)
	_check(not rr.permite_postular() and not m.mandato.puede_segundo_mandato(), "con 2 mandatos seguidos no hay tercera reelección")
	_check(ReeleccionTextos.nota_fin(m).contains("tope"), "la pantalla de fin explica el tope")
	m.continuar_carrera()
	_check(m.estado.etapa == "oposicion" and not m.estado.extra.has("mandatos_seguidos"), "toca la oposición y la racha se corta")
	m.mandato.asumir_gobierno()
	_check(rr.mandatos_seguidos() == 1, "al volver desde la oposición la racha empieza de nuevo")
	# sin límite: castigo creciente en cada campaña y derogación si terminas débil
	m.estado.extra["reeleccion_version"] = "indefinida"
	m.estado.extra["mandatos_seguidos"] = 2
	m.estado.extra.erase("castigo_derrota")
	_fin(m, 60.0)
	_check(rr.permite_postular() and not rr.se_deroga(), "sin límite y con buena aprobación sigues postulando")
	m.continuar_carrera()
	var vf: Dictionary = cfg["versiones"]["indefinida"]
	_check(m.estado.etapa == "campana" and is_equal_approx(float(m.estado.extra.get("castigo_reeleccion", 0.0)), float(vf["castigo_campana_por_mandato"])), "la campaña de tu tercer mandato parte con castigo (%s)" % str(m.estado.extra.get("castigo_reeleccion", 0.0)))
	m.mandato.asumir_gobierno()
	_check(rr.mandatos_seguidos() == 3, "tercer mandato seguido")
	_fin(m, float(vf["derogacion"]["aprobacion_max"]) - 5.0)
	_check(rr.se_deroga() and not rr.podra_postular() and ReeleccionTextos.nota_fin(m).contains("deroga"), "terminas débil: el Congreso la deroga")
	m.continuar_carrera()
	_check(m.estado.etapa == "oposicion" and not rr.vigente() and m.estado.cartas_ejecutadas.has("reforma_reeleccion"), "derogada: oposición, y la carta queda en la historia")
	print("REFORMA REELECCION OK" if _fallos == 0 else "REFORMA REELECCION FALLOS: %d" % _fallos)
	quit(1 if _fallos > 0 else 0)
