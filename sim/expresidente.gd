class_name Expresidente
extends RefCounted
## «Después de La Moneda» (idea 2 de las cinco del 23-dic-2026; docs/DECISIONES.md §R21). Al cerrar el mandato (completo o caído) se abre una
## etapa opcional de 8 trimestres de vida pública: cada trimestre eliges un foco entre apoyar a un sucesor, escribir tus memorias o enfrentar
## una investigación (solo si dejaste esqueletos). Cada camino cierra con una decisión, y al final eliges qué ser al dejar La Moneda: volver a
## competir, la academia, un organismo internacional, tu fundación, directorios o el retiro. No corre el motor semanal: solo lee el estado final
## y sortea con Huella. Lo que hiciste suma o resta al legado de tu próxima campaña (legado_carrera, mismo tope). Se registra como entradas
## «ext» (modulo «expres») para el replay. Cifras en data/leyes.json › expresidente.

const MODULO := "expres"
const CAMINOS := ["sucesor", "memorias", "investigacion"]
const MIRAR := "mirar"  # «Solo mirar»: un trimestre sin foco, mirando qué hace el nuevo gobierno con lo tuyo
const _NADA := {}

var _ref: WeakRef


func _init(p_motor: MotorTurno) -> void:
	_ref = weakref(p_motor)


func cfg() -> Dictionary:
	## Sección leyes.json › expresidente ({} si no existe: la etapa no se ofrece).
	return (_ref.get_ref() as MotorTurno).catalogo_leyes.get("expresidente", _NADA)


func estado() -> Dictionary:
	## Estado de la etapa de este periodo ({} si no empezó).
	var e := (_ref.get_ref() as MotorTurno).estado
	var st: Dictionary = e.extra.get(MODULO, _NADA)
	return st if not st.is_empty() and int(st["ciclo"]) == e.ciclo else _NADA


func disponible() -> bool:
	## ¿Se ofrece la etapa? Tras un gobierno cerrado (completo o caído), fuera del modo historia y con la sección en los datos.
	var _m: MotorTurno = _ref.get_ref()
	return not cfg().is_empty() and _m.estado.etapa in ["fin_mandato", "crisis"] and ModoHistoria.id_de(_m.estado) == ""


func terminada() -> bool:
	## ¿Ya elegiste qué ser? (la etapa quedó cerrada).
	return String(estado().get("destino", "")) != ""


func esqueletos() -> Array[String]:
	## Lo que puede abrir una investigación: caso abierto, gobierno caído, caja en rojo y un rival fuerte.
	var _m: MotorTurno = _ref.get_ref()
	var c: Dictionary = cfg()["investigacion"]
	var res: Array[String] = []
	if not _m.mod.casos.abierto().is_empty():
		res.append("caso")
	if _m.estado.etapa == "crisis":
		res.append("caida")
	if _m.estado.ind("fiscal") < float(c["fiscal_bajo"]):
		res.append("deuda")
	if _m.mod.nemesis.activo() and _m.mod.nemesis.fuerza() >= float(c["rival_fuerte"]):
		res.append("rival")
	return res


func iniciar() -> Dictionary:
	## Abre la etapa (o la retoma si ya estaba abierta). Lee el estado final: reputación = aprobación, influencia = capital político.
	var _m: MotorTurno = _ref.get_ref()
	if not disponible():
		return {"ok": false, "razon": "sin_etapa"}
	if not estado().is_empty():
		return {"ok": true}
	var esq := esqueletos()
	var c := cfg()
	var rep := _m.estado.ind("aprobacion") - (float(c.get("rep_caida", 0.0)) if _m.estado.etapa == "crisis" else 0.0)  # caer pesa más que terminar
	_m.estado.extra[MODULO] = {"ciclo": _m.estado.ciclo, "t": 0, "rep": snappedf(clampf(rep, 0.0, 100.0), 0.01),
			"inf": snappedf(clampf(_m.estado.ind("capital") * float(c["influencia_por_capital"]), 0.0, 100.0), 0.01),
			"presion": float(c["investigacion"]["presion_inicial"]) * float(esq.size()) if not esq.is_empty() else 0.0,
			"esq": esq, "foco": {"sucesor": 0, "memorias": 0, "investigacion": 0, MIRAR: 0}, "cierres": {}, "pend": "", "sucesor": "", "destino": "", "log": []}
	_m.estado.registrar_entrada("ext", {"modulo": MODULO, "accion": "iniciar", "a": "", "b": ""})
	return {"ok": true}


func caminos() -> Array[String]:
	## Caminos abiertos este trimestre (la investigación solo con esqueletos y mientras no se cierre).
	var st := estado()
	var res: Array[String] = []
	for k in CAMINOS:
		if k == "investigacion" and ((st["esq"] as Array).is_empty() or (st["cierres"] as Dictionary).has(k)):
			continue
		res.append(k)
	res.append(MIRAR)
	return res


func candidatos() -> Array[Dictionary]:
	## Sucesores posibles: hasta 3 ministros de tu gabinete (su lealtad contigo pesa) y alguien del partido. [{id, nombre, piso}]
	var _m: MotorTurno = _ref.get_ref()
	var c: Dictionary = cfg()["sucesor"]
	var res: Array[Dictionary] = []
	for id in _m.estado.gabinete:
		if res.size() >= int(c["max_ministros"]) or not _m.catalogo_ministros.has(id):
			continue
		var leal := _m.mod.consultas.lealtad(_m.gabinete.slot_de(id))
		res.append({"id": id, "nombre": String(_m.catalogo_ministros[id].get("alias", id)), "piso": float(c["piso_ministro"]) + leal * float(c["por_lealtad"])})
	res.append({"id": "partido", "nombre": "", "piso": float(c["piso_partido"])})
	return res


func pide_cierre() -> String:
	## Camino cuya decisión de cierre espera antes del próximo trimestre («» si ninguno).
	return String(estado().get("pend", ""))


func azar(sal: String) -> float:
	## Sorteo determinista 0..1 de la semilla, el ciclo, el trimestre y `sal` (sin tocar el RNG del motor).
	var _m: MotorTurno = _ref.get_ref()
	var st := estado()
	return float(Huella.fnv32("%d:%d:%d:%s" % [_m.estado.semilla, _m.estado.ciclo, int(st.get("t", 0)), sal]) % 10000) / 10000.0


func enfocar(camino: String, sucesor: String = "") -> Dictionary:
	## Juega un trimestre con ese foco (`sucesor`: a quién bendices la primera vez que eliges apoyar a un sucesor).
	var v := _verificar_foco(camino, sucesor)
	if not bool(v["ok"]):
		return v
	(_ref.get_ref() as MotorTurno).estado.registrar_entrada("ext", {"modulo": MODULO, "accion": "foco", "a": camino, "b": sucesor})
	_foco(camino, sucesor)
	return {"ok": true}


func _verificar_foco(camino: String, sucesor: String) -> Dictionary:
	var st := estado()
	if st.is_empty() or terminada():
		return {"ok": false, "razon": "sin_etapa"}
	if int(st["t"]) >= int(cfg()["trimestres"]):
		return {"ok": false, "razon": "etapa_completa"}
	if pide_cierre() != "":
		return {"ok": false, "razon": "falta_cierre"}
	if not caminos().has(camino):
		return {"ok": false, "razon": "camino_cerrado"}
	if camino == "sucesor" and String(st["sucesor"]) == "" and not candidatos().any(func(x: Dictionary) -> bool: return String(x["id"]) == sucesor):
		return {"ok": false, "razon": "sin_sucesor"}
	return {"ok": true}


func _foco(camino: String, sucesor: String) -> void:
	var st := estado()
	var c := cfg()
	var ef: Dictionary = c["caminos"][camino]
	if camino == "sucesor" and String(st["sucesor"]) == "":
		st["sucesor"] = sucesor
	var ruido := (azar("ruido") - 0.5) * 2.0 * float(c["ruido"])
	_mover(st, float(ef["rep"]) + ruido, float(ef["inf"]))
	st["presion"] = maxf(0.0, float(st["presion"]) + float(ef.get("presion", 0.0)))
	if camino != "investigacion" and caminos().has("investigacion"):  # una investigación desatendida avanza sola
		var inv: Dictionary = c["investigacion"]
		st["presion"] = minf(100.0, float(st["presion"]) + float(inv["presion_trimestre"]))
		_mover(st, -float(inv["rep_desatendida"]), 0.0)
	st["foco"][camino] = int(st["foco"][camino]) + 1
	st["t"] = int(st["t"]) + 1
	(st["log"] as Array).append(camino)
	if camino != MIRAR and int(st["foco"][camino]) >= int(c["focos_cierre"]) and not (st["cierres"] as Dictionary).has(camino):
		st["pend"] = camino


static func _mover(st: Dictionary, rep: float, inf: float) -> void:
	st["rep"] = snappedf(clampf(float(st["rep"]) + rep, 0.0, 100.0), 0.01)
	st["inf"] = snappedf(clampf(float(st["inf"]) + inf, 0.0, 100.0), 0.01)


func cerrar_camino(opcion: String) -> Dictionary:
	## Decisión de cierre del camino pendiente (sucesor: campana / silencio; memorias: todo / prudencia; investigación: colaborar / defenderse).
	var st := estado()
	var camino := pide_cierre()
	if camino == "" or not (cfg()["caminos"][camino]["cierre"] as Dictionary).has(opcion):
		return {"ok": false, "razon": "sin_cierre"}
	(_ref.get_ref() as MotorTurno).estado.registrar_entrada("ext", {"modulo": MODULO, "accion": "cierre", "a": camino, "b": opcion})
	return _cierre(st, camino, opcion)


func _cierre(st: Dictionary, camino: String, opcion: String) -> Dictionary:
	var o: Dictionary = cfg()["caminos"][camino]["cierre"][opcion]
	var res := opcion
	if o.has("prob"):  # resultado sorteado: el sucesor gana o pierde; la defensa sale bien o termina en formalización
		var p := clampf(float(o["prob"]["base"]) + float(o["prob"].get("por_rep", 0.0)) * (float(st["rep"]) - float(cfg()["rep_neutra"])) - float(o["prob"].get("por_presion", 0.0)) * float(st["presion"]) + (_piso_sucesor(st) if camino == "sucesor" else 0.0), float(cfg()["prob_min"]), float(cfg()["prob_max"]))
		res = opcion + ("_bien" if azar("cierre_" + camino) < p else "_mal")
	var ef: Dictionary = o["efectos"][res] if o.has("prob") else o["efectos"]
	_mover(st, float(ef.get("rep", 0.0)), float(ef.get("inf", 0.0)))
	if camino == "memorias" and opcion == "todo":  # tus exministros dolidos responden con su propio libro
		_mover(st, -float(o["por_choque"]) * float(mini(int(o["choques_max"]), _dolidos())), 0.0)
	if camino == "investigacion":
		st["presion"] = 0.0
	st["cierres"][camino] = res
	st["pend"] = ""
	return {"ok": true, "resultado": res}


func _piso_sucesor(st: Dictionary) -> float:
	for x in candidatos():
		if String(x["id"]) == String(st["sucesor"]):
			return float(x["piso"])
	return 0.0


func _dolidos() -> int:
	## Exministros con lealtad negativa en sus carteras (los que escribirían contra ti).
	var _m: MotorTurno = _ref.get_ref()
	var n := 0
	var leal: Dictionary = _m.estado.extra.get("consultas", _NADA).get("leal", _NADA)
	for slot in leal:
		if float(leal[slot]) < 0.0:
			n += 1
	return n


func destinos() -> Array[Dictionary]:
	## Qué puedes ser al dejar La Moneda, con lo que hiciste: [{id, nombre, texto, ok, falta}] en el orden de los datos.
	var st := estado()
	var res: Array[Dictionary] = []
	for d in cfg()["destinos"]:
		if bool(d.get("carrera", false)) and not CarreraMoneda.ofrece(_ref.get_ref() as MotorTurno):
			continue  # 26-dic-2026: «Buscar otro cargo público» solo donde se puede volver a la Carrera
		var r: Dictionary = d["requiere"]
		var falta := ""
		if float(st["rep"]) < float(r.get("rep", 0.0)):
			falta = "rep"
		elif float(st["inf"]) < float(r.get("inf", 0.0)):
			falta = "inf"
		elif bool(r.get("sin_formalizar", false)) and _formalizado(st):
			falta = "formalizado"
		res.append({"id": String(d["id"]), "nombre": String(d["nombre"]), "texto": String(d["texto"]), "ok": falta == "", "falta": falta})
	return res


func _formalizado(st: Dictionary) -> bool:
	var inv := String((st["cierres"] as Dictionary).get("investigacion", ""))
	return inv == "defenderse_mal" or (inv == "" and float(st["presion"]) >= float(cfg()["investigacion"]["formaliza_desde"]))


func elegir_destino(id: String) -> Dictionary:
	## Cierra la etapa con qué ser al dejar La Moneda (solo tras los 8 trimestres y sin cierres pendientes).
	var st := estado()
	if st.is_empty() or terminada() or int(st["t"]) < int(cfg()["trimestres"]) or pide_cierre() != "":
		return {"ok": false, "razon": "sin_destino"}
	if not destinos().any(func(d: Dictionary) -> bool: return String(d["id"]) == id and bool(d["ok"])):
		return {"ok": false, "razon": "destino_cerrado"}
	(_ref.get_ref() as MotorTurno).estado.registrar_entrada("ext", {"modulo": MODULO, "accion": "destino", "a": id, "b": ""})
	_destino(st, id)
	return {"ok": true, "bono": float(st["bono"])}


func _destino(st: Dictionary, id: String) -> void:
	var c := cfg()
	st["destino"] = id
	var b := (float(st["rep"]) - float(c["rep_neutra"])) / float(c["legado"]["rep_por_punto"])
	for d in c["destinos"]:
		if String(d["id"]) == id:
			b += float(d.get("bono", 0.0))
	st["bono"] = snappedf(clampf(b, -float(c["legado"]["tope"]), float(c["legado"]["tope"])), 0.01)
	(_ref.get_ref() as MotorTurno).estado.resultado_final["bono_expres"] = st["bono"]


func a_carrera() -> bool:
	## ¿Elegiste buscar otro cargo público? (la Carrera sigue desde la pantalla del epílogo, FlujoCarrera.desde_moneda).
	return terminada() and bool(_buscar_destino(String(estado()["destino"])).get("carrera", false))


func vuelve() -> bool:
	## ¿Elegiste volver a competir? (la carrera sigue desde la pantalla del epílogo).
	return terminada() and bool(_buscar_destino(String(estado()["destino"])).get("sigue", false))


func _buscar_destino(id: String) -> Dictionary:
	for d in cfg()["destinos"]:
		if String(d["id"]) == id:
			return d
	return _NADA


func noticia(t: int) -> Dictionary:
	## Qué hizo el nuevo gobierno con lo tuyo en el trimestre `t`: {texto, ley, obra} (texto de leyes.json › expresidente › noticias, con
	## {ley} y {obra} en el lugar de una de tus leyes y una de tus obras terminadas del periodo; si no dejaste ninguna, esa tarjeta no sale;
	## {} sin textos). Solo lectura: un orden fijo por semilla y periodo, así los trimestres no repiten texto mientras la lista alcance.
	var _m: MotorTurno = _ref.get_ref()
	var nt: Dictionary = cfg().get("noticias", _NADA)
	if nt.is_empty():
		return _NADA
	var propio := SucesionCarrera.sector_propio(_m)
	var leyes := Desenlaces.leyes_del_periodo(_m)
	var obras := _m.estado.obras_terminadas.slice(int(_m.estado.extra.get("obras_base", 0)))
	var lista: Array = (nt["propio"] if propio else nt["otro"]) if not leyes.is_empty() else []
	if not obras.is_empty():
		lista = lista + (nt.get("propio_obra" if propio else "otro_obra", []) as Array)
	lista = lista + (nt["cualquiera"] as Array)
	var clave := "%d:%d:noticia:" % [_m.estado.semilla, _m.estado.ciclo]
	var orden: Array = range(lista.size())  # sin repetir en la etapa: la lista se baraja una vez (semilla y periodo) y cada trimestre toma el siguiente
	orden.sort_custom(func(a: int, b: int) -> bool:
		var ha := Huella.fnv32(clave + str(a))
		var hb := Huella.fnv32(clave + str(b))
		return ha < hb or (ha == hb and a < b))
	var ley := "" if leyes.is_empty() else String(_m._cartas_por_id[leyes[Huella.fnv32("%d:ley:%d" % [_m.estado.semilla, t]) % leyes.size()]]["titulo"])
	var obra := "" if obras.is_empty() else String(obras[Huella.fnv32("%d:obra:%d" % [_m.estado.semilla, t]) % obras.size()]["nombre"])
	return {"texto": String(lista[orden[t % orden.size()]]), "ley": ley, "obra": obra}


func epilogo() -> Dictionary:
	## {titulo, lineas}: qué quedó de ti (el camino que más trabajaste y cómo cerró cada uno).
	var st := estado()
	var c := cfg()
	var mejor := ""
	for k in CAMINOS:
		if mejor == "" or int(st["foco"][k]) > int(st["foco"][mejor]):
			mejor = k
	var titulos: Dictionary = c["titulos"]
	var clave := String((st["cierres"] as Dictionary).get(mejor, mejor))
	if int(st["foco"][mejor]) == 0 and titulos.has(MIRAR):  # 26-dic-2026: solo miraste; antes salía «El expresidente que eligió sucesor»
		clave = MIRAR
	var lineas: Array[String] = []
	for k in CAMINOS:
		var r := String((st["cierres"] as Dictionary).get(k, ""))
		if r != "":
			lineas.append(String(c["lineas"][r]))
	if (st["cierres"] as Dictionary).get("investigacion", "") == "" and not (st["esq"] as Array).is_empty():
		lineas.append(String(c["lineas"]["formalizado" if _formalizado(st) else "investigacion_abierta"]))
	return {"titulo": String(titulos.get(clave, titulos[mejor])), "lineas": lineas}


static func entrada_carrera(e: EstadoSimulacion, previa: String) -> Dictionary:
	## Fila de estado.carrera al seguir la carrera (= la de MotorMandato), con el aporte de la etapa de expresidente si la jugaste.
	var f := {"ciclo": e.ciclo, "resultado": previa, "puntaje": int(e.resultado_final.get("puntaje", 0)), "aprobacion": snappedf(e.ind("aprobacion"), 0.01), "turnos": e.turno_actual}
	if e.resultado_final.has("bono_expres"):
		f["bono_expres"] = float(e.resultado_final["bono_expres"])
	e.extra.erase(MODULO)  # la etapa ya dejó su huella en la carrera
	return f


func reproducir(ent: Dictionary) -> void:
	## Replay de una entrada «ext» de la etapa.
	match String(ent["accion"]):
		"iniciar":
			iniciar()
		"foco":
			enfocar(String(ent["a"]), String(ent["b"]))
		"cierre":
			cerrar_camino(String(ent["b"]))
		"destino":
			elegir_destino(String(ent["a"]))
