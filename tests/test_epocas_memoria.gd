extends SceneTree
## Revisión del bloque 2 de épocas (22-dic-2026, docs/EPOCAS.md): (B1) en la partida corta los hechos del gobierno se comprimen a sus 52
## semanas y ocurren todos, con replay e instantánea iguales; (B2) los avisos de memoria (hechos sensibles) no alimentan el titular de las
## redes, la carta por hecho, la cadena nacional, la prensa ni el noticiero (semana del «Estallido social» del gobierno de 2018); (R1) las
## palabras del id de un evento «esc_» no disparan mecánicas; (R3) el índice de eventos se invalida al cambiar el catálogo; reglas nuevas
## de los validadores; (7) los hechos recientes o sin resultado verificado quedan fuera; (4) los 79 escenarios de época pasan el validador
## de Python (tools/validar_escenarios.py).

const GOB_1990 := "gob_aylwin_1990"
const GOB_2018 := "gob_presidencia_2018"
const EPOCA := "transicion_1990_hoy"
const RETTIG := "esc_ev_1990_rettig"
const ESTALLIDO := "esc_ev_2019_estallido"

var fallos := 0


func _check(cond: bool, msg: String) -> void:
	if not cond:
		fallos += 1
		print("FALLO: ", msg)


func _partido(datos: Dictionary, esc: Variant, corta := false) -> Dictionary:
	var respuestas: Array[Dictionary] = []
	for p in datos["ideologia"]["preguntas"]:
		respuestas.append(p["opciones"][1])
	var partido := GeneradorPartido.construir_partido("Partido Prueba", "PRU", "metropolitana", respuestas, datos["ideologia"])
	partido["previa"] = true
	partido["semana_partido"] = true
	if corta:
		partido["duracion"] = "corta"
	if esc != null:
		partido["escenario"] = esc
	return partido


func _foto(m: MotorTurno) -> String:
	return JSON.stringify(JSON.parse_string(JSON.stringify(Instantanea.leer(Instantanea.tomar(m, "h", "s"))["estado"])), "", true)


func _dias_esc(m: MotorTurno) -> Dictionary:
	var out := {}
	for ev in m.catalogo_eventos:
		if String(ev["id"]).begins_with(EscenarioEventos.PREFIJO) and String(ev.get("tipo", "")) == "programado":  # sin las ramas «cadena» (ronda 2)
			out[String(ev["id"])] = int(ev["dia_objetivo"])
	return out


func _corta(datos: Dictionary) -> void:
	## B1: partida corta con el gobierno de 1990.
	var esc := Epoca.a_escenario(datos, Epoca.cargar(EPOCA), GOB_1990)
	var m := Partida.crear(datos, 33, _partido(datos, esc, true))
	var e := m.estado
	_check(m.mandato.es_corta() and m.mandato.turnos_mandato() == int(datos["leyes"]["partida_corta"]["semanas_gobierno"]), "la partida es corta")
	var dias := _dias_esc(m)
	var corta := m.mandato.turnos_mandato() * e.dias_por_turno
	var dur := EscenarioCalendario.dias_mandato(esc, datos["leyes"])  # R2: el mandato del gobierno (calendario.fin_mandato)
	var programados := (esc["eventos"] as Array).filter(func(ev: Dictionary) -> bool: return String(ev.get("tipo", "programado")) == "programado")
	_check(dias.size() == programados.size(), "todos los hechos están en el catálogo")
	var orden_ok := true
	var previo := 0
	for ev in programados:  # el escenario trae los hechos en orden de día (EpocaEventos): comprimidos siguen en orden
		var d := int(dias[String(ev["id"])])
		_check(d >= 1 and d <= corta and d == 1 + (int(ev["dia_objetivo"]) - 1) * (corta - 1) / (dur - 1), "%s: día %d comprimido a %d" % [ev["id"], int(ev["dia_objetivo"]), d])
		if String(ev["id"]).begins_with(EpocaPropias.PREFIJO_EVENTO):
			continue  # los genéricos de la época (esc_g_) van repartidos al final de la lista, no en orden de día
		orden_ok = orden_ok and d >= previo
		previo = d
	_check(orden_ok, "los días comprimidos conservan el orden")
	_check(int(dias[RETTIG]) == 12, "la Comisión Rettig (día 46 del mandato completo, R2) cae el día 12 en la partida corta: %d" % int(dias[RETTIG]))
	_check(int(_evento(esc, RETTIG)["dia_objetivo"]) == 46 and int(e.partido["escenario"]["eventos"][0]["dia_objetivo"]) == int(esc["eventos"][0]["dia_objetivo"]), "el escenario del partido (el del guardado) no cambia")
	m.elegir_gabinete(e.gabinete.duplicate())
	for _s in range(60):
		if not MotorTurno.ETAPAS_JUEGO.has(e.etapa):
			break
		e.indicadores["aprobacion"] = 60.0  # sin jugar cartas, el gobierno caería por crisis antes de su última semana
		m.terminar_turno()
	var faltan := dias.keys().filter(func(id: String) -> bool: return not e.eventos_ocurridos.has(id))
	_check(faltan.is_empty(), "en la partida corta ocurren todos los hechos del gobierno (faltan %s)" % str(faltan))
	_check(not MotorTurno.ETAPAS_JUEGO.has(e.etapa), "la partida corta terminó (%s)" % e.etapa)
	var j := Partida.crear(datos, 34, _partido(datos, esc, true))  # sin tocar la aprobación (eso no está en el guardado): unas semanas
	j.elegir_gabinete(j.estado.gabinete.duplicate())
	var rng := RandomNumberGenerator.new()
	rng.seed = 34
	for _s in range(14):
		if not MotorTurno.ETAPAS_JUEGO.has(j.estado.etapa):
			break
		Bots.jugar_turno(j, "codicioso", rng)
		j.terminar_turno()
	_check(j.estado.eventos_ocurridos.has(RETTIG), "la Comisión Rettig ocurre en la semana 2 de la partida corta")
	var gj: Dictionary = JSON.parse_string(JSON.stringify(j.estado.exportar_guardado("h")))
	var r := Partida.reproducir(datos, gj)
	_check(r != null and _foto(r) == _foto(j) and _dias_esc(r) == dias, "el guardado de la partida corta se reproduce igual, con los mismos días")
	var rest := Instantanea.restaurar(datos, int(e.semilla), Instantanea.leer(Instantanea.tomar(m, "h", "s")))
	_check(rest != null and _foto(rest) == _foto(m) and _dias_esc(rest) == dias, "la instantánea de la partida corta restaura los mismos días")
	var completa := Partida.crear(datos, 33, _partido(datos, esc))
	_check(int(_dias_esc(completa)[RETTIG]) == 46, "la partida completa no comprime (día 46, R2)")


func _evento(esc: Dictionary, id: String) -> Dictionary:
	for ev in esc.get("eventos", []):
		if String(ev["id"]) == id:
			return ev
	return {}


func _estallido(datos: Dictionary) -> void:
	## B2: la semana del «Estallido social» en el gobierno de 2018.
	var esc := Epoca.a_escenario(datos, Epoca.cargar(EPOCA), GOB_2018)
	var ev_esc := _evento(esc, ESTALLIDO)
	_check(bool(ev_esc.get("memoria", false)) and not ev_esc.has("opciones"), "el estallido llega como aviso de memoria sin opciones")
	var m := Partida.crear(datos, 41, _partido(datos, esc))
	var e := m.estado
	var cat: Dictionary = {}
	for ev in m.catalogo_eventos:
		if String(ev["id"]) == ESTALLIDO:
			cat = ev
	_check(bool(cat.get("memoria", false)), "el catálogo del motor conserva «memoria»")
	m.elegir_gabinete(e.gabinete.duplicate())
	var semana: Array[Dictionary] = []
	for _s in range(120):
		if e.eventos_ocurridos.has(ESTALLIDO) or not MotorTurno.ETAPAS_JUEGO.has(e.etapa):
			break
		e.indicadores["aprobacion"] = 60.0  # sin jugar cartas, el gobierno caería por crisis antes de octubre de 2019
		semana = m.terminar_turno()
	_check(e.eventos_ocurridos.has(ESTALLIDO), "el estallido ocurrió (semana %d)" % e.turno_actual)
	var visto: Dictionary = {}
	for ev in semana:
		if String(ev["id"]) == ESTALLIDO:
			visto = ev
	var titulo := String(cat.get("titulo", "?"))
	_check(bool(visto.get("memoria", false)) and not visto.has("opciones") and (visto.get("efectos", []) as Array).is_empty() and String(visto.get("historia", "")) != "", "en la semana se ve como aviso con lo que pasó, sin efectos: %s" % str(visto))
	_check(String(e.redes.get("foto", {}).get("titular", "")) != titulo, "las redes no hacen del estallido el titular de la semana")
	var sin_memoria := visto.duplicate()
	sin_memoria.erase("memoria")
	sin_memoria["menor"] = false
	m.redes.foto([sin_memoria])
	_check(String(e.redes.get("foto", {}).get("titular", "")) == titulo, "sin la marca, el mismo aviso sería el titular de las redes (la marca es lo que lo excluye)")
	m.redes.foto(semana)
	_check(not e.registro_acciones.any(func(a: Dictionary) -> bool: return String(a["tipo"]) == "carta_por_hecho" and String(a["detalle"].get("evento", "")) == ESTALLIDO), "el estallido no trae una carta al mazo")
	_check(m.mazo.por_hecho(cat) == "", "por_hecho no responde un aviso de memoria")
	_check(not semana.any(func(ev: Dictionary) -> bool: return ev.has("cadena") and String(ev["cadena"].get("ref", "")) == titulo), "la cadena nacional no se ofrece por el estallido")
	_check(not Noticiero.titulares_de(semana).has(Idioma.t(titulo)) and not Noticiero.cinta_de(semana).has(titulo), "el noticiero no lo pone en «última hora» ni en la cinta")
	var hechos := HechosPrensa.leer(m, 0, {})
	_check(not hechos.any(func(h: Dictionary) -> bool: return String(h["ref"]) == titulo), "la prensa no lo comenta")


func _ids_escenario(datos: Dictionary) -> void:
	## R1: las palabras del id de un evento de escenario no disparan mecánicas; las del juego siguen igual.
	var m := Partida.crear(datos, 7, _partido(datos, null))
	var cfg: Dictionary = m.catalogo_leyes["hechos_cartas"]
	var aux := MazoAuxiliar.new()
	_check(not aux._cats_hecho(cfg, "evt_estallido_x").is_empty(), "un evento del juego con «estallido» trae categorías de cartas")
	_check(aux._cats_hecho(cfg, "esc_estallido_x").is_empty() and aux._cats_hecho(cfg, "esc_terremoto_incendio").is_empty(), "un evento de escenario no (aunque su id lo diga)")
	m.estado.etapa = "gobierno"
	var c := m.mod.cadena
	if c.activo():
		_check(c.eventos_semana([{"id": "esc_terremoto_1960", "titulo": "Terremoto"}]).is_empty(), "el id «esc_terremoto…» no ofrece la cadena por crisis")
		_check(not c.eventos_semana([{"id": "evt_nat_terremoto_x", "titulo": "Terremoto"}]).is_empty(), "un evento del juego con «terremoto» sí la ofrece")


func _indice(datos: Dictionary) -> void:
	## R3: invalidación explícita del índice al cargar el catálogo (un cambio que _al_dia no ve: mismo largo y mismas puntas).
	var m := Partida.crear(datos, 9, _partido(datos, null))
	m.eventos._indice()
	_check(m.eventos._n_catalogo == m.catalogo_eventos.size(), "el índice está armado")
	var otro: Array = m.catalogo_eventos.duplicate()
	var medio := otro.size() / 2
	var nuevo: Dictionary = (otro[medio] as Dictionary).duplicate()
	nuevo["id"] = "esc_prueba_medio"
	otro[medio] = nuevo
	m.eventos.cargar_catalogo(otro)
	_check(m.eventos._n_catalogo == -1, "cargar el catálogo invalida el índice")
	m.eventos._indice()
	_check(m.eventos._por_id.has("esc_prueba_medio"), "y el índice nuevo trae el evento cambiado en el medio")
	m.mod.agendas.cargar(datos.get("elenco_ampliado", {}))
	_check(m.eventos._n_catalogo == -1, "sumar las agendas invalida el índice")


func _reglas(datos: Dictionary) -> void:
	## Reglas nuevas de EscenarioEventos (las mismas que tools/validar_escenarios.py).
	var base: Dictionary = Datos.leer_json("res://data/escenarios/chile_2025.json")
	var ev := {"id": "esc_x", "tipo": "programado", "etapa": "gobierno", "dia_objetivo": 10, "titulo": "Hecho", "descripcion": "Algo pasa.",
		"opciones": [{"texto": "Sí", "efectos": [{"ind": "capital", "delta": 2}]}], "historia": "Pasó."}
	var aviso := ev.duplicate(true)
	aviso.erase("opciones")
	aviso["memoria"] = true
	aviso["efectos_base"] = []
	var campana := EscenarioEventos.dias_etapa(datos["leyes"], "campana")
	var h: Dictionary = datos["leyes"]["hemiciclo"]
	_check(campana == (int(h["semanas_campana"]) + int(h["semanas_balotaje"])) * int(h["dias_por_turno"]), "la campaña dura sus semanas y la segunda vuelta")
	for par in [[aviso, ""], [ev.merged({"efectos_base": []}, true), ""], [ev.merged({"etapa": "campana", "dia_objetivo": campana}, true), ""],
			[ev.merged({"efectos_base": [{"ind": "capital", "delta": 1}]}, true), "no los dos"], [ev.merged({"memoria": true}, true), "aviso de memoria"],
			[aviso.merged({"efectos_base": [{"ind": "capital", "delta": 1}]}, true), "aviso de memoria"], [ev.merged({"memoria": "si"}, true), "verdadero o falso"],
			[ev.merged({"etapa": "campana", "dia_objetivo": campana + 1}, true), "va de 1 a %d" % campana],
			[ev.merged({"etapa": "previa", "dia_objetivo": EscenarioEventos.dias_etapa(datos["leyes"], "previa") + 1}, true), "«dia_objetivo» va de 1 a"]]:
		var e := base.duplicate(true)
		e["eventos"] = [par[0]]
		var errs := Escenario.errores(e, datos, false)
		if String(par[1]) == "":
			_check(errs.is_empty() and Escenario.errores(e, datos).is_empty(), "pasa: %s (%s)" % [str(par[0]), str(errs)])
		else:
			_check(errs.any(func(t: String) -> bool: return t.contains(String(par[1]))), "error «%s» con %s (hay %s)" % [par[1], str(par[0]), str(errs)])


func _recientes(datos: Dictionary) -> void:
	## (7) Los hechos posteriores a la fecha de corte o sin resultado verificado no entran como eventos.
	var corte := String(Epoca.indice()["escenario"]["eventos"].get("fecha_corte", ""))
	_check(corte != "" and corte <= "2025-12-22", "hay fecha de corte, un año o más antes del 2026-12-22: %s" % corte)
	var p := Epoca.cargar(EPOCA)
	var g26: Dictionary = Epoca.gobierno(p, "gob_presidencia_2026")
	_check(not (g26["eventos"] as Array).is_empty(), "el paquete conserva los hechos de 2026")
	_check(not Epoca.a_escenario(datos, p, "gob_presidencia_2026").has("eventos"), "el escenario de 2026 no trae hechos posteriores al corte")
	var esc22 := Epoca.a_escenario(datos, p, "gob_presidencia_2022")
	_check(not _evento(esc22, "esc_ev_2025_pensiones").is_empty(), "un hecho anterior al corte entra")
	var sin := {"id": "ev_x", "fecha": "1990-01-01", "resultado_sin_verificar": true}
	_check(EpocaEventos.fuera(sin, {"desde": "1990-03-11"}, corte) and EpocaEventos.fuera({"id": "ev_y", "fecha": "2025"}, {"desde": "2022-03-11"}, corte), "sin verificar queda fuera; «2025» (hasta el 31 de diciembre) también")
	_check(EpocaEventos.fuera({"id": "ev_z", "fecha": "2025"}, {"desde": "2022-03-11"}, "2025-12-31") == false, "«2025» entra si el corte es el 31 de diciembre")


func _python(datos: Dictionary) -> void:
	## (4) Los 79 escenarios de época, exportados, pasan tools/validar_escenarios.py (las mismas reglas que Escenario.errores, en Python).
	var dir := "user://epocas_validar"
	DirAccess.make_dir_recursive_absolute(dir)
	var rutas: Array = [ProjectSettings.globalize_path("res://tools/validar_escenarios.py")]
	var n := 0
	for ep in Epoca.indice()["epocas"]:
		var p := Epoca.cargar(String(ep["id"]))
		for g in p["gobiernos"]:
			var esc := Epoca.a_escenario(datos, p, String(g["id"]))
			_check(Escenario.errores(esc, datos).is_empty(), "%s: Escenario.errores sin errores" % g["id"])
			var ruta := "%s/%s.json" % [dir, String(g["id"])]
			var f := FileAccess.open(ruta, FileAccess.WRITE)
			f.store_string(JSON.stringify(esc))
			f.close()
			rutas.append(ProjectSettings.globalize_path(ruta))
			n += 1
	var salida: Array = []
	var rc := OS.execute("python3", rutas, salida, true)
	_check(n == 79 and rc == 0, "los %d escenarios de época pasan tools/validar_escenarios.py (código %d): %s" % [n, rc, "".join(salida).left(600)])
	for r in rutas.slice(1):
		DirAccess.remove_absolute(r)


func _init() -> void:
	var datos := Datos.cargar_todo()
	var huella := Datos.huella(datos)
	_corta(datos)
	_estallido(datos)
	_ids_escenario(datos)
	_indice(datos)
	_reglas(datos)
	_recientes(datos)
	_python(datos)
	_check(Datos.huella(datos) == huella, "los datos y su huella no cambian")
	if fallos > 0:
		print("test_epocas_memoria: %d fallos" % fallos)
		quit(1)
		return
	print("test_epocas_memoria OK")
	quit(0)
