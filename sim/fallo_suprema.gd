class_name FalloSuprema
extends RefCounted
## «{candidato} votó contra ti» con algo real que detener (registro de la semana 29-dic-2026, punto 14: «la Corte Suprema dice que
## detuvo tu decreto, y no detiene nada»; diseño de instituciones §5: la Corte que nombraste mueve la probabilidad de que un recurso
## detenga una obra o un decreto). Cuando vence el fallo programado al nombrar a un ministro de la Suprema (NombramientosSenado.nombrar,
## con la probabilidad de su perfil en leyes.json › instituciones › quina › eventos › tu_juez_falla_en_contra › prob_perfil), el recurso
## cae sobre lo más reciente que hiciste sin pasar por el Congreso, dentro de `ventana_semanas` de este gobierno: el último decreto que
## rigió mientras el fallo esperaba (desde que nombraste a ese ministro) o la última obra en construcción que no esté ya detenida.
## Repaso 29-dic: al dictar un decreto con un fallo en espera, `medir` guarda lo que de verdad cambió (con la escala con que se jugó y en
## la región donde cayó: Nombramientos.st()["rigen"]); el fallo devuelve `revierte` de lo que ganaste (solo los cambios a favor: revertir
## no regala lo que el decreto costó), en la misma región, y cancela sus efectos a futuro. Una obra se detiene de verdad: obra["pausa"]
## (semanas sin avanzar, como un imprevisto; MotorObras.avanzar) y obra["pausa_por"] = "suprema" mientras dure, para que la vista diga quién la detuvo. Si no hay nada, no hay fallo: se vuelve a mirar cada semana y, pasadas
## `espera_semanas`, se descarta. Decreto: carta sin ley, propuesta ni obra, fuera de `categorias_fuera` (política y oposición: cadenas,
## giras, mesas, cumbres), de `modos_fuera` (inauguraciones) y de `no_decretos` (campañas, ferias, mesas, cabildos, estudios). Sin RNG.

const _NADA := {}
const _VACIA: Array = []
const TIPO := "tu_juez_falla_en_contra"
const MAX_REGISTRO := 24


static func _cfg(m: MotorTurno) -> Dictionary:
	return m.catalogo_leyes["instituciones"]["quina"]["eventos"][TIPO].get("detiene", _NADA)


static func es_decreto(c: Dictionary, cfg: Dictionary) -> bool:
	## Carta que rige por decreto y que un tribunal puede dejar sin efecto: sin ley, propuesta ni obra, con efectos, y no es un acto
	## político, de comunicación o de convocatoria (categorias_fuera, modos_fuera según meta.modo, no_decretos).
	return c["requisitos"].get("ley") == null and c.get("abre_propuesta_comite") == null and c.get("obra") == null and not (c["efectos"] as Array).is_empty() \
		and not (cfg.get("categorias_fuera", _VACIA) as Array).has(String(c.get("categoria", ""))) and not (cfg.get("no_decretos", _VACIA) as Array).has(String(c["id"])) \
		and not (cfg.get("modos_fuera", _VACIA) as Array).has(String(c.get("meta", _NADA).get("modo", "")))


static func medir(m: MotorTurno, carta: Dictionary, region: String, ejecutar: Callable) -> void:
	## MotorCartas, al dictar una carta sin ley ni propuesta: la ejecuta y, si es un decreto y hay un fallo de la Suprema en espera, guarda
	## lo que de verdad cambió en aprobación (nacional o de su región), caja, capital y cohesión. Sin fallo en espera solo la ejecuta.
	var nom := m.mod.nom
	var cfg := _cfg(m)
	if cfg.is_empty() or not nom.activo() or not (nom.leer().get("prog", _VACIA) as Array).any(func(p: Dictionary) -> bool: return String(p["tipo"]) == TIPO) \
			or not es_decreto(carta, cfg):
		ejecutar.call()
		return
	var e := m.estado
	var antes := {}
	for k in cfg["revierte_ind"]:
		antes[k] = e.ind(String(k))
	var reg0 := m.regiones.aprobaciones(e)
	ejecutar.call()
	var ef: Array = []
	for k in cfg["revierte_ind"]:
		if String(k) == "aprobacion" and _regional(carta, region):
			ef.append(_en_region(m, reg0, region))
		elif absf(e.ind(String(k)) - float(antes[k])) > 0.0:
			ef.append({"ind": String(k), "delta": snappedf(e.ind(String(k)) - float(antes[k]), 0.0001)})
			if String(k) == "aprobacion":
				ef[-1]["alcance"] = "nacional"
	var r: Array = nom.st().get_or_add("rigen", [])
	r.append({"carta": String(carta["id"]), "t": e.turno_actual, "d": e.dia_actual, "s": m.eventos.semana_abs(), "c": e.ciclo, "ef": ef})
	while r.size() > MAX_REGISTRO:
		r.remove_at(0)


static func _regional(carta: Dictionary, region: String) -> bool:
	## ¿La aprobación de la carta cae en una región? (MotorEfectos.aplicar_efecto: «regional», o sin alcance con región elegida).
	for x in carta["efectos"]:
		if String(x["ind"]) == "aprobacion" and x.get("alcance") != "nacional" and (x.get("alcance") == "regional" or region != ""):
			return true
	return false


static func _en_region(m: MotorTurno, reg0: PackedFloat64Array, region: String) -> Dictionary:
	## Cuánto cambió la aprobación de la región donde cayó la carta: la elegida o, sin región, la que más cambió (la de mayor potencial).
	var reg1 := m.regiones.aprobaciones(m.estado)
	var i := -1
	for j in reg1.size():
		var id := String(m.regiones.catalogo[j]["id"])
		if id == region or (region == "" and (i < 0 or absf(reg1[j] - reg0[j]) > absf(reg1[i] - reg0[i]))):
			i = j
	return {"ind": "aprobacion", "delta": snappedf(reg1[i] - reg0[i], 0.0001) if i >= 0 else 0.0, "alcance": "regional",
		"region": String(m.regiones.catalogo[i]["id"]) if i >= 0 else region}


static func objetivo(m: MotorTurno, nom: Nombramientos, cfg: Dictionary) -> Dictionary:
	## Lo que el fallo detendría hoy: {tipo: «decreto» u «obra», carta, nombre, obra (id), region, rec (lo medido)} o {} si nada.
	var e := m.estado
	var reg := e.registro_acciones
	var desde := e.turno_actual - int(cfg["ventana_semanas"])
	var rigen: Array = nom.leer().get("rigen", _VACIA)
	var hechos: Array = nom.leer().get("detenidos", _VACIA)
	for i in range(reg.size() - 1, -1, -1):
		var a: Dictionary = reg[i]
		if String(a["etapa"]) != "gobierno" or int(a["turno"]) < desde:
			break
		var t := String(a["tipo"])
		if t == "carta":
			var cid := String(a["detalle"]["id"])
			for rec in rigen:  # solo un decreto que de verdad rigió (no el que la Contraloría representó ni el de una delegación anulada)
				if String(rec["carta"]) == cid and int(rec["t"]) == int(a["turno"]) and int(rec["d"]) == int(a["dia"]) and int(rec["c"]) == e.ciclo and not rec.has("det"):
					return {"tipo": "decreto", "carta": cid, "nombre": String(m._cartas_por_id[cid].get("titulo", cid)), "region": String(a["detalle"].get("region", "")), "rec": rec}
		if t == "obra_iniciada":
			var oid := String(a["detalle"]["obra"])
			if hechos.has("%d:%s" % [e.ciclo, oid]):
				continue
			for o in e.obras_en_curso:
				if String(o["id"]) == oid and int(o.get("pausa", 0)) <= 0:  # una obra ya detenida (por un imprevisto) no se vuelve a detener
					return {"tipo": "obra", "carta": String(o["carta_id"]), "obra": oid, "nombre": String(o["nombre"]), "region": String(o.get("region", ""))}
	return _NADA


static func detener(m: MotorTurno, nom: Nombramientos, obj: Dictionary, cfg: Dictionary) -> Array:
	## Aplica el fallo: el decreto deja de regir (devuelve parte de lo que ganaste, sin sus efectos a futuro) o la obra se detiene.
	## Devuelve los efectos [{ind, delta}] para la hoja.
	var e := m.estado
	var ef: Array = []
	if String(obj["tipo"]) == "obra":
		(nom.st().get_or_add("detenidos", []) as Array).append("%d:%s" % [e.ciclo, String(obj["obra"])])  # por gobierno
		for o in e.obras_en_curso:
			if String(o["id"]) == String(obj["obra"]):
				o["pausa"] = int(o.get("pausa", 0)) + ceili(float(cfg["obra_dias"]) / float(e.dias_por_turno))
				o["pausa_por"] = "suprema"  # la vista dice que la detuvo la Corte Suprema, no un imprevisto; se borra al terminar la pausa
	else:
		obj["rec"]["det"] = true
		for x in obj["rec"]["ef"]:
			if float(x["delta"]) > 0.0:  # solo lo que el decreto te dio: lo que te costó no vuelve
				var v := {"ind": String(x["ind"]), "delta": -float(x["delta"]) * float(cfg["revierte"])}
				if x.has("alcance"):
					v["alcance"] = String(x["alcance"])
				var antes := e.ind(String(v["ind"]))
				m.fx.aplicar_efecto(v, 1.0, String(x.get("region", "")))
				ef.append({"ind": v["ind"], "delta": snappedf(e.ind(String(v["ind"])) - antes, 0.01)})  # la hoja muestra el cambio nacional
		for i in range(e.pendientes.size() - 1, -1, -1):  # sus efectos a futuro ya no llegan
			var p: Dictionary = e.pendientes[i]
			if String(p.get("tipo", "")) == "efecto" and bool(p.get("carta", false)) and String(p.get("origen", "")) == String(obj["carta"]) \
					and int(p["semana"]) == int(obj["rec"]["s"]) + int(m._cartas_por_id[String(obj["carta"])].get("diferido", _NADA).get("semanas", 0)):
				e.pendientes.remove_at(i)
	e.registrar_accion("fallo_suprema", {"tipo": String(obj["tipo"]), "carta": String(obj["carta"]), "obra": String(obj.get("obra", ""))}, true)
	return ef
