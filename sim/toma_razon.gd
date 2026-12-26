class_name TomaRazon
extends RefCounted
## La Contraloría devuelve tu decreto (§IN paso 2; toma de razón, art. 99 CPR). Al jugar en gobierno una carta que se dicta por decreto
## (sin ley, sin propuesta ni obra) y con riesgo alto, la Contraloría puede representarla (azar propio sembrado; más seguido con un
## Contralor independiente y menos con uno cercano). La carta no rige todavía: a la semana siguiente decides corregirla (atrasa y rinde
## menos), insistir con la firma de todos los ministros (rige ya, cuesta cohesión y da munición a la oposición) o, si el reparo es
## constitucional, llevarla al Tribunal Constitucional (ahí no se puede insistir). Sin respuesta en plazo, se corrige.
## Estado: Nombramientos.st()["dec"] = {id, carta, escala, region, const, sem, vence, fase («pend», «corrige»), ejec, ops}; «dec_u»: semana del último reparo.
## Entradas «ext» del módulo «inst» (quina_decidir con un id «inst_contraloria_…»). Cifras en leyes.json › instituciones › toma_razon.

const PREFIJO := "inst_contraloria_"
const _NADA := {}
const _VACIA: Array = []


static func cfg(m: MotorTurno) -> Dictionary:
	## leyes.json › instituciones › toma_razon ({} si no existe).
	return m.catalogo_leyes["instituciones"].get("toma_razon", _NADA)


static func perfil_contralor(m: MotorTurno) -> String:
	## «independiente», «cercano» o "" según el perfil del Contralor que nombraste (Jefaturas); "" si sigue el de siempre.
	var j: Dictionary = m.estado.extra.get("jefes", _NADA).get("contralor", _NADA)
	return String(cfg(m).get("perfiles_jefaturas", _NADA).get(String(j.get("perfil", "")), ""))


static func factor_casos(m: MotorTurno) -> float:
	## Un Contralor cercano deja pasar más: los casos de corrupción por sorteo salen más seguido (1 si no).
	return float(cfg(m).get("casos_cercano", 1.0)) if perfil_contralor(m) == "cercano" else 1.0


static func interceptar(m: MotorTurno, nom: Nombramientos, carta: Dictionary, escala: float, region: String) -> bool:
	## Lo llama MotorCartas antes de dictar una carta sin ley, propuesta ni obra: true si la Contraloría la representó (no rige aún).
	var c := cfg(m)
	if c.is_empty() or not bool(c["activo"]) or m.estado.etapa != "gobierno" or not nom.activo() or float(carta.get("riesgo", _NADA).get("prob", 0.0)) < float(c["riesgo_min"]):
		return false
	if not (nom.leer().get("dec", _NADA) as Dictionary).is_empty():
		return false  # un reparo a la vez
	var sem := m.eventos.semana_abs()
	if sem - int(nom.leer().get("dec_u", -int(c["separacion_semanas"]))) < int(c["separacion_semanas"]):
		return false  # entre un reparo y el siguiente pasan al menos separacion_semanas (ritmo: no tapa las agendas del elenco)
	var p := float(c["prob"]) * float(c["factor_perfil"].get(perfil_contralor(m), 1.0))
	if nom.azar("tr:%d:%s" % [sem, String(carta["id"])]) >= p:
		return false
	var cons := nom.azar("trc:%d:%s" % [sem, String(carta["id"])]) < float(c["prob_constitucional"])
	nom.st()["dec_u"] = sem
	nom.st()["dec"] = {"id": "%s%d" % [PREFIJO, sem + 1], "carta": String(carta["id"]), "escala": escala, "region": region, "const": cons, "sem": sem + 1,
		"vence": sem + 1 + int(c["plazo_panel_semanas" if bool(c.get("en_panel", false)) else "plazo_semanas"]), "fase": "pend", "ejec": -1, "ops": ["corregir", "tribunal"] if cons else ["corregir", "insistir"], "visto": false}
	m.estado.registrar_accion("toma_razon", {"carta": String(carta["id"]), "fase": "representa", "constitucional": cons}, true)
	return true


static func semana(m: MotorTurno, nom: Nombramientos, s: Dictionary, sem: int) -> void:
	## El reparo llega como evento la semana siguiente; vence sin respuesta (se corrige) o, corregido, rige cuando toca.
	var d: Dictionary = s.get("dec", _NADA)
	if d.is_empty():
		return
	var c := cfg(m)
	if String(d["fase"]) == "pend" and not bool(d["visto"]) and sem >= int(d["sem"]):
		d["visto"] = true
		if bool(c.get("en_panel", false)):  # ritmo: se responde en la pestaña de instituciones; llega solo un aviso breve
			nom.aviso_texto("dec", String(c["evento"]["titulo"]), Nombramientos.texto_de(String(c["textos"]["aviso_panel_texto"]),
					{"carta": _titulo(m, d), "semanas": str(int(d["vence"]) - sem + 1)}))
		else:
			nom.encolar(_evento(m, d))
	elif String(d["fase"]) == "pend" and sem > int(d["vence"]):
		_resolver(m, nom, d, "corregir")
	elif String(d["fase"]) == "corrige" and sem >= int(d["ejec"]):
		_dictar(m, d, float(d["escala"]) * float(c["corregir"]["rinde"]))
		var tx: Dictionary = c["textos"]
		nom.aviso_texto("dec", String(tx["aviso_corregido"]), Nombramientos.texto_de(String(tx["aviso_corregido_texto"]), {"carta": _titulo(m, d)}))
		s.erase("dec")


static func _titulo(m: MotorTurno, d: Dictionary) -> String:
	return String(m._cartas_por_id.get(String(d["carta"]), _NADA).get("titulo", d["carta"]))


static func _evento(m: MotorTurno, d: Dictionary) -> Dictionary:
	var ev: Dictionary = cfg(m)["evento"]
	var ops: Array = []
	for o in d["ops"]:
		ops.append({"texto": String(ev["opciones"][o]), "efectos": (cfg(m)["insistir"]["efectos"] as Array).duplicate(true) if String(o) == "insistir" else []})
	return {"id": String(d["id"]), "titulo": String(ev["titulo"]), "descripcion": Nombramientos.texto_de(String(ev["texto_constitucional" if bool(d["const"]) else "texto"]), {"carta": _titulo(m, d)}),
		"hora": "09:00", "votacion": null, "efectos": [], "menor": false, "opciones": ops}


static func verificar(nom: Nombramientos, evento_id: String, idx: int) -> Dictionary:
	## ¿Se puede responder el reparo con esa opción? {ok} o {ok:false, razon}.
	var d: Dictionary = nom.leer().get("dec", _NADA)
	if d.is_empty() or String(d["fase"]) != "pend" or String(d["id"]) != evento_id:
		return {"ok": false, "razon": "evento_sin_decision"}
	if idx < 0 or idx >= (d["ops"] as Array).size():
		return {"ok": false, "razon": "opcion_invalida"}
	return {"ok": true}


static func decidir(m: MotorTurno, nom: Nombramientos, idx: int) -> Dictionary:
	## Tu respuesta al reparo (ya verificada y registrada por NombramientosSenado.actuar).
	var d: Dictionary = nom.st()["dec"]
	return _resolver(m, nom, d, String(d["ops"][idx]))


static func _resolver(m: MotorTurno, nom: Nombramientos, d: Dictionary, op: String) -> Dictionary:
	var c := cfg(m)
	var s := nom.st()
	var ef: Array = []
	var tx: Dictionary = c["textos"]
	match op:
		"corregir":
			d["fase"] = "corrige"
			d["ejec"] = m.eventos.semana_abs() + int(c["corregir"]["semanas"])
		"insistir":
			ef = nom.efectos(c["insistir"]["efectos"])
			_dictar(m, d, float(d["escala"]))
			s.erase("dec")
		"tribunal":
			var p := clampf(float(c["tribunal"]["prob_base"]) + (float(m.legal.reglas.call("tc_exito")) if m.legal.reglas.is_valid() else 0.0), 0.0, 1.0)
			var gana := nom.azar("trtc:%s" % String(d["id"])) < p
			if gana:
				_dictar(m, d, float(d["escala"]))
			else:
				ef = nom.efectos(c["tribunal"]["efectos_pierde"])
			nom.aviso_texto("dec", String(tx["aviso_tc_gana" if gana else "aviso_tc_pierde"]), Nombramientos.texto_de(String(tx["aviso_tc_gana_texto" if gana else "aviso_tc_pierde_texto"]), {"carta": _titulo(m, d)}))
			s.erase("dec")
	m.estado.registrar_accion("toma_razon", {"carta": String(d["carta"]), "fase": op}, true)
	return {"ok": true, "renuncia": {}, "efectos": ef, "salio_mal": false, "efectos_riesgo": [], "futuro": 0, "congreso": false, "rapida": []}


static func _dictar(m: MotorTurno, d: Dictionary, escala: float) -> void:
	## La carta rige: sus efectos, con la escala que corresponda (MotorCartas, el mismo camino que al jugarla).
	var carta: Dictionary = m._cartas_por_id.get(String(d["carta"]), _NADA)
	if not carta.is_empty():
		m.cartas._ejecutar_carta(carta, escala, String(d["region"]))  # el mismo camino que al jugarla (MotorCartas está en su tope de líneas)


static func pendiente(nom: Nombramientos) -> Dictionary:
	## El reparo vigente (para la interfaz): {} si no hay.
	return nom.leer().get("dec", _NADA)


static func evento_pendiente(m: MotorTurno, nom: Nombramientos) -> Dictionary:
	## El reparo que espera tu respuesta, armado para la pestaña de instituciones ({} si no hay o ya respondiste).
	var d := pendiente(nom)
	if d.is_empty() or String(d["fase"]) != "pend" or not bool(d["visto"]):
		return {}
	var e := _evento(m, d)
	e["vence"] = int(d["vence"])
	return e
