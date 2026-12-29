class_name NocheSecuelas
extends RefCounted
## Lo que La Moneda de noche (NocheMoneda) deja para después y lo que cuenta: las secuelas que vuelven semanas más tarde (la promesa a un
## ministro que se revisa, la confidencia al filtrador que sale en la prensa, la ambición que alimentaste y se adelanta, el desvelo que
## termina en un error en la radio, el hijo que habla con la prensa, la entrevista del ministro polémico, la cena con la oposición) y la
## información que trae el jefe de gabinete (quién duda de ti, en qué anda tu rival, qué facción se aleja, qué tan cerca está una pelea
## en el gabinete, qué tema preocupa más, quién filtra). Todo determinista: sin azar, solo el estado del día en que vence.
## Cifras en leyes.json › noche_moneda › secuelas; textos (por clave) en lineas_personajes.json › noche › secuelas e info.

const _NADA := {}


static func agendar(st: Dictionary, x: Dictionary) -> void:
	## Agrega una secuela pendiente manteniendo la lista ordenada por semana de vencimiento.
	var pend: Array = st["pend"]
	var i := pend.size()
	while i > 0 and int(pend[i - 1]["s"]) > int(x["s"]):
		i -= 1
	pend.insert(i, x)


static func anotar_diario(st: Dictionary, x: Dictionary, maximo: int) -> void:
	## Anota en el diario de las noches (lo último al final), con tope.
	var dia: Array = st["dia"]
	dia.append(x)
	while dia.size() > maximo:
		dia.pop_front()


static func efecto(m: MotorTurno, ind: String, delta: float) -> void:
	## Aplica un cambio de aprobación (nacional) o de otro indicador, con su motivo («una noche en La Moneda», en español: no cambia con el idioma).
	if delta == 0.0:
		return
	m.fx.causa_en_curso = String(FichasPersonajes.lineas_es().get("noche", _NADA).get("motivo", "noche"))
	m.fx.aplicar_efecto({"ind": ind, "delta": delta, "alcance": "nacional"}, 1.0, "")
	m.fx.causa_en_curso = ""


static func resolver(m: MotorTurno, n: NocheMoneda, st: Dictionary, sem: int) -> void:
	## Resuelve las secuelas que vencen esta semana (o antes) y anota cada resultado en st["sec"] y en el diario.
	var c := n.cfg()
	var sc: Dictionary = c["secuelas"]
	var pend: Array = st["pend"]
	var sec: Array = st["sec"]
	while not pend.is_empty() and int(pend[0]["s"]) <= sem:
		var x: Dictionary = pend.pop_front()
		var t := String(x["t"])
		var pj := String(x["pj"])
		var en_gab := m.estado.gabinete.has(pj)
		var pr := m.mod.profundidad
		var k := ""
		match t:
			"promesa":
				if not en_gab:
					k = "sin_efecto"
				else:
					k = "promesa_ok" if _cumplio(pr.estado_de(pj), sc["promesa"]["cumple"], int(x["o"])) else "promesa_rota"
					pr.hecho(pj, "noche_promesa_cumplida" if k == "promesa_ok" else "noche_promesa_rota")
			"filtra":
				var p := pr.estado_de(pj)
				if String(p.get("rasgo", "")) == "filtrador" or float(p.get("lealtad", 100.0)) <= float(sc["filtra"]["lealtad_max"]):
					k = "filtra"
					efecto(m, "aprobacion", float(sc["filtra"]["aprob"]))
				else:
					k = "discreto"
					if en_gab:
						pr.hecho(pj, "noche_discreto")
			"ambicion":
				if en_gab and float(pr.estado_de(pj).get("ambicion", 0.0)) >= float(sc["ambicion"]["ambicion_min"]):
					k = "ambicion"
					efecto(m, "aprobacion", float(sc["ambicion"]["aprob"]))
					efecto(m, "capital", float(sc["ambicion"]["capital"]))
				else:
					k = "ambicion_calma" if en_gab else "sin_efecto"
			"agotamiento":
				if n.desvelo_en(st, sem) >= float(c["desvelo"]["alto"]):
					k = "agotamiento"
					efecto(m, "aprobacion", float(sc["agotamiento"]["aprob"]))
					efecto(m, "capital", float(sc["agotamiento"]["capital"]))
				else:
					k = "descanso"
			"familia_prensa":
				if float((st["fam"] as Dictionary).get(pj, 100.0)) <= float(c["familia"]["lejos"]):
					k = "familia_prensa"
					efecto(m, "aprobacion", float(sc["familia_prensa"]["aprob"]))
				else:
					k = "familia_calma"
			"polemico":
				if not en_gab:
					k = "sin_efecto"
				elif m.estado.ind("aprobacion") >= EquilibrioAprobacion.umbral(m.catalogo_leyes, sc["polemico"]["rel"]):
					k = "polemico_bien"
					efecto(m, "aprobacion", float(sc["polemico"]["bien"]))
				else:
					k = "polemico_mal"
					efecto(m, "aprobacion", float(sc["polemico"]["mal"]))
			"puente":
				k = "puente" if en_gab else "puente_nada"
				if en_gab:
					efecto(m, "capital", float(sc["puente"]["capital"]))
		if k == "":
			continue
		var r := {"s": sem, "t": t, "pj": pj, "k": k}
		sec.append(r)
		anotar_diario(st, {"s": sem, "sec": k, "pj": pj}, int(c["diario_max"]))
		var acc := {"accion": "secuela", "t": t, "k": k, "pj": pj}
		var pr_ref := String(c.get("prensa", _NADA).get(k, ""))  # las secuelas que trascienden son noticia (leyes.json › noche_moneda › prensa; HechosPrensa)
		if pr_ref != "":
			HechosPrensa.con_prensa(m.estado, acc, "noche", pr_ref)
		m.estado.registrar_accion("noche", acc, true)
	while sec.size() > 4:
		sec.pop_front()


static func _cumplio(p: Dictionary, tipos: Array, desde: int) -> bool:
	## ¿Hiciste algo por su área desde la noche de la promesa? (lo que recuerda: una carta, una delegación, presupuesto, una ley…).
	for x in p.get("memoria", []):
		if int(x["semana"]) >= desde and tipos.has(String(x["tipo"])):
			return true
	return false


static func info(m: MotorTurno, tipo: String) -> Dictionary:
	## Lo que te cuenta el jefe de gabinete o un ministro: {k, id?, v?, i?, nivel?, tema?} (k: clave del texto; «*_nadie» si no hay qué contar).
	match tipo:
		"lealtad_baja":
			var id := ""
			var v := INF
			for x in m.estado.gabinete:
				var l := float(m.mod.profundidad.estado_de(x).get("lealtad", INF))
				if l < v:
					v = l
					id = x
			return {"k": "lealtad_baja", "id": id, "v": roundi(v)} if id != "" else {"k": "lealtad_nadie"}
		"rival":
			var nm := m.mod.nemesis
			return {"k": "rival", "id": nm.id(), "v": roundi(nm.fuerza()), "nivel": nm.nivel()} if nm.activo() else {"k": "rival_nadie"}
		"faccion":
			var lista := m.mod.facc.lista()
			var i := -1
			var v := INF
			for j in range(lista.size()):
				if float(lista[j]["l"]) < v:
					v = float(lista[j]["l"])
					i = j
			return {"k": "faccion", "i": i, "v": roundi(v)} if i >= 0 else {"k": "faccion_nadie"}
		"choque":
			var p := m.mod.choques.probabilidad() if not m.mod.choques.cfg().is_empty() else 0.0
			return {"k": "choque", "v": roundi(p * 100.0)} if p > 0.0 else {"k": "choque_nadie"}
		"tema":
			var fo := m.mod.foco
			if not fo.activo():
				return {"k": "tema_nadie"}
			var t := fo.sugerido()
			for x in fo.temas():
				if String(x["id"]) == t:
					return {"k": "tema", "tema": t, "v": roundi(float(x["valor"]))}
			return {"k": "tema_nadie"}
		"filtrador":
			for x in m.estado.gabinete:
				if String(m.mod.profundidad.estado_de(x).get("rasgo", "")) == "filtrador":
					return {"k": "filtrador", "id": x}
			return {"k": "filtrador_nadie"}
	return {}
