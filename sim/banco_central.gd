class_name BancoCentral
extends RefCounted
## Banco Central autónomo y expectativas (ronda 16, 22-dic-2026; dueño: «tambien profunidzar en mecanicas»). Antes la tasa seguía sola a
## la inflación y gastar no tenía eco en la economía (correlación gasto → inflación ≈ 0,05 con bots). Ahora:
## - Expectativas de inflación (0..max, puntos sobre la meta): suben con el gasto de las cartas de la semana, con la caja bajo su umbral,
##   con la inflación sobre la meta y con la presión al Banco; bajan solas, con un ancla fiscal y con credibilidad alta. Empujan la
##   inflación cada semana (MotorEconomia.ajustar: la economía sigue con su propia dinámica y enlaces).
## - Cada informe trimestral el Consejo decide la tasa con una regla: neutral + inflación sobre la meta + expectativas − holgura del
##   crecimiento + el sesgo de sus 5 consejeros (halcón, técnico o paloma). La tasa sobre la neutral resta aprobación y caja cada semana.
## - El Consejo es real en su forma (Ley 18.840, art. 7.º: cinco consejeros nombrados por el Presidente con acuerdo del Senado, diez
##   años, uno cada dos años; data/instituciones.json › bancocentral): cuando vence un cupo eliges a quién proponer y el Senado vota
##   (MotorLegal.prob_acuerdo_senado: tus díscolos y tus apoyos cuentan). Si el Senado rechaza, pierdes capital y puedes proponer otro.
## Decisiones (entradas «ext», módulo «bc»): reunión reservada (movimiento; credibilidad y la señal de la próxima decisión), presión
## pública para bajar la tasa (aplausos hoy; credibilidad, dólar y expectativas mañana; con un Consejo halcón, sube igual),
## ancla fiscal (tope de gasto semanal por 26 semanas: si lo rompes, castigo) y nombrar consejero.
## Estado: estado.extra["bc"] = {cur, exp, cred, cons: [{p, n, fin}], pres, ancla: {hasta, tope}, reu, senal, rpm: [], vac: {}, prox}.
## Azar propio (Huella de semilla y semana) solo para la votación del Senado. Cifras en leyes.json › banco_central (ilustrativas).

const MODULO := "bc"
const CLAVE := "bc"
const PERFILES := ["halcon", "tecnico", "paloma"]
const _NADA := {}

var _ref: WeakRef


func _init(p_motor: MotorTurno) -> void:
	_ref = weakref(p_motor)


func cfg() -> Dictionary:
	## Sección leyes.json › banco_central ({} si no existe: el módulo queda apagado).
	return (_ref.get_ref() as MotorTurno).catalogo_leyes.get("banco_central", _NADA)


func activo() -> bool:
	## ¿Hay Banco Central con decisiones en esta partida? Solo en gobierno, con el módulo encendido y la economía cargada.
	var _m: MotorTurno = _ref.get_ref()
	var c := cfg()
	return not c.is_empty() and bool(c.get("activo", false)) and _m.estado.etapa == "gobierno" and _m.economia.tiene("tasa") and _m.economia.tiene("inflacion")


func estado() -> Dictionary:
	## Estado del módulo (solo lectura: {} si aún no empezó).
	return (_ref.get_ref() as MotorTurno).estado.extra.get(CLAVE, _NADA)


func _st() -> Dictionary:
	var _m: MotorTurno = _ref.get_ref()
	var e := _m.estado
	if not e.extra.has(CLAVE):
		var c := cfg()
		var k: Dictionary = c["consejo"]
		var sem := _m.eventos.semana_abs()
		var cons: Array = []
		for i in range((k["inicial"] as Array).size()):
			cons.append({"p": String(k["inicial"][i]), "n": String(k["nombres"][i % (k["nombres"] as Array).size()]), "fin": sem + int(k["primer_vencimiento"]) + i * int(k["cada_semanas"])})
		e.extra[CLAVE] = {"cur": e.registro_acciones.size(), "exp": float(c["expectativas"]["inicial"]), "cred": float(c["credibilidad"]["inicial"]),
			"cons": cons, "pres": 0, "ancla": {}, "reu": -1000, "anc_ult": -1000, "pre_ult": -1000, "senal": {}, "rpm": [], "vac": {}, "nom": 0}
	return e.extra[CLAVE]


func sesgo() -> float:
	## Sesgo del Consejo de −1 (palomas) a 1 (halcones): el promedio de sus perfiles.
	var st := estado()
	if st.is_empty():
		return 0.0
	var p: Dictionary = cfg()["consejo"]["perfiles"]
	var s := 0.0
	for c in st["cons"]:
		s += float(p[String(c["p"])]["sesgo"])
	return s / float(maxi(1, (st["cons"] as Array).size()))


func neutral() -> float:
	## Tasa neutral: la media de la tasa en la economía (leyes.json › economia › indicadores).
	return (_ref.get_ref() as MotorTurno).economia.media("tasa")


func semanas_para_reunion() -> int:
	## Semanas que faltan para la próxima decisión de tasa (con el informe trimestral).
	var e := (_ref.get_ref() as MotorTurno).estado
	var serie: Array = e.economia.get("serie", [])
	if serie.is_empty():
		return 0
	return maxi(1, int((_ref.get_ref() as MotorTurno).catalogo_leyes["economia"]["semanas_informe"]) - (int(e.economia["semana"]) - int(serie.back()["semana"])))


func paso_regla() -> float:
	## Cambio de tasa que decidiría hoy el Consejo (múltiplo del paso, acotado; sin la presión): solo lectura.
	var _m: MotorTurno = _ref.get_ref()
	var st := estado()
	var r: Dictionary = cfg()["regla"]
	var ec := _m.economia
	var obj := neutral() + float(r["peso_inflacion"]) * (ec.valor("inflacion") - float(cfg()["meta"])) + float(r["peso_expectativas"]) * float(st.get("exp", 0.0)) \
			- float(r["peso_brecha"]) * maxf(0.0, float(r["crecimiento_ref"]) - ec.valor("crecimiento")) + float(r["sesgo"]) * sesgo()
	var paso := float(r["paso"])
	return clampf(snappedf((obj - ec.valor("tasa")) * float(r["ajuste"]), paso), -float(r["max_paso"]), float(r["max_paso"]))


func paso_con_presion(paso: float) -> float:
	## La presión pública en curso: un Consejo de palomas cede un paso; uno técnico o halcón sube otro para mostrar su independencia.
	var st := estado()
	if st.is_empty() or int(st["pres"]) <= (_ref.get_ref() as MotorTurno).eventos.semana_abs():
		return paso
	var a: Dictionary = cfg()["acciones"]["presion"]
	return paso - float(a["baja_palomas"]) if sesgo() < 0.0 else paso + float(a["sube_halcones"])


# ---------------------------------------------------------------- decisiones
func verificar(accion: String, perfil: String = "") -> Dictionary:
	## ¿Se puede `accion` (reunion, presion, ancla, nombrar) ahora? {ok, razon}.
	var _m: MotorTurno = _ref.get_ref()
	var st := estado()
	if not activo() or st.is_empty():
		return {"ok": false, "razon": "bc_no_disponible"}
	var c := cfg()
	var sem := _m.eventos.semana_abs()
	if accion == "nombrar":
		if (st["vac"] as Dictionary).is_empty():
			return {"ok": false, "razon": "bc_sin_vacante"}
		if not PERFILES.has(perfil) or (st["vac"]["probados"] as Array).has(perfil):
			return {"ok": false, "razon": "bc_perfil_invalido"}
		if float(c["consejo"]["rechazo"]["capital"]) > _m.estado.ind("capital"):
			return {"ok": false, "razon": "capital_insuficiente"}
		return {"ok": true}
	if not c["acciones"].has(accion):
		return {"ok": false, "razon": "bc_no_disponible"}
	var a: Dictionary = c["acciones"][accion]
	var ult := {"reunion": "reu", "presion": "pre_ult", "ancla": "anc_ult"}
	if sem - int(st[ult[accion]]) < int(a["enfriamiento"]):
		return {"ok": false, "razon": "bc_reciente", "semanas": int(a["enfriamiento"]) - (sem - int(st[ult[accion]]))}
	if accion == "ancla" and not (st["ancla"] as Dictionary).is_empty():
		return {"ok": false, "razon": "bc_ancla_vigente"}
	if int(a.get("movimientos", 0)) > _m.estado.pa_actual:
		return {"ok": false, "razon": "pa_insuficiente"}
	if float(a.get("capital", 0.0)) > _m.estado.ind("capital"):
		return {"ok": false, "razon": "capital_insuficiente"}
	return {"ok": true}


func decidir(accion: String, perfil: String = "") -> Dictionary:
	## Reunión reservada, presión pública, ancla fiscal o nombrar consejero (entrada «ext»). {ok, razon, ...}.
	var v := verificar(accion, perfil)
	if not bool(v["ok"]):
		return v
	(_ref.get_ref() as MotorTurno).estado.registrar_entrada("ext", {"modulo": MODULO, "accion": accion, "a": perfil, "b": ""})
	return _aplicar(accion, perfil)


func reproducir(ent: Dictionary) -> void:
	## Replay de una entrada «ext» del módulo.
	if bool(verificar(String(ent["accion"]), String(ent["a"]))["ok"]):
		_aplicar(String(ent["accion"]), String(ent["a"]))


func _aplicar(accion: String, perfil: String) -> Dictionary:
	var _m: MotorTurno = _ref.get_ref()
	var st := _st()
	var c := cfg()
	var sem := _m.eventos.semana_abs()
	var causa := String(c["texto_motivo"])
	if accion == "nombrar":
		return _nombrar(_m, st, perfil, sem)
	var a: Dictionary = c["acciones"][accion]
	_m.estado.pa_actual -= int(a.get("movimientos", 0))
	if a.has("capital"):
		_m.fx.sumar_ind("capital", -float(a["capital"]), causa)
	st["cred"] = clampf(float(st["cred"]) + float(a["credibilidad"]), 0.0, 100.0)
	_expectativas(st, float(a["expectativas"]))
	var det := {"fase": accion}
	match accion:
		"reunion":
			st["reu"] = sem
			st["senal"] = {"sem": sem, "paso": paso_con_presion(paso_regla())}
		"presion":
			st["pre_ult"] = sem
			st["pres"] = sem + int(a["semanas"])
			_m.fx.delta_aprobacion(float(a["aprobacion"]), "")
			_m.fx.anotar("aprobacion", causa, float(a["aprobacion"]))
			_m.economia.ajustar({"dolar": float(a["dolar"])})
			det["prensa"] = "traspie"
			det["ref"] = "@bc_presion"
		"ancla":
			st["anc_ult"] = sem
			st["ancla"] = {"hasta": sem + int(a["semanas"]), "tope": float(a["tope_gasto"])}
			det["prensa"] = "economia_buena"
			det["ref"] = "@bc_ancla"
	_m.estado.registrar_accion("banco_central", det, true)
	return {"ok": true, "exp": float(st["exp"]), "cred": float(st["cred"])}


func prob_senado() -> float:
	## Probabilidad (0 a 1) de que el Senado dé su acuerdo al consejero que propongas hoy (sin azar).
	var _m: MotorTurno = _ref.get_ref()
	return _m.legal.prob_acuerdo_senado(_m.estado, cfg()["consejo"]["quorum"])


func _nombrar(_m: MotorTurno, st: Dictionary, perfil: String, sem: int) -> Dictionary:
	## El Senado vota la propuesta (azar propio: Huella de semilla, semana y perfil). Aprobado, ocupa el cupo; rechazado, cuesta capital.
	var k: Dictionary = cfg()["consejo"]
	var vac: Dictionary = st["vac"]
	var p := prob_senado()
	var tiro := float(Huella.fnv32("%d:%d:bc:%s" % [_m.estado.semilla, sem, perfil]) % 10000) / 10000.0
	var ok := tiro < p
	var det := {"fase": "nombrar", "perfil": perfil, "ok": ok, "prob": roundf(p * 100.0) / 100.0}
	if ok:
		var i := int(vac["i"])
		st["cons"][i] = {"p": perfil, "n": String(vac["cands"][perfil]), "fin": sem + int(k["periodo_semanas"])}
		st["vac"] = {}
		st["nom"] = int(st["nom"]) + 1
		_expectativas(st, float(k["perfiles"][perfil]["expectativas"]))
	else:
		(vac["probados"] as Array).append(perfil)
		_m.fx.sumar_ind("capital", float(k["rechazo"]["capital"]), String(cfg()["texto_motivo"]))
		det["prensa"] = "ley_rechazada"
		det["ref"] = "@bc_consejero"
	_m.estado.registrar_accion("banco_central", det, true)
	return {"ok": true, "aprobado": ok, "prob": p}


func _expectativas(st: Dictionary, delta: float) -> void:
	st["exp"] = clampf(float(st["exp"]) + delta, 0.0, float(cfg()["expectativas"]["max"]))


# ---------------------------------------------------------------- semana
func amanecer() -> void:
	## Cada semana de gobierno: gasto de la semana → expectativas → inflación; ancla fiscal; efecto de la tasa; reunión de tasa con el
	## informe trimestral; vencimiento de un consejero.
	var _m: MotorTurno = _ref.get_ref()  # = activo() y la semana mínima, con la configuración leída una vez
	var c := cfg()
	var e := _m.estado
	if c.is_empty() or not bool(c.get("activo", false)) or e.etapa != "gobierno" or e.turno_actual < int(c["semana_minima"]):
		return
	var ec := _m.economia
	if not ec.tiene("tasa") or not ec.tiene("inflacion"):
		return
	var st := _st()
	var sem := e.dias_carrera / e.dias_por_turno + e.turno_actual  # = semana_abs()
	var x: Dictionary = c["expectativas"]
	var cr: Dictionary = c["credibilidad"]
	var gasto := _gasto(_m, st)
	var d := float(x["por_gasto"]) * (gasto - float(x["gasto_neutro"])) + float(x["por_caja"]) * maxf(0.0, float(x["caja_umbral"]) - e.ind("fiscal")) \
			+ float(x["por_inflacion"]) * (ec.valor("inflacion") - float(c["meta"])) - float(x["reversion"]) * float(st["exp"]) \
			- float(x["por_credibilidad"]) * (float(st["cred"]) - float(cr["base"]))
	st["exp"] = clampf(float(st["exp"]) + d, 0.0, float(x["max"]))  # = _expectativas(st, d)
	var cred := float(st["cred"])
	st["cred"] = cred + (float(cr["base"]) - cred) * float(cr["reversion"])
	if not (st["ancla"] as Dictionary).is_empty():
		_ancla(_m, st, gasto, sem)
	ec.ajustar({"inflacion": float(st["exp"]) * float(x["traspaso_inflacion"])})
	var ef: Dictionary = c["efectos"]
	var brecha := ec.valor("tasa") - ec.media("tasa")  # (= neutral()) fuera de una banda alrededor de la neutral (dentro de ella la tasa no se siente)
	brecha = signf(brecha) * maxf(0.0, absf(brecha) - float(ef["banda"]))
	var causa := String(c["texto_motivo_tasa"])
	var tope := float(ef["tope_aprobacion"])
	var ap := clampf(float(ef["aprobacion_por_punto"]) * brecha, -tope, tope)
	if not is_zero_approx(ap):
		_m.fx.delta_aprobacion(ap, "")
		_m.fx.anotar("aprobacion", causa, ap)
	_m.fx.sumar_ind("fiscal", float(ef["fiscal_por_punto"]) * brecha, causa)
	if ec.toca_informe():
		_reunion(_m, st, sem)
	_consejo(_m, st, sem)


func _gasto(_m: MotorTurno, st: Dictionary) -> float:
	## Puntos de caja que comprometieron las cartas jugadas desde la lectura anterior.
	var reg := _m.estado.registro_acciones
	var desde := int(st["cur"])
	if desde > reg.size():
		desde = 0
	st["cur"] = reg.size()
	var pos: Array = _m.mod.reg_idx.al_dia(reg).de("carta")
	var g := 0.0
	if pos.is_empty() or pos[-1] < desde:
		return g
	var cpi := _m._cartas_por_id
	var legal := _m.legal
	for k in range(IndiceRegistro.desde_pos(pos, desde), pos.size()):
		var carta: Dictionary = cpi.get(reg[pos[k]]["detalle"]["id"], _NADA)
		if not carta.is_empty():
			g += legal.costo_fiscal_carta(carta)
	return g


func _ancla(_m: MotorTurno, st: Dictionary, gasto: float, sem: int) -> void:
	## Ancla fiscal vigente: gastar sobre el tope la rompe (castigo); llegar al plazo la cumple.
	var an: Dictionary = st["ancla"]
	if an.is_empty():
		return
	var a: Dictionary = cfg()["acciones"]["ancla"]
	if gasto > float(an["tope"]):
		var r: Dictionary = a["romper"]
		st["cred"] = clampf(float(st["cred"]) + float(r["credibilidad"]), 0.0, 100.0)
		_expectativas(st, float(r["expectativas"]))
		_m.fx.delta_aprobacion(float(r["aprobacion"]), "")
		_m.fx.anotar("aprobacion", String(cfg()["texto_motivo"]), float(r["aprobacion"]))
		st["ancla"] = {}
		_m.estado.registrar_accion("banco_central", {"fase": "ancla_rota", "prensa": "traspie", "ref": "@bc_ancla_rota"}, true)
	elif sem >= int(an["hasta"]):
		st["cred"] = clampf(float(st["cred"]) + float(a["cumplida"]), 0.0, 100.0)
		st["ancla"] = {}
		_m.estado.registrar_accion("banco_central", {"fase": "ancla_cumplida"}, true)


func _reunion(_m: MotorTurno, st: Dictionary, sem: int) -> void:
	## Decisión de tasa del trimestre: la regla, la presión en curso y el sesgo del Consejo.
	var paso := paso_con_presion(paso_regla())
	var ec := _m.economia
	if not is_zero_approx(paso):
		ec.ajustar({"tasa": paso})
		var serie: Array = _m.estado.economia["serie"]  # el punto del trimestre (recién agregado) lleva la tasa ya decidida: el próximo informe compara con ella
		serie.back()["valores"]["tasa"] = ec.valor("tasa")
	var rpm: Array = st["rpm"]
	rpm.append({"sem": sem, "paso": paso, "tasa": roundf(ec.valor("tasa") * 100.0) / 100.0, "exp": roundf(float(st["exp"]) * 100.0) / 100.0})
	while rpm.size() > int(cfg()["historial"]):
		rpm.remove_at(0)
	st["senal"] = {}
	var det := {"fase": "rpm", "paso": paso}
	var fuerte := float(cfg()["regla"]["paso_noticia"])
	if paso >= fuerte:
		det["prensa"] = "economia_mala"
		det["ref"] = "@bc_sube"
	elif paso <= -fuerte:
		det["prensa"] = "economia_buena"
		det["ref"] = "@bc_baja"
	_m.estado.registrar_accion("banco_central", det, true)


func _consejo(_m: MotorTurno, st: Dictionary, sem: int) -> void:
	## Vence un consejero: se abre el cupo con tres candidaturas ficticias (una por perfil). Sin propuesta en el plazo, lo ocupa un técnico de carrera.
	var k: Dictionary = cfg()["consejo"]
	var vac: Dictionary = st["vac"]
	if not vac.is_empty():
		if sem > int(vac["hasta"]):
			st["cons"][int(vac["i"])] = {"p": "tecnico", "n": String(vac["cands"]["tecnico"]), "fin": sem + int(k["periodo_semanas"])}
			st["vac"] = {}
			_m.estado.registrar_accion("banco_central", {"fase": "vacante_sin_nombrar"}, true)
		return
	var cons: Array = st["cons"]
	for i in range(cons.size()):
		if int(cons[i]["fin"]) <= sem:
			var nombres: Array = k["candidatos"]
			var h := Huella.fnv32("%d:%d:bc_cands" % [_m.estado.semilla, sem])
			var cands := {}
			for j in range(PERFILES.size()):
				cands[PERFILES[j]] = String(nombres[(h + j * 7) % nombres.size()])
			st["vac"] = {"i": i, "desde": sem, "hasta": sem + int(k["plazo_nombrar"]), "cands": cands, "probados": [], "sale": String(st["cons"][i]["n"])}
			_m.estado.registrar_accion("banco_central", {"fase": "vacante"}, true)
			return
