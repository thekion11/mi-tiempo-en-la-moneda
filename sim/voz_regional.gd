class_name VozRegional
extends RefCounted
## Regiones con voz propia (dueño, 14-dic-2026: «Regiones con voz propia: alcaldes y gobernadores que piden obras, protestan o te apoyan
## según cómo los trates»). Cada región tiene un gobernador regional electo (Ley 21.073) y tres alcaldes de sus comunas principales, todos
## ficticios (data/regiones_voz.json; cinco alcaldes son del elenco ampliado). Su relación con el gobierno (0 a 100) parte de la afinidad
## ideológica con tu partido y cada `cada_semanas` (un «pase», en el amanecer) suma el trato que recibió su región: obras iniciadas y
## terminadas, cartas jugadas allí, giras, descentralización, cartas que golpean o favorecen su perfil productivo y el abandono; después
## deriva hacia su punto de partida. El pase aplica los efectos (aprobación regional, cooperación con las obras de la región y cohesión por
## los gobernadores aliados) y anota declaraciones; VozRegionalEventos arma la cola de eventos candidatos en la primera semana con cupo y
## entrega a lo más uno por semana. Por costo, fuera del pase el amanecer no hace nada y los eventos solo miran topes y cola.
## Estado: estado.extra["voz_regional"] = {g: [relación del gobernador por región], gi: [0 titular / 1 relevo], a: [relación de cada
## alcalde, na por región], rd: [relación en la última declaración, gobernadores y luego alcaldes], cur: cursor del registro, ot/tt: obras
## (todas y terminadas) por región en el último pase, ult: [semana de la última atención por región], ped: [semana del próximo pedido],
## oi: [obra pedida siguiente], coop: {región: fracción de velocidad}, decl: [[semana, autoridad, situación]…] por región, cand (cola de
## eventos) y armar (la cola se arma en la primera semana con cupo después del pase), pend, u, aut, cri, elec, resp}.
## Sin RNG del motor: los desempates y los riesgos salen de la semilla.

var _ref: WeakRef
var eventos: VozRegionalEventos
var m: MotorTurno:
	get:
		return _ref.get_ref() as MotorTurno

var datos: Dictionary = {}  # data/regiones_voz.json
var ids := PackedStringArray()  # regiones en el orden del catálogo de Regiones
var idx: Dictionary = {}  # id de región -> índice en ids
var gob: Array = []  # por región: [titular, relevo] (fichas de datos)
var alc: Array = []  # por región: sus na alcaldes (fichas resueltas: los del elenco con su nombre y retrato)
var na := 2  # alcaldes por región (todas tienen los mismos; data/regiones_voz.json trae tres)
var obras_de: Array = []  # por región: obras que pide su gobernador (data/regiones_voz.json › regiones › obras)
var _por_aut: Dictionary = {}  # id de autoridad -> [tipo ("g" o "a"), índice de región, índice dentro de la región]
var _perfil: Dictionary = {}  # id de carta -> [signo, [regiones con un sector tocado]]
var _cfg_c: Dictionary = {}
# Por costo, lo fijo de cada autoridad se arma una vez al cargar, en arreglos por puesto (gobernador k de la región i: 2i+k; alcalde k: na·i+k):
# ideología de su partido, id del partido ("" sin partido), sensibilidad y corrimiento del umbral de protesta de su temperamento.
var g_eco := PackedFloat64Array()
var g_inst := PackedFloat64Array()
var g_pid := PackedStringArray()
var g_sens := PackedFloat64Array()
var g_prot := PackedFloat64Array()
var a_eco := PackedFloat64Array()
var a_inst := PackedFloat64Array()
var a_pid := PackedStringArray()
var a_sens := PackedFloat64Array()
var a_prot := PackedFloat64Array()
var _nativa := VozNativo.new()  # ruta nativa del pase (C++, sim/voz_nativo.gd); si no hay binario, todo sigue por GDScript
const _NADA := {}
const _SIN: Array = []


func _init(p_motor: MotorTurno) -> void:
	_ref = weakref(p_motor)
	eventos = VozRegionalEventos.new(p_motor, self)


func cfg() -> Dictionary:
	## Sección leyes.json › regiones_voz ({} si no existe: el módulo queda apagado).
	if _cfg_c.is_empty():
		_cfg_c = (_ref.get_ref() as MotorTurno).catalogo_leyes.get("regiones_voz", {})
	return _cfg_c


func activo() -> bool:
	## ¿Están encendidas las voces regionales (hay datos y sección activa en leyes.json)?
	return not ids.is_empty() and bool(cfg().get("activo", false))


func cargar(p_datos: Variant) -> void:
	## Lee data/regiones_voz.json y arma las fichas por región (después de cargar el elenco ampliado, del que toma cinco alcaldes).
	var _m: MotorTurno = _ref.get_ref()
	datos = p_datos if p_datos is Dictionary else {}
	ids = PackedStringArray()
	gob.clear()
	alc.clear()
	_por_aut.clear()
	_perfil.clear()
	if datos.is_empty():
		return
	idx.clear()
	for r in _m.regiones.catalogo:
		idx[String(r["id"])] = ids.size()
		ids.append(String(r["id"]))
		gob.append([])
		alc.append([])
	for g in datos.get("gobernadores", []):
		var i := ids.find(String(g["region"]))
		if i >= 0:
			_por_aut[String(g["id"])] = ["g", i, (gob[i] as Array).size()]
			(gob[i] as Array).append(g)
	for a in datos.get("alcaldes", []):
		var i := ids.find(String(a["region"]))
		if i < 0:
			continue
		var f: Dictionary = (a as Dictionary).duplicate()
		if bool(a.get("elenco", false)):
			var p := _m.mod.agendas.personaje(String(a["id"]))
			f["nombre"] = String(p.get("nombre", a["id"]))
			f["retrato"] = p.get("retrato", {})
			f["partido"] = ""
		_por_aut[String(a["id"])] = ["a", i, (alc[i] as Array).size()]
		(alc[i] as Array).append(f)
	obras_de.clear()
	na = 1
	for i in range(ids.size()):
		na = maxi(na, (alc[i] as Array).size())
		obras_de.append(datos["regiones"].get(ids[i], {}).get("obras", [""]))
	_fijos()
	var sectores := {}  # sector -> [regiones que lo tienen]
	for i in range(ids.size()):
		for s in datos["regiones"].get(ids[i], {}).get("perfil", []):
			if not sectores.has(s):
				sectores[s] = []
			(sectores[s] as Array).append(i)
	for cid in cfg().get("perfil_cartas", {}):
		var pc: Dictionary = cfg()["perfil_cartas"][cid]
		var rs := PackedInt32Array()
		for s in pc["sectores"]:
			for i in sectores.get(s, []):
				if not rs.has(i):
					rs.append(i)
		_perfil[String(cid)] = [int(pc["signo"]), rs]


func _fijos() -> void:
	## Arreglos por puesto (ver arriba): ideología y partido, sensibilidad y umbral de protesta de cada gobernador y alcalde.
	for arr in [g_eco, g_inst, g_pid, g_sens, g_prot]:
		arr.resize(2 * ids.size())
	for arr in [a_eco, a_inst, a_pid, a_sens, a_prot]:
		arr.resize(na * ids.size())
	for i in range(ids.size()):
		for k in range(maxi(2, na)):
			var f := _fijo(gob[i], k)
			if k < 2:
				g_eco[2 * i + k] = f[0]
				g_inst[2 * i + k] = f[1]
				g_pid[2 * i + k] = f[2]
				g_sens[2 * i + k] = f[3]
				g_prot[2 * i + k] = f[4]
			if k < na:
				var j := na * i + k
				f = _fijo(alc[i], k)
				a_eco[j] = f[0]
				a_inst[j] = f[1]
				a_pid[j] = f[2]
				a_sens[j] = f[3]
				a_prot[j] = f[4]


func _fijo(lista: Array, k: int) -> Array:
	## [eco, inst, partido, sensibilidad, corrimiento de protesta] del puesto k de la lista (partido "" si no es de data/coalicion.json).
	var f: Dictionary = lista[mini(k, lista.size() - 1)] if not lista.is_empty() else _NADA
	var p: Dictionary = (_ref.get_ref() as MotorTurno).coalicion.partidos.get(String(f.get("partido", "")), _NADA)
	var t: Dictionary = cfg().get("temperamentos", _NADA).get(String(f.get("temperamento", "")), _NADA)
	if p.is_empty():
		return [0.0, 0.0, "", float(t.get("sensibilidad", 1.0)), float(t.get("protesta", 0.0))]
	return [float(p["ideologia"]["eco"]), float(p["ideologia"]["inst"]), String(f["partido"]), float(t.get("sensibilidad", 1.0)), float(t.get("protesta", 0.0))]


func bases(s: Dictionary) -> PackedFloat64Array:
	## Relación de partida (ver base) de los 16 gobernadores en ejercicio y luego de los 48 alcaldes.
	return VozBases.calcular(self, s)  # = _base_de(…) por puesto, con las lecturas comunes una vez (por costo)


func _base_de(es_gob: bool, j: int) -> float:
	var e := (_ref.get_ref() as MotorTurno).estado
	var r: Dictionary = cfg()["relacion"]
	var pid := g_pid[j] if es_gob else a_pid[j]
	if pid == "":
		return float(r["base"])
	var de := (g_eco[j] if es_gob else a_eco[j]) - float(e.partido.get("eje_eco", 0.0))
	var di := (g_inst[j] if es_gob else a_inst[j]) - float(e.partido.get("eje_inst", 0.0))
	var af := 1.0 - clampf(sqrt(de * de + di * di) / float(r["distancia_max"]), 0.0, 1.0)
	return clampf(float(r["base"]) + float(r["afinidad_k"]) * (af - 0.5) * 2.0 + (float(r["aliado"]) if aliado(pid) else 0.0), 0.0, 100.0)


func st() -> Dictionary:
	## Estado guardado del módulo ({} hasta el primer pase de gobierno).
	return (_ref.get_ref() as MotorTurno).estado.extra.get("voz_regional", {})


# ---------------------------------------------------------------- fichas

func autoridad(id: String) -> Dictionary:
	## Ficha de datos de una autoridad (gobernador o alcalde) por id; {} si no existe.
	var k: Array = _por_aut.get(id, [])
	if k.is_empty():
		return {}
	return (gob[k[1]] if k[0] == "g" else alc[k[1]])[k[2]]


func gobernador(i: int) -> Dictionary:
	## Gobernador en ejercicio de la región i (titular o relevo).
	var s := st()
	var k := int(s["gi"][i]) if s.has("gi") else 0
	return gob[i][clampi(k, 0, (gob[i] as Array).size() - 1)]


func relacion(id: String) -> float:
	## Relación (0 a 100) de una autoridad con el gobierno; antes del primer pase, la de partida.
	var k: Array = _por_aut.get(id, [])
	if k.is_empty():
		return 0.0
	var s := st()
	if s.is_empty():
		return base(autoridad(id))
	if k[0] == "g":
		return float(s["g"][k[1]]) if String(gobernador(k[1])["id"]) == id else base(autoridad(id))
	return float(s["a"][na * int(k[1]) + int(k[2])])


func base(f: Dictionary) -> float:
	## Relación de partida de una autoridad: afinidad ideológica de su partido con el tuyo, más el bono si su partido es de tu coalición.
	var k: Array = _por_aut.get(String(f.get("id", "")), _SIN)
	return _base_de(k[0] == "g", (2 if k[0] == "g" else na) * int(k[1]) + int(k[2])) if not k.is_empty() else float(cfg()["relacion"]["base"])


func aliado(partido: String) -> bool:
	## ¿El partido es el tuyo o uno de tu coalición?
	var e := (_ref.get_ref() as MotorTurno).estado
	return partido != "" and (e.coalicion.has(partido) or partido == String(e.partido.get("partido_base", "")))


func animo(id: String) -> String:
	## Ánimo de la autoridad: «contento», «molesto», «preocupado» (aprobación de su región baja) o «neutral».
	var k: Array = _por_aut.get(id, [])
	if k.is_empty():
		return "neutral"
	var c: Dictionary = cfg()["animo"]
	var rel := relacion(id)
	if rel >= float(c["contento"]):
		return "contento"
	if rel < float(c["molesto"]):
		return "molesto"
	var _m: MotorTurno = _ref.get_ref()
	if _m.regiones.aprobacion_de(_m.estado, ids[k[1]]) < float(c["preocupado_aprob"]):
		return "preocupado"
	return "neutral"


# ---------------------------------------------------------------- pase

func amanecer() -> void:
	## Amanecer de gobierno: cada `cada_semanas` semanas, el pase (trato, deriva, efectos, declaraciones y candidatos a evento).
	var _m: MotorTurno = _ref.get_ref()
	if ids.is_empty() or _m.estado.etapa != "gobierno" or not bool(cfg().get("activo", false)):
		return
	var ahora := _m.eventos.semana_abs()
	if not _m.estado.extra.has("voz_regional"):
		_iniciar(ahora)
	elif ahora % int(cfg()["cada_semanas"]) != 0:
		return
	_pase(ahora)


func _iniciar(ahora: int) -> void:
	var _m: MotorTurno = _ref.get_ref()
	var n := ids.size()
	var s := {"g": [], "gi": [], "a": [], "rd": [], "cur": _m.estado.registro_acciones.size(), "ot": [], "tt": [], "ult": [], "ped": [], "oi": [],
		"coop": {}, "decl": [], "cand": [], "pend": {}, "u": [], "aut": {}, "cri": {}, "elec": ""}
	var cp := int(cfg()["pedido"]["cada_semanas"])
	for i in range(n):
		s["gi"].append(0)
		s["g"].append(base(gob[i][0]))
		for a in alc[i]:
			s["a"].append(base(a))
		s["ot"].append(0)
		s["tt"].append(0)
		s["ult"].append(ahora)
		s["ped"].append(ahora + int(cfg()["semana_minima"]) + Huella.fnv32("%d:voz_pedido:%s" % [_m.estado.semilla, ids[i]]) % cp)
		s["oi"].append(Huella.fnv32("%d:voz_obra:%s" % [_m.estado.semilla, ids[i]]) % maxi(1, (datos["regiones"][ids[i]]["obras"] as Array).size()))
		s["decl"].append([])
	s["rd"] = (s["g"] as Array) + (s["a"] as Array)
	_contar_obras(s, ahora, false)
	_m.estado.extra["voz_regional"] = s


func _contar_obras(s: Dictionary, ahora: int, con_trato: bool) -> PackedFloat64Array:
	## Obras por región (todas y terminadas) frente al pase anterior: el trato de las nuevas (si `con_trato`) y la última atención.
	var _m: MotorTurno = _ref.get_ref()
	var n := ids.size()
	var ot := PackedInt32Array()
	var tt := PackedInt32Array()
	ot.resize(n)
	tt.resize(n)
	for o in _m.estado.obras_en_curso:
		var i: int = idx.get(o["region"], -1)
		if i >= 0:
			ot[i] += 1
	for o in _m.estado.obras_terminadas:
		var i: int = idx.get(o["region"], -1)
		if i >= 0:
			ot[i] += 1
			tt[i] += 1
	var t: Dictionary = cfg()["trato"]
	var d := PackedFloat64Array()
	d.resize(n)
	for i in range(n):
		var nuevas := maxi(0, ot[i] - int(s["ot"][i]))
		var hechas := maxi(0, tt[i] - int(s["tt"][i]))
		if con_trato:
			d[i] = nuevas * float(t["obra_iniciada"]) + hechas * float(t["obra_terminada"])
		if nuevas + hechas > 0:
			s["ult"][i] = ahora
		s["ot"][i] = ot[i]
		s["tt"][i] = tt[i]
	return d


func _pase(ahora: int) -> void:
	if _nativa.pase(self, ahora): return  # el pase por la ruta nativa (sim/voz_nativo.gd), mismo resultado
	var _m: MotorTurno = _ref.get_ref()
	var s: Dictionary = _m.estado.extra["voz_regional"]
	var c := cfg()
	var t: Dictionary = c["trato"]
	var n := ids.size()
	eventos.relevo(s)
	var d := _contar_obras(s, ahora, true)
	var cartas := PackedFloat64Array()
	cartas.resize(n)
	var desc := 0.0
	var reg := _m.estado.registro_acciones
	var desde := int(s["cur"])
	if desde > reg.size():
		desde = 0  # gobierno nuevo: el registro empezó de nuevo
	var gira := String(c["gira_carta"])
	var pc := _m.mod.reg_idx.posiciones(reg, "carta")  # solo las cartas nuevas, en orden (IndiceRegistro)
	for k in range(IndiceRegistro.desde_pos(pc, desde), pc.size()):
		var a: Dictionary = reg[pc[k]]
		if a["etapa"] != "gobierno":
			continue
		var cid := String(a["detalle"]["id"])
		var i: int = idx.get(a["detalle"].get("region", ""), -1)
		if i >= 0:
			s["ult"][i] = ahora
			if cid == gira:
				d[i] += float(t["gira"])
			else:
				cartas[i] += float(t["carta_regional"])
		if String(_m._cartas_por_id.get(cid, _NADA).get("categoria", "")) == "descentralizacion":
			desc += float(t["descentralizacion"])
		var pf: Array = _perfil.get(cid, _SIN)
		if not pf.is_empty():
			for j in pf[1]:
				d[j] += float(t["perfil_golpe"] if int(pf[0]) < 0 else t["perfil_favor"])
	s["cur"] = reg.size()
	desc = minf(desc, float(t["tope_descentralizacion"]))
	var der := float(c["relacion"]["deriva"])
	var am := float(t["alcalde_mult"])
	var b := bases(s)
	var sg: Array = s["g"]
	var sa: Array = s["a"]
	var tope_c := float(t["tope_cartas"])
	var aband := int(t["abandono_semanas"])
	for i in range(n):
		d[i] += minf(cartas[i], tope_c) + desc
		if ahora - int(s["ult"][i]) >= aband:
			d[i] += float(t["abandono"])
		var rg := float(sg[i]) + d[i] * g_sens[2 * i + int(s["gi"][i])]
		sg[i] = clampf(rg + (b[i] - rg) * der, 0.0, 100.0)
		for k in range((alc[i] as Array).size()):
			var j := na * i + k
			var ra := float(sa[j]) + d[i] * am * a_sens[j]
			sa[j] = clampf(ra + (b[n + j] - ra) * der, 0.0, 100.0)
	_efectos(s)
	_m.mod.delegados.pase(s)  # delegados presidenciales: aprobación, obras y trato con el gobernador
	eventos.declarar(s, ahora)
	s["armar"] = true  # la cola de eventos se arma cuando haya cupo (VozRegionalEventos.semana)


func _efectos(s: Dictionary) -> void:
	## Aprobación regional, cooperación con las obras y cohesión por los gobernadores aliados.
	var _m: MotorTurno = _ref.get_ref()
	var ef: Dictionary = cfg()["efectos"]
	var c0 := float(cfg()["relacion"]["base"])  # relación neutra: sobre ella la autoridad ayuda, bajo ella estorba
	var coop := {}
	var suma_al := 0.0
	var n_al := 0
	var n := ids.size()
	var deltas := PackedFloat64Array()
	deltas.resize(n)
	var hay := false
	var ka := float(ef["aprobacion_k"])
	var pa := float(ef["peso_alcaldes"])
	var amin := float(ef["aprobacion_min"])
	var sg: Array = s["g"]
	var sa: Array = s["a"]
	for i in range(n):
		var x := (float(sg[i]) - c0) / c0
		var xa := 0.0
		var na := (alc[i] as Array).size()
		for k in range(na):
			xa += (float(sa[na * i + k]) - c0) / c0
		xa /= maxf(1.0, float(na))
		var da := ka * (x + pa * xa)
		if absf(da) >= amin:
			deltas[i] = da
			hay = true
		var cp := float(ef["coop_k"]) * x
		if absf(cp) >= float(ef["coop_min"]):
			coop[ids[i]] = cp
		if aliado(g_pid[2 * i + int(s["gi"][i])]):
			suma_al += float(sg[i])
			n_al += 1
	if hay:
		_m.regiones.aplicar_por_region(_m.estado, deltas)
	s["coop"] = coop
	if n_al > 0:
		var dc := clampf(float(ef["cohesion_k"]) * (suma_al / n_al - c0) / c0, -float(ef["cohesion_tope"]), float(ef["cohesion_tope"]))
		_m.fx.sumar_ind("cohesion", dc, "la relación con tus gobernadores")


func cooperacion() -> Dictionary:
	## {región: fracción de velocidad extra de sus obras} (la lee MotorObras.avanzar; vacío antes del primer pase).
	return st().get("coop", {})


func eventos_semana(ocurridos: Array) -> Array[Dictionary]:
	## Paso 2 del turno, con el cupo de la semana (sim/ritmo_eventos.gd): a lo más un evento de las voces regionales (VozRegionalEventos).
	return eventos.semana(ocurridos)


func vencer() -> void:
	## Cada semana de gobierno, aunque no haya cupo: si nadie respondió a tiempo la decisión pendiente, vence (un desaire).
	var s := st()
	if not s.is_empty() and not (s["pend"] as Dictionary).is_empty() and (_ref.get_ref() as MotorTurno).eventos.semana_abs() >= int(s["pend"]["vence"]):
		eventos._vencer(s)


func decidir(evento_id: String, idx: int) -> Dictionary:
	## Tu respuesta a un evento de una autoridad regional (ids «vrg_», desde MotorEventos.decidir).
	return eventos.decidir(evento_id, idx)


func reproducir(ent: Dictionary) -> void:
	## Replay de una entrada «ext» del módulo «voz».
	eventos.reproducir(ent)


func reaccion(evento_id: String, idx: int) -> Dictionary:
	## Lo que dice la autoridad tras tu respuesta (mismo formato que AgendasElenco.reaccion; {} si no es un evento suyo).
	return eventos.reaccion(evento_id, idx)


func vista(region: String) -> Dictionary:
	## Solo salida, para la ficha de la región: {gobernador, alcaldes[], declaraciones[], lugar}; {} si la región no tiene voces.
	return eventos.vista(region)
