class_name BotsSistemas
extends RefCounted
## §R8: bots que usan los sistemas de la ronda 8 para medir su efecto. §R12: «completo» (huellas de oro) también los usa; «experto» no.
## «sistemas»: veto con criterio, reformas, habilidades, tecnologías, preparación ante el TC y balas.
## «balas»: solo las balas de plata con criterio (cada una cuando resuelve su problema), para medirlas aparte.

const REFORMAS := ["mod_gobierno_digital", "mod_compras_publicas", "mod_servicio_civil", "mod_simplificacion", "senado_asistencia", "tc_nombramientos",
		"reforma_policial", "fiscalia_crimen_organizado", "traspaso_competencias", "contraloria_auditoria", "camara_regiones", "bc_mandato_dual"]
const NODOS := ["ges_1", "ges_2", "ges_3", "ges_4", "com_1", "com_2", "neg_1", "neg_2", "neg_3", "neg_4", "com_3", "com_4", "hac_1", "hac_2", "hac_3",
		"sin_neg_ges", "pj_leyenda", "ges_5", "neg_5", "ges_ciencia", "ges_laboratorio", "hac_empresario", "hac_fondo"]  # §R14: sinergia, maestría, oculta y ciencia


static var reserva: float = 25.0  # §R12: caja que el bot prudente no gasta en cartas


static var usar_empresas: bool = true  # solo la medición (§R12): apagar para aislar el efecto de invertir en empresas
static var usar_visitas: bool = true  # solo la medición (§R12): apagar para aislar el efecto de las visitas de Estado
static var usar_tc: bool = true  # solo la medición (§R12): apagar para aislar el efecto de prepararse ante el TC
static var sin_areas: bool = false  # solo test_vitrina_inversion: el bot que no invierte no juega ni delega cartas de deporte, ciencia o cultura


static func vetada(c: Dictionary) -> bool:
	## ¿La carta queda fuera para el bot? Solo con sin_areas y una carta con área (docs/VITRINA.md, entrada 4).
	return sin_areas and c.has("area")


static func jugar(motor: MotorTurno, politica: String) -> void:
	## §R12: «completo» (el bot de las huellas de oro y de la partida de muestra) también usa estos sistemas, así las huellas y las
	## guardias de balance los miden.
	if politica == "sistemas" or politica == "prudente" or politica == "completo":
		_veto(motor)
		_habilidades(motor)
		_poderes(motor)
		_tecnologias(motor)
		_reformas(motor)
		if usar_tc:
			_tc(motor)
		if usar_empresas:
			_empresas(motor)
		if usar_visitas:
			_visitas(motor)
	if politica == "sistemas" or politica == "balas" or politica == "prudente":
		balas(motor)


static func fiscal_de(efs: Array) -> float:
	## Suma de los efectos en la caja fiscal de una lista de efectos.
	return _fiscal(efs)


static func sala_prudente(motor: MotorTurno, act: Dictionary, libres: Array[int]) -> int:
	## §R12: el prudente lee el detalle de cada opción de la sala de crisis (como una persona que lee el texto): elige la de mejor calidad y,
	## entre iguales, la de mejor efecto a la vista. No ve el costo oculto, pero lo evita porque las opciones tentadoras son de mala calidad.
	var ops: Array = motor.mod.sala.tipo(String(act["tipo"]))["etapas"][int(act["etapa"])]["opciones"]
	var mejor := libres[0]
	var mejor_v := -1.0e9
	for i in libres:
		var o: Dictionary = ops[i]
		var v := 10.0 * float(o.get("calidad", 0))
		for ef in o["efectos"]:
			v += float(Bots.PESOS.get(ef["ind"], 0.0)) * float(ef["delta"])
		if v > mejor_v:
			mejor_v = v
			mejor = i
	return mejor


static func _fiscal(efs: Array) -> float:
	var f := 0.0
	for ef in efs:
		if String(ef["ind"]) == "fiscal":
			f += float(ef["delta"])
	return f


static func cartas(motor: MotorTurno, politica: String) -> void:
	## Lo que espera respuesta fuera de la mano: la carpeta de indulto y las cartas de los vecinos (gratis: sin gastar movimientos).
	indulto(motor, politica)
	if politica == "pasivo":
		return
	metro(motor)
	dia_red(motor)
	imprevisto(motor)
	estaciones(motor)
	var c := motor.mod.ciudadanos
	for x in c.abiertas():
		var id := String(x["id"])
		var s := c.azar("bot:%s:%d" % [id, motor.estado.turno_actual])
		match String(x["t"]):
			"concretas":
				if not bool(c.actuar("comprometer" if s < 0.6 else "explicar", id)["ok"]):
					c.actuar("explicar", id)
			"contingencias":
				c.actuar("opinar", id, ["favor", "contra", "matiz"][int(s * 3.0)])
			_:
				c.actuar("elegir" if String(x["t"]) == "ambiguas" else "nombrar", id, str(int(s * 3.0)))


static func metro(motor: MotorTurno) -> void:
	## Atiende sus líneas con pasajeros: si van repletas pasa más seguido con los trenes que tiene, y si no alcanzan, pide más.
	var mt := motor.mod.metro
	for ln in motor.estado.lineas_jugador:
		var id := String(ln["id"])
		if mt.funciona(id) and (mt.estado(id)["ped"] as Array).is_empty() and mt.reserva(id) * 8 < mt.corriendo(id, int(mt.estado(id)["i"]), float(mt.estado(id)["p"])) and motor.estado.ind("fiscal") > reserva + 10.0:
			mt.decidir("trenes", id, "1")  # guarda reserva para los días difíciles
		if not mt.funciona(id) or float(mt.estado(id)["oc"]) < 0.95 or mt.espera(id) > 0:
			continue
		var s := mt.estado(id)
		var mejor := int(s["i"])
		while mejor + 1 < (mt.de_linea(String(ln["id"]))["minutos"] as Array).size() and mt.trenes_para(id, mejor + 1) <= int(s["f"]) and mejor - int(s["i"]) < 2:
			mejor += 1
		if mejor != int(s["i"]):
			mt.decidir("servicio", id, str(mejor * 2 + (1 if bool(s["n"]) else 0)))
		elif (s["ped"] as Array).is_empty() and motor.estado.ind("fiscal") > reserva + 10.0:
			mt.decidir("trenes", id, "1")


static func estaciones(motor: MotorTurno) -> void:
	## Con caja de sobra, pone en todas las estaciones de una línea un mural, un comercio y buen acceso, de a uno por semana.
	if motor.estado.ind("fiscal") < 32.0:
		return
	for ln in motor.estado.lineas_jugador:
		for que in ["m:barrio", "a:completo", "c:cafe"]:
			if motor.mod.estaciones.faltan(String(ln["id"]), que.left(1)).size() > 0:
				motor.mod.estaciones.decidir(String(ln["id"]), que)
				return


static func imprevisto(motor: MotorTurno) -> void:
	## Un imprevisto en una de sus obras: la salida posible que mejor resulta en promedio; cada semana detenida le pesa un poco.
	var a := motor.mod.imprevistos.abierto()
	if a.is_empty():
		return
	var mejor := -1
	var valor := -INF
	for k in range((a["datos"]["opciones"] as Array).size()):
		var p := motor.mod.imprevistos.prever(k)
		var mal := maxf(0.0, float(p["prob_mal"]))
		var v := lerpf(float(p["ap"]) + float(p["marca"]) - 0.06 * float(p["semanas"]), float(p["ap_mal"]) - 0.06 * float(p["semanas_mal"]), mal) + float(p["caja"])
		if bool(p["puede"]) and v > valor:
			valor = v
			mejor = k
	motor.mod.imprevistos.decidir(mejor)


static func dia_red(motor: MotorTurno) -> void:
	## Un día difícil en una de sus líneas: la salida posible que mejor resulta en promedio.
	var a := motor.mod.dias_red.abierto()
	if a.is_empty():
		return
	var mejor := -1
	var valor := -INF
	for k in range((a["datos"]["opciones"] as Array).size()):
		var p := motor.mod.dias_red.prever(k)
		var mal := maxf(0.0, float(p["prob_mal"])) if float(p["aguanta"]) <= 0.0 else (0.0 if float(p["ocupacion"]) <= float(p["aguanta"]) else 1.0)
		var v := float(p["ap"]) * (1.0 - mal) + float(p["ap_mal"]) * mal + float(p["caja"])
		if bool(p["puede"]) and v > valor:
			valor = v
			mejor = k
	motor.mod.dias_red.decidir(mejor)


static func indulto(motor: MotorTurno, politica: String) -> void:
	## Responde la carpeta de indulto abierta con una opción al azar (sorteo del módulo: no gasta el del bot).
	var a := motor.mod.indultos.abierta() if politica != "pasivo" else {}
	if not a.is_empty():
		motor.mod.indultos.decidir(int(motor.mod.indultos.azar("bot:%d" % motor.estado.turno_actual) * float((a["datos"]["opciones"] as Array).size())))


static func _veto(motor: MotorTurno) -> void:
	## Promulga lo barato o lo de su coalición; recorta (parcial) o corrige (aditivo) lo caro; veta del todo lo muy caro de la oposición.
	var mv := motor.mod.veto
	var p := mv.pendiente()
	if p.is_empty():
		return
	var mo: Dictionary = p["mocion"]
	var dif: Array = mo["diferido"]["efectos"] if mo.has("diferido") else []
	var f := _fiscal(mo["efectos"]) + _fiscal(dif)  # §R12: también cuenta lo que la moción cobra después
	var ad := 0.0
	for ef in dif:
		if String(ef["ind"]) == "aprobacion":
			ad += float(ef["delta"])
	var accion := "promulgar"
	if String(mo["autor"]) != "coalicion" and (f <= -2.0 or ad <= -1.5):
		accion = "vetar" if String(mo["autor"]) == "oposicion" and float(p["prob_insistencia"]) < 0.3 else "parcial"
	elif f <= -1.0 and mv.prob_aditivo() > 0.6:
		accion = "aditivo"
	if not bool(mv.verificar(accion)["ok"]):
		accion = "promulgar"
	mv.decidir(accion)


static func _habilidades(motor: MotorTurno) -> void:
	for id in NODOS:
		if bool(motor.mod.habilidad.verificar(id)["ok"]):
			motor.mod.habilidad.comprar(id)


static func _poderes(motor: MotorTurno) -> void:
	## §R14: usa cada poder del árbol de habilidades apenas está listo, si le quedan movimientos para jugar cartas después.
	if motor.estado.etapa != "gobierno":
		return
	for p in motor.mod.maestria.poderes():
		if int(p["semanas"]) == 0 and motor.estado.pa_actual >= int(p["costo"]) + 1:
			motor.mod.maestria.usar_poder(String(p["id"]))


static func _tecnologias(motor: MotorTurno) -> void:
	if motor.estado.ind("fiscal") < 8.0:
		return
	for t in motor.catalogo_leyes["tecnologias"]["catalogo"]:
		if bool(motor.mod.tecnologias.verificar_inicio(String(t["id"]))["ok"]):
			motor.mod.tecnologias.iniciar(String(t["id"]))


static func _reformas(motor: MotorTurno) -> void:
	var ins := motor.mod.instituciones
	if motor.estado.ind("capital") < 15.0 or ins.semanas_para_reforma() > 0:
		return
	for id in REFORMAS:
		if bool(ins.verificar(id)["ok"]):
			ins.proponer(id)
			return


static func _tc(motor: MotorTurno) -> void:
	## Prepara el informe en derecho cuando hay una ley orgánica o constitucional en trámite.
	var hay := false
	for p in motor.estado.proyectos_ley + motor.estado.agenda:
		if ["ley_organica_constitucional", "reforma_constitucional", "quorum_calificado"].has(String(p["tipo_ley"])):
			hay = true
	if hay and bool(motor.mod.sistemas.verificar_tc("informe")["ok"]):
		motor.mod.sistemas.preparar_tc("informe")


static func balas(motor: MotorTurno) -> void:
	## Cada bala cuando resuelve su problema: urgencia a la ley más lejana de votarse con probabilidad baja; veto a una moción cara;
	## excepción con crisis abierta; nombramiento si hay leyes que irán al TC; el resto no se usa.
	var b := motor.balas
	if b.usos_restantes() <= 0 or b.semanas_de_espera() > 0:
		return
	var items := {}
	for it in b.baul()["items"]:
		items[String(it["id"])] = it
	var crisis := not (motor.estado.extra.get("sala", {}).get("eco", []) as Array).is_empty()
	if crisis and bool(items.get("bala_excepcion", {}).get("disponible", false)):
		b.usar("bala_excepcion")
		return
	var mo: Dictionary = motor.mod.veto.pendiente().get("mocion", {})
	if not mo.is_empty() and _fiscal(mo["efectos"]) <= -2.5 and bool(items.get("bala_veto", {}).get("disponible", false)):
		b.usar("bala_veto")
		return
	if not motor.estado.proyectos_ley.is_empty() and bool(items.get("bala_urgencia", {}).get("disponible", false)):
		b.usar("bala_urgencia")
		return
	if bool(items.get("bala_nombramiento", {}).get("disponible", false)) and motor.gabinete.anio_gobierno() >= 2:
		b.usar("bala_nombramiento")


static func _empresas(motor: MotorTurno) -> void:
	## §R12: invierte en las empresas del Estado rentables mientras la inversión alcance a pagarse en el mandato (modernizar antes del
	## año 3, expandir antes de la mitad) y la caja lo permita.
	var e := motor.estado
	var me := motor.mod.empresas
	for em in me.empresas():
		var id := String(em["id"])
		if me.resultado_anual(em) < 0.5:
			continue  # invertir en una empresa que pierde agranda la pérdida: solo las rentables
		if e.turno_actual < 130 and e.ind("fiscal") > 30.0 and bool(me.verificar("modernizar", id, "")["ok"]):
			me.actuar("modernizar", id, "")
			return
		if e.turno_actual < 100 and e.ind("fiscal") > 45.0 and bool(me.verificar("expandir", id, "")["ok"]):
			me.actuar("expandir", id, "")
			return


static func _visitas(motor: MotorTurno) -> void:
	## §R12: visita de Estado con objetivo comercial al país donde más probable sea el éxito, prefiriendo uno no visitado.
	var e := motor.estado
	if e.pa_actual < 2 or not bool(motor.mod.mundo.verificar_visita("ARG", "comercio")["ok"]):
		return  # en espera entre visitas (o sin movimientos): no recorre los 193 países
	var mejor := ""
	var mp := -1.0
	var hist: Dictionary = e.extra.get("mundo", {}).get("hist", {})
	for iso_v in (motor.catalogo_leyes["mundo"]["relaciones_iniciales"] as Dictionary).keys():  # socios principales (recorrer los 193 es lento)
		var iso := String(iso_v)
		var pr := motor.mod.mundo.prob_exito(iso, "comercio") - (0.3 if hist.has(iso) else 0.0)
		if pr > mp:
			mp = pr
			mejor = iso
	if mejor != "":
		motor.mod.mundo.visitar(mejor, "comercio")


static var sin_delegar: bool = false  # solo la medición pareada de delegar (26-dic-2026): el bot no delega cartas ni encarga


static func delegar(motor: MotorTurno) -> void:
	## Encargos propios de los ministros y después las cartas delegadas (Bots._delegar), salvo en la medición «sin delegar».
	if sin_delegar:
		return
	encargos(motor)
	Bots._delegar(motor)


static func encargos(motor: MotorTurno) -> void:
	## 26-dic-2026: encarga a los ministros su tarea propia (la de menor riesgo primero) mientras haya cupo de delegaciones.
	var ids := motor.mod.encargos.disponibles()
	ids.sort_custom(func(a: String, b: String) -> bool: return motor.mod.encargos.prob_fallo(a) < motor.mod.encargos.prob_fallo(b))
	for id in ids:
		if not bool(motor.mod.encargos.encargar(id)["ok"]):
			return
