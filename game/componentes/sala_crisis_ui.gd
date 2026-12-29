class_name SalaCrisisUI
extends RefCounted
## Sala de crisis en pantalla (idea 3 del dueño, 15-dic-2026: «las primeras horas pesan mucho»). Charla con caras (DialogoPersonaje) en
## cuatro pasos con el reloj a la vista (RelojCrisis): en cada hora habla quien trae la noticia (SHOA, SENAPRED, Bomberos, CONAF, Colegio
## Médico, Carabineros, INDH, el gobernador de la zona o el ministro del área) y eliges una tarjeta; cada tarjeta dice cuánto pesa esa hora.
## Al elegir, reacciona el personaje que toca (con su cara y su emoción) y avanza el reloj. Tras H+72, el jefe de gabinete hace el balance.
## Si cierras la charla, la sala queda pendiente en el Despacho hasta el fin de la semana (después se resuelve sola, con costo).
## Solo presentación: decide SalaCrisis (motor.mod.sala).

const IND := {"aprobacion": "aprobación", "capital": "capital", "cohesion": "cohesión", "fiscal": "caja fiscal", "riesgo_ejecucion": "riesgo de ejecución"}


static func linea(motor: MotorTurno, quien: String, texto: String, emocion: String = "", tipo: String = "") -> Dictionary:
	## Línea de diálogo de quien habla en la sala: «pj:<id>» (persona de sala_crisis › personas), «min:<ministerio>» (su titular),
	## «gob» (gobernador de la región de la crisis) o un rol del Elenco (vocera, mundo, oposicion, jefe_gabinete).
	var l := {}
	if quien.begins_with("pj:"):
		var p: Dictionary = motor.mod.sala.persona(quien.substr(3))  # con el cargo de la época (ONEMI antes de SENAPRED)
		l = {"quien": String(p.get("nombre", "")), "id": "", "rol": "", "cargo": String(p.get("cargo", "")), "texto": texto}
	elif quien.begins_with("min:"):
		var slot := quien.substr(4)
		var mid := motor.gabinete.de_ministerio(slot)
		if mid != "":
			var f: Dictionary = motor.catalogo_ministros.get(mid, {})
			l = {"quien": String(f.get("alias", mid)), "id": mid, "rol": "ministro", "cargo": String(f.get("cartera", "")), "texto": texto}
		else:
			l = Elenco.linea("hacienda" if slot == "min_hacienda" else "jefe_gabinete", texto)
	elif quien == "gob":
		var reg := motor.mod.sala.region_de(tipo if tipo != "" else String(motor.mod.sala.pendiente().get("tipo", "")))
		var i: int = motor.mod.voz.idx.get(reg, -1)
		var f2 := motor.mod.voz.eventos.ficha(String(motor.mod.voz.gobernador(i)["id"])) if i >= 0 else {}
		var cg: String = motor.mod.sala.cargo_gob()  # intendente regional antes de los gobernadores electos (2021)
		l = {"quien": String(f2.get("nombre", Idioma.t("Gobernación regional"))), "id": "", "rol": "", "cargo": cg if cg != "" else Idioma.t(String(f2.get("rol", Idioma.t("Gobierno regional")))), "texto": texto}
	else:
		l = Elenco.linea(quien, texto)
	if emocion != "":
		l["emocion"] = emocion
	return l


static func _elenco(rol: String, texto: String, emocion: String) -> Dictionary:
	var l := Elenco.linea(rol, texto)
	l["emocion"] = emocion
	return l


static func pendiente(motor: MotorTurno) -> bool:
	## ¿Hay una sala de crisis abierta esta semana?
	return motor.estado.etapa == "gobierno" and not motor.mod.sala.pendiente().is_empty()


static func abrir(d: PantallaDia, fin: Callable = Callable()) -> void:
	## Abre (o retoma) la sala de crisis en la etapa en curso.
	var motor := d.motor
	var act := motor.mod.sala.pendiente()
	if act.is_empty():
		if fin.is_valid():
			fin.call()
		return
	Feedback.sonar("evento")
	var t := String(act["tipo"])
	var c := motor.mod.sala.tipo(t)
	var reloj := RelojCrisis.new()
	reloj.hora_inicio = String(c["hora_inicio"])
	reloj.horas = motor.mod.sala.cfg()["horas"]
	reloj.etapa = int(act["etapa"])
	reloj.position = Vector2(Disposicion.lado(12.0, 760.0), Tema.margen_superior() + 4.0)
	var previas: Array = []
	if int(act["etapa"]) == 0:
		previas.append(_elenco("jefe_gabinete", Idioma.t("%s %s Abrimos la sala de crisis: las primeras horas van a pesar más que todo lo que venga después.") % [Idioma.t(String(c["titulo"])) + ".", Idioma.t(String(c["descripcion"]))], "preocupado"))
	_etapa(d, reloj, previas, fin)


static func _etapa(d: PantallaDia, reloj: RelojCrisis, previas: Array, fin: Callable) -> void:
	var motor := d.motor
	var sala := motor.mod.sala
	var act := sala.pendiente()
	if act.is_empty():
		_balance(d, reloj, previas, fin)
		return
	var t := String(act["tipo"])
	var k := int(act["etapa"])
	var e: Dictionary = sala.tipo(t)["etapas"][k]
	reloj.etapa = k
	var lineas := previas.duplicate()
	lineas.append(linea(motor, String(e["quien"]), String(e["texto"]), "preocupado", t))
	var peso := sala.peso(k)
	var horas: Array = sala.cfg()["horas"]
	var ops: Array = []
	var bloqueadas: Array[String] = []
	for o: Dictionary in sala.opciones_etapa(t, k, act["marcas"]):
		if not bool(o["disponible"]):
			bloqueadas.append(Idioma.t(String(o["texto"])))
			continue
		var idx := int(o["idx"])
		ops.append({"texto": String(o["texto"]), "detalle": "%s %s" % [Idioma.t(String(o["detalle"])), _efectos(o, peso, String(horas[k]))],
			"accion": func() -> void: _decidir(d, reloj, idx, fin)})
	if not bloqueadas.is_empty():
		lineas.append(_elenco("jefe_gabinete", Idioma.t("Todavía no podemos «%s»: falta una decisión anterior.") % bloqueadas[0].to_lower(), "preocupado"))
	var ctx := {"sigue": false}
	var envueltas: Array = []
	for o in ops:
		var op: Dictionary = (o as Dictionary).duplicate()
		var acc: Callable = op["accion"]
		op["accion"] = func() -> void:
			ctx["sigue"] = true
			acc.call()
		envueltas.append(op)
	var dlg := DialogoPersonaje.abrir(d._capa, lineas, envueltas)
	dlg.name = "SalaCrisis"
	if reloj.get_parent() != null:
		reloj.get_parent().remove_child(reloj)
	d._capa.add_child(reloj)
	dlg.cerrado.connect(func() -> void:
		if not ctx["sigue"]:
			_quitar(reloj)
			d._avisar(Idioma.t("La sala de crisis sigue abierta en el Despacho. Si no decides esta semana, se resolverá sola y con costo."))
			if fin.is_valid():
				fin.call())


static func _efectos(o: Dictionary, peso: float, hora: String) -> String:
	## «En H+1 pesa ×1,6: aprobación +2,4, capital −0,8.»
	var partes: Array[String] = []
	for ef in o["efectos"]:
		var v := float(ef["delta"]) * peso
		partes.append("%s %s%s" % [Idioma.t(String(IND.get(String(ef["ind"]), ef["ind"]))), "+" if v >= 0.0 else "−", Tema.dec(absf(v))])
	var pre := Idioma.t("En %s pesa ×%s") % [hora, Tema.dec(peso)]
	return "%s: %s." % [pre, ", ".join(partes)] if not partes.is_empty() else pre + "."


static func _decidir(d: PantallaDia, reloj: RelojCrisis, idx: int, fin: Callable) -> void:
	var motor := d.motor
	var t := String(motor.mod.sala.pendiente().get("tipo", ""))
	var a := motor.estado.indicadores.duplicate()
	var r := motor.mod.sala.decidir(idx)
	if not bool(r.get("ok", false)):
		_quitar(reloj)
		d._avisar(Razones.texto(r))
		if fin.is_valid():
			fin.call()
		return
	Feedback.sonar("decision")
	d._avisar(Barras.texto_decision(r, a, motor.estado.indicadores))
	var previas: Array = []
	var re: Dictionary = r.get("reaccion", {})
	if not re.is_empty():
		previas.append(linea(motor, String(re["quien"]), String(re["texto"]), String(re.get("emocion", "")), t))
	d._refrescar()
	_etapa(d, reloj, previas, fin)


static func _balance(d: PantallaDia, reloj: RelojCrisis, previas: Array, fin: Callable) -> void:
	## Cierre: el jefe de gabinete resume las 72 horas según el puntaje.
	var motor := d.motor
	var u := motor.mod.sala.ultima()
	var b: Dictionary = motor.mod.sala.cfg()["balance"]
	var pts := float(u.get("pts", 0.0))
	var txt := Idioma.t("Pasaron las primeras 72 horas. ")
	if pts >= float(b["bueno"]):
		txt += Idioma.t("Decidimos rápido y con mando claro: el país lo nota y el equipo también.")
	elif pts <= float(b["malo"]):
		txt += Idioma.t("Llegamos tarde a varias decisiones. Va a costar recuperar la confianza de la zona.")
	else:
		txt += Idioma.t("Hubo aciertos y errores. Ahora viene lo largo: la reconstrucción.")
	var lineas := previas.duplicate()
	lineas.append(_elenco("jefe_gabinete", txt, "feliz" if pts >= float(b["bueno"]) else ("molesto" if pts <= float(b["malo"]) else "neutral")))
	reloj.etapa = 3
	var dlg := DialogoPersonaje.abrir(d._capa, lineas, [{"texto": Idioma.t("Volver al gobierno"), "detalle": Idioma.t("Los ecos de tus decisiones se sentirán durante semanas."),
			"nota": Idioma.t("Historia real. ") + Idioma.t(String(motor.mod.sala.tipo(String(u.get("tipo", ""))).get("inspirado", ""))), "accion": func() -> void: pass}])
	dlg.name = "SalaCrisisBalance"
	if reloj.get_parent() != null:
		reloj.get_parent().remove_child(reloj)
	d._capa.add_child(reloj)
	dlg.cerrado.connect(func() -> void:
		_quitar(reloj)
		if fin.is_valid():
			fin.call())


static func _quitar(reloj: RelojCrisis) -> void:
	if is_instance_valid(reloj):
		if reloj.get_parent() != null:
			reloj.get_parent().remove_child(reloj)
		reloj.queue_free()
