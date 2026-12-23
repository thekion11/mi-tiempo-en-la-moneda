class_name TablaCongreso
extends RefCounted
## Tabla del Congreso y comisiones (ronda 17, 22-dic-2026; dueño: «profunidzar en mecanicas» y «sube el nivel»). Antes cada ley se votaba
## en su fecha, sin cola ni comisión, y el Congreso aprobaba el 95 % de todo. Ahora:
## - Comisiones: cada proyecto con votación pasa por la comisión de su área (leyes.json › tabla_congreso › comisiones). Cada año legislativo
##   (semanas 1, 53, 105 y 157 del gobierno) las presidencias se reparten por D'Hondt entre el oficialismo (tu bancada y tus aliados) y cada
##   bancada de oposición; las bancadas escogen primero las comisiones de lo que rechazan. Si la preside el oficialismo, el informe es
##   favorable (algo de apoyo). Si la preside una bancada hostil al proyecto (Bancadas.inclinacion), puede congelarlo (no llega a la sala)
##   o despacharlo con informe desfavorable (resta votos). Un congelado se libera solo a veces; si pasan `semanas_max` se archiva.
## - Indicaciones: aceptas las de la bancada que preside (el proyecto rinde menos, 1 movimiento): el informe pasa a favorable y se
##   descongela. Urgencias (suma o discusión inmediata, con el capital de leyes.json › agenda): adelantan la votación, obligan a la comisión
##   a despachar (con informe desfavorable si es hostil) y molestan a esa bancada. Usar más urgencias de las que el Congreso tolera en
##   `abuso.ventana` semanas resta apoyo a todos los proyectos.
## - Tabla de la sala: cada semana se votan a lo más `cupo_sala` proyectos; compiten por urgencia y antigüedad, y el resto espera una semana.
## El recargo vigente de cada proyecto queda en p["rt"] (lo suman MotorLegal.votar, MotorAgenda y Bancadas.recargo). Estado:
## estado.extra["tabla"] = {ciclo, anio, pres: {comision: bancada | "*"}, p: {carta: {com, b, cong, sc, inf, h, ind, u, pos, ing}}, urg: [semanas],
## cur}. Decisiones: entradas «ext» (módulo «tabla»). Sin el azar del motor: los sorteos salen de Huella.fnv32. Cifras ilustrativas.

const MODULO := "tabla"
const CLAVE := "tabla"
const GOB := "*"
const _NADA := {}

var _ref: WeakRef


func _init(p_motor: MotorTurno) -> void:
	_ref = weakref(p_motor)


func cfg() -> Dictionary:
	## leyes.json › tabla_congreso ({} si no existe: el módulo queda apagado).
	return (_ref.get_ref() as MotorTurno).catalogo_leyes.get("tabla_congreso", _NADA)


func activo() -> bool:
	## ¿Hay tabla y comisiones? Solo en gobierno con la sección encendida.
	var c := cfg()
	return not c.is_empty() and bool(c.get("activo", false)) and (_ref.get_ref() as MotorTurno).estado.etapa == "gobierno"


func estado() -> Dictionary:
	## Estado del módulo (solo lectura; {} si aún no empieza).
	return (_ref.get_ref() as MotorTurno).estado.extra.get(CLAVE, _NADA)


func _st() -> Dictionary:
	var e := (_ref.get_ref() as MotorTurno).estado
	var st: Dictionary = e.extra.get(CLAVE, _NADA)
	if st.is_empty() or int(st["ciclo"]) != e.ciclo:
		st = {"ciclo": e.ciclo, "anio": -1, "pres": {}, "p": {}, "urg": [], "cur": e.registro_acciones.size()}
		e.extra[CLAVE] = st
	return st


func _sem() -> int:
	return (_ref.get_ref() as MotorTurno).eventos.semana_abs()


# ---------------------------------------------------------------- comisiones
func comision_de(categoria: String) -> Dictionary:
	## Comisión que estudia los proyectos de esa categoría (la de `comision_defecto` si ninguna la nombra).
	var c := cfg()
	for k in c["comisiones"]:
		if (k["categorias"] as Array).has(categoria):
			return k
	for k in c["comisiones"]:
		if String(k["id"]) == String(c["comision_defecto"]):
			return k
	return _NADA


func _repartir(st: Dictionary) -> void:
	## Presidencias del año legislativo: D'Hondt entre el oficialismo y cada bancada de oposición (por escaños en la Cámara).
	var _m: MotorTurno = _ref.get_ref()
	var comp := _m.legal.composicion(_m.estado, true)
	var bs := _m.mod.bancadas.lista()
	var asientos := _m.mod.bancadas.asientos_de(bs, true, int(comp["total"]) - int(comp["propios"]))
	var actores: Array = [[GOB, int(comp["propios"]), [] as Array]]
	for i in range(bs.size()):
		if bool(bs[i]["aliado"]):
			actores[0][1] = int(actores[0][1]) + int(asientos[i])
		elif int(asientos[i]) > 0:
			var p: Dictionary = _m.coalicion.partidos[bs[i]["id"]]
			actores.append([String(bs[i]["id"]), int(asientos[i]), (p["categorias_rechazadas"] as Array) + (p["categorias_pedidas"] as Array)])
	var libres: Array = (cfg()["comisiones"] as Array).map(func(k: Dictionary) -> String: return String(k["id"]))
	var dados: Array[int] = []
	dados.resize(actores.size())
	var pres := {}
	while not libres.is_empty():
		var mejor := 0
		for i in range(actores.size()):  # D'Hondt: el mayor cociente escaños / (presidencias + 1); empates por orden
			if float(actores[i][1]) / float(dados[i] + 1) > float(actores[mejor][1]) / float(dados[mejor] + 1):
				mejor = i
		var elegida := String(libres[0])
		for cat in actores[mejor][2]:  # la oposición escoge primero lo que rechaza (para frenarlo) y después lo que pide
			var k := comision_de(String(cat))
			if libres.has(String(k.get("id", ""))):
				elegida = String(k["id"])
				break
		pres[elegida] = actores[mejor][0]
		libres.erase(elegida)
		dados[mejor] += 1
	st["pres"] = pres


func presidencias() -> Array[Dictionary]:
	## Para la interfaz: [{id, nombre, bancada, sigla, gob}] en el orden de los datos (TablaVista).
	return TablaVista.presidencias(self)


func hostilidad(bid: String, categoria: String) -> float:
	## 0 a 1: cuánto se opone la bancada que preside a un proyecto de esa categoría (0 si lo apoya o es del oficialismo).
	if bid == GOB or bid == "":
		return 0.0
	var h: Dictionary = cfg()["hostilidad"]
	return clampf((float(h["umbral"]) - (_ref.get_ref() as MotorTurno).mod.bancadas.inclinacion(bid, categoria)) / float(h["escala"]), 0.0, 1.0)


static func _azar(semilla: int, ciclo: int, cid: String, sem: int, que: String) -> float:
	return float(Huella.fnv32("%d:%d:%s:%d:%s" % [semilla, ciclo, cid, sem, que]) % 10000) / 10000.0


# ---------------------------------------------------------------- proyectos
func _proyectos() -> Array[Dictionary]:
	## Proyectos que aún van a votación: [{p, agenda}] (la agenda en sus etapas de voto; los de la mano con votación).
	var _m: MotorTurno = _ref.get_ref()
	var res: Array[Dictionary] = []
	for p in _m.estado.agenda:
		if MotorAgenda.ETAPAS_VOTO.has(p["etapa"]) or p["etapa"] == "comision_mixta":
			res.append({"p": p, "agenda": true})
	for p in _m.estado.proyectos_ley:
		if bool(_m.legal.tipo(String(p["tipo_ley"])).get("requiere_votacion", true)):
			res.append({"p": p, "agenda": false})
	return res


func _urg(x: Dictionary) -> String:
	## Urgencia vigente de un proyecto («» si no tiene): la de la agenda o la puesta desde la tabla.
	if bool(x["agenda"]):
		return String(x["p"]["urgencia"])
	return String(estado().get("p", _NADA).get(String(x["p"]["carta_id"]), _NADA).get("u", ""))


func _ingresar(st: Dictionary, x: Dictionary) -> Dictionary:
	## El proyecto llega a su comisión: informe favorable, desfavorable o congelado (sorteo propio con Huella).
	var _m: MotorTurno = _ref.get_ref()
	var p: Dictionary = x["p"]
	var cid := String(p["carta_id"])
	var cat := String(_m._cartas_por_id[cid].get("categoria", ""))
	var com := String(comision_de(cat).get("id", ""))
	var b := String(st["pres"].get(com, GOB))
	var h := hostilidad(b, cat)
	var c: Dictionary = cfg()["congelar"]
	var en := {"com": com, "b": b, "cong": false, "sc": 0, "inf": "fav" if b == GOB else ("desf" if h > 0.0 else "neu"), "h": h, "ind": false, "u": "", "pos": 0, "ing": _sem()}
	var urgente := ["suma", "inmediata"].has(_urg(x))  # con urgencia la comisión debe despachar: no puede congelar
	var pc := minf(float(c["max"]), float(c["base"]) + float(c["por_hostilidad"]) * h) if h > 0.0 else 0.0
	if not urgente and _azar(_m.estado.semilla, _m.estado.ciclo, cid, _sem(), "cong") < pc:
		en["cong"] = true
		_m.estado.registrar_accion("tabla", {"accion": "congelado", "carta": cid, "comision": com, "bancada": b}, true)
	st["p"][cid] = en
	return en


func recargo_de(cid: String, agenda: bool, ab: float = -1.0) -> float:
	## Recargo (fracción de cada cámara) que la tabla le pone hoy a un proyecto: informe, urgencia puesta desde la tabla y abuso de urgencias
	## (`ab`: el abuso ya calculado, para no recontarlo en cada proyecto de la semana).
	var c := cfg()
	var en: Dictionary = estado().get("p", _NADA).get(cid, _NADA)
	var r := abuso() if ab < 0.0 else ab
	if en.is_empty():
		return r
	if String(en["inf"]) == "fav":
		r -= float(c["bono_favorable"]) + (float(c["indicaciones"]["bono"]) if bool(en["ind"]) else 0.0)
	elif String(en["inf"]) == "desf":
		r += float(c["desfavorable"]["recargo_max"]) * float(en["h"])
	if not agenda and String(en["u"]) != "":
		r += float((_ref.get_ref() as MotorTurno).agenda.urgencia(String(en["u"])).get("recargo_votos", 0.0))
	return r


func abuso() -> float:
	## Recargo por abuso de urgencias: las usadas en las últimas `ventana` semanas por sobre las `libres`, con tope.
	var a: Dictionary = cfg().get("abuso", _NADA)
	if a.is_empty():
		return 0.0
	var n := urgencias_recientes()
	return minf(float(a["tope"]), float(maxi(0, n - int(a["libres"]))) * float(a["recargo_por_exceso"]))


func urgencias_recientes() -> int:
	## Urgencias (suma o discusión inmediata) que pusiste en las últimas `abuso.ventana` semanas.
	var desde := _sem() - int(cfg()["abuso"]["ventana"])
	var n := 0
	for s in estado().get("urg", []):
		if int(s) > desde:
			n += 1
	return n


func _leer_urgencias(st: Dictionary) -> void:
	## Las urgencias puestas al presentar proyectos de la agenda (registro «presentar») cuentan para el abuso.
	var _m: MotorTurno = _ref.get_ref()
	var reg := _m.estado.registro_acciones
	var desde := int(st["cur"])
	if desde > reg.size():
		desde = 0
	var pos: Array = _m.mod.reg_idx.al_dia(reg).de("presentar")
	for k in range(IndiceRegistro.desde_pos(pos, desde), pos.size()):
		if ["suma", "inmediata"].has(String(reg[pos[k]]["detalle"].get("urgencia", ""))):
			(st["urg"] as Array).append(_sem())
	st["cur"] = reg.size()
	var lim := _sem() - int(cfg()["abuso"]["ventana"])
	var quedan: Array = []
	for s in st["urg"]:
		if int(s) > lim:
			quedan.append(s)
	st["urg"] = quedan


func amanecer() -> void:
	## Cada semana de gobierno: presidencias del año, proyectos que llegan a comisión, congelados que se liberan o se archivan y recargos.
	if not activo():
		return
	var _m: MotorTurno = _ref.get_ref()
	var st := _st()
	var anio := (_m.estado.turno_actual - 1) / int(cfg()["anio_semanas"])
	if int(st["anio"]) != anio or (st["pres"] as Dictionary).is_empty():
		st["anio"] = anio
		_repartir(st)
	_leer_urgencias(st)
	var c: Dictionary = cfg()["congelar"]
	var vivos := {}
	var lista := _proyectos()
	for x in lista:
		var cid := String(x["p"]["carta_id"])
		vivos[cid] = true
		var en: Dictionary = st["p"].get(cid, _NADA)
		if en.is_empty():
			_ingresar(st, x)
			continue
		if not bool(en["cong"]):
			continue
		en["sc"] = int(en["sc"]) + 1
		if _azar(_m.estado.semilla, _m.estado.ciclo, cid, _sem(), "libera") < float(c["prob_libera"]):
			en["cong"] = false
			en["inf"] = "desf"
			_m.estado.registrar_accion("tabla", {"accion": "liberado", "carta": cid, "comision": en["com"]}, true)
		elif int(en["sc"]) >= int(c["semanas_max"]):
			_archivar(x, en)
			vivos.erase(cid)
	for cid in (st["p"] as Dictionary).keys():
		if not vivos.has(cid):
			(st["p"] as Dictionary).erase(cid)
	_poner_recargos(lista)


func _archivar(x: Dictionary, en: Dictionary) -> void:
	## El proyecto duerme en la comisión: sale del trámite, pierde capital y puede volver a presentarse tras la espera de un rechazo.
	var _m: MotorTurno = _ref.get_ref()
	var cid := String(x["p"]["carta_id"])
	if bool(x["agenda"]):
		_m.estado.agenda.erase(x["p"])
	else:
		_m.estado.proyectos_ley.erase(x["p"])
	_m.fx.sumar_ind("capital", -float(cfg()["congelar"]["penal_capital_archivo"]), String(cfg()["texto_archivo"]))
	_m.agenda.liberar_rechazada(cid)
	_m.estado.registrar_accion("tabla", {"accion": "archivo", "carta": cid, "comision": en["com"], "bancada": en["b"]}, true)


func _poner_recargos(lista: Array[Dictionary]) -> void:
	var ab := abuso()
	for x in lista:
		x["p"]["rt"] = recargo_de(String(x["p"]["carta_id"]), bool(x["agenda"]), ab)


# ---------------------------------------------------------------- sala
func _prioridad(x: Dictionary) -> int:
	return int(cfg()["prioridad"].get(_urg(x), 0))


func _vencen(limite: int) -> Array[Dictionary]:
	## Proyectos cuya votación cae en la semana que se cierra, ordenados por urgencia, antigüedad e id.
	var res: Array[Dictionary] = []
	for x in _proyectos():
		var p: Dictionary = x["p"]
		if int(p["dia_etapa_fin"] if bool(x["agenda"]) else p["dia_votacion"]) < limite:
			x["pr"] = _prioridad(x)
			res.append(x)
	res.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		if int(a["pr"]) != int(b["pr"]):
			return int(a["pr"]) > int(b["pr"])
		if int(a["p"]["dia_ingreso"]) != int(b["p"]["dia_ingreso"]):
			return int(a["p"]["dia_ingreso"]) < int(b["p"]["dia_ingreso"])
		return String(a["p"]["carta_id"]) < String(b["p"]["carta_id"]))
	return res


func sala() -> Array[Dictionary]:
	## Tabla de la semana (solo lectura; TablaVista): [{carta_id, titulo, urgencia, congelado, entra}].
	return TablaVista.sala(self)


func cerrar_semana() -> Array[Dictionary]:
	## Cierre de la semana (lo llama MotorTurno): arma la tabla (congelados y los que no caben esperan una semana) y vota.
	var _m: MotorTurno = _ref.get_ref()
	if activo():
		_asignar(_m)
	return _m.cartas.resolver_proyectos() + _m.mod.exigencia.premiar_agenda(_m.agenda.avanzar())  # §R7: la agenda promulgada da capital


func _asignar(_m: MotorTurno) -> void:
	var st := _st()
	if (st["pres"] as Dictionary).is_empty():
		_repartir(st)
	var limite := _m.estado.dia_actual + _m.estado.dias_por_turno
	var libres := int(cfg()["cupo_sala"])
	var ab := abuso()
	for x in _vencen(limite):
		var cid := String(x["p"]["carta_id"])
		var en: Dictionary = st["p"].get(cid, _NADA)
		if en.is_empty():
			en = _ingresar(st, x)  # llegó y vence en la misma semana (p. ej. discusión inmediata): la comisión lo ve ahora
		if not bool(en["cong"]) and libres > 0:
			libres -= 1
			x["p"]["rt"] = recargo_de(cid, bool(x["agenda"]), ab)
			continue
		x["p"]["dia_etapa_fin" if bool(x["agenda"]) else "dia_votacion"] = limite  # espera a la próxima semana
		if not bool(en["cong"]):
			en["pos"] = int(en["pos"]) + 1
			_m.estado.registrar_accion("tabla", {"accion": "postergado", "carta": cid}, true)


# ---------------------------------------------------------------- decisiones
func en_comision() -> Array[Dictionary]:
	## Proyectos en trámite con su comisión, informe y decisiones posibles (solo lectura; TablaVista).
	return TablaVista.en_comision(self)


func recorte(cid: String) -> float:
	## Cuánto rinde menos el proyecto si aceptas las indicaciones de la bancada que preside su comisión.
	var _m: MotorTurno = _ref.get_ref()
	var en: Dictionary = estado().get("p", _NADA).get(cid, _NADA)
	var i: Dictionary = cfg()["indicaciones"]
	if en.is_empty() or not _m.coalicion.partidos.has(String(en["b"])):
		return float(i["recorte"])
	var rech: Array = _m.coalicion.partidos[String(en["b"])]["categorias_rechazadas"]
	return float(i["recorte_rechaza"]) if rech.has(String(_m._cartas_por_id[cid].get("categoria", ""))) else float(i["recorte"])


func _buscar(cid: String) -> Dictionary:
	for x in _proyectos():
		if String(x["p"]["carta_id"]) == cid:
			return x
	return _NADA


func verificar(accion: String, cid: String, b: String) -> Dictionary:
	## ¿Se puede hacer ahora? {ok} o {ok: false, razon}. «indicaciones» (cid) o «urgencia» (cid, b = suma | inmediata).
	var _m: MotorTurno = _ref.get_ref()
	if not activo():
		return {"ok": false, "razon": "solo_en_gobierno"}
	var x := _buscar(cid)
	var en: Dictionary = estado().get("p", _NADA).get(cid, _NADA)
	if x.is_empty() or en.is_empty():
		return {"ok": false, "razon": "proyecto_no_en_tramite"}
	if accion == "indicaciones":
		if String(en["b"]) == GOB or bool(en["ind"]):
			return {"ok": false, "razon": "tabla_sin_indicaciones"}
		if not bool(en["cong"]) and String(en["inf"]) != "desf":
			return {"ok": false, "razon": "tabla_informe_favorable"}
		if _m.estado.pa_actual < int(cfg()["indicaciones"]["movimientos"]):
			return {"ok": false, "razon": "pa_insuficiente"}
		return {"ok": true}
	if accion == "urgencia":
		var u := _m.agenda.urgencia(b)
		if b == "simple" or u.is_empty():
			return {"ok": false, "razon": "urgencia_invalida"}
		if int(cfg()["prioridad"].get(_urg(x), 0)) >= int(cfg()["prioridad"][b]):
			return {"ok": false, "razon": "tabla_ya_urgente"}
		if _m.estado.ind("capital") < float(u["costo_capital"]):
			return {"ok": false, "razon": "capital_insuficiente"}
		return {"ok": true}
	return {"ok": false, "razon": "tabla_accion_invalida"}


func decidir(accion: String, cid: String, b: String = "") -> Dictionary:
	## Hace la acción y la registra («ext», módulo «tabla»). {ok, ...} o {ok: false, razon} sin cambiar nada.
	var v := verificar(accion, cid, b)
	if not bool(v["ok"]):
		return v
	(_ref.get_ref() as MotorTurno).estado.registrar_entrada("ext", {"modulo": MODULO, "accion": accion, "a": cid, "b": b})
	return _aplicar(accion, cid, b)


func reproducir(ent: Dictionary) -> void:
	## Replay de una entrada «ext» del módulo «tabla».
	if bool(verificar(String(ent["accion"]), String(ent["a"]), String(ent["b"]))["ok"]):
		_aplicar(String(ent["accion"]), String(ent["a"]), String(ent["b"]))


func _confianza(bid: String, delta: float) -> void:
	## La bancada que preside recuerda lo que hiciste con su comisión (la misma confianza que usa la negociación de votos).
	var _m: MotorTurno = _ref.get_ref()
	if not _m.coalicion.partidos.has(bid) or not _m.mod.bancadas.activo():
		return
	var ini := float(_m.mod.bancadas.cfg()["confianza_inicial"])
	var b: Dictionary = (_m.mod.bancadas._st()["b"] as Dictionary).get_or_add(bid, {"conf": ini, "ap": 0, "ap_sem": 0, "rotas": 0, "ok": 0})
	b["conf"] = clampf(float(b["conf"]) + delta, 0.0, 100.0)


func _aplicar(accion: String, cid: String, b: String) -> Dictionary:
	var _m: MotorTurno = _ref.get_ref()
	var x := _buscar(cid)
	var p: Dictionary = x["p"]
	var en: Dictionary = _st()["p"][cid]
	var res := {"ok": true}
	if accion == "indicaciones":
		var i: Dictionary = cfg()["indicaciones"]
		var r := recorte(cid)
		_m.estado.pa_actual -= int(i["movimientos"])
		p["escala"] = float(p["escala"]) * (1.0 - r)
		en["ind"] = true
		en["cong"] = false
		en["inf"] = "fav"
		_confianza(String(en["b"]), float(i["confianza"]))
		res["recorte"] = r
	else:
		var u := _m.agenda.urgencia(b)
		_m.fx.sumar_ind("capital", -float(u["costo_capital"]), "urgencia legislativa")
		var tope := _m.estado.dia_actual + int(u["dias"])
		if bool(x["agenda"]):
			p["urgencia"] = b
			p["dia_etapa_fin"] = mini(int(p["dia_etapa_fin"]), tope)
		else:
			en["u"] = b
			p["dia_votacion"] = mini(int(p["dia_votacion"]), tope)
		if bool(en["cong"]) or String(en["inf"]) == "desf":
			_confianza(String(en["b"]), float(cfg()["urgencia_confianza"]))
		if bool(en["cong"]):
			en["cong"] = false
			en["inf"] = "desf"
		(_st()["urg"] as Array).append(_sem())
		res["dia"] = p["dia_etapa_fin"] if bool(x["agenda"]) else p["dia_votacion"]
	_m.estado.registrar_accion("tabla", {"accion": accion, "carta": cid, "urgencia": b, "comision": en["com"], "bancada": en["b"]}, true)
	_poner_recargos(_proyectos())
	return res
