class_name InstitucionesNuevas
extends RefCounted
## Las cuatro instituciones que faltaban, con función propia (§IN paso 3; dueño, 23-dic-2026: «faltan instituciones»): Cortes de
## Apelaciones (una terna al año, decisión rápida, pesa en su región), Tribunales Ambientales (un reclamo contra una obra grande al
## iniciarla: esperar el fallo, mitigar o cambiar el proyecto), Consejo Fiscal Autónomo (informe sobre el Presupuesto, una vez al año, si la caja está
## baja: mueve las expectativas de inflación) y Tribunal de Defensa de la Libre Competencia (un fallo de colusión: no ordenas el fallo,
## decides qué propones después). Cada una llega como evento con decisión en semanas fijas del mandato (o al iniciar una obra), con azar
## propio sembrado y sin gastar fichas del ritmo de eventos. Estado: Nombramientos.st()["nue"] = {pend: {id, tipo, vence, region, carta},
## obras: {ciclo: n}}. Respuestas: entradas «ext» del módulo «inst» (quina_decidir con un id «inst_nue_…»). Cifras en leyes.json ›
## instituciones › nuevas (ilustrativas).

const PREFIJO := "inst_nue_"
const _NADA := {}
const _VACIA: Array = []


static func cfg(m: MotorTurno) -> Dictionary:
	## leyes.json › instituciones › nuevas ({} si no existe).
	return m.catalogo_leyes["instituciones"].get("nuevas", _NADA)


static func activo(m: MotorTurno, nom: Nombramientos) -> bool:
	## ¿Corren los eventos de las instituciones nuevas? (con Congreso y desde el año de la quina)
	return not cfg(m).is_empty() and bool(cfg(m)["activo"]) and nom.activo()


static func evento_def(m: MotorTurno, tipo: String) -> Dictionary:
	## Definición de un evento de institución nueva ({} si no existe).
	for ev in cfg(m).get("eventos", _VACIA):
		if String(ev["id"]) == tipo:
			return ev
	return {}


static func ventanas(m: MotorTurno) -> PackedInt32Array:
	## Semanas del mandato con un evento fijo, como [inicio, fin) (para el atajo de Nombramientos.amanecer).
	var res := PackedInt32Array()
	for ev in cfg(m).get("eventos", _VACIA):
		for w in ev.get("semanas", _VACIA):
			res.append(int(w))
			res.append(int(w) + 1)
	return res


static func pendiente(nom: Nombramientos) -> Dictionary:
	## El evento que espera tu respuesta ({} si no hay).
	return nom.leer().get("nue", _NADA).get("pend", _NADA)


static func semana(m: MotorTurno, nom: Nombramientos, sg: int) -> void:
	## Los eventos fijos de esta semana del mandato (uno a la vez) y el que venció sin respuesta.
	if not activo(m, nom):
		return
	var sem := m.eventos.semana_abs()
	var p := pendiente(nom)
	if not p.is_empty() and sem > int(p["vence"]):
		(nom.st()["nue"] as Dictionary).erase("pend")  # sin respuesta: el hecho pasa sin ti
		p = {}
	if not p.is_empty():
		return
	for ev in cfg(m)["eventos"]:
		var hoy := false
		for w in ev.get("semanas", _VACIA):  # los números del JSON pueden venir como float: se comparan como enteros
			hoy = hoy or int(w) == sg
		if not hoy:
			continue
		var tipo := String(ev["id"])
		if ev.has("caja_baja") and m.estado.ind("fiscal") >= float(ev["caja_baja"]):
			continue  # el Consejo Fiscal solo alza la voz si tus cuentas no cierran
		if ev.has("prob") and nom.azar("nue:%s:%d" % [tipo, sem]) >= float(ev["prob"]):
			continue
		var reg := ""
		if tipo == "terna_apelaciones":
			var cat := m.regiones.catalogo
			reg = String(cat[Huella.fnv32("%d:terna:%d" % [m.estado.semilla, sem]) % cat.size()]["id"])
		_abrir(m, nom, ev, reg, "")
		return


static func al_iniciar_obra(m: MotorTurno, nom: Nombramientos, carta: Dictionary, region: String) -> void:
	## Lo llama Nombramientos.al_dictar al jugar una carta con obra: un reclamo ante el Tribunal Ambiental, a veces (con tope por gobierno).
	if not activo(m, nom) or m.estado.etapa != "gobierno" or not pendiente(nom).is_empty():
		return
	var ev := evento_def(m, "reclamo_ambiental")
	if ev.is_empty():
		return
	var sem := m.eventos.semana_abs()
	if nom.azar("amb:%d:%s" % [sem, String(carta["id"])]) >= float(ev["prob"]):
		return
	var cuenta: Dictionary = (nom.st() as Dictionary).get_or_add("nue", {}).get_or_add("obras", {})
	var k := str(m.estado.ciclo)
	if int(cuenta.get(k, 0)) >= int(ev["max_por_gobierno"]):
		return
	cuenta[k] = int(cuenta.get(k, 0)) + 1
	_abrir(m, nom, ev, region, String(carta["id"]))


static func _abrir(m: MotorTurno, nom: Nombramientos, ev: Dictionary, region: String, carta: String) -> void:
	var sem := m.eventos.semana_abs()
	var tipo := String(ev["id"])
	var id := "%s%s_%d" % [PREFIJO, tipo, sem]
	var nue: Dictionary = (nom.st() as Dictionary).get_or_add("nue", {})
	var panel := bool(ev.get("en_panel", false))  # ritmo: se responde en la pestaña de instituciones y llega solo un aviso breve
	var plazo := int(cfg(m)["plazo_panel_semanas" if panel else "plazo_semanas"])
	nue["pend"] = {"id": id, "tipo": tipo, "vence": sem + plazo, "region": region, "carta": carta}
	if ev.has("nombres"):
		nue["ternas"] = int(nue.get("ternas", -1)) + 1
		nue["pend"]["k"] = nue["ternas"]
	var e := _armar(m, nue["pend"])
	if panel:
		nom.aviso_texto(tipo, String(e["titulo"]), Nombramientos.texto_de(String(cfg(m)["aviso_panel_texto"]), {"semanas": str(plazo + 1)}))
	else:
		nom.encolar(e)
	m.estado.registrar_accion("institucion", {"tipo": tipo, "fase": "abre", "region": region}, true)


static func _armar(m: MotorTurno, p: Dictionary) -> Dictionary:
	## El evento con decisión de un pendiente ({id, tipo, vence, region, carta}).
	var ev := evento_def(m, String(p["tipo"]))
	var region := String(p["region"])
	var carta := String(p["carta"])
	var ns := ternados(m, ev, int(p.get("k", 0)))
	var vals := {"region": Bancadas.nombre_region(m, region) if region != "" else "", "obra": String(m._cartas_por_id.get(carta, _NADA).get("titulo", carta))}
	var ops: Array = []
	for o in ev["opciones"]:
		var tx := Nombramientos.texto_de(String(o["texto"]), {"nombre": ns[ops.size()]}) if not ns.is_empty() else String(o["texto"])
		ops.append({"texto": tx, "efectos": (o["efectos"] as Array).duplicate(true)})
	var e := {"id": String(p["id"]), "titulo": Nombramientos.texto_de(String(ev["titulo"]), vals), "descripcion": Nombramientos.texto_de(String(ev["texto"]), vals),
		"hora": "12:00", "votacion": null, "efectos": [], "menor": false, "opciones": ops, "vence": int(p["vence"])}
	if region != "":
		e["region"] = region
	return e


static func ternados(m: MotorTurno, ev: Dictionary, k: int) -> Array[String]:
	## Los tres nombres de la terna número `k` de la carrera ([] si el evento no lleva nombres): ternas seguidas toman tríos seguidos de la
	## lista, así que nadie se repite en tres gobiernos.
	var res: Array[String] = []
	var ns: Array = ev.get("nombres", _VACIA)
	if ns.is_empty():
		return res
	var trio := posmod(Huella.fnv32("%d:ternados" % m.estado.semilla), ns.size()) + k * 3
	for i in range(3):
		res.append(String(ns[(trio + i) % ns.size()]))
	return res


static func jueces(nom: Nombramientos) -> Array:
	## A quiénes nombraste en las Cortes de Apelaciones: [{id, k (número de terna), region, op, sem (de su fallo), bien (si ya falló)}].
	return nom.leer().get("nue", _NADA).get("jueces", _VACIA)


static func fallos(m: MotorTurno, nom: Nombramientos, sem: int) -> void:
	## Los fallos de esta semana: según a quién elegiste, salen bien o mal, y se sienten sobre todo en su región.
	for j in jueces(nom):
		if j.has("bien") or sem < int(j["sem"]):
			continue
		var ev := evento_def(m, "terna_apelaciones")
		var f: Dictionary = ev["fallos"][int(j["op"])]
		j["bien"] = nom.azar("fallo:" + String(j["id"])) < float(f["prob_bien"])
		var r: Dictionary = f["bien" if bool(j["bien"]) else "mal"]
		m.fx.causa_en_curso = String(r["titulo"])
		for x in r["efectos"]:
			m.fx.aplicar_efecto(x, 1.0, String(j["region"]) if String(x.get("alcance", "")) == "regional" else "")
		m.fx.causa_en_curso = ""
		var vals := {"nombre": ternados(m, ev, int(j["k"]))[int(j["op"])], "region": Bancadas.nombre_region(m, String(j["region"]))}
		nom.aviso_texto("fallo", Nombramientos.texto_de(String(r["titulo"]), vals), Nombramientos.texto_de(String(r["texto"]), vals))
		m.estado.registrar_accion("institucion", {"tipo": "fallo_apelaciones", "region": String(j["region"]), "bien": j["bien"]}, true)


static func evento_pendiente(m: MotorTurno, nom: Nombramientos) -> Dictionary:
	## El evento que espera tu respuesta, armado para la pestaña de instituciones ({} si no hay).
	var p := pendiente(nom)
	return {} if p.is_empty() else _armar(m, p)


static func verificar(nom: Nombramientos, m: MotorTurno, evento_id: String, idx: int) -> Dictionary:
	## ¿Se puede responder ese evento con esa opción? {ok} o {ok:false, razon}.
	var p := pendiente(nom)
	if p.is_empty() or String(p["id"]) != evento_id:
		return {"ok": false, "razon": "evento_sin_decision"}
	if idx < 0 or idx >= (evento_def(m, String(p["tipo"]))["opciones"] as Array).size():
		return {"ok": false, "razon": "opcion_invalida"}
	return {"ok": true}


static func decidir(m: MotorTurno, nom: Nombramientos, idx: int) -> Dictionary:
	## Tu respuesta (ya verificada y registrada por NombramientosSenado.actuar).
	var nue: Dictionary = nom.st()["nue"]
	var p: Dictionary = nue["pend"]
	var op: Dictionary = evento_def(m, String(p["tipo"]))["opciones"][idx]
	var ef: Array = []
	for x in op["efectos"]:
		var e2 := {"ind": x["ind"], "delta": float(x["delta"])}
		if String(x["ind"]) == "aprobacion":
			e2["alcance"] = String(x.get("alcance", "nacional"))
		m.fx.aplicar_efecto(e2, 1.0, String(p["region"]))
		ef.append({"ind": x["ind"], "delta": float(x["delta"])})
	if op.has("economia"):
		m.economia.ajustar(op["economia"])
	if op.has("obra_dias") or op.has("obra_escala"):
		for o in m.estado.obras_en_curso:
			if String(o["carta_id"]) == String(p["carta"]):
				o["dias_totales"] = int(o["dias_totales"]) + int(op.get("obra_dias", 0))  # esperar el fallo atrasa la obra
				if op.has("obra_escala"):  # cambiar el proyecto: rinde menos al terminar
					for f in o["efectos_final"]:
						f["delta"] = float(f["delta"]) * float(op["obra_escala"])
	m.estado.registrar_accion("institucion", {"tipo": String(p["tipo"]), "fase": "decide", "opcion": idx}, true)
	var ev := evento_def(m, String(p["tipo"]))
	if ev.has("fallos"):  # quien nombraste queda en su Corte y, unas semanas después, se ve cómo falla
		(nue.get_or_add("jueces", []) as Array).append({"id": String(p["id"]), "k": int(p.get("k", 0)), "region": String(p["region"]), "op": idx, "sem": m.eventos.semana_abs() + int(ev["fallo_semanas"])})
	nue.erase("pend")
	return {"ok": true, "renuncia": {}, "efectos": ef, "salio_mal": false, "efectos_riesgo": [], "futuro": 0, "congreso": false, "rapida": []}
