class_name SedeJuegos
extends RefCounted
## Ser sede (etapa 2 del diseño de deporte, ciencia y cultura; docs/VITRINA.md › «Ser sede»; dueño, 26-dic-2026, «Las tres»): desde
## Gestión › Vitrina postulas a unos juegos cuando quieras (una candidatura a la vez, con plazo entre postulaciones, solo en el gobierno y
## fuera de los gobiernos de época). Eliges el tipo (leyes.json › vitrina › sede › tipos) y llenas la carpeta (recintos, villa, dónde se
## compite y quién paga). El voto se decide al postular, con el azar propio de la partida, y se conoce a las semanas: si ganas sigue la
## cadena de siempre de la vitrina (evt_vit_sede_gana: obras, apertura, medallas, cuentas y lo que queda) y la caja se cobra en dos partes
## con sobrecosto, con una parte de vuelta en impuestos a la apertura; si pierdes, evt_vit_sede_pierde. Los Juegos Universales no caben en
## un mandato: si ganas, los inaugura otro gobierno. Deja para el mapa de obras lo que hay que dibujar (`obra`) y una línea para el legado.

const ENTRADA := "vitrina_sede"  # módulo de las entradas «ext» (replay)
const CLAVE := "vitrina_sede"  # estado en estado.extra

var _ref: WeakRef


func _init(p_motor: MotorTurno) -> void:
	_ref = weakref(p_motor)


func _gobierno() -> bool:
	return (_ref.get_ref() as MotorTurno).estado.etapa == "gobierno"


func _azar(m: MotorTurno, clave: String, n: int) -> int:
	return Huella.fnv32("%d:sede:%s:%d:%d" % [m.estado.semilla, clave, m.estado.ciclo, m.estado.turno_actual]) % (n + 1)


func _sede() -> Dictionary:
	return (_ref.get_ref() as MotorTurno).catalogo_leyes.get(MotorVitrina.CLAVE, {}).get("sede", {})


func sede_tipos() -> Array:
	## Tipos de sede que se pueden pedir, en orden, con su id.
	var out: Array = []
	for id in _sede().get("orden", []):
		var t: Dictionary = (_sede()["tipos"][id] as Dictionary).duplicate()
		t["id"] = String(id)
		out.append(t)
	return out


func sede_opciones(pregunta: String) -> Array:
	## Opciones de una pregunta de la carpeta (recintos, villa, reparto, quien_paga), en orden, con su id.
	var c: Dictionary = _sede().get("carpeta", {}).get(pregunta, {})
	var out: Array = []
	for id in c.get("orden", []):
		var o: Dictionary = (c["opciones"][id] as Dictionary).duplicate()
		o["id"] = String(id)
		out.append(o)
	return out


func _sede_st() -> Dictionary:
	## Lo que va de sedes en la carrera: {ultima: semana absoluta de la última postulación, lista: [{c, s, tipo, carpeta, gana, res, ...}]}.
	var m: MotorTurno = _ref.get_ref()
	var st: Variant = m.estado.extra.get(CLAVE)
	if not st is Dictionary:
		st = {"lista": []}  # «ultima» aparece con la primera postulación
		m.estado.extra[CLAVE] = st
	return st


func sede_en_curso() -> Dictionary:
	## La última postulación de este gobierno cuya historia no terminó (resultado por saber, o sede ganada con su cadena viva), o {}.
	var m: MotorTurno = _ref.get_ref()
	var st: Variant = m.estado.extra.get(CLAVE)
	if not st is Dictionary or (st["lista"] as Array).is_empty():
		return {}
	var u: Dictionary = st["lista"][-1]
	var ahora := m.eventos.semana_abs()
	if ahora < int(u["res"]):
		return u
	if bool(u["gana"]) and String(u["tipo"]) != "universal" and ahora < int(u["res"]) + int(_sede()["semanas_apertura"]) + int(_sede()["semanas_despues_apertura"]):
		return u
	return {}


func puede_postular() -> Dictionary:
	## {ok, razon, semanas}: ¿se puede abrir la carpeta ahora? Solo en el gobierno, fuera de las épocas, una a la vez, con 26 semanas
	## entre postulaciones, una sede ganada por gobierno y sin la cadena de la candidatura que pide el ministro en curso. Solo lee: abrir
	## el panel no toca la partida.
	var m: MotorTurno = _ref.get_ref()
	if _sede().is_empty() or not m.mod.vitrina.hay() or not _gobierno():
		return {"ok": false, "razon": "sede_no_gobierno"}
	if m.mod.indices.epoca():
		return {"ok": false, "razon": "sede_epoca"}
	if ganada_en_gobierno():
		return {"ok": false, "razon": "sede_ya_ganada"}
	if not sede_en_curso().is_empty() or m.mod.vitrina.es_sede():
		return {"ok": false, "razon": "sede_en_curso"}
	for p in m.estado.pendientes:
		if String(p.get("tipo", "")) == "evento" and String(p.get("evento", "")).begins_with("evt_vit_sede"):
			return {"ok": false, "razon": "sede_en_curso"}
	if int(m.estado.eventos_ocurridos.get("evt_min_deporte", -1)) == m.eventos.semana_abs():
		return {"ok": false, "razon": "sede_en_curso"}  # el ministro acaba de pedir su candidatura: se decide primero esa
	var st: Variant = m.estado.extra.get(CLAVE)
	var falta := int(st["ultima"]) + int(_sede()["semanas_entre_postulaciones"]) - m.eventos.semana_abs() if st is Dictionary and st.has("ultima") else 0
	if falta > 0:
		return {"ok": false, "razon": "sede_espera", "semanas": falta}
	if semanas_que_quedan() <= int(_sede()["semanas_resultado"]):
		return {"ok": false, "razon": "sede_tarde"}
	return {"ok": true, "razon": ""}


func ganada_en_gobierno() -> bool:
	## ¿Ya ganó una sede este gobierno? (una por gobierno).
	var m: MotorTurno = _ref.get_ref()
	for x in sedes_de(m.estado.ciclo):
		if bool(x["gana"]):
			return true
	return false


func bloquea_ministro() -> bool:
	## El ministro de Deporte no pide su propia candidatura (evt_min_deporte) mientras hay una del jugador en curso o ya ganó una.
	return not sede_en_curso().is_empty() or ganada_en_gobierno()


func semanas_que_quedan() -> int:
	## Semanas que le quedan al mandato (0 fuera del gobierno).
	var m: MotorTurno = _ref.get_ref()
	if not _gobierno():
		return 0
	return m.turnos_mandato() - m.estado.turno_actual  # también en la partida corta


func a_tiempo(tipo: String) -> bool:
	## ¿Alcanza a conocerse el resultado (y, con la cadena, abrir los juegos) antes de que termine el mandato?
	var t: Dictionary = _sede().get("tipos", {}).get(tipo, {})
	var hace_falta := int(_sede()["semanas_resultado"]) + (int(_sede()["semanas_apertura"]) if bool(t.get("cadena", false)) else 0)
	return semanas_que_quedan() > hace_falta


func _rel_media() -> float:
	## Relación media de Chile con los países que el catálogo del mundo trae con relación inicial (0 a 100); 50 si no hay mundo.
	var m: MotorTurno = _ref.get_ref()
	var ini: Dictionary = m.catalogo_leyes.get("mundo", {}).get("relaciones_iniciales", {})
	if ini.is_empty():
		return float(_sede()["voto"]["centro"])
	var s := 0.0
	for iso in ini:
		s += m.mod.mundo.relacion(String(iso))
	return s / float(ini.size())


func _carpeta_valida(tipo: String, carpeta: Dictionary) -> bool:
	var t: Dictionary = _sede().get("tipos", {}).get(tipo, {})
	if t.is_empty():
		return false
	for q in t["pregunta"]:
		if not (_sede()["carpeta"][q]["opciones"] as Dictionary).has(String(carpeta.get(q, ""))):
			return false
	return true


func sede_previa(tipo: String, carpeta: Dictionary) -> Dictionary:
	## Lo que costaría y cuánto votos tendría la carpeta, sin el azar (para la hoja): {gasto, gasto_mandato, capital, riesgo, voto, umbral,
	## ruido, prob}. gasto_mandato es la parte que paga este gobierno: en los Universales, solo las primeras obras (cobro_mandato).
	var t: Dictionary = _sede()["tipos"][tipo]
	var c: Dictionary = _sede()["carpeta"]
	var gasto := float(t["costo_fiscal"])
	var voto := float(t["voto_base"])
	var riesgo := 0.0
	var capital := float(t["costo_capital"])
	for q in t["pregunta"]:
		var o: Dictionary = c[q]["opciones"][String(carpeta[q])]
		gasto *= float(o.get("costo", o.get("fiscal", 1.0)))
		voto += float(o.get("voto", 0.0))
		riesgo += float(o.get("riesgo", 0.0))
		capital -= float(o.get("capital", 0.0))
	var vc: Dictionary = _sede()["voto"]
	var cen := float(vc["centro"])
	voto += float(vc["por_nivel"]) * ((_ref.get_ref() as MotorTurno).mod.vitrina.nivel("deporte") - cen) + float(vc["por_relacion_media"]) * (_rel_media() - cen)
	var ruido := float(vc["ruido"])
	var prob := clampf((voto + ruido - float(vc["umbral"])) / (2.0 * ruido), 0.0, 1.0)
	var mandato := gasto * (1.0 if bool(t["cadena"]) else float(t.get("cobro_mandato", 1.0)))  # lo que cobra este gobierno (sin el sobrecosto)
	return {"gasto": gasto, "gasto_mandato": mandato, "capital": maxf(0.0, capital), "riesgo": riesgo, "voto": voto, "umbral": float(vc["umbral"]), "ruido": ruido, "prob": prob}


func postular(tipo: String, carpeta: Dictionary) -> Dictionary:
	## Presenta la candidatura: cobra el capital, decide el voto (con el azar propio de la partida) y deja programado el resultado a las
	## semanas_resultado semanas: la cadena de siempre si ganas (evt_vit_sede_gana) o evt_vit_sede_pierde. Con la sede ganada, la caja se
	## cobra en dos partes (al resultado y en las obras) con su sobrecosto, y a la apertura vuelve una parte en impuestos. Se registra.
	var pp := puede_postular()
	if not bool(pp["ok"]):
		return pp
	if not _carpeta_valida(tipo, carpeta):
		return {"ok": false, "razon": "sede_carpeta_invalida"}
	if not a_tiempo(tipo):
		return {"ok": false, "razon": "sede_tarde"}
	var m: MotorTurno = _ref.get_ref()
	var e := m.estado
	var sc := _sede()
	var t: Dictionary = sc["tipos"][tipo]
	var pv := sede_previa(tipo, carpeta)
	if e.ind("capital") < float(pv["capital"]):
		return {"ok": false, "razon": "sede_capital"}
	var orden: Array[String] = []
	for q in t["pregunta"]:
		orden.append(String(carpeta[q]))
	e.registrar_entrada("ext", {"modulo": ENTRADA, "accion": "postular", "a": tipo, "b": ",".join(orden)})  # forma de toda entrada «ext»
	m.fx.aplicar_efecto({"ind": "capital", "delta": -float(pv["capital"])}, 1.0, "")
	var ahora := m.eventos.semana_abs()
	var ruido := float(pv["ruido"])
	var voto := float(pv["voto"]) + (float(_azar(m, "sede_voto", 10000)) / 10000.0 * 2.0 - 1.0) * ruido
	var gana := voto >= float(pv["umbral"])
	var res := ahora + int(sc["semanas_resultado"])
	var so: Dictionary = sc["sobrecosto"]
	var sobre := minf(float(so["tope"]), float(so["base"]) + float(so["por_riesgo"]) * float(pv["riesgo"]) + float(_azar(m, "sede_costo", 10000)) / 10000.0 * float(so["azar"]))
	var total := float(pv["gasto"]) * (1.0 + sobre)
	var reg := {"c": e.ciclo, "s": e.turno_actual, "tipo": tipo, "carpeta": carpeta.duplicate(), "voto": voto, "gana": gana, "res": res,
		"costo": total, "sobrecosto": sobre, "riesgo": float(pv["riesgo"]), "obra": _obra(tipo, carpeta)}
	var st := _sede_st()
	st["ultima"] = ahora
	(st["lista"] as Array).append(reg)
	m.mod.vitrina.anotar_hito({"c": e.ciclo, "s": e.turno_actual, "area": "deporte", "id": "sede_postula", "tipo": tipo})
	if not gana:
		e.pendientes.append({"tipo": "evento", "semana": res, "origen": String(sc["origen"]), "evento": String(sc["pierde"])})
		return {"ok": true, "gana": false, "res": res}
	if not bool(t["cadena"]):  # el juvenil (se paga entero ahora) y los Universales (las primeras obras; la llama la enciende otro gobierno)
		var gt: Dictionary = t["gana_texto"]
		var efs: Array = [{"ind": "fiscal", "delta": -total * float(t["cobro_mandato"])}, {"ind": "aprobacion", "delta": float(t["aprobacion_gana"])}]
		if bool(t.get("opciones_al_ganar", false)):
			efs.append_array(_efectos_opciones(t, carpeta).filter(func(x: Dictionary) -> bool: return String(x["ind"]) == "aprobacion"))
		e.pendientes.append({"tipo": "efecto", "semana": res, "origen": String(sc["origen"]), "titulo": String(gt["titulo"]), "texto": String(gt["texto"]), "efectos": efs})
		return {"ok": true, "gana": true, "res": res}
	var parte := float(sc["cobro_al_resultado"])
	e.pendientes.append({"tipo": "evento", "semana": res, "origen": String(sc["origen"]), "evento": String(sc["gana"])})
	var primera := "primera_parte_sin_villa" if String(carpeta.get("villa", "")) == "residencias" else "primera_parte"  # sin villa que construir
	e.pendientes.append({"tipo": "efecto", "semana": res, "origen": String(sc["origen"]), "texto": String(sc["textos"][primera]),
		"efectos": [{"ind": "fiscal", "delta": -total * parte}, {"ind": "riesgo_ejecucion", "delta": float(pv["riesgo"]) * float(sc["riesgo_a_ejecucion"])}]})
	e.pendientes.append({"tipo": "efecto", "semana": res + int(sc["semanas_obras"]), "origen": String(sc["origen"]), "texto": String(sc["textos"]["resto"]), "efectos": [{"ind": "fiscal", "delta": -total * (1.0 - parte)}]})
	var abre := res + int(sc["semanas_apertura"])
	var al_abrir: Array = [{"ind": "fiscal", "delta": total * float(sc["vuelve_en_impuestos"])}]
	var viv := 0.0
	for ef in _efectos_opciones(t, carpeta):
		if String(ef["ind"]) == "viviendas_anio":
			viv += float(ef["delta"])
		al_abrir.append(ef)
	e.pendientes.append({"tipo": "efecto", "semana": abre, "origen": String(sc["origen"]), "texto": String(sc["textos"]["impuestos"]), "efectos": al_abrir})
	if viv != 0.0:  # la villa suma sus departamentos al ritmo de ese año, no para siempre
		e.pendientes.append({"tipo": "efecto", "semana": abre + int(sc["semanas_viviendas"]), "origen": String(sc["origen"]), "texto": String(sc["textos"]["viviendas_fin"]), "efectos": [{"ind": "viviendas_anio", "delta": -viv}]})
	return {"ok": true, "gana": true, "res": res}


func _efectos_opciones(t: Dictionary, carpeta: Dictionary) -> Array:
	## Lo que las opciones de la carpeta dejan al abrir: aprobación (cómo se reparte, quién paga) y viviendas (la villa).
	var out: Array = []
	for q in t["pregunta"]:
		var o: Dictionary = _sede()["carpeta"][q]["opciones"][String(carpeta[q])]
		if o.has("aprobacion"):
			out.append({"ind": "aprobacion", "delta": float(o["aprobacion"])})
		if o.has("viviendas"):
			out.append({"ind": "viviendas_anio", "delta": float(o["viviendas"])})
	return out


func cadena_sede() -> String:
	## De quién es la cadena de sede que corre (para las ramas de evt_vit_sede_medias): «jugador» si la última sede ganada fue la de su
	## carpeta (evt_vit_sede_gana_j), «ministro» si fue la que pidió el ministro (evt_vit_sede_gana), "" si no ganó ninguna.
	var m: MotorTurno = _ref.get_ref()
	var oc := m.estado.eventos_ocurridos
	var j := int(oc.get(String(_sede().get("gana", "")), -1))
	var mi := int(oc.get(String(m.catalogo_leyes.get(MotorVitrina.CLAVE, {}).get("temporadas", {}).get("sede", "")), -1))
	if j < 0 and mi < 0:
		return ""
	return "jugador" if j > mi else "ministro"


func elefante_cadena() -> bool:
	## ¿Eligió la última sede ganada por el jugador (con cadena) recintos que pueden quedar como elefante blanco? (opción con «elefante»).
	return bool(_sede()["carpeta"]["recintos"]["opciones"].get(recintos_cadena(), {}).get("elefante", false))


func recintos_cadena() -> String:
	## Recintos («remodelar», «nuevos», «desmontables») de la última sede ganada por el jugador con cadena, o "" si no ganó ninguna.
	var st: Variant = (_ref.get_ref() as MotorTurno).estado.extra.get(CLAVE)
	if not st is Dictionary:
		return ""
	for i in range((st["lista"] as Array).size() - 1, -1, -1):
		var x: Dictionary = st["lista"][i]
		if bool(x["gana"]) and bool(_sede()["tipos"][String(x["tipo"])].get("cadena", false)):
			return String((x.get("carpeta", {}) as Dictionary).get("recintos", ""))
	return ""


func _obra(tipo: String, carpeta: Dictionary) -> Dictionary:
	## Lo que el mapa de obras necesita para dibujar la sede: tipo, recintos, villa y las regiones donde se compite.
	var m: MotorTurno = _ref.get_ref()
	var regs: Array = (_sede()["regiones_reparto"] as Array).duplicate() if String(carpeta.get("reparto", "")) == "tres_regiones" else [String(_sede()["regiones_reparto"][0])]
	var propia := String(m.estado.partido.get("region", ""))
	if regs.size() > 1 and propia != "" and not regs.has(propia):
		regs[2] = propia  # la tercera sede va a la región del partido
	return {"tipo": tipo, "recintos": String(carpeta.get("recintos", "")), "villa": String(carpeta.get("villa", "")), "regiones": regs}


func sedes_de(ciclo: int) -> Array:
	## Postulaciones de un gobierno (para el legado y el mapa de obras).
	var st: Variant = (_ref.get_ref() as MotorTurno).estado.extra.get(CLAVE)
	if not st is Dictionary:
		return []
	return (st["lista"] as Array).filter(func(x: Dictionary) -> bool: return int(x["c"]) == ciclo)


func linea_legado(ciclo: int) -> String:
	## Una línea para el informe del legado («Ganaste la sede de los Juegos Continentales.», con el nombre y su artículo aparte), con la última postulación ya resuelta del
	## gobierno; "" si no postuló o el resultado aún no se conoce. En español: la interfaz la traduce con el nombre aparte.
	var m: MotorTurno = _ref.get_ref()
	var ls := sedes_de(ciclo).filter(func(x: Dictionary) -> bool: return m.eventos.semana_abs() >= int(x["res"]))
	if ls.is_empty():
		return ""
	var u: Dictionary = ls[-1]
	var lg: Dictionary = _sede()["legado"]
	var k := ("lejana" if String(u["tipo"]) == "universal" else "gana") if bool(u["gana"]) else "pierde"
	return String(lg[k]) + "|" + String(_sede()["tipos"][String(u["tipo"])]["de"])


func reproducir(ent: Dictionary) -> void:
	## Replay de una postulación.
	if String(ent.get("accion", "")) != "postular":
		return
	var tipo := String(ent["a"])
	var t: Dictionary = _sede().get("tipos", {}).get(tipo, {})
	var vals := String(ent["b"]).split(",")
	var carpeta := {}
	for i in range(mini(vals.size(), (t.get("pregunta", []) as Array).size())):
		carpeta[String(t["pregunta"][i])] = vals[i]
	postular(tipo, carpeta)
