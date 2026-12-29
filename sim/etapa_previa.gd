class_name EtapaPrevia
extends RefCounted
## Etapa previa a la campaña (etapa 3 de docs/DISENO_CONGRESO_ELECCION.md, docs/DECISIONES.md §DZ): 8 semanas desde el 27-jul-2025 con
## inscripción de candidaturas parlamentarias por región hasta el 18-ago-2025. Reglas reales de la Ley 18.700 (art. 3 bis y 4): tope de
## escaños + 1 por distrito (por región: diputados + distritos) y ningún sexo sobre el 60 % del total nacional del partido (si se incumple,
## se rechazan todas). Las cartas jugadas en la etapa preparan la lista de una región (puntos de voto ilustrativos, con tope).
## Estado: estado.extra["previa"] = {ciclo, listas: {region: {m, h}}, calidad: {region: float}, cerrada, rechazada}.
## Sin estado de la etapa para el ciclo en curso (partidas sin etapa previa y guardados de versión ≤ 12) las candidaturas son automáticas:
## una lista completa por región con la cuota cumplida, que es exactamente la elección de la etapa 1.

var _ref: WeakRef  # referencia débil: evita el ciclo RefCounted motor <-> módulo
var m: MotorTurno:
	get:
		return _ref.get_ref() as MotorTurno


func _init(p_motor: MotorTurno) -> void:
	_ref = weakref(p_motor)


func cfg() -> Dictionary:
	## Fila data/leyes.json › etapa_previa ({} si no existe).
	return (_ref.get_ref() as MotorTurno).catalogo_leyes.get("etapa_previa", {})


func iniciar() -> void:
	## Al aplicar el partido: si el partido pide la etapa previa (partida nueva desde la interfaz) y está activa, la partida empieza en ella.
	var _m: MotorTurno = _ref.get_ref()  # una sola resolución de la referencia débil por llamada (§EX)
	var c := cfg()
	var e := _m.estado
	if not bool(c.get("activo", false)) or not bool(e.partido.get("previa", false)):
		return
	if bool(c.get("solo_primer_ciclo", true)) and e.ciclo != 1:
		return
	e.etapa = "previa"
	e.extra["previa"] = {"ciclo": e.ciclo, "listas": {}, "calidad": {}, "cerrada": false, "rechazada": false, "pacto": []}
	_m.mod.partido.iniciar()  # partido estructurado (§EB)


func _st() -> Dictionary:
	var _m: MotorTurno = _ref.get_ref()  # una sola resolución de la referencia débil por llamada (§EX)
	var st: Dictionary = _m.estado.extra.get("previa", {})
	return st if int(st.get("ciclo", -1)) == _m.estado.ciclo else {}


func corta() -> bool:
	## true en la etapa previa corta antes de una campaña que no es la primera (PreviaCiclos): sin fechas fijas del Servel de 2025.
	return bool(_st().get("corta", false))


func hay_previa() -> bool:
	## true si este periodo de la carrera tuvo (o tiene) etapa previa: sus candidaturas son las inscritas y no las automáticas.
	return not _st().is_empty()


func semana_partido() -> bool:
	## true si la partida tiene la semana del partido (§ER): una semana jugable al principio de la etapa, antes de las semanas electorales.
	return bool(cfg().get("semana_partido", {}).get("activo", false)) and bool((_ref.get_ref() as MotorTurno).estado.partido.get("semana_partido", false)) and not bool(_st().get("corta", false))


func es_semana_partido() -> bool:
	## true durante la semana del partido (semana 1 de la etapa previa de una partida con la marca).
	var _m: MotorTurno = _ref.get_ref()  # una sola resolución de la referencia débil por llamada (§EX)
	return semana_partido() and _m.estado.etapa == "previa" and not _st().is_empty() and _m.estado.turno_actual == 1


func semanas() -> int:
	## Semanas de la etapa previa (leyes.json › etapa_previa › semanas), más la semana del partido si la hay; la corta (PreviaCiclos) las suyas.
	var st := _st()
	return int(st["semanas"]) if bool(st.get("corta", false)) else int(cfg().get("semanas", 8)) + (1 if semana_partido() else 0)


func fecha_inicio() -> String:
	## Primer día de la etapa: fecha_inicio, o dias antes con la semana del partido (20-jul-2025). Mismo fin y mismo cierre de inscripción.
	return EtapaPrevia.inicio(cfg(), semana_partido())


static func inicio(c: Dictionary, con_semana_partido: bool) -> String:
	## Fecha ISO de inicio de la etapa previa según los datos y la marca de la partida (la usan también Barras y el director de eventos).
	var base := String(c.get("fecha_inicio", "2025-07-27"))
	if not con_semana_partido or not bool(c.get("semana_partido", {}).get("activo", false)):
		return base
	var t := Time.get_unix_time_from_datetime_string(base + "T00:00:00") - int(c["semana_partido"]["dias"]) * 86400
	return Time.get_date_string_from_unix_time(t)


static func _dias_entre(desde_iso: String, hasta_iso: String) -> int:
	return int((Time.get_unix_time_from_datetime_string(hasta_iso + "T00:00:00") - Time.get_unix_time_from_datetime_string(desde_iso + "T00:00:00")) / 86400)


func ultima_semana_inscripcion() -> int:
	## Semana de la etapa (1..semanas) que contiene la fecha de cierre de la inscripción (18-ago-2025 → semana 4; 5 con la semana del partido).
	if bool(_st().get("corta", false)):
		return PreviaCiclos.semana_cierre(_ref.get_ref() as MotorTurno, semanas())
	var d := _dias_entre(fecha_inicio(), String(cfg()["fecha_limite_inscripcion"]))
	return clampi(d / (_ref.get_ref() as MotorTurno).estado.dias_por_turno + 1, 1, semanas())


func inscripcion_abierta() -> bool:
	## true mientras se puede inscribir: etapa previa en curso hasta la semana que contiene el cierre del Servel.
	var _m: MotorTurno = _ref.get_ref()  # una sola resolución de la referencia débil por llamada (§EX)
	var st := _st()
	return _m.estado.etapa == "previa" and not st.is_empty() and not bool(st["cerrada"]) and _m.estado.turno_actual <= ultima_semana_inscripcion()


func cupo_max(region: String) -> int:
	## Tope legal de candidaturas en la región: escaños a elegir + 1 por cada distrito (art. 4 de la Ley 18.700). 0 si la región no existe.
	var _m: MotorTurno = _ref.get_ref()  # una sola resolución de la referencia débil por llamada (§EX)
	var ce: Dictionary = _m.catalogo_leyes.get("congreso_electo", {})
	var dip: Dictionary = EleccionParlamentaria.diputados_del_ciclo(ce, _m.estado.ciclo) if not ce.is_empty() else {}
	if not dip.has(region):
		return 0
	return int(dip[region]) + int(cfg()["distritos_por_region"].get(region, 1))


func regiones() -> Array:
	## Ids de las regiones con diputados en la elección de este ciclo.
	var _m: MotorTurno = _ref.get_ref()  # una sola resolución de la referencia débil por llamada (§EX)
	var ce: Dictionary = _m.catalogo_leyes.get("congreso_electo", {})
	return EleccionParlamentaria.diputados_del_ciclo(ce, _m.estado.ciclo).keys() if not ce.is_empty() else []


func lista(region: String) -> Dictionary:
	## Candidaturas inscritas en la región: {(_ref.get_ref() as MotorTurno), h} (mujeres y hombres); vacío si no hay.
	return _st().get("listas", {}).get(region, {})


func verificar(region: String, mujeres: int, hombres: int) -> Dictionary:
	## {ok} o {ok: false, razon} sin cambiar nada: etapa, cierre, región y tope legal.
	if (_ref.get_ref() as MotorTurno).estado.etapa != "previa" or _st().is_empty():
		return {"ok": false, "razon": "fuera_de_previa"}
	if not inscripcion_abierta():
		return {"ok": false, "razon": "inscripcion_cerrada"}
	if cupo_max(region) == 0:
		return {"ok": false, "razon": "region_invalida"}
	if mujeres < 0 or hombres < 0 or mujeres + hombres > cupo_max(region):
		return {"ok": false, "razon": "cupos_excedidos", "maximo": cupo_max(region)}
	return {"ok": true}


func inscribir(region: String, mujeres: int, hombres: int) -> Dictionary:
	## Inscribe (o reemplaza) la lista de la región; 0 y 0 la retira. Gratis en movimientos; solo hasta el cierre del Servel.
	var _m: MotorTurno = _ref.get_ref()  # una sola resolución de la referencia débil por llamada (§EX)
	var v := verificar(region, mujeres, hombres)
	if not bool(v["ok"]):
		return v
	_m.estado.registrar_entrada("inscribir", {"region": region, "mujeres": mujeres, "hombres": hombres})
	var listas: Dictionary = _st()["listas"]
	if mujeres + hombres == 0:
		listas.erase(region)
	else:
		listas[region] = {"m": mujeres, "h": hombres}
	_m.estado.registrar_accion("inscribir", {"region": region, "mujeres": mujeres, "hombres": hombres})
	return {"ok": true, "cuota": cuota()}


func lista_completa(region: String) -> Dictionary:
	## Propuesta de lista completa para la región con alternancia de sexos: {(_ref.get_ref() as MotorTurno), h} (mitad y mitad; el impar va a mujeres).
	var n := cupo_max(region)
	return {"m": n - n / 2, "h": n / 2}


func inscribir_todas() -> int:
	## Atajo de la interfaz: inscribe una lista completa en cada región que aún no tiene. Devuelve cuántas inscribió.
	var n := 0
	for r in regiones():
		if lista(String(r)).is_empty():
			var l := lista_completa(String(r))
			if bool(inscribir(String(r), int(l["m"]), int(l["h"]))["ok"]):
				n += 1
	return n


func cuota() -> Dictionary:
	## Cuota de género nacional del partido: {total, mujeres, hombres, ok}. Con 0 candidaturas no hay incumplimiento (tampoco escaños).
	var mu := 0
	var ho := 0
	for r in _st().get("listas", {}).values():
		mu += int(r["m"])
		ho += int(r["h"])
	var total := mu + ho
	var tope := float(cfg()["cuota_max_sexo"])  # 6 / 10 da exactamente el mismo número que 0,6: la división no deja margen de redondeo
	return {"total": total, "mujeres": mu, "hombres": ho, "ok": total == 0 or float(maxi(mu, ho)) / float(total) <= tope}


func regiones_sin_inscribir() -> Array[String]:
	## Regiones que aún no tienen candidaturas inscritas.
	var out: Array[String] = []
	for r in regiones():
		if lista(String(r)).is_empty():
			out.append(String(r))
	return out


func jugar_carta(carta: Dictionary, region_id: String) -> Dictionary:
	## Carta jugada en la etapa previa: se presenta como preparación de la lista en la región elegida (o el bastión). Sin promesa.
	var _m: MotorTurno = _ref.get_ref()  # una sola resolución de la referencia débil por llamada (§EX)
	var st := _st()
	var reg := region_id if region_id != "" else String(_m.estado.partido.get("region_bastion", ""))
	if reg == "" or cupo_max(reg) == 0:
		reg = String(regiones()[0]) if not regiones().is_empty() else ""
	var cal: Dictionary = st["calidad"]
	var antes := float(cal.get(reg, 0.0))
	cal[reg] = minf(float(cfg()["tope_calidad"]), antes + (float(cfg()["calidad_por_carta"]) + _m.mod.partido.calidad_extra()) * float(carta.get("costo_pa", 1)))
	var res := {"previa": true, "region": reg, "calidad": float(cal[reg]), "sube": float(cal[reg]) - antes, "delta_aprobacion": 0.0, "apr_region": 0.0}
	var ca := _cfg_apr()
	if not ca.is_empty() and reg != "":  # §R12-aprobacion: la precampaña también se nota en la aprobación de la región (una fracción de lo que daría la campaña)
		var e := _m.estado
		var camp: Dictionary = _m.catalogo_leyes["campana"]
		var ef := 0.0
		for x in carta.get("efectos", []):
			if x["ind"] == "aprobacion":
				ef += float(x.get("campana", x["delta"]))  # el mismo valor que la carta tendría en campaña
		var n0 := e.ind("aprobacion")
		var r0 := float(e.aprobacion_regional.get(reg, 0.0))
		_m.fx.delta_aprobacion(float(ca["fraccion_campana"]) * maxf(float(camp["piso_aprobacion_carta"]), (float(camp["aprobacion_base_por_carta"]) + ef) * float(_m._h("bono_aprobacion_promesa"))), reg, true)
		res["delta_aprobacion"] = e.ind("aprobacion") - n0
		res["apr_region"] = float(e.aprobacion_regional.get(reg, 0.0)) - r0
		_m.fx.anotar("aprobacion", String(ca["texto_carta"]), float(res["delta_aprobacion"]))
	return res


func _cfg_apr() -> Dictionary:
	return cfg().get("aprobacion", {})


func amanecer() -> void:
	## Amanecer de cada semana de la etapa previa desde la segunda (§R12-aprobacion): lo ganado vuelve reversion_semanal hacia la base del partido y el
	## clima de la precampaña mueve la aprobación nacional ±clima_semanal (hash de semilla y semana: no usa el azar de la partida).
	var _m: MotorTurno = _ref.get_ref()  # una sola resolución de la referencia débil por llamada (§EX)
	var e := _m.estado
	var c := _cfg_apr()
	if e.etapa != "previa" or c.is_empty() or _st().is_empty() or e.turno_actual <= 1:
		return
	var a0 := e.ind("aprobacion")
	_m.regiones.revertir_a_base(e, float(c["reversion_semanal"]))
	_m.fx.anotar("aprobacion", String(c["texto_reversion"]), e.ind("aprobacion") - a0)
	var clave := "%d:%d:clima_previa" % [e.semilla, e.turno_actual] + (":%d" % e.ciclo if corta() else "")  # la etapa corta no repite el clima de la primera
	var u := float(Huella.fnv32(clave) % 10001) / 10000.0 * 2.0 - 1.0
	var a1 := e.ind("aprobacion")
	_m.fx.delta_aprobacion(u * float(c["clima_semanal"]), "")
	_m.fx.anotar("aprobacion", String(c["texto_clima"]), e.ind("aprobacion") - a1)


func tras_cerrar() -> void:
	## Después de avanzar el turno: cierra la inscripción al pasar la fecha del Servel (verifica la cuota) y, al completar las semanas, abre la campaña.
	var _m: MotorTurno = _ref.get_ref()  # una sola resolución de la referencia débil por llamada (§EX)
	var e := _m.estado
	if e.etapa == "previa" or e.etapa == "campana":
		_m.mod.partido.semana()  # la militancia crece hasta la elección (§EB)
		_m.mod.personal.semana()  # organigrama, cargos semanales y escándalos del partido (§R12-estructura)
	if e.etapa != "previa":
		return
	var st := _st()
	if delegada() and inscripcion_abierta():
		_plan_sin_entradas()  # la secretaría general mantiene las listas cada semana mientras la inscripción sigue abierta (R12)
	if not bool(st["cerrada"]) and e.turno_actual > ultima_semana_inscripcion():
		st["cerrada"] = true
		st["rechazada"] = not bool(cuota()["ok"]) and PreviaCiclos.rige_cuota(_m)  # art. 3 bis: se rechazan todas (desde la Ley 20.840)
		e.registrar_accion("cierre_inscripcion", {"rechazada": st["rechazada"], "cuota": cuota()})
	if e.turno_actual > semanas():
		if bool(st.get("corta", false)):
			PreviaCiclos.al_terminar(_m)
		e.etapa = "campana"
		e.turno_actual = 1
		e.dia_actual = 1
		if bool(st.get("corta", false)):
			RelojPeriodos.marcar(e)  # la campaña cuenta sus semanas desde 1: sin la marca, «Tu red» retrocedía las de la etapa corta


func bono(region: String) -> float:
	## Puntos de voto que suma la lista de la región: lista completa (proporcional a los cupos llenados) + preparación con cartas.
	var l := lista(region)
	if l.is_empty():
		return 0.0
	return _bono_con(region, float(int(l["m"]) + int(l["h"])) / float(maxi(1, cupo_max(region))))


func bono_estimado(region: String) -> float:
	## Como bono, pero en una región sin lista estima el de una lista completa (para la proyección de ListasParlamentarias).
	return bono(region) if not lista(region).is_empty() else _bono_con(region, 1.0)


func _bono_con(region: String, lleno: float) -> float:
	var b := float(cfg()["bono_lista_completa"]) * lleno + float(_st()["calidad"].get(region, 0.0)) + (_ref.get_ref() as MotorTurno).mod.partido.bono(region)
	return b - penalizacion_delegada()


func listas_para_eleccion() -> Dictionary:
	## {region: {cupos, bono}} para EleccionParlamentaria.calcular; {} = candidaturas automáticas (sin etapa previa en este periodo).
	var st := _st()
	if st.is_empty():
		return {}
	var out := {}
	for r in regiones():
		var l := lista(String(r))
		var n := 0 if (l.is_empty() or bool(st["rechazada"])) else int(l["m"]) + int(l["h"])
		out[String(r)] = {"cupos": n, "bono": bono(String(r)) if n > 0 else 0.0}
		if not pacto().is_empty():
			out[String(r)]["pacto"] = pacto().map(func(id: String) -> float: return aporte(id))
	return out


# ---------------------------------------------------------------- Pactos electorales (etapa 4, §EA)
func _cfg_pacto() -> Dictionary:
	return (_ref.get_ref() as MotorTurno).catalogo_leyes.get("pactos_electorales", {})


func pacto() -> Array[String]:
	## Ids de los partidos ficticios (data/coalicion.json) con que vas en lista común; vacío si no hay pacto.
	var out: Array[String] = []
	out.assign(_st().get("pacto", []))
	return out


func distancia(id: String) -> float:
	## Distancia ideológica entre tu partido y el aliado (suma de diferencias en los dos ejes, 0 a 4).
	var _m: MotorTurno = _ref.get_ref()  # una sola resolución de la referencia débil por llamada (§EX)
	var ide: Dictionary = _m.coalicion.partidos[id]["ideologia"]
	var p := _m.estado.partido
	return absf(float(p.get("eje_eco", 0.0)) - float(ide["eco"])) + absf(float(p.get("eje_inst", 0.0)) - float(ide["inst"]))


func aporte(id: String) -> float:
	## Puntos de voto que el aliado suma a la lista común en cada región (ilustrativo: proporcional a sus diputados).
	return float(_cfg_pacto()["aporte_por_diputado"]) * float((_ref.get_ref() as MotorTurno).coalicion.partidos[id]["escanos_camara"])


func verificar_pacto(id: String, firmar: bool) -> Dictionary:
	## {ok} o {ok: false, razon}: solo en la etapa previa hasta el cierre de inscripción, con partidos afines y un tope de aliados.
	var _m: MotorTurno = _ref.get_ref()  # una sola resolución de la referencia débil por llamada (§EX)
	if not bool(_cfg_pacto().get("activo", false)) or _m.estado.etapa != "previa" or _st().is_empty():
		return {"ok": false, "razon": "fuera_de_previa"}
	if not inscripcion_abierta():
		return {"ok": false, "razon": "inscripcion_cerrada"}
	if not _m.coalicion.partidos.has(id) or id == String(_m.estado.partido.get("partido_base", "")):
		return {"ok": false, "razon": "partido_invalido"}
	if not firmar:
		return {"ok": true} if pacto().has(id) else {"ok": false, "razon": "partido_invalido"}
	if pacto().has(id):
		return {"ok": false, "razon": "ya_en_pacto"}
	if pacto().size() >= int(_cfg_pacto()["max_aliados"]):
		return {"ok": false, "razon": "pacto_lleno", "maximo": int(_cfg_pacto()["max_aliados"])}
	if distancia(id) > float(_cfg_pacto()["distancia_max"]):
		return {"ok": false, "razon": "pacto_lejano"}
	return {"ok": true}


func pactar(id: String, firmar: bool) -> Dictionary:
	## Firma (o deja) una lista común con un partido ficticio. Sin costo en movimientos; se registra la entrada «pacto».
	var _m: MotorTurno = _ref.get_ref()  # una sola resolución de la referencia débil por llamada (§EX)
	var v := verificar_pacto(id, firmar)
	if not bool(v["ok"]):
		return v
	_m.estado.registrar_entrada("pacto", {"accion": "firmar" if firmar else "salir", "id": id})
	var lista: Array = _st()["pacto"]
	if firmar:
		lista.append(id)
	else:
		lista.erase(id)
	_m.estado.registrar_accion("pacto", {"id": id, "firmar": firmar})
	return {"ok": true, "pacto": pacto()}


# ---------------------------------------------------------------- Plan recomendado y delegación en la secretaría general (R12)
func _cfg_delegacion() -> Dictionary:
	return cfg().get("delegacion", {})


func delegada() -> bool:
	## true si la secretaría general arma y mantiene las listas (diputados y senadores) en vez del jugador.
	return bool(_st().get("delegada", false))


func penalizacion_delegada() -> float:
	## Puntos de voto que se pierden por región con las listas delegadas (menos cuidado en la calidad de los candidatos, ilustrativo);
	## la secretaría general los alivia y más si su titular tiene el oficio. 0 sin delegar.
	if not delegada():
		return 0.0
	var c := _cfg_delegacion()
	var alivio := float(c.get("alivio_secretaria", 0.0)) * (_ref.get_ref() as MotorTurno).mod.partido.peso_secretaria()
	return float(c.get("penalizacion_bono", 0.0)) * maxf(0.0, 1.0 - alivio)


func verificar_listas(accion: String) -> Dictionary:
	## {ok} o {ok: false, razon} para «plan», «delegar» o «retomar»: solo con la inscripción abierta.
	if not bool(_cfg_delegacion().get("activo", false)) or not ["plan", "delegar", "retomar"].has(accion):
		return {"ok": false, "razon": "opcion_invalida"}
	if (_ref.get_ref() as MotorTurno).estado.etapa != "previa" or _st().is_empty():
		return {"ok": false, "razon": "fuera_de_previa"}
	if not inscripcion_abierta():
		return {"ok": false, "razon": "inscripcion_cerrada"}
	if (accion == "delegar" and delegada()) or (accion == "retomar" and not delegada()):
		return {"ok": false, "razon": "opcion_invalida"}
	return {"ok": true}


func listas(accion: String) -> Dictionary:
	## Plan recomendado de un toque («plan»), delegar las listas en la secretaría general («delegar», aplica el plan ahora y en cada
	## semana mientras la inscripción esté abierta) o retomar el control («retomar»). Gratis en movimientos; una sola entrada «listas».
	var _m: MotorTurno = _ref.get_ref()  # una sola resolución de la referencia débil por llamada (§EX)
	var v := verificar_listas(accion)
	if not bool(v["ok"]):
		return v
	_m.estado.registrar_entrada("listas", {"accion": accion})
	var st := _st()
	if accion == "retomar":
		st.erase("delegada")  # sin la clave el estado queda como antes de delegar (misma huella)
	elif accion == "delegar":
		st["delegada"] = true
	var r := {} if accion == "retomar" else _plan_sin_entradas()
	_m.estado.registrar_accion("listas", {"accion": accion, "plan": r})
	r["ok"] = true
	return r


func _plan_sin_entradas() -> Dictionary:
	## Aplica el plan recomendado sin dejar entradas propias en el guardado: lo reproduce la entrada «listas» (o el cierre de semana).
	var e := (_ref.get_ref() as MotorTurno).estado
	var n := e.entradas.size()
	var r := ListasParlamentarias.aplicar_plan(_ref.get_ref() as MotorTurno)
	e.entradas.resize(n)
	return r


func vista() -> Dictionary:
	## Resumen para la interfaz: semana, cierre, cuota y regiones sin inscribir.
	return {"semana": (_ref.get_ref() as MotorTurno).estado.turno_actual, "semanas": semanas(), "semana_partido": es_semana_partido(), "ultima_inscripcion": ultima_semana_inscripcion(), "abierta": inscripcion_abierta(),
		"cuota": cuota(), "rige_cuota": PreviaCiclos.rige_cuota(_ref.get_ref() as MotorTurno), "sin_inscribir": regiones_sin_inscribir(), "rechazada": bool(_st().get("rechazada", false)), "cerrada": bool(_st().get("cerrada", false)), "delegada": delegada()}
