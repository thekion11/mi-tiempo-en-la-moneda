class_name RelatoDesenlace
extends RefCounted
## Relato del final del periodo (Desenlaces): de 3 a 5 párrafos cortos que nombran lo que hiciste (tus leyes más recordadas, una obra
## inaugurada, una empresa creada, tu línea de Metro, la región que más te quiso, quién te dio la espalda) y cierran con el párrafo del
## tramo de legado (el mismo tramo que la pantalla de fin muestra al lado), y los destinos de 3 o 4 personajes después del gobierno
## (tu ministro de Hacienda, quien te traicionó o te fue leal, la jefatura de la oposición y la prensa). Textos con marcas {campo} en
## data/desenlaces.json; umbrales en leyes.json › desenlaces › destinos y › sucesion. Determinista: las variantes se eligen con
## Huella.fnv32 de la semilla, el periodo y el personaje. Con la reelección a la mano, un párrafo la cuenta antes del legado (repaso 29-dic).

## Finales cuyo primer párrafo ya habla de las emergencias o los escándalos: no se repiten en el párrafo de tropiezos.
const YA_CUENTAN_TROPIEZOS := ["acusacion_en_puerta", "caida_emergencias", "sobreviviente"]


static func _tx() -> Dictionary:
	return Desenlaces.textos()


static func _t(texto: String) -> String:
	## Texto en el idioma de la interfaz si hay traducción registrada (en español, o en las pruebas sin idioma, queda igual). Solo
	## presentación: el epílogo no entra en la huella ni en el guardado.
	return String(TranslationServer.translate(texto)) if texto != "" else texto


static func ingles() -> bool:
	## Si el juego está en inglés, para las cifras (coma de miles, punto decimal). Lee TranslationServer: la simulación no usa Idioma; en las pruebas sin idioma queda «es».
	return TranslationServer.get_locale().begins_with("en")


static func miles(n: int) -> String:
	## Entero con punto de miles (formato chileno): 9000 -> «9.000»; en inglés con coma, «9,000», como Tema.miles en la interfaz.
	var sep := "," if ingles() else "."
	var s := str(absi(n))
	var res := ""
	while s.length() > 3:
		res = sep + s.substr(s.length() - 3) + res
		s = s.substr(0, s.length() - 3)
	return ("-" if n < 0 else "") + s + res


static func cifra(v: Variant) -> String:
	## Número para un texto, redondeado a un decimal: entero con miles si el decimal es cero; si no, un decimal con coma.
	if not is_finite(float(v)):
		return str(v)  # inf o nan tal cual (antes salía «0,inf»)
	var t := "%.1f" % float(v)
	if t.ends_with(".0"):
		return miles(t.to_int())
	var entero := t.get_slice(".", 0)  # la parte entera también con su separador de miles: «1.234,5» o «1,234.5»
	var signo := "-" if entero.begins_with("-") else ""
	return signo + miles(absi(entero.to_int())) + ("." if ingles() else ",") + t.get_slice(".", 1)


static func conteo(clave: String, n: int) -> String:
	## «una emergencia» o «3 emergencias» (data/desenlaces.json › conteos).
	var c: Array = _tx().get("conteos", {}).get(clave, ["%d", "%d"])
	return String(c[0] if n == 1 else c[1]).format({"n": n})


static func _citar(titulos: Array) -> String:
	## Títulos entre comillas y en lista: «A», «B» y «C»; en inglés traducidos, “A”, “B” and “C” (play-review 29-dic: salía «A» y «B» en español),
	## y las comillas de adentro pasan a simples: “Clean-up plan for ‘sacrifice zones’”.
	var en := ingles()
	var q: Array = titulos.map(func(t: String) -> String: return ("“%s”" % _t(t).replace("“", "‘").replace("”", "’")) if en else "«%s»" % _t(t))  # sin “ ” anidadas
	if q.size() <= 1:
		return "".join(q)
	return ", ".join(q.slice(0, q.size() - 1)) + (" and " if en else " y ") + String(q[q.size() - 1])


static func destacadas(m: MotorTurno, r: Dictionary) -> Array:
	## Títulos de las leyes más recordadas del periodo: primero las que cumplieron una promesa, luego en orden de aprobación.
	var prom := {}
	for p in m.estado.promesas_campana:
		prom[String(p.get("carta_id", ""))] = true
	var ids: Array = (r["leyes_ids"] as Array).filter(func(c: String) -> bool: return prom.has(c)) + (r["leyes_ids"] as Array).filter(func(c: String) -> bool: return not prom.has(c))
	var n := int(m.catalogo_leyes["desenlaces"].get("leyes_destacadas", 2))
	return ids.slice(0, n).map(func(c: String) -> String: return String(m._cartas_por_id[c]["titulo"]))


static func _nombre(m: MotorTurno, id: String) -> String:
	return String(FichasPersonajes.base(m, id).get("nombre", "")) if id != "" else ""


static func _leal(m: MotorTurno, r: Dictionary) -> String:
	## El ministro con mejor relación contigo, si llega a destinos › relacion_leal (ni quien te dio la espalda ni Hacienda, que tiene su destino).
	var pp := m.mod.profundidad
	if not pp.activo():
		return ""
	var mejor := ""
	var umbral := float(m.catalogo_leyes["desenlaces"]["destinos"]["relacion_leal"])
	for id in m.estado.gabinete:
		if id == String(r.get("traicion_id", "")) or bool(pp.estado_de(id).get("fuera", false)) or _es_hacienda(m, id):
			continue
		if pp.relacion(id) >= umbral and (mejor == "" or pp.relacion(id) > pp.relacion(mejor)):
			mejor = id
	return mejor


static func _es_hacienda(m: MotorTurno, id: String) -> bool:
	return String(m.catalogo_ministros.get(id, {}).get("ministerio", "")) == "min_hacienda"


static func valores(m: MotorTurno, r: Dictionary) -> Dictionary:
	## Marcas {campo} de los textos, ya escritas para el jugador.
	var e := m.estado
	var v := {}
	for k in ["aprobacion", "fiscal"]:
		v[k] = "%d" % roundi(float(r[k]))
	v["region_aprob"] = "%d" % roundi(float(r["region_alta"]))
	v["region_fria_aprob"] = "%d" % roundi(float(r["region_baja"]))
	for k in ["semanas", "leyes", "rechazos", "obras", "empresas", "promesas", "promesas_cumplidas", "puntaje"]:
		v[k] = miles(int(r[k]))
	v["voto"] = cifra(r["voto"])
	v["margen_voto"] = cifra(r["margen_voto"])
	v["retador"] = String(r.get("retador", ""))
	v["region"] = _t(String(r["region"]))  # §R13: en inglés el nombre de la región y los alias también van traducidos (presentación)
	v["region_fria"] = _t(String(r["region_fria"]))
	v["crisis_txt"] = conteo("crisis", int(r["crisis"]))
	v["escandalos_txt"] = conteo("escandalos", int(r["escandalos"]))
	v["traiciones_txt"] = conteo("traiciones", int(r["traiciones"]))
	v["rupturas_txt"] = conteo("rupturas", int(r["rupturas"]))
	v["leyes_titulos"] = _citar(destacadas(m, r))
	var obras := e.obras_terminadas
	v["obra"] = NombreCompuesto.de_obra(obras[obras.size() - 1], e.lineas_jugador) if not obras.is_empty() else ""  # «título · variante»: la variante traducida; el nombre propio de la línea, tal cual
	v["obras_otras"] = conteo("obras", obras.size() - 1)
	v["obras_txt"] = conteo("obras", int(r["obras"]))
	v["empresa"] = ""
	var creadas: Dictionary = e.extra.get("empresas_prop", {}).get("creadas", {})
	if not creadas.is_empty():
		var sec := String(creadas[creadas.keys()[creadas.size() - 1]])
		v["empresa"] = _t(String(m.mod.empresas.prop.cfg()["sectores"].get(sec, {}).get("nombre", "")))
	v["linea"] = ""
	if not e.lineas_jugador.is_empty():  # el nombre que escribió el jugador queda tal cual; el título de la propuesta, traducido
		var lj: Dictionary = e.lineas_jugador[e.lineas_jugador.size() - 1]
		v["linea"] = String(lj.get("nombre", "")) if bool(lj.get("nombre_propio", false)) else _t(String(lj.get("nombre", "")))
	var antigua := bool(r.get("epoca_antigua", false))  # repaso del 29-dic: antes de 1990 el gabinete lleva los apodos de hoy («Ex Alcalde de…»)
	v["traicion"] = "" if antigua else _t(_nombre(m, String(r.get("traicion_id", ""))))
	v["leal"] = "" if antigua else _t(_nombre(m, _leal(m, r)))
	return v


static func _juntar(res: Array[String], frases: Array[String], largo: int) -> void:
	## Junta las frases en un párrafo sin pasar de `largo` caracteres (la primera va siempre; las demás, si caben).
	if frases.is_empty():
		return
	var p := frases[0]
	for f in frases.slice(1):
		if p.length() + 1 + f.length() <= largo:
			p += " " + f
	res.append(p)


static func parrafos(m: MotorTurno, id: String, r: Dictionary) -> Array[String]:
	## De 3 a 5 párrafos: apertura del final, lo que hiciste, la gente y las regiones, los tropiezos (si los hubo) y el legado; uno más
	## antes del legado si `r.reeleccion` trae la línea de reelección (Desenlaces.secundario).
	var tx := _tx()
	var v := valores(m, r)
	var motivo := String(r["motivo"])
	var fin: Dictionary = tx["finales"][id]
	var sin_campana := bool(r.get("epoca", false)) or not bool(r.get("hubo_campana", 1))  # época o segundo mandato seguido: no hubo campaña
	var sin_prom := sin_campana and int(r["promesas"]) == 0 and fin.has("apertura_sin_promesas")  # repaso del 29-dic: sin «0 de 0 promesas»
	var res: Array[String] = [String(fin["apertura_sin_promesas" if sin_prom else "apertura"]).format(v)]
	var h: Dictionary = tx["hechos"]
	var hechos: Array[String] = []
	if motivo == "derrota_electoral":
		if int(r["promesas"]) > 0:
			hechos.append(String(h["campana"]).format(v))
	else:
		hechos.append(String(h["leyes_varias" if int(r["leyes"]) > 1 else ("leyes_una" if int(r["leyes"]) == 1 else "leyes_ninguna")]).format(v))
		if bool(r.get("epoca_antigua", false)):  # repaso 2 (G-G3): antes de 1990 no se nombran obras, empresas ni líneas del Chile de hoy
			if int(r["obras"]) > 0:
				hechos.append(String(h.get("obras_epoca", "")).format(v))
		else:
			if String(v["obra"]) != "":
				hechos.append(String(h["obras_varias" if int(r["obras"]) > 1 else "obra"]).format(v))
			if String(v["empresa"]) != "":
				hechos.append(String(h["empresa"]).format(v))
			elif String(v["linea"]) != "":
				hechos.append(String(h["metro"]).format(v))
	_juntar(res, hechos, int(m.catalogo_leyes["desenlaces"]["largo_parrafo"]))
	var p: Dictionary = tx["personas"]
	var gente: Array[String] = []
	if String(v["region"]) != "" and id != "regional":  # con poca aprobación aun en tu mejor región, no se dice que «te quisieron»
		var querida := float(r["region_alta"]) >= float(m.catalogo_leyes["desenlaces"]["destinos"]["region_querida"])
		gente.append(String(p["region" if querida else "region_tibia"]).format(v))
	if String(v["traicion"]) != "" and id != "traicionado":
		gente.append(String(p["traicion"]).format(v))
	elif int(r["rupturas"]) > 0 and id != "caida_coalicion":
		gente.append(String(p["rupturas"]).format(v))
	elif String(v["leal"]) != "" and motivo != "derrota_electoral":
		gente.append(String(p["leal"]).format(v))
	if gente.size() == 1 and String(v["region_fria"]) != "" and v["region_fria"] != v["region"] and float(r["region_alta"]) >= float(m.catalogo_leyes["desenlaces"]["destinos"]["region_querida"]):
		gente.append(String(p["region_fria"]).format(v))
	_juntar(res, gente, int(m.catalogo_leyes["desenlaces"]["largo_parrafo"]))
	if motivo != "derrota_electoral" and not (id in YA_CUENTAN_TROPIEZOS):
		var tr: Dictionary = tx["tropiezos"]
		var c := int(r["crisis"]) > 0
		var s := int(r["escandalos"]) > 0
		if c or s:
			res.append(String(tr["ambos" if c and s else ("crisis" if c else "escandalos")]).format(v))
	if String(r.get("reeleccion", "")) != "":  # repaso 29-dic (G-G1): la reelección es una línea aparte, no el final
		res.append(String(tx["finales"][String(r["reeleccion"])]["apertura"]).format(v))
	var clave := "derrota" if motivo == "derrota_electoral" else ("caido" if motivo == "crisis" else String(r["tramo"]))
	if bool(r.get("epoca_antigua", false)) and (tx["legado"] as Dictionary).has(clave + "_epoca"):
		clave += "_epoca"  # sin «tu próxima campaña» después de un gobierno de época (G-G3)
	res.append(String(tx["legado"].get(clave, "")).format(v))
	return res


static func linea_reeleccion(m: MotorTurno, r: Dictionary) -> String:
	## Texto de la línea de reelección del epílogo (Desenlaces.secundario), con sus marcas llenas; "" si no hay.
	var id := String(r.get("reeleccion", ""))
	return String(_tx()["finales"][id]["apertura"]).format(valores(m, r)) if id != "" else ""


static func _elegir(m: MotorTurno, clave: String, pj: String) -> String:
	var lista: Array = _tx()["destinos"].get(clave, [])
	if lista.is_empty():
		return ""
	return String(lista[Huella.fnv32("%d:%d:%s:%s" % [m.estado.semilla, m.estado.ciclo, clave, pj]) % lista.size()])


static func _de_grupo(m: MotorTurno, grupo: String, menor_relacion: bool) -> String:
	## Personaje del elenco ampliado de ese grupo: el de peor relación contigo (oposición) o uno fijo según la semilla (prensa, partido).
	var ids: Array = []
	var quitados := FinEpoca.fuera_del_elenco(m)  # repaso 2 (G-G3): sin quien aún no existía en la época (Fiscal Nacional antes de 1999…)
	for p in FichasPersonajes.ampliado():
		if String(p.get("grupo", "")) == grupo and not quitados.has(String(p.get("id", ""))):
			ids.append(String(p["id"]))
	if ids.is_empty():
		return ""
	if not menor_relacion or not m.mod.profundidad.activo():
		return String(ids[Huella.fnv32("%d:%s" % [m.estado.semilla, grupo]) % ids.size()])
	var peor := String(ids[0])
	for id in ids:
		if m.mod.profundidad.relacion(id) < m.mod.profundidad.relacion(peor):
			peor = id
	return peor


static func _destino(m: MotorTurno, pj: String, clave: String) -> Dictionary:
	var b := FichasPersonajes.base(m, pj)
	var t := _elegir(m, clave, pj)
	if b.is_empty() or t == "":
		return {}
	var cargo := String(b.get("cargo", ""))
	if String(b.get("tipo", "")) == "ministro" and not m.estado.gabinete.has(pj) and cargo != "":
		# repaso 29-dic: quien dejó el gabinete (p. ej. el ministro de Hacienda reemplazado que después te traicionó) no aparece con la
		# misma cartera que el titular de hoy; la forma es neutra en género (los ministros no traen género en los datos) y sin artículo, porque
		# las carteras de época no son «Ministerio» («Secretaría de Hacienda», «Real Hacienda», «Maestre de campo general del Reino»)
		cargo = String(_tx().get("cargos", {}).get("extitular", "{cartera}")).format({"cartera": _t(cargo)})
	return {"id": pj, "nombre": String(b["nombre"]), "cargo": cargo, "texto": t, "clave": clave}


static func destinos(m: MotorTurno, r: Dictionary) -> Array[Dictionary]:
	## Qué fue de 3 o 4 personajes después del periodo (en la derrota: partido, asesoría y prensa): [{id, nombre, cargo, texto, clave}],
	## con `clave` = la entrada de data/desenlaces.json › destinos que tocó (la interfaz elige con ella la cara del personaje).
	var e := m.estado
	var motivo := String(r["motivo"])
	var pares: Array = []
	if bool(r.get("epoca_antigua", false)):
		return []  # repaso 2 (G-G3): los destinos son del Chile de hoy (directorios de bancos, Senado, columnas dominicales)
	if motivo == "derrota_electoral":
		pares = [[_de_grupo(m, "partido", false), "partido_derrota"], [_de_grupo(m, "asesores", false), "asesor_derrota"], [_de_grupo(m, "prensa", false), "prensa_derrota"]]
	else:
		var cfg: Dictionary = m.catalogo_leyes["desenlaces"]["destinos"]
		var hac := ""
		for id in e.gabinete:
			hac = id if _es_hacienda(m, id) else hac
		var f := float(r["fiscal"])
		pares.append([hac, "hacienda_bien" if f >= float(cfg["fiscal_bien"]) else ("hacienda_mal" if f <= float(cfg["fiscal_mal"]) else "hacienda_medio")])
		var tr := String(r.get("traicion_id", ""))
		pares.append([tr, "traicion"] if tr != "" and tr != hac else [_leal(m, r), "leal"])
		pares.append([_de_grupo(m, "oposicion", true), _clave_oposicion(m, r)])
		pares.append([_de_grupo(m, "prensa", false), "prensa_" + ("caido" if motivo == "crisis" else String(r["tramo"]))])
	var res: Array[Dictionary] = []
	var vistos := {}
	var traidor := String(r.get("traicion_id", ""))
	for par in pares:
		if String(par[0]) == "" or vistos.has(par[0]):
			continue
		# repaso 29-dic: quien te dio la espalda (el epílogo lo dice) tiene siempre el destino «traicion», aunque ocupe otro lugar de la
		# lista (tu ministro de Hacienda, la jefatura opositora, la prensa o el partido); si no, su tarjeta contradecía al epílogo
		var d := _destino(m, String(par[0]), "traicion" if traidor != "" and String(par[0]) == traidor else String(par[1]))
		if not d.is_empty():
			vistos[par[0]] = true
			res.append(d)
	return res


static func _clave_oposicion(m: MotorTurno, r: Dictionary) -> String:
	## Destino de la jefatura opositora, coherente con la sucesión que anuncia MotorMandato.sucesion (mismos umbrales de leyes.json).
	if String(r["motivo"]) == "crisis":
		return "opositor_crisis"
	if m.mod.reeleccion.podra_postular():  # misma condición con que MotorMandato.sucesion calla la línea de sucesión (con tope o derogada, sí hay sucesión)
		return "opositor_espera"
	if not SucesionCarrera.sector_propio(m):  # repaso 28-dic: en la zona reñida la sucesión puede decir «ganó la oposición»; sin esto el destino decía que perdió
		return "opositor_gana"
	var c: Dictionary = m.catalogo_leyes["sucesion"]
	return "opositor_pierde" if m.estado.ind("aprobacion") >= float(c["umbral_gana"]) else "opositor_renida"
