extends SceneTree
## Finales según tu legado y logros para rejugar (dueño, 14-dic-2026: «Logros y finales: más finales distintos según tu legado, y logros
## para rejugar»). 1) Cada final de leyes.json › desenlaces sale de un estado armado a mano. 2) El final y su relato nunca contradicen el
## tramo de legado (el párrafo de legado es el del tramo; los finales que hablan de memoria piden tramo). 3) Los textos existen y sus marcas
## se llenan. 4) Los logros para rejugar se desbloquean, se guardan en la colección con su progreso, no se cuentan dos veces, respetan los
## secretos y las partidas con trucos; un archivo viejo se sigue leyendo. 5) La pantalla de fin muestra el epílogo, los destinos y los logros.
## 6) Desenlaces y logros no tocan el estado ni la huella de los datos.

var _fallos := 0
var datos: Dictionary
var _emerg: Array[String] = []


func _check(c: bool, msg: String) -> void:
	if not c:
		print("FALLO: ", msg)
		_fallos += 1


func _init() -> void:
	_correr.call_deferred()


func _aprobacion(m: MotorTurno, v: float) -> void:
	for id in m.estado.aprobacion_regional.keys():
		m.estado.aprobacion_regional[id] = v
	m.estado.indicadores["aprobacion"] = v


func _puntaje(tramo: String) -> int:
	## Un puntaje que cae dentro del tramo pedido (legado_carrera › tramos).
	var tr: Array = datos["leyes"]["legado_carrera"]["tramos"]
	for i in range(tr.size()):
		if String(tr[i]["id"]) == tramo:
			return int(tr[i]["min_puntaje"]) + (1 if i == 0 else (int(tr[i - 1]["min_puntaje"]) - int(tr[i]["min_puntaje"])) / 2)
	return 0


func _base(etapa: String, semilla: int = 31) -> MotorTurno:
	## Periodo cerrado «neutro»: aprobación 50 en todo el país, caja 20 (§R13: entre «endeudado» y «austero»), la mitad de 4 promesas, sin leyes ni obras ni sobresaltos,
	## tramo «sin huella». Así el final es «transicion» y cada receta mueve un solo eje.
	var m := AyudaV2.gobierno(datos, semilla)
	var e := m.estado
	e.etapa = etapa
	e.registro_acciones.clear()
	e.extra.erase("personajes_arcos")
	e.extra.erase("empresas_prop")
	e.extra.erase("mandatos_seguidos")
	_aprobacion(m, 50.0)
	e.indicadores["fiscal"] = 20.0
	e.indicadores["cohesion"] = 60.0
	e.promesas_campana.clear()
	for i in range(4):
		e.promesas_campana.append({"carta_id": "p%d" % i, "titulo": "p%d" % i, "cumplida": i < 2})
	e.obras_terminadas.clear()
	e.lineas_jugador.clear()
	if not e.economia.has("valores"):
		m.economia.valor("crecimiento")
	e.economia["valores"]["crecimiento"] = m.economia.media("crecimiento")
	e.turno_actual = {"fin_mandato": 209, "crisis": 104, "derrota_electoral": 9}[etapa]
	e.resultado_final = {"motivo": etapa, "puntaje": _puntaje("sin_huella") if etapa != "derrota_electoral" else 0}
	return m


func _accion(m: MotorTurno, tipo: String, detalle: Dictionary, n: int = 1) -> void:
	for i in range(n):
		m.estado.registro_acciones.append({"turno": 5, "dia": 30, "etapa": "gobierno", "tipo": tipo, "detalle": detalle.duplicate()})


func _leyes(m: MotorTurno, n: int, rechazos: int = 0) -> void:
	var ids: Array = m._cartas_por_id.keys()
	for i in range(n):
		_accion(m, "votacion", {"carta": ids[i], "aprobada": true})
	for i in range(rechazos):
		_accion(m, "votacion", {"carta": ids[n + i], "aprobada": false})


func _tramo(m: MotorTurno, tramo: String) -> void:
	m.estado.resultado_final["puntaje"] = _puntaje(tramo)


func _receta(id: String) -> MotorTurno:
	## Estado mínimo que lleva a cada final (cifras leídas de leyes.json para no depender de los umbrales).
	var L := {}
	for f in datos["leyes"]["desenlaces"]["lista"]:
		L[String(f["id"])] = f
	var umbral := float(datos["leyes"]["hemiciclo"]["umbral_victoria_presidencial"])
	match id:
		"derrota_primarias":  # §R13: tu partido eligió a otro candidato
			var m := _base("derrota_electoral")
			m.estado.ultima_eleccion = {"primarias": true, "umbral": 50.0, "voto_final": 44.0, "retador": "Daniela Fuenzalida Rojas"}
			m.estado.resultado_final = {"motivo": "derrota_electoral", "primarias": true, "voto_final": 44.0, "puntaje": 0}
			return m
		"derrota_estrecha", "derrota":
			var m := _base("derrota_electoral")
			m.estado.ultima_eleccion = {"umbral": umbral}
			m.estado.resultado_final = {"motivo": "derrota_electoral", "voto_final": umbral - (float(L["derrota_estrecha"]["margen_voto_max"]) * (0.5 if id == "derrota_estrecha" else 3.0)), "puntaje": 0}
			return m
		"acusacion_en_puerta":
			var m := _base("crisis")
			m.estado.turno_actual = 52
			_accion(m, "escandalo_ministro", {"ministro": "x"}, ceili(float(L[id]["escandalos_ano_min"])) + 1)
			return m
		"caida_caja":
			var m := _base("crisis")
			m.estado.indicadores["fiscal"] = float(L[id]["fiscal_max"]) - 5.0
			return m
		"caida_coalicion":
			var m := _base("crisis")
			_accion(m, "coalicion_ruptura", {"id": "aliado"})
			return m
		"caida_emergencias", "sobreviviente":
			var m := _base("crisis" if id == "caida_emergencias" else "fin_mandato")
			var n := ceili(float(L[id]["crisis_ano_min"]) * float(m.estado.turno_actual) / float(datos["leyes"]["desenlaces"]["semanas_por_anio"])) + 1
			for i in range(n):
				_accion(m, "evento", {"id": _emerg[i % _emerg.size()], "aplicado": true})
			return m
		"caida":
			return _base("crisis")
	var m := _base("fin_mandato")
	var e := m.estado
	match id:
		"intrascendente":
			e.promesas_campana.clear()
		"dinastia":
			e.extra["mandatos_seguidos"] = 2
			_aprobacion(m, float(L[id]["aprobacion_min"]) + 2.0)
		"reelegido", "reeleccion_fallida":
			e.cartas_ejecutadas["reforma_reeleccion"] = 1
			_aprobacion(m, float(L["reelegido"]["aprobacion_min"]) + (2.0 if id == "reelegido" else -15.0))
		"estadista":
			_aprobacion(m, float(L[id]["aprobacion_min"]) + 5.0)
			for p in e.promesas_campana:
				p["cumplida"] = true
			for i in range(int(L[id]["obras_min"])):
				e.obras_terminadas.append({"id": "o%d" % i, "nombre": "Hospital %d" % i})
			_tramo(m, String(L[id]["tramo_min"]))
		"reformista":
			_leyes(m, int(L[id]["leyes_min"]))
			e.promesas_campana[2]["cumplida"] = true
			_tramo(m, String(L[id]["tramo_min"]))
		"tecnocrata":
			e.indicadores["fiscal"] = float(L[id]["fiscal_min"]) + 2.0
			e.economia["valores"]["crecimiento"] = m.economia.media("crecimiento") + float(L[id]["crecimiento_min"]) + 0.2
			_tramo(m, String(L[id]["tramo_min"]))
		"empresario":
			var sec: Array = (m.mod.empresas.prop.cfg()["sectores"] as Dictionary).keys()
			var st := {"creadas": {}, "vendida": {}, "cerradas": {}, "modelos": {}, "retiros": {}}
			for i in range(int(L[id]["empresas_min"])):
				st["creadas"]["creada_" + String(sec[i])] = String(sec[i])
				st["modelos"]["creada_" + String(sec[i])] = "servicio"
			e.extra["empresas_prop"] = st
		"constructor":
			for i in range(int(L[id]["obras_min"])):
				e.obras_terminadas.append({"id": "o%d" % i, "nombre": "Puente %d" % i})
			_tramo(m, String(L[id]["tramo_min"]))
		"traicionado":
			var viv := {}
			for i in range(int(L[id]["traiciones_min"])):
				viv[e.gabinete[i]] = ["traicion"]
			e.extra["personajes_arcos"] = {"cursor": 0, "ult": -1000, "pend": {}, "vividos": {str(e.ciclo): viv}, "prom": {}, "acum": {}}
		"popular":
			_aprobacion(m, float(L[id]["aprobacion_min"]) + 1.0)
		"regional":
			_aprobacion(m, 45.0)
			e.aprobacion_regional["aysen"] = 45.0 + float(L[id]["region_dif_min"]) + 5.0
		"minoria":
			var n := int(L[id]["rechazos_min"]) + 1
			_leyes(m, n, n)
		"austero":
			e.indicadores["fiscal"] = float(L[id]["fiscal_min"]) + 2.0
		"endeudado":
			e.indicadores["fiscal"] = float(L[id]["fiscal_max"]) - 5.0
		"impopular":
			_aprobacion(m, float(L[id]["aprobacion_max"]) - 3.0)
		"buen_gobierno":
			_tramo(m, String(L[id]["tramo_min"]))
	return m


func _finales() -> void:
	var lista: Array = datos["leyes"]["desenlaces"]["lista"]
	_check(lista.size() >= 12, "al menos 12 finales (%d)" % lista.size())
	var tx := Desenlaces.textos()
	var cfg: Dictionary = datos["leyes"]["legado_carrera"]
	var campos := Desenlaces.resumen(_base("fin_mandato")).keys()
	var vistos := {}
	for f in lista:
		var id := String(f["id"])
		_check(not vistos.has(id), "final repetido: %s" % id)
		vistos[id] = true
		var t: Dictionary = tx["finales"].get(id, {})
		_check(String(t.get("titulo", "")) != "" and String(t.get("apertura", "")) != "" and String(t.get("pista", "")) != "", "el final %s tiene título, apertura y pista" % id)
		for k in f:  # toda condición es un campo del resumen o una especial
			var clave := String(k)
			if clave in Desenlaces.ESPECIALES:
				continue
			var campo := clave.substr(0, clave.length() - 4) if (clave.ends_with("_min") or clave.ends_with("_max")) else clave
			_check(campo in campos, "el final %s pide un campo que el resumen no trae: %s" % [id, clave])
		var m := _receta(id)
		var antes := m.estado.calcular_huella()
		var fin := m.mandato.epilogo()
		var sec := bool(f.get("secundario", false))  # repaso 29-dic: la reelección es una línea aparte del epílogo, no el final
		var dado := String((fin.get("reeleccion", {}) as Dictionary).get("id", "")) if sec else String(fin["id"])
		_check(dado == id, "la receta de «%s» da «%s»" % [id, dado])
		_check(not sec or not bool(_cond_de(lista, String(fin["id"])).get("secundario", false)), "%s: el final principal no es una línea secundaria (%s)" % [id, fin["id"]])
		_check(m.estado.calcular_huella() == antes, "calcular el final no toca el estado (%s)" % id)
		var p: Array = fin.get("parrafos", [])
		var extra := 0 if (fin.get("reeleccion", {}) as Dictionary).is_empty() else 1
		_check(p.size() >= 3 and p.size() <= 5 + extra, "el relato de %s tiene de 3 a 5 párrafos, más la línea de reelección (%d)" % [id, p.size()])
		for x in p:
			_check(not String(x).contains("{") and String(x).length() > 20, "párrafo sin marcas sin llenar (%s): %s" % [id, x])
		var d: Array = fin.get("destinos", [])
		_check(d.size() >= 3 and d.size() <= 4, "%s: 3 o 4 destinos de personajes (%d)" % [id, d.size()])
		# coherencia con el tramo de legado: el último párrafo es el del tramo, y el tramo es el que muestra la pantalla de fin
		var r: Dictionary = fin["resumen"]
		var t2 := LegadoCarrera.tramo({"resultado": m.estado.etapa, "puntaje": int(m.estado.resultado_final["puntaje"])}, cfg)
		_check(String(r["tramo"]) == String(t2.get("id", "")), "%s: el resumen usa el mismo tramo que el legado" % id)
		var clave_leg := "derrota" if m.estado.etapa == "derrota_electoral" else ("caido" if m.estado.etapa == "crisis" else String(r["tramo"]))
		_check(String(p[p.size() - 1]) == String(tx["legado"][clave_leg]).format(RelatoDesenlace.valores(m, r)), "%s: el párrafo final es el del tramo %s" % [id, clave_leg])
		if m.estado.etapa != "derrota_electoral":
			_check(PantallaFin.lineas_legado(m)[0].begins_with(String(t2["nombre"])), "%s: la línea de legado de la pantalla nombra el mismo tramo" % id)
	var imp := _receta("impopular")  # con poca aprobación en todas partes no se dice que una región «te quiso»
	_check(not "\n".join(imp.mandato.epilogo()["parrafos"]).contains("te quisieron"), "sin una región con buena aprobación, el relato no dice que te quisieron")
	# repaso 28-dic: los destinos no contradicen el final ni la sucesión (por la `clave` de cada destino)
	var clave_de := func(m: MotorTurno, prefijo: String) -> String:
		for x in m.mandato.epilogo()["destinos"]:
			if String(x["clave"]).begins_with(prefijo):
				return String(x["clave"])
		return ""
	var Lf := {}
	for f in lista:
		Lf[String(f["id"])] = f
	var cc := _receta("caida_caja")
	cc.estado.indicadores["fiscal"] = float(Lf["caida_caja"]["fiscal_max"]) - 0.5  # en el borde de su umbral
	for par in [[_receta("tecnocrata"), "hacienda_bien"], [_receta("austero"), "hacienda_bien"], [_receta("endeudado"), "hacienda_mal"], [cc, "hacienda_mal"]]:
		var m0: MotorTurno = par[0]
		_check(clave_de.call(m0, "hacienda_") == String(par[1]), "%s: su ministro de Hacienda termina en %s (%s)" % [m0.mandato.epilogo()["id"], par[1], clave_de.call(m0, "hacienda_")])
	var cs: Dictionary = datos["leyes"]["sucesion"]
	var txs: Dictionary = cs["textos"]
	for sem in range(20):
		for ap in [35.0, float(cs["umbral_renida"]), (float(cs["umbral_renida"]) + float(cs["umbral_gana"])) / 2.0, float(cs["umbral_gana"]) - 0.01, float(cs["umbral_gana"]), 70.0]:
			for reel in ["", "puede", "tope", "derogada"]:
				var rn := _base("fin_mandato", 400 + sem)
				_aprobacion(rn, ap)
				if reel != "":
					rn.estado.cartas_ejecutadas["reforma_reeleccion"] = 1
				if reel == "tope":
					rn.estado.extra["mandatos_seguidos"] = rn.mod.reeleccion.mandatos_max()
				elif reel == "derogada":
					rn.estado.extra["reeleccion_derogada"] = true
				var linea := rn.mandato.sucesion()
				var k: String = clave_de.call(rn, "opositor_")
				var ok := (linea == "" and k == "opositor_espera") or ((linea == String(txs["gana"]) or linea == String(txs["renida_gana"])) and k in ["opositor_pierde", "opositor_renida"]) or ((linea == String(txs["pierde"]) or linea == String(txs["renida_pierde"])) and k == "opositor_gana")
				_check(ok, "semilla %d, %.2f %%, reelección «%s»: la línea de sucesión y el destino de la oposición calzan (%s / %s)" % [400 + sem, ap, reel, linea.left(40), k])
	# finales que hablan de memoria o de olvido van atados a su tramo
	var L := {}
	for f in lista:
		L[String(f["id"])] = f
	for id in ["estadista", "reformista", "tecnocrata", "constructor"]:
		_check(String(L[id].get("tramo_min", "")) in ["correcto", "recordado"], "%s pide al menos «Gobierno correcto»" % id)
	_check(String(L["buen_gobierno"].get("tramo_min", "")) == "recordado", "«Un gobierno que se extraña» pide «Gobierno recordado»")
	_check(String(L["intrascendente"].get("tramo_max", "")) == "sin_huella", "«intrascendente» no sale con un gobierno recordado")
	_check(String(L["transicion"].get("tramo_max", "")) == "correcto", "«transición» no sale con un gobierno recordado")
	# repaso 27 y 28-dic: un gobierno recordado no pierde su final propio por «Un gobierno que se extraña», ni con mucho puntaje
	for id in ["estadista", "tecnocrata", "reformista", "constructor"]:
		var rec := _receta(id)
		for pts in [1551, 1650, 1800, 2400]:
			rec.estado.resultado_final["puntaje"] = pts
			_check(Desenlaces.elegir(Desenlaces.resumen(rec), datos["leyes"]) == id, "la receta de %s con %d puntos sigue siendo %s" % [id, pts, id])
	var est := _receta("estadista")
	est.estado.resultado_final["puntaje"] = 1650
	for ap in [62.0, 65.0, 70.0]:
		_aprobacion(est, ap)
		_check(Desenlaces.elegir(Desenlaces.resumen(est), datos["leyes"]) == "estadista", "estadista con 1.650 puntos y %d %% de aprobación sigue siendo estadista" % int(ap))
	var extr := _base("fin_mandato")  # sin rasgo que destaque, un gobierno recordado sí termina en «Un gobierno que se extraña»
	_tramo(extr, "recordado")
	_check(Desenlaces.elegir(Desenlaces.resumen(extr), datos["leyes"]) == "buen_gobierno", "un gobierno recordado sin rasgo propio termina en «Un gobierno que se extraña»")
	# barrido: para muchos estados, el final elegido cumple siempre su tramo y todo mandato completo tiene final
	var bases: Array[MotorTurno] = [_base("fin_mandato"), _receta("estadista"), _receta("constructor"), _receta("austero"), _receta("intrascendente")]
	for m in bases:
		for tramo in ["recordado", "correcto", "sin_huella"]:
			for ap in [25.0, 45.0, 62.0, 80.0]:
				_tramo(m, tramo)
				_aprobacion(m, ap)
				var r := Desenlaces.resumen(m)
				var id := Desenlaces.elegir(r, datos["leyes"])
				_check(id != "", "todo mandato completo tiene final (%s, %s)" % [tramo, ap])
				if id != "":
					for k in ["tramo_min", "tramo_max"]:
						if L[id].has(k):
							_check(Desenlaces._en_tramo(tramo, String(L[id][k]), k == "tramo_min", cfg), "«%s» no contradice el tramo %s" % [id, tramo])


func _cond_de(lista: Array, id: String) -> Dictionary:
	for f in lista:
		if String(f["id"]) == id:
			return f
	return {}


func _logros() -> void:
	var leyes: Dictionary = datos["leyes"]
	var cat := LogrosCarrera.catalogo(leyes)
	_check(cat.size() >= 25, "al menos 25 logros para rejugar (%d)" % cat.size())
	var del_gobierno := {}
	for l in leyes["logros"]["catalogo"]:
		del_gobierno[String(l["id"])] = true
	var secretos := 0
	var campos := LogrosCarrera.con_coleccion(Desenlaces.resumen(_base("fin_mandato")), 0, 0, 0).keys()
	for l in cat:
		var id := String(l["id"])
		_check(not del_gobierno.has(id), "el logro %s no choca con un logro del gobierno" % id)
		var t := LogrosCarrera.texto(l)
		_check(String(t["nombre"]) != id and String(t["texto"]) != "" and not String(t["texto"]).contains("{"), "el logro %s tiene nombre y texto con sus cifras: %s" % [id, t["texto"]])
		secretos += 1 if bool(l.get("secreto", false)) else 0
		for k in l["requisitos"]:
			var clave := String(k)
			if clave in Desenlaces.ESPECIALES:
				continue
			var campo := clave.substr(0, clave.length() - 4) if (clave.ends_with("_min") or clave.ends_with("_max")) else clave
			_check(campo in campos, "el logro %s pide un campo que el resumen no trae: %s" % [id, clave])
	_check(secretos >= 4, "hay logros secretos (%d)" % secretos)
	# se desbloquean, se guardan y persisten
	Coleccion.prefijo = "user://prueba_finales_logros_"
	DirAccess.remove_absolute(ProjectSettings.globalize_path(Coleccion.ruta()))
	var m := _receta("popular")
	_aprobacion(m, 75.0)  # «Ídolo de multitudes» (70 o más)
	for i in range(int(_req("chile_en_obra", "obras_min")) - 5):
		m.estado.obras_terminadas.append({"id": "o%d" % i, "nombre": "Obra %d" % i})
	var n := Coleccion.registrar_partida(m)
	_check((n["carrera"] as Array).has("idolo"), "con 75 %% se cumple «Ídolo de multitudes» (%s)" % [n["carrera"]])
	_check((n["logros"] as Array).has("idolo"), "«Ídolo de multitudes» es nuevo en la colección")
	_check(not (n["carrera"] as Array).has("chile_en_obra"), "con menos obras de las pedidas no hay «Chile en obra»")
	var c := Coleccion.cargar()
	_check((c["logros"] as Dictionary).has("idolo") and (c["finales"] as Dictionary).has("popular"), "el logro y el final quedan guardados")
	_check(int(c["progreso"]["partidas"]) == 1 and int(c["progreso"]["mandatos"]) == 1, "se cuenta un periodo y un mandato (%s)" % [c["progreso"]])
	_check(int(float(c["progreso"]["mejores"].get("obras", 0))) == m.estado.obras_terminadas.size(), "se guarda la mejor marca de obras para el progreso")
	var n2 := Coleccion.registrar_partida(m)  # la pantalla de fin se abre de nuevo (vuelta de segundo plano): nada se cuenta dos veces
	c = Coleccion.cargar()
	_check((n2["logros"] as Array).is_empty() and int(c["progreso"]["partidas"]) == 1, "volver a abrir el fin no cuenta otra vez (%s)" % [c["progreso"]])
	var filas := LogrosCarrera.filas(leyes, c["logros"], c["progreso"]["mejores"])
	var obra: Dictionary = filas.filter(func(f: Dictionary) -> bool: return f["id"] == "chile_en_obra")[0]
	_check(float(obra["meta"]) == _req("chile_en_obra", "obras_min") and float(obra["progreso"]) == float(m.estado.obras_terminadas.size()), "«Chile en obra» muestra el progreso (%s de %s)" % [obra["progreso"], obra["meta"]])
	var al_filo: Dictionary = filas.filter(func(f: Dictionary) -> bool: return f["id"] == "al_filo")[0]
	_check(String(al_filo["nombre"]) == String(Desenlaces.textos()["secreto"]["nombre"]), "un secreto no logrado no muestra su nombre")
	# secreto y logros de varias partidas
	var m2 := _receta("impopular")
	m2.estado.semilla += 1
	_aprobacion(m2, float(_req("al_filo", "aprobacion_max")) - 2.0)
	var n3 := Coleccion.registrar_partida(m2)
	_check((n3["carrera"] as Array).has("al_filo"), "llegar al final con 28 % da el secreto «Al filo»")
	filas = LogrosCarrera.filas(leyes, Coleccion.cargar()["logros"], {})
	al_filo = filas.filter(func(f: Dictionary) -> bool: return f["id"] == "al_filo")[0]
	_check(String(al_filo["nombre"]) == "Al filo" and bool(al_filo["logrado"]), "un secreto logrado muestra su nombre")
	var m3 := _receta("austero")
	m3.estado.semilla += 2
	var n4 := Coleccion.registrar_partida(m3)
	_check((n4["carrera"] as Array).has("oficio_de_gobernar"), "tres mandatos en distintas partidas dan «Oficio de gobernar» (%s)" % [Coleccion.cargar()["progreso"]])
	for f in ["derrota", "caida", "estadista", "constructor", "transicion"]:
		Coleccion.registrar(f, [])
	var m4 := _receta("derrota")
	m4.estado.semilla += 3
	var n5 := Coleccion.registrar_partida(m4)
	_check((n5["carrera"] as Array).has("coleccionista"), "con 5 finales distintos se logra «Coleccionista de finales»")
	_check(int(Coleccion.cargar()["progreso"]["mandatos"]) == 3 and int(Coleccion.cargar()["progreso"]["partidas"]) == 4, "una derrota suma un periodo pero no un mandato (%s)" % [Coleccion.cargar()["progreso"]])
	# trucos: no suma nada
	var m5 := _receta("buen_gobierno")
	m5.estado.semilla += 4
	m5.estado.extra["trucos"] = {"usos": 1}
	var antes: Dictionary = Coleccion.cargar()
	var n6 := Coleccion.registrar_partida(m5)
	_check((n6["carrera"] as Array).is_empty() and (n6["finales"] as Array).is_empty() and Coleccion.cargar()["progreso"] == antes["progreso"], "una partida con trucos no suma")
	# un archivo viejo (sin progreso) se lee igual y se conserva
	var f := FileAccess.open(Coleccion.ruta(), FileAccess.WRITE)
	f.store_string(JSON.stringify({"finales": {"estadista": "2026-12-08"}, "logros": {"primera_obra": "2026-12-08"}}))
	f.close()
	c = Coleccion.cargar()
	_check((c["finales"] as Dictionary).has("estadista") and int(c["progreso"]["partidas"]) == 0 and (c["progreso"]["mejores"] as Dictionary).is_empty(), "la colección vieja se lee con progreso en cero")
	Coleccion.registrar_partida(_receta("popular"))
	c = Coleccion.cargar()
	_check((c["finales"] as Dictionary).has("estadista") and (c["logros"] as Dictionary).has("primera_obra") and int(c["progreso"]["partidas"]) == 1, "registrar sobre la colección vieja conserva lo anterior")
	var g := GaleriaFinales.filas(leyes, c)
	_check(int(g["n_finales"]) == 2 and (g["carrera"] as Array).size() == cat.size(), "la galería cuenta los finales nuevos y lista los logros para rejugar")
	_check(String(g["finales"][g["finales"].size() - 1]["titulo"]) == "???" and String(g["finales"][g["finales"].size() - 1]["texto"]) != "", "un final no alcanzado muestra «???» y su pista")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(Coleccion.ruta()))


func _req(id: String, clave: String) -> float:
	for l in LogrosCarrera.catalogo(datos["leyes"]):
		if String(l["id"]) == id:
			return float(l["requisitos"][clave])
	return 0.0


func _huella() -> void:
	var h := Datos.huella(datos)
	var d2 := datos.duplicate()
	d2["leyes"] = (datos["leyes"] as Dictionary).duplicate(true)
	d2["leyes"]["desenlaces"]["lista"][0]["margen_voto_max"] = 99.0
	d2["leyes"]["logros_carrera"]["catalogo"].pop_back()
	_check(Datos.huella(d2) == h, "las cifras de finales y logros para rejugar no cambian la huella de los datos")


func _pantalla() -> void:
	Coleccion.prefijo = "user://prueba_finales_logros_pf_"
	DirAccess.remove_absolute(ProjectSettings.globalize_path(Coleccion.ruta()))
	for horizontal in [false, true]:
		Disposicion.escritorio = horizontal
		root.size = Vector2i(1280, 720) if horizontal else Vector2i(390, 844)
		var m := _receta("estadista")
		_aprobacion(m, 75.0)
		var pf := PantallaFin.new()
		pf.motor = m
		pf.datos = datos
		root.add_child(pf)
		for _i in range(3):
			await process_frame
		var textos: Array[String] = []
		for l in pf.find_children("*", "Label", true, false):
			textos.append((l as Label).text)
		var fin := m.mandato.epilogo()
		_check(textos.has(String(fin["titulo"])), "la pantalla de fin muestra el título del final")
		_check(textos.has(String(fin["parrafos"][0])) and textos.has(String(fin["parrafos"][1])), "la pantalla muestra la apertura y el epílogo")
		_check(textos.has("Qué fue de ellos") and pf.find_children("Destino_*", "", true, false).size() == (fin["destinos"] as Array).size(), "la pantalla muestra los destinos con su cara")
		_check(textos.has("Logros de esta partida"), "la pantalla resume los logros de la partida")
		_check(textos.any(func(t: String) -> bool: return t.begins_with("Nuevo · ") and t.contains("Ídolo de multitudes")) or textos.has("Ídolo de multitudes"), "el logro cumplido aparece en el resumen")
		var nota := pf.find_children("*", "Label", true, false).filter(func(l: Label) -> bool: return l.text == "Personajes ficticios.")
		_check(not nota.is_empty() and (nota[0] as Label).has_meta("nota_legal"), "el aviso de personajes ficticios va como nota al pie")
		pf.queue_free()
		await process_frame
	Disposicion.escritorio = false
	DirAccess.remove_absolute(ProjectSettings.globalize_path(Coleccion.ruta()))


func _correr() -> void:
	datos = Datos.cargar_todo()
	for id in Desenlaces.emergencias(AyudaV2.gobierno(datos, 3)):
		_emerg.append(String(id))
	_check(not _emerg.is_empty(), "hay eventos que cuentan como emergencia")
	Tutorial.ruta = "user://preferencias_finales_logros.json"
	_finales()
	_logros()
	_huella()
	await _pantalla()
	DirAccess.remove_absolute(ProjectSettings.globalize_path(Tutorial.ruta))
	print("test_finales_logros: ", "OK" if _fallos == 0 else "FALLO (%d)" % _fallos)
	quit(1 if _fallos > 0 else 0)
