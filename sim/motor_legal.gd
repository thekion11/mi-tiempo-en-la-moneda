class_name MotorLegal
extends RefCounted
## Validación legal: votaciones bicamerales, Tribunal Constitucional y Corrector de Realismo.

var leyes: Dictionary = {}
var rng: RandomNumberGenerator
var reglas: Callable = Callable()  # §R8: ReglasVigentes.legal(clave) -> float (reformas, habilidades, tecnologías y preparación ante el TC)


func configurar(p_leyes: Dictionary, p_rng: RandomNumberGenerator) -> void:
	## Enlaza las leyes y el generador de azar de la partida.
	leyes = p_leyes
	rng = p_rng
	var h: Dictionary = leyes.get("hemiciclo", {})
	for t in leyes.get("tipos_ley", []):  # los mínimos se derivan de la regla del tipo (leyes.json), no se fijan a mano
		t["votos_minimos"] = umbral(t, int(h.get("total_senadores", 50)))
		t["votos_minimos_camara"] = umbral(t, int(h.get("total_diputados", 155)))


func umbral(t: Dictionary, total: int) -> int:
	## Votos mínimos en una cámara de `total` miembros: base "en_ejercicio" (todos) o "presentes" (asistencia supuesta);
	## regla "mayoria" (más de la mitad de la base) o "fraccion" (num/den de la base, redondeada hacia arriba).
	var regla := String(t.get("regla", "mayoria"))
	if regla == "ninguna":
		return 1
	var base := total
	if String(t.get("base_quorum", "en_ejercicio")) == "presentes":
		base = ceili(float(total) * float(leyes["congreso"]["asistencia_presentes"]) - 0.000001)
	if regla == "fraccion":
		var f: Dictionary = t["fraccion"]
		return (base * int(f["num"]) + int(f["den"]) - 1) / int(f["den"])
	return base / 2 + 1


var _tipos_arr: Variant = null  # índice id -> tipo (el primero con ese id), rearmado si cambia el arreglo o su tamaño (§EX)
var _tipos_n := -1
var _tipos_idx := {}


func tipo(id: String) -> Dictionary:
	## Definición de un tipo de ley (quórum, trámite, TC); {} si no existe.
	var arr: Variant = leyes.get("tipos_ley", [])
	if not is_same(arr, _tipos_arr) or (arr as Array).size() != _tipos_n:
		_tipos_idx = {}
		for t in arr:
			if not _tipos_idx.has(t["id"]):
				_tipos_idx[t["id"]] = t
		_tipos_arr = arr
		_tipos_n = (arr as Array).size()
	return _tipos_idx.get(id, {})


func _votos_camara(propios: int, total: int, apoyo: float) -> int:
	return propios + roundi(float(total - propios) * apoyo)


func apoyo_base(estado: EstadoSimulacion) -> float:
	## Apoyo 0..1 de los parlamentarios que no son de tu bancada: base + capital + cohesión + el impulso de la luna de miel (D-BW, solo en las primeras semanas de gobierno).
	## §R7: gobernar sin ningún partido aliado resta congreso › estructura › penal_sin_coalicion, y la dificultad suma su regla «congreso_apoyo».
	var c: Dictionary = leyes["congreso"]
	var extra := 0.0
	var est: Dictionary = c.get("estructura", _VACIO)
	if not est.is_empty() and estado.etapa == "gobierno":
		extra = float(ExigenciaGobierno.regla_de(leyes, estado, "congreso_apoyo", 0.0)) - (float(est["penal_sin_coalicion"]) if estado.coalicion.is_empty() else 0.0)
	return clampf(float(c["apoyo_base"]) + float(c["peso_capital"]) * float(estado.indicadores.get("capital", 0.0)) + float(c["peso_cohesion"]) * float(estado.indicadores.get("cohesion", 0.0))
			+ LunaDeMiel.valor(leyes, LunaDeMiel.intensidad(estado, leyes), "bono_apoyo") + MotorPersonaje.apoyo_congreso(estado, leyes) + extra + _rg("apoyo_congreso"), 0.0, 1.0)


func _apoyo_camara(estado: EstadoSimulacion, bloque: int, total: int, apoyo: float) -> float:
	## §R7: si tu bancada más la de tus aliados no llega a la mitad de esa cámara (gobierno en minoría), el resto te apoya menos
	## (congreso › estructura › factor_minoria): sin mayoría propia ni coalición, las leyes se caen más.
	var est: Dictionary = leyes["congreso"].get("estructura", _VACIO)
	if est.is_empty() or estado.etapa != "gobierno" or bloque * 2 > total:
		return apoyo
	return apoyo * float(est["factor_minoria"])


func _bases(estado: EstadoSimulacion) -> Dictionary:
	## Votos esperados de cada cámara según el apoyo de hoy (capital, cohesión, escaños propios y coalición), sin ruido.
	var h: Dictionary = leyes["hemiciclo"]
	var c: Dictionary = leyes["congreso"]
	var apoyo := apoyo_base(estado)
	var n_sen := int(h["total_senadores"])
	var n_dip := int(h.get("total_diputados", 155))
	var propios_sen := int(estado.partido.get("escanos_propios", leyes["congreso"]["escanos_propios_defecto"]))
	var propios_dip := roundi(float(propios_sen) * float(n_dip) / float(n_sen))
	var electo: Dictionary = estado.extra.get("congreso", {})  # #190: si hubo elección parlamentaria, la bancada propia es la que salió de ella
	if not electo.is_empty():
		propios_sen = int(electo["senadores"]) + int(electo.get("pacto_senadores", 0))  # los aliados del pacto (§EA) votan con su lista
		propios_dip = int(electo["diputados"]) + int(electo.get("pacto_diputados", 0))
	propios_dip += int(estado.apoyo_coalicion["camara"])
	propios_sen += int(estado.apoyo_coalicion["senado"])  # partidos aliados satisfechos (MotorCoalicion)
	# r16: los díscolos de tus facciones votan como los demás parlamentarios; la mayoría de §R7 se mide con la bancada antes de restarlos
	# (R14-equilibrio: unos pocos díscolos no vuelven minoría al gobierno ni le cobran factor_minoria en todo lo demás)
	var ap_sen := _apoyo_camara(estado, propios_sen, n_sen, apoyo)
	var ap_dip := _apoyo_camara(estado, propios_dip, n_dip, apoyo)
	propios_dip -= FaccionesPartido.discolos(estado, 0)
	propios_sen -= FaccionesPartido.discolos(estado, 1)
	return {"n_sen": n_sen, "n_dip": n_dip, "ruido": maxi(0, int(c["ruido_votos"]) + int(_rg("ruido_votos"))), "sen": _votos_camara(propios_sen, n_sen, ap_sen),
			"dip": _votos_camara(propios_dip, n_dip, ap_dip)}


func prob_aprobacion(estado: EstadoSimulacion, tipo_id: String, recargo: float = 0.0, bono: Dictionary = _VACIO) -> Dictionary:
	## Probabilidad (0 a 1) de que cada cámara alcance el quórum del tipo de ley con el apoyo de hoy, sin usar el azar: {senado, camara}. Solo lectura.
	## `bono`: votos negociados con las bancadas ({camara, senado}; Bancadas).
	var t := tipo(tipo_id)
	if t.is_empty():
		return {"senado": 0.0, "camara": 0.0}
	if not bool(t.get("requiere_votacion", true)):
		return {"senado": 1.0, "camara": 1.0}
	var b := _bases(estado)
	return {"senado": _p_quorum(int(b["sen"]) - roundi(float(b["n_sen"]) * recargo) + int(bono.get("senado", 0)), int(b["ruido"]), int(t["votos_minimos"]), int(b["n_sen"])),
			"camara": _p_quorum(int(b["dip"]) - roundi(float(b["n_dip"]) * recargo) + int(bono.get("camara", 0)), int(b["ruido"]) * 3, int(t["votos_minimos_camara"]), int(b["n_dip"]))}


func _p_quorum(base: int, ruido: int, minimo: int, total: int) -> float:
	var ok := 0
	for d in range(-ruido, ruido + 1):
		if clampi(base + d, 0, total) >= minimo:
			ok += 1
	return float(ok) / float(2 * ruido + 1)


func sin_congreso() -> bool:
	## true en un escenario sin Congreso (EscenarioCamaras): se gobierna por decreto, sin acuerdos del Senado ni acusaciones.
	return EscenarioCamaras.sin_congreso(leyes)


func senado_hoy(estado: EstadoSimulacion, quorum: Dictionary) -> Dictionary:
	## Votos que el Senado daría hoy a un nombramiento sin bono, sin azar: {votos, minimo, total, ruido} (la quina de Nombramientos).
	if sin_congreso():
		return {"votos": 0, "minimo": 0, "total": 0, "ruido": 0}
	var b := _bases(estado)
	return {"votos": int(b["sen"]), "minimo": umbral(quorum, int(b["n_sen"])), "total": int(b["n_sen"]), "ruido": int(b["ruido"])}


func prob_acuerdo_senado(estado: EstadoSimulacion, quorum: Dictionary, bono: int = 0) -> float:
	## Probabilidad (0 a 1) de que el Senado dé su acuerdo a un nombramiento con el quórum `quorum` ({regla, fraccion?, base_quorum}) y `bono` votos más; sin azar.
	if sin_congreso():
		return 1.0
	var b := _bases(estado)
	return _p_quorum(int(b["sen"]) + bono, int(b["ruido"]), umbral(quorum, int(b["n_sen"])), int(b["n_sen"]))


func acuerdo_senado(estado: EstadoSimulacion, quorum: Dictionary, bono: int = 0) -> Dictionary:
	## Vota en el Senado el acuerdo para un nombramiento (§EF punto 4; usa el azar): {aprobada, senado, min_senado, total_senado}.
	if sin_congreso():  # sin Congreso: nombramiento por decreto, sin votar ni usar el azar
		return {"aprobada": true, "senado": 0, "min_senado": 0, "total_senado": 0, "sin_votacion": true}
	var b := _bases(estado)
	var n := int(b["n_sen"])
	var minimo := umbral(quorum, n)
	var sen := clampi(int(b["sen"]) + bono + rng.randi_range(-int(b["ruido"]), int(b["ruido"])), 0, n)
	return {"aprobada": sen >= minimo, "senado": sen, "min_senado": minimo, "total_senado": n}


func votar(estado: EstadoSimulacion, tipo_id: String, votos_firmes_senado: int = -1, recargo: float = 0.0, bono: Dictionary = _VACIO) -> Dictionary:
	## Simula la votación de un tipo de ley en el Senado y la Cámara; devuelve votos, quórums y si fue aprobada (usa el azar).
	## `recargo` (0 a 1): fracción de cada cámara que se pierde por tramitar con urgencia (agenda legislativa). `bono`: votos negociados
	## con las bancadas ({camara, senado}; Bancadas), que se suman antes de topar en el tamaño de la cámara (no cambian la tirada).
	var t := tipo(tipo_id)
	if t.is_empty():
		return {"aprobada": false, "razon": "tipo_desconocido"}
	var h: Dictionary = leyes["hemiciclo"]
	var min_sen := int(t["votos_minimos"])
	var min_cam := int(t.get("votos_minimos_camara", min_sen))
	if not bool(t.get("requiere_votacion", true)):
		return {"aprobada": true, "senado": 0, "camara": 0, "min_senado": 0, "min_camara": 0, "sin_votacion": true}
	var c: Dictionary = leyes["congreso"]
	var b := _bases(estado)
	var n_sen := int(b["n_sen"])
	var n_dip := int(b["n_dip"])
	var ruido := int(b["ruido"])
	var sen: int
	if votos_firmes_senado >= 0:  # votos fijos de un evento: llevados al Senado de la época y topados en él (EscenarioCamaras.firmes)
		sen = EscenarioCamaras.firmes(votos_firmes_senado, h)
	else:
		sen = clampi(int(b["sen"]) + rng.randi_range(-ruido, ruido) - roundi(float(n_sen) * recargo) + int(bono.get("senado", 0)), 0, n_sen)
	var dip := clampi(int(b["dip"]) + rng.randi_range(-ruido * 3, ruido * 3) - roundi(float(n_dip) * recargo) + int(bono.get("camara", 0)), 0, n_dip)
	var fr := float(c["fraccion_abstencion"])  # presentación: parte de los no-favorables se abstiene
	var abst_sen := roundi(fr * float(n_sen - sen))
	var abst_dip := roundi(fr * float(n_dip - dip))
	return {
		"aprobada": sen >= min_sen and dip >= min_cam,
		"senado": sen, "camara": dip, "min_senado": min_sen, "min_camara": min_cam,
		"total_senado": n_sen, "total_camara": n_dip,
		"abst_senado": abst_sen, "abst_camara": abst_dip,
		"contra_senado": n_sen - sen - abst_sen, "contra_camara": n_dip - dip - abst_dip,
		"en_contra_senado": n_sen - sen, "sin_votacion": false
	}


func acusacion(estado: EstadoSimulacion, quorum_camara: Dictionary, quorum_senado: Dictionary, recargo: float = 0.0) -> Dictionary:
	## §FB #110: acusación constitucional contra un ministro (Art. 52 n.º 2 letra b y Art. 53 n.º 1 CPR; usa el azar como votar()). Acusan
	## quienes no apoyan al gobierno, salvo las abstenciones. Ha lugar si en la Cámara llegan a `quorum_camara` (mayoría de presentes) y
	## el acusado es culpable si además en el Senado llegan a `quorum_senado` (mayoría en ejercicio). camara/senado = votos que acusan.
	## `recargo` (0 a 1): fracción de cada cámara que en una acusación deja de apoyar al gobierno (la oposición vota más unida que en una ley).
	if sin_congreso():  # sin Congreso no hay acusación constitucional (ni azar)
		return {"camara": 0, "senado": 0, "min_camara": 0, "min_senado": 0, "abst_camara": 0, "abst_senado": 0, "contra_camara": 0, "contra_senado": 0,
			"total_camara": 0, "total_senado": 0, "ha_lugar": false, "culpable": false, "sin_votacion": true}
	var b := _bases(estado)
	var fr := float(leyes["congreso"]["fraccion_abstencion"])
	var n_sen := int(b["n_sen"])
	var n_dip := int(b["n_dip"])
	var ruido := int(b["ruido"])
	var sen := clampi(int(b["sen"]) + rng.randi_range(-ruido, ruido) - roundi(float(n_sen) * recargo), 0, n_sen)
	var dip := clampi(int(b["dip"]) + rng.randi_range(-ruido * 3, ruido * 3) - roundi(float(n_dip) * recargo), 0, n_dip)
	var abst_sen := roundi(fr * float(n_sen - sen))
	var abst_dip := roundi(fr * float(n_dip - dip))
	var res := {"camara": n_dip - dip - abst_dip, "senado": n_sen - sen - abst_sen, "min_camara": umbral(quorum_camara, n_dip), "min_senado": umbral(quorum_senado, n_sen),
		"abst_camara": abst_dip, "abst_senado": abst_sen, "contra_camara": dip, "contra_senado": sen, "total_camara": n_dip, "total_senado": n_sen}
	res["ha_lugar"] = int(res["camara"]) >= int(res["min_camara"])
	res["culpable"] = bool(res["ha_lugar"]) and int(res["senado"]) >= int(res["min_senado"])
	return res


func composicion(estado: EstadoSimulacion, camara: bool) -> Dictionary:
	## Bloques esperados de una cámara: bancada propia, aliados que suelen apoyar y oposición.
	var h: Dictionary = leyes["hemiciclo"]
	var c: Dictionary = leyes["congreso"]
	var total := int(h["total_diputados"]) if camara else int(h["total_senadores"])
	var propios := int(estado.partido.get("escanos_propios", leyes["congreso"]["escanos_propios_defecto"]))
	var electo: Dictionary = estado.extra.get("congreso", {})  # #190: bancada elegida en la 1ª vuelta
	if not electo.is_empty():
		propios = int(electo["diputados" if camara else "senadores"]) + int(electo.get("pacto_diputados" if camara else "pacto_senadores", 0))  # con el pacto (§EA)
	elif camara:
		propios = roundi(float(propios) * float(total) / float(h["total_senadores"]))
	var apoyo := apoyo_base(estado)
	var coalicion := int(estado.apoyo_coalicion["camara" if camara else "senado"])
	var ap := _apoyo_camara(estado, propios + coalicion, total, apoyo)  # la mayoría de §R7, con la bancada antes de los díscolos (como en _bases)
	propios -= FaccionesPartido.discolos(estado, 0 if camara else 1)  # r16: díscolos de tus facciones (como en _bases)
	var aliados := roundi(float(maxi(0, total - propios - coalicion)) * ap) + coalicion  # como votar(): los escaños de la coalición salen del resto antes de aplicar el apoyo
	return {"total": total, "propios": propios, "aliados": aliados, "oposicion": maxi(0, total - propios - aliados)}


func oficialismo(estado: EstadoSimulacion) -> Dictionary:
	## §FB #65: asientos que se cuentan con el gobierno en cada cámara (bancada propia + aliados que suelen apoyar): {camara, senado}. Solo lectura.
	var cam := composicion(estado, true)
	var sen := composicion(estado, false)
	return {"camara": int(cam["propios"]) + int(cam["aliados"]), "senado": int(sen["propios"]) + int(sen["aliados"])}


func resolver_tc(tipo_id: String, prob_exito_override: float = -1.0) -> Dictionary:
	## recurso: la oposición acude al TC. cae: el TC declara inconstitucional (el gobierno pierde).
	var t := tipo(tipo_id)
	if t.is_empty() or not bool(t.get("puede_ir_tc", false)):
		return {"recurso": false, "cae": false}
	## Issue #105 (ítem 184): las LOC y las interpretativas pasan SIEMPRE por el control preventivo obligatorio del TC
	## (Art. 93 N° 1 CPR, «control_preventivo_tc» en data/leyes.json). Si además la oposición presentó requerimiento, rige
	## prob_exito_tc; si solo hay control obligatorio, prob_exito_control_tc. La tirada del requerimiento se hace igual
	## (misma secuencia de azar que antes para los demás tipos).
	var control := bool(t.get("control_preventivo_tc", false)) and _rg("tc_sin_control") <= 0.0  # §R8: reforma que limita el control preventivo
	var recurso := prob_exito_override >= 0.0 or rng.randf() < clampf(float(t["prob_recurso_tc"]) + _rg("tc_recurso"), 0.0, 1.0)  # §R8: negociar con la oposición
	if not recurso and not control:
		return {"recurso": false, "cae": false}
	var p_exito := prob_exito_override if prob_exito_override >= 0.0 else clampf(float(t["prob_exito_tc"] if recurso else t.get("prob_exito_control_tc", t["prob_exito_tc"])) + _rg("tc_exito"), 0.0, 1.0)  # §R8: informe en derecho y reformas
	## §EG (dueño, 8-dic-2026, «1a»): el control preventivo puede rechazar la ley entera (cae) o solo algunas disposiciones
	## (parcial): se promulga con efectos a escala_parcial_tc. La misma tirada decide ambos, así el azar no cambia de secuencia.
	var r := rng.randf()
	var parcial := control and r < p_exito and r >= p_exito - float(t.get("prob_parcial_control_tc", 0.0))
	return {"recurso": true, "requerimiento": recurso, "control": control, "cae": r >= p_exito, "prob_exito": p_exito,
		"parcial": parcial, "escala": float(t.get("escala_parcial_tc", 1.0)) if parcial else 1.0}


func _rg(clave: String) -> float:
	## Regla vigente (§R8) o 0 si el motor no la enlazó (pruebas que arman MotorLegal suelto).
	return float(reglas.call(clave)) if reglas.is_valid() else 0.0


static func fmt_cifra(n: float, unidad: String) -> String:
	## Formatea una cifra para los mensajes del corrector («12 mil km»).
	var txt: String
	if absf(n) >= 10000.0:
		txt = "%d mil" % roundi(n / 1000.0)
	else:
		txt = "%d" % roundi(n)
	return txt if unidad == "" else "%s %s" % [txt, unidad]


func corregir(carta: Dictionary, estado: EstadoSimulacion) -> Dictionary:
	## Nunca responde con un "no" seco: ofrece una versión viable o por tramos.
	var corr: Variant = carta.get("corrector", null)
	if corr == null:
		return _SIN_CORRECTOR
	var meta := float(corr["meta"])
	var cap := float(corr["capacidad"])
	if corr.has("capacidad_ind"):
		cap = estado.ind(String(corr["capacidad_ind"]))
	if cap >= meta:
		return _SIN_CORRECTOR
	var ratio := clampf(cap / meta, float(leyes["dinamica"]["ratio_obra_min"]), 1.0)
	var u := String(corr.get("unidad", ""))
	var msg := "La meta pide %s y la capacidad actual es ~%s. " % [fmt_cifra(meta, u), fmt_cifra(cap, u)]
	if corr["modo"] == "por_tramos":
		msg += "Te ofrezco construirla por tramos: el primero cubre el %d %%." % roundi(ratio * 100.0)
	else:
		msg += "Te propongo una versión viable (%d %% de la meta)." % roundi(ratio * 100.0)
	return {"aplica": true, "ratio": ratio, "mensaje": msg, "modo": corr["modo"]}


func mayoria(estado: EstadoSimulacion) -> bool:
	## §FB: ¿la bancada propia más los aliados que suelen apoyar superan la mitad en ambas cámaras?
	for camara in [true, false]:
		var c := composicion(estado, camara)
		if (int(c["propios"]) + int(c["aliados"])) * 2 <= int(c["total"]):
			return false
	return true


static func costo_fiscal(efectos: Array) -> float:
	## Puntos de fiscal que consume un conjunto de efectos (la suma de sus deltas negativos de `fiscal`, sin escalar).
	var c := 0.0
	for ef in efectos:
		if String(ef["ind"]) == "fiscal" and float(ef["delta"]) < 0.0:
			c -= float(ef["delta"])
	return c


const _VACIO := {}  # resultado vacío de solo lectura (sin armar un diccionario en cada carta)
const _SIN_CORRECTOR := {"aplica": false, "ratio": 1.0, "mensaje": ""}  # corregir() sin corrector que aplicar (solo lectura: se arma una vez, no en cada carta)
var _cf_cartas: Dictionary = {}  # id de carta -> [sus efectos, costo_fiscal] (caché: vale mientras la carta tenga el mismo arreglo de efectos)


func costo_fiscal_carta(carta: Dictionary) -> float:
	## costo_fiscal(carta["efectos"]) con caché por carta (se consulta al robar y al jugar cada carta; los efectos del catálogo no cambian).
	var efs: Array = carta["efectos"]
	var id: Variant = carta.get("id")
	var c: Variant = _cf_cartas.get(id)
	if c != null and is_same(c[0], efs):
		return c[1]
	var v := costo_fiscal(efs)
	_cf_cartas[id] = [efs, v]
	return v


func presupuesto(efectos: Array, estado: EstadoSimulacion) -> Dictionary:
	## Paso Presupuesto (tras Legal): si la caja fiscal no cubre lo que pide la acción, se rechaza con el Corrector
	## (nunca un «no» seco: dice cuánto falta y qué hacer). Vacío si alcanza. Dueño, 7-dic-2026: «cuando el fiscal llega a 0
	## nos sigue permitiendo usar cartas con fisco y eso está mal».
	return _presupuesto(costo_fiscal(efectos), estado)


func presupuesto_carta(carta: Dictionary, estado: EstadoSimulacion) -> Dictionary:
	## presupuesto(carta["efectos"], estado) con el costo fiscal de la carta en caché.
	return _presupuesto(costo_fiscal_carta(carta), estado)


func sin_version(r: Dictionary) -> Dictionary:
	## El rechazo de presupuesto sin la propuesta de versión viable, para leyes, obras y propuestas, que no se juegan a escala (revisión 22-dic, F8).
	r["mensaje"] = r["mensaje_base"]
	r["corrector"]["mensaje"] = r["mensaje_base"]
	return r


func _presupuesto(c: float, estado: EstadoSimulacion) -> Dictionary:
	var caja := float(estado.indicadores.get("fiscal", 0.0))
	if c <= 0.0 or c <= caja:
		return _VACIO
	var msg := "La caja fiscal tiene %s puntos y esta acción pide %s." % [_coma(caja), _coma(c)]
	var alt := "Juega antes cartas sin costo fiscal o que recauden, o espera a que la caja se recupere."
	var ratio := caja / c
	var base := msg  # sin la propuesta de versión viable: MotorCartas la usa cuando la carta no se puede jugar a escala (revisión 22-dic, F8)
	if ratio >= float(leyes["dinamica"]["ratio_obra_min"]):  # versión viable: lo que la caja alcanza a pagar
		msg += " Te propongo una versión viable: el %d %% de la carta, lo que la caja alcanza a pagar." % roundi(ratio * 100.0)
	return {"ok": false, "razon": "fiscal_insuficiente", "ratio": ratio, "costo_fiscal": c, "fiscal": caja,
			"corrector": {"aplica": true, "mensaje": msg, "alternativa": alt}, "mensaje": msg, "alternativa": alt, "mensaje_base": base}


static func _coma(x: float) -> String:
	## Una cifra con un decimal y coma (sin «,0»), como lee la interfaz.
	return ("%.1f" % x).replace(".", ",").trim_suffix(",0")
