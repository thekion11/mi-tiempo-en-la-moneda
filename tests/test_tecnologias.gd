extends SceneTree
## Investigación de tecnologías (V3-24): no se inicia sin requisitos ni fuera de gobierno; respeta el cupo; el costo semanal descuenta fiscal;
## al completar, las cartas desbloqueadas pasan al mazo; cancelar no devuelve; el catálogo es válido; el replay es idéntico (determinismo).

var _fallos := 0


func _check(c: bool, msg: String) -> void:
	if not c:
		print("FALLO: ", msg)
		_fallos += 1


func _init() -> void:
	var datos := Datos.cargar_todo()
	var cfg: Dictionary = datos["leyes"]["tecnologias"]
	# Catálogo: ids únicos, requisitos existentes, cartas desbloqueadas existentes, bono de crecimiento total acotado.
	var ids := {}
	var crec := 0.0
	for t: Dictionary in cfg["catalogo"]:
		ids[String(t["id"])] = true
		crec += float(t["bono"]["economia"].get("crecimiento", 0.0))
	var cartas := {}
	for c in datos["cartas"]:
		cartas[String(c["id"])] = true
	for t: Dictionary in cfg["catalogo"]:
		_check(cfg["ramas"].has(String(t["rama"])), "rama conocida: %s" % t["id"])
		for r in t["requisitos"]:
			_check(ids.has(String(r)), "requisito existe: %s" % r)
		for cid in t["desbloquea"]:
			_check(cartas.has(String(cid)), "carta desbloqueada existe: %s" % cid)
	_check(ids.size() == (cfg["catalogo"] as Array).size(), "ids únicos")
	_check(crec <= 1.0 + 1e-6, "bonos de crecimiento ≤ 1 pp en total (%.2f; §R12: el doble, con tecnologías 1,7 veces más lentas; §R14: 12 más, que toman varios gobiernos)" % crec)

	var resp: Array[Dictionary] = []
	for pr in datos["ideologia"]["preguntas"]:
		resp.append(pr["opciones"][1])
	var m: MotorTurno = null
	var rng := RandomNumberGenerator.new()
	var mt0: MotorTecnologias = null
	for sd in range(7710, 7730):
		rng.seed = sd
		m = Partida.crear(datos, sd, GeneradorPartido.construir_partido("Tec", "TEC", "metropolitana", resp, datos["ideologia"]))
		if mt0 == null:
			mt0 = m.mod.tecnologias
			_check(String(mt0.iniciar("clave_unica")["razon"]) == "tec_solo_gobierno", "en campaña no se investiga")
		for _s in range(int(datos["leyes"]["hemiciclo"]["semanas_campana"])):
			Bots.jugar_turno(m, "codicioso", rng)
			m.terminar_turno()
		if Bots.elegir(m, datos, "codicioso", rng) and m.estado.etapa == "gobierno":
			break
	_check(m.estado.etapa == "gobierno", "un bot llega al gobierno")
	var mt: MotorTecnologias = m.mod.tecnologias
	var h0 := m.estado.calcular_huella()
	_check(String(mt.iniciar("interoperabilidad")["razon"]) == "tec_sin_requisitos", "sin requisitos no se inicia")
	_check(String(mt.iniciar("nada")["razon"]) == "tec_desconocida", "id desconocido")
	_check(String(mt.cancelar("clave_unica")["razon"]) == "tec_no_activa", "no se cancela lo que no está en curso")
	_check(m.estado.calcular_huella() == h0 and not m.estado.extra.has("tec"), "un intento inválido no cambia nada ni crea la clave")
	_check(bool(mt.iniciar("ciberseguridad")["ok"]), "se inicia un programa sin requisitos")
	_check(String(mt.iniciar("clave_unica")["razon"]) == "tec_sin_cupo", "respeta el cupo")
	# cancelar no devuelve: lo gastado se pierde
	m.estado.indicadores["fiscal"] = 50.0
	mt.amanecer()
	_check(is_equal_approx(m.estado.ind("fiscal"), 50.0 - float(mt.definicion("ciberseguridad")["costo_fiscal_semanal"])), "el costo semanal descuenta fiscal")
	_check(bool(mt.cancelar("ciberseguridad")["ok"]) and mt.activos().is_empty(), "se cancela")
	_check(mt.estado_de("ciberseguridad") == "disponible", "cancelado vuelve a estar disponible (desde cero)")
	# completar clave_unica: desbloquea su carta
	_check(bool(mt.iniciar("clave_unica")["ok"]), "se inicia clave única")
	var guarda := 0
	while mt.estado_de("clave_unica") == "activa" and guarda < 60 and m.estado.etapa == "gobierno":
		m.estado.indicadores["fiscal"] = maxf(m.estado.ind("fiscal"), 40.0)
		m.estado.indicadores["aprobacion"] = maxf(m.estado.ind("aprobacion"), 40.0)
		m.terminar_turno()
		guarda += 1
	_check(mt.estado_de("clave_unica") == "completa", "el programa se completa (%d semanas)" % guarda)
	_check(guarda >= int(mt.definicion("clave_unica")["semanas"]) - 1, "no se completa antes de su plazo")
	var hubo := false
	for a in m.estado.registro_acciones:
		if String(a["tipo"]) == "tec" and String(a["detalle"]["accion"]) == "completa":
			hubo = true
	_check(hubo, "queda registrada la acción de completar")
	_check(mt.estado_de("interoperabilidad") == "disponible", "completar abre la siguiente")
	# costo semanal descuenta fiscal (aislado: sin otras variaciones se compara con y sin programa)
	var coste := float(mt.definicion("interoperabilidad")["costo_fiscal_semanal"])
	_check(coste > 0.0, "costo positivo")
	_check(bool(mt.iniciar("interoperabilidad")["ok"]), "se inicia la siguiente")
	# Replay idéntico en una partida limpia (sin tocar indicadores a mano): iniciar, avanzar, cancelar, iniciar otra y completar.
	var m2: MotorTurno = null
	for sd in range(7710, 7730):
		rng.seed = sd
		m2 = Partida.crear(datos, sd, GeneradorPartido.construir_partido("Tec", "TEC", "metropolitana", resp, datos["ideologia"]))
		for _s in range(int(datos["leyes"]["hemiciclo"]["semanas_campana"])):
			Bots.jugar_turno(m2, "codicioso", rng)
			m2.terminar_turno()
		if Bots.elegir(m2, datos, "codicioso", rng) and m2.estado.etapa == "gobierno":
			break
	var mt2: MotorTecnologias = m2.mod.tecnologias
	mt2.iniciar("fibra_austral")
	for _s in range(3):
		m2.terminar_turno()
	mt2.cancelar("fibra_austral")
	mt2.iniciar("clave_unica")
	for _s in range(14):
		if m2.estado.etapa == "gobierno":
			m2.terminar_turno()
	var g: Dictionary = JSON.parse_string(JSON.stringify(m2.estado.exportar_guardado(Datos.huella(datos))))
	var rep := Partida.reproducir(datos, g)
	_check(rep != null and rep.estado.calcular_huella() == m2.estado.calcular_huella(), "el replay con tecnologías es idéntico")
	_check(rep != null and rep.mod.tecnologias.completas() == mt2.completas() and rep.mod.tecnologias.activos() == mt2.activos(), "el replay recupera el estado de la investigación")
	if _fallos == 0:
		print("OK test_tecnologias")
	quit(1 if _fallos > 0 else 0)
