class_name DiscursosUI
extends RefCounted
## Cuenta Pública con anuncios y punto de prensa en pantalla (ronda 13, «Súmalas todas», dueño, 16-dic-2026). Todo es charla con caras
## (DialogoPersonaje), como la cadena nacional y el debate (CadenaDebateUI, de la que reusa las piezas): en la Cuenta Pública la vocera te
## ofrece los anuncios uno a uno (hasta tres, cada uno con lo que suma y lo que te van a cobrar), después el tono y el cierre de la cadena;
## hablas tú, reaccionan los sectores y queda la lista de compromisos. En el punto de prensa, cada periodista (con la cara de su medio)
## pregunta por lo de la semana y eliges entre cuatro formas de responder, con lo que se espera y el riesgo de frase viral; tras cada
## respuesta, su reacción. Solo presentación: deciden CuentaPublica y PuntoPrensa. Textos en data/prensa.json › discursos.

const _NADA := {}


static func tx(ruta: String) -> Variant:
	## Texto (o lista) de data/prensa.json › discursos por ruta con puntos («punto.intro»); "" si falta.
	var x: Variant = TextosPrensa.datos().get("discursos", _NADA)
	for k in ruta.split("."):
		if x is Dictionary:
			x = (x as Dictionary).get(k, "")
		elif x is Array and k.is_valid_int() and int(k) < (x as Array).size():
			x = x[int(k)]
		else:
			return ""
	return x


static func _llenar(t: String, vals: Dictionary) -> String:
	for k in vals:
		t = t.replace("{%s}" % k, str(vals[k]))
	return t


static func _uno(lista: Variant, sal: int) -> String:
	## Un texto de la lista, elegido por `sal` (la misma escena se lee igual cada vez).
	var l: Array = lista if lista is Array else []
	return String(l[absi(sal) % l.size()]) if not l.is_empty() else ""


# ---------------------------------------------------------------- Cuenta Pública
static func nombre_anuncio(o: Dictionary) -> String:
	## «Ley: Reforma de pensiones», «Medida: Bono de invierno»…
	var ref := String(o["nombre"]) if String(o["tipo"]) != "medida" else String(tx("medidas.%s.nombre" % o["ref"]))
	return _llenar(String(tx("anuncios.%s.texto" % o["tipo"])), {"ref": ref})


static func detalle_anuncio(o: Dictionary, plazo: int = 1 << 30) -> String:
	## Qué se sabe del anuncio (probabilidad, avance, costo) antes de elegirlo; con `plazo` (semanas), avisa si no alcanza a tiempo.
	var t := String(tx("anuncios.%s.detalle" % o["tipo"]))
	var vals := {"etapa": String(o.get("etapa", "")).to_lower(), "prob": roundi(100.0 * float(o.get("prob", 0.0))), "sem": Tema.cuantos(int(o.get("semanas", 0)), "semana", "semanas"),
		"avance": roundi(100.0 * float(o.get("avance", 0.0))), "detalle": String(tx("medidas.%s.detalle" % o["ref"]))}
	if String(o["tipo"]) in ["ley", "obra"] and int(o.get("semanas", 0)) > plazo:  # ronda 14: no alcanza antes de la próxima Cuenta
		t += " " + String(tx("anuncios.fuera_plazo"))
	return _llenar(t, vals)


static func linea_anuncio(o: Dictionary) -> String:
	## La frase con que lo anuncias en el discurso.
	var ref := String(o["nombre"]) if String(o["tipo"]) != "medida" else String(tx("medidas.%s.nombre" % o["ref"]))
	return _llenar(String(tx("anuncios.%s.linea" % o["tipo"])), {"ref": ref, "linea": String(tx("medidas.%s.linea" % o["ref"]))})


static func cuenta(d: PantallaDia, fin: Callable, elegidos: Array = []) -> void:
	## Paso de los anuncios: uno por charla, hasta max_anuncios; «Terminar los anuncios» pasa al tono (con al menos uno elegido).
	var motor := d.motor
	var cu := motor.mod.cuenta
	var c := cu.cfg()
	var maximo := int(c["max_anuncios"])
	if elegidos.size() >= maximo:
		_tono(d, elegidos, fin)
		return
	var ops: Array = []
	if elegidos.size() >= int(c["min_anuncios"]):
		var tot := cu.vista(elegidos, "tecnico", "breve")
		ops.append({"texto": Idioma.t(String(tx("cuenta.listo"))), "detalle": Idioma.t("Con tono técnico, aprobación %s.") % CadenaDebateUI._signo(float(tot.get("aprob", 0.0))),
			"accion": func() -> void: _tono(d, elegidos, fin)})
	var cred := cu.credibilidad()
	for o in cu.opciones():
		if elegidos.has(o["id"]):
			continue
		var id := String(o["id"])
		var det := detalle_anuncio(o, cu.plazo()) + " " + Idioma.t("Suma %s al decirlo.") % CadenaDebateUI._signo(float(o["aprob"]) * cred)
		if float(o.get("fiscal", 0.0)) != 0.0:
			det += " " + Idioma.t("Fiscal %s.") % CadenaDebateUI._signo(float(o["fiscal"]))
		ops.append({"texto": nombre_anuncio(o), "detalle": det, "accion": func() -> void: cuenta(d, fin, elegidos + [id])})
	var lineas: Array = []
	if elegidos.is_empty():
		lineas.append(CadenaDebateUI._vocera(String(tx("cuenta.intro")) + " " + _llenar(String(tx("cuenta.credibilidad")), {"cred": roundi(100.0 * cred)})))
		var antes := rendicion(motor)  # ronda 14: lo anunciado el año pasado, con cómo terminó
		if antes != "":
			lineas.append(CadenaDebateUI._vocera(antes))
		lineas.append(CadenaDebateUI._vocera(_llenar(String(tx("cuenta.elegir_primero")), {"max": maximo})))
	else:
		var nombres: Array = []
		var por_id := {}
		for o in cu.opciones():
			por_id[String(o["id"])] = o
		for id in elegidos:
			if por_id.has(id):
				nombres.append(nombre_anuncio(por_id[id]))
		lineas.append(CadenaDebateUI._vocera(_llenar(String(tx("cuenta.elegir")), {"n": elegidos.size() + 1, "max": maximo, "lista": "; ".join(nombres)})))
	CadenaDebateUI._paso(d, lineas, ops, fin)


static func _tono(d: PantallaDia, elegidos: Array, fin: Callable) -> void:
	var motor := d.motor
	var ops: Array = []
	var tema := String(motor.mod.cuenta.cfg()["tema"])
	var afines: Array = motor.mod.cadena.tema(tema)["afines"]
	for to in motor.catalogo_leyes["cadena_debates"]["cadena"]["tonos"]:
		var tid := String(to["id"])
		var vi := motor.mod.cuenta.vista(elegidos, tid, "breve")
		var extra := Idioma.t(" Va con la Cuenta.") if afines.has(tid) else ""
		ops.append({"texto": Idioma.en_contexto(String(to["texto"]), "tono_cadena"), "detalle": Idioma.t("%s%s Aprobación %s, %d %% de riesgo.") % [Idioma.t(String(to["detalle"])), extra, CadenaDebateUI._signo(float(vi["aprob"])), roundi(100.0 * float(vi["riesgo"]))],
			"accion": func() -> void: _cierre(d, elegidos, tid, fin)})
	CadenaDebateUI._paso(d, [CadenaDebateUI._vocera(Idioma.t("Los anuncios están. ¿Con qué tono los dice? Cada sector lo escucha distinto."))], ops, fin)


static func _cierre(d: PantallaDia, elegidos: Array, tono_id: String, fin: Callable) -> void:
	var motor := d.motor
	var ops: Array = []
	var excl: Array = motor.mod.cuenta.cfg()["cierres_excluidos"]
	for ci in motor.catalogo_leyes["cadena_debates"]["cadena"]["cierres"]:
		var cid := String(ci["id"])
		if excl.has(cid):
			continue
		var vi := motor.mod.cuenta.vista(elegidos, tono_id, cid)
		ops.append({"texto": Idioma.t(String(ci["texto"])), "detalle": Idioma.t("%s Total: aprobación %s, %d %% de riesgo. %s") % [Idioma.t(String(ci["detalle"])), CadenaDebateUI._signo(float(vi["aprob"])), roundi(100.0 * float(vi["riesgo"])), CadenaDebateUI._sectores_texto(motor, vi["sectores"])],
			"accion": func() -> void: _emitir(d, elegidos, tono_id, cid, fin)})
	CadenaDebateUI._paso(d, [CadenaDebateUI._vocera(Idioma.t("¿Y cómo cierra la Cuenta? Lo último que diga es lo que repiten los noticieros."))], ops, fin)


static func _emitir(d: PantallaDia, elegidos: Array, tono_id: String, cierre_id: String, fin: Callable) -> void:
	var motor := d.motor
	var por_id := {}
	for o in motor.mod.cuenta.opciones():
		por_id[String(o["id"])] = o
	var r := motor.mod.cuenta.emitir(elegidos, tono_id, cierre_id)
	if not bool(r.get("ok", false)):
		d._avisar(Razones.texto(r))
		if fin.is_valid():
			fin.call()
		return
	Feedback.sonar("multitud" if not bool(r["salio_mal"]) else "error")
	var lineas: Array = [CadenaDebateUI._yo(motor, Idioma.t(String(CadenaDebateUI.APERTURAS.get(tono_id, "%s"))) % Idioma.t("el estado de la Nación"), "contento")]
	for id in elegidos:
		if por_id.has(id):
			lineas.append(CadenaDebateUI._yo(motor, linea_anuncio(por_id[id]), "contento" if tono_id != "combativo" else "molesto"))
	for re in r["reacciones"]:
		lineas.append(CadenaDebateUI._del_elenco(motor, String(re["id"]), Idioma.t(String(re["texto"])), String(re["emocion"])))
	var resumen := resumen_cuenta(motor, r)
	lineas.append(CadenaDebateUI._vocera(resumen))
	CadenaDebateUI._paso(d, lineas, [], func() -> void:
		CadenaDebateUI._hecho(d, resumen)
		if fin.is_valid():
			fin.call())


static func resumen_cuenta(motor: MotorTurno, r: Dictionary) -> String:
	## Lo de la cadena («Salió bien: aprobación +2,1. Mejoró con…») más los compromisos que quedan anotados.
	var t := CadenaDebateUI.resumen_cadena(motor, r)
	var n := (r.get("compromisos", []) as Array).size()
	if n > 0:
		t += " " + _llenar(String(tx("cuenta.compromisos")), {"n": n})
	return t


static func _estado_compromiso(motor: MotorTurno, k: Dictionary) -> String:
	## «"Ley X", cumplido» / «"Obra Y", todavía pendiente (vence en 3 semanas)».
	var est := String(k["est"])
	if est == "abierto":
		return _llenar(String(tx("cuenta.est_abierto")), {"ref": String(k["nombre"]), "sem": _semanas_faltan(motor, k)})
	return _llenar(String(tx("cuenta.est_%s" % est)), {"ref": String(k["nombre"])})


static func _semanas_faltan(motor: MotorTurno, k: Dictionary) -> String:
	var n := maxi(0, int(k["vence"]) - motor.eventos.semana_abs())
	return Tema.cuantos(n, "semana", "semanas")


static func rendicion(motor: MotorTurno) -> String:
	## Ronda 14: lo que anunciaste en las Cuentas anteriores de este gobierno y cómo terminó ("" si es la primera). Hasta 4, los más nuevos.
	var ks := motor.mod.cuenta.compromisos()
	if ks.is_empty():
		return ""
	var partes: Array = []
	for k in ks.slice(maxi(0, ks.size() - 4)):
		partes.append(_estado_compromiso(motor, k))
	return _llenar(String(tx("cuenta.anterior")), {"lista": "; ".join(partes)})


static func linea_resueltos(motor: MotorTurno) -> String:
	## Ronda 14: los anuncios de la Cuenta Pública que se cumplieron o incumplieron esta semana ("" si ninguno). Para el asistente de la semana.
	var partes: Array = []
	for k in motor.mod.cuenta.resueltos_semana():
		partes.append(_llenar(String(tx("cuenta.%s" % ("cumplido" if String(k["est"]) == "cumplido" else "incumplido"))), {"ref": String(k["nombre"])}))
	return " ".join(partes)


static func riesgo_incumplidos(motor: MotorTurno) -> String:
	## Ronda 14: aviso de que los anuncios incumplidos suben el riesgo de frase viral ("" si no hay incumplidos).
	var n := motor.mod.cuenta.incumplidos()
	if n <= 0 or not motor.mod.cuenta.activo():
		return ""
	var c := motor.mod.punto.cfg()
	var r := minf(float(c["tope_riesgo_incumplidos"]), float(c["riesgo_por_incumplido"]) * n)
	return _llenar(String(tx("cuenta.riesgo")), {"n": n, "r": roundi(100.0 * r)})


static func compromisos_texto(motor: MotorTurno) -> String:
	## «Anuncios de la Cuenta Pública. Pendientes: 2; cumplidos: 1; incumplidos: 1» ("" sin anuncios en este gobierno).
	var ks := motor.mod.cuenta.compromisos()
	if ks.is_empty():
		return ""
	var n := {"abierto": 0, "cumplido": 0, "incumplido": 0}
	for k in ks:
		n[String(k["est"])] = int(n.get(String(k["est"]), 0)) + 1
	var t := Idioma.t("Anuncios de la Cuenta Pública. Pendientes: %d; cumplidos: %d; incumplidos: %d.") % [int(n["abierto"]), int(n["cumplido"]), int(n["incumplido"])]
	var abiertos := motor.mod.cuenta.compromisos(true)
	abiertos.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return int(a["vence"]) < int(b["vence"]))
	var plazos: Array = []
	for k in abiertos.slice(0, 2):  # ronda 14: los que vencen primero, con su plazo
		plazos.append(_llenar(String(tx("cuenta.plazo_item")), {"ref": String(k["nombre"]), "sem": _semanas_faltan(motor, k)}))
	if not plazos.is_empty():
		t += " " + _llenar(String(tx("cuenta.pendiente")), {"lista": "; ".join(plazos)})
	return t


# ---------------------------------------------------------------- punto de prensa
static func estado_punto(motor: MotorTurno) -> String:
	## Línea para el Despacho: si se puede citar a la prensa, cuánto falta o si hay preguntas por responder.
	var pp := motor.mod.punto
	if pp.pendiente() >= 0:
		return Idioma.t("Quedan preguntas por responder en tu punto de prensa.")
	var v := pp.verificar()
	return Idioma.t("Cuesta %d movimiento: 2 a 4 periodistas preguntan por lo de la semana.") % int(v["costo"]) if bool(v["ok"]) else Razones.texto(v)


static func punto(d: PantallaDia, fin: Callable) -> void:
	## Cita el punto de prensa (o retoma el abierto) y pasa a la primera pregunta sin responder.
	var motor := d.motor
	var pp := motor.mod.punto
	if pp.pendiente() < 0:
		var r := pp.abrir()
		if not bool(r.get("ok", false)):
			d._avisar(Razones.texto(r))
			if fin.is_valid():
				fin.call()
			return
		d._refrescar()
		var n := (r["preguntas"] as Array).size()
		var intro: Array = [CadenaDebateUI._vocera(_llenar(String(tx("punto.intro")), {"n": n}))]
		var rz := riesgo_incumplidos(motor)  # ronda 14: lo incumplido se cobra en la sala de prensa
		if rz != "":
			intro.append(CadenaDebateUI._vocera(rz))
		CadenaDebateUI._paso(d, intro,
			[{"texto": Idioma.t("Salir a la sala"), "detalle": Idioma.t("Las cámaras están encendidas."), "accion": func() -> void: _pregunta(d, fin)}], fin)
		return
	_pregunta(d, fin)


static func texto_pregunta(motor: MotorTurno, q: Dictionary, i: int) -> String:
	## La pregunta del periodista, con su medio y lo que pasó.
	var t := _uno(tx("preguntas.%s" % q["t"]), Huella.fnv32("%d:%s:%d" % [motor.estado.semilla, q["t"], i]))
	return _llenar(t, {"medio": TextosPrensa.nombre_medio(String(q["m"])), "ref": TextosPrensa.ref(String(q["r"]))})


static func _pregunta(d: PantallaDia, fin: Callable) -> void:
	var motor := d.motor
	var pp := motor.mod.punto
	var i := pp.pendiente()
	if i < 0:
		_cierre_punto(d, fin)
		return
	var q: Dictionary = pp.actual()["p"][i]
	var ops: Array = []
	for r in pp.cfg()["respuestas"]:
		var rid := String(r["id"])
		var vi := pp.vista(i, rid)
		var riesgo := Idioma.t(" Riesgo de frase viral: %d %%.") % roundi(100.0 * float(vi["riesgo"])) if float(vi["riesgo"]) > 0.0 else ""
		ops.append({"texto": Idioma.t(String(tx("respuestas.%s.texto" % rid))), "detalle": Idioma.t("%s Aprobación %s.%s") % [String(tx("respuestas.%s.detalle" % rid)), CadenaDebateUI._signo(float(vi["aprob"])), riesgo],
			"cara": {"nombre": String(CadenaDebateUI._yo(motor, "")["quien"]), "id": "jugador"}, "accion": func() -> void: _responder(d, i, rid, fin)})
	var lineas: Array = [CadenaDebateUI._del_elenco(motor, String(q["per"]), Idioma.t("Pregunta %d de %d.") % [i + 1, (pp.actual()["p"] as Array).size()] + " " + texto_pregunta(motor, q, i), "neutral")]
	var escena := CadenaDebateUI._escena(d, Idioma.t("Punto de prensa"), i + 1, (pp.actual()["p"] as Array).size())
	CadenaDebateUI._paso(d, lineas, ops, fin).cerrado.connect(escena.queue_free)


static func _responder(d: PantallaDia, i: int, rid: String, fin: Callable) -> void:
	var motor := d.motor
	var pp := motor.mod.punto
	var x := pp.responder(i, rid)
	if not bool(x.get("ok", false)):
		d._avisar(Razones.texto(x))
		if fin.is_valid():
			fin.call()
		return
	var viral := bool(x["viral"])
	Feedback.sonar("error" if viral else "decision")
	var sal := Huella.fnv32("%d:%d:%s" % [motor.estado.semilla, i, rid])
	var frase := _uno(tx("respuestas.%s.frases" % rid), sal)
	var q: Dictionary = x["pregunta"]
	var clave := "viral" if viral else ("bien" if float(x["delta"]) > 0.0 else "regular")
	var lineas: Array = [CadenaDebateUI._yo(motor, frase, "preocupado" if viral else ("molesto" if rid == "contraataque" else "neutral")),
		CadenaDebateUI._del_elenco(motor, String(q["per"]), _uno(tx("reacciones.%s" % clave), sal), "contento" if clave == "viral" else ("neutral" if clave == "bien" else "molesto"))]
	d._refrescar()
	var sigue := Idioma.t("Siguiente pregunta") if not bool(x["fin"]) else Idioma.t("Cerrar el punto de prensa")
	CadenaDebateUI._paso(d, lineas, [{"texto": sigue, "detalle": Idioma.t("Aprobación %s con esta respuesta.") % CadenaDebateUI._signo(float(x["delta"])), "accion": func() -> void: _pregunta(d, fin)}], fin)


static func resumen_punto(motor: MotorTurno) -> String:
	## Balance del punto de prensa de esta semana (con la frase viral, si la hubo).
	var cur := motor.mod.punto.actual()
	if cur.is_empty():
		return ""
	var dd := CadenaDebateUI._signo(float(cur["d"]))
	if int(cur["v"]) >= 0:
		return _llenar(String(tx("punto.fin_viral")), {"frase": frase_viral(motor, int(cur["s"])), "d": dd})
	return _llenar(String(tx("punto.fin_bien" if float(cur["d"]) >= 0.0 else "punto.fin_mal")), {"d": dd})


static func _cierre_punto(d: PantallaDia, fin: Callable) -> void:
	var resumen := resumen_punto(d.motor)
	CadenaDebateUI._paso(d, [CadenaDebateUI._vocera(resumen)], [], func() -> void:
		CadenaDebateUI._hecho(d, resumen)
		if fin.is_valid():
			fin.call())


static func frase_viral(motor: MotorTurno, semana: int) -> String:
	## La frase del punto de prensa de esa semana que se volvió viral ("" si no hubo).
	var cur: Dictionary = motor.estado.extra.get("punto", _NADA).get("cur", _NADA)
	if cur.is_empty() or int(cur["s"]) != semana or int(cur["v"]) < 0:
		return ""
	var v := int(cur["v"])
	return _uno(tx("respuestas.%s.frases" % cur["r"][v]), Huella.fnv32("%d:%d:%s" % [motor.estado.semilla, v, cur["r"][v]]))


static func origen_tendencia(motor: MotorTurno, t: Dictionary) -> String:
	## De dónde nació la tendencia: si es el traspié de tu frase viral en el punto de prensa de la semana pasada, la cita; si no, el de siempre.
	if String(t.get("tipo", "")) == "traspie" and String(t.get("ref", "")) == "@traspie_voceria":
		var f := frase_viral(motor, motor.eventos.semana_abs() - 1)
		if f != "":
			return _llenar(String(tx("punto.origen_viral")), {"frase": f})
	return TextosTendencia.origen(t)
