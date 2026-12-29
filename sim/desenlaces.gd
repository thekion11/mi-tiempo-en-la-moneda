class_name Desenlaces
extends RefCounted
## Finales del periodo según tu legado (dueño, 14-dic-2026: «Logros y finales: más finales distintos según tu legado, y logros para
## rejugar»). Al cerrar un periodo (mandato completo, caída por crisis o derrota electoral) arma un resumen con varios ejes: tramo de
## legado, aprobación final, caja y crecimiento, promesas cumplidas, leyes aprobadas y rechazadas del periodo, obras, empresas creadas,
## emergencias, escándalos, rupturas de la coalición, renuncias y portazos del equipo (arcos de traición), la región que más te quiso, el
## margen de una derrota y los mandatos seguidos. El final es el primero de leyes.json › desenlaces › lista cuyas condiciones se cumplen
## (campo_min, campo_max, motivo, carta_ejecutada, tramo_min, tramo_max). El tramo mínimo y máximo evitan que el final contradiga el tramo
## de legado que la pantalla de fin muestra al lado. El relato (párrafos y destinos de los personajes) lo arma RelatoDesenlace.
## Repaso del 29-dic-2026 (G-G1 y G-G2): los finales `secundario` (la reelección) no compiten por el final: son una línea del epílogo
## aparte; y si el periodo no tuvo campaña (segundo mandato seguido, gobierno de época o escenario que parte gobernando, modo
## historia), no se podía prometer: los finales que juzgan promesas no corren y el legado de promesas no se exige (`hubo_campana`).
## Solo lectura y determinista: no toca el estado ni usa el RNG del motor. Textos en data/desenlaces.json (fuera de la huella).

const RUTA_TEXTOS := "res://data/desenlaces.json"
const ESPECIALES := ["id", "motivo", "carta_ejecutada", "tramo_min", "tramo_max", "secundario"]

static var _textos: Dictionary = {}


static func textos() -> Dictionary:
	## Textos de data/desenlaces.json ({} si falta): finales, hechos, personas, legado, destinos y logros.
	if _textos.is_empty() and FileAccess.file_exists(RUTA_TEXTOS):
		var d: Variant = JSON.parse_string(FileAccess.get_file_as_string(RUTA_TEXTOS))
		if d is Dictionary:
			_textos = d
	return _textos


static func activo(leyes: Dictionary) -> bool:
	## ¿Hay catálogo de finales nuevo (leyes.json › desenlaces y sus textos)? Sin él, MotorMandato usa la lista clásica de finales.
	return leyes.has("desenlaces") and textos().has("finales")


static func catalogo(leyes: Dictionary) -> Array[Dictionary]:
	## Finales en el orden de evaluación, con su título y pista: [{id, motivo, titulo, pista}] (para la galería de la colección).
	var res: Array[Dictionary] = []
	var tx: Dictionary = textos().get("finales", {})
	for f in leyes.get("desenlaces", {}).get("lista", []):
		var t: Dictionary = tx.get(String(f["id"]), {})
		res.append({"id": String(f["id"]), "motivo": String(f["motivo"]), "titulo": String(t.get("titulo", f["id"])), "pista": String(t.get("pista", ""))})
	return res


static func desde_periodo(reg: Array) -> int:
	## Índice del registro de acciones donde empieza el periodo en curso (después del último «periodo_nuevo»; 0 si no hay).
	for i in range(reg.size() - 1, -1, -1):
		if String(reg[i]["tipo"]) == "periodo_nuevo":
			return i + 1
	return 0


static func leyes_del_periodo(m: MotorTurno) -> Array[String]:
	## Cartas aprobadas como ley en el gobierno del periodo en curso, sin repetir, en el orden en que se aprobaron.
	var res: Array[String] = []
	var reg := m.estado.registro_acciones
	for i in range(desde_periodo(reg), reg.size()):
		var a: Dictionary = reg[i]
		if String(a["tipo"]) == "votacion" and bool(a["detalle"].get("aprobada", false)):
			var c := String(a["detalle"].get("carta", ""))
			if m._cartas_por_id.has(c) and not res.has(c):
				res.append(c)
	return res


static func emergencias(m: MotorTurno) -> Dictionary:
	## Eventos que cuentan como emergencia (leyes.json › desenlaces › emergencias): los de las familias listadas, los de id con uno de los
	## prefijos y los que traen cuenta regresiva (`plazo`, §DT-3). {id: true}.
	var cfg: Dictionary = m.catalogo_leyes["desenlaces"].get("emergencias", {})
	var res := {}
	for ev in m.catalogo_eventos:
		var id := String(ev["id"])
		var si: bool = ev.has("plazo") or (cfg.get("familias", []) as Array).has(String(ev.get("familia", "")))
		for p in cfg.get("prefijos", []):
			si = si or id.begins_with(String(p))
		if si:
			res[id] = true
	return res


static func resumen(m: MotorTurno) -> Dictionary:
	## Ejes del periodo recién cerrado (o en curso), con números y nombres para el relato. Campos numéricos: aprobacion, fiscal, ahorro (caja más FEES), cohesion,
	## capital, crecimiento (valor menos media), legado, promesas, promesas_cumplidas, leyes, rechazos, rechazo_frac, obras, lineas_metro,
	## empresas, escandalos, escandalos_ano, crisis, crisis_ano (emergencias), rupturas, renuncias, traiciones, region_alta, region_baja,
	## region_dif, margen_voto, voto, semanas, mandatos, caidas_previas, puntaje, puntaje_carrera, hubo_campana y puede_postular (0 o 1). Textos: motivo, tramo, tramo_nombre, dificultad, region, region_fria, nivel_carrera.
	var e := m.estado
	var reg := e.registro_acciones
	var emerg := emergencias(m)
	var r := {"escandalos": 0, "crisis": 0, "rupturas": 0, "renuncias": 0, "rechazos": 0}
	for i in range(desde_periodo(reg), reg.size()):
		var a: Dictionary = reg[i]
		var d: Dictionary = a["detalle"]
		match String(a["tipo"]):
			"votacion":
				r["rechazos"] += 0 if bool(d.get("aprobada", false)) else 1
			"escandalo_ministro", "adp_escandalo":
				r["escandalos"] += 1
			"empresa":
				r["escandalos"] += 1 if String(d.get("accion", "")) == "escandalo" else 0
			"coalicion_ruptura":
				r["rupturas"] += 1
			"renuncia":
				r["renuncias"] += 1
			"evento":
				r["crisis"] += 1 if emerg.has(String(d.get("id", ""))) else 0
	var leyes := leyes_del_periodo(m)
	r["leyes"] = leyes.size()
	r["leyes_ids"] = leyes
	var motivo := e.etapa
	r["motivo"] = motivo
	r["aprobacion"] = e.ind("aprobacion")
	r["fiscal"] = e.ind("fiscal")
	r["ahorro"] = r["fiscal"] + float((e.extra.get("fees", {}) as Dictionary).get("monto", float(m.catalogo_leyes.get("fondo_estabilizacion", {}).get("inicial", 0.0)))) - float(e.extra.get("fees_heredado", 0.0))  # caja más el FEES, sin lo que dejó un gobierno anterior (logros de ahorro; la regla de ahorro traspasa la caja sobre 28 al fondo)
	r["cohesion"] = e.ind("cohesion")
	r["capital"] = e.ind("capital")
	var vals: Dictionary = e.economia.get("valores", {})  # se lee sin completar el estado económico (MotorEconomia.valor lo crearía)
	r["crecimiento"] = float(vals.get("crecimiento", m.economia.media("crecimiento"))) - m.economia.media("crecimiento")
	var total := e.promesas_campana.size()
	r["promesas"] = total
	r["modo_historia"] = ModoHistoria.id_de(e) != ""  # sin campaña no hubo promesas: los finales que dependen de cuántas hiciste no corren
	r["hubo_campana"] = 1 if hubo_campana(m) else 0
	r["epoca"] = FinEpoca.de_epoca(m)  # repaso 2 (G-G2): un gobierno de época tampoco tuvo campaña ni promesas
	r["epoca_antigua"] = FinEpoca.antigua(m)  # G-G3: antes de 1990, sin personajes ni obras del Chile de hoy en el relato
	r["puede_postular"] = 1 if motivo == "fin_mandato" and m.mod.reeleccion.podra_postular() else 0  # G-G1: lo mismo que ofrece la pantalla de fin
	r["promesas_cumplidas"] = total - e.promesas_pendientes().size()
	r["legado"] = m.mandato.fraccion_legado()
	r["obras"] = m.mandato.obras_periodo()  # solo las del periodo (revisión 16-dic, C3)
	r["lineas_metro"] = LineasLibres.son_de_metro(e)
	r["empresas"] = m.mod.empresas.prop.n_creadas()
	_traiciones(m, r)
	_regiones(m, r)
	r["semanas"] = e.turno_actual
	var anios := maxf(1.0, float(e.turno_actual)) / float(m.catalogo_leyes["desenlaces"]["semanas_por_anio"])  # ritmos por año de gobierno
	r["escandalos_ano"] = float(r["escandalos"]) / anios
	r["crisis_ano"] = float(r["crisis"]) / anios
	r["rechazo_frac"] = float(r["rechazos"]) / maxf(1.0, float(r["leyes"]) + float(r["rechazos"]))
	r["mandatos"] = int(e.extra.get("mandatos_seguidos", 1))
	r["dificultad"] = String(e.partido.get("dificultad", m.catalogo_leyes["dificultad"]["defecto"]))
	var umbral := float(e.ultima_eleccion.get("umbral", float(m.catalogo_leyes["hemiciclo"]["umbral_victoria_presidencial"]) + float(m.mandato.nivel()["umbral_delta"])))
	r["voto"] = float(e.resultado_final.get("voto_final", 0.0))
	r["margen_voto"] = maxf(0.0, umbral - float(r["voto"])) if motivo == "derrota_electoral" else 0.0
	r["primarias"] = 1 if bool(e.resultado_final.get("primarias", false)) else 0  # §R13: perdiste las primarias internas de tu partido
	r["retador"] = String(e.ultima_eleccion.get("retador", "")) if int(r["primarias"]) == 1 else ""
	var caidas := 0
	for c in e.carrera:
		caidas += 1 if String(c.get("resultado", "")) in ["crisis", "derrota_electoral"] else 0
	r["caidas_previas"] = caidas
	var puntaje := int(e.resultado_final.get("puntaje", m.mandato.calcular_puntaje())) if motivo != "derrota_electoral" else 0
	r["puntaje"] = puntaje
	var cfg: Dictionary = m.catalogo_leyes["legado_carrera"]
	var t := LegadoCarrera.tramo({"resultado": motivo, "puntaje": puntaje}, cfg)
	r["tramo"] = String(t.get("id", ""))
	r["tramo_nombre"] = String(t.get("nombre", ""))
	var carrera: Array = e.carrera.duplicate()
	if motivo in ["fin_mandato", "crisis"]:
		carrera.append({"ciclo": e.ciclo, "resultado": motivo, "puntaje": puntaje})
	var lc := LegadoCarrera.resumen(carrera, cfg)
	r["puntaje_carrera"] = int(lc["puntaje_total"])
	r["nivel_carrera"] = String(lc["nivel"])
	r["cartas_ejecutadas"] = e.cartas_ejecutadas
	return r


static func hubo_campana(m: MotorTurno) -> bool:
	## ¿El periodo en curso pasó por una campaña, la única etapa donde se hacen promesas (MotorCartas)? No en el modo historia, en el segundo
	## mandato seguido («Seguir gobernando»: la última entrada «continuar» trae «segundo») ni en el primer periodo de un escenario que
	## parte en el gobierno (InicioEscenario: gobiernos de época y escenarios). Lee el estado sin tocarlo.
	var e := m.estado
	if ModoHistoria.id_de(e) != "":
		return false
	for i in range(e.entradas.size() - 1, -1, -1):
		if String(e.entradas[i].get("tipo", "")) == "continuar":
			return not bool(e.entradas[i].get("segundo", false))
	return not InicioEscenario.es_gobierno(e.partido.get("escenario"))


static func _traiciones(m: MotorTurno, r: Dictionary) -> void:
	## Portazos de tu equipo (ministros y asesores) en este gobierno: arcos de traición abiertos (ArcosPersonajes); también las renuncias por
	## arco. Guarda a quien te dio la espalda (de tu equipo si lo hubo) para el relato.
	var viv: Dictionary = m.estado.extra.get("personajes_arcos", {}).get("vividos", {}).get(str(m.estado.ciclo), {})
	var quitados := FinEpoca.fuera_del_elenco(m)  # repaso 2 (G-G3): quien aún no existía en la época no da el portazo
	var antigua := FinEpoca.antigua(m)  # antes de 1990 solo cuenta tu equipo: el elenco ampliado es el de hoy
	var n := 0
	var primero := ""
	var ids: Array = viv.keys()
	ids.sort()
	var fuera := ""
	for id in ids:
		var arcos: Array = viv[id]
		var equipo := String(FichasPersonajes.base(m, String(id)).get("tipo", "")) in ["ministro", "asesor"]
		if quitados.has(String(id)) or (antigua and not equipo):
			continue
		if arcos.has("traicion"):
			n += 1 if equipo else 0
			primero = String(id) if primero == "" and equipo else primero
			fuera = String(id) if fuera == "" else fuera
		if arcos.has("renuncia"):
			r["renuncias"] = int(r["renuncias"]) + 1
	r["traiciones"] = n
	r["traicion_id"] = primero if primero != "" else fuera  # quien te dio la espalda: alguien de tu equipo si lo hubo; si no, del elenco


static func _regiones(m: MotorTurno, r: Dictionary) -> void:
	## La región que más te quiso y la que menos, con su aprobación al cierre (vacío si la partida no tiene regiones).
	var ap: Dictionary = m.estado.aprobacion_regional
	var alta := ""
	var baja := ""
	for reg in m.regiones.catalogo:
		var id := String(reg["id"])
		if not ap.has(id):
			continue
		if alta == "" or float(ap[id]) > float(ap[alta]):
			alta = id
		if baja == "" or float(ap[id]) < float(ap[baja]):
			baja = id
	r["region_alta"] = float(ap.get(alta, 0.0))
	r["region_baja"] = float(ap.get(baja, 0.0))
	r["region_dif"] = float(r["region_alta"]) - float(r["aprobacion"]) if alta != "" else 0.0
	r["region"] = _nombre_region(m, alta)
	r["region_fria"] = _nombre_region(m, baja)


static func _nombre_region(m: MotorTurno, id: String) -> String:
	for reg in m.regiones.catalogo:
		if String(reg["id"]) == id:
			return String(reg.get("nombre", id))
	return ""


static func cumple(cond: Dictionary, r: Dictionary, cfg_legado: Dictionary) -> bool:
	## ¿El resumen `r` cumple todas las condiciones? campo_min y campo_max sobre números; motivo y otros textos por igualdad; carta_ejecutada;
	## tramo_min y tramo_max sobre el orden de legado_carrera › tramos. Un campo que el resumen no trae no se cumple.
	for k in cond:
		var clave := String(k)
		var v: Variant = cond[k]
		match clave:
			"id", "secundario":
				pass
			"carta_ejecutada":
				if not (r.get("cartas_ejecutadas", {}) as Dictionary).has(String(v)):
					return false
			"tramo_min", "tramo_max":
				if not _en_tramo(String(r.get("tramo", "")), String(v), clave == "tramo_min", cfg_legado):
					return false
			_:
				if clave.ends_with("_min") or clave.ends_with("_max"):
					var campo := clave.substr(0, clave.length() - 4)
					if not (r.get(campo) is float or r.get(campo) is int):
						return false
					var x := float(r[campo])
					if (clave.ends_with("_min") and x < float(v)) or (clave.ends_with("_max") and x > float(v)):
						return false
				elif String(r.get(clave, "")) != String(v):
					return false
	return true


static func _en_tramo(tramo: String, limite: String, es_min: bool, cfg: Dictionary) -> bool:
	## Tramos de mayor a menor puntaje: «mínimo» = ese o uno mejor; «máximo» = ese o uno peor. Sin tramo de gobierno (caído, derrota) no cumple.
	var orden: Array = cfg["tramos"].map(func(t: Dictionary) -> String: return String(t["id"]))
	var i := orden.find(tramo)
	var j := orden.find(limite)
	if i < 0 or j < 0:
		return false
	return i <= j if es_min else i >= j


static func elegir(r: Dictionary, leyes: Dictionary) -> String:
	## Final de leyes.json › desenlaces › lista que el resumen cumple ("" si ninguno: no debería pasar). Derrota y caída: el primero de
	## la lista. Fin de mandato (§R13): uno de `prioridad` si se cumple; si no, el más destacado (_destaca); empate, el primero. Los
	## `secundario` (la reelección) no compiten: los da `secundario()`. Sin campaña en el periodo (modo historia, gobierno de época,
	## segundo mandato seguido) no se pudo prometer: se saltan los finales con `promesas_max` y no se exige `legado_min` (se juzga por
	## los demás ejes; repaso 29-dic, G-G2). En un gobierno de época también rigen desenlaces › epoca_condiciones (sin sumar al bono de _destaca).
	var cfg: Dictionary = leyes["desenlaces"]
	var sin_promesas := bool(r.get("modo_historia", false)) or bool(r.get("epoca", false)) or not bool(r.get("hubo_campana", 1))
	var mejor := ""
	var mejor_v := -INF
	for f in cfg["lista"]:
		if bool(f.get("secundario", false)) or (sin_promesas and f.has("promesas_max")):
			continue
		var cond: Dictionary = f
		if sin_promesas and f.has("legado_min"):
			cond = f.duplicate()
			cond.erase("legado_min")
		if String(f["motivo"]) != String(r["motivo"]) or not cumple(cond, r, leyes["legado_carrera"]):
			continue
		if bool(r.get("epoca", false)) and not cumple(cfg.get("epoca_condiciones", {}).get(String(f["id"]), {}), r, leyes["legado_carrera"]):
			continue  # repaso del 29-dic: en las épocas, condiciones extra (techo de aprobación y largo mínimo de «sobreviviente»)
		if String(r["motivo"]) != "fin_mandato" or (cfg.get("prioridad", []) as Array).has(String(f["id"])):
			return String(f["id"])
		var v := _destaca(cond, r, cfg.get("escalas", {}), float(cfg.get("bono_condicion", 0.0)))
		if v > mejor_v:
			mejor_v = v
			mejor = String(f["id"])
	return mejor


static func secundario(r: Dictionary, leyes: Dictionary) -> String:
	## Línea secundaria del epílogo (repaso 29-dic, G-G1): el primer final `secundario` de la lista que el resumen cumple, o "". La
	## reelección no tapa el final del gobierno: se cuenta aparte, y solo si de verdad puedes ir a ella (`puede_postular`).
	for f in leyes["desenlaces"]["lista"]:
		if bool(f.get("secundario", false)) and String(f["motivo"]) == String(r["motivo"]) and cumple(f, r, leyes["legado_carrera"]):
			return String(f["id"])
	return ""


static func _destaca(f: Dictionary, r: Dictionary, escalas: Dictionary, bono: float) -> float:
	## Cuánto sobresale el gobierno en el rasgo del final: lo que pasa su primera condición numérica (campo_min o campo_max) dividido
	## por la escala del campo, más `bono` (desenlaces › bono_condicion) por cada condición adicional (los finales más exigentes ganan el empate). Sin condición numérica:
	## −1 (el final genérico solo gana si no hay otro).
	var extra := bono * float(f.size() - 3)  # id, motivo y la primera condición no suman
	for k in f:
		var clave := String(k)
		if not (clave.ends_with("_min") or clave.ends_with("_max")) or clave.begins_with("tramo_"):
			continue
		var campo := clave.substr(0, clave.length() - 4)
		var umbral := float(f[k])
		var esc := float(escalas.get(campo, maxf(absf(umbral), 1.0)))
		var margen := float(r[campo]) - umbral if clave.ends_with("_min") else umbral - float(r[campo])
		return margen / esc + extra
	return -1.0


static func calcular(m: MotorTurno) -> Dictionary:
	## Final del periodo con su relato: {id, titulo, texto (primer párrafo), parrafos, destinos: [{id, nombre, cargo, texto}], tramo, resumen,
	## reeleccion: {id, titulo, texto} o {}}. La reelección va también como párrafo del relato, antes del legado.
	var r := resumen(m)
	var id := elegir(r, m.catalogo_leyes)
	if id == "":
		return {"id": "", "titulo": "Fin de partida", "texto": "", "parrafos": [], "destinos": [], "tramo": String(r["tramo"]), "resumen": r, "reeleccion": {}}
	r["reeleccion"] = secundario(r, m.catalogo_leyes)
	var parrafos := RelatoDesenlace.parrafos(m, id, r)
	var sec := {}
	if String(r["reeleccion"]) != "":
		var ts: Dictionary = textos()["finales"].get(String(r["reeleccion"]), {})
		sec = {"id": String(r["reeleccion"]), "titulo": String(ts.get("titulo", r["reeleccion"])), "texto": RelatoDesenlace.linea_reeleccion(m, r)}
	return {"id": id, "titulo": String(textos()["finales"].get(id, {}).get("titulo", id)), "texto": parrafos[0] if not parrafos.is_empty() else "",
		"parrafos": parrafos, "destinos": RelatoDesenlace.destinos(m, r), "tramo": String(r["tramo"]), "resumen": r, "reeleccion": sec}
