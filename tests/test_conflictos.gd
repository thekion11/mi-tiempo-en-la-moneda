extends SceneTree
## Conflictos (dueño, 16-dic-2026, «Súmalas todas»): (a) «Paros y marchas: gremios que se movilizan si una ley los golpea, y negocias o
## resistes» (sim/movilizaciones.gd) y (b) «Escándalos de corrupción: un ministro aparece en un caso y eliges entre defenderlo, sacarlo o
## investigar» (sim/casos_corrupcion.gd). Prueba: qué leyes golpean a qué gremio y la probabilidad; una ley aprobada abre una marcha con
## aviso y cinco cartas (con negociar, que prueba test_conflictos_mesa.gd); sin acuerdo escala a paro y paro nacional y se agota; cambiar la ley (retirarla en trámite o suavizarla vigente),
## compensar, resistir (desgaste) y reprimir; la ley que cae en el Congreso termina la movilización. Casos: un escándalo abre un caso (y
## cuenta como el escándalo del ministro en el gobierno), defender, sacar, auditoría y comisión con resultado según la culpa oculta, el
## silencio al vencer el plazo y las pruebas nuevas. Replay idéntico, partidas de bots y las escenas a 390 y 1280 px sin desbordes.

var _fallos := 0


func _check(c: bool, msg: String) -> void:
	if not c:
		print("FALLO CONFLICTOS: ", msg)
		_fallos += 1


func _init() -> void:
	var datos := Datos.cargar_todo()
	_gremios(datos)
	_abre_y_escala(datos)
	_respuestas(datos)
	_tramite(datos)
	_casos_abre(datos)
	_casos_respuestas(datos)
	_casos_seguimiento(datos)
	_replay(datos)
	_bots(datos)
	await _interfaz(datos)
	print("test_conflictos: ", "OK" if _fallos == 0 else "%d fallos" % _fallos)
	quit(1 if _fallos > 0 else 0)


# ---------------------------------------------------------------- ayudas
func _mov(m: MotorTurno, cambios: Dictionary) -> void:
	## Reemplaza la sección movilizaciones de este motor por una copia con `cambios` (ruta "a/b" -> valor).
	m.catalogo_leyes = m.catalogo_leyes.duplicate()
	m.catalogo_leyes["movilizaciones"] = _con(m.catalogo_leyes["movilizaciones"], cambios)


func _cas(m: MotorTurno, cambios: Dictionary) -> void:
	m.catalogo_leyes = m.catalogo_leyes.duplicate()
	m.catalogo_leyes["casos_corrupcion"] = _con(m.catalogo_leyes["casos_corrupcion"], cambios)


func _con(sec: Dictionary, cambios: Dictionary) -> Dictionary:
	var c := sec.duplicate(true)
	for ruta in cambios:
		var partes := String(ruta).split("/")
		var d: Dictionary = c
		for i in range(partes.size() - 1):
			d = d[partes[i]]
		d[partes[partes.size() - 1]] = cambios[ruta]
	return c


func _gob(datos: Dictionary, semilla: int, hasta_turno: int) -> MotorTurno:
	## Gobierno hasta `hasta_turno`, sin casos por sorteo (cada prueba abre los suyos).
	var m := AyudaV2.gobierno(datos, semilla)
	_cas(m, {"prob_semanal/tope": 0.0})
	while m.estado.turno_actual < hasta_turno and m.estado.etapa == "gobierno":
		m.terminar_turno()
	return m


func _ley(m: MotorTurno, carta: String) -> void:
	## Como si la ley se hubiera aprobado esta semana.
	m.estado.registrar_accion("votacion", {"carta": carta, "aprobada": true})


func _evento(m: MotorTurno, prefijo: String) -> Dictionary:
	for e in m.ultimos_eventos:
		if String(e.get("id", "")).begins_with(prefijo):
			return e
	return {}


func _abrir_mov(datos: Dictionary, semilla: int, carta: String, extra: Dictionary = {}) -> MotorTurno:
	var m := _gob(datos, semilla, int(datos["leyes"]["movilizaciones"]["primera_semana"]) + 1)
	var cambios := {"prob/aprobada": 1.0, "prob/en_tramite": 1.0, "prob/tope": 1.0}
	cambios.merge(extra, true)
	_mov(m, cambios)
	_ley(m, carta)
	m.terminar_turno()
	return m


# ---------------------------------------------------------------- movilizaciones
func _gremios(datos: Dictionary) -> void:
	var m := _gob(datos, 301, 6)
	var mv := m.mod.movil
	_check(mv.gremio_de("hac_reforma_tributaria") == "empresarios", "la reforma tributaria golpea a los gremios empresariales")
	_check(mv.gremio_de("cur_economia_cabotaje") == "portuarios", "el cabotaje golpea a los portuarios")
	_check(mv.gremio_de("cur_educacion_evaluacion_docente") == "profesores", "la evaluación docente golpea a los profesores")
	_check(mv.gremio_de("edu_salas_cuna") == "", "una ley que no golpea a nadie no tiene gremio")
	for g in datos["leyes"]["movilizaciones"]["gremios"]:
		_check(not MovilizacionesTextos.datos_gremio(String(g)).is_empty(), "el gremio %s tiene textos" % g)
		_check(MovilizacionesTextos.fases(String(g)).size() == 3, "el gremio %s tiene tres fases" % g)
		for c in datos["leyes"]["movilizaciones"]["gremios"][g]["cartas"]:
			_check(m._cartas_por_id.has(String(c)), "la carta %s del gremio %s existe" % [c, g])
	# R14-equilibrio (23-dic-2026): el umbral es relativo al equilibrio de la aprobación (EquilibrioAprobacion), así que «alta» y «baja» también:
	# equilibrio + 30 y equilibrio − 18 (antes 70 y 25 absolutos, con el equilibrio cerca de 55)
	var eq := EquilibrioAprobacion.nivel(m.catalogo_leyes)
	m.fx.sumar_ind("aprobacion", eq + 30.0 - m.estado.ind("aprobacion"))
	var alta := mv.probabilidad("portuarios", true)
	m.fx.sumar_ind("aprobacion", eq - 18.0 - m.estado.ind("aprobacion"))
	var baja := mv.probabilidad("portuarios", true)
	_check(baja > alta, "con la aprobación baja es más probable que se movilicen (%.2f vs %.2f)" % [baja, alta])
	_check(mv.probabilidad("portuarios", false) < baja, "por una ley en trámite es menos probable que por una aprobada")
	_check(baja <= float(datos["leyes"]["movilizaciones"]["prob"]["tope"]) + 1e-9, "la probabilidad respeta su tope")
	# nada antes de primera_semana
	var m2 := AyudaV2.gobierno(datos, 302)
	_mov(m2, {"prob/aprobada": 1.0, "prob/tope": 1.0})
	_ley(m2, "hac_reforma_tributaria")
	m2.terminar_turno()
	_check(m2.mod.movil.activa().is_empty(), "no hay movilizaciones antes de la semana %d" % int(datos["leyes"]["movilizaciones"]["primera_semana"]))


func _abre_y_escala(datos: Dictionary) -> void:
	var c: Dictionary = datos["leyes"]["movilizaciones"]
	var m := _abrir_mov(datos, 311, "cur_economia_cabotaje", {"opciones/resistir/desgaste/base": 0.0, "opciones/resistir/desgaste/por_semana": 0.0})
	var act := m.mod.movil.activa()
	_check(not act.is_empty() and String(act["g"]) == "portuarios" and int(act["fase"]) == 0, "la ley aprobada abre una marcha de los portuarios")
	var ev := _evento(m, "mov_")
	_check(not ev.is_empty() and ev.has("movilizacion") and (ev["opciones"] as Array).size() == 5, "aviso con la escena y cinco cartas")
	if not ev.is_empty():
		var mvz: Dictionary = ev["movilizacion"]
		_check((mvz["fases"] as Array).size() == 3 and String(mvz["lider"]["id"]) == "araya", "la escena trae las fases y al vocero portuario")
		_check(String(ev["opciones"][1]["texto"]) == String(FichasPersonajes.lineas()["movilizaciones"]["opciones"]["cambiar_aprobada"]),
			"con la ley vigente, la primera carta es suavizarla")
		_check(ev["opciones"][0].has("riesgo") and ev["opciones"][3].has("riesgo") and ev["opciones"][4].has("riesgo"),
			"negociar, resistir y reprimir muestran su riesgo")
	# un segundo golpe no abre otra mientras hay una en curso
	_ley(m, "hac_reforma_tributaria")
	var fases_vistas := [int(act["fase"])]
	var semanas := 0
	while not m.mod.movil.activa().is_empty() and semanas < 20:
		m.terminar_turno()
		semanas += 1
		var a := m.mod.movil.activa()
		if not a.is_empty():
			_check(String(a["g"]) == "portuarios", "sigue la misma movilización")
			if int(a["fase"]) != int(fases_vistas[fases_vistas.size() - 1]):
				fases_vistas.append(int(a["fase"]))
				_check(not _evento(m, "mov_").is_empty(), "cada fase nueva trae su aviso con decisión")
	_check(fases_vistas == [0, 1, 2], "escala de marcha a paro y a paro nacional (%s)" % str(fases_vistas))
	var tope := int(c["semanas_por_fase"]) * 2 + int(c["semanas_paro_nacional"])
	_check(semanas == tope, "sin acuerdo, el paro nacional se agota solo (%d semanas, se esperaban %d)" % [semanas, tope])
	var h: Array = m.mod.movil.estado()["hist"]
	_check(not h.is_empty() and String(h[h.size() - 1]["como"]) == "agotado", "terminó agotado")
	_check(m.estado.registro_acciones.any(func(a: Dictionary) -> bool: return String(a["tipo"]) == "movilizacion" and String(a["detalle"].get("fase", "")) == "fin"),
		"queda registrado el fin")
	var sig := m.mod.movil.costo_semana({"g": "portuarios", "fase": 2})
	var marcha := m.mod.movil.costo_semana({"g": "portuarios", "fase": 0})
	_check(float(sig[0]["delta"]) < float(marcha[0]["delta"]), "el paro nacional cuesta más aprobación por semana que la marcha")


func _respuestas(datos: Dictionary) -> void:
	var c: Dictionary = datos["leyes"]["movilizaciones"]
	# compensar: termina y cuesta caja según la fase
	var m := _abrir_mov(datos, 321, "hac_reforma_tributaria")
	var act := m.mod.movil.activa()
	var fis := m.estado.ind("fiscal")
	var r := m.eventos.decidir(String(act["id"]), Movilizaciones.OPCIONES.find("compensar"))
	_check(bool(r.get("ok", false)) and m.mod.movil.activa().is_empty(), "compensar termina la movilización")
	_check(m.estado.ind("fiscal") < fis, "el bono cuesta caja")
	_check(not bool(m.eventos.decidir(String(act["id"]), 0).get("ok", true)), "no se puede responder dos veces")
	# cambiar una ley vigente: devuelve parte de sus efectos (la reforma tributaria subió la caja: suavizarla la baja)
	m = _abrir_mov(datos, 322, "hac_reforma_tributaria")
	act = m.mod.movil.activa()
	var rev := m.mod.movil.reversion("hac_reforma_tributaria")
	_check(rev.any(func(e: Dictionary) -> bool: return String(e["ind"]) == "fiscal" and float(e["delta"]) < 0.0), "suavizar devuelve parte de la recaudación")
	m.eventos.decidir(String(act["id"]), Movilizaciones.OPCIONES.find("cambiar"))
	_check(m.mod.movil.activa().is_empty(), "cambiar la ley termina la movilización")
	# resistir con desgaste seguro: termina por desgaste la semana siguiente
	m = _abrir_mov(datos, 323, "hac_reforma_tributaria", {"opciones/resistir/desgaste/base": 1.0, "opciones/resistir/desgaste/tope": 1.0})
	act = m.mod.movil.activa()
	m.eventos.decidir(String(act["id"]), Movilizaciones.OPCIONES.find("resistir"))
	_check(not m.mod.movil.activa().is_empty() and String(m.mod.movil.activa()["postura"]) == "resistir", "resistir deja la movilización en pie")
	m.terminar_turno()
	_check(m.mod.movil.activa().is_empty() and String(m.mod.movil.estado()["hist"][-1]["como"]) == "desgaste", "resistiendo, el gremio se desgasta")
	_check(not _evento(m, "mov_fin_desgaste").is_empty(), "aviso de que levantaron la movilización")
	# reprimir: si no termina, escala de inmediato
	for s in [324, 325, 326, 327]:
		m = _abrir_mov(datos, s, "hac_reforma_tributaria")
		act = m.mod.movil.activa()
		var ap := m.estado.ind("aprobacion")
		r = m.eventos.decidir(String(act["id"]), Movilizaciones.OPCIONES.find("reprimir"))
		_check(m.estado.ind("aprobacion") < ap, "reprimir cuesta aprobación")
		var a2 := m.mod.movil.activa()
		if bool(r["salio_mal"]):
			_check(not a2.is_empty() and int(a2["fase"]) == 1 and bool(a2["pend"]), "la represión fallida hace escalar la protesta")
		else:
			_check(a2.is_empty(), "la represión que resulta termina la movilización")
	_check(float(c["opciones"]["reprimir"]["prob_termina"][0]) > float(c["opciones"]["reprimir"]["prob_termina"][2]), "reprimir resulta menos en fases altas")


func _tramite(datos: Dictionary) -> void:
	var m := _gob(datos, 331, int(datos["leyes"]["movilizaciones"]["primera_semana"]) + 1)
	_mov(m, {"prob/en_tramite": 1.0, "prob/tope": 1.0})
	m.estado.pa_actual = 10
	m.fx.sumar_ind("capital", 90.0 - m.estado.ind("capital"))
	var r := m.agenda.presentar("cur_economia_cabotaje", "simple")
	_check(bool(r.get("ok", false)), "se presenta el cabotaje al Congreso (%s)" % str(r.get("razon", "")))
	if not bool(r.get("ok", false)):
		return
	m.terminar_turno()
	var act := m.mod.movil.activa()
	_check(not act.is_empty() and String(act["ley"]) == "tramite", "una ley en trámite también moviliza")
	var ev := _evento(m, "mov_")
	_check(not ev.is_empty() and String(ev["opciones"][1]["texto"]) == String(FichasPersonajes.lineas()["movilizaciones"]["opciones"]["cambiar_tramite"]),
		"con la ley en trámite, la primera carta es retirarla")
	m.eventos.decidir(String(act["id"]), Movilizaciones.OPCIONES.find("cambiar"))
	_check(not m.estado.agenda.any(func(p: Dictionary) -> bool: return String(p["carta_id"]) == "cur_economia_cabotaje"), "retirar saca el proyecto de la agenda")
	_check(m.mod.movil.activa().is_empty(), "y termina la movilización")
	# la ley que cae en el Congreso termina la movilización
	var m2 := _gob(datos, 332, int(datos["leyes"]["movilizaciones"]["primera_semana"]) + 1)
	_mov(m2, {"prob/en_tramite": 1.0, "prob/tope": 1.0})
	m2.estado.pa_actual = 10
	m2.fx.sumar_ind("capital", 90.0 - m2.estado.ind("capital"))
	if bool(m2.agenda.presentar("cur_economia_cabotaje", "simple").get("ok", false)):
		m2.terminar_turno()
		m2.estado.agenda.assign([])  # como si el Congreso lo hubiera rechazado
		m2.agenda.anular_carta("cur_economia_cabotaje")
		m2.terminar_turno()
		_check(m2.mod.movil.activa().is_empty() and String(m2.mod.movil.estado()["hist"][-1]["como"]) == "ley_caida", "si la ley cae, el gremio se va")


# ---------------------------------------------------------------- casos
func _ministro(m: MotorTurno) -> String:
	for id in m.estado.gabinete:
		if m.mod.casos.puede_caer(String(id)):
			return String(id)
	return ""


func _abrir_caso(datos: Dictionary, semilla: int, extra: Dictionary = {}) -> MotorTurno:
	var m := _gob(datos, semilla, int(datos["leyes"]["casos_corrupcion"]["primera_semana"]) + 1)
	var cambios := {"prob_desde_escandalo": 1.0, "prob_semanal/tope": 0.0}
	cambios.merge(extra, true)
	_cas(m, cambios)
	var id := _ministro(m)
	m.estado.registrar_accion("escandalo_ministro", {"ministro": id})
	m.terminar_turno()
	return m


func _casos_abre(datos: Dictionary) -> void:
	var m := _abrir_caso(datos, 401)
	var act := m.mod.casos.abierto()
	_check(not act.is_empty() and String(act["origen"]) == "escandalo", "un escándalo abre un caso")
	if act.is_empty():
		return
	var id := String(act["min"])
	_check(m.mod.profundidad.arcos.vividos(id).has("escandalo"), "el caso cuenta como el escándalo del ministro en este gobierno")
	_check(not m.mod.casos.puede_caer(id), "el mismo ministro no cae en otro caso este gobierno")
	var ev := _evento(m, "caso_")
	_check(not ev.is_empty() and ev.has("caso") and (ev["opciones"] as Array).size() == 4, "aviso con portada y cuatro cartas")
	if not ev.is_empty():
		var cs: Dictionary = ev["caso"]
		_check(String(cs["nombre"]).begins_with("Caso ") and String(cs["medio"]) != "" and String(cs["titular"]) != "", "nombre, medio y titular")
		_check(String(cs["ministro"]["id"]) == id and not (cs["periodista"] as Dictionary).is_empty(), "las caras del ministro y de quien lo destapa")
		var alias := String(m.catalogo_ministros[id]["alias"])
		_check(not String(ev["titulo"]).contains(alias) and not String(ev["descripcion"]).contains(alias) and not String(cs["titular"]).contains(alias),
			"los textos nombran el ministerio, no a la persona")
	# no abre otro caso durante la separación aunque haya escándalos
	var otro := _ministro(m)
	m.estado.registrar_accion("escandalo_ministro", {"ministro": otro})
	m.terminar_turno()
	_check(String(m.mod.casos.abierto().get("min", "")) == id or m.mod.casos.abierto().is_empty(), "un caso a la vez")
	# los escándalos que registra el propio módulo no abren casos
	var m2 := _gob(datos, 402, 10)
	_cas(m2, {"prob_desde_escandalo": 1.0, "prob_semanal/tope": 0.0})
	m2.estado.registrar_accion("escandalo_ministro", {"ministro": _ministro(m2), "caso": true})
	m2.terminar_turno()
	_check(m2.mod.casos.abierto().is_empty(), "un escándalo marcado por el caso no abre otro")


func _casos_respuestas(datos: Dictionary) -> void:
	var c: Dictionary = datos["leyes"]["casos_corrupcion"]
	# sacar: deja el gabinete
	var m := _abrir_caso(datos, 411)
	var act := m.mod.casos.abierto()
	if act.is_empty():
		_check(false, "se abre el caso para sacarlo")
		return
	var id := String(act["min"])
	m.eventos.decidir(String(act["id"]), CasosCorrupcion.OPCIONES.find("sacar"))
	_check(not m.estado.gabinete.has(id) and m.mod.casos.abierto().is_empty(), "pedir la renuncia lo saca del gabinete y cierra el caso")
	# defender: respaldo (más lealtad)
	m = _abrir_caso(datos, 412)
	act = m.mod.casos.abierto()
	id = String(act["min"])
	m.eventos.decidir(String(act["id"]), CasosCorrupcion.OPCIONES.find("defender"))
	_check(m.estado.gabinete.has(id) and m.mod.profundidad.memoria(id).any(func(x: Dictionary) -> bool: return String(x.get("tipo", "")) == "respaldo"),
		"defenderlo lo sostiene y lo recuerda como respaldo")
	# auditoría y comisión: en sus semanas, el resultado sigue a la culpa oculta (con acierto total en esta prueba)
	for op in ["auditoria", "comision"]:
		for culpa in [true, false]:
			m = _abrir_caso(datos, 420 + (1 if culpa else 0) + (2 if op == "comision" else 0), {"opciones/%s/acierto" % op: 1.0})
			act = m.mod.casos.abierto()
			id = String(act["min"])
			act["culpa"] = culpa
			m.eventos.decidir(String(act["id"]), CasosCorrupcion.OPCIONES.find(op))
			_check(String(m.mod.casos.abierto().get("inv", "")) == op, "%s queda en investigación" % op)
			for _i in range(int(c["opciones"][op]["semanas"])):
				_check(not m.mod.casos.abierto().is_empty(), "%s sigue abierta mientras investiga" % op)
				m.terminar_turno()
			_check(m.mod.casos.abierto().is_empty(), "%s termina en %d semanas" % [op, int(c["opciones"][op]["semanas"])])
			_check(m.estado.gabinete.has(id) != culpa, "%s: %s" % [op, "el responsable sale" if culpa else "el inocente se queda"])
			_check(not _evento(m, "caso_res_").is_empty(), "%s trae su aviso de resultado" % op)
	# silencio: sin respuesta en el plazo
	m = _abrir_caso(datos, 431)
	act = m.mod.casos.abierto()
	for _i in range(int(c["plazo_semanas"])):
		m.terminar_turno()
	_check(m.mod.casos.abierto().is_empty() and String(m.mod.casos.estado()["hist"][-1]["como"]) == "silencio", "sin respuesta, el gobierno guarda silencio")


func _casos_seguimiento(datos: Dictionary) -> void:
	var c: Dictionary = datos["leyes"]["casos_corrupcion"]
	var m := _abrir_caso(datos, 441, {"reaparece/prob": 1.0})
	var act := m.mod.casos.abierto()
	var id := String(act["min"])
	act["culpa"] = true
	m.eventos.decidir(String(act["id"]), CasosCorrupcion.OPCIONES.find("defender"))
	var seg: Array = m.mod.casos.estado()["seg"]
	_check(seg.size() == 1 and String(seg[0]["tipo"]) == "reaparece", "defender a un responsable deja pruebas por aparecer")
	var antes := m.estado.registro_acciones.filter(func(a: Dictionary) -> bool: return String(a["tipo"]) == "escandalo_ministro").size()
	for _i in range(int(c["reaparece"]["semanas_max"]) + 1):
		m.terminar_turno()
	_check(not m.estado.gabinete.has(id), "con las pruebas nuevas el ministro sale")
	var despues := m.estado.registro_acciones.filter(func(a: Dictionary) -> bool: return String(a["tipo"]) == "escandalo_ministro").size()
	_check(despues == antes + 1, "las pruebas nuevas cuentan como un escándalo más (prensa, fiscalía, crisis de gabinete)")
	# sacar a un inocente: después se archiva sin cargos
	m = _abrir_caso(datos, 442)
	act = m.mod.casos.abierto()
	act["culpa"] = false
	m.eventos.decidir(String(act["id"]), CasosCorrupcion.OPCIONES.find("sacar"))
	seg = m.mod.casos.estado()["seg"]
	_check(seg.size() == 1 and String(seg[0]["tipo"]) == "archiva_sac", "sacar a un inocente se archiva después sin cargos")


# ---------------------------------------------------------------- replay, bots e interfaz
func _replay(datos: Dictionary) -> void:
	## R14-equilibrio (23-dic-2026): con el cupo compartido salen menos conflictos y una partida puede caer en crisis antes de traer dos; se
	## toma la primera semilla cuyo gobierno trae al menos dos respuestas en 120 semanas (antes, siempre la primera que llegaba al gobierno).
	var resp: Array[Dictionary] = []
	for pr in datos["ideologia"]["preguntas"]:
		resp.append(pr["opciones"][0])
	var rng := RandomNumberGenerator.new()
	var m: MotorTurno = null
	var mov := 0
	var cas := 0
	for s in range(6400, 6440):
		rng.seed = s
		var x := Partida.crear(datos, s, GeneradorPartido.construir_partido("Con", "CON", "metropolitana", resp, datos["ideologia"]))
		Bots.jugar_previa(x)
		for _s in range(int(datos["leyes"]["hemiciclo"]["semanas_campana"])):
			Bots.jugar_turno(x, "codicioso", rng)
			x.terminar_turno()
		if not (Bots.elegir(x, datos, "codicioso", rng) and x.estado.etapa == "gobierno"):
			x.cerrar()
			continue
		for i in range(120):
			if x.estado.etapa != "gobierno":
				break
			var a := x.mod.movil.activa()  # antes que el bot: responde cada opción por turno (el bot contesta lo que quede)
			if not a.is_empty() and bool(a["pend"]) and i % 4 != 3:
				x.eventos.decidir(String(a["id"]), i % Movilizaciones.OPCIONES.size())
			var k := x.mod.casos.abierto()
			if not k.is_empty() and bool(k["pend"]) and i % 4 != 3:
				x.eventos.decidir(String(k["id"]), i % CasosCorrupcion.OPCIONES.size())
			Bots.jugar_turno(x, "codicioso", rng)
			x.terminar_turno()
		mov = x.estado.registro_acciones.filter(func(y: Dictionary) -> bool: return String(y["tipo"]) == "movilizacion" and String(y["detalle"].get("fase", "")) == "respuesta").size()
		cas = x.estado.registro_acciones.filter(func(y: Dictionary) -> bool: return String(y["tipo"]) == "caso_corrupcion" and String(y["detalle"].get("fase", "")) == "respuesta").size()
		m = x
		if mov + cas >= 2:
			break
	_check(m != null, "llega al gobierno para el replay")
	if m == null:
		return
	_check(mov + cas >= 2, "la partida respondió movilizaciones y casos (%d y %d)" % [mov, cas])
	var huella := Datos.huella(datos)
	var g: Dictionary = JSON.parse_string(JSON.stringify(m.estado.exportar_guardado(huella)))
	_check(ValidarGuardado.guardado_valido(g), "el guardado con conflictos es válido")
	var re := Partida.reproducir(datos, g)
	_check(re != null and re.estado.calcular_huella() == m.estado.calcular_huella(), "el replay con conflictos es idéntico")
	if re != null:
		_check(str(re.estado.extra.get("movil", {})) == str(m.estado.extra.get("movil", {})), "mismo estado de movilizaciones tras el replay")
		_check(str(re.estado.extra.get("casos", {})) == str(m.estado.extra.get("casos", {})), "mismo estado de casos tras el replay")


func _bots(datos: Dictionary) -> void:
	var mov := 0
	var cas := 0
	for s in range(8201, 8207):  # ronda 14 (ritmo): comparten la cuota «conflicto» del cupo y uno a la vez; salen menos (1 a 3 por mandato cada uno)
		var m := Bots.partida_completa(datos, s, "humano")
		_check(m != null, "la partida de bots termina")
		if m == null:
			continue
		for a in m.estado.registro_acciones:
			if String(a["detalle"].get("fase", "")) == "abre":
				mov += 1 if String(a["tipo"]) == "movilizacion" else 0
				cas += 1 if String(a["tipo"]) == "caso_corrupcion" else 0
	_check(mov >= 1 and mov <= 30, "las partidas de bots traen movilizaciones en una cantidad razonable (%d)" % mov)
	_check(cas >= 1 and cas <= 30, "las partidas de bots traen casos en una cantidad razonable (%d)" % cas)


func _interfaz(datos: Dictionary) -> void:
	var evs: Array[Dictionary] = []
	var m := _abrir_mov(datos, 501, "cur_transportes_tarifa_congestion")
	evs.append(_evento(m, "mov_"))
	var m2 := _abrir_caso(datos, 502)
	evs.append(_evento(m2, "caso_"))
	_check(not evs[0].is_empty() and not evs[1].is_empty(), "hay avisos de movilización y de caso para la interfaz")
	for ev in evs:
		if ev.is_empty():
			continue
		var escena := "EscenaMovilizacion" if ev.has("movilizacion") else "EscenaCaso"
		for ancho in [390, 1280]:
			get_root().size = Vector2i(ancho, 844 if ancho == 390 else 720)
			var hoja := OverlaysDia.evento(ev, func() -> void: pass, {}, 0, func(_k: int) -> void: pass)
			get_root().add_child(hoja)
			await process_frame
			await process_frame
			_check(hoja.find_children(escena, "", true, false).size() == 1, "la hoja trae %s (%d px)" % [escena, ancho])
			var caras := hoja.find_children("Cara", "PersonajePixel", true, false).size()
			_check(caras == (1 if escena == "EscenaMovilizacion" else 2), "%s con sus caras (%d a %d px)" % [escena, caras, ancho])
			for c in hoja.find_children("*", "Control", true, false):
				if (c as Control).is_visible_in_tree() and (c as Control).get_global_rect().end.x > float(ancho) + 1.0:
					_check(false, "desborde a %d px: %s %s" % [ancho, (c as Control).name, str((c as Control).get_global_rect())])
					break
			for b in hoja.find_children("*", "Button", true, false):
				if (b as Control).is_visible_in_tree():
					_check((b as Control).size.y >= 44.0, "carta táctil de al menos 44 px: %s" % (b as Control).name)
			hoja.queue_free()
			await process_frame
