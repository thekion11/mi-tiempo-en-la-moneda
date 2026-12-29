class_name CampanaDecisiones
extends RefCounted
## §R9 (revisión del 22-dic-2026): la campaña que importa. Cifras en data/leyes.json › campana_r9.
## - Huella de campaña: lo que haces en la campaña (spot, terreno, debate, apoyos de segunda vuelta) deja votos que duran hasta el día de
##   la elección. La aprobación de la semana vuelve a su nivel (campana.reversion_semanal), así que antes un spot de la semana 3 no se
##   notaba en la elección; ahora la huella se suma al voto (nacional y por región) y a la encuesta. Tiene tope nacional y por región.
## - Terreno con decisiones: repetir una región rinde menos (huella.decreciente), donde inscribiste lista rinde más (bono_lista), las
##   acciones con riesgo pueden salir mal (el acto en una región donde te va mal, la caravana) y algunas abren una decisión la semana
##   siguiente (el alcalde que cobra su apoyo, el incidente de la caravana).
## - Rival de campaña distinto por partida y por campaña (semilla y ciclo): nombre, estilo de debate, competencia y peso en el voto.
## - Segunda vuelta con juego propio: al empezar, los comandos que quedaron fuera ofrecen su apoyo con condiciones (evento con decisión);
##   el debate a dos lo abre DebateTelevisado (motivo «balotaje»).
## - §R11: entrevistas con medio y tema variables (EntrevistasCampana), como decisión de campaña de tipo «entrevista».
## Estado: estado.extra["campana_r9"] = {ciclo, nac, reg: {region: puntos}, vis: {region: visitas}, pend: {}, hechos: {}, hist: []}.
## El azar es propio (Huella.fnv32 con semilla, semana y acción): el replay da lo mismo. Cada decisión es una entrada «ext» (módulo «cmpd»).

const MODULO := "cmpd"
const PREFIJO := "cmp_"

var _ref: WeakRef
var m: MotorTurno:
	get:
		return _ref.get_ref() as MotorTurno


func _init(p_motor: MotorTurno) -> void:
	_ref = weakref(p_motor)


## Sección campana_r9 de leyes.json ({} si no está).
func cfg() -> Dictionary:
	return (_ref.get_ref() as MotorTurno).catalogo_leyes.get("campana_r9", {})


## Verdadero si la campaña de la ronda 9 tiene datos.
func activo() -> bool:
	return not cfg().is_empty()


func _st() -> Dictionary:
	## Estado de la campaña en curso (se reinicia con cada ciclo: cada campaña parte sin huella).
	var e := (_ref.get_ref() as MotorTurno).estado
	var st: Dictionary = e.extra.get("campana_r9", {})
	if int(st.get("ciclo", -1)) != e.ciclo:
		st = {"ciclo": e.ciclo, "nac": 0.0, "reg": {}, "vis": {}, "pend": {}, "hechos": {}, "hist": []}
		e.extra["campana_r9"] = st
	return st


func _leer() -> Dictionary:
	## Lectura sin escribir (para el voto y la encuesta): {} si la huella es de otra campaña.
	var e := (_ref.get_ref() as MotorTurno).estado
	var st: Dictionary = e.extra.get("campana_r9", {})
	return st if int(st.get("ciclo", -1)) == e.ciclo else {}


# ---------------------------------------------------------------- huella
func sumar(fuente: String, nacional: float, region := "", regional := 0.0) -> Dictionary:
	## Suma huella (con topes). Devuelve lo que de verdad sumó: {nac, reg}.
	if not activo():
		return {"nac": 0.0, "reg": 0.0}
	var h: Dictionary = cfg()["huella"]
	var st := _st()
	var antes := float(st["nac"])
	st["nac"] = clampf(antes + nacional, -float(h["tope_nacional"]), float(h["tope_nacional"]))
	var dr := 0.0
	if region != "" and regional != 0.0:
		var r0 := float(st["reg"].get(region, 0.0))
		st["reg"][region] = clampf(r0 + regional, -float(h["tope_region"]), float(h["tope_region"]))
		dr = float(st["reg"][region]) - r0
	var hecho := {"sem": (_ref.get_ref() as MotorTurno).estado.turno_actual, "fuente": fuente, "nac": snappedf(float(st["nac"]) - antes, 0.01), "reg": snappedf(dr, 0.01), "region": region}
	(st["hist"] as Array).append(hecho)
	return hecho


## Huella nacional de la campaña en curso (puntos de voto).
func nacional() -> float:
	return float(_leer().get("nac", 0.0))


## Huella por región de la campaña en curso.
func regional() -> Dictionary:
	return _leer().get("reg", {})


func equivalente_nacional() -> float:
	## La huella regional llevada a puntos nacionales (ponderada por población).
	var _m: MotorTurno = _ref.get_ref()
	var tot := 0.0
	var reg := regional()
	for r in reg:
		tot += float(_m.regiones.pesos.get(String(r), 0.0)) * float(reg[r])
	return tot


func aprobacion_con_huella(apr: Dictionary) -> Dictionary:
	## Aprobación regional para la elección con la huella de cada región sumada (copia; la del estado no cambia).
	var reg := regional()
	if reg.is_empty():
		return apr
	var lim: Dictionary = (_ref.get_ref() as MotorTurno).catalogo_leyes["limites_indicadores"]
	var c := apr.duplicate()
	for r in reg:
		if c.has(r):
			c[r] = clampf(float(c[r]) + float(reg[r]), float(lim["min"]), float(lim["max"]))
	return c


func ajuste_voto() -> float:
	## Lo que se suma al voto nacional el día de la elección: huella nacional + peso del rival + dificultad de la campaña.
	if not activo():
		return 0.0
	return nacional() + float(rival().get("peso_voto", 0.0)) + voto_dificultad()


func ajuste_encuesta() -> float:
	## La encuesta ya refleja la huella (nacional y regional) y el rival.
	return ajuste_voto() + equivalente_nacional()


func voto_dificultad() -> float:
	## Puntos de voto de la dificultad en la campaña (campana_r9.dificultad_campana; 0 si la dificultad no trae).
	var k := String((_ref.get_ref() as MotorTurno).estado.partido.get("dificultad", ""))
	return float(cfg().get("dificultad_campana", {}).get(k, {}).get("voto", 0.0))


## Lo que dejó huella en esta campaña, en orden.
func historial() -> Array:
	return _leer().get("hist", [])


# ---------------------------------------------------------------- rival
func rival() -> Dictionary:
	## Rival de esta campaña: uno de campana_r9.rivales elegido con la semilla y el ciclo ({} si no hay lista). §R15c: si vienes del modo
	## carrera, tu rival de generación toma ese lugar (su nombre y competencia; cargo y estilo del sorteado), el mismo en toda la campaña.
	var _m: MotorTurno = _ref.get_ref()
	var lista: Array = cfg().get("rivales", [])
	if lista.is_empty():
		return {}
	var r: Dictionary = lista[Huella.fnv32("%d:rival_campana:%d" % [_m.estado.semilla, _m.estado.ciclo]) % lista.size()]
	var rv: Dictionary = _m.estado.partido.get("vida", {}).get("rival", {})
	if rv.is_empty():
		return r
	r = r.duplicate()
	r["nombre"] = String(rv["nombre"])
	r["competencia"] = float(rv["competencia"])
	return r


# ---------------------------------------------------------------- terreno y spot (los llama MotorCampana)
func _afil() -> Dictionary:
	## Lo que cambia la vía de entrada (campana_r9.afiliacion[afiliación del partido]); {} para el partido propio.
	return cfg().get("afiliacion", {}).get(String((_ref.get_ref() as MotorTurno).estado.partido.get("afiliacion", "")), {})


func fondo_factor() -> float:
	## Independiente: menos presupuesto de campaña (sin la caja de un partido).
	return float(_afil().get("fondo", 1.0)) if activo() else 1.0


## Rendimiento de una visita a la región: baja si repites región.
func factor_visita(region: String) -> float:
	var dec: Array = cfg()["huella"]["decreciente"]
	var n := int(_leer().get("vis", {}).get(region, 0))
	return float(dec[mini(n, dec.size() - 1)])


func bono_lista(region: String) -> float:
	## Más rinde el terreno donde inscribiste una lista parlamentaria en la etapa previa.
	var l: Variant = (_ref.get_ref() as MotorTurno).mod.previa.listas_para_eleccion().get(region)
	return float(cfg()["huella"]["bono_lista"]) if l is Dictionary and int((l as Dictionary).get("cupos", 0)) > 0 else 1.0


func riesgo_terreno(accion: Dictionary, region: String) -> float:
	## Probabilidad de que la acción salga mal (0 si no tiene riesgo; el acto solo en una región donde te va mal).
	var r: Dictionary = accion.get("riesgo", {})
	if r.is_empty():
		return 0.0
	if r.has("hostil_bajo") and float((_ref.get_ref() as MotorTurno).estado.aprobacion_regional.get(region, 100.0)) >= float(r["hostil_bajo"]):
		return 0.0
	return float(r["prob"])


func previa_terreno(accion: Dictionary, region: String) -> Dictionary:
	## Lo que dejaría la acción (para la interfaz, solo lectura): {huella, riesgo, visitas, lista}.
	if not activo():
		return {}
	var aprob := 0.0
	for ef in accion["efectos"]:
		if String(ef["ind"]) == "aprobacion":
			aprob += float(ef["delta"])
	var f := float(accion.get("huella", 1.0)) * float(cfg()["huella"]["terreno"]) * factor_visita(region) * bono_lista(region) * float(_afil().get("terreno", 1.0))
	return {"huella": aprob * f, "riesgo": riesgo_terreno(accion, region), "visitas": int(_leer().get("vis", {}).get(region, 0)), "lista": bono_lista(region) > 1.0}


func al_terreno(accion: Dictionary, region: String) -> Dictionary:
	## Después de aplicar la acción: decide si salió mal (azar propio), suma la huella y deja la decisión de la semana siguiente.
	if not activo():
		return {}
	var _m: MotorTurno = _ref.get_ref()
	var e := _m.estado
	var reg_ef := region if bool(accion["regional"]) else ""
	var p := previa_terreno(accion, reg_ef)
	var st := _st()
	var az := RandomNumberGenerator.new()
	az.seed = Huella.fnv32("%d:%d:cmpd:terreno:%s:%s" % [e.semilla, _m.eventos.semana_abs(), accion["id"], region])
	var mal := az.randf() < float(p["riesgo"])
	var res := {"mal": mal}
	if reg_ef != "":
		st["vis"][reg_ef] = int(st["vis"].get(reg_ef, 0)) + 1
	if mal:
		for ef in accion["riesgo"]["efectos"]:
			var e2 := {"ind": ef["ind"], "delta": float(ef["delta"])}
			if String(ef["ind"]) == "aprobacion":
				e2["alcance"] = "regional" if reg_ef != "" else "nacional"
			_m.fx.aplicar_efecto(e2, 1.0, reg_ef)
		res["huella"] = sumar("terreno_mal", 0.0 if reg_ef != "" else float(p["huella"]) * -1.0, reg_ef, float(accion["riesgo"]["efectos"][0]["delta"]) * float(cfg()["huella"]["terreno"]))
		var ev := String(accion["riesgo"].get("evento", ""))
		if ev != "":
			_programar(ev, reg_ef)
	else:
		res["huella"] = sumar("terreno", 0.0 if reg_ef != "" else float(p["huella"]), reg_ef, float(p["huella"]))
		var ev2 := String(accion.get("evento", ""))
		var cf: Dictionary = cfg()["eventos"].get(ev2, {})
		if ev2 != "" and az.randf() < float(cf.get("prob", 1.0)):
			_programar(ev2, reg_ef)
	return res


func al_spot(aprob: float, mal: bool) -> Dictionary:
	## El spot deja parte de lo que movió la aprobación como huella nacional (el que salió mal también la deja, en contra).
	return sumar("spot_mal" if mal else "spot", aprob * float(cfg()["huella"]["spot"])) if activo() else {}


## Recuerda el resultado del debate como huella hasta la elección.
func al_debate(delta_aprob: float) -> Dictionary:
	return sumar("debate", delta_aprob * float(cfg()["huella"]["debate"])) if activo() else {}


# ---------------------------------------------------------------- decisiones de campaña
func _programar(tipo: String, region: String) -> void:
	var st := _st()
	if not (st["pend"] as Dictionary).is_empty():
		return  # una decisión a la vez
	st["pend"] = {"tipo": tipo, "region": region, "desde": (_ref.get_ref() as MotorTurno).eventos.semana_abs() + 1, "id": ""}


func eventos_semana() -> Array[Dictionary]:
	## Avisos con decisión de la semana: la consecuencia de una acción de terreno (programada la semana anterior) o, al empezar la segunda
	## vuelta, los apoyos de los comandos que quedaron fuera. Lo que quedó sin decidir vence sin efecto.
	var res: Array[Dictionary] = []
	var _m: MotorTurno = _ref.get_ref()
	var e := _m.estado
	if not (e.etapa == "campana" or e.etapa == "gobierno") or not activo():
		return res
	var c: Dictionary = cfg()["eventos"]
	if e.etapa == "gobierno":  # §R9: estrategia para las elecciones de mitad de mandato (intermedias.avisar_semanas antes)
		var ci := "intermedias_%d" % e.ciclo
		if not c.has("intermedias") or (e.extra.get("campana_r9", {}) as Dictionary).get("hechos", {}).has(ci):
			return res
		var px := _m.intermedias.proxima()  # de solo lectura: su fecha se busca solo si el aviso de este gobierno no ha salido
		if px.is_empty() or int(px["turno"]) - e.turno_actual != int(_m.catalogo_leyes["intermedias"]["avisar_semanas"]):
			return res
		_st()["hechos"][ci] = true
		_st()["pend"] = {"tipo": "intermedias", "region": "", "desde": _m.eventos.semana_abs(), "id": ""}
	var st := _st()
	var sem := _m.eventos.semana_abs()
	var p: Dictionary = st["pend"]
	if not p.is_empty() and String(p["id"]) != "" and sem > int(p["vence"]):
		st["pend"] = {}
		p = st["pend"]
	var cm := "maquinaria_%d" % e.ciclo  # partido existente: su maquinaria deja huella desde el día 1
	if e.etapa == "campana" and _afil().has("maquinaria") and not st["hechos"].has(cm):
		st["hechos"][cm] = true
		sumar("maquinaria", float(_afil()["maquinaria"]))
	var co := "oposicion_%d" % e.ciclo  # §R11: lo que dejó la oposición anterior (leyes alternativas y alianza) pesa desde el día 1
	if e.etapa == "campana" and not st["hechos"].has(co) and OposicionOfensiva.legado(_m, e.ciclo) != 0.0:
		st["hechos"][co] = true
		sumar("oposicion", OposicionOfensiva.legado(_m, e.ciclo))
	var cx := "partido_%d" % e.ciclo  # y en su semana te pide su parte
	if e.etapa == "campana" and e.ronda_electoral == 1 and _afil().has("semana_exige") and e.turno_actual >= int(_afil()["semana_exige"]) and not st["hechos"].has(cx) and (p.is_empty() or String(p["id"]) == ""):
		st["hechos"][cx] = true
		st["pend"] = {"tipo": "partido", "region": "", "desde": sem, "id": ""}
		p = st["pend"]
	var clave := "apoyos_%d" % e.ciclo
	if e.etapa == "campana" and e.ronda_electoral == 2 and not st["hechos"].has(clave) and (p.is_empty() or String(p["id"]) == ""):
		st["hechos"][clave] = true
		st["pend"] = {"tipo": "apoyos", "region": "", "desde": sem, "id": ""}
		p = st["pend"]
	if p.is_empty() and EntrevistasCampana.toca(_m, st["hechos"]):  # §R11: entrevista de la semana (o la atrasada por otra decisión)
		st["pend"] = EntrevistasCampana.pendiente_nueva(_m, st["hechos"], sem)
		p = st["pend"]
	if p.is_empty():  # §R13: si no hay otra decisión, la tirada semanal del mazo de eventos de campaña
		st["pend"] = MazoCampana.sortear(_m, st["hechos"], sem)
		p = st["pend"]
	if p.is_empty() or String(p["id"]) != "" or sem < int(p["desde"]):
		return res
	var tipo := String(p["tipo"])
	p["id"] = "%s%s_%d" % [PREFIJO, tipo, sem]
	p["vence"] = sem + int(c["plazo_semanas"]) - 1
	if tipo == EntrevistasCampana.TIPO or tipo == MazoCampana.TIPO:
		var rv := String(rival().get("nombre", ""))
		var ev := EntrevistasCampana.evento(_m, p, rv) if tipo == EntrevistasCampana.TIPO else MazoCampana.evento(_m, p, rv)
		var ops_e: Array = []
		for o in _opciones(p):
			var oe := {"texto": String(o["texto"]), "efectos": (o["vista"] as Array).duplicate(true)}
			for k in ["insignia", "apuesta"]:  # §R13: insignia del rasgo y aviso de apuesta en la opción (solo pantalla)
				if o.has(k):
					oe[k] = o[k]
			ops_e.append(oe)
		res.append({"id": String(p["id"]), "titulo": String(ev["titulo"]), "descripcion": String(ev["descripcion"]), "hora": String(c["hora"]), "votacion": null,
			"efectos": [], "menor": false, "opciones": ops_e})
		e.registrar_accion("campana_decision", {"tipo": tipo, "medio": String(p.get("medio", "")), "tema": String(p.get("tema", p.get("ev", "")))}, true)
		return res
	var t: Dictionary = c[tipo]
	var region_nombre := String(Datos.por_id(_m.regiones.catalogo, String(p["region"])).get("nombre", p["region"])) if String(p["region"]) != "" else ""
	var desc := String(t["descripcion"]).replace("{region}", region_nombre).replace("{rival}", String(rival().get("nombre", "")))
	var ops: Array = []
	for o in t["opciones"]:
		ops.append({"texto": String(o["texto"]), "efectos": (o["vista"] as Array).duplicate(true)})
	res.append({"id": String(p["id"]), "titulo": String(t["titulo"]), "descripcion": desc, "hora": String(c["hora"]), "votacion": null,
		"efectos": [], "menor": false, "opciones": ops})
	e.registrar_accion("campana_decision", {"tipo": tipo, "region": String(p["region"])}, true)
	return res


func _opciones(p: Dictionary) -> Array:
	## Opciones de la decisión pendiente: las del tipo en campana_r9.eventos o, si es una entrevista (§R11), las que arma EntrevistasCampana.
	if String(p["tipo"]) == EntrevistasCampana.TIPO:
		return EntrevistasCampana.opciones(_ref.get_ref() as MotorTurno, p)
	if String(p["tipo"]) == MazoCampana.TIPO:
		return MazoCampana.opciones(_ref.get_ref() as MotorTurno, p)
	return cfg()["eventos"][String(p["tipo"])]["opciones"]


## Decisión de campaña que espera respuesta ({} si no hay).
func pendiente() -> Dictionary:
	var p: Dictionary = _leer().get("pend", {})
	return p if not p.is_empty() and String(p["id"]) != "" else {}


func decidir(evento_id: String, idx: int) -> Dictionary:
	## Respuesta a la decisión de campaña pendiente (mismo formato que MotorEventos.decidir). Entrada «ext» del módulo «cmpd».
	var p := pendiente()
	if p.is_empty() or String(p["id"]) != evento_id:
		return {"ok": false, "razon": "evento_sin_decision"}
	var ops := _opciones(p)
	if idx < 0 or idx >= ops.size():
		return {"ok": false, "razon": "opcion_invalida"}
	(_ref.get_ref() as MotorTurno).estado.registrar_entrada("ext", {"modulo": MODULO, "accion": "decidir", "a": evento_id, "b": str(idx)})
	return _resolver(p, ops[idx])


func _resolver(p: Dictionary, op: Dictionary) -> Dictionary:
	var _m: MotorTurno = _ref.get_ref()
	var e := _m.estado
	_m.fx.causa_en_curso = "tu decisión de campaña"
	for ef in op["efectos"]:
		_m.fx.aplicar_efecto(ef, 1.0, "")
	_m.fx.causa_en_curso = ""
	if op.has("estrategia"):
		e.extra["intermedias_estrategia"] = "%d:%s" % [e.ciclo, op["estrategia"]]  # la lee MotorIntermedias._local el día de la elección (solo este gobierno)
		e.registrar_accion("campana_decision_resuelta", {"tipo": String(p["tipo"]), "id": String(p["id"])}, true)
		_st()["pend"] = {}
		return {"ok": true, "estrategia": String(op["estrategia"])}
	var nac := float(op.get("huella", 0.0)) * (float(cfg()["huella"]["balotaje"]) if String(p["tipo"]) == "apoyos" else 1.0)
	var reg := float(op.get("huella_region", 0.0))
	if op.has("riesgo_inverso"):  # §R11: la respuesta audaz de una entrevista (o una apuesta del mazo, §R13) puede volverse en contra
		var az_e := RandomNumberGenerator.new()
		az_e.seed = Huella.fnv32("%d:cmpd:entrevista:%s" % [e.semilla, p["id"]])
		if az_e.randf() < float(op["riesgo_inverso"]):
			if reg != 0.0 and float(op.get("huella", 0.0)) == 0.0:
				reg = float(op["huella_mal"])  # la apuesta era en la región: allí se pierde
			else:
				nac = float(op["huella_mal"])
	if op.has("riesgo"):
		var az := RandomNumberGenerator.new()
		az.seed = Huella.fnv32("%d:cmpd:riesgo:%s" % [e.semilla, p["id"]])
		if az.randf() >= float(op["riesgo"]):
			nac = 0.0  # la apuesta salió bien: no te pasa la cuenta
	var h := sumar(String(p["tipo"]), nac, String(p["region"]), reg)
	e.registrar_accion("campana_decision_resuelta", {"tipo": String(p["tipo"]), "id": String(p["id"]), "titulo": _titulo(p), "opcion": String(op["texto"])}, true)  # el título y la respuesta, para el balance de la campaña
	_st()["pend"] = {}
	return {"ok": true, "huella": h}


func _titulo(p: Dictionary) -> String:
	var _m: MotorTurno = _ref.get_ref()
	match String(p["tipo"]):
		EntrevistasCampana.TIPO:
			return String(EntrevistasCampana.evento(_m, p, "")["titulo"])
		MazoCampana.TIPO:
			return String(MazoCampana.evento(_m, p, String(rival().get("nombre", "")))["titulo"])
	return String(cfg()["eventos"][String(p["tipo"])]["titulo"])


func ambicion(nivel: String) -> Dictionary:
	## §R13: ambición de las promesas que vienen (AmbicionPromesas). Entrada «ext» del módulo «cmpd».
	var r := AmbicionPromesas.fijar(_ref.get_ref() as MotorTurno, nivel)
	if bool(r["ok"]):
		(_ref.get_ref() as MotorTurno).estado.registrar_entrada("ext", {"modulo": MODULO, "accion": "ambicion", "a": nivel, "b": ""})
	return r


## Rehace una decisión de campaña (o la ambición de las promesas) al cargar el historial.
func reproducir(ent: Dictionary) -> void:
	if String(ent["accion"]) == "ambicion":
		AmbicionPromesas.fijar(_ref.get_ref() as MotorTurno, String(ent["a"]))
		return
	var p := pendiente()
	if String(ent["accion"]) == "decidir" and not p.is_empty() and String(p["id"]) == String(ent["a"]):
		var ops := _opciones(p)
		if int(ent["b"]) < ops.size():
			_resolver(p, ops[int(ent["b"])])
