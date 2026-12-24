extends SceneTree
## §R21 «Después de La Moneda»: la etapa de expresidente se abre solo tras un gobierno cerrado, dura 8 trimestres, cada camino cierra con
## su decisión, «qué ser al dejar La Moneda» se elige al final con requisitos, lo hecho suma o resta al legado de la próxima campaña con
## tope, y todo se reproduce igual desde el guardado. Sin jugarla, nada cambia.

var _fallos := 0


func _check(c: bool, msg: String) -> void:
	if not c:
		print("FALLO: ", msg)
		_fallos += 1


func _terminada(datos: Dictionary) -> MotorTurno:
	## Una partida corta (1 año de gobierno) jugada por un bot hasta el final del mandato.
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
	var m := _terminada(datos)
	_check(m != null, "un bot termina un gobierno corto")
	if m == null:
		quit(1)
		return
	var ex := m.mod.expres
	var huella_antes := m.estado.calcular_huella()
	_check(ex.disponible() and ex.estado().is_empty(), "al cerrar el gobierno la etapa se ofrece, sin empezar")
	_check(not bool(ex.enfocar("memorias")["ok"]), "sin iniciar no se juega un trimestre")
	_check(m.estado.calcular_huella() == huella_antes, "ofrecerla no cambia nada")
	_check(bool(ex.iniciar()["ok"]) and int(ex.estado()["t"]) == 0, "la etapa empieza en el trimestre 0")
	var n_ent := m.estado.entradas.size()
	ex.iniciar()
	_check(m.estado.entradas.size() == n_ent, "iniciar dos veces no la reinicia ni se anota de nuevo")
	var caida := float(cfg["rep_caida"]) if m.estado.etapa == "crisis" else 0.0
	_check(is_equal_approx(float(ex.estado()["rep"]), snappedf(clampf(m.estado.ind("aprobacion") - caida, 0.0, 100.0), 0.01)), "la reputación parte de la aprobación final (menos si el gobierno cayó)")
	_check(float(cfg["rep_caida"]) > 0.0, "caer pesa más que terminar el mandato")
	var cand := ex.candidatos()
	_check(not cand.is_empty() and String(cand.back()["id"]) == "partido", "hay sucesores: tu gabinete y alguien del partido")
	_check(not bool(ex.enfocar("sucesor", "nadie_que_exista")["ok"]), "un sucesor que no está se rechaza")
	var con_inv := (ex.estado()["esq"] as Array).size() > 0
	_check(ex.caminos().has("investigacion") == con_inv, "la investigación aparece solo si dejaste esqueletos")
	# Tres trimestres de memorias: se pide el cierre antes de seguir.
	for _i in range(3):
		_check(bool(ex.enfocar("memorias")["ok"]), "un trimestre de memorias")
	_check(ex.pide_cierre() == "memorias", "al tercer foco se pide la decisión de cierre de las memorias")
	_check(not bool(ex.enfocar("sucesor", String(cand[0]["id"]))["ok"]), "con un cierre pendiente no se juega otro trimestre")
	var rep := float(ex.estado()["rep"])
	_check(bool(ex.cerrar_camino("prudencia")["ok"]) and ex.pide_cierre() == "", "se publica con prudencia")
	_check(is_equal_approx(float(ex.estado()["rep"]), clampf(rep + float(cfg["caminos"]["memorias"]["cierre"]["prudencia"]["efectos"]["rep"]), 0.0, 100.0)), "la prudencia suma su reputación")
	for _i in range(3):
		_check(bool(ex.enfocar("sucesor", String(cand[0]["id"]))["ok"]), "un trimestre apoyando al sucesor")
	_check(ex.pide_cierre() == "sucesor" and String(ex.estado()["sucesor"]) == String(cand[0]["id"]), "el sucesor queda fijado y se pide el cierre")
	var r := ex.cerrar_camino("campana")
	_check(bool(r["ok"]) and String(r["resultado"]) in ["campana_bien", "campana_mal"], "bajar a la campaña tiene un resultado sorteado")
	_check(not bool(ex.elegir_destino("retiro")["ok"]), "antes de los 8 trimestres no se elige qué ser")
	ex.enfocar("investigacion" if ex.caminos().has("investigacion") else "memorias")
	var inf_antes := float(ex.estado()["inf"])
	_check(ex.caminos().has(Expresidente.MIRAR) and bool(ex.enfocar(Expresidente.MIRAR)["ok"]), "«Solo mirar» siempre está y gasta el trimestre")
	_check(float(ex.estado()["inf"]) <= inf_antes, "solo mirar no suma influencia")
	_check(not ex.noticia(int(ex.estado()["t"])).is_empty() and String(ex.noticia(int(ex.estado()["t"]))["texto"]) != "", "cada trimestre trae qué hizo el nuevo gobierno con lo tuyo")
	if ex.pide_cierre() != "":
		ex.cerrar_camino("colaborar" if ex.pide_cierre() == "investigacion" else "prudencia")
	_check(int(ex.estado()["t"]) == int(cfg["trimestres"]), "la etapa dura %d trimestres" % int(cfg["trimestres"]))
	_check(not bool(ex.enfocar("memorias")["ok"]), "después del último trimestre no hay otro")
	var ds := ex.destinos()
	_check(ds.size() == (cfg["destinos"] as Array).size() and ds.any(func(d: Dictionary) -> bool: return String(d["id"]) == "retiro" and bool(d["ok"])), "el retiro siempre está abierto")
	var cerrado := ds.filter(func(d: Dictionary) -> bool: return not bool(d["ok"]))
	if not cerrado.is_empty():
		_check(not bool(ex.elegir_destino(String(cerrado[0]["id"]))["ok"]), "un destino sin sus requisitos se rechaza")
	var ep := ex.epilogo()
	_check(String(ep["titulo"]) != "" and not (ep["lineas"] as Array).is_empty(), "el epílogo dice qué quedó de ti")
	var rd := ex.elegir_destino("volver") if ds.any(func(d: Dictionary) -> bool: return String(d["id"]) == "volver" and bool(d["ok"])) else ex.elegir_destino("retiro")
	_check(bool(rd["ok"]) and ex.terminada(), "se elige qué ser al dejar La Moneda")
	_check(absf(float(rd["bono"])) <= float(cfg["legado"]["tope"]), "el aporte al legado respeta el tope")
	_check(not bool(ex.elegir_destino("retiro")["ok"]), "no se elige dos veces")
	# Replay: el guardado reproduce la etapa entera.
	var g: Dictionary = JSON.parse_string(JSON.stringify(m.estado.exportar_guardado(Datos.huella(datos))))
	var re := Partida.reproducir(datos, g)
	_check(re != null and re.estado.calcular_huella() == m.estado.calcular_huella(), "el replay reproduce la etapa")
	_check(re != null and re.mod.expres.estado() == ex.estado(), "el estado de la etapa es el mismo tras el replay")
	# La carrera sigue: la fila del periodo lleva el aporte y el legado de la campaña lo suma (con tope).
	var bono := float(ex.estado()["bono"])
	var lc0 := float(LegadoCarrera.resumen(m.estado.carrera, datos["leyes"]["legado_carrera"])["bono"])
	m.continuar_carrera()
	_check(is_equal_approx(float(m.estado.carrera.back().get("bono_expres", 99.0)), bono), "la fila de la carrera guarda el aporte de la etapa")
	_check(m.mod.expres.estado().is_empty() and not m.estado.extra.has(Expresidente.MODULO), "al seguir la carrera la etapa se cierra")
	var lc1 := float(LegadoCarrera.resumen(m.estado.carrera, datos["leyes"]["legado_carrera"])["bono"])
	var tope := float(datos["leyes"]["legado_carrera"]["tope_bono"])
	_check(absf(lc1) <= tope and (is_equal_approx(lc1 - lc0, bono + float(LegadoCarrera.tramo(m.estado.carrera.back(), datos["leyes"]["legado_carrera"]).get("bono", 0.0))) or absf(lc1) == tope), "el legado de la carrera suma el aporte, con tope")
	print("test_expresidente: %s" % ("OK" if _fallos == 0 else "%d fallos" % _fallos))
	quit(1 if _fallos > 0 else 0)
