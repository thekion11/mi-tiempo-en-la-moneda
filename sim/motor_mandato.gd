class_name MotorMandato
extends RefCounted
## Fin de mandato: legado (promesas de campaña), crisis y puntaje. Delegado de MotorTurno.

var _ref: WeakRef  # referencia débil: evita el ciclo RefCounted motor <-> mandato
var m: MotorTurno:
	get:
		return _ref.get_ref() as MotorTurno


func _init(p_motor: MotorTurno) -> void:
	_ref = weakref(p_motor)

func evaluar_legado() -> void:
	## En los turnos de evaluación del legado, cobra capital y aprobación por cada promesa pendiente. §R7: con legado › gradual, el cobro
	## se reparte en las `cuotas` semanas que terminan en el turno de evaluación (aviso en ExigenciaGobierno), con tope, y cada semana cuenta
	## solo las promesas aún pendientes. La del último turno se cobra de una vez: repartida al final podía tumbar al gobierno.
	var _m: MotorTurno = _ref.get_ref()  # una sola resolución de la referencia débil por llamada (cada acceso a `m` cuesta ~0,5 us)
	var lg: Dictionary = _m.catalogo_leyes["legado"]
	var gr: Dictionary = lg.get("gradual", {})
	var turno := _m.estado.turno_actual
	var antes := maxi(1, int(gr.get("cuotas", 1)))  # ninguna evaluación cobra más de estas semanas antes de su turno
	for t in turnos_legado():
		if turno > int(t) or turno <= int(t) - antes: continue  # lo común: esta semana no toca (= la condición de abajo, sin calcular el largo del mandato)
		var cuotas := antes if int(t) < turnos_mandato() else 1  # la del cierre del mandato, de una vez: ya no puede tumbar al gobierno
		if turno <= int(t) - cuotas or turno > int(t) or _m.estado.legado_evaluado.has(int(t)):
			continue
		var pend := _m.estado.promesas_pendientes().size()
		var peso := AmbicionPromesas.peso_pendientes(_m)  # §R13: cada pendiente cuesta según su ambición (mediana = 1)
		if pend > 0:
			var cap := minf(float(lg["penal_capital"]) * peso, float(gr.get("tope_capital", INF))) / cuotas
			var apr := minf(float(lg["penal_aprobacion"]) * peso, float(gr.get("tope_aprobacion", INF))) / cuotas
			_m.fx.sumar_ind("capital", -cap, "metas de legado sin cumplir")
			_m.fx.delta_aprobacion(-apr, "")
			_m.fx.anotar("aprobacion", "metas de legado sin cumplir", -apr)
		if turno == int(t):
			_m.estado.legado_evaluado.append(turno)
			_m.estado.registrar_accion("legado_evaluado", {"pendientes": pend})


func turnos_legado() -> Array:
	## Turnos de evaluación del legado de este mandato (la partida corta lo mide en su última semana).
	var _m: MotorTurno = _ref.get_ref()
	if es_corta(): return [turnos_mandato()]
	return _m.catalogo_leyes["legado"]["turnos_evaluacion"]


func es_corta() -> bool:
	## true si la partida es corta (partido.duracion = «corta»; data/leyes.json › partida_corta).
	var _m: MotorTurno = _ref.get_ref()  # una sola resolución de la referencia débil por llamada (§EX)
	return String(_m.estado.partido.get("duracion", "")) == "corta" and _m.catalogo_leyes.has("partida_corta")


func turnos_mandato() -> int:
	## Semanas de gobierno del mandato: las de la partida corta o duracion_mandato_dias / dias_por_turno.
	var _m: MotorTurno = _ref.get_ref()  # una sola resolución de la referencia débil por llamada (§EX)
	var normal := int(_m.catalogo_leyes["hemiciclo"]["duracion_mandato_dias"]) / _m.estado.dias_por_turno
	if _m.estado.partido.has("duracion") and es_corta(): return mini(int(_m.catalogo_leyes["partida_corta"]["semanas_gobierno"]), normal)  # un gobierno de época más corto que la partida corta dura lo suyo (calendario.fin_mandato, R2-epocas_cascara)
	return normal


func evaluar_crisis() -> void:
	## Cuenta las semanas con aprobación bajo el umbral y termina el gobierno por crisis al completar la racha.
	var _m: MotorTurno = _ref.get_ref()  # una sola resolución de la referencia débil por llamada (cada acceso a `m` cuesta ~0,5 us)
	var d: Dictionary = _m.catalogo_leyes["dinamica"]
	if float(_m.estado.indicadores.get("aprobacion", 0.0)) < _m.piso.umbral_crisis(float(d["umbral_crisis_aprobacion"])):  # con piso alto, la crisis se mide sobre el voto blando
		_m.estado.semanas_en_crisis += 1
	else:
		_m.estado.semanas_en_crisis = 0
	if _m.estado.semanas_en_crisis >= int(d["semanas_crisis_para_caida"]):
		finalizar("crisis")
	EscenarioFinales.evaluar(_m)  # finales históricos evitables de un escenario de época (golpe, guerra civil, renuncia, plebiscito)


func calcular_puntaje() -> int:
	## Puntaje del mandato: aprobación, legado, obras, fiscal y capital con los pesos de leyes.json.
	var _m: MotorTurno = _ref.get_ref()  # una sola resolución de la referencia débil por llamada (cada acceso a `m` cuesta ~0,5 us)
	var p: Dictionary = _m.catalogo_leyes["puntaje"]
	return roundi(_m.estado.ind("aprobacion") * float(p["peso_aprobacion"]) + fraccion_legado() * float(p["peso_legado"])
			+ float(mini(obras_periodo(), int(p["obras_tramo"]))) * float(p["peso_obras"]) + float(maxi(0, obras_periodo() - int(p["obras_tramo"]))) * float(p.get("peso_obras_extra", p["peso_obras"]))
			+ _m.estado.ind("fiscal") * float(p["peso_fiscal"]) + _m.estado.ind("capital") * float(p["peso_capital"]))


func obras_periodo() -> int:
	## Obras terminadas en el periodo actual (sin las de gobiernos anteriores de la carrera).
	var e := (_ref.get_ref() as MotorTurno).estado
	return maxi(0, e.obras_terminadas.size() - int(e.extra.get("obras_base", 0)) - LineasLibres.obras_menores(e, int(e.extra.get("obras_base", 0))))


func fraccion_legado() -> float:
	## Proporción de promesas cumplidas (0 a 1). Sin promesas, legado reducido: legado.fraccion_sin_promesas (§ED, «1 reducido»).
	var _m: MotorTurno = _ref.get_ref()  # una sola resolución de la referencia débil por llamada (§EX)
	var e := _m.estado
	var total := e.promesas_campana.size()
	if total == 0:
		return float(_m.catalogo_leyes["legado"].get("fraccion_sin_promesas", 0.0))
	return float(total - e.promesas_pendientes().size()) / float(total)


func finalizar(motivo: String) -> void:
	## Cierra el periodo con un motivo (fin de mandato o crisis), fija el resultado y el puntaje.
	var _m: MotorTurno = _ref.get_ref()  # una sola resolución de la referencia débil por llamada (cada acceso a `m` cuesta ~0,5 us)
	_m.estado.etapa = motivo
	caducar_tramites()  # lo que quedó sin votar no cuenta: ni para el puntaje ni para la reelección
	_m.estado.resultado_final = {"motivo": motivo, "puntaje": calcular_puntaje(), "turnos": _m.estado.turno_actual,
			"aprobacion": snappedf(_m.estado.ind("aprobacion"), 0.01), "obras": obras_periodo(),
			"promesas_pendientes": _m.estado.promesas_pendientes().size()}
	_m.estado.registrar_accion("fin", _m.estado.resultado_final)


func hitos(maximo: int = 8) -> Array[Dictionary]:
	## Resumen de sesión: hitos del registro de acciones (solo lectura): [{turno, texto, nota}] en orden cronológico, los más recientes si hay muchos.
	var _m: MotorTurno = _ref.get_ref()  # una sola resolución de la referencia débil por llamada (§EX)
	var res: Array[Dictionary] = []
	var primera_ley := false
	for a in _m.estado.registro_acciones:
		var d: Dictionary = a["detalle"]
		var texto := ""
		match String(a["tipo"]):
			"eleccion_presidencial":
				texto = "Ganaste la elección con %s %% de apoyo." % _dec(d["voto_final"]) if bool(d["electo"]) else ("Pasaste a segunda vuelta con %s %%." % _dec(d["voto_final"]) if bool(d["balotaje"]) else "Perdiste la elección con %s %% de apoyo." % _dec(d["voto_final"]))
			"votacion":
				if bool(d["aprobada"]) and not primera_ley:
					primera_ley = true
					texto = "Primera ley aprobada en el Congreso."
			"obra_terminada":
				texto = "" if FinEpoca.antigua(_m) else "Se inauguró: %s." % String(d["nombre"])  # antes de 1990, sin obras con nombre de hoy
			"coalicion_ruptura":
				texto = "Un partido aliado rompió con tu gobierno."
			"escandalo_ministro":
				texto = "Escándalo ministerial."
			"meta":
				texto = "Cumpliste una meta interna."
		if texto != "":
			res.append({"turno": int(a["turno"]), "texto": texto, "nota": EleccionFijada.nota(d)})  # nota: §R9b, resultado conservado
	return res.slice(maxi(0, res.size() - maximo)) if res.size() > maximo else res


func sucesion() -> String:
	var _m: MotorTurno = _ref.get_ref()  # una sola resolución de la referencia débil por llamada (cada acceso a `m` cuesta ~0,5 us)
	## Texto de la sucesión presidencial (solo mandato completo): depende de la aprobación final; umbrales en data/leyes.json «sucesion».
	## Con la reforma de reelección aprobada no hay sucesión que anunciar: la decide tu campaña de reelección o tu segundo mandato.
	if _m.estado.etapa != "fin_mandato" or _m.mod.reeleccion.podra_postular() or FinEpoca.antigua(_m):  # época antes de 1990: sin sucesión de hoy
		return ""
	var c: Dictionary = _m.catalogo_leyes["sucesion"]  # §R22: en la zona reñida el resultado ya no queda abierto (SucesionCarrera)
	var ap := _m.estado.ind("aprobacion")
	return String(c["textos"][("renida_" if ap >= float(c["umbral_renida"]) and ap < float(c["umbral_gana"]) else "") + ("gana" if SucesionCarrera.sector_propio(_m) else "pierde")])


func epilogo() -> Dictionary:
	## Final variado (solo texto, no toca el estado): con leyes.json › desenlaces, el de Desenlaces (varios ejes del periodo, relato y destinos,
	## 14-dic-2026); si no, el primer epílogo de data/leyes.json «finales» cuyas condiciones se cumplen.
	var _m: MotorTurno = _ref.get_ref()  # una sola resolución de la referencia débil por llamada (§EX)
	if Desenlaces.activo(_m.catalogo_leyes):
		return Desenlaces.calcular(_m)
	var e := _m.estado
	var total := e.promesas_campana.size()
	var legado := fraccion_legado()
	for f in _m.catalogo_leyes["finales"]["lista"]:
		if String(f["motivo"]) != e.etapa:
			continue
		if f.has("carta_ejecutada") and not e.cartas_ejecutadas.has(String(f["carta_ejecutada"])):
			continue
		if f.has("promesas_max") and total > int(f["promesas_max"]):
			continue
		if f.has("aprobacion_min") and e.ind("aprobacion") < float(f["aprobacion_min"]):
			continue
		if f.has("aprobacion_max") and e.ind("aprobacion") > float(f["aprobacion_max"]):
			continue
		if f.has("obras_min") and obras_periodo() < int(f["obras_min"]):
			continue
		if f.has("legado_min") and legado < float(f["legado_min"]):
			continue
		if f.has("fiscal_min") and e.ind("fiscal") < float(f["fiscal_min"]):
			continue
		if f.has("fiscal_max") and e.ind("fiscal") > float(f["fiscal_max"]):
			continue
		if f.has("tramo_min") and not LegadoCarrera.alcanza({"resultado": e.etapa, "puntaje": int(e.resultado_final.get("puntaje", calcular_puntaje()))}, String(f["tramo_min"]), _m.catalogo_leyes["legado_carrera"]):
			continue  # el epílogo no contradice el tramo de legado que la pantalla de fin muestra al lado
		return f
	return {"id": "", "titulo": "Fin de partida", "texto": ""}


func continuar_carrera(con_fecha: bool = true, con_previa: bool = true) -> Dictionary:
	## Tras un fin de periodo (mandato completo, caída del gobierno o derrota electoral) la carrera sigue: oposición, o campaña de reelección
	## si la Constitución se reformó durante el gobierno. Se registra para el replay; el llamador inicia el turno (iniciar_turno).
	var e := (_ref.get_ref() as MotorTurno).estado
	if not (e.etapa in ["fin_mandato", "crisis", "derrota_electoral"]):
		return {"ok": false, "razon": "periodo_en_curso"}
	var previa := e.etapa
	var postula := previa == "fin_mandato" and (_ref.get_ref() as MotorTurno).mod.reeleccion.permite_postular(); (_ref.get_ref() as MotorTurno).mod.reeleccion.al_continuar(previa)  # §R19: racha y tope
	PreviaCiclos.al_continuar(_ref.get_ref(), con_fecha, con_previa)  # entrada «continuar» (27-dic: con «previa», etapa previa corta en cada campaña)
	SucesionCarrera.al_continuar(_ref.get_ref(), con_fecha)  # §R22: sucesor y fecha
	ActaLegado.guardar(_ref.get_ref() as MotorTurno)  # §R15: «El Chile que dejaste» (antes de cerrar el periodo: lee el estado final)
	e.carrera.append(Expresidente.entrada_carrera(e, previa))  # §R21: con lo que sumó o restó la etapa de expresidente, si la jugaste
	if previa == "derrota_electoral":
		_castigo_derrota()
	var turnos_jugados := e.turno_actual if previa == "crisis" else e.turno_actual - 1  # al caer por crisis el turno no avanzó: esa semana también se jugó
	var dias := 0 if previa == "derrota_electoral" else turnos_jugados * e.dias_por_turno
	_abrir_periodo("campana" if postula and not bool(e.extra.get("reeleccion_derogada", false)) else "oposicion", dias)
	return {"ok": true, "etapa": e.etapa}


func _castigo_derrota() -> void:
	## §R9: perder cuesta. Según el margen de la derrota, la campaña siguiente parte con menos aprobación (campana_r9.derrota) y la
	## oposición empieza con el partido revuelto (cohesión). Antes, tras perder se ganaba la siguiente elección 33 de 36 veces.
	var _m: MotorTurno = _ref.get_ref()
	var e := _m.estado
	var der: Dictionary = _m.catalogo_leyes.get("campana_r9", {}).get("derrota", {})
	if der.is_empty():
		return
	var margen := maxf(0.0, float(e.ultima_eleccion.get("umbral", 0.0)) - float(e.resultado_final.get("voto_final", 0.0)))
	e.extra["castigo_derrota"] = minf(float(der["castigo_base"]) + float(der["castigo_por_punto"]) * margen, float(der["castigo_max"]))
	e.extra["cohesion_derrota"] = float(der["cohesion_oposicion"])


func puede_segundo_mandato() -> bool:
	## §EF punto 1: ¿se ofrece seguir gobernando? Mandato completo, reforma de reelección aprobada, aprobación final alta y sin pasar el tope de mandatos seguidos.
	var _m: MotorTurno = _ref.get_ref()  # una sola resolución de la referencia débil por llamada (§EX)
	var e := _m.estado
	var c: Dictionary = _m.catalogo_leyes["segundo_mandato"]
	return e.etapa == "fin_mandato" and _m.mod.reeleccion.permite_postular() and e.ind("aprobacion") >= float(c["aprobacion_min"])  # §R19: tope de la versión elegida


func continuar_segundo_mandato() -> Dictionary:
	## Segundo mandato en la misma partida (§EF punto 1): 208 semanas más de gobierno, sin campaña, con el mismo gabinete, partido e
	## indicadores. Se registra como entrada «continuar» con «segundo»; el llamador inicia el turno (iniciar_turno).
	var e := (_ref.get_ref() as MotorTurno).estado
	if not puede_segundo_mandato():
		return {"ok": false, "razon": "sin_segundo_mandato"}
	e.registrar_entrada("continuar", {"segundo": true})
	ActaLegado.guardar(_ref.get_ref() as MotorTurno)  # §R15
	e.carrera.append({"ciclo": e.ciclo, "resultado": "fin_mandato", "puntaje": int(e.resultado_final.get("puntaje", 0)),
			"aprobacion": snappedf(e.ind("aprobacion"), 0.01), "turnos": e.turno_actual})
	e.extra["mandatos_seguidos"] = int(e.extra.get("mandatos_seguidos", 1)) + 1
	_abrir_periodo("gobierno", (e.turno_actual - 1) * e.dias_por_turno); LegadoGobierno.al_asumir(_ref.get_ref() as MotorTurno)  # §R14b: deuda heredada
	return {"ok": true, "etapa": e.etapa}


func amanecer_oposicion() -> void:
	var _m: MotorTurno = _ref.get_ref()  # una sola resolución de la referencia débil por llamada (cada acceso a `m` cuesta ~0,5 us)
	## Cada semana de oposición: el gobierno rival se mueve (camino aleatorio hacia su media) y tu aprobación converge a un ancla que sube si el rival lo hace mal.
	var o: Dictionary = _m.catalogo_leyes["oposicion"]
	var rival := _m.estado.ind("rival")
	_m.fx.sumar_ind("rival", (float(_m.estado.extra.get("rival_media", o["rival_media"])) - rival) * float(o["rival_reversion"]) + _m.rng.randf_range(-float(o["rival_ruido"]), float(o["rival_ruido"])))
	var ancla := float(o["ancla_base"]) + float(o["peso_rival"]) * (50.0 - _m.estado.ind("rival"))
	if _m.regiones.pesos.is_empty():
		_m.fx.sumar_ind("aprobacion", (ancla - _m.estado.ind("aprobacion")) * float(o["reversion_aprobacion"]))
	else:  # por regiones, como en el gobierno: si solo se moviera la cifra nacional, la siguiente carta la recalcularía desde las regiones y el ajuste se perdería
		_m.regiones.revertir(_m.estado, ancla, float(o["reversion_aprobacion"]), float(_m.catalogo_leyes["dinamica"].get("sesgo_regional_persistente", 0.0)))
	_m.oposicion.amanecer()


func cerrar_oposicion() -> void:
	## Terminadas las semanas de oposición empieza la campaña siguiente (cierre automático dentro de cerrar_turno). §R13: antes, tu partido
	## vota sus primarias internas (PrimariasPartido); si las pierdes, el periodo cierra como una derrota y la carrera sigue en otra oposición.
	var _m: MotorTurno = _ref.get_ref()
	if PrimariasPartido.aplica(_m):
		var pr := PrimariasPartido.resolver(_m)
		if not bool(pr["gana"]):
			var e := _m.estado
			e.dias_carrera += e_dias_oposicion() + PreviaCiclos.semanas_de_la_oposicion(_m) * e.dias_por_turno  # continuar_carrera no suma días tras una derrota: los de esta oposición (y las semanas que iban a la etapa previa) se suman aquí
			e.ultima_eleccion = {"primarias": true, "umbral": float(pr["umbral"]), "voto_final": float(pr["voto"]), "retador": String(pr["retador"])}
			e.etapa = "derrota_electoral"
			e.resultado_final = {"motivo": "derrota_electoral", "primarias": true, "voto_final": float(pr["voto"]), "puntaje": 0}
			return
	PreviaCiclos.abrir_campana(_m, e_dias_oposicion(), SucesionCarrera.saltar(_m))  # §R22: la campaña parte cuando toca la primera vuelta (27-dic: con su etapa previa corta antes)


func e_dias_oposicion() -> int:
	## Días jugados en el periodo actual (turnos jugados por días por turno).
	var _m: MotorTurno = _ref.get_ref()  # una sola resolución de la referencia débil por llamada (§EX)
	return (_m.estado.turno_actual - 1) * _m.estado.dias_por_turno


func caducar_tramites() -> void:
	## El trámite legislativo muere con el periodo: los proyectos sin votar dejan de contar como ejecutados (una reforma en trámite no es una
	## reforma aprobada) y sus consecuencias programadas se anulan; la ley puede volver a presentarse en otro gobierno.
	var _m: MotorTurno = _ref.get_ref()  # una sola resolución de la referencia débil por llamada (§EX)
	var e := _m.estado
	for p in e.proyectos_ley + e.agenda:
		_m.agenda.anular_carta(String(p["carta_id"]))
	e.proyectos_ley.clear()
	e.agenda.clear()


func _abrir_periodo(etapa: String, dias_cerrados: int) -> void:
	var _m: MotorTurno = _ref.get_ref()  # una sola resolución de la referencia débil por llamada (cada acceso a `m` cuesta ~0,5 us)
	var e := _m.estado
	var previa := e.etapa
	e.dias_carrera += dias_cerrados
	e.ciclo += 1
	e.etapa = etapa
	e.turno_actual = 1
	e.dia_actual = 1
	e.resultado_final = {}; RelojPeriodos.marcar(e)
	e.encuestas.clear()  # cada periodo parte con su propio historial de encuestas
	e.ronda_electoral = 1
	e.promesas_campana.clear()
	e.decisiones.clear()
	e.semanas_en_crisis = 0
	e.legado_evaluado.clear()
	e.extra["obras_base"] = e.obras_terminadas.size()  # las obras de periodos anteriores no cuentan para el puntaje ni los finales de este (revisión 16-dic, C3)
	caducar_tramites()
	e.presupuesto = {}  # los extras y sus esperas se medían en semanas del periodo cerrado
	if etapa == "oposicion":
		e.pendientes.clear()  # las consecuencias programadas en el gobierno (o la campaña perdida) no caen en la oposición
	for st in e.sectra.values():  # un estudio o una obra de SECTRA en curso termina al empezar el periodo (su plazo era del calendario anterior)
		if int(st["hasta"]) > 0:
			st["hasta"] = e.dia_actual
	e.intermedias.clear()  # los gobernadores de un periodo no pesan en el siguiente (V3): sin elección nueva no hay ajuste regional ni noche electoral repetida
	if etapa == "campana":  # el ahorro de movimientos se conserva al cambiar de periodo (BL)  # nueva campaña: la aprobación vuelve a la base del partido, con parte de lo ganado antes
		var base := float(e.partido["indicadores_iniciales"]["aprobacion"]) + float(nivel()["aprobacion_inicial"])
		var legado := float(LegadoCarrera.resumen(e.carrera, _m.catalogo_leyes["legado_carrera"])["bono"])  # lo que dejaron tus gobiernos anteriores (§CQ)
		var castigo := float(e.extra.get("castigo_derrota", 0.0))  # §R9: la derrota anterior pesa en esta campaña
		e.extra.erase("castigo_derrota")
		e.indicadores["aprobacion"] = clampf(base + legado - castigo + float(_m.catalogo_leyes["oposicion"]["herencia_campana"]) * (e.ind("aprobacion") - base), 0.0, 100.0)
		for k in ["capital", "cohesion", "fiscal", "riesgo_ejecucion"]:  # el resto de los indicadores también vuelve a su punto de partida
			e.indicadores[k] = float(e.partido["indicadores_iniciales"][k])
		var camp: Dictionary = _m.catalogo_leyes["campana"]
		_m.regiones.inicializar(e, e.ind("aprobacion"), String(e.partido.get("region_bastion", "")), float(camp.get("bono_bastion", 0.0)), float(camp.get("variacion_regional_inicial", 0.0)))
	if etapa == "oposicion":
		e.indicadores["rival"] = float(_m.catalogo_leyes["oposicion"]["rival_inicial"])  # el nuevo gobierno parte con luna de miel
		_rival_de_periodo()
	elif etapa == "campana" and previa != "oposicion":  # campaña de reelección tras tu propio gobierno: no hay gobierno rival que juzgar (antes valía 0 y daba ~4 puntos de voto gratis)
		e.indicadores["rival"] = float(_m.catalogo_leyes["oposicion"]["rival_neutro"])
	e.registrar_accion("periodo_nuevo", {"etapa": etapa, "ciclo": e.ciclo})


func _rival_de_periodo() -> void:
	## §R9: el gobierno rival no es siempre igual de malo: su media varía por periodo (semilla y ciclo), y la derrota revuelve tu partido.
	var _m: MotorTurno = _ref.get_ref()
	var e := _m.estado
	var der: Dictionary = _m.catalogo_leyes.get("campana_r9", {}).get("derrota", {})
	if der.is_empty():
		return
	var u := float(Huella.fnv32("%d:rival_media:%d" % [e.semilla, e.ciclo]) % 10001) / 10000.0 * 2.0 - 1.0
	e.extra["rival_media"] = float(_m.catalogo_leyes["oposicion"]["rival_media"]) + u * float(der["rival_media_variacion"])
	if e.extra.has("cohesion_derrota"):
		e.indicadores["cohesion"] = clampf(e.ind("cohesion") + float(e.extra["cohesion_derrota"]), 0.0, 100.0)
		e.extra.erase("cohesion_derrota")


func nivel() -> Dictionary:
	## Preset de dificultad de la partida (PR-01): fácil, normal o difícil, según estado.partido["dificultad"]; sin dato usa el defecto.
	var _m: MotorTurno = _ref.get_ref()  # una sola resolución de la referencia débil por llamada (§EX)
	var d: Dictionary = _m.catalogo_leyes["dificultad"]
	return d["niveles"].get(String(_m.estado.partido.get("dificultad", d["defecto"])), d["niveles"][d["defecto"]])


func mult_gobierno(clave: String) -> float:
	## §DT-4: multiplicador de la dificultad en la etapa de gobierno (regen_capital, regen_fiscal, desgaste_cohesion); 1 si el preset no lo trae.
	return float((nivel().get("gobierno", {}) as Dictionary).get(clave, 1.0))


func resolver_eleccion(fijar: String = "") -> Dictionary:
	var _m: MotorTurno = _ref.get_ref()  # una sola resolución de la referencia débil por llamada (cada acceso a `m` cuesta ~0,5 us)
	## Vota (1ª vuelta: gana quien supera el umbral; si no, 2ª vuelta tras semanas_balotaje); `fijar` (§R9b, ver EleccionFijada) conserva el de un guardado migrado.
	var h: Dictionary = _m.catalogo_leyes["hemiciclo"]
	var umbral := float(h["umbral_victoria_presidencial"]) + float(nivel()["umbral_delta"])
	if _m.estado.ronda_electoral == 2:  # segunda vuelta: mayoría simple entre dos (revisión 16-dic, C1)
		umbral = float(h.get("umbral_victoria_balotaje", umbral))
	if not _m.estado.eleccion_pendiente(int(h["semanas_campana"])):  # solo se vota cuando la campaña terminó (nada se registra ni cambia)
		return {"ok": false, "electo": false, "balotaje": false, "ronda": _m.estado.ronda_electoral, "voto_final": 0.0, "umbral": umbral}
	var ruido := float(_m.catalogo_leyes["campana"]["ruido_eleccion"])
	var camp: Dictionary = _m.catalogo_leyes["campana"]
	var sin_prom := float(camp["penal_sin_promesas"]) if _m.estado.promesas_campana.size() < int(camp["min_promesas"]) else 0.0  # U3: sin compromisos pierdes votos
	var efecto_nemesis := _m.mod.nemesis.efecto_eleccion()  # el rival con nombre que dejó tu gobierno (r14): fuerte te resta, débil te suma
	var efecto_rival := efecto_rival_voto() + efecto_nemesis  # y el gobierno rival: débil te ayuda (con tope, §R9)
	var lim: Dictionary = _m.catalogo_leyes["limites_indicadores"]
	var cd := _m.mod.campana_dec  # §R9: huella de la campaña, rival de campaña y dificultad de la campaña
	var desplaza := _m.rng.randf_range(-ruido, ruido) - sin_prom + efecto_rival + cd.ajuste_voto()  # choque nacional (una sola tirada) − penalización + rival + huella: igual en todas las regiones
	var pisos: Dictionary = _m.piso.pisos()  # voto duro (D-BW): ninguna región vota por debajo de su piso ideológico
	var voto_final := clampf(maxf(_m.estado.ind("aprobacion") + desplaza + cd.equivalente_nacional(), _m.piso.nacional()), float(lim["min"]), float(lim["max"]))
	var detalle := {}
	if not _m.regiones.pesos.is_empty():  # desglose por región (peso = población); el voto nacional decide igual que antes: aprobación nacional + desplazamiento (= Σ peso · voto salvo topes por región)
		var ajuste_nacional := _m.estado.ind("aprobacion") - _m.regiones.promedio(_m.estado)  # lo que la aprobación nacional se aparte del promedio regional (en juego normal es 0) se reparte por igual
		var r_reg := float(camp.get("ruido_eleccion_regional", 0.0))  # 0 si la fila no existe en leyes.json (data/ congelado)
		detalle = VotoRegional.calcular(_m.regiones, cd.aprobacion_con_huella(_m.estado.aprobacion_regional), desplaza + ajuste_nacional, float(lim["min"]), float(lim["max"]), umbral, r_reg, _m.estado.semilla, _m.estado.ciclo, _m.estado.ronda_electoral, pisos)
		if r_reg > 0.0:
			voto_final = float(detalle["voto_nacional"])  # con ruido regional el voto es la suma ponderada por población; con 0 sigue el cálculo de siempre (idéntico bit a bit)
	var ronda := _m.estado.ronda_electoral
	var electo := voto_final >= umbral
	detalle["voto_final"] = voto_final
	detalle["voto_duro_nacional"] = minf(_m.piso.nacional(), voto_final)  # núcleo duro: el piso nacional; el resto del voto es blando
	detalle["voto_blando_nacional"] = voto_final - float(detalle["voto_duro_nacional"])
	detalle["umbral"] = umbral
	detalle["ronda"] = ronda
	if _m.mod.nemesis.rival_eleccion() != "":
		detalle["rival_nemesis"] = efecto_nemesis  # para la pantalla: cuánto pesó tu rival con nombre
	_m.estado.ultima_eleccion = detalle  # solo salida para la pantalla de la elección
	if ronda == 1 and detalle.has("regiones"):  # elección parlamentaria conjunta (#190): el Congreso sale de la 1ª vuelta
		var cong := elegir_congreso(detalle["regiones"])
		if not cong.is_empty():
			detalle["congreso"] = cong
			detalle["fondos_partido"] = _m.mod.partido.cobrar_fondos(cong)  # aporte estatal por voto (§EB)
	var balotaje := ronda == 1 and not electo and voto_final >= float(h["umbral_pasa_balotaje"])
	var fj := EleccionFijada.resolver(fijar, ronda, electo, balotaje)  # §R9b: [electo, balotaje, fijada]; sin `fijar`, lo votado
	electo = bool(fj[0])
	balotaje = bool(fj[1])
	EleccionFijada.registrar(_m.estado, fijar, bool(fj[2]), {"voto_final": voto_final, "umbral": umbral, "electo": electo, "ronda": ronda, "balotaje": balotaje, "promesas_registradas": _m.estado.promesas_campana.size()})
	if balotaje:
		_m.estado.ronda_electoral = 2
	elif electo:
		asumir_gobierno()
	else:
		_m.estado.etapa = "derrota_electoral"
		_m.estado.resultado_final = {"motivo": "derrota_electoral", "voto_final": voto_final, "puntaje": 0}
	return {"ok": true, "electo": electo, "balotaje": balotaje, "ronda": ronda, "voto_final": voto_final, "umbral": umbral, "regiones": detalle.get("regiones", []), "regiones_ganadas": int(detalle.get("regiones_ganadas", 0)), "gano_por": String(detalle.get("gano_por", "")), "total_habitantes_miles": float(detalle.get("total_habitantes_miles", 0.0)), "votos_estimados_miles": float(detalle.get("votos_estimados_miles", 0.0))}


func efecto_rival_voto() -> float:
	## Votos que te da (o quita) el gobierno rival en las campañas posteriores a la primera: peso_rival_voto · (rival_neutro − su aprobación),
	## con tope (§R9: un rival hundido por tus cartas de oposición daba hasta 5 puntos y la segunda campaña se ganaba 97 de cada 100 veces).
	var _m: MotorTurno = _ref.get_ref()
	if _m.estado.ciclo <= 1:
		return 0.0
	var opo: Dictionary = _m.catalogo_leyes["oposicion"]
	var ef := float(opo["peso_rival_voto"]) * (float(opo["rival_neutro"]) - _m.estado.ind("rival"))
	var der: Dictionary = _m.catalogo_leyes.get("campana_r9", {}).get("derrota", {})
	return minf(ef, float(der["tope_efecto_rival"])) if der.has("tope_efecto_rival") else ef


func elegir_congreso(filas: Array) -> Dictionary:
	## Elección parlamentaria conjunta de la 1ª vuelta (#190; etapa 6, por distrito): con leyes.json › congreso_electo activo, el Congreso sale del
	## voto por región (`filas`: [{id, voto}]) y queda en estado.extra["congreso"]; devuelve ese resultado, o {} si la elección conjunta está apagada.
	## La usan la elección presidencial y el inicio en el gobierno de un escenario (InicioEscenario, §FD), como si se hubiera votado con el Presidente.
	var _m: MotorTurno = _ref.get_ref()  # una sola resolución de la referencia débil por llamada (§EX)
	var ce: Dictionary = EleccionParlamentaria.con_distritos(_m.catalogo_leyes.get("congreso_electo", {}), _m.catalogo_leyes)
	if not bool(ce.get("activo", false)):
		return {}
	var afil := int(_m.estado.partido.get("escanos_propios", _m.catalogo_leyes["congreso"]["escanos_propios_defecto"]))
	_m.estado.extra["congreso"] = EleccionParlamentaria.calcular(filas, ce, _m.estado.ciclo, afil, int(_m.catalogo_leyes["hemiciclo"]["total_senadores"]), _m.estado.extra.get("congreso", {}), _m.mod.previa.listas_para_eleccion(), _m.estado.semilla)
	return _m.estado.extra["congreso"]


func asumir_gobierno() -> void:
	## Transición al gobierno tras ganar la elección: etapa «gobierno», semana 1 y día 1 (después del primer ciclo, las semanas de campaña ya
	## jugadas cuentan antes en el reloj único de la carrera). El gabinete queda por confirmar (GabineteVistas.pendiente_confirmar).
	var e := (_ref.get_ref() as MotorTurno).estado
	if e.ciclo > 1:  # reloj único: las semanas de campaña ya jugadas cuentan antes de que parta el gobierno
		e.dias_carrera += e_dias_oposicion()
	e.etapa = "gobierno"
	e.turno_actual = 1
	e.dia_actual = 1; RelojPeriodos.marcar(e); LegadoGobierno.al_asumir(_ref.get_ref() as MotorTurno); (_ref.get_ref() as MotorTurno).mod.reeleccion.al_asumir()  # §R14b deuda heredada; §R19 racha


func _dec(v) -> String:
	## Un decimal con coma (formato chileno) para los textos que ve el jugador.
	return ("%.1f" % float(v)).replace(".", ",")
