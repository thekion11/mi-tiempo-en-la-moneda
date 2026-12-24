extends SceneTree
## Estado empresario v2 (dueño, 8-dic-2026; docs/DECISIONES.md §DU): sin tope duro del aporte de las empresas (curva lineal y luego
## logarítmica, continua, creciente y cada vez más lenta), desvío por precio acotado, empresas creables acumulables por gobierno con costo
## creciente, sectores nuevos, tecnologías con aporte recurrente (caja semanal y rendimiento de empresas), nodos de Hacienda que no se
## apilan de forma rota, y las empresas creadas siguen al pasar de gobierno en la carrera. Replay idéntico.

var _fallos := 0


func _check(c: bool, msg: String) -> void:
	if not c:
		print("FALLO: ", msg)
		_fallos += 1


func _init() -> void:
	var datos := Datos.cargar_todo()
	var ee: Dictionary = datos["leyes"]["empresas_estado"]
	var resp: Array[Dictionary] = []
	for pr in datos["ideologia"]["preguntas"]:
		resp.append(pr["opciones"][1])
	var m: MotorTurno = null
	var rng := RandomNumberGenerator.new()
	for sd in range(7710, 7730):
		rng.seed = sd
		m = Partida.crear(datos, sd, GeneradorPartido.construir_partido("Emp", "EMP", "metropolitana", resp, datos["ideologia"]))
		for _s in range(int(datos["leyes"]["hemiciclo"]["semanas_campana"])):
			Bots.jugar_turno(m, "codicioso", rng)
			m.terminar_turno()
		if Bots.elegir(m, datos, "codicioso", rng) and m.estado.etapa == "gobierno":
			break
	_check(m.estado.etapa == "gobierno", "un bot llega al gobierno")
	var me: MotorEmpresas = m.mod.empresas
	_curva(me, ee)
	_check(bool(m.mod.trucos.aplicar("capital", 90.0)["ok"]) and bool(m.mod.trucos.aplicar("fiscal", 90.0)["ok"]), "trucos para tener capital y caja")
	# Empresas nuevas: 3 por gobierno, costo creciente, sectores nuevos.
	var pr: Dictionary = ee["propiedad"]
	_check(pr["sectores"].has("hidrogeno") and pr["sectores"].has("fondo_inversion") and (pr["orden_sectores"] as Array).size() >= 10, "sectores nuevos creables")
	_check(int(pr["creadas_por_gobierno"]) == 0 and m.mod.empresas.prop.limite_creadas() > 1000, "§FB: sin límite de empresas creadas (creadas_por_gobierno = 0)")
	var costos: Array = []
	for s in ["hidrogeno", "fondo_inversion", "telecom"]:
		costos.append(me.prop.costo_crear("comercial"))
		var f0 := m.estado.ind("fiscal")
		_check(bool(me.actuar("crear", s, "comercial")["ok"]), "crear %s" % s)
		_check(is_equal_approx(f0 - m.estado.ind("fiscal"), float(costos[-1])), "crear cobra su costo")
	_check(float(costos[1]) > float(costos[0]) and float(costos[2]) > float(costos[1]), "cada empresa creada cuesta más que la anterior")
	_check(bool(me.actuar("crear", "seguros", "comercial").get("ok", false)), "§FB: se crea una cuarta empresa en el mismo gobierno")
	var g: Dictionary = JSON.parse_string(JSON.stringify(m.estado.exportar_guardado(Datos.huella(datos))))
	var rep := Partida.reproducir(datos, g)
	_check(rep != null and rep.estado.calcular_huella() == m.estado.calcular_huella(), "el replay con empresas creadas es idéntico")
	_tecnologias_y_habilidades(m, me, ee)  # estado inyectado a mano (no reproducible): va después del replay
	_carrera(m, me, pr)
	if _fallos == 0:
		print("PRUEBA DE ESTADO EMPRESARIO V2 SUPERADA")
	quit(1 if _fallos > 0 else 0)


func _curva(me: MotorEmpresas, ee: Dictionary) -> void:
	var c: Dictionary = ee["curva"]
	var lin := float(c["lineal_hasta"])
	_check(is_equal_approx(me.curva(lin * 0.5), lin * 0.5) and is_equal_approx(me.curva(-3.0), -3.0), "bajo el umbral y en pérdidas la curva es lineal")
	var prev := me.curva(lin)
	var paso_prev := 1.0e9
	for k in range(1, 12):
		var x := lin + 4.0 * float(k)
		var y := me.curva(x)
		_check(y > prev and y < x, "sobre el umbral la curva crece pero menos que lineal (x=%.1f)" % x)
		_check(y - prev < paso_prev, "cada tramo suma menos que el anterior (x=%.1f)" % x)
		paso_prev = y - prev
		prev = y
	_check(me.curva(1000.0) > me.curva(100.0) + 1.0, "sin techo: sigue creciendo")
	var a := me.aporte_anual()
	var tp := float(ee["tope_precio_periodo"]) * float(ee["semanas_por_anio"]) / float(ee["cada_semanas"])
	_check(absf(float(a["precio"])) <= tp + 1e-6, "el desvío por precio sigue acotado")
	# Capacidad sin techo: cada potenciar suma menos.
	var c0 := float(me.estado_de("codelco")["cap"])
	var ganancias: Array = []
	for _i in range(4):
		var cap0 := float(me.estado_de("codelco")["cap"])
		if bool(me.actuar("potenciar", "codelco")["ok"]):
			ganancias.append(float(me.estado_de("codelco")["cap"]) - cap0)
		me.m.terminar_turno()
	_check(ganancias.size() == 4 and float(me.estado_de("codelco")["cap"]) > c0, "potenciar sube la capacidad")
	for k in range(1, ganancias.size()):
		_check(float(ganancias[k]) < float(ganancias[k - 1]) and float(ganancias[k]) > 0.0, "la capacidad crece cada vez más lento (%d)" % k)


func _tecnologias_y_habilidades(m: MotorTurno, me: MotorEmpresas, ee: Dictionary) -> void:
	var tec := m.mod.tecnologias
	for id in ["gestion_fiscal_digital", "fiscalizacion_ia", "refinacion_cobre", "litio_refinado"]:
		_check(not tec.definicion(id).is_empty(), "tecnología nueva %s" % id)
	var r0 := me.rendimiento()
	var g0 := float(me.aporte_anual()["gestion"])
	m.estado.extra["tec"] = {"activos": {}, "completas": ["clave_unica", "gestion_fiscal_digital", "fiscalizacion_ia", "refinacion_cobre", "litio_refinado"]}
	_check(is_equal_approx(tec.recurrente("fiscal_semanal"), 0.1), "recurrente de caja de las tecnologías fiscales")
	_check(me.rendimiento() > r0 and float(me.aporte_anual()["gestion"]) > g0, "la refinación sube el rendimiento de las empresas")
	var f0 := m.estado.ind("fiscal")
	tec.amanecer()
	_check(is_equal_approx(m.estado.ind("fiscal") - f0, 0.1), "cada semana de gobierno suman a la caja")
	m.estado.extra["habilidad"] = {"nodos": ["hac_1", "hac_empresario", "hac_fondo", "hac_2", "hac_3", "hac_superavit"], "hitos": {}}
	var h := m.mod.habilidad
	_check(is_equal_approx(h.mod("fiscal_semanal"), 0.16), "Fondo soberano y Regla de superávit suman caja semanal (§R12: efectos de los nodos al doble)")
	_check(h.mod("rendimiento_empresas") <= float(datos_tope(m)) + 1e-6, "el rendimiento de habilidades respeta su tope")
	_check(me.rendimiento() <= float(ee["curva"]["tope_rendimiento"]) + 1e-6, "tecnologías y habilidades juntas no pasan tope_rendimiento")
	m.estado.extra.erase("habilidad")


func datos_tope(m: MotorTurno) -> float:
	return float(m.catalogo_leyes["puntos_habilidad"]["tope_mod_indicador"])


func _carrera(m: MotorTurno, me: MotorEmpresas, _pr: Dictionary) -> void:
	## Las empresas creadas y su capacidad sobreviven al cambio de periodo; el límite de creadas crece con cada gobierno cerrado.
	var cap := float(me.estado_de("codelco")["cap"])
	var guard := 0
	while m.estado.etapa == "gobierno" and guard < 260:
		m.terminar_turno()
		guard += 1
	_check(m.estado.etapa in ["fin_mandato", "crisis"], "el gobierno termina (%s)" % m.estado.etapa)
	_check(bool(m.continuar_carrera()["ok"]), "la carrera sigue")
	m.iniciar_turno()
	_check(m.estado.ciclo == 2, "periodo nuevo")
	_check(not me.buscar("creada_hidrogeno").is_empty() and me.prop.n_creadas() == 4, "las empresas creadas siguen en el periodo siguiente")
	_check(float(me.estado_de("codelco")["cap"]) <= cap and float(me.estado_de("codelco")["cap"]) > 0.0, "la capacidad ganada sigue (menos el desgaste por retiro)")
	_check(me.prop.limite_creadas() > 1000, "§FB: tampoco hay límite en el periodo siguiente")
	var f0 := m.estado.ind("fiscal")
	me.amanecer()
	_check(is_equal_approx(m.estado.ind("fiscal"), f0), "fuera del gobierno las empresas no mueven tu caja")
