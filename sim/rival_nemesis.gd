class_name RivalNemesis
extends RefCounted
## Rival de oposición con nombre (dueño, 16-dic-2026, «Súmalas todas»: «Rival de oposición con nombre: un líder que reacciona a tus
## decisiones y crece si te equivocas»). Es un personaje FICTICIO del elenco ampliado (leyes.json › rival_nemesis › id; por omisión
## Guillermo Echeverría Lasa, presidente del principal partido de oposición), potenciado: tiene una fuerza (0 a 100) que se ve en una barra.
## Cada semana de gobierno lee lo nuevo del registro: tus errores lo hacen crecer (escándalos, leyes rechazadas, crisis mal manejadas,
## choques del gabinete sin respuesta, renuncias, rupturas de la coalición, debates perdidos con él, semanas de gira fuera de Santiago y,
## cada aniversario del gobierno, las promesas que siguen sin cumplirse) y tus aciertos lo achican (leyes aprobadas, obras inauguradas,
## crisis bien manejadas, promesas cumplidas, debates ganados). La aprobación baja lo alimenta y la alta lo desgasta, de a poco, y sin
## noticias vuelve despacio a su base (`reversion`).
## Reacciona: el hecho más pesado de la semana deja una reacción (declaración en la prensa y publicación en el muro; textos en
## data/lineas_personajes.json › nemesis). Es tu rival en la próxima elección: en la campaña que sigue a tu gobierno te enfrenta en el
## debate y su fuerza mueve tu voto (leyes.json › rival_nemesis › eleccion). Estado: estado.extra["rival_nemesis"] = {f, ciclo, cur,
## cumpl, serie, causas, reac, n_reac}. Sin azar ni entradas: todo sale del registro de acciones.

const CLAVE := "rival_nemesis"
const NIVELES := ["debil", "en_pie", "fuerte", "amenaza"]
const _NADA := {}
const TIPOS_LEIDOS := ["escandalo_ministro", "escandalo_partido", "adp_escandalo", "votacion", "sala_crisis", "choque_sin_respuesta", "renuncia",
		"coalicion_ruptura", "gira", "obra_terminada", "debate", "faccion", "banco_central", "tabla", "foco"]  # tipos del registro que lee el rival, en este orden

var _ref: WeakRef


const _NINGUNO: Array = []
static var _LEE := _conjunto(TIPOS_LEIDOS)


static func _conjunto(l: Array) -> Dictionary:
	var d := {}
	for x in l:
		d[x] = true
	return d


func _init(p_motor: MotorTurno) -> void:
	_ref = weakref(p_motor)


func cfg() -> Dictionary:
	## Sección leyes.json › rival_nemesis ({} si no existe: el módulo queda apagado).
	return (_ref.get_ref() as MotorTurno).catalogo_leyes.get("rival_nemesis", _NADA)


func estado() -> Dictionary:
	## Estado del módulo (solo lectura; {} antes de la primera semana de gobierno).
	return (_ref.get_ref() as MotorTurno).estado.extra.get(CLAVE, _NADA)


func activo() -> bool:
	## ¿El rival existe en esta partida? (sección activa y ya pasó una semana de gobierno).
	return bool(cfg().get("activo", false)) and not estado().is_empty()


func id() -> String:
	## Id del personaje del elenco ampliado que hace de rival.
	return String(cfg().get("id", ""))


func ficha() -> Dictionary:
	## {id, nombre, rol} del rival.
	var p: Dictionary = (_ref.get_ref() as MotorTurno).mod.agendas.personaje(id())
	return {"id": id(), "nombre": String(p.get("nombre", id())), "rol": String(p.get("rol", ""))}


func fuerza() -> float:
	## Fuerza del rival (0 a 100).
	return float(estado().get("f", cfg().get("inicial", 0.0)))


func nivel() -> String:
	## «debil», «en_pie», «fuerte» o «amenaza» según los umbrales de leyes.json › rival_nemesis › niveles.
	var u: Array = cfg()["niveles"]
	var f := fuerza()
	var k := 0
	for i in range(u.size()):
		if f >= float(u[i]):
			k = i
	return NIVELES[clampi(k, 0, NIVELES.size() - 1)]


func visible() -> bool:
	## ¿Se muestra? En gobierno, y en la campaña que sigue a tu gobierno (es tu rival en esa elección).
	var e := (_ref.get_ref() as MotorTurno).estado
	return activo() and ((e.etapa == "gobierno" and int(estado()["ciclo"]) == e.ciclo) or rival_eleccion() != "")


func rival_eleccion() -> String:
	## Id del rival si te enfrenta en la elección en curso (la campaña que sigue a tu gobierno); "" si no.
	var e := (_ref.get_ref() as MotorTurno).estado
	if not activo() or e.etapa != "campana" or int(estado()["ciclo"]) != e.ciclo - 1:
		return ""
	return id()


func efecto_eleccion() -> float:
	## Puntos de voto que te suma (+) o resta (−) el rival en la elección en curso: su fuerza frente a la neutra, con tope.
	if rival_eleccion() == "":
		return 0.0
	var el: Dictionary = cfg()["eleccion"]
	return clampf(-float(el["por_punto"]) * (fuerza() - float(el["neutra"])), -float(el["tope"]), float(el["tope"]))


func serie() -> Array:
	## Fuerza al final de cada una de las últimas semanas (la más reciente al final).
	return estado().get("serie", [])


func causas() -> Array:
	## Lo último que lo movió: [{sem, clave, delta, ref}], lo más reciente al final.
	return estado().get("causas", [])


func reaccion() -> Dictionary:
	## Su última reacción: {sem, clave, delta, ref, n} o {}.
	var r: Array = estado().get("reac", [])
	return r[-1] if not r.is_empty() else {}


# ---------------------------------------------------------------- semana
func amanecer() -> void:
	## Cada semana de gobierno: lee lo nuevo del registro, ajusta la fuerza y deja una reacción si hubo algo pesado.
	var _m: MotorTurno = _ref.get_ref()
	var c := cfg()
	var e := _m.estado
	if not bool(c.get("activo", false)) or e.etapa != "gobierno" or e.turno_actual < int(c["semana_minima"]):
		return
	if _m.mod.agendas.personaje(String(c.get("id", ""))).is_empty():
		return  # sin el elenco ampliado cargado no hay rival con nombre
	if not e.extra.has(CLAVE):
		e.extra[CLAVE] = {"f": float(c["inicial"]), "ciclo": e.ciclo, "cur": 0, "cumpl": 0, "serie": [], "causas": [], "reac": [], "n_reac": 0}
	var st: Dictionary = e.extra[CLAVE]
	if int(st["ciclo"]) != e.ciclo:  # gobierno nuevo: parte cerca de su base, con algo de lo que traía
		st["f"] = float(c["inicial"]) + float(c["arrastre"]) * (float(st["f"]) - float(c["inicial"]))
		st["ciclo"] = e.ciclo
		st["cumpl"] = 0
		st["serie"] = []
	var hits := _leer(_m, st, c)
	var sem := e.dias_carrera / e.dias_por_turno + e.turno_actual  # = semana_abs()
	var total := 0.0
	var mayor: Dictionary = _NADA
	var peso := 0.0  # |delta| de `mayor`
	if not hits.is_empty():
		var causas: Array = st["causas"]
		for h: Dictionary in hits:
			var dh := float(h["delta"])
			total += dh
			if mayor.is_empty() or absf(dh) > peso:
				mayor = h
				peso = absf(dh)
			h["sem"] = sem
			causas.append(h)
		_recortar(causas, int(c["historial"]))
	var f := float(st["f"])
	var ini := float(c["inicial"])
	var tope := float(c["tope_semana"])
	total = clampf(total, -tope, tope) + _por_aprobacion(e.ind("aprobacion"), c["aprobacion"], EquilibrioAprobacion.nivel(_m.catalogo_leyes)) + (ini - f) * float(c["reversion"])
	f = clampf(f + total, float(c["min"]), float(c["max"]))
	st["f"] = f
	var serie: Array = st["serie"]
	serie.append(snappedf(f, 0.01))
	_recortar(serie, int(c["serie_semanas"]))
	if not mayor.is_empty() and peso >= float(c["reaccion_min"]):
		st["n_reac"] = int(st["n_reac"]) + 1
		(st["reac"] as Array).append({"sem": sem, "clave": mayor["clave"], "delta": mayor["delta"], "ref": mayor["ref"], "n": st["n_reac"]})
		_recortar(st["reac"], int(c["historial"]))
		e.registrar_accion("rival_reaccion", HechosPrensa.con_prensa(e, {"rival": id(), "clave": mayor["clave"], "fuerza": snappedf(float(st["f"]), 0.1)},
			"rival_ataca" if float(mayor["delta"]) > 0.0 else "rival_retrocede", String(ficha()["nombre"])), true)  # la prensa lo publica (HechosPrensa)


static func _recortar(lista: Array, n: int) -> void:
	while lista.size() > n:
		lista.remove_at(0)


static func _por_aprobacion(ap: float, a: Dictionary, eq: float) -> float:
	## Deriva semanal por tu aprobación: crece bajo `rel_bajo` y se desgasta sobre `rel_alto` (puntos sobre el equilibrio `eq`).
	var bajo := eq + float(a["rel_bajo"])
	var alto := eq + float(a["rel_alto"])
	if ap < bajo:
		return float(a["por_punto_bajo"]) * (bajo - ap)
	if ap > alto:
		return -float(a["por_punto_alto"]) * (ap - alto)
	return 0.0


func _leer(_m: MotorTurno, st: Dictionary, c: Dictionary) -> Array:
	## Hechos nuevos del registro desde la lectura anterior: [{clave, delta, ref}] (solo los de esta etapa de gobierno).
	var w: Dictionary = c["pesos"]
	var res: Array = []
	var reg := _m.estado.registro_acciones
	var desde := int(st["cur"])
	if desde > reg.size():
		desde = 0
	st["cur"] = reg.size()
	var ix := _m.mod.reg_idx.al_dia(reg)
	var hay := {}  # tipos leídos con algo nuevo (una pasada por lo nuevo en vez de consultar los 15 tipos en el índice)
	for i in range(desde, reg.size()):
		var tr: String = reg[i]["tipo"]
		if _LEE.has(tr):
			hay[tr] = true
	for tipo in TIPOS_LEIDOS if not hay.is_empty() else _NINGUNO:
		if not hay.has(tipo):
			continue  # nada nuevo de este tipo (lo común)
		var pos: Array = ix.de(tipo)
		for k in range(IndiceRegistro.desde_pos(pos, desde), pos.size()):
			var a: Dictionary = reg[pos[k]]
			if a["etapa"] != "gobierno":
				continue
			var h := _hecho(_m, tipo, a["detalle"])
			if not h.is_empty() and w.has(h["clave"]):
				h["delta"] = float(w[h["clave"]])
				res.append(h)
	var pend := _pendientes(_m)
	var cumpl := _m.estado.promesas_campana.size() - pend
	for i in range(cumpl - int(st["cumpl"])):
		res.append({"clave": "promesa_cumplida", "delta": float(w["promesa_cumplida"]), "ref": ""})
	st["cumpl"] = cumpl
	var turno := _m.estado.turno_actual
	if turno > 1 and (turno - 1) % int(c["aniversario_semanas"]) == 0:
		var atras := mini(pend, int(c["tope_promesas"]))
		if atras > 0:
			res.append({"clave": "promesas_atrasadas", "delta": float(w["promesa_atrasada"]) * float(atras), "ref": str(atras)})
	return res


var _pc_de: Array[Dictionary] = []  # caché de promesas pendientes (no es estado): se rehace si cambia la lista, su largo o lo marcado (la última distingue una lista vaciada y vuelta a llenar)
var _pc_n := -1
var _pc_marc := -1
var _pc_pend := 0
var _pc_ult: Dictionary = {}


func _pendientes(_m: MotorTurno) -> int:
	## = promesas_pendientes().size(), recontado solo si la lista se reemplazó, creció o MotorEfectos marcó alguna cumplida.
	var pr := _m.estado.promesas_campana
	if not is_same(pr, _pc_de) or pr.size() != _pc_n or _m.fx.marcadas != _pc_marc or (_pc_n > 0 and not is_same(pr[_pc_n - 1], _pc_ult)):
		_pc_de = pr
		_pc_n = pr.size()
		_pc_ult = pr[_pc_n - 1] if _pc_n > 0 else {}
		_pc_marc = _m.fx.marcadas
		_pc_pend = 0
		for p in pr:
			if not bool(p.get("cumplida", false)):
				_pc_pend += 1
	return _pc_pend


func _hecho(_m: MotorTurno, tipo: String, d: Dictionary) -> Dictionary:
	## Traduce una acción del registro a un hecho para el rival ({} si no le importa).
	match tipo:
		"escandalo_ministro":
			return {"clave": "escandalo", "ref": String(_m.mod.profundidad.ficha(String(d.get("ministro", ""))).get("nombre", ""))}
		"escandalo_partido", "adp_escandalo":
			return {"clave": "escandalo", "ref": ""}
		"votacion":
			var t := String(_m._cartas_por_id.get(String(d.get("carta", "")), _NADA).get("titulo", ""))
			return {"clave": "ley_aprobada" if bool(d.get("aprobada", false)) else "ley_rechazada", "ref": t}
		"sala_crisis":
			if String(d.get("fase", "")) != "cierre":
				return {}
			var b: Dictionary = _m.mod.sala.cfg()["balance"]
			var pts := float(d.get("pts", 0.0))
			var nom := String(_m.mod.sala.tipo(String(d.get("tipo", ""))).get("nombre", ""))
			if pts >= float(b["bueno"]):
				return {"clave": "crisis_bien", "ref": nom}
			return {"clave": "crisis_mal", "ref": nom} if pts <= float(b["malo"]) or bool(d.get("auto", false)) else {}
		"choque_sin_respuesta":
			return {"clave": "choque", "ref": ""}
		"renuncia":
			return {"clave": "renuncia", "ref": String(_m.mod.profundidad.ficha(String(d.get("ministro", ""))).get("nombre", ""))}
		"coalicion_ruptura":
			return {"clave": "ruptura", "ref": ""}
		"gira":
			return {"clave": "gira", "ref": ""} if String(d.get("fase", "")) == "semana" else {}
		"obra_terminada":
			return {"clave": "obra", "ref": String(d.get("nombre", ""))}
		"faccion":  # r16: una facción de tu partido rompe
			return {"clave": "quiebre", "ref": String(d.get("ref", ""))} if String(d.get("fase", "")) == "quiebre" else {}
		"banco_central":  # r16: presión pública al Banco Central o ancla fiscal rota
			var fase := String(d.get("fase", ""))
			return {"clave": "presion_bc" if fase == "presion" else "ancla_rota", "ref": ""} if fase == "presion" or fase == "ancla_rota" else {}
		"tabla":  # r17: un proyecto que se archivó en una comisión
			return {"clave": "ley_archivada", "ref": String(_m._cartas_por_id.get(String(d.get("carta", "")), _NADA).get("titulo", ""))} if String(d.get("accion", "")) == "archivo" else {}
		"foco":  # r17: el foco de la semana en lo que más preocupa (o el descuido de ese tema)
			var ac := String(d.get("accion", ""))
			if ac == "descuido":
				return {"clave": "tema_descuidado", "ref": TextosPrensa.tema_original(String(d.get("tema", ""))).to_lower()}
			return {"clave": "tema_atendido", "ref": TextosPrensa.tema_original(String(d.get("tema", ""))).to_lower()} if ac == "elegir" and bool(d.get("acierto", false)) else {}
		"debate":
			if String(d.get("rival", "")) != id():
				return {}
			var r := String(d.get("resultado", ""))
			if r == "ganado":
				return {"clave": "debate_ganado", "ref": ""}
			return {"clave": "debate_perdido", "ref": ""} if r == "perdido" or r == "silla_vacia" else {}
	return {}
