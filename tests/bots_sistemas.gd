class_name BotsSistemas
extends RefCounted
## §R8: bots que usan los sistemas de la ronda 8 para medir su efecto (no entran en las huellas de oro: las políticas «experto» y
## «completo» no los llaman). «sistemas»: veto con criterio, reformas, habilidades, tecnologías, preparación ante el TC y balas.
## «balas»: solo las balas de plata con criterio (cada una cuando resuelve su problema), para medirlas aparte.

const REFORMAS := ["mod_gobierno_digital", "mod_compras_publicas", "mod_servicio_civil", "mod_simplificacion", "senado_asistencia", "tc_nombramientos",
		"reforma_policial", "fiscalia_crimen_organizado", "traspaso_competencias", "contraloria_auditoria", "camara_regiones", "bc_mandato_dual"]
const NODOS := ["ges_1", "ges_2", "ges_3", "ges_4", "com_1", "com_2", "neg_1", "neg_2", "neg_3", "neg_4", "com_3", "com_4", "hac_1", "hac_2", "hac_3"]


static func jugar(motor: MotorTurno, politica: String) -> void:
	if politica == "sistemas":
		_veto(motor)
		_habilidades(motor)
		_tecnologias(motor)
		_reformas(motor)
		_tc(motor)
	if politica == "sistemas" or politica == "balas":
		balas(motor)


static func _fiscal(efs: Array) -> float:
	var f := 0.0
	for ef in efs:
		if String(ef["ind"]) == "fiscal":
			f += float(ef["delta"])
	return f


static func _veto(motor: MotorTurno) -> void:
	## Promulga lo barato o lo de su coalición; recorta (parcial) o corrige (aditivo) lo caro; veta del todo lo muy caro de la oposición.
	var mv := motor.mod.veto
	var p := mv.pendiente()
	if p.is_empty():
		return
	var mo: Dictionary = p["mocion"]
	var f := _fiscal(mo["efectos"])
	var accion := "promulgar"
	if String(mo["autor"]) != "coalicion" and f <= -2.0:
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
