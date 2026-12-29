class_name CadenaDebateUI
extends RefCounted
## Cadena nacional y debates televisados en pantalla (dueño, 14-dic-2026: «Cadena nacional y debates: discursos donde eliges el tono y eso
## mueve aprobación y tu relación con cada sector»). Todo es charla con caras (DialogoPersonaje y PersonajePixel con su id): la vocera
## arma contigo el discurso en tres pasos (tema, tono y cierre, cada opción con lo que se espera) y después hablas tú y reaccionan los
## personajes de los sectores que más se movieron. En el debate, la moderadora pregunta, el rival ataca (con su cara y su ánimo), tu
## asesor te sopla una pista si se lleva bien contigo y eliges el tono de tu respuesta; tras cada ronda, el público. De fondo, la
## escenografía del debate (EscenaTV). Se abre desde la cola de eventos (aviso «cadena» o «debate») o desde el Despacho.
## Solo presentación: decide CadenaNacional y DebateTelevisado.

const APERTURAS := {
	"empatico": "Chilenas y chilenos: esta noche quiero hablarles de algo que sé que les quita el sueño: %s.",
	"firme": "Compatriotas: les hablo para decirles con claridad qué vamos a hacer en %s.",
	"tecnico": "Buenas noches. Quiero darles cifras y plazos concretos sobre %s.",
	"combativo": "Esta noche no voy a dar rodeos: en %s, algunos prefieren el ruido y nosotros, los hechos.",
	"conciliador": "Buenas noches. Les hablo para invitar a todos, sin excepción, a ponernos de acuerdo en %s.",
}
const RAZONES := {
	"cadena_espera": "Los canales no aceptan otra cadena tan pronto: faltan %d semanas.",
	"capital_insuficiente": "Te falta capital político para pedir los canales.",
	"mundo_fuera_de_etapa": "La cadena nacional es solo para el gobierno.",
	"cadena_inactiva": "Esta partida no tiene cadena nacional: sigue con tus cartas y la vocería.",
}


static func _yo(motor: MotorTurno, texto: String, emocion: String = "") -> Dictionary:
	var n := Animo.nombre_jugador()
	var l := {"quien": n if n != "" else Idioma.t("Tú"), "id": "jugador", "rol": "presidente" if motor.estado.etapa == "gobierno" else "",
		"cargo": Idioma.t("Presidencia de la República") if motor.estado.etapa == "gobierno" else Idioma.t("Candidatura presidencial"), "texto": texto}
	if emocion != "":
		l["emocion"] = emocion
	return l


static func _del_elenco(motor: MotorTurno, pid: String, texto: String, emocion: String = "") -> Dictionary:
	var p := motor.mod.agendas.personaje(pid)
	var l := {"quien": String(p.get("nombre", pid)), "id": pid, "cargo": String(p.get("rol", "")), "texto": texto}
	if emocion != "":
		l["emocion"] = emocion
	return l


static func _rival_linea(motor: MotorTurno, texto: String, emocion: String, riv: Dictionary = {}) -> Dictionary:
	## Línea del rival (del debate abierto o, ya cerrado, el de `riv`).
	var r := riv if not riv.is_empty() else motor.mod.debate.rival()
	if String(r.get("id", "")) != "":
		return _del_elenco(motor, String(r["id"]), texto, emocion)
	return {"quien": TextosEpoca.titulo(String(r.get("nombre", "El rival"))), "rol": "oposicion", "cargo": String(r.get("cargo", "")), "texto": texto, "emocion": emocion}


static func _moderadora(motor: MotorTurno, texto: String) -> Dictionary:
	return _del_elenco(motor, String(motor.catalogo_leyes["cadena_debates"]["debate"]["moderador"]), texto, "neutral")


static func _signo(x: float) -> String:
	if absf(x) < 0.05:  # ronda 14: nada de «−0,0» (esquivar una pregunta rinde casi cero)
		return Tema.dec(0.0)
	return ("+" if x >= 0.0 else "−") + Tema.dec(absf(x))


static func _sectores_texto(motor: MotorTurno, acc: Dictionary) -> String:
	## «Gana: Alcaldes, Gremios · Pierde: Oposición» con los dos mayores de cada lado.
	var pos: Array = []
	var neg: Array = []
	for k in acc:
		if float(acc[k]) >= 0.5:
			pos.append([float(acc[k]), String(k)])
		elif float(acc[k]) <= -0.5:
			neg.append([float(acc[k]), String(k)])
	pos.sort_custom(func(a: Array, b: Array) -> bool: return a[0] > b[0])
	neg.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0])
	var partes: Array[String] = []
	if not pos.is_empty():
		partes.append(Idioma.t("Gana: ") + ", ".join(pos.slice(0, 2).map(func(x: Array) -> String: return SectoresCadena.nombre(motor, String(x[1])))))
	if not neg.is_empty():
		partes.append(Idioma.t("Pierde: ") + ", ".join(neg.slice(0, 2).map(func(x: Array) -> String: return SectoresCadena.nombre(motor, String(x[1])))))
	return " · ".join(partes)


static func _vocera(texto: String) -> Dictionary:
	return Elenco.linea("vocera", texto)


static func _escena(d: PantallaDia, nombre: String, ronda: int, rondas: int) -> EscenaTV:
	## Escenografía del debate de fondo, bajo el velo de la charla (se quita al cerrar la charla que la usa).
	var e := EscenaTV.crear({"nombre": nombre, "ronda": ronda, "rondas": rondas})
	e.name = "EscenaCadena"
	d._capa.add_child(e)
	return e


static func _paso(d: PantallaDia, lineas: Array, ops: Array, fin: Callable) -> DialogoPersonaje:
	## Una charla de la secuencia: si se cierra sin elegir una opción que abra la siguiente, llama a `fin` (sigue la cola de eventos).
	var ctx := {"sigue": false}
	var envueltas: Array = []
	for o in ops:
		var op: Dictionary = (o as Dictionary).duplicate()
		var acc: Callable = op["accion"]
		var abre := bool(op.get("abre", true))
		op["accion"] = func() -> void:
			ctx["sigue"] = abre
			acc.call()
		envueltas.append(op)
	var dlg := DialogoPersonaje.abrir(d._capa, lineas, envueltas)
	dlg.cerrado.connect(func() -> void:
		if not ctx["sigue"] and fin.is_valid():
			fin.call())
	return dlg


# ---------------------------------------------------------------- entrada desde la cola de eventos y el Despacho
static func aviso(d: PantallaDia, ev: Dictionary, fin: Callable) -> void:
	## Aviso «cadena» o «debate» de la cola: ofrece hablar ahora, dejarlo para después o (en el debate) rechazarlo.
	Feedback.sonar("evento")
	var motor := d.motor
	if ev.has("debate"):
		if motor.mod.debate.pendiente().is_empty():
			fin.call()
			return
		var ops: Array = [{"texto": Idioma.t("Aceptar el debate"), "detalle": Idioma.t("Tres rondas en vivo. Lee cada ataque y elige cómo responder."), "accion": func() -> void: debate(d, fin)},
			{"texto": Idioma.t("Más tarde"), "detalle": Idioma.t("Queda pendiente en el Despacho hasta que venza el plazo. Si no vas, es silla vacía."), "abre": false, "accion": func() -> void: pass}]
		if not String(ev["debate"]["motivo"]) in ["campana", "balotaje"]:  # §R9: en campaña no se rechaza (silla vacía)
			ops.append({"texto": Idioma.t("Rechazar la invitación"), "detalle": Idioma.t("Cuesta un poco de aprobación y molesta a la prensa, menos que no llegar."), "abre": false,
				"accion": func() -> void: _rechazar(d)})
		_paso(d, [_moderadora(motor, Idioma.t(String(ev["descripcion"])))], ops, fin)
		return
	var cp := motor.mod.cuenta.disponible()  # ronda 13: la Cuenta Pública se arma con anuncios concretos
	var ops2: Array = [{"texto": Idioma.t("Preparar la Cuenta Pública") if cp else Idioma.t("Preparar el discurso"), "detalle": Idioma.t("Eliges hasta tres anuncios, el tono y el cierre con la vocera.") if cp else Idioma.t("Eliges tema, tono y cierre con la vocera."), "accion": func() -> void: cadena(d, fin)},
		{"texto": Idioma.t("Ahora no"), "detalle": Idioma.t("La oferta sigue unos días: está en el Despacho."), "abre": false, "accion": func() -> void: pass}]
	_paso(d, [_vocera(Idioma.t(String(ev["descripcion"])))], ops2, fin)


static func estado_corto(motor: MotorTurno) -> String:
	## Línea de estado para la carta del Despacho.
	if not motor.mod.debate.pendiente().is_empty():
		return Idioma.t("Tienes un debate pendiente con %s.") % TextosEpoca.corto(String(motor.mod.debate.rival()["nombre"]))
	if motor.mod.cuenta.disponible():
		return Idioma.t("Es la Cuenta Pública: elige qué anuncias al país.")
	var v := motor.mod.cadena.verificar()
	if bool(v["ok"]):
		return Idioma.t("El país espera tu mensaje: la cadena es gratis.") if bool(v["gratis"]) else Idioma.t("Puedes pedir una cadena nacional (%s de capital).") % Tema.dec(float(v["costo"]), 0)
	return razon(v)


static func razon(v: Dictionary) -> String:
	## Texto de una razón de CadenaNacional.verificar.
	var t := String(RAZONES.get(String(v.get("razon", "")), Idioma.t("Ahora no se puede.")))
	return t % int(v["semanas"]) if t.contains("%d") else t


static func visible(motor: MotorTurno) -> bool:
	## ¿Va la carta «Cadena nacional y debates» en el Despacho?
	return (motor.estado.etapa == "gobierno" and motor.mod.cadena.activo()) or not motor.mod.debate.pendiente().is_empty()


static func opciones_despacho(d: PantallaDia) -> Array:
	## Cartas del Despacho: el debate pendiente (si hay) y la cadena nacional.
	var motor := d.motor
	var ops: Array = []
	if not motor.mod.debate.pendiente().is_empty():
		ops.append({"texto": Idioma.t("Ir al debate"), "detalle": estado_corto(motor), "accion": func() -> void: debate(d, Callable())})
	if motor.estado.etapa == "gobierno":
		var v := motor.mod.cadena.verificar()
		if motor.mod.cuenta.disponible():
			ops.append({"texto": Idioma.t("Preparar la Cuenta Pública"), "detalle": Idioma.t("Hasta tres anuncios concretos: leyes, obras, promesas o medidas. Se recuerdan."), "accion": func() -> void: cadena(d, Callable())})
		if motor.mod.punto.activo():
			ops.append({"texto": Idioma.t("Punto de prensa"), "detalle": DiscursosUI.estado_punto(motor), "accion": func() -> void: DiscursosUI.punto(d, Callable())})
		ops.append({"texto": Idioma.t("Pedir cadena nacional") if bool(v["ok"]) else Idioma.t("Cadena nacional"), "detalle": (Idioma.t("Sin costo: el país espera que hables.") if bool(v.get("gratis", false)) else Idioma.t("Cuesta %s de capital y luego hay que esperar %d semanas.") % [Tema.dec(float(v.get("costo", 0.0)), 0), int(motor.catalogo_leyes["cadena_debates"]["cadena"]["semanas_espera"])]) if bool(v["ok"]) else razon(v),
			"accion": func() -> void:
				if bool(motor.mod.cadena.verificar()["ok"]):
					cadena(d, Callable())
				else:
					d._avisar(razon(motor.mod.cadena.verificar()))})
	return ops


# ---------------------------------------------------------------- cadena nacional
static func cadena(d: PantallaDia, fin: Callable) -> void:
	## Paso 1: el tema.
	var motor := d.motor
	var v := motor.mod.cadena.verificar()
	if not bool(v["ok"]):
		d._avisar(razon(v))
		if fin.is_valid():
			fin.call()
		return
	if motor.mod.cuenta.disponible():
		DiscursosUI.cuenta(d, fin)
		return
	var ops: Array = []
	for t in motor.mod.cadena.temas():
		var tid := String(t["id"])
		var vi := motor.mod.cadena.vista(tid, String(t["afines"][0]), "breve")
		ops.append({"texto": String(t["texto"]), "detalle": Idioma.t("%s Con el tono justo, aprobación %s.") % [String(t["detalle"]), _signo(float(vi["aprob"]))],
			"accion": func() -> void: _tono(d, tid, fin)})
	var costo := Idioma.t("Esta vez no gasta capital.") if bool(v["gratis"]) else Idioma.t("Te costará %s de capital.") % Tema.dec(float(v["costo"]), 0)
	HitosCadena.poner(_paso(d, [_vocera(Idioma.t("Los canales y las radios están listos. %s ¿De qué le va a hablar al país?") % costo)], ops, fin), 1, 3)


static func _tono(d: PantallaDia, tema_id: String, fin: Callable) -> void:
	## Paso 2: el tono, con lo que se espera de cada uno para ese tema.
	var motor := d.motor
	var ops: Array = []
	var afines: Array = motor.mod.cadena.tema(tema_id)["afines"]
	for to in motor.catalogo_leyes["cadena_debates"]["cadena"]["tonos"]:
		var tid := String(to["id"])
		var vi := motor.mod.cadena.vista(tema_id, tid, "breve")
		var extra := Idioma.t(" Va con el tema.") if afines.has(tid) else ""
		ops.append({"texto": Idioma.en_contexto(String(to["texto"]), "tono_cadena"), "detalle": Idioma.t("%s%s Aprobación %s, %d %% de riesgo. %s") % [Idioma.t(String(to["detalle"])), extra, _signo(float(vi["aprob"])), roundi(100.0 * float(vi["riesgo"])), _sectores_texto(motor, vi["sectores"])],
			"accion": func() -> void: _cierre(d, tema_id, tid, fin)})
	HitosCadena.poner(_paso(d, [_vocera(Idioma.t("Bien. ¿Con qué tono? Cada sector lo va a escuchar distinto."))], ops, fin), 2, 3)


static func _cierre(d: PantallaDia, tema_id: String, tono_id: String, fin: Callable) -> void:
	## Paso 3: el cierre; al elegirlo, se da el discurso.
	var motor := d.motor
	var ops: Array = []
	for ci in motor.catalogo_leyes["cadena_debates"]["cadena"]["cierres"]:
		var cid := String(ci["id"])
		var vi := motor.mod.cadena.vista(tema_id, tono_id, cid)
		ops.append({"texto": String(ci["texto"]), "detalle": Idioma.t("%s Total: aprobación %s, %d %% de riesgo.") % [String(ci["detalle"]), _signo(float(vi["aprob"])), roundi(100.0 * float(vi["riesgo"]))],
			"accion": func() -> void: _emitir(d, tema_id, tono_id, cid, fin)})
	HitosCadena.poner(_paso(d, [_vocera(Idioma.t("¿Y cómo cierra? Lo último que diga es lo que repiten los noticieros."))], ops, fin), 3, 3)


static func _emitir(d: PantallaDia, tema_id: String, tono_id: String, cierre_id: String, fin: Callable) -> void:
	var motor := d.motor
	var t := motor.mod.cadena.tema(tema_id)
	var r := motor.mod.cadena.emitir(tema_id, tono_id, cierre_id)
	if not bool(r.get("ok", false)):
		d._avisar(razon(r))
		if fin.is_valid():
			fin.call()
		return
	Feedback.sonar("multitud" if not bool(r["salio_mal"]) else "error")
	var lineas: Array = [_yo(motor, Idioma.t(String(APERTURAS.get(tono_id, "%s"))) % String(t["texto"]).to_lower(), "contento" if tono_id != "combativo" else "molesto")]
	for re in r["reacciones"]:
		lineas.append(_del_elenco(motor, String(re["id"]), Idioma.t(String(re["texto"])), String(re["emocion"])))
	lineas.append(_vocera(resumen_cadena(motor, r)))
	var charla := _paso(d, lineas, [], func() -> void:
		_hecho(d, resumen_cadena(motor, r))
		if fin.is_valid():
			fin.call())
	HitosCadena.poner(charla, 3, 3, true, Tema.mal() if bool(r["salio_mal"]) else Tema.bien())


static func resumen_cadena(_motor: MotorTurno, r: Dictionary) -> String:
	## «Salió bien: aprobación +1,2. Mejoró con Alcaldes y Tu partido; empeoró con Oposición.»
	var mejor: Array[String] = []
	var peor: Array[String] = []
	for c in r["cambios"]:
		(mejor if float(c["delta"]) > 0.0 else peor).append(Idioma.t(String(c["nombre"])))
	var txt := Idioma.t("%s aprobación %s.") % [Idioma.t("Salió mal:") if bool(r["salio_mal"]) else Idioma.t("Salió bien:"), _signo(float(r["delta"]))]
	if not mejor.is_empty():
		txt += Idioma.t(" Mejoró con %s") % ", ".join(mejor.slice(0, 3))
	if not peor.is_empty():
		txt += (Idioma.t("; empeoró con %s") if not mejor.is_empty() else Idioma.t(" Empeoró con %s")) % ", ".join(peor.slice(0, 3))
	return txt + ("." if not mejor.is_empty() or not peor.is_empty() else "")


static func _hecho(d: PantallaDia, txt: String) -> void:
	d._avisar(txt)
	d.accion_hecha.emit()
	d._refrescar()


# ---------------------------------------------------------------- debate
static func debate(d: PantallaDia, fin: Callable) -> void:
	## Una ronda: pregunta, ataque del rival, pista del asesor (si la hay) y cuatro respuestas.
	var motor := d.motor
	var r := motor.mod.debate.ronda_actual()
	if r.is_empty():
		if fin.is_valid():
			fin.call()
		return
	var lineas: Array = [_moderadora(motor, Idioma.t("Ronda %d de %d, %s. %s") % [int(r["ronda"]), int(r["rondas"]), Idioma.t(String(r["titulo"])).to_lower(), Idioma.t(String(r["pregunta"]))]),
		_rival_linea(motor, Idioma.t(String(r["ataque"])), "molesto")]
	if String(r["pista"]) != "":
		lineas.append(_del_elenco(motor, String(motor.catalogo_leyes["cadena_debates"]["debate"]["asesor_pista"]), Idioma.t(String(r["pista"])), "preocupado"))
	var ops: Array = []
	for o in r["opciones"]:
		var op: Dictionary = o
		ops.append({"texto": Idioma.t(String(op["texto"])), "detalle": "«%s»" % Idioma.t(String(op["respuesta"])), "cara": {"nombre": String(_yo(motor, "")["quien"]), "id": "jugador"},
			"accion": func() -> void: _responder(d, String(op["tono"]), String(op["respuesta"]), fin)})
	var escena := _escena(d, Idioma.t("Debate televisado"), int(r["ronda"]), int(r["rondas"]))  # antes de la charla: queda detrás del velo
	var charla := _paso(d, lineas, ops, fin)
	charla.cerrado.connect(escena.queue_free)
	PublicoDebate.poner(charla, -1.0, float(r.get("publico", -1.0)))
	HitosCadena.poner(charla, int(r["ronda"]), int(r["rondas"]))


static func _responder(d: PantallaDia, tono_id: String, respuesta: String, fin: Callable) -> void:
	var motor := d.motor
	var reac: Dictionary = motor.catalogo_leyes["cadena_debates"]["debate"]["reacciones"]["publico"]
	var antes := float(motor.mod.debate.ronda_actual().get("publico", -1.0))
	var x := motor.mod.debate.responder(tono_id)
	if not bool(x.get("ok", false)):
		if fin.is_valid():
			fin.call()
		return
	Feedback.sonar("decision")
	var ver := String(x["veredicto"])
	var lineas: Array = [_yo(motor, Idioma.t(respuesta), "contento" if ver == "bien" else ("preocupado" if ver == "mal" else "neutral")), _moderadora(motor, _tras_ronda(x, String(reac[ver])))]
	if String(x.get("remate", "")) != "" and not bool(x["fin"]):
		lineas.append(_rival_linea(motor, Idioma.t(String(x["remate"])), "molesto" if ver == "bien" else ("contento" if ver == "mal" else "neutral")))
	var escena := _escena(d, Idioma.t("Debate televisado"), int(x["ronda"]), int(motor.catalogo_leyes["cadena_debates"]["debate"]["rondas"]))
	var rondas := int(motor.catalogo_leyes["cadena_debates"]["debate"]["rondas"])
	var tono := Tema.bien() if ver == "bien" else (Tema.mal() if ver == "mal" else Tema.ORO)
	if not bool(x["fin"]):
		var sigue := _paso(d, lineas, [{"texto": Idioma.t("Siguiente ronda"), "detalle": Idioma.t("La moderadora pasa al tema siguiente."), "accion": func() -> void: debate(d, fin)}], fin)
		sigue.cerrado.connect(escena.queue_free)
		HitosCadena.poner(sigue, int(x["ronda"]), rondas, true, tono)
		PublicoDebate.poner(sigue, antes, float(x.get("publico", -1.0)))
		return
	var res: Dictionary = x["resultado"]
	Feedback.sonar("exito" if String(res["resultado"]) == "ganado" else ("error" if String(res["resultado"]) == "perdido" else "decision"))
	var riv: Dictionary = res["rival"]
	var bajo := float(res["rival_despues"]) < float(res["rival_antes"])
	if String(riv["id"]) != "":
		var sit := "critica" if bajo else ("apoyo" if String(res["resultado"]) != "ganado" else "negociacion")
		var txt := motor.mod.agendas.linea(String(riv["id"]), sit, "debate_fin")
		if txt != "":
			lineas.append(_rival_linea(motor, txt, "molesto" if bajo else "neutral", riv))
	for re in res["reacciones"]:
		lineas.append(_del_elenco(motor, String(re["id"]), Idioma.t(String(re["texto"])), String(re["emocion"])))
	var resumen := resumen_debate(motor, res)
	lineas.append(_moderadora(motor, resumen))
	var ultima := _paso(d, lineas, [], func() -> void:
		escena.queue_free()
		_hecho(d, resumen)
		if fin.is_valid():
			fin.call())
	PublicoDebate.poner(ultima, antes, float(x.get("publico", -1.0)))
	HitosCadena.poner(ultima, int(x["ronda"]), rondas, true, tono)


static func _tras_ronda(x: Dictionary, reaccion: String) -> String:
	## Lo que dice la moderadora: cómo salió la ronda, por qué (si preguntó por algo que hiciste) y la racha.
	var partes: Array[String] = [Idioma.t(reaccion)]
	for k in ["porque", "racha"]:
		if String(x.get(k, "")) != "":
			partes.append(Idioma.t(String(x[k])))
	return " ".join(partes)


static func resumen_debate(motor: MotorTurno, res: Dictionary) -> String:
	## «Ganaste el debate: aprobación +1,8. Mejoró con Prensa y Tu partido; empeoró con Oposición.»
	var r := {"salio_mal": false, "delta": res["delta"], "cambios": res["cambios"]}
	return resumen_cadena(motor, r).replace("Salió bien:", Idioma.t(String(res["texto"])) + ":")


static func _rechazar(d: PantallaDia) -> void:
	var x := d.motor.mod.debate.rechazar()
	if bool(x.get("ok", false)):
		_hecho(d, Idioma.t("Rechazaste el debate: aprobación %s y la prensa lo anota.") % _signo(float(x["delta"])))
