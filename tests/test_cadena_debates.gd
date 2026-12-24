extends SceneTree
## Cadena nacional y debates televisados (sim/cadena_nacional.gd, sim/debate_televisado.gd, sim/sectores_cadena.gd; leyes.json ›
## cadena_debates). Datos completos y textos que caben; el tono cambia la aprobación y la relación con cada sector (combativo sube a tu
## partido y baja a la oposición, conciliador al revés); la región del perfil del tema recibe más; capital y espera de la cadena propia;
## la oportunidad tras una crisis es gratis y vence; el debate premia leer el ataque (ganado con la mejor respuesta, perdido con la peor);
## silla vacía si no te presentas; debate antes de las intermedias una sola vez por gobierno; replay idéntico y partidas de bot que
## usan (o ignoran) la cadena y los debates sin romper nada.

const REALES := ["Kast", "Boric", "Matthei", "Kaiser", "Parisi", "Bachelet", "Piñera", "Jadue", "Sichel", "Tohá", "Pinochet", "Aylwin"]

var _fallos := 0


func _check(c: bool, msg: String) -> void:
	if not c:
		_fallos += 1
		print("FALLO CADENA: ", msg)


func _texto_ok(t: String, maximo: int, donde: String) -> void:
	_check(t.strip_edges() == t and t != "" and t.length() <= maximo, "%s: texto vacío, con espacios o de más de %d (%d)" % [donde, maximo, t.length()])
	_check(not t.contains("  ") and not t.contains("..."), donde + ": espacios dobles o «...»")
	for r in REALES:
		_check(not t.contains(r), "%s: nombra a %s" % [donde, r])
	for ch in t:
		_check(ch.unicode_at(0) < 0x2190 or ch == "«" or ch == "»", "%s: carácter raro %s" % [donde, ch])


func _datos(datos: Dictionary) -> void:
	var s: Dictionary = datos["leyes"]["cadena_debates"]
	var c: Dictionary = s["cadena"]
	var d: Dictionary = s["debate"]
	var regiones := {}
	for p in c["perfiles_region"]:
		for r in c["perfiles_region"][p]:
			_check(not regiones.has(r), "región %s en dos perfiles" % r)
			regiones[r] = true
	_check(regiones.size() == (datos["regiones"] as Array).size(), "los perfiles cubren las %d regiones (%d)" % [(datos["regiones"] as Array).size(), regiones.size()])
	var sectores: Array = s["sectores"]["lista"]
	for t in c["temas"] + c["tonos"] + c["cierres"]:
		_texto_ok(String(t["texto"]), 40, "cadena " + String(t["id"]))
		_texto_ok(String(t["detalle"]), 90, "cadena " + String(t["id"]) + " detalle")
		for k in t["sectores"]:
			_check(sectores.has(k), "%s: sector desconocido %s" % [t["id"], k])
	for t in c["temas"]:
		for p in t["regiones"]:
			_check(c["perfiles_region"].has(p), "%s: perfil desconocido %s" % [t["id"], p])
		for a in t["afines"]:
			_check(c["tonos"].any(func(x: Dictionary) -> bool: return String(x["id"]) == String(a)), "%s: tono afín desconocido %s" % [t["id"], a])
	for mo in c["motivos"]:
		_texto_ok(String(c["motivos"][mo]["titulo"]), 60, "motivo " + mo)
		_texto_ok(String(c["motivos"][mo]["descripcion"]), 260, "motivo " + mo)
	var tonos: Array = d["tonos"].map(func(x: Dictionary) -> String: return String(x["id"]))
	for es in d["estilos"]:
		_check(d["matriz"].has(es) and d["pistas"].has(es), "estilo %s sin matriz o pista" % es)
		_texto_ok(String(d["pistas"][es]), 160, "pista " + es)
		var mejor := -INF
		for to in tonos:
			_check(d["matriz"][es].has(to), "matriz %s sin %s" % [es, to])
			mejor = maxf(mejor, float(d["matriz"][es].get(to, -INF)))
		var cuantos: int = tonos.filter(func(to: String) -> bool: return float(d["matriz"][es][to]) == mejor).size()
		_check(cuantos == 1, "el estilo %s tiene una sola mejor respuesta" % es)
	for t in d["temas"]:
		_texto_ok(String(t["pregunta"]), 160, "debate %s pregunta" % t["id"])
		for es in d["estilos"]:
			_check((t["lineas"][es] as Array).size() >= 2, "debate %s: menos de 2 ataques %s" % [t["id"], es])
			for l in t["lineas"][es]:
				_texto_ok(String(l), 160, "debate %s %s" % [t["id"], es])
		for to in tonos:
			_texto_ok(String(t["respuestas"][to]), 120, "debate %s respuesta %s" % [t["id"], to])
	for mo in d["temas_por_motivo"]:
		_check((d["temas_por_motivo"][mo] as Array).size() >= int(d["rondas"]), "motivo %s con menos temas que rondas" % mo)
		_texto_ok(String(d["motivos"][mo]["descripcion"]), 260, "debate motivo " + mo)
	for pid in d["rival_por_motivo"].values() + [d["moderador"], d["asesor_pista"]]:
		_check(FichasPersonajes.ampliado().any(func(p: Dictionary) -> bool: return String(p["id"]) == String(pid)), "personaje %s no está en el elenco" % pid)


func _partido(datos: Dictionary) -> Dictionary:
	var resp: Array[Dictionary] = []
	for p in datos["ideologia"]["preguntas"]:
		resp.append(p["opciones"][1])
	return GeneradorPartido.construir_partido("Cadena", "CAD", "metropolitana", resp, datos["ideologia"])


func _mejor(d: Dictionary, estilo: String, peor: bool) -> String:
	var res := ""
	var v := INF if peor else -INF
	for to in d["matriz"][estilo]:
		var x := float(d["matriz"][estilo][to])
		if (peor and x < v) or (not peor and x > v):
			v = x
			res = String(to)
	return res


func _rival(m: MotorTurno, d: Dictionary) -> Dictionary:
	## §R9: el rival de campaña cambia con la semilla (CampanaDecisiones.rival); en el primer ciclo con escenario, el del escenario.
	var r := m.mod.campana_dec.rival()
	return r if not r.is_empty() else d["rival_campana"]


func _campana(datos: Dictionary, semilla: int, modo: String, rng: RandomNumberGenerator) -> MotorTurno:
	## Previa y campaña con el bot; el debate presidencial se responde según `modo` (mejor, peor o nada). Devuelve el motor al llegar al gobierno.
	var m := Partida.crear(datos, semilla, _partido(datos))
	Bots.jugar_previa(m)
	var d: Dictionary = datos["leyes"]["cadena_debates"]["debate"]
	for _s in range(int(datos["leyes"]["hemiciclo"]["semanas_campana"])):
		for ev in m.ultimos_eventos:
			if ev.has("debate"):
				_check(String(ev["debate"]["motivo"]) == "campana" and String(ev["descripcion"]).contains(String(_rival(m, d)["nombre"])), "debate de campaña con el rival")
				var ap := m.estado.ind("aprobacion")
				var fin := {}
				while modo != "nada" and not m.mod.debate.pendiente().is_empty():
					var r := m.mod.debate.ronda_actual()
					_check(String(r["ataque"]) != "" and (r["opciones"] as Array).size() == 4, "ronda con ataque y cuatro respuestas")
					var x := m.mod.debate.responder(_mejor(d, String(r["estilo"]), modo == "peor"))
					_check(bool(x["ok"]), "responder en campaña")
					if bool(x["fin"]):
						fin = x["resultado"]
				if modo == "mejor":
					_check(String(fin.get("resultado", "")) == "ganado" and m.estado.ind("aprobacion") > ap, "semilla %d: la mejor respuesta gana el debate (%s)" % [semilla, fin])
				elif modo == "peor":
					_check(String(fin.get("resultado", "")) == "perdido" and m.estado.ind("aprobacion") < ap, "semilla %d: la peor respuesta lo pierde (%s)" % [semilla, fin])
		Bots.jugar_turno(m, "codicioso", rng)
		m.terminar_turno()
	if not Bots.elegir(m, datos, "codicioso", rng):
		m.cerrar()
		return null
	return m


func _tonos(datos: Dictionary, g: Dictionary) -> void:
	## Mismo punto de partida (replay del guardado) y distintos tonos: aprobación y sectores.
	var res := {}
	for tono in ["combativo", "conciliador", "tecnico", "firme"]:
		var m := Partida.reproducir(datos, g)
		var ap := m.estado.ind("aprobacion")
		var cap := m.estado.ind("capital")
		var antes := SectoresCadena.relaciones(m)
		var vi := m.mod.cadena.vista("seguridad", tono, "breve")
		var r := m.mod.cadena.emitir("seguridad", tono, "breve")
		_check(bool(r.get("ok", false)), "emitir con tono %s (%s)" % [tono, r.get("razon", "")])
		var despues := SectoresCadena.relaciones(m)
		res[tono] = {"vista": vi, "r": r, "antes": antes, "despues": despues, "dap": m.estado.ind("aprobacion") - ap, "dcap": m.estado.ind("capital") - cap}
		_check(m.mod.cadena.verificar()["razon"] == "cadena_espera" and int(m.mod.cadena.verificar()["semanas"]) == int(datos["leyes"]["cadena_debates"]["cadena"]["semanas_espera"]), "tras hablar hay que esperar")
		m.cerrar()
	var c: Dictionary = res["combativo"]
	var k: Dictionary = res["conciliador"]
	_check(float(c["despues"]["partido"]) > float(c["antes"]["partido"]) and float(c["despues"]["oposicion"]) < float(c["antes"]["oposicion"]), "combativo: sube tu partido y baja la oposición")
	_check(float(k["despues"]["oposicion"]) > float(k["antes"]["oposicion"]) and float(k["despues"]["partido"]) < float(k["antes"]["partido"]), "conciliador: sube la oposición y baja tu partido")
	_check(float(res["firme"]["vista"]["aprob"]) > float(res["tecnico"]["vista"]["aprob"]), "el tono afín al tema rinde más (firme > técnico en seguridad)")
	_check(float(c["vista"]["riesgo"]) > float(res["tecnico"]["vista"]["riesgo"]), "combativo arriesga más que técnico")
	for t in res:
		var x: Dictionary = res[t]
		if not bool(x["r"]["salio_mal"]):
			_check(float(x["dap"]) > 0.0, "%s: el discurso que sale bien sube la aprobación (%.2f)" % [t, x["dap"]])
		_check(not (x["r"]["cambios"] as Array).is_empty(), t + ": cambia la relación con algún sector")
	var costo := float(datos["leyes"]["cadena_debates"]["cadena"]["costo_capital"])
	_check(float(res["tecnico"]["dcap"]) <= -costo + 0.01, "la cadena propia cuesta capital (%.2f)" % res["tecnico"]["dcap"])
	# Región del perfil: el tema regiones sube más Aysén que la Región Metropolitana.
	var m2 := Partida.reproducir(datos, g)
	var ay := float(m2.estado.aprobacion_regional.get("aysen", 0.0))
	var rm := float(m2.estado.aprobacion_regional.get("metropolitana", 0.0))
	var r2 := m2.mod.cadena.emitir("regiones", "tecnico", "breve")
	if bool(r2["ok"]) and not bool(r2["salio_mal"]):
		_check(float(m2.estado.aprobacion_regional["aysen"]) - ay > float(m2.estado.aprobacion_regional["metropolitana"]) - rm, "las regiones del perfil reciben más")
	m2.cerrar()


func _espera_y_oportunidad(datos: Dictionary, g: Dictionary) -> void:
	var m := Partida.reproducir(datos, g)
	_check(bool(m.mod.cadena.emitir("economia", "tecnico", "breve")["ok"]), "primera cadena propia")
	var espera := int(datos["leyes"]["cadena_debates"]["cadena"]["semanas_espera"])
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	# Las semanas de espera se juegan (no se pasan en blanco): con la exigencia de §R7 un gobierno que no hace nada
	# varias semanas seguidas puede caer en crisis antes de que termine la espera, y la prueba es sobre la cadena.
	for _s in range(espera - 1):
		Bots.jugar_turno(m, "codicioso", rng)
		m.terminar_turno()
		if m.estado.etapa != "gobierno":
			break
		_check(not bool(m.mod.cadena.verificar()["ok"]) or m.mod.cadena.motivo() != "propia", "durante la espera no se puede pedir otra")
	Bots.jugar_turno(m, "codicioso", rng)
	m.terminar_turno()
	_check(m.estado.etapa == "gobierno", "el gobierno sigue en pie tras la espera (etapa %s)" % m.estado.etapa)
	_check(m.mod.cadena.motivo() != "propia" or bool(m.mod.cadena.verificar()["ok"]), "tras la espera se puede de nuevo")
	# Oportunidad tras una crisis: gratis, sin espera, con su tema; vence.
	m.mod.cadena.emitir("economia", "tecnico", "breve")
	var cap := m.estado.ind("capital")
	var avisos := m.mod.cadena.eventos_semana([{"id": "evt_ext_terremoto", "titulo": "Terremoto en la zona central"}])
	_check(avisos.size() == 1 and avisos[0].has("cadena") and String(avisos[0]["descripcion"]).contains("Terremoto"), "la crisis ofrece una cadena")
	var v := m.mod.cadena.verificar()
	_check(bool(v["ok"]) and bool(v["gratis"]) and String(v["motivo"]) == "crisis", "la cadena de la crisis es gratis aunque haya espera")
	_check(String(m.mod.cadena.temas()[0]["id"]) == "reconstruccion", "el tema de la crisis va primero")
	_check(float(m.mod.cadena.vista("reconstruccion", "empatico", "breve")["aprob"]) > float(m.mod.cadena.vista("economia", "empatico", "breve")["aprob"]), "el tema que calza con el motivo rinde más")
	var r := m.mod.cadena.emitir("reconstruccion", "empatico", "anuncio")
	_check(bool(r["ok"]) and m.estado.ind("capital") >= cap - 0.01, "la oportunidad no cobra capital")
	_check(m.mod.cadena.oportunidad().is_empty(), "la oportunidad se usa una vez")
	m.mod.cadena.eventos_semana([{"id": "evt_cri_apagon", "titulo": "Apagón"}])
	for _s in range(int(datos["leyes"]["cadena_debates"]["cadena"]["semanas_oportunidad"])):
		m.terminar_turno()
	_check(m.mod.cadena.oportunidad().is_empty() or int(m.mod.cadena.oportunidad()["sem"]) == m.eventos.semana_abs(), "la oportunidad vence")
	m.cerrar()


func _proyecto(datos: Dictionary, g: Dictionary) -> void:
	## Presentar al Congreso una promesa de campaña abre un debate sobre ese proyecto con su rival; rechazarlo cuesta prensa.
	var m := Partida.reproducir(datos, g)
	var ok := ""
	for pr in m.estado.promesas_pendientes():
		m.estado.pa_actual = maxi(m.estado.pa_actual, 10)
		if bool(m.agenda.presentar(String(pr["carta_id"]), "simple")["ok"]):
			ok = String(pr["titulo"])
			break
	if ok == "":
		print("aviso: ninguna promesa se pudo presentar; sin prueba del debate por proyecto")
		m.cerrar()
		return
	m.terminar_turno()
	var ev := {}
	for e in m.ultimos_eventos:
		if e.has("debate"):
			ev = e
	var d: Dictionary = datos["leyes"]["cadena_debates"]["debate"]
	_check(not ev.is_empty() and String(ev["debate"]["motivo"]) == "proyecto" and String(ev["descripcion"]).contains(ok), "presentar una promesa abre un debate sobre «%s»" % ok)
	_check(String(ev.get("debate", {}).get("rival", "")) == String(d["rival_por_motivo"]["proyecto"]), "el rival del proyecto es el de los datos")
	var r := m.mod.debate.ronda_actual()
	_check(String(r.get("tema", "")) == "proyecto" and String(r["pregunta"]).contains(ok), "la primera ronda es sobre el proyecto")
	var prensa := SectoresCadena.relacion(m, "prensa")
	var x := m.mod.debate.rechazar()
	_check(bool(x["ok"]) and SectoresCadena.relacion(m, "prensa") < prensa and m.mod.debate.pendiente().is_empty(), "rechazar el debate baja la prensa y lo cierra")
	_check(not bool(m.mod.debate.responder("tecnico")["ok"]), "sin debate abierto no se responde")
	m.cerrar()


func _gobierno(datos: Dictionary, m: MotorTurno, rng: RandomNumberGenerator, h: String, usar: bool) -> Dictionary:
	## Juega el gobierno con el bot. Con `usar`, habla en cada oportunidad y responde los debates (combativo); sin `usar`, los ignora.
	## Devuelve {cadenas, debates, intermedias, sillas, combativo_ok, replay}.
	var d: Dictionary = datos["leyes"]["cadena_debates"]["debate"]
	var out := {"cadenas": 0, "ops": 0, "debates": 0, "intermedias": 0, "sillas": 0, "replay": false}
	while m.estado.etapa == "gobierno" and m.estado.ciclo == 1:
		for ev in m.ultimos_eventos:
			if ev.has("cadena"):
				out["ops"] += 1
				if usar:
					var tid := String(m.mod.cadena.temas()[0]["id"])
					var r := m.mod.cadena.emitir(tid, ["empatico", "firme", "tecnico", "conciliador"][rng.randi_range(0, 3)], "breve")
					_check(bool(r["ok"]), "hablar en la oportunidad (%s)" % r.get("razon", ""))
					out["cadenas"] += 1
					for re in r["reacciones"]:
						_check(String(re["texto"]) != "" and String(re["nombre"]) != "", "reacción con nombre y línea")
			if ev.has("debate"):
				out["debates"] += 1
				if String(ev["debate"]["motivo"]) == "intermedias":
					out["intermedias"] += 1
					_check(String(ev["debate"]["rival"]) == String(d["rival_por_motivo"]["intermedias"]), "el rival de mitad de mandato es el de los datos")
				if usar:
					var pid := String(ev["debate"]["rival"])
					var rel := m.mod.profundidad.relacion(pid)
					var opo := SectoresCadena.relacion(m, "oposicion")
					var fin := {}
					while not m.mod.debate.pendiente().is_empty():
						var x := m.mod.debate.responder("combativo")
						if bool(x["fin"]):
							fin = x["resultado"]
					_check(m.mod.profundidad.relacion(pid) < rel and SectoresCadena.relacion(m, "oposicion") < opo + 0.5, "combativo en el debate baja la relación con el rival (%s)" % fin.get("resultado", ""))
		if usar and m.estado.turno_actual == 60 and bool(m.mod.cadena.verificar()["ok"]):
			_check(bool(m.mod.cadena.emitir("social", "empatico", "acuerdo")["ok"]), "cadena propia a mitad de mandato")
			out["cadenas"] += 1
		if usar and m.estado.turno_actual == 40 and not out["replay"]:
			out["replay"] = true
			var g: Dictionary = JSON.parse_string(JSON.stringify(m.estado.exportar_guardado(h)))
			var rep := Partida.reproducir(datos, g)
			_check(rep != null and rep.estado.calcular_huella() == m.estado.calcular_huella(), "el replay con cadenas y debates es idéntico")
			if rep != null:
				_check(JSON.stringify(rep.estado.extra.get("cadena", {})) == JSON.stringify(m.estado.extra.get("cadena", {})) and JSON.stringify(rep.estado.extra.get("debate", {})) == JSON.stringify(m.estado.extra.get("debate", {})), "el replay deja el mismo estado de cadena y debate")
				rep.cerrar()
		for k in ["aprobacion", "capital", "cohesion", "fiscal"]:
			_check(m.estado.ind(k) >= 0.0 and m.estado.ind(k) <= 100.0, "%s fuera de 0..100" % k)
		Bots.jugar_turno(m, "humano", rng)
		m.terminar_turno()
	for a in m.estado.registro_acciones:
		if String(a["tipo"]) == "debate" and String(a["etapa"]) == "gobierno" and String(a["detalle"]["resultado"]) == "silla_vacia":
			out["sillas"] += 1
	return out


func _init() -> void:
	var datos := Datos.cargar_todo()
	_datos(datos)
	var h := Datos.huella(datos)
	var rng := RandomNumberGenerator.new()
	rng.seed = 77
	# Debate presidencial de la campaña: la mejor respuesta gana, la peor pierde.
	var gm := _campana(datos, 41, "mejor", rng)
	var gp := _campana(datos, 41, "peor", rng)
	if gp != null:
		gp.cerrar()
	_check(gm != null, "la partida de prueba llega al gobierno")
	if gm == null:
		quit(1)
		return
	for _s in range(12):
		Bots.jugar_turno(gm, "codicioso", rng)
		gm.terminar_turno()
	while gm.estado.etapa == "gobierno" and (gm.mod.cadena.motivo() != "propia" or not bool(gm.mod.cadena.verificar()["ok"]) or not gm.mod.debate.pendiente().is_empty()):
		gm.terminar_turno()  # punto de partida sin oferta del país ni debate abierto: la cadena es propia y cuesta capital
	var g: Dictionary = JSON.parse_string(JSON.stringify(gm.estado.exportar_guardado(h)))
	gm.cerrar()
	var g2 := Partida.reproducir(datos, g)
	if g2 != null and g2.mod.cadena.motivo() == "propia" and not bool(g2.mod.cadena.verificar()["ok"]):
		print("aviso: sin cadena propia en el punto de partida: ", g2.mod.cadena.verificar())
	if g2 != null:
		g2.cerrar()
	_tonos(datos, g)
	_espera_y_oportunidad(datos, g)
	_proyecto(datos, g)
	# Partidas de bot completas: usando y sin usar la cadena y los debates.
	var resumen: Array = []
	for semilla in [301, 302, 303, 304]:
		var usar: bool = int(semilla) % 2 == 1
		var m := _campana(datos, semilla, "mejor" if usar else "nada", rng)
		if m == null:
			continue
		var o := _gobierno(datos, m, rng, h, usar)
		resumen.append([semilla, o])
		_check(int(o["ops"]) >= 2, "semilla %d: al menos dos oportunidades de cadena en el mandato (%d)" % [semilla, o["ops"]])
		_check(int(o["intermedias"]) <= 1, "semilla %d: un solo debate de mitad de mandato" % semilla)
		if not usar:
			_check(int(o["sillas"]) == int(o["debates"]), "semilla %d: sin presentarse, cada debate es silla vacía (%d de %d)" % [semilla, o["sillas"], o["debates"]])
		else:
			_check(bool(o["replay"]), "semilla %d: se probó el replay" % semilla)
		m.cerrar()
	_check(resumen.size() >= 3, "al menos tres partidas llegaron al gobierno")
	print("test_cadena_debates: %s %s" % ["OK" if _fallos == 0 else "%d fallos" % _fallos, str(resumen)])
	quit(1 if _fallos > 0 else 0)
