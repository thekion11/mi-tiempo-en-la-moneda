class_name CarreraMoneda
extends RefCounted
## «Buscar otro cargo público» (docs/DECISIONES.md §R23; diseño «Qué ser al dejar La Moneda», 24-dic-2026, 4.D): al dejar La Moneda
## (mandato completo o gobierno caído) vuelves a la Carrera por semestres con tu historia, tus contactos y tu rival. Al inscribir la
## candidatura presidencial de la Carrera se guarda una copia de la vida en partido.vida.estado (`copia`); al salir, `desde_motor` arma la
## salida (inicio.moneda) y CarreraVida.crear la aplica con `armar`, así CarreraGuardado.reproducir da la misma vida. Sin Carrera previa la
## vida se arma desde tu personaje, tu partido y tu región, con 52 años al salir. El primer gobierno después de ti es del sector que dijo
## la pantalla de fin (SucesionCarrera.sector_propio): su bloque queda fijo en st.moneda.bloques (CarreraGobierno.bloque). Esperas: los
## nombramientos y la Alta Dirección Pública desde ya; municipales y regionales, 4 semestres; Congreso y La Moneda, 6 (el calendario de la
## Carrera). Dieta de expresidente (solo mandato completo) suspendida con un cargo o un trabajo pagado con fondos públicos, salvo la
## docencia. Si vuelves a La Moneda, la partida nueva hereda el legado (estado.carrera) y la reforma de reelección vigente (`al_crear`).
## Determinista: el único azar nuevo (qué bloque gobierna si no es el tuyo) sale de Huella.fnv32. Cifras en leyes.json › expresidente ›
## otro_cargo (copiadas a la salida: la vida se reproduce igual aunque cambien).

const CLAVE := "moneda"
const ETAPAS := ["fin_mandato", "crisis"]


static func ofrece(m: MotorTurno) -> bool:
	## ¿Se ofrece volver a la Carrera? Tras un gobierno cerrado, fuera del modo historia y de los escenarios, con la sección en los datos.
	var e := m.estado
	return e.etapa in ETAPAS and ModoHistoria.id_de(e) == "" and e.partido.get("escenario") == null \
			and (m.catalogo_leyes.get("expresidente", {}) as Dictionary).has("otro_cargo")


static func copia(v: CarreraVida) -> Dictionary:
	## Lo que guarda partido.vida.estado al inscribir la candidatura presidencial: semilla, inicio (sin la salida anterior, que ya está
	## en el estado) y el estado de la vida.
	return {"semilla": v.semilla, "inicio": {"nombre": String(v.inicio["nombre"]), "region": String(v.inicio["region"]), "origen": String(v.inicio["origen"])},
		"st": v.st.duplicate(true)}


static func desde_motor(m: MotorTurno) -> Dictionary:
	## {semilla, inicio}: con qué se crea la vida al dejar La Moneda (CarreraVida.crear); inicio.moneda lleva la salida. Solo lee el estado.
	var e := m.estado
	var ex: Dictionary = m.catalogo_leyes["expresidente"]
	var cfg: Dictionary = (ex["otro_cargo"] as Dictionary).duplicate(true)
	cfg.erase("nota")
	var previa: Dictionary = e.partido.get("vida", {}).get("estado", {})
	var completo := e.etapa == "fin_mandato"
	var rep := e.ind("aprobacion") * float(cfg["reputacion_por_aprobacion"]) - (0.0 if completo else float(ex.get("rep_caida", 0.0)))
	var espectador := m.mod.expres.a_carrera()  # 26-dic-2026: miraste desde fuera los 8 trimestres y después buscas otro cargo
	if espectador:
		rep = float(m.mod.expres.estado()["rep"])  # la reputación que dejó la etapa de expresidente (ya trae rep_caida)
	var carrera: Array = e.carrera.duplicate(true)
	carrera.append({"ciclo": e.ciclo, "resultado": e.etapa, "puntaje": int(e.resultado_final.get("puntaje", 0)), "aprobacion": snappedf(e.ind("aprobacion"), 0.01), "turnos": e.turno_actual})
	if e.resultado_final.has("bono_expres"):
		carrera[-1]["bono_expres"] = float(e.resultado_final["bono_expres"])  # = Expresidente.entrada_carrera
	var mon := {"st": previa.get("st", {}), "dias": e.dias_carrera + m.mandato.e_dias_oposicion(), "dias_por_anio": float(m.catalogo_leyes["sucesion"]["dias_por_anio"]),
		"completo": completo, "propio": SucesionCarrera.sector_propio(m), "reputacion": snappedf(clampf(rep, 0.0, 100.0), 0.01),
		"eco": float(e.partido.get("eje_eco", 0.0)), "inst": float(e.partido.get("eje_inst", 0.0)), "carrera": carrera,
		"reforma": {"vigente": m.mod.reeleccion.vigente(), "version": m.mod.reeleccion.version()}, "cfg": cfg}
	if espectador:
		mon["espera"] = int(cfg["semestres_espectador"])  # sin la clave (guardados de antes y salida directa) se vuelve al salir
	var ini: Dictionary = (previa.get("inicio", {}) as Dictionary).duplicate()
	if previa.is_empty():
		var pj: Variant = e.partido.get("personaje")
		ini = {"nombre": String(pj.get("nombre", "")) if pj is Dictionary else "", "region": String(e.partido.get("region_bastion", "")), "origen": "medios"}
		mon["partido"] = {"base": String(e.partido.get("partido_base", "")), "afiliacion": String(e.partido.get("afiliacion", "propio")),
			"nombre": String(e.partido.get("nombre", "")), "sigla": String(e.partido.get("sigla", ""))}
	ini["reglas"] = CarreraFamilia.REGLAS  # la vida que vuelve empieza su guardado desde aquí: ya con los eventos nuevos
	ini[CLAVE] = mon
	return {"semilla": int(previa.get("semilla", e.semilla)), "inicio": ini}


static func salida_valida(mon: Dictionary) -> bool:
	## ¿La salida de un guardado tiene la forma que espera `armar`? (CarreraGuardado.valido la revisa antes de reproducir.)
	for k in ["dias", "dias_por_anio", "reputacion", "eco", "inst"]:
		if not (mon.get(k) is int or mon.get(k) is float):
			return false
	if not (mon.get("st") is Dictionary and mon.get("carrera") is Array and mon.get("reforma") is Dictionary and mon.get("cfg") is Dictionary) \
			or not (mon.get("completo") is bool and mon.get("propio") is bool) or float(mon["dias_por_anio"]) <= 0.0:
		return false
	for k in ["edad_sin_carrera", "red_min", "apoyo_partido_min", "bienestar", "ahorros"]:
		if not (mon["cfg"].get(k) is int or mon["cfg"].get(k) is float):
			return false
	if not (mon["cfg"].get("dieta_como") is String and mon["cfg"].get("docencia") is Array):
		return false
	if mon.has("espera") and not ((mon["espera"] is int or mon["espera"] is float) and int(mon["espera"]) >= 0):
		return false
	if (mon["st"] as Dictionary).is_empty():
		var p: Variant = mon.get("partido")
		return p is Dictionary and ["base", "afiliacion", "nombre", "sigla"].all(func(k: String) -> bool: return p.get(k) is String)
	return (mon["st"].get("t") is int or mon["st"].get("t") is float) and mon["st"].get("historia") is Array and mon["st"].get("cargos") is Array


static func canonico(x: Variant) -> Variant:
	## La salida tal como vuelve de un guardado JSON (números enteros como int): la vida creada en memoria y la reproducida son idénticas.
	return _enteros(JSON.parse_string(JSON.stringify(x)))


static func _enteros(x: Variant) -> Variant:
	if x is Dictionary:
		var d := {}
		for k in x:
			d[k] = _enteros(x[k])
		return d
	if x is Array:
		return (x as Array).map(_enteros)
	if x is float and x == floorf(x) and absf(x) < CarreraVida.ESCALA_AZAR:
		return int(x)
	return x


static func armar(v: CarreraVida) -> void:
	## Lo llama CarreraVida.crear con inicio.moneda: parte de la copia de la vida (o de una armada desde el personaje), limpia el fin y la
	## candidatura presidencial, suma «presidente» a tus cargos, avanza a la salida y fija el bloque del gobierno que te sucede.
	var mon: Dictionary = v.inicio[CLAVE]
	var cfg: Dictionary = mon["cfg"]
	var spa := int(v.cat["semestres_por_anio"])
	var periodo := int(v.cat["calendario"]["presidencial"]["cada_anios"]) * spa
	var previa: Dictionary = mon["st"]
	var t0 := 0  # semestre en que asumiste La Moneda
	if previa.is_empty():
		t0 = (int(cfg["edad_sin_carrera"]) - int(v.cat["edad_inicio"])) * spa - periodo
		_sin_carrera(v, mon)
		CarreraFamilia.de_siempre(v, t0)
	else:
		var base := v.st
		v.st = previa.duplicate(true)
		for k in base:
			if not v.st.has(k):
				v.st[k] = base[k]
		if not CarreraFamilia.valida(previa.get("familia")):  # copia de antes de esa clave, o dañada
			CarreraFamilia.rehacer(v)
		t0 = CarreraGobierno.inicio(v, CarreraGobierno.ciclo(v) + 1)
	var st := v.st
	var completo := bool(mon["completo"])
	var x := float(mon["dias"]) * spa / float(mon["dias_por_anio"])  # semestres jugados desde que asumiste
	var sem := (maxi(1, roundi(x / periodo)) * periodo) if completo else maxi(1, ceili(x))  # un mandato completo son 8 semestres (4 años)
	st["t"] = t0 + sem
	for k in ["fin", "pendiente", "votacion", "interpelacion", "trabajo"]:
		st[k] = ""
	for k in ["presidencial", "candidatura", "oferta", "mandato", "estudio", "resultado"]:
		st[k] = {}
	st["cargo"] = ""
	st["cargo_hasta"] = -1
	st["terminos"] = 0
	st["cargos"].append({"cargo": "presidente", "t": t0})
	st["reputacion"] = float(mon["reputacion"])
	st["red"] = maxf(float(st["red"]), float(cfg["red_min"]))
	if String(st["partido"]) != "":
		st["apoyo_partido"] = maxf(float(st["apoyo_partido"]), float(cfg["apoyo_partido_min"]))
	st["ahorros"] = float(st["ahorros"]) + float(cfg["ahorros"])
	st["historia"].append({"t": t0, "k": "moneda_asume", "a": "", "b": ""})
	st["historia"].append({"t": int(st["t"]), "k": "moneda_sale", "a": "completo" if completo else "caida", "b": "propio" if bool(mon["propio"]) else "otro"})
	var prev: Dictionary = st.get(CLAVE, {})
	var bloques: Dictionary = (prev.get("bloques", {}) as Dictionary).duplicate()
	var k_sal := CarreraGobierno.ciclo(v)
	var mio := bloque_propio(v, float(mon["eco"]), float(mon["inst"]))
	if completo:
		bloques[str(k_sal - 1)] = mio
		bloques[str(k_sal)] = mio if bool(mon["propio"]) else _otro(v, mio, k_sal)
	else:
		bloques[str(k_sal)] = _otro(v, mio, k_sal)
	st[CLAVE] = {"t": int(st["t"]), "t0": t0, "completo": completo, "propio": bool(mon["propio"]), "sector": mio, "bloques": bloques,
		"dieta": String(cfg["dieta_como"]) if completo else String(prev.get("dieta", "")), "docencia": cfg["docencia"],
		"previo": {"carrera": mon["carrera"], "reforma": mon["reforma"]}}
	var espera := int(mon.get("espera", 0))  # 26-dic-2026: los semestres que miraste desde fuera (los bloques ya se fijaron al salir)
	if espera > 0:
		st["t"] = int(st["t"]) + espera
		st[CLAVE]["espera"] = espera
	if v.edad() >= int(v.cat["edad_fin"]):
		st["fin"] = "retiro"
		v.cronica("retiro", "", "")
	else:
		CarreraCiclo.al_abrir(v)  # el gobierno que asume arma su equipo: la oferta puede llegar este mismo semestre


static func _sin_carrera(v: CarreraVida, mon: Dictionary) -> void:
	## Sin Carrera previa: tu partido de la partida (el existente al que te uniste o el tuyo, inscrito y presidido por ti) y tu bienestar.
	var p: Dictionary = mon["partido"]
	var st := v.st
	st["bienestar"] = float(mon["cfg"]["bienestar"])
	if not (v.cat["core_escanos"] as Dictionary).has(String(st["region"])):
		st["region"] = "metropolitana"
	if v.partidos.has(String(p["base"])):
		st["partido"] = String(p["base"])
	elif String(p["afiliacion"]) != "independiente" and String(p["nombre"]) != "":
		var k: Dictionary = v.cat["partido_propio"]
		st["partido_propio"] = {"nombre": String(p["nombre"]).left(int(k["largo_nombre"])), "sigla": String(p["sigla"]).left(int(k["largo_sigla"])),
			"orientacion": _orientacion(v, float(mon["eco"]), float(mon["inst"])), "firmas": float(k["meta_firmas"]), "inscrito": true}
		st["partido"] = "propio"
		CarreraPartido.al_afiliar(v)  # lo presides
		st["hitos"]["lider"] = "presidencia"
		st["hitos"]["fundador"] = true


static func _orientacion(v: CarreraVida, eco: float, inst: float) -> String:
	## Orientación de partido propio más cercana a tu ideología.
	var mejor := ""
	var dmin := INF
	var os: Dictionary = v.cat["partido_propio"]["orientaciones"]
	for id in os:
		var ide: Dictionary = os[id]["ideologia"]
		var d := (float(ide["eco"]) - eco) * (float(ide["eco"]) - eco) + (float(ide["inst"]) - inst) * (float(ide["inst"]) - inst)
		if d < dmin:
			dmin = d
			mejor = String(id)
	return mejor


static func bloque_propio(v: CarreraVida, eco: float, inst: float) -> String:
	## Tu sector en la Carrera: el bloque de tu partido o, si no tiene uno de gobierno, el del partido más cercano a tu ideología.
	var ids: Array = (v.cat["gobierno"]["bloques"] as Array).map(func(b: Dictionary) -> String: return String(b["id"]))
	var p := String(v.st["partido"])
	var bl := String(v.info_partido(p).get("alias_bloque", "")) if p != "" else ""
	if ids.has(bl):
		return bl
	var mejor := String(ids[0])
	var dmin := INF
	for id in v.partidos:
		var f := v.info_partido(String(id))
		if not ids.has(String(f.get("alias_bloque", ""))) or not f.has("ideologia"):
			continue
		var d := (float(f["ideologia"]["eco"]) - eco) * (float(f["ideologia"]["eco"]) - eco) + (float(f["ideologia"]["inst"]) - inst) * (float(f["ideologia"]["inst"]) - inst)
		if d < dmin:
			dmin = d
			mejor = String(f["alias_bloque"])
	return mejor


static func _otro(v: CarreraVida, mio: String, k: int) -> String:
	## Bloque de otro sector para el gobierno `k`: sorteo fijo con los pesos de data › gobierno › bloques.
	var opciones: Array = (v.cat["gobierno"]["bloques"] as Array).filter(func(b: Dictionary) -> bool: return String(b["id"]) != mio)
	var total := 0.0
	for b in opciones:
		total += float(b["peso"])
	var x := float(Huella.fnv32("%d|moneda_otro%d" % [v.semilla, k])) / CarreraVida.ESCALA_AZAR * total
	for b in opciones:
		x -= float(b["peso"])
		if x < 0.0:
			return String(b["id"])
	return String(opciones.back()["id"]) if not opciones.is_empty() else mio


static func bloque_fijo(v: CarreraVida, k: int) -> String:
	## Bloque fijado para el gobierno `k` por una salida de La Moneda ("" si no hay).
	return String(v.st.get(CLAVE, {}).get("bloques", {}).get(str(k), ""))


static func activa(v: CarreraVida) -> bool:
	## ¿Esta vida volvió de La Moneda?
	return v.st.has(CLAVE)


static func suspendida(v: CarreraVida) -> bool:
	## ¿La dieta está suspendida? Con un cargo (todos se pagan con fondos públicos) o un trabajo del sector público que no sea docencia.
	if String(v.st["cargo"]) != "":
		return true
	var id := String(v.st["trabajo"])
	return String(v.trabajo(id).get("sector", "")) == "publico" and not (v.st[CLAVE].get("docencia", []) as Array).has(id)


static func dieta(v: CarreraVida) -> float:
	## Dieta de expresidente de este semestre (millones ilustrativos): el sueldo del cargo de referencia; 0 sin ella o suspendida.
	var c := String(v.st.get(CLAVE, {}).get("dieta", ""))
	if c == "" or suspendida(v):
		return 0.0
	return float(v.cat["cargos"].get(c, {}).get("sueldo", 0.0))


static func previo(v: CarreraVida) -> Dictionary:
	## Lo que pasa a la próxima partida presidencial: {carrera: filas del legado, reforma: {vigente, version}} ({} si nunca saliste).
	return v.st.get(CLAVE, {}).get("previo", {})


static func al_crear(m: MotorTurno) -> void:
	## Partida presidencial que viene de una vida que ya pasó por La Moneda (partido.previo): hereda el legado acumulado (estado.carrera)
	## y la reforma de reelección si seguía vigente. Sin partido.previo no hace nada (las partidas de siempre no cambian).
	var pr: Dictionary = m.estado.partido.get("previo", {})
	if pr.is_empty():
		return
	var filas: Array[Dictionary] = []
	for f in pr.get("carrera", []):
		if not (f is Dictionary) or not (f as Dictionary).has_all(["ciclo", "resultado", "puntaje", "aprobacion", "turnos"]):
			continue
		var fila := {"ciclo": int(f["ciclo"]), "resultado": String(f["resultado"]), "puntaje": int(f["puntaje"]), "aprobacion": float(f["aprobacion"]), "turnos": int(f["turnos"])}
		if (f as Dictionary).has("bono_expres"):
			fila["bono_expres"] = float(f["bono_expres"])
		filas.append(fila)
	m.estado.carrera.assign(filas)
	var rf: Dictionary = pr.get("reforma", {})
	if bool(rf.get("vigente", false)):
		m.estado.cartas_ejecutadas[ReformaReeleccion.CARTA] = true
		m.estado.extra["reeleccion_version"] = String(rf.get("version", "una"))


static func proximas(v: CarreraVida) -> Dictionary:
	## Semestres que faltan para inscribirte: {municipal, presidencial} (0 si es este semestre).
	return {"municipal": CarreraPolitica.proxima_inscripcion(v, "municipal") - int(v.st["t"]), "presidencial": CarreraPolitica.proxima_inscripcion(v, "presidencial") - int(v.st["t"])}
