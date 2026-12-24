extends SceneTree
## §CL: indicadores económicos ilustrativos (crecimiento, inflación, tasa, desempleo, dólar y cobre). Deterministas, acotados, movidos por
## eventos y cartas, con efecto pequeño y acotado sobre la aprobación y la caja fiscal, y sin consumir el azar de la partida. No se ven
## siempre: cada trimestre sale un informe con valor, cambio, meta de inflación y proyección.

var _fallos := 0


func _check(c: bool, msg: String) -> void:
	if not c:
		_fallos += 1
		print("FALLO ECONOMIA: ", msg)


func _init() -> void:
	var datos := Datos.cargar_todo()
	var cfg: Dictionary = datos["leyes"]["economia"]
	var ids: Array = (cfg["indicadores"] as Array).map(func(i: Dictionary) -> String: return String(i["id"]))
	_check(ids.slice(0, 6) == ["crecimiento", "inflacion", "tasa", "desempleo", "dolar", "cobre"] and ids.size() == 23, "veintitrés indicadores (§FB: diez nuevos de cuentas fiscales, educación y calidad de vida); los seis primeros son los que mueven el juego")
	var grupos: Array = (cfg["grupos"] as Array).map(func(g: Dictionary) -> String: return String(g["id"]))
	for ind in cfg["indicadores"]:
		_check(grupos.has(String(ind["grupo"])), "%s está en una sección del informe" % ind["id"])
	for en in cfg["enlaces"]:
		_check(ids.find(String(en["a"])) >= 6 or ids.find(String(en["de"])) < 6, "ningún indicador secundario mueve a uno principal (%s -> %s)" % [en["de"], en["a"]])
	for en in cfg["enlaces"]:
		_check(ids.has(String(en["de"])) and ids.has(String(en["a"])) and en["de"] != en["a"], "enlace %s -> %s entre indicadores que existen" % [en["de"], en["a"]])
	for grupo in [cfg["eventos"], cfg["cartas"], {"apr": cfg["efectos"]["aprobacion"], "fis": cfg["efectos"]["fiscal"]}]:
		for k in grupo:
			for id in grupo[k]:
				_check(ids.has(String(id)), "%s mueve un indicador que existe (%s)" % [k, id])
	for ind in cfg["indicadores"]:
		_check(float(ind["min"]) <= float(ind["inicial"]) and float(ind["inicial"]) <= float(ind.get("max", INF)) and float(ind["min"]) < float(ind["media"]) and float(ind["media"]) < float(ind.get("max", INF)), "%s (sin «max»: sin techo, §FB): inicial y media dentro de sus límites" % ind["id"])
	var por_evento := {}
	for e in datos["eventos"]:
		por_evento[String(e["id"])] = true
	for id in cfg["eventos"]:
		_check(por_evento.has(id), "el evento %s de la economía existe en el catálogo" % id)
	var cats := {}
	for c in datos["cartas"]:
		cats[String(c["categoria"])] = true
	for cat in cfg["cartas"]:
		_check(cats.has(cat), "la categoría %s de la economía existe en las cartas" % cat)
	# 1) Valores iniciales e informe (antes del primer trimestre compara con el inicio).
	var m := AyudaV2.gobierno(datos, 41, [])
	var p: Array = m.economia.informe()["filas"]
	_check(p.size() == ids.size(), "el informe trae todos los indicadores")
	for i in range(p.size()):
		var ind0: Dictionary = cfg["indicadores"][i]
		_check(absf(float(p[i]["valor"]) - float(ind0["inicial"])) <= float(ind0["banda"]) and is_equal_approx(float(p[i]["anterior"]), float(ind0["inicial"])) and is_equal_approx(float(p[i]["valor"]) - float(p[i]["cambio"]), float(p[i]["anterior"])), "%s: al empezar está cerca de su valor inicial y el informe dice cuánto cambió" % ind0["id"])
		_check(float(p[i]["proy_min"]) <= float(p[i]["proy_max"]) and float(p[i]["proy_min"]) >= float(ind0["min"]) and float(p[i]["proy_max"]) <= float(ind0.get("max", INF)), "%s: la proyección es un rango dentro de sus límites" % ind0["id"])
	# 2) No consume el azar de la partida y es determinista.
	var estado_rng := m.rng.state
	m.economia.amanecer()
	_check(m.rng.state == estado_rng, "el paso semanal no consume el azar de la partida")
	var m2 := AyudaV2.gobierno(datos, 41, [])
	m2.economia.amanecer()
	_check(m2.economia.valor("crecimiento") == m.economia.valor("crecimiento") and m2.economia.valor("inflacion") == m.economia.valor("inflacion"), "misma semilla y semana: mismos valores")
	m2.cerrar()
	# 3) Choque de un evento y empuje de una carta, con el signo y el tamaño de los datos.
	var antes := m.economia.valor("inflacion")
	m.economia.choque_evento("evt_dolar_alto")
	_check(is_equal_approx(m.economia.valor("inflacion") - antes, float(cfg["eventos"]["evt_dolar_alto"]["inflacion"])), "el dólar alto sube la inflación lo que dicen los datos")
	var v0 := m.economia.valor("crecimiento")
	m.economia.choque_evento("evt_que_no_existe")
	_check(m.economia.valor("crecimiento") == v0, "un evento sin efecto económico no mueve nada")
	m.economia.carta_jugada("economia", 0.5)
	_check(is_equal_approx(m.economia.valor("crecimiento") - v0, 0.5 * float(cfg["cartas"]["economia"]["crecimiento"])), "una carta de economía empuja el crecimiento en proporción a lo ejecutado")
	# 4) Límites: ni los choques repetidos ni 400 semanas sacan un indicador de su rango.
	var tasa0 := m.economia.valor("tasa")
	for _i in range(100):
		m.economia.choque_evento("evt_dolar_alto")
		m.economia.choque_evento("evt_ext_cobre")
	for ind in cfg["indicadores"]:
		var x := m.economia.valor(String(ind["id"]))
		_check(x >= float(ind["min"]) and x <= float(ind.get("max", INF)), "%s dentro de sus límites tras 100 choques (%.2f)" % [ind["id"], x])
	# 5) Efecto sobre el gobierno: se acumula por semana (acotado) y se aplica cada `cada_semanas`; con economía muy mala bajan la aprobación y la caja.
	var cada := int(cfg["efectos"]["cada_semanas"])
	m.estado.indicadores["fiscal"] = 50.0
	var apr0 := m.estado.ind("aprobacion")
	var aplicaciones := 0
	for _i in range(cada * 2):
		var a_antes := m.estado.ind("aprobacion")
		m.economia.amanecer()
		if m.estado.ind("aprobacion") != a_antes:
			aplicaciones += 1
			_check(int(m.estado.economia["semana"]) % cada == 0, "el efecto solo se aplica cada %d semanas" % cada)
	var d_apr := m.estado.ind("aprobacion") - apr0
	var d_fis := m.estado.ind("fiscal") - 50.0
	_check(aplicaciones == 2, "en %d semanas el efecto se aplica dos veces (%d)" % [cada * 2, aplicaciones])
	_check(d_apr < 0.0 and d_apr >= -float(cfg["efectos"]["tope_aprobacion"]) * cada * 2 - 0.001, "economía muy mala: la aprobación baja, dentro del tope por semana (%.3f)" % d_apr)
	_check(d_fis < 0.0 and d_fis >= -float(cfg["efectos"]["tope_fiscal"]) * cada * 2 - 0.001, "y la caja fiscal también, dentro de su tope (%.3f)" % d_fis)
	# 6) Fuera del gobierno la economía se mueve, pero no toca tus indicadores.
	m.estado.etapa = "campana"
	apr0 = m.estado.ind("aprobacion")
	var c0 := m.economia.valor("crecimiento")
	m.estado.turno_actual += 1
	m.economia.amanecer()
	_check(m.estado.ind("aprobacion") == apr0 and m.economia.valor("crecimiento") != c0, "en campaña la economía sigue su curso sin mover tu aprobación")
	m.cerrar()
	# 6b) Enlaces: con la inflación muy alta, la tasa de política monetaria sube (y solo por el enlace: no tiene ruido propio).
	_check(m.economia.valor("inflacion") > float(cfg["indicadores"][1]["meta"]["max"]) and m.economia.valor("tasa") > tasa0, "inflación sobre la meta: la tasa sube")
	_check(String(m.economia.informe()["comunicado"]).contains(String(cfg["comunicados"]["inflacion"]["sobre_meta"])), "y el comunicado lo dice")
	m.cerrar()
	# 7) Partida larga: 208 semanas sin choques del jugador se mantienen cerca de la media y dentro del rango; el informe sale cada trimestre
	#    y la serie no crece sin límite.
	m = AyudaV2.gobierno(datos, 7, [])
	var suma := {}
	for ind in cfg["indicadores"]:
		suma[String(ind["id"])] = 0.0
	var informes := 0
	var completos := 0  # los que abren su hoja: uno de cada `pantalla_cada`; los demás son avisos breves
	var primero := -1
	for w in range(208):
		m.estado.turno_actual = w + 1
		m.economia.amanecer()
		var ev := m.economia.evento_informe()
		if not ev.is_empty():
			informes += 1
			if primero < 0:
				primero = w
			completos += 0 if bool(ev["menor"]) else 1
			var inf: Dictionary = ev["informe"]
			_check(String(ev["titulo"]) == String(cfg["titulo_informe"]) and bool(ev["menor"]) != m.economia.informe_completo() and (ev["efectos"] as Array).is_empty() and String(ev["descripcion"]) == "%s %s" % [String(inf["comunicado"]), String(cfg["texto_ilustrativo"])] and String(ev["descripcion"]).contains("ilustrativas"), "el aviso del informe trae su título, su comunicado y el rótulo de cifras ilustrativas, sin efectos")
			var t: Dictionary = inf["tasa"]
			_check(["sube", "baja", "mantiene"].has(String(t["decision"])) and is_equal_approx(fmod(absf(float(t["cambio"])) + 0.0001, float(cfg["paso_tasa"])), 0.0001), "la decisión de tasa se comunica en múltiplos del paso (%s, %.2f)" % [t["decision"], float(t["cambio"])])
			_check(String(inf["comunicado"]).begins_with(String(cfg["comunicados"]["tasa"][String(t["decision"])])), "el comunicado empieza con la decisión de tasa")
		for id in suma:
			suma[id] += m.economia.valor(id)
	_check(absi(completos * int(cfg.get("pantalla_cada", 1)) - informes) < int(cfg.get("pantalla_cada", 1)), "uno de cada %d abre su hoja (%d de %d)" % [int(cfg.get("pantalla_cada", 1)), completos, informes])
	_check(informes == 208 / int(cfg["semanas_informe"]) and primero < int(cfg["semanas_informe"]), "un informe cada %d semanas (%d en el mandato)" % [int(cfg["semanas_informe"]), informes])
	_check((m.estado.economia["serie"] as Array).size() <= int(cfg["puntos_serie"]), "la serie guardada no pasa de %d puntos" % int(cfg["puntos_serie"]))
	for ind in cfg["indicadores"]:
		var media := float(suma[String(ind["id"])]) / 208.0
		_check(absf(media - float(ind["media"])) < 2.0 * float(ind["banda"]), "%s: el promedio de 208 semanas queda cerca de su media (%.2f frente a %.2f)" % [ind["id"], media, float(ind["media"])])
		var x := m.economia.valor(String(ind["id"]))
		_check(x >= float(ind["min"]) and x <= float(ind.get("max", INF)), "%s dentro de sus límites al final" % ind["id"])
	m.cerrar()
	# 7b) Las cartas tienen costo: ninguna categoría mejora todo, y el gasto presiona la inflación.
	_check(float(cfg["cartas"]["obras"]["inflacion"]) > 0.0 and float(cfg["cartas"]["hacienda"]["crecimiento"]) < 0.0, "obras presiona la inflación y el ajuste de hacienda frena el crecimiento")
	_check(not (cfg["eventos"] as Dictionary).values().any(func(d: Dictionary) -> bool: return d.has("tasa")), "ningún evento mueve la tasa: la decide la regla y la comunica el informe")
	# 8) El informe llega con los eventos de la semana y no entra al registro de eventos ocurridos.
	m = AyudaV2.gobierno(datos, 9, [])
	var visto := false
	for _w in range(int(cfg["semanas_informe"]) + 2):
		for ev in m.ultimos_eventos:
			if String(ev.get("id", "")) == "eco_informe":
				visto = true
		m.terminar_turno()
	_check(visto and not m.estado.eventos_ocurridos.has("eco_informe"), "el informe aparece entre los eventos de la semana, sin registrarse como evento del catálogo")
	m.cerrar()
	print("ECONOMIA: %s" % ("OK" if _fallos == 0 else "%d fallos" % _fallos))
	quit(1 if _fallos > 0 else 0)
