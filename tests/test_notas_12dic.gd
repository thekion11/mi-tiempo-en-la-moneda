extends SceneTree
## §FB (dueño, 12-dic-2026, nota 7,5/10): reglas nuevas del motor. Delegar 4 por semana; crear empresas sin límite y más barato; leyes que
## crean empresas ya creadas no se reparten ni se presentan; cola de decisiones de empresas; constructoras que aceleran obras; superávit al
## FEES con rescate; indicadores sin techo y nuevos; menos cartas de gasto sin caja; sin tope de agenda con mayoría; replay idéntico.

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
	for sd in range(7120, 7160):
		rng.seed = sd
		var m := Partida.crear(datos, sd, GeneradorPartido.construir_partido("Notas", "NOT", "metropolitana", resp, datos["ideologia"]))
		for _s in range(int(datos["leyes"]["hemiciclo"]["semanas_campana"])):
			Bots.jugar_turno(m, "codicioso", rng)
			m.terminar_turno()
		if Bots.elegir(m, datos, "codicioso", rng) and m.estado.etapa == "gobierno":
			return m
	return null


func _init() -> void:
	var datos := Datos.cargar_todo()
	var leyes: Dictionary = datos["leyes"]
	_check(int(leyes["delegacion"]["max_por_turno"]) == 4, "se delegan 4 por semana (§FB; §R14 deshizo el 2 de §R12)")
	var m := _gobierno(datos)
	_check(m != null, "un bot llega al gobierno")
	if m == null:
		quit(1)
		return
	var me: MotorEmpresas = m.mod.empresas
	var prop := me.prop
	_check(prop.limite_creadas() > 1000, "sin límite de empresas creadas")
	_check(is_equal_approx(prop.costo_crear("servicio"), 1.5), "crear cuesta 1,5 de caja (antes 3)")
	m.estado.indicadores["fiscal"] = 80.0
	m.estado.indicadores["capital"] = 80.0
	var creadas := 0
	for sec in ["construccion", "banco_suelo", "tecnologia", "agua"]:
		var r := me.actuar("crear", sec, "comercial")
		creadas += 1 if bool(r.get("ok", false)) else 0
		m.estado.indicadores["capital"] = 80.0
	_check(creadas == 4, "se crean 4 empresas en un gobierno (antes el tope era 3)")
	_check(prop.existe("construccion"), "la constructora existe")
	_check(prop.carta_repetida("plan_construccion_prefab"), "la ley de la constructora queda repetida")
	_check(not prop.carta_repetida("estado_empresa_litio") or prop.existe("litio"), "la ley del litio solo es repetida si existe la empresa")
	var carta: Dictionary = m._cartas_por_id.get("plan_construccion_prefab", {})
	if not carta.is_empty():
		_check(m.agenda._bloqueo_carta(carta) == "empresa_ya_existe", "la agenda no deja presentar una ley que crea una empresa existente")
	var t := prop.crear_por_ley("plan_construccion_prefab")
	_check(t.contains("ya existía"), "si la ley igual se aprueba, capitaliza la empresa existente")
	# constructoras: bono a las obras
	var b := m.mod.construccion.bono()
	_check(float(b["velocidad"]) > 0.0 and float(b["calidad"]) > 0.0, "las constructoras aceleran y mejoran las obras")
	_check(m.obras.bono.is_valid() and float(m.obras.bono.call().get("velocidad", 0.0)) > 0.0, "el bono llega a MotorObras")
	# cola de decisiones
	var cola: ColaEmpresas = m.mod.cola_empresas
	var id := EmpresasPropiedad.PREFIJO + "construccion"
	_check(bool(cola.encolar(id, "potenciar")["ok"]), "encolar un aporte de capital")
	_check(bool(cola.encolar(id, "expandir")["ok"]), "encolar una expansión")
	_check(cola.cola_de(id).size() == 2, "dos decisiones en cola")
	_check(not bool(cola.encolar(id, "inventada")["ok"]), "una acción inválida no entra")
	var cap0 := float(me.estado_de(id)["cap"])
	m.terminar_turno()
	_check(cola.cola_de(id).size() == 1, "al amanecer se ejecuta la primera de la cola")
	_check(float(me.estado_de(id)["cap"]) > cap0, "el aporte en cola subió la capacidad")
	m.terminar_turno()
	_check(cola.cola_de(id).is_empty(), "la semana siguiente se ejecuta la segunda")
	# FEES
	var f: FondoEstabilizacion = m.mod.fondo
	var monto0 := f.monto()
	m.estado.indicadores["fiscal"] = 99.0
	m.fx.sumar_ind("fiscal", 6.0)
	_check(float(m.estado.extra.get("fees_excedente", 0.0)) >= 4.9, "lo que pasa de 100 queda como excedente")
	m.terminar_turno()
	_check(f.monto() > monto0 + 4.0, "el excedente entra al fondo")
	m.estado.indicadores["fiscal"] = 10.0
	var monto1 := f.monto()
	m.terminar_turno()
	_check(f.monto() < monto1 and m.estado.ind("fiscal") > 25.0, "con la caja en crisis el fondo la rescata")
	# economía
	var ec := m.economia
	_check(ec.tiene("simce") and ec.tiene("calidad_vida") and ec.tiene("deuda") and ec.tiene("pobreza"), "indicadores nuevos")
	ec.ajustar({"crecimiento": 50.0})
	_check(ec.valor("crecimiento") > 20.0, "el crecimiento del PIB no tiene techo")
	# sin caja: menos cartas de gasto
	m.estado.indicadores["fiscal"] = 5.0
	var gasto := 0
	var total := 0
	for _i in range(12):
		m.terminar_turno()
		for c in m.estado.mano:
			total += 1
			gasto += 1 if MotorLegal.costo_fiscal(c["efectos"]) >= 1.0 else 0
		m.estado.indicadores["fiscal"] = 5.0
	_check(total > 0, "hay mano sin caja")
	print("cartas de gasto sin caja: %d de %d" % [gasto, total])
	# replay
	var g: Dictionary = JSON.parse_string(JSON.stringify(m.estado.exportar_guardado(Datos.huella(datos))))
	var rep := Partida.reproducir(datos, g)
	_check(rep != null, "el guardado se reproduce")
	print("NOTAS_12DIC OK" if _fallos == 0 else "NOTAS_12DIC: %d fallos" % _fallos)
	quit(1 if _fallos > 0 else 0)
