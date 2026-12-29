class_name AutoridadesEstado
extends RefCounted
## Jefes de las instituciones del Estado que reaccionan a lo que haces (dueño, 15-dic-2026: «faltarán personajes»): Contralor, Banco
## Central, Fiscal Nacional, Corte Suprema, Tribunal Constitucional, Servel, Consejo para la Transparencia, Defensoría Penal, INDH,
## Carabineros, PDI y Estado Mayor Conjunto, todos ficticios (data/elenco_ampliado.json, grupo «instituciones»; sus funciones reales en
## data/instituciones.json). Cada `cada_semanas` de gobierno lee las acciones nuevas del registro y el estado del país, y cada regla de
## data/leyes.json › autoridades_estado que se cumple empuja la agenda de su jefe (AgendasElenco.empujar): la agenda dispara su evento
## con decisión al llegar al umbral, dentro del cupo compartido de eventos (RitmoEventos), así que no hay avalancha. Las decisiones son
## entradas «decision» normales; el ánimo, la memoria y los arcos de cada jefe los lleva ProfundidadPersonajes.
## Estado: estado.extra["aes"] = {cur: cursor del registro, ult: {regla: semana del último empuje}}. Sin RNG.

var _ref: WeakRef
const _NADA := {}
const _VACIA: Array = []


func _init(p_motor: MotorTurno) -> void:
	_ref = weakref(p_motor)


func cfg() -> Dictionary:
	## Sección leyes.json › autoridades_estado ({} si no existe: el módulo queda apagado).
	return (_ref.get_ref() as MotorTurno).catalogo_leyes.get("autoridades_estado", _NADA)


func jefes() -> Array[Dictionary]:
	## Fichas del elenco ampliado de los jefes de instituciones (grupo «instituciones»), en el orden del archivo.
	var res: Array[Dictionary] = []
	for p in (_ref.get_ref() as MotorTurno).mod.agendas.personajes:
		if String(p.get("grupo", "")) == "instituciones":
			res.append(p)
	return res


func jefe_de(institucion: String) -> Dictionary:
	## Ficha del jefe de una institución de data/instituciones.json ({} si el elenco no trae uno).
	for p in jefes():
		if String(p.get("institucion", "")) == institucion:
			return p
	return {}


func vestir(r: Dictionary) -> void:
	## Evento de agenda ya armado (AgendasElenco.disparar): si nombraste a otra persona al frente de la institución del jefe
	## (autoridades_estado › voz_nombrado), lo firma ella: cara, nombre y cargo en `personaje`, título, descripción y su frase en `linea`.
	var t := _titular(r["personaje"])
	if t.is_empty():
		return
	var pj: Dictionary = r["personaje"]
	r["titulo"] = titulo(r)
	r["descripcion"] = String(t["rol"]) + String(r["descripcion"]).trim_prefix(String(pj["rol"]))
	r["personaje"] = t
	r["linea"] = String(t["frase"])


func titulo(evt: Dictionary) -> String:
	## Título del evento de agenda con el nombre de quien hoy encabeza la institución (el del catálogo si sigue el del elenco). Lo usa
	## también «¿Por qué pasó esto?» al decidir (MotorEventos.decidir), así la causa nombra a quien firmó el evento.
	var t := _titular(evt.get("personaje", _NADA)) if evt.get("personaje") is Dictionary else _NADA
	if t.is_empty():
		return String(evt.get("titulo", evt.get("id", "")))
	return String(evt["titulo"]).replace(AgendasElenco.nombre_corto(String(evt["personaje"]["nombre"])), AgendasElenco.nombre_corto(String(t["nombre"])))


func vestir_reaccion(re: Dictionary, sit: String) -> void:
	## La reacción tras tu respuesta (AgendasElenco.reaccion) también la dice quien nombraste, con la línea de voz_nombrado › reaccion.
	var t := _titular({"id": re["personaje"]})
	if not t.is_empty():
		re.merge({"quien": t["nombre"], "cargo": t["rol"], "retrato": t["retrato"], "personaje": t["id"],
			"texto": String(cfg()["voz_nombrado"]["reaccion"].get(sit, ""))}, true)


func _titular(pj: Dictionary) -> Dictionary:
	## Ficha {id, nombre, rol, grupo, retrato, frase} de quien nombraste al frente de la institución del jefe `pj`; {} si sigue el del elenco.
	var v: Dictionary = cfg().get("voz_nombrado", _NADA)
	var _m: MotorTurno = _ref.get_ref()
	var inst := String(_m.mod.agendas.personaje(String(pj["id"])).get("institucion", ""))
	if v.is_empty() or not (v["instituciones"] as Array).has(inst):
		return _NADA
	var cr := _m.mod.nom.cara(inst)
	if cr.is_empty():
		return _NADA
	return {"id": String(cr["id"]), "nombre": String(cr["nombre"]), "rol": String(cr["cargo"]), "grupo": "instituciones",
		"retrato": cr["retrato"], "frase": frase(cr)}


func frase(cr: Dictionary) -> String:
	## Lo que dice quien nombraste (Nombramientos.cara): la frase de su ficha de la quina o, por perfil, la de voz_nombrado › frases.
	var f := String((_ref.get_ref() as MotorTurno).mod.nom.candidato(String(cr["id"])).get("frase", ""))
	return f if f != "" else String(cfg().get("voz_nombrado", _NADA).get("frases", _NADA).get(String(cr["perfil"]), ""))


func amanecer() -> void:
	## Cada `cada_semanas` de gobierno, desde `semana_minima`: lee el registro nuevo y empuja las agendas de las reglas que se cumplen.
	var _m: MotorTurno = _ref.get_ref()
	var c := cfg()
	var e := _m.estado
	if c.is_empty() or not bool(c.get("activo", false)) or e.etapa != "gobierno":
		return
	if not e.extra.has("aes"):
		e.extra["aes"] = {"cur": e.registro_acciones.size(), "ult": {}}
	if e.turno_actual < int(c["semana_minima"]) or e.turno_actual % int(c["cada_semanas"]) != 0:
		return
	var s: Dictionary = e.extra["aes"]
	var desde := int(s["cur"])
	if desde > e.registro_acciones.size():
		desde = 0  # gobierno nuevo: el registro empezó de nuevo
	var cuenta := _contar(desde)
	s["cur"] = e.registro_acciones.size()
	var ahora := e.dias_carrera / e.dias_por_turno + e.turno_actual  # = semana_abs()
	var enf := int(c["enfriamiento"])
	var ult: Dictionary = s["ult"]
	for r in c["reglas"]:
		var rid: String = r["id"]
		if ahora - int(ult.get(rid, ahora - enf)) < enf or not _cumple(r["cuando"], cuenta):
			continue
		if _m.mod.agendas.empujar(String(r["pid"]), String(r["tipo"]), int(r["puntos"])):
			ult[rid] = ahora


func _contar(desde: int) -> Dictionary:
	## Lo nuevo del registro desde `desde`: {gasto: cartas con costo fiscal, cat: {categoría: n}, tipo: {tipo de acción: [detalles]}}.
	var _m: MotorTurno = _ref.get_ref()
	var reg := _m.estado.registro_acciones
	var gasto := 0
	var cat := {}
	var tipos := {}
	var c := cfg()
	if not is_same(_usados_de, c):  # tipos de acción que alguna regla «registro» mira (los demás no se juntan: _cumple no los lee)
		_usados_de = c
		_usados = {}
		for r in c["reglas"]:
			if (r["cuando"] as Dictionary).has("registro"):
				_usados[String(r["cuando"]["registro"])] = true
	if not is_same(_cartas_de, _m._cartas_por_id):
		_cartas_de = _m._cartas_por_id
		_cartas = {}
	var idx := _m.mod.reg_idx.al_dia(reg)  # solo las cartas y los tipos que miran las reglas (IndiceRegistro), cada tipo en su orden
	var pc := idx.de("carta")
	for j in range(IndiceRegistro.desde_pos(pc, desde), pc.size()):
		var a: Dictionary = reg[pc[j]]
		if a["etapa"] != "gobierno":
			continue
		var cid: String = a["detalle"]["id"]
		var x: Variant = _cartas.get(cid)  # [categoría, ¿gasto fiscal?] de la carta (caché del catálogo)
		if x == null:
			var carta: Dictionary = _m._cartas_por_id.get(cid, _NADA)
			var g := false
			for ef in carta.get("efectos", []):
				if String(ef.get("ind", "")) == "fiscal" and float(ef.get("delta", 0.0)) < 0.0:
					g = true
					break
			x = [String(carta.get("categoria", "")), g]
			_cartas[cid] = x
		cat[x[0]] = int(cat.get(x[0], 0)) + 1
		if x[1]:
			gasto += 1
	for t: String in _usados:
		var pt := idx.de(t)
		if pt.is_empty() or pt[-1] < desde or t == "carta":  # nada nuevo de ese tipo; una carta solo cuenta como carta
			continue
		for j in range(IndiceRegistro.desde_pos(pt, desde), pt.size()):
			var a: Dictionary = reg[pt[j]]
			if String(a["etapa"]) != "gobierno":
				continue
			if not tipos.has(t):
				tipos[t] = []
			(tipos[t] as Array).append(a["detalle"])
	return {"gasto": gasto, "cat": cat, "tipo": tipos}


var _usados: Dictionary = {}  # cachés (no son estado): tipos que miran las reglas y [categoría, gasto] por carta
var _usados_de: Variant = null
var _cartas: Dictionary = {}
var _cartas_de: Variant = null


func _cumple(w: Dictionary, cuenta: Dictionary) -> bool:
	## ¿Se cumple la condición `cuando` de una regla (ver la nota de leyes.json › autoridades_estado)?
	var _m: MotorTurno = _ref.get_ref()
	var e := _m.estado
	if w.has("cartas_gasto"):
		return int(cuenta["gasto"]) >= int(w["cartas_gasto"]) and e.ind("fiscal") < float(w["fiscal_bajo"])
	if w.has("cartas_categoria"):
		return int(cuenta["cat"].get(String(w["cartas_categoria"]), 0)) >= int(w["min"])
	if w.has("registro"):
		var n := 0
		for det in cuenta["tipo"].get(String(w["registro"]), []):
			var ok := true
			for k in w.get("detalle", _NADA):
				ok = ok and det.get(k) == w["detalle"][k]
			n += 1 if ok else 0
		return n >= int(w["min"])
	if w.has("elecciones"):
		var px := _m.intermedias.proxima()
		return not px.is_empty() and int(px["semanas_restantes"]) <= int(w["elecciones"])
	var v := _m.economia.valor(String(w["eco"])) if w.has("eco") else e.ind(String(w.get("ind", "")))
	return v > float(w["alto"]) if w.has("alto") else v < float(w["bajo"])


func vista() -> Array[Dictionary]:
	## Solo salida, para la vista «Instituciones»: [{id, nombre, rol, institucion, retrato, animo, relacion, lealtad, competencia, rasgo,
	## linea, situacion}] de cada jefe; la línea sale de su banco según su ánimo.
	var _m: MotorTurno = _ref.get_ref()
	var res: Array[Dictionary] = []
	var prof := _m.mod.profundidad
	for p in jefes():
		var id := String(p["id"])
		var f := prof.ficha(id) if prof.activo() else FichasPersonajes.base(_m, id)
		var animo := String(f.get("animo", "neutral"))
		var sit := "apoyo" if animo == "contento" else ("critica" if animo == "molesto" else "saludo")
		var fila := {"id": id, "nombre": String(p["nombre"]), "rol": String(p["rol"]), "institucion": String(p.get("institucion", "")),
			"retrato": p.get("retrato", {}), "animo": animo, "relacion": float(f.get("relacion", 0.0)), "lealtad": float(f.get("lealtad", p["lealtad"])),
			"competencia": float(f.get("competencia", p["competencia"])), "rasgo": String(f.get("rasgo", "")), "situacion": sit,
			"linea": _m.mod.agendas.linea(id, sit, "inst:%d" % _m.eventos.semana_abs())}
		var cr := _m.mod.nom.cara(String(fila["institucion"]))  # §IN: quien nombraste encabeza la ficha si nombraste a quien la encabeza
		if not cr.is_empty() and not (cfg().get("voz_nombrado", _NADA).get("instituciones", _VACIA) as Array).has(String(fila["institucion"])):
			res.append(fila)  # Suprema, Banco Central, Servel, CPLT: nombraste a un ministro o consejero; quien preside sigue y va al lado
			fila = fila.duplicate()
		if not cr.is_empty():
			fila.merge({"id": String(cr["id"]), "nombre": String(cr["nombre"]), "rol": String(cr["cargo"]), "retrato": cr["retrato"], "nombrado": true, "perfil": String(cr["perfil"]), "linea": frase(cr)}, true)
		res.append(fila)
	return res


func cifras() -> Dictionary:
	## Solo salida: la escala real del Estado que modela la partida, contada desde los datos (para la vista «Instituciones» y las
	## pruebas): {regiones, provincias, comunas, municipios, gobernadores, delegados, delegados_provinciales, diputados, distritos,
	## senadores, circunscripciones, jefes, cargo_region, cargo_nombra}. Provincias y comunas: data/regiones_voz.json (BCN); municipios: leyes.json › intermedias.
	var _m: MotorTurno = _ref.get_ref()
	var regs: Dictionary = _m.mod.voz.datos.get("regiones", _NADA)
	var prov := 0
	var com := 0
	for r in regs:
		prov += int(regs[r].get("provincias", 0))
		com += int(regs[r].get("comunas", 0))
	var mun := 0
	var alc: Dictionary = _m.catalogo_leyes.get("intermedias", _NADA).get("alcaldias", _NADA)
	for r in alc:
		mun += int(alc[r])
	var ce: Dictionary = _m.catalogo_leyes.get("congreso_electo", _NADA)
	return {"regiones": _m.regiones.catalogo.size(), "provincias": prov, "comunas": com, "municipios": mun,
		"gobernadores": _m.mod.voz.gob.size(), "delegados": _m.mod.delegados.iniciales.size(), "delegados_provinciales": prov - regs.size(),
		"diputados": int(_m.catalogo_leyes["hemiciclo"]["total_diputados"]), "senadores": int(_m.catalogo_leyes["hemiciclo"]["total_senadores"]),
		"distritos": (_m.catalogo_leyes.get("distritos_electorales", _NADA).get("distritos", []) as Array).size() if bool(_m.catalogo_leyes.get("distritos_electorales", _NADA).get("activo", true)) else 0,  # apagados en un Congreso de la época
		"circunscripciones": (ce.get("senadores_por_region", _NADA) as Dictionary).size(), "jefes": jefes().size(), "sin_congreso": _m.legal.sin_congreso(),
		"cargo_region": CargoRegional.gobernador(_m.mod.voz.datos.get("textos", _NADA), false, CargoRegional.fecha(_m)),  # «Intendente de {region}» antes de 2021
		"cargo_nombra": CargoRegional.nombra(_m.mod.voz.datos.get("textos", _NADA), CargoRegional.fecha(_m))}
