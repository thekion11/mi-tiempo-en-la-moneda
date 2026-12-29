class_name Partida
extends RefCounted
## Fachada: crea una partida lista para jugar y la reproduce desde un guardado por eventos.

const _SOLO_GOBIERNO := ["meta", "sector", "errores", "acelerar", "presentar", "reingresar", "adp", "bala", "presupuesto", "ley_presupuestos"]  # entradas que el motor solo acepta gobernando (§R9b)


static func armar(datos_juego: Dictionary, semilla: int, compartir_leyes := false, escenario: Variant = null) -> MotorTurno:
	## Motor con los catálogos cargados y el estado vacío (sin partido ni primer turno). Con `compartir_leyes` el motor usa data/leyes.json
	## de `datos` sin copiarlo (solo la reproducción de un guardado: la simulación no escribe en las leyes; ver docs/RENDIMIENTO.md).
	## Con `escenario` (editor de escenarios, §FD) los catálogos de coalición, ministros y voces regionales salen de una copia cambiada.
	var datos := Escenario.aplicar(datos_juego, escenario)
	var estado := EstadoSimulacion.new()
	estado.configurar(semilla, int(datos["leyes"]["hemiciclo"]["dias_por_turno"]), datos["leyes"])
	var motor := MotorTurno.new()
	motor.inicializar(estado, datos["cartas"], datos["eventos"], datos["leyes"], datos["ministros"],
			{"regiones": datos["regiones"], "propuestas": datos["propuestas"], "grafo": datos.get("grafo", {}), "sectra": datos.get("sectra", {}), "metas": datos.get("metas", []), "asesores": datos.get("asesores", []), "coalicion": datos.get("coalicion", []), "indices_cartas": datos.get("indices_cartas", null), "compartir_leyes": compartir_leyes})
	motor.mod.mundo.catalogo = datos.get("mundo", {})
	motor.mod.instituciones.catalogo = datos.get("instituciones", [])
	motor.mod.empresas.catalogo = datos.get("empresas_estado", {})
	motor.mod.subsidios.catalogo = datos.get("subsidios", [])
	motor.mod.acuerdos.catalogo = datos.get("acuerdos", {})
	motor.mod.agendas.cargar(datos.get("elenco_ampliado", {}))  # suma al catálogo un evento por agenda del elenco ampliado
	motor.mod.delegados.cargar(motor.mod.agendas.personajes)  # delegados presidenciales regionales del elenco ampliado
	motor.mod.voz.cargar(datos.get("regiones_voz", {}))  # gobernadores y alcaldes con voz propia (después del elenco: toma cinco alcaldes)
	return motor


static func leyes_motor(leyes: Dictionary, compartir: bool) -> Dictionary:
	## Leyes de un motor nuevo: copia completa (las pruebas ajustan las de su motor) o, con `compartir` (reproducir un guardado), copia de
	## primer nivel que comparte las secciones, que la simulación solo lee, salvo tipos_ley, a la que MotorLegal.configurar suma los votos
	## mínimos. Copiar todo data/leyes.json y liberarlo costaba ~5 ms por guardado reproducido (14-dic-2026, docs/RENDIMIENTO.md).
	if not compartir:
		return leyes.duplicate(true)
	var c := leyes.duplicate()
	if c.has("tipos_ley"):
		c["tipos_ley"] = (leyes["tipos_ley"] as Array).duplicate(true)
	return c


static func partido_nuevo(partido: Dictionary, leyes: Dictionary) -> Dictionary:
	## Copia del partido de una partida nueva como la empieza la interfaz (Main._iniciar_campana): con la etapa previa (§DZ) y la semana del
	## partido (§ER) si están activas en leyes.json. La usa el desafío de la semana para reconstruir el partido de un código; debe calzar con
	## Main (tests/test_desafio_reporte_compartir.gd lo compara con una partida de desafío empezada desde el menú).
	var p := partido.duplicate(true)
	var previa: Dictionary = leyes.get("etapa_previa", {})
	p["previa"] = bool(previa.get("activo", false))
	p["semana_partido"] = bool(p["previa"]) and bool(previa.get("semana_partido", {}).get("activo", false))
	return p


static func crear(datos: Dictionary, semilla: int, partido: Dictionary, compartir_leyes := false) -> MotorTurno:
	## Crea una partida lista para jugar: motor armado, partido aplicado y primer turno iniciado (`compartir_leyes`: ver armar).
	datos = DatosAntes.para(datos, partido)  # una partida de antes sigue con los datos de entonces
	var esc: Variant = EstadoSimulacion.normalizar(partido.get("escenario"))  # normalizado como el partido del guardado: replay idéntico
	if partido.has("escenario") and (not Escenario.hay(esc) or not Escenario.errores(esc, datos, false).is_empty()):
		partido = partido.duplicate()
		partido.erase("escenario")  # vacío o inseguro (§FD): no se aplica y el guardado no dice que lo trae
		esc = null
	if InicioEscenario.es_gobierno(esc) or (esc is Dictionary and EscenarioCamaras.es_sin(esc)):  # sin Congreso: no hay candidaturas parlamentarias
		partido = InicioEscenario.sin_etapa_previa(partido)  # empieza en el gobierno (§FD, Fase 4): sin etapa previa que preparar
	esc = EscenarioEventos.para_partido(esc, partido, datos["leyes"])  # partida corta: los hechos caben en su gobierno (el guardado lleva el original)
	var motor := armar(datos, semilla, compartir_leyes, esc)
	partido = GeneradorPartido.con_tope_senado(partido, int(motor.catalogo_leyes["hemiciclo"]["total_senadores"]))  # bancada ≤ Senado de la época
	motor.aplicar_partido_inicial(partido)
	ReglasGuardado.catalogo(motor)
	InicioEscenario.aplicar(motor, esc)  # gabinete sugerido y, si el escenario lo pide, semana 1 de gobierno como tras ganar la elección
	DesafioSemanal.aplicar_choque(motor, partido)  # desafío de la semana: empuje económico guardado en el partido (sin desafío no hace nada)
	CarreraMoneda.al_crear(motor)  # §R23: si la vida ya pasó por La Moneda, su legado y la reforma vigente (sin partido.previo no hace nada)
	CarreraHerencia.al_crear(motor)  # puntos de habilidad por tus estudios y tu carrera (sin partido.vida.habilidad no hace nada)
	ModoHistoria.aplicar_inicio(motor, partido)  # modo historia: empieza gobernando, con la economía y las obras del escenario (sin «historia» no hace nada)
	motor.iniciar_turno()
	return motor


static func cargar(datos: Dictionary, guardado: Dictionary, instantanea: Dictionary = {}, huella_datos: String = "", sha_guardado: String = "") -> MotorTurno:
	## Continúa un guardado: con una instantánea válida (ver Instantanea) restaura el estado directamente; si no, reproduce el historial.
	if not ValidarGuardado.guardado_valido(guardado):
		return null
	if Instantanea.vale_para(instantanea, huella_datos, sha_guardado):
		return Instantanea.restaurar(datos, int(guardado["semilla"]), instantanea)
	return reproducir(datos, guardado)


static func migrar(datos: Dictionary, guardado: Dictionary) -> Dictionary:
	## §R9 (revisión del 22-dic-2026): continúa un guardado de OTRA versión de los datos (otra huella) en vez de descartarlo. Reproduce el
	## historial con los datos nuevos y deja fuera las decisiones que ya no aplican. {motor, total, perdidas: Array, semana_original,
	## etapa_original, fijadas} o {} si el guardado no tiene la forma válida. El llamador guarda de nuevo con la huella actual: desde ahí la partida es
	## un guardado normal (las entradas que quedan se reproducen igual con estos datos: cada rechazo es una acción que no cambió nada).
	if not ValidarGuardado.guardado_valido(guardado):
		return {}
	var motor := _crear_para_reproducir(datos, guardado)
	var originales := _elecciones_originales(guardado["entradas"], int(datos["leyes"]["hemiciclo"]["semanas_balotaje"]))
	var perdidas := _aplicar_entradas(motor, guardado["entradas"], true, originales)
	_terminar_reproduccion(motor)
	var fijadas := 0  # §R9b: elecciones que con los datos nuevos habrían salido distinto y conservaron el resultado del guardado
	for e in motor.estado.entradas:
		fijadas += 1 if String(e["tipo"]) == "eleccion" and e.has("fijar") else 0
	return {"motor": motor, "total": (guardado["entradas"] as Array).size(), "perdidas": perdidas, "fijadas": fijadas}


static func reproducir(datos: Dictionary, guardado: Dictionary) -> MotorTurno:
	## Reconstruye la partida exacta desde semilla + partido + entradas del jugador.
	if not ValidarGuardado.guardado_valido(guardado):
		return null  # guardado con otra forma: se descarta antes de tocar el motor
	var motor := _crear_para_reproducir(datos, guardado)
	_aplicar_entradas(motor, guardado["entradas"], false)
	_terminar_reproduccion(motor)
	return motor


static func _crear_para_reproducir(datos: Dictionary, guardado: Dictionary) -> MotorTurno:
	## Motor con semilla y partido del guardado (con las migraciones de versión), listo para aplicar el historial.
	var partido: Dictionary = guardado["partido"]
	if int(guardado["version"]) < ValidarGuardado.VERSION_ETAPA_PREVIA and partido.has("previa"):
		partido = partido.duplicate(true)
		partido.erase("previa")  # migración: un guardado de versión ≤ 12 empieza en la campaña con candidaturas automáticas
	if int(guardado["version"]) < ValidarGuardado.VERSION_SEMANA_PARTIDO and partido.has("semana_partido"):
		partido = partido.duplicate(true)
		partido.erase("semana_partido")  # migración desde la 17: sin semana del partido, mismo calendario de la etapa previa que antes (§ER)
	partido = ReglasGuardado.marcar(partido, int(guardado["version"]))  # una partida de antes sigue con las reglas de entonces
	var motor := crear(datos, int(guardado["semilla"]), partido, true)  # sin copiar las leyes: copiarlas (y liberarlas) costaba ~5 ms por guardado
	motor.economia.diferir_informe = true  # los informes de las semanas que se reproducen no se muestran: solo el de la última se completa (§EX)
	return motor


static func _terminar_reproduccion(motor: MotorTurno) -> void:
	motor.economia.diferir_informe = false
	motor.fx.motivos_activos = true
	for ev in motor.ultimos_eventos:
		if ev.has("informe"):
			motor.economia.completar_informe(ev["informe"])
			ev["descripcion"] = motor.economia.descripcion_informe(ev["informe"])


static func _elecciones_originales(entradas: Array, semanas_balotaje: int) -> Dictionary:
	## §R9b: resultado que tuvo cada elección presidencial en la versión que hizo el guardado, deducido de lo que el jugador hizo después:
	## {índice de la entrada: "electo" | "balotaje" | "derrota"}. Otra votación en la misma campaña (antes de un «continuar») o una acción
	## de campaña («camp», en 0.9.5 solo en la etapa de campaña) después de votar = segunda vuelta; una acción que en 0.9.5 solo existía
	## gobernando (_SOLO_GOBIERNO), más cierres que las semanas de la segunda vuelta o un cierre tras la segunda vuelta = electo; un
	## «continuar» sin ningún cierre después de votar = derrota (la carrera siguió en la oposición). Si no se puede saber (se guardó justo
	## al votar), esa elección no se fija.
	var res := {}
	var votos: Array[int] = []  # elecciones de la campaña en curso
	for i in range(entradas.size() + 1):
		var tipo := String(entradas[i]["tipo"]) if i < entradas.size() else "continuar"
		if tipo == "eleccion":
			if not votos.is_empty():
				res[votos[-1]] = "balotaje"
			votos.append(i)
		elif tipo == "continuar" and not votos.is_empty():
			var ultima := votos[-1]
			var cierres := 0
			var gobierna := false
			var campana := false
			for j in range(ultima + 1, i):
				var t := String(entradas[j]["tipo"])
				cierres += 1 if t == "cerrar" else 0
				gobierna = gobierna or t in _SOLO_GOBIERNO
				campana = campana or t == "camp"
			if gobierna or cierres > semanas_balotaje or (votos.size() > 1 and cierres > 0):
				res[ultima] = "electo"
			elif campana and votos.size() == 1:
				res[ultima] = "balotaje"  # se guardó en plena segunda vuelta, antes de votarla
			elif cierres == 0 and i < entradas.size():
				res[ultima] = "derrota"  # un «continuar» de verdad (no el fin del guardado) justo tras votar
			votos.clear()
	return res


static func _aplicar_entradas(motor: MotorTurno, entradas: Array, tolerante: bool, originales: Dictionary = {}) -> Array:
	## Aplica el historial con el mismo código que usa la interfaz. Con `tolerante` (migración a datos nuevos, §R9) devuelve las entradas
	## que el motor rechazó (no las anotó): una carta que ya no está en la mano, un evento que no salió, una elección que ya pasó.
	## `originales` (§R9b, solo al migrar): resultado de cada elección en la versión anterior, que se conserva aunque ahora saliera otro.
	var perdidas: Array = []
	var ultimo_cierre := entradas.size() - 1
	while ultimo_cierre >= 0 and String(entradas[ultimo_cierre]["tipo"]) != "cerrar":
		ultimo_cierre -= 1
	motor.fx.motivos_activos = ultimo_cierre < 0  # los motivos se vacían en cada cierre: solo cuentan desde el último (§EX)
	var est := motor.estado  # el mismo objeto durante toda la partida
	for i in range(entradas.size()):
		var e: Dictionary = entradas[i]
		if i == ultimo_cierre:
			motor.fx.motivos_activos = true
		var n_ent := est.entradas.size()
		var tipo := String(e["tipo"])
		match tipo:
			"jugar":
				motor.cartas.jugar_carta(int(e["idx"]), String(e["ministro"]), String(e["region"]), bool(e.get("delegada", false)))
			"cerrar":
				# después de «jugar», la entrada más frecuente: el match compara los tipos en orden (§EX)
				motor.terminar_turno()
			"decision":
				motor.eventos.decidir(String(e["evento"]), int(e["idx"]))
			"ext":
				motor.mod.reproducir(e)
			"gabinete":
				motor.elegir_gabinete(e["ids"])
			"asesor":
				if String(e["accion"]) == "contratar":
					motor.contratar_asesor(String(e["id"]))
				else:
					motor.despedir_asesor(String(e["id"]))
			"coalicion":
				if String(e["accion"]) == "unirse":
					motor.unirse_coalicion(String(e["id"]))
				else:
					motor.salir_coalicion(String(e["id"]))
			"cuota":
				if bool(e["quitar"]):
					motor.quitar_cuota(String(e["id"]), String(e["clase"]), String(e["valor"]))
				else:
					motor.asignar_cuota(String(e["id"]), String(e["clase"]), String(e["valor"]))
			"meta":
				motor.buscar_meta(String(e["meta"]))
			"sector":
				motor.ajustar_sector(String(e["sector"]), int(e["dir"]))
			"errores":
				motor.reducir_errores()
			"acelerar":
				motor.acelerar_proyecto(int(e["idx"]))
			"aprobar_propuesta":
				motor.aprobar_propuesta(String(e["prop"]), String(e["variante"]), String(e["region"]), e.get("custom", {}), e.get("nombres", {}))
			"presentar":
				motor.agenda.presentar(String(e["carta"]), String(e["urgencia"]), String(e["ministro"]), bool(e["delegar"]), String(e["region"]))
			"reingresar":
				motor.agenda.reingresar_reducida(String(e["carta"]), String(e["urgencia"]))
			"sectra":
				motor.impulsar_proyecto(String(e["pid"]))
			"continuar":
				var r_c := motor.mandato.continuar_segundo_mandato() if bool(e.get("segundo", false)) else motor.continuar_carrera(bool(e.get("fecha", false)), bool(e.get("previa", false)))  # §EF punto 1; §R22: un guardado anterior no salta la fecha
				if bool(r_c["ok"]):
					motor.iniciar_turno()
			"recompensa":
				motor.recompensa.cobrar()
			"camp":
				motor.mod.campana.reproducir(e)
			"opo":
				motor.oposicion.actuar(String(e["accion"]), String(e["id"]))
			"adp":
				motor.mod.adp.reproducir(e)
			"red":
				motor.redes.interactuar(int(e["idx"]), String(e["accion"]))
			"bala":
				motor.balas.usar(String(e["id"]), int(e["objetivo"]), bool(e["reducida"]))
			"presupuesto":
				if String(e["accion"]) == "asignar":
					motor.presupuesto.asignar(String(e["slot"]), String(e["nivel"]), e["prio"])
				else:
					motor.presupuesto.fijar_prioridades(String(e["slot"]), e["prio"])
			"ley_presupuestos":
				motor.mod.ley_presupuestos.presentar(String(e["orientacion"]), e["retiros"], e["ajustes"])
			"canje_promesa":
				motor.mod.canje.canjear(int(e["idx"]), String(e["carta"]), String(e["pago"]))
			"partido_org":
				motor.mod.partido.actuar(String(e["accion"]), String(e["region"]), String(e["valor"]))
			"pacto":
				motor.mod.previa.pactar(String(e["id"]), String(e["accion"]) == "firmar")
			"inscribir":
				motor.mod.previa.inscribir(String(e["region"]), int(e["mujeres"]), int(e["hombres"]))
			"listas":
				motor.mod.previa.listas(String(e["accion"]))
			"eleccion":
				var fj: Variant = e.get("fijar", originales.get(i, ""))  # §R9b: un guardado migrado conserva el resultado de su versión
				var r := motor.resolver_eleccion_presidencial(fj if fj is String else "")
				if bool(r["electo"]) or bool(r["balotaje"]):
					motor.iniciar_turno()
		if est.entradas.size() == n_ent:  # el motor no la anotó (las réplicas «ext» de los módulos nunca se anotan solas)
			if tolerante and tipo != "ext":  # el resto se anota sola cuando aplica: si no, con los datos nuevos ya no aplicó
				perdidas.append(e)  # migración (§R9): con datos nuevos la acción ya no aplica; no se repite ni se guarda
			else:
				est.registrar_entrada(tipo, e)  # se anota tal cual, así guardar después de cargar no la pierde
	return perdidas
