class_name MotorExterior
extends RefCounted
## Política exterior con los vecinos (dueño, 15-dic-2026, idea 6 aprobada: «cumbres, tratados y tensiones con los vecinos»).
## Tensión ilustrativa de 0 a 100 con Perú, Bolivia y Argentina (leyes.json › exterior): deriva cada semana hacia su base (que sube con un
## gobierno vecino distante y baja con uno afín, según el resultado ficticio de EleccionesVecinas) y la mueven los incidentes, tus gestos,
## las cumbres, los tratados y las tendencias virales. Cada punto sobre la base resta relación (MotorEventos.relacion_exterior: mapa del
## continente y Mundo). Tensión alta o crisis cuesta capital e inversión cada semana. Cada vecino tiene un líder ficticio con cara y líneas.
## Los incidentes salen en el cupo compartido de eventos (RitmoEventos, fuente «exterior»); las cumbres (APEC, Alianza del Pacífico,
## Mercosur; membresías reales con fuente) tienen fecha. Los tratados van en TratadosExterior. Azar propio (Huella.fnv32). Estado:
## estado.extra["exterior"] = {ten: {iso: x}, rel: {iso: d}, g: {iso: semana del último gesto}, pend: {evid: {...}}, u: último incidente,
## cum: {cumbre:año: opción}, resp: última respuesta, trat: ver TratadosExterior}.

const _NADA := {}
var _ref: WeakRef
var tratados: TratadosExterior
var _doy0 := -1  # día del año (0 = 1 de enero) del inicio del primer mandato


func _init(p_motor: MotorTurno) -> void:
	_ref = weakref(p_motor)
	tratados = TratadosExterior.new(p_motor, self)


var _cfg_c: Dictionary = {}


func cfg() -> Dictionary:
	## Sección leyes.json › exterior ({} si no existe: todo apagado).
	if _cfg_c.is_empty():
		_cfg_c = (_ref.get_ref() as MotorTurno).catalogo_leyes.get("exterior", {})
	return _cfg_c


func activo() -> bool:
	## ¿Hay política exterior con los vecinos? (datos encendidos y etapa de gobierno).
	var c := _cfg_c if not _cfg_c.is_empty() else cfg()
	return not c.is_empty() and bool(c["activo"]) and (_ref.get_ref() as MotorTurno).estado.etapa == "gobierno"


func vecinos() -> Array:
	## Isos de los vecinos con tensión, en el orden de los datos.
	return cfg().get("vecinos", _NADA).keys()


func st() -> Dictionary:
	## Estado (se crea con las tensiones en su base la primera vez).
	var _m: MotorTurno = _ref.get_ref()
	if not _m.estado.extra.has("exterior"):
		var ten := {}
		for iso in vecinos():
			ten[iso] = base(String(iso))
		_m.estado.extra["exterior"] = {"ten": ten, "rel": {}, "g": {}, "pend": {}, "u": -1000, "cum": {}, "resp": {}, "trat": {"neg": {}, "hechos": {}}}
	return _m.estado.extra["exterior"]


var _lc: Dictionary = {}  # iso -> [[día de su elección, «afin»/«distante»], …] en el orden de los datos (caché: no es estado)
var _lc_de: Variant = null  # catálogo de leyes y semilla con que se armó _lc
var _lc_sd := 0


func lider_clave(iso: String) -> String:
	## «actual», o «afin»/«distante» si ya votó la elección que cambia al líder (resultado ficticio de EleccionesVecinas).
	## El día de cada elección y su resultado solo dependen de los datos y de la semilla: se arman una vez por vecino y cada consulta
	## solo compara con el día de hoy (la última elección ya votada manda, como al recorrer la lista).
	var _m: MotorTurno = _ref.get_ref()
	var vc := _m.mod.vecinas
	_lc_al_dia(_m)
	var tab: Variant = _lc.get(iso)
	if tab == null:
		tab = []
		var id := String(cfg()["vecinos"].get(iso, _NADA).get("eleccion", ""))
		for el in _m.catalogo_leyes["elecciones_vecinas"]["lista"] if id != "" else []:
			if String(el["id"]) == id:
				tab.append([vc._dia(el), "afin" if vc.afin(el) else "distante"])
		_lc[iso] = tab
	var res := "actual"
	if not (tab as Array).is_empty():
		var hoy := vc._hoy()
		for x in tab:
			if int(x[0]) < hoy:
				res = x[1]
	return res


func _lc_al_dia(_m: MotorTurno) -> void:
	if not is_same(_lc_de, _m.catalogo_leyes) or _lc_sd != _m.estado.semilla:
		_lc_de = _m.catalogo_leyes
		_lc_sd = _m.estado.semilla
		_lc = {}


func lider(iso: String) -> Dictionary:
	## Líder ficticio vigente del vecino: {nombre, cargo, retrato, clave}.
	var lideres: Dictionary = cfg()["vecinos"].get(iso, _NADA).get("lideres", _NADA)
	var k := lider_clave(iso)
	var l: Dictionary = (lideres.get(k, lideres.get("actual", _NADA)) as Dictionary).duplicate()
	l["clave"] = k
	return l


func base(iso: String) -> float:
	## Tensión de equilibrio con el vecino: la de los datos, corrida por el gobierno que eligió (afín baja, distante sube).
	var c := cfg()
	var k := lider_clave(iso)
	return float(c["vecinos"][iso]["base"]) + (float(c["base_afin"]) if k == "afin" else (float(c["base_distante"]) if k == "distante" else 0.0))


func tension(iso: String) -> float:
	## Tensión actual con el vecino (0 a 100); la base si aún no hay estado.
	var e := (_ref.get_ref() as MotorTurno).estado
	if not e.extra.has("exterior"):
		return base(iso) if cfg().get("vecinos", _NADA).has(iso) else 0.0
	return float(e.extra["exterior"]["ten"].get(iso, 0.0))


func nivel(iso: String) -> String:
	## «calma», «roce», «tension» o «crisis».
	var ext: Variant = (_ref.get_ref() as MotorTurno).estado.extra.get("exterior")
	var t := float(ext["ten"].get(iso, 0.0)) if ext != null else tension(iso)
	for nv in (_cfg_c if not _cfg_c.is_empty() else cfg())["niveles"]:
		if t >= float(nv["desde"]):
			return String(nv["id"])
	return "calma"


func sumar_tension(iso: String, delta: float) -> void:
	## Sube o baja la tensión con un vecino (0 a 100). Ignora países sin tensión.
	if not cfg().get("vecinos", _NADA).has(iso):
		return
	var ten: Dictionary = st()["ten"]
	ten[iso] = clampf(float(ten.get(iso, base(iso))) + delta, 0.0, 100.0)


func sumar_relacion(iso: String, delta: float) -> void:
	## Relación ganada o perdida por tratados y cumbres (se suma en MotorEventos.relacion_exterior).
	var rel: Dictionary = st()["rel"]
	rel[iso] = float(rel.get(iso, 0.0)) + delta


func delta_relacion(iso: String) -> float:
	## Lo que la política exterior suma a la relación: lo ganado en tratados y cumbres menos la tensión sobre la base. O(1).
	var e := (_ref.get_ref() as MotorTurno).estado
	if not e.extra.has("exterior"):
		return 0.0
	var s: Dictionary = e.extra["exterior"]
	var d := float(s["rel"].get(iso, 0.0))
	if s["ten"].has(iso):
		d -= maxf(0.0, float(s["ten"][iso]) - float(cfg()["vecinos"][iso]["base"])) * float(cfg()["rel_por_punto"])
	return d


func amanecer() -> void:
	## Cada semana de gobierno: la tensión deriva hacia su base, cobra lo que cuesta una tensión alta, vencen las decisiones sin respuesta
	## y avanzan las rondas de los tratados.
	var _m: MotorTurno = _ref.get_ref()
	if not activo():
		return
	var c := cfg()
	var s := st()
	var ten: Dictionary = s["ten"]
	var cap := 0.0
	var inv := 0.0
	var r := _tensiones_nativas(_m, ten)
	if not r.is_empty():  # = el recorrido de abajo, en C++ (mismo resultado)
		cap = r[0]
		inv = r[1]
	else:
		for iso in ten:
			var t := float(ten[iso])
			ten[iso] = t + (base(String(iso)) - t) * float(c["deriva"])
			var ef: Dictionary = c["efectos_nivel"].get(nivel(String(iso)), _NADA)
			cap += float(ef.get("capital", 0.0))
			inv += float(ef.get("inversion", 0.0))
	if cap != 0.0:
		_m.fx.sumar_ind("capital", cap, String(c["texto_motivo"]))
	if inv != 0.0:
		_m.economia.ajustar({"inversion": inv})
	var ahora := _m.eventos.semana_abs()
	var pend: Dictionary = s["pend"]
	for evid in pend.keys():
		if ahora >= int(pend[evid]["vence"]):
			_vencer(String(evid))
	tratados.amanecer()


var _nat: Object = null  # NucleoExterior (C++) o null: ruta GDScript
var _nat_visto := false


func _tensiones_nativas(_m: MotorTurno, ten: Dictionary) -> PackedFloat64Array:
	## Ruta nativa del recorrido de amanecer() (NucleoExterior, docs/NATIVO.md): mueve las tensiones y devuelve [capital, inversión];
	## [] si no hay ruta nativa (sigue la de GDScript). La caché del líder de cada vecino (_lc) se arma aquí, como la arma lider_clave.
	if not _nat_visto:  # se decide una vez por motor
		_nat_visto = true
		_nat = Nativo.crear("NucleoExterior")
		if _nat != null and not bool(_nat.configurar(cfg())):
			_nat = null  # datos que la ruta nativa no conoce
	if _nat == null:
		return PackedFloat64Array()
	_lc_al_dia(_m)
	for iso in ten:
		if not _lc.has(iso):
			lider_clave(String(iso))
	return _nat.tensiones(ten, _lc, _m.mod.vecinas._hoy())


# ---------------------------------------------------------------- Gestos
func semanas_para_gesto(iso: String) -> int:
	## Semanas que faltan para el próximo gesto con ese vecino (0 = ya).
	var _m: MotorTurno = _ref.get_ref()
	var u := int(st()["g"].get(iso, -1000))
	return maxi(0, u + int(cfg()["gesto_cada_semanas"]) - _m.eventos.semana_abs())


func _gesto_cfg(id: String) -> Dictionary:
	for g in cfg()["gestos"]:
		if String(g["id"]) == id:
			return g
	return _NADA


func verificar_gesto(iso: String, gesto: String) -> Dictionary:
	## ¿Se puede hacer el gesto (llamar o endurecer) con el vecino ahora? {ok} o {ok:false, razon}.
	var e := (_ref.get_ref() as MotorTurno).estado
	if not activo():
		return {"ok": false, "razon": "exterior_fuera_de_etapa"}
	var g := _gesto_cfg(gesto)
	if g.is_empty() or not cfg()["vecinos"].has(iso):
		return {"ok": false, "razon": "exterior_invalido"}
	if semanas_para_gesto(iso) > 0:
		return {"ok": false, "razon": "exterior_gesto_reciente"}
	if e.pa_actual < int(g["costo_movimientos"]):
		return {"ok": false, "razon": "pa_insuficiente", "costo": int(g["costo_movimientos"])}
	if e.ind("capital") < float(g["costo_capital"]):
		return {"ok": false, "razon": "exterior_sin_capital"}
	return {"ok": true}


func gesto(iso: String, id: String) -> Dictionary:
	## Llama al líder vecino (baja la tensión) o endurece el tono (la sube y gusta a los tuyos). {ok, tension} o {ok:false, razon}.
	var v := verificar_gesto(iso, id)
	if not bool(v["ok"]):
		return v
	(_ref.get_ref() as MotorTurno).estado.registrar_entrada("ext", {"modulo": "exterior", "accion": "gesto", "a": iso, "b": id})
	return _gesto(iso, id)


func _gesto(iso: String, id: String) -> Dictionary:
	var _m: MotorTurno = _ref.get_ref()
	var g := _gesto_cfg(id)
	_m.estado.pa_actual -= int(g["costo_movimientos"])
	var motivo := String(cfg()["texto_motivo"])
	if float(g["costo_capital"]) > 0.0:
		_m.fx.sumar_ind("capital", -float(g["costo_capital"]), motivo)
	for ef in g["efectos"]:
		_m.fx.sumar_ind(String(ef["ind"]), float(ef["delta"]), motivo)
	sumar_tension(iso, float(g["tension"]))
	st()["g"][iso] = _m.eventos.semana_abs()
	_m.estado.registrar_accion("exterior_gesto", {"iso": iso, "gesto": id}, true)
	return {"ok": true, "tension": tension(iso), "efectos": g["efectos"]}


# ---------------------------------------------------------------- Incidentes (cupo compartido) y cumbres (con fecha)
func incidente(_ocurridos: Array) -> Array[Dictionary]:
	## Fuente «exterior» del cupo compartido (RitmoEventos): a lo más un incidente con el vecino más tenso, si toca.
	var _m: MotorTurno = _ref.get_ref()
	var res: Array[Dictionary] = []
	if not activo():
		return res
	var c: Dictionary = cfg()["incidentes"]
	var s := st()
	var ahora := _m.eventos.semana_abs()
	if _m.estado.turno_actual <= int(c["semana_minima"]) or ahora - int(s["u"]) < int(c["separacion"]):
		return res
	for evid in s["pend"]:
		if String(s["pend"][evid]["tipo"]) == "incidente":
			return res
	var total := 0.0
	for iso in vecinos():
		total += tension(String(iso)) + 1.0
	var h := Huella.fnv32("%d:%d:exterior_incidente" % [_m.estado.semilla, ahora])
	var maxt := 0.0
	for iso in vecinos():
		maxt = maxf(maxt, tension(String(iso)))
	if float(h % 10000) / 10000.0 >= float(c["prob_base"]) + float(c["prob_por_tension"]) * maxt:
		return res
	var r := float((h / 10000) % 10000) / 10000.0 * total
	var iso_e := String(vecinos().back())
	for iso in vecinos():
		r -= tension(String(iso)) + 1.0
		if r <= 0.0:
			iso_e = String(iso)
			break
	var lista: Array = c["lista"][iso_e]
	var inc: Dictionary = lista[(h / 7) % lista.size()]
	s["u"] = ahora
	sumar_tension(iso_e, float(c["inmediato_tension"]))
	_m.estado.registrar_accion("exterior_incidente", {"iso": iso_e, "clave": String(inc["clave"])}, true)
	var ops: Array = c["opciones"]
	var evid := "exg_inc_%s_%d" % [iso_e, ahora]
	s["pend"][evid] = {"tipo": "incidente", "iso": iso_e, "clave": String(inc["clave"]), "vence": ahora + int(c["plazo_semanas"])}
	res.append(_evento(evid, iso_e, String(inc["titulo"]), String(inc["descripcion"]), ops, cfg()["textos"]["opciones"]))
	return res


func _dia_anio() -> int:
	## Día del año (0 = 1 de enero) del primer día de la semana en curso.
	var _m: MotorTurno = _ref.get_ref()
	if _doy0 < 0:
		var f := String(_m.catalogo_leyes["calendario"]["fecha_inicio_mandato"])
		var ini := Time.get_unix_time_from_datetime_string(f + "T00:00:00")
		var ene := Time.get_unix_time_from_datetime_string(f.left(4) + "-01-01T00:00:00")
		_doy0 = int((ini - ene) / 86400)
	var e := _m.estado
	return (_doy0 + (e.dia_actual - 1) + (e.dias_carrera if e.ciclo > 1 else 0)) % 365


func cumbres_semana() -> Array[Dictionary]:
	## Cumbres que caen en la semana (eventos con fecha: no gastan fichas del cupo). Una por cumbre y año.
	var _m: MotorTurno = _ref.get_ref()
	var res: Array[Dictionary] = []
	if not activo():
		return res
	var d0 := _dia_anio()
	var dpt := _m.estado.dias_por_turno
	for cu in cfg()["cumbres"]:
		var dd := posmod(int(cu["dia_anio"]) - d0, 365)
		if dd >= dpt:
			continue  # lo común: la cumbre no cae en esta semana
		var clave := "%s:%d" % [String(cu["id"]), (_m.eventos.semana_abs() * dpt + _doy0) / 365]  # una por cumbre y año
		if st()["cum"].has(clave):
			continue
		var s := st()
		s["cum"][clave] = ""
		var ahora := _m.eventos.semana_abs()
		var iso := String(cu["vecinos"][0])
		for v in cu["vecinos"]:
			if tension(String(v)) > tension(iso):
				iso = String(v)
		var evid := "exg_cum_%s_%d" % [String(cu["id"]), ahora]
		s["pend"][evid] = {"tipo": "cumbre", "iso": iso, "clave": clave, "cumbre": String(cu["id"]), "vence": ahora + int(cu["plazo_semanas"])}
		var tx: Dictionary = cfg()["textos"]["cumbres"][String(cu["id"])]
		var ev := _evento(evid, iso, String(tx["nombre"]), String(tx["descripcion"]), cfg()["cumbre_opciones"], cfg()["textos"]["cumbre_opciones"])
		ev["menor"] = false
		res.append(ev)
		_m.estado.registrar_accion("exterior_cumbre", {"cumbre": String(cu["id"])}, true)
	return res


func _evento(evid: String, iso: String, titulo: String, desc: String, ops: Array, textos: Dictionary) -> Dictionary:
	var l := lider(iso)
	var vista: Array = []
	for o in ops:
		var efs: Array = (o["efectos"] as Array).duplicate(true)
		if float(o["tension"]) != 0.0:
			efs.append({"ind": "tension", "delta": float(o["tension"])})
		vista.append({"texto": String(textos[String(o["id"])]).replace("{nombre}", String(l["nombre"])), "efectos": efs})
	var lineas: Dictionary = cfg()["textos"]["lineas"].get(iso, _NADA)
	var del_nivel: Array = lineas.get(nivel(iso), [""])
	return {"id": evid, "titulo": titulo, "descripcion": desc, "hora": "10:00", "votacion": null, "efectos": [], "menor": false, "pais": iso,
		"opciones": vista, "personaje": {"id": "lider_" + iso, "nombre": l["nombre"], "rol": l["cargo"], "grupo": "exterior", "retrato": l["retrato"]},
		"linea": String(del_nivel[Huella.fnv32(evid) % del_nivel.size()])}


func pendiente(evid: String) -> Dictionary:
	## Decisión pendiente de un incidente o una cumbre ({} si no).
	return st()["pend"].get(evid, _NADA)


func decidir(evid: String, idx: int) -> Dictionary:
	## Tu respuesta a un incidente o una cumbre (ids «exg_», desde MotorEventos.decidir). Mismo formato que MotorEventos.decidir.
	var p := pendiente(evid)
	if p.is_empty():
		return {"ok": false, "razon": "evento_sin_decision"}
	if idx < 0 or idx >= _ops(p).size():
		return {"ok": false, "razon": "opcion_invalida"}
	(_ref.get_ref() as MotorTurno).estado.registrar_entrada("ext", {"modulo": "exterior", "accion": "decidir", "a": evid, "b": str(idx)})
	return _resolver(evid, idx)


func _ops(p: Dictionary) -> Array:
	return cfg()["incidentes"]["opciones"] if String(p["tipo"]) == "incidente" else cfg()["cumbre_opciones"]


func _resolver(evid: String, idx: int) -> Dictionary:
	var _m: MotorTurno = _ref.get_ref()
	var s := st()
	var p: Dictionary = s["pend"][evid]
	s["pend"].erase(evid)
	var o: Dictionary = _ops(p)[idx]
	var iso := String(p["iso"])
	var motivo := String(cfg()["texto_motivo"])
	for ef in o["efectos"]:
		_m.fx.sumar_ind(String(ef["ind"]), float(ef["delta"]), motivo)
	if not (o.get("economia", _NADA) as Dictionary).is_empty():
		_m.economia.ajustar(o["economia"])
	sumar_tension(iso, float(o["tension"]))
	if p.has("cumbre"):
		s["cum"][String(p["clave"])] = String(o["id"])
	s["resp"] = {"id": evid, "idx": idx, "iso": iso, "bien": float(o["tension"]) < 0.0}
	_m.estado.registrar_accion("exterior_decision", {"iso": iso, "opcion": String(o["id"])}, true)
	return {"ok": true, "renuncia": {}, "efectos": o["efectos"], "salio_mal": false, "efectos_riesgo": [], "futuro": 0, "congreso": false, "rapida": []}


func _vencer(evid: String) -> void:
	## Nadie respondió: un incidente ignorado sube la tensión; a la cumbre va el canciller.
	var s := st()
	var p: Dictionary = s["pend"][evid]
	if String(p["tipo"]) == "incidente":
		s["pend"].erase(evid)
		sumar_tension(String(p["iso"]), float(cfg()["incidentes"]["vencido_tension"]))
	else:
		var ops: Array = cfg()["cumbre_opciones"]
		_resolver(evid, ops.size() - 1)


func reaccion(evid: String, idx: int) -> Dictionary:
	## Lo que dice el líder vecino tras tu respuesta (formato de AgendasElenco.reaccion); {} si no es un evento suyo.
	var u: Dictionary = st().get("resp", _NADA)
	if String(u.get("id", "")) != evid or int(u.get("idx", -1)) != idx:
		return {}
	var iso := String(u["iso"])
	var l := lider(iso)
	var bien := bool(u["bien"])
	var lineas: Array = cfg()["textos"]["lineas"][iso]["calma" if bien else "tension"]
	return {"quien": l["nombre"], "cargo": l["cargo"], "grupo": "exterior", "retrato": l["retrato"], "personaje": "lider_" + iso,
		"texto": String(lineas[Huella.fnv32(evid) % lineas.size()]), "emocion": "feliz" if bien else "molesto", "gesto": "asentir" if bien else "negar"}


func reproducir(ent: Dictionary) -> void:
	## Replay de una entrada «ext» del módulo «exterior».
	match String(ent["accion"]):
		"gesto":
			if bool(verificar_gesto(String(ent["a"]), String(ent["b"]))["ok"]):
				_gesto(String(ent["a"]), String(ent["b"]))
		"decidir":
			var p := pendiente(String(ent["a"]))
			if not p.is_empty() and int(ent["b"]) >= 0 and int(ent["b"]) < _ops(p).size():
				_resolver(String(ent["a"]), int(ent["b"]))
		_:
			tratados.reproducir(ent)
