class_name MotorVitrina
extends RefCounted
## Que se note la inversión en deporte, ciencia y cultura (dueño, 23-dic-2026: «la inversion de deporte, ciencias y cultura debe notarse,
## eventos de eso, campeonatos de deportes, poder ser sede con todo lo que conlleva»; docs/VITRINA.md). Cada área (deporte, ciencia, cultura)
## tiene un nivel de 0 a 100: lo suben sus cartas (campo «area» de la carta), sus obras inauguradas, las decisiones que ponen plata en sus
## eventos y el presupuesto extra a su ministerio; si no se hace nada se olvida de a poco hasta un piso. Cada carta del área deja además un
## impulso en su índice social (MotorIndices, con su rezago). Cada tanto el área rinde una temporada (campeonato, año de los laboratorios,
## temporada cultural): resultado = nivel + localía (deporte, si el país es sede) ± ruido; el tramo da aprobación y logros (medallas,
## hallazgos y patentes, estrenos), y los tramos más notorios salen como aviso breve, que no ocupa el cupo de eventos de la semana.
## Sin azar propio: el ruido sale de la semilla (Huella.fnv32). En un gobierno de época no hay temporadas ni avisos (no se inventan hechos).
## Entrada 4 (29-dic-2026): también suben el nivel las cartas y eventos de siempre que son del área (data/vitrina_areas.json, marcados al
## cargar por marcar_datos: estadios, museos, bibliotecas, leyes del deporte, la petición de cada ministerio…) y tres vías sin carta
## (otras_vias): el encargo propio del ministro del área, la Ley de Presupuestos (los puntos sobre o bajo la base de la partida que lo
## financia) y los pasos de la Hoja de ruta con campo «vitrina» (el gimnasio que abre de noche).
## Números en data/leyes.json › vitrina. Estado: estado.extra["vitrina"] = {c: ciclo, n: {área: nivel}, ini: {área: nivel al asumir},
## inv, cartas, dec, obras, logros, otros: {área: x} del gobierno en curso (otros: nivel que dejaron las otras vías), prox: {área: turno
## de la próxima temporada}, sub: {área: true}, ob: obras terminadas ya vistas, hitos: [{c, s, area, id, r}]}.

const CLAVE := "vitrina"

var _ref: WeakRef  # referencia débil: evita el ciclo RefCounted motor <-> módulo
var _cfg_c: Dictionary = {}
var _ids: Array[String] = []
var _por_ministerio: Dictionary = {}  # ministerio -> área
var _area_def: Dictionary = {}  # área -> {id, nombre, ministerio, indice, logros, desfase}


func _init(p_motor: MotorTurno) -> void:
	_ref = weakref(p_motor)


func _cfg() -> Dictionary:
	if _cfg_c.is_empty():
		_cfg_c = (_ref.get_ref() as MotorTurno).catalogo_leyes.get(CLAVE, {})
	return _cfg_c


func hay() -> bool:
	## ¿Trae la partida la sección? (datos viejos o recortados no la tienen).
	return not _cfg().is_empty()


func cartas_cuentan() -> bool:
	## ¿Suben su área las cartas que no son ley? (vitrina › cartas_cuentan, entrada 4). Una partida de la versión 23 no lo trae (DatosAntes):
	## ahí, como entonces, solo las leyes llegaban con su área a la vitrina y a los índices.
	return bool(_cfg().get("cartas_cuentan", false))


func areas() -> Array[String]:
	## Ids de las áreas, en el orden de los datos.
	if _ids.is_empty() and hay():
		for a in _cfg()["areas"]:
			_ids.append(String(a["id"]))
			_area_def[String(a["id"])] = a
			_por_ministerio[String(a["ministerio"])] = String(a["id"])
	return _ids


func area_def(id: String) -> Dictionary:
	## Datos del área ({id, nombre, ministerio, indice, logros, desfase}) o {} si no existe.
	areas()
	return _area_def.get(id, {})


func _vacio(v: float) -> Dictionary:
	var d := {}
	for a in areas():
		d[a] = v
	return d


func _st() -> Dictionary:
	## Estado de la vitrina; un gobierno nuevo (otro ciclo) reinicia lo del mandato y guarda el nivel con que parte.
	var m: MotorTurno = _ref.get_ref()
	var st: Variant = m.estado.extra.get(CLAVE)
	if not st is Dictionary:
		st = {"c": -1, "n": _vacio(float(_cfg()["nivel"]["inicial"])), "hitos": [], "ob": m.estado.obras_terminadas.size()}
		m.estado.extra[CLAVE] = st
	if int(st["c"]) != m.estado.ciclo:
		st["c"] = m.estado.ciclo
		st["ini"] = (st["n"] as Dictionary).duplicate()
		for k in ["inv", "cartas", "dec", "obras", "logros"]:
			st[k] = _vacio(0.0)
		if _cfg().has("otras_vias"):  # una partida de la versión 23 (DatosAntes, sin otras_vias) no lleva «otros»: su estado queda como entonces
			st["otros"] = _vacio(0.0)
		st["prox"] = {}
		st["sub"] = {}
	return st


func nivel(area: String) -> float:
	## Nivel del área (su inicial si la partida aún no lo mueve).
	var st: Variant = (_ref.get_ref() as MotorTurno).estado.extra.get(CLAVE)
	if st is Dictionary:
		return float((st["n"] as Dictionary).get(area, 0.0))
	return float(_cfg()["nivel"]["inicial"]) if hay() else 0.0


func tramo(x: float) -> Dictionary:
	## Tramo del nivel ({desde, id, nombre}): el último cuyo «desde» no supera x.
	var t: Dictionary = {}
	for tr in _cfg()["nivel"]["tramos"]:
		if x >= float(tr["desde"]):
			t = tr
	return t


func _subir(st: Dictionary, area: String, d: float) -> void:
	var nv: Dictionary = _cfg()["nivel"]
	st["n"][area] = clampf(float(st["n"][area]) + d, float(nv["min"]), float(nv["max"]))


func _gobierno() -> bool:
	return hay() and (_ref.get_ref() as MotorTurno).estado.etapa == "gobierno"


func carta_jugada(carta: Dictionary, escala: float) -> void:
	## Una carta del área ejecutada en el gobierno sube su nivel (por_carta × area_peso) y suma lo que costó a la caja.
	var area := String(carta.get("area", ""))
	if area == "" or not _gobierno() or not area_def(area).has("id"):
		return
	var st := _st()
	_subir(st, area, float(_cfg()["nivel"]["por_carta"]) * escala * float(carta.get("area_peso", 1.0)))  # leyes marcadas: area_peso < 1
	st["cartas"][area] = float(st["cartas"][area]) + 1.0
	st["inv"][area] = float(st["inv"][area]) + _costo(carta.get("efectos", []), escala)


static func _costo(efectos: Array, escala: float) -> float:
	var c := 0.0
	for ef in efectos:
		if String(ef["ind"]) == "fiscal" and float(ef["delta"]) < 0.0:
			c -= float(ef["delta"]) * escala
	return c


func decision(evt: Dictionary, op: Dictionary) -> void:
	## Respondiste un evento del área con una opción que pone plata: sube el nivel y cuenta como inversión.
	var area := String(evt.get("area", ""))
	if area == "" or not _gobierno() or not area_def(area).has("id"):
		return
	var c := _costo(op.get("efectos", []), 1.0)
	if c <= 0.0:
		return
	var st := _st()
	_subir(st, area, float(_cfg()["nivel"]["por_decision"]))
	st["dec"][area] = float(st["dec"][area]) + 1.0
	st["inv"][area] = float(st["inv"][area]) + c


func _via(clave: String) -> float:
	## Cifra de vitrina › otras_vias (0 si la sección no la trae: datos viejos o recortados).
	return float((_cfg().get("otras_vias", {}) as Dictionary).get(clave, 0.0))


func _otra_via(area: String, d: float) -> void:
	## Sube (o baja, d < 0) el nivel del área por una vía sin carta y lo anota en «otros» (partidas guardadas antes no lo traen).
	if d == 0.0 or not _gobierno() or not area_def(area).has("id"):
		return
	var st := _st()
	if not st.has("otros"):
		st["otros"] = _vacio(0.0)
	var antes := float(st["n"][area])
	_subir(st, area, d)
	st["otros"][area] = float(st["otros"][area]) + float(st["n"][area]) - antes


func encargo(ministerio: String, escala: float) -> void:
	## El ministro del área hizo su encargo propio (EncargosMinistros): sube como otras_vias › encargo cartas, por la escala con que rindió.
	areas()
	var area := String(_por_ministerio.get(ministerio, ""))
	if area != "" and escala > 0.0:
		_otra_via(area, float(_cfg()["nivel"]["por_carta"]) * _via("encargo") * escala)


func presupuesto(partidas: Dictionary, deltas: Dictionary) -> void:
	## Se votó la Ley de Presupuestos (EjecucionPresupuesto.aplicar_ley): cada punto sobre o bajo la base de la partida que financia al
	## ministerio del área mueve su nivel presupuesto_por_punto × la parte de ese ministerio en la partida (ministerios_peso: Ciencia es
	## una fracción pequeña de Educación; Deporte y Culturas, del Resto del Estado), hasta ± presupuesto_tope por ley.
	areas()
	var tope := _via("presupuesto_tope")
	for id in deltas:
		var mp: Dictionary = (partidas[id] as Dictionary).get("ministerios_peso", {})
		var total := 0.0
		for mi in mp:
			total += float(mp[mi])
		if total <= 0.0:
			continue
		for mi in mp:
			if _por_ministerio.has(String(mi)):
				var d := _via("presupuesto_por_punto") * float(deltas[id]) * float(mp[mi]) / total
				_otra_via(String(_por_ministerio[String(mi)]), clampf(d, -tope, tope))


func paso_ruta(paso: Dictionary) -> void:
	## Terminó un paso de la Hoja de ruta con campo «vitrina» ({área: cartas}): cada área sube como esas cartas.
	if not hay():
		return
	for a in paso.get("vitrina", {}):
		_otra_via(String(a), float(_cfg()["nivel"]["por_carta"]) * float(paso["vitrina"][a]))


func semana(ocurridos: Array = []) -> Array[Dictionary]:
	## Paso semanal de gobierno: olvido, presupuesto extra del ministerio, obras del área inauguradas y, cuando toca, la temporada de cada
	## área. Devuelve los avisos breves de la semana (temporadas notorias y el primer «ya se nota» del mandato). Unas pocas sumas.
	## Los capítulos de la sede y los eventos con fecha de las áreas que salieron esta semana gastan una ficha del cupo compartido
	## (fichas_por_pantalla, RitmoEventos), como lo urgente: ocupan el lugar de eventos opcionales de las semanas siguientes y no suman
	## pantallas al mandato (test_ritmo).
	var res: Array[Dictionary] = []
	if not _gobierno():
		return res
	var m: MotorTurno = _ref.get_ref()
	_cobrar(m, ocurridos)
	var st := _st()
	var nv: Dictionary = _cfg()["nivel"]
	var antes: Dictionary = (st["n"] as Dictionary).duplicate()
	var piso := float(nv["piso_olvido"])
	var activos: Dictionary = m.estado.presupuesto.get("activos", {})
	for a in areas():
		if float(st["n"][a]) > piso:
			st["n"][a] = maxf(piso, float(st["n"][a]) - float(nv["olvido_semanal"]))
		if activos.has(String(_area_def[a]["ministerio"])):
			_subir(st, a, float(nv["extra_ministerio_semanal"]))
	var ob := m.estado.obras_terminadas
	for i in range(int(st["ob"]), ob.size()):
		var area := String((m._cartas_por_id.get(String(ob[i].get("carta_id", "")), {}) as Dictionary).get("area", ""))
		if st["n"].has(area):
			_subir(st, area, float(nv["por_obra_inaugurada"]))
			st["obras"][area] = float(st["obras"][area]) + 1.0
	st["ob"] = ob.size()
	if m.mod.indices.epoca():
		return res  # gobierno de época: el nivel sigue, pero no se inventan campeonatos ni hallazgos
	var umbral := _umbral_subida()
	for a in areas():
		if float(antes[a]) < umbral and float(st["n"][a]) >= umbral and not (st["sub"] as Dictionary).has(a):
			st["sub"][a] = true
			if bool(_cfg()["subida"]["aviso"]):
				var tx: Dictionary = _cfg()["subida"]["textos"][a]
				res.append(_aviso("vit_sube_" + a, tx, []))
		var t := _temporada(m, st, a)
		if not t.is_empty():
			res.append(t)
	return res


func _cobrar(m: MotorTurno, ocurridos: Array) -> void:
	var n := 0
	for e in ocurridos:
		var ev: Dictionary = m.eventos._por_id.get(String(e.get("id", "")), {})
		if not e.get("menor", false) and ev.has("area") and not ev.has("area_lista"):  # los marcados por lista ya estaban en el sorteo
			n += 1
	if n > 0:
		var s := m.eventos.ritmo.st()
		s["f"] = maxf(float(m.eventos.ritmo.cfg()["fichas_piso"]), float(s["f"]) - float(n) * float(_cfg()["fichas_por_pantalla"]))


func se_nota(area: String) -> bool:
	## ¿El área está en el tramo «Se nota» o más? Los hechos con fecha real de la vitrina salen como pantalla con decisión solo así.
	return nivel(area) >= _umbral_subida()


func sin_inversion(evt: Dictionary, ocurridos: Array[Dictionary]) -> bool:
	## Hecho con fecha real de un área que no se nota (vitrina › sin_inversion): ocurre igual, pero llega como aviso breve sin efecto, que se
	## agrega a `ocurridos`, en vez de la pantalla con decisión. Devuelve si lo agregó (false: no es de esa lista o su área se nota).
	var tx: Variant = (_cfg().get("sin_inversion", {}) as Dictionary).get("textos", {}).get(String(evt.get("id", "")))
	if tx == null or se_nota(String(evt.get("area", ""))):
		return false
	var av := _aviso(String(evt["id"]) + "_sin", tx, [])
	av["hora"] = String(evt.get("hora_etiqueta", av["hora"]))
	ocurridos.append(av)
	return true


func _umbral_subida() -> float:
	## El tramo «se nota»: el tercero de la lista (olvidado, se las arregla, se nota, orgullo).
	var tr: Array = _cfg()["nivel"]["tramos"]
	return float(tr[mini(2, tr.size() - 1)]["desde"])


func _azar(m: MotorTurno, clave: String, n: int) -> int:
	return Huella.fnv32("%d:vitrina:%s:%d:%d" % [m.estado.semilla, clave, m.estado.ciclo, m.estado.turno_actual]) % (n + 1)


func _temporada(m: MotorTurno, st: Dictionary, a: String) -> Dictionary:
	var tc: Dictionary = _cfg()["temporadas"]
	var prox: Dictionary = st["prox"]
	if not prox.has(a):
		prox[a] = m.estado.turno_actual + int(tc["primera"]) + int(_area_def[a]["desfase"]) + _azar(m, a + ":p", int(tc["azar"]))
	if m.estado.turno_actual < int(prox[a]):
		return {}
	prox[a] = m.estado.turno_actual + int(tc["cada_semanas"]) + _azar(m, a + ":c", int(tc["azar"]))
	var ruido := float(tc["ruido"])
	var r := float(st["n"][a]) + (float(_azar(m, a + ":r", 10000)) / 10000.0 * 2.0 - 1.0) * ruido
	if a == "deporte" and es_sede():
		r += float(tc["localia"])
	var t: Dictionary = {}
	for x in tc["tramos"][a]:
		if r >= float(x["desde"]):
			t = x
			break
	if t.is_empty():
		return {}
	st["logros"][a] = float(st["logros"][a]) + float(t["logros"])
	var hitos: Array = st["hitos"]
	hitos.append({"c": m.estado.ciclo, "s": m.estado.turno_actual, "area": a, "id": String(t["id"]), "r": roundi(r)})
	while hitos.size() > int(_cfg()["max_hitos"]):
		hitos.pop_front()
	var efs := [{"ind": "aprobacion", "delta": float(t["aprobacion"])}]
	for ef in efs:
		m.fx.aplicar_efecto(ef, 1.0, "")
	return _aviso("vit_%s_%s" % [a, String(t["id"])], t, efs) if bool(t["aviso"]) else {}


func anotar_hito(h: Dictionary) -> void:
	## Agrega un hito del mandato (lo usa la sede de juegos) respetando el máximo guardado.
	var hitos: Array = _st()["hitos"]
	hitos.append(h)
	while hitos.size() > int(_cfg()["max_hitos"]):
		hitos.pop_front()


func es_sede() -> bool:
	## ¿Está el país organizando unos juegos? (ganó la sede hace menos de localia_semanas, en este gobierno; por la cadena del ministro o
	## por la candidatura del jugador, sim/sede_juegos.gd).
	var m: MotorTurno = _ref.get_ref()
	var tc: Dictionary = _cfg()["temporadas"]
	var ahora := m.eventos.semana_abs()
	for id in [String(tc["sede"]), String(_cfg().get("sede", {}).get("gana", ""))]:
		if id == "" or not m.estado.eventos_ocurridos.has(id):
			continue
		var s := int(m.estado.eventos_ocurridos[id])
		if ahora - s <= int(tc["localia_semanas"]) and s >= ahora - m.estado.turno_actual:
			return true
	return false


func _aviso(id: String, tx: Dictionary, efs: Array) -> Dictionary:
	return {"id": id, "titulo": String(tx["titulo"]), "descripcion": String(tx["texto"]), "hora": "19:00", "votacion": null, "efectos": efs, "familia": "", "menor": true}


func texto_hito(h: Dictionary) -> Dictionary:
	## Título y texto de un hito guardado (para la interfaz).
	if String(h["id"]) == "sede_postula":
		return {"titulo": "Postulaste a ser sede: %s", "nombre": String(_cfg().get("sede", {}).get("tipos", {}).get(String(h.get("tipo", "")), {}).get("nombre", ""))}
	for x in _cfg()["temporadas"]["tramos"].get(String(h["area"]), []):
		if String(x["id"]) == String(h["id"]):
			return x
	return {}


func vista() -> Dictionary:
	## Lo invertido y lo que dejó, por área, para Gestión › «Vitrina» (no escribe en la partida). {epoca, gobierno, areas: [...]}
	var m: MotorTurno = _ref.get_ref()
	var out := {"epoca": m.mod.indices.epoca(), "areas": []}
	if not hay():
		return out
	var st: Variant = m.estado.extra.get(CLAVE)
	var hay_st := st is Dictionary and int(st["c"]) == m.estado.ciclo
	var mi := m.mod.indices
	for a in areas():
		var d: Dictionary = _area_def[a]
		var ind := String(d["indice"])
		var x := {"id": a, "nombre": String(d["nombre"]), "logros_nombre": String(d["logros"]), "nivel": nivel(a), "indice": ind}
		x["tramo"] = String(tramo(float(x["nivel"])).get("nombre", ""))
		x["inicio"] = float(st["ini"][a]) if hay_st else float(x["nivel"])
		for k in ["cartas", "dec", "obras", "inv", "logros", "otros"]:
			x[k] = float((st as Dictionary).get(k, {}).get(a, 0.0)) if hay_st else 0.0
		x["en_camino"] = mi.en_camino(ind) if mi.activo() else 0.0
		var hs: Array = []
		if st is Dictionary:
			for h in st["hitos"]:
				if String(h["area"]) == a and int(h["c"]) == m.estado.ciclo:
					hs.append(h)
		x["hitos"] = hs
		out["areas"].append(x)
	return out


static func marcar_datos(d: Dictionary, base: String) -> void:
	## Entrada 4: pone «area» (y en las cartas «area_peso») a las cartas y eventos de data/vitrina_areas.json que no lo traen; los eventos
	## llevan además «area_lista» (estaban en el sorteo de siempre: no gastan ficha, ver _cobrar). Lo llama Datos.cargar_todo.
	var ruta := base + "vitrina_areas.json"
	var x: Variant = Datos.leer_json(ruta) if FileAccess.file_exists(ruta) else null
	if not x is Dictionary:
		return
	for clave in ["cartas", "eventos"]:
		var lista := {}
		for y in x.get(clave, []):
			lista[String(y["id"])] = y
		for c in d.get(clave, []):
			var y: Variant = lista.get(String(c["id"]))
			if y == null or (c as Dictionary).has("area"):
				continue
			c["area"] = String(y["area"])
			if clave == "cartas":
				c["area_peso"] = float(y.get("peso", 1.0))
			else:
				c["area_lista"] = true
