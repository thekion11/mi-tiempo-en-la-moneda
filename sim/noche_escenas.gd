class_name NocheEscenas
extends RefCounted
## Elección de la escena de La Moneda de noche (NocheMoneda): primero una escena en cola que ya venció (la promesa del domingo, las
## vacaciones de febrero), después la más urgente (prioridad > 0: la familia en la prensa, el jefe de gabinete cansado, el desvelo, quien
## perdió un choque), y si no, una con la semilla dentro del grupo que toca (rotación de leyes.json: familia, ministro, asesor…; si ese
## grupo no tiene ninguna, cualquiera). No cambia el estado. Cada escena pide condiciones («si») y un protagonista («quien»): un miembro de la familia, el jefe
## de gabinete o un ministro del gabinete elegido por su situación. Una escena no se repite en el mismo gobierno, salvo las marcadas
## «repite» pasadas `repetir_tras` semanas. Rendimiento: las condiciones se evalúan solo para las escenas candidatas, con caché por
## elección, y los ministros se leen en una sola pasada por el gabinete, solo si alguna escena los necesita. Solo lectura del estado
## (devuelve la oferta; NocheMoneda la guarda). Sin RNG del motor: Huella.fnv32 de la semilla y la semana.

const _NADA := {}
const _MEMORIA := {"choque_perdido": "perdio_choque", "ley_rechazada": "ley_caida", "presupuesto_recorte": "recorte", "nombramiento": "nuevo"}


static func elegir(m: MotorTurno, n: NocheMoneda, st: Dictionary, sem: int) -> Dictionary:
	## La oferta de esta noche: {sem, esc, pj} o {} si ninguna escena calza.
	var c := n.cfg()
	var ctx := {}  # caché de condiciones y protagonistas de esta elección
	for x in st["cola"]:  # (NocheMoneda las saca al responderlas o cuando esperaron demasiado: aquí no se cambia el estado)
		if int(x["s"]) > sem:
			continue
		var e := n.escena(String(x["esc"]))
		var pj := quien(m, n, st, String(e.get("quien", "")), sem, ctx) if not e.is_empty() else ""
		if pj != "":
			return {"sem": sem, "esc": String(e["id"]), "pj": pj}
	var h := Huella.fnv32("%d:%d:noche" % [m.estado.semilla, sem])
	var comp := n.compiladas()
	var urg: Array = []
	var prio_max := 0
	for e in comp["urgentes"]:
		var p := int(e["prio"])
		if p < prio_max:
			break  # ordenadas de mayor a menor prioridad
		var pj := _candidata(m, n, st, e, sem, ctx)
		if pj != "":
			prio_max = p
			urg.append([e["id"], pj])
	if not urg.is_empty():
		return _una(urg, h, sem)
	var rot: Array = c["rotacion"]
	var g := String(rot[int(st["n"]) % rot.size()])
	var lista := _del_grupo(m, n, st, comp["grupos"].get(g, []), sem, ctx)
	if lista.is_empty():
		for otro in comp["grupos"]:
			if String(otro) != g:
				lista.append_array(_del_grupo(m, n, st, comp["grupos"][otro], sem, ctx))
	return _una(lista, h, sem) if not lista.is_empty() else {}


static func _una(lista: Array, h: int, sem: int) -> Dictionary:
	var x: Array = lista[h % lista.size()]
	return {"sem": sem, "esc": String(x[0]), "pj": String(x[1])}


static func _del_grupo(m: MotorTurno, n: NocheMoneda, st: Dictionary, escenas: Array, sem: int, ctx: Dictionary) -> Array:
	var res: Array = []
	for e in escenas:
		var pj := _candidata(m, n, st, e, sem, ctx)
		if pj != "":
			res.append([e["id"], pj])
	return res


static func _candidata(m: MotorTurno, n: NocheMoneda, st: Dictionary, e: Dictionary, sem: int, ctx: Dictionary) -> String:
	## Protagonista de la escena compilada `e` si hoy puede ofrecerse ("" si ya se vio, falta una condición o no hay protagonista).
	var v: Variant = (st["vistas"] as Dictionary).get(e["id"])
	if v != null and (not bool(e["repite"]) or sem - int(v) < int(n.cfg()["repetir_tras"])):
		return ""
	for cond in e["si"]:
		if not _cumple(m, n, st, cond, sem, ctx):
			return ""
	return quien(m, n, st, e["quien"], sem, ctx)


static func todas(c: Dictionary) -> Array:
	## Las escenas de leyes.json: las de toda partida y, después, las que solo piden una familia que llegó de la Carrera (NocheFamilia).
	return (c.get("escenas", []) as Array) + (c.get("escenas_carrera", []) as Array)


static func compilar(c: Dictionary) -> Dictionary:
	## Las escenas listas para elegir: {urgentes: [...] de mayor a menor prioridad, grupos: {grupo: [...]}} (sin las que solo llegan
	## en cola). Cada una: {id, quien, si, prio, repite}. Se arma una vez por motor (NocheMoneda.compiladas).
	var urg: Array = []
	var grupos := {}
	for e in todas(c):
		if bool(e.get("cola", false)):
			continue
		var si: Array[String] = []
		for s in e.get("si", []):
			si.append(String(s))
		var x := {"id": String(e["id"]), "quien": String(e["quien"]), "si": si, "prio": int(e.get("prioridad", 0)), "repite": bool(e.get("repite", false))}
		if int(x["prio"]) > 0:
			urg.append(x)
		else:
			var g := grupo(String(x["quien"]))
			if not grupos.has(g):
				grupos[g] = []
			grupos[g].append(x)
	urg.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return int(a["prio"]) > int(b["prio"]))
	return {"urgentes": urg, "grupos": grupos}


static func grupo(q: String) -> String:
	## «familia», «asesor» o «ministro» según el protagonista de la escena.
	if q == "asesor":
		return "asesor"
	return "ministro" if q.begins_with("min:") else "familia"


static func _cumple(m: MotorTurno, n: NocheMoneda, st: Dictionary, cond: String, sem: int, ctx: Dictionary) -> bool:
	var v: Variant = ctx.get(cond)
	if v != null:
		return v
	var c := n.cfg()
	var u: Dictionary = c["umbrales"]
	var e := m.estado
	var w := e.turno_actual
	var r := false
	match cond:
		"aprob_baja":
			r = e.ind("aprobacion") < EquilibrioAprobacion.umbral(m.catalogo_leyes, u["aprob_baja_rel"])
		"caja_roja":
			r = e.ind("fiscal") < float(m.catalogo_leyes["dinamica"]["fiscal_critico"])
		"caja_buena":
			r = e.ind("fiscal") >= float(u["caja_buena"])
		"dificil":
			r = e.semanas_en_crisis > 0 or _cumple(m, n, st, "aprob_baja", sem, ctx) or _cumple(m, n, st, "caja_roja", sem, ctx)
		"crisis_gab":
			r = not m.mod.crisis_gab.crisis().is_empty()
		"choque_reciente":
			r = sem - int(m.mod.choques.estado()["ult"]) <= int(u["recuerdo_semanas"])
		"rival":
			r = m.mod.nemesis.activo()
		"facciones":
			r = m.mod.facc.activo() and not m.mod.facc.estado().is_empty()
		"choques":
			r = not m.mod.choques.cfg().is_empty() and e.gabinete.size() >= 2
		"foco":
			r = m.mod.foco.activo()
		"hay_filtrador":  # alguien del gabinete filtra (aunque haya tenido su noche hace poco)
			var todos: Dictionary = e.extra.get("personajes", _NADA)
			for id in e.gabinete:
				if String(todos.get(id, _NADA).get("rasgo", "")) == "filtrador":
					r = true
					break
		"inicio":
			r = w <= int(u["inicio_semanas"])
		"medio":
			r = w >= int(u["medio_semanas"])
		"final":
			r = m.turnos_mandato() - w <= int(u["final_restan"])
		"aniversario":
			r = w >= int(u["semanas_anio"]) and w % int(u["semanas_anio"]) < int(c["cada_semanas"])
		"desvelo_alto":
			r = float(st["desv"]) >= float(c["desvelo"]["alto"])
		"asesor_ok":
			r = int(st["fuera"]) == 0 and float(st["conf"]) > float(c["asesor"]["bajo"])
		"asesor_bajo":
			r = int(st["fuera"]) == 0 and float(st["conf"]) <= float(c["asesor"]["bajo"])
		"lejos":
			r = quien(m, n, st, "familia_lejos", sem, ctx) != ""
		"cerca":
			r = quien(m, n, st, "familia_cerca", sem, ctx) != ""
		_:
			if cond.begins_with("marca:"):
				r = (st["mar"] as Dictionary).has(cond.trim_prefix("marca:"))
			else:
				r = NocheFamilia.cumple(m, cond, sem, c)
	ctx[cond] = r
	return r


static func quien(m: MotorTurno, n: NocheMoneda, st: Dictionary, q: String, sem: int, ctx: Dictionary) -> String:
	## Protagonista de una escena: un rol de la familia, «asesor» o el id del ministro que calza con `q` ("" si nadie). Los ministros con
	## una noche hace menos de `ministro_espera` semanas no vuelven todavía.
	match q:
		"pareja", "hijo", "madre", "amistad":
			return q if (st["fam"] as Dictionary).has(q) else ""
		"asesor":
			return "asesor" if int(st["fuera"]) == 0 else ""
		"familia_lejos", "familia_cerca":
			var c := n.cfg()
			var lejos := q == "familia_lejos"
			var mejor := INF if lejos else -INF
			var r := ""
			for rol in NocheFamilia.roles(m):
				if (lejos and rol == "amistad") or not NocheFamilia.en_publico(m, rol, sem, c):
					continue  # la revista habla de tu familia, y una niña o un niño chico no da la cara
				var x := float(st["fam"].get(rol, 0.0))
				if (lejos and x < mejor) or (not lejos and x > mejor):
					mejor = x
					r = rol
			if (lejos and mejor > float(c["familia"]["lejos"])) or (not lejos and mejor < float(c["familia"]["cerca"])):
				return ""
			return r
	if not q.begins_with("min:"):
		return ""
	var mins: Variant = ctx.get("_min")
	if mins == null:
		mins = _pase_ministros(m, n, st, sem)
		ctx["_min"] = mins
	return String((mins as Dictionary).get(q.substr(4), ""))


static func _pase_ministros(m: MotorTurno, n: NocheMoneda, st: Dictionary, sem: int) -> Dictionary:
	## Una pasada por el gabinete: para cada situación («dudoso», «ambicioso», «leal», un rasgo, «molesto», lo que recuerda de hace
	## poco…), el ministro que más calza. Solo los que ya tienen ficha viva (ProfundidadPersonajes); los que tuvieron una noche hace menos
	## de `ministro_espera` semanas no cuentan.
	var u: Dictionary = n.cfg()["umbrales"]
	var ultpj: Dictionary = st["ultpj"]
	var pausa := int(u["ministro_espera"])
	var dudoso := float(u["dudoso_lealtad"])
	var ambicioso := float(u["ambicioso"])
	var leal_min := float(u["leal"])
	var recuerdo := int(u["recuerdo_semanas"])
	var nuevo := int(u["nuevo_semanas"])
	var lejos := maxi(recuerdo, nuevo)
	var todos: Dictionary = m.estado.extra.get("personajes", _NADA)
	var res := {}
	var val := {}
	for id in m.estado.gabinete:
		if sem - int(ultpj.get(id, -1000)) < pausa:
			continue
		var p: Dictionary = todos.get(id, _NADA)
		if p.is_empty():
			continue
		var le := float(p["lealtad"])
		var ras := String(p["rasgo"])
		if le <= dudoso:
			_mejor(res, val, "dudoso", id, -le)
		if float(p["ambicion"]) >= ambicioso:
			_mejor(res, val, "ambicioso", id, float(p["ambicion"]))
		if le >= leal_min:
			_mejor(res, val, "leal", id, le)
		if ras == "filtrador" or ras == "tecnico" or ras == "conciliador" or ras == "polemico":
			_mejor(res, val, ras, id, -le)
		if String(p["animo"]) == "molesto":
			_mejor(res, val, "molesto", id, -float(p["relacion"]))
		var mem: Array = p["memoria"]
		for i in range(mem.size() - 1, -1, -1):  # lo que recuerda de hace poco, de lo más nuevo hacia atrás (la memoria va en orden)
			var x: Dictionary = mem[i]
			var hace := sem - int(x["semana"])
			if hace > lejos:
				break
			var t: Variant = _MEMORIA.get(x["tipo"])
			if t != null and hace <= (nuevo if t == "nuevo" else recuerdo):
				_mejor(res, val, t, id, float(x["semana"]))
	for slot in ["hacienda", "interior"]:
		var id := m.gabinete.de_ministerio("min_" + slot)
		if id != "" and sem - int(ultpj.get(id, -1000)) >= pausa:
			res[slot] = id
	return res


static func _mejor(res: Dictionary, val: Dictionary, k: String, id: String, x: float) -> void:
	var v: Variant = val.get(k)
	if v == null or x > float(v):
		val[k] = x
		res[k] = id
