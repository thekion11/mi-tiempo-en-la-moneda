extends SceneTree
## Quien nombraste habla por su institución (registro de la semana 29-dic-2026, punto 9: «nombras un nuevo Contralor o Fiscal
## Nacional y los eventos de esa institución siguen llegando con la cara y el nombre del anterior. El nuevo nunca habla»).
## Tras nombrar Contralor (por perfil) o Fiscal Nacional (por la quina o por perfil), el próximo evento de agenda de esa institución trae
## su nombre, su cargo (en femenino si es mujer), su cara y su frase, la reacción tras tu respuesta también es suya y «¿Por qué pasó esto?»
## la nombra. Sin nombramiento sigue el jefe del elenco. Donde nombras a un ministro o consejero (Corte Suprema, Banco Central, Servel,
## CPLT) sigue hablando quien preside y la persona nombrada aparece a su lado en Instituciones, con su frase. Repaso 29-dic: dos cargos
## nunca comparten nombre (ni con quien deja el cargo), y en una partida de 1990 no hay Fiscal Nacional antes de 1999 ni consejos que aún no existían
## (ADP 2004, CPLT 2009, Servel 2012, CMF 2018).

var _fallos := 0
var datos: Dictionary


func _check(c: bool, msg: String) -> void:
	if not c:
		_fallos += 1
		print("FALLO JEFE NOMBRADO: ", msg)


func _init() -> void:
	datos = Datos.cargar_todo()
	var resp: Array[Dictionary] = []
	for p in datos["ideologia"]["preguntas"]:
		resp.append(p["opciones"][1])
	var partido := GeneradorPartido.construir_partido("Jefes", "JEF", "metropolitana", resp, datos["ideologia"])
	var m := _gobierno(partido, 200)
	_check(m != null and m.estado.etapa == "gobierno", "la partida de prueba llega al gobierno")
	if m != null and m.estado.etapa == "gobierno":
		_casos(m)
		_nombres(m)
		m.cerrar()
	_epoca()
	print("JEFE NOMBRADO: %s" % ("OK" if _fallos == 0 else "%d fallos" % _fallos))
	quit(1 if _fallos > 0 else 0)


func _gobierno(partido: Dictionary, semilla: int) -> MotorTurno:
	var m := Partida.crear(datos, semilla, partido)
	var rng := RandomNumberGenerator.new()
	rng.seed = semilla
	while m.estado.etapa in ["previa", "campana"] and not m.estado.eleccion_pendiente(int(datos["leyes"]["hemiciclo"]["semanas_campana"])):
		Bots.jugar_turno(m, "codicioso", rng)
		m.terminar_turno()
	if not Bots.elegir(m, datos, "codicioso", rng):
		m.cerrar()
		return null
	while m.estado.etapa == "gobierno" and m.estado.turno_actual <= int(m.catalogo_leyes["agendas_elenco"]["semana_minima"]):
		m.estado.semanas_en_crisis = 0
		m.terminar_turno()
	return m


func _disparar(m: MotorTurno, pid: String, tipo: String) -> Dictionary:
	## Lleva la agenda del jefe al tope, libera el cupo de las agendas de empuje y la dispara: el evento tal como lo ve la interfaz.
	var st: Dictionary = m.estado.extra["agendas"]
	st["ue"] = []
	st["n"] = {}
	_check(m.mod.agendas.empujar(pid, tipo, 1000), "%s: se empuja su agenda" % pid)
	var res := m.mod.agendas.disparar([], true)
	_check(res.size() == 1, "%s: su agenda dispara un evento" % pid)
	return res[0] if res.size() == 1 else {}


func _casos(m: MotorTurno) -> void:
	var nom := m.mod.nom
	var voz: Dictionary = m.catalogo_leyes["autoridades_estado"].get("voz_nombrado", {"frases": {}, "reaccion": {}})  # en main no existe: la prueba falla, no se cae
	_check(nom.activo(), "la quina corre en esta partida")
	# Control: sin nombramiento habla el Contralor del elenco.
	var ev0 := _disparar(m, "contralor_montecinos", "reparo_contraloria")
	_check(String(ev0.get("personaje", {}).get("id", "")) == "contralor_montecinos", "sin nombramiento habla el Contralor del elenco")
	m.estado.eventos_ocurridos.erase(String(ev0.get("id", "")))
	var efectos0: Array = ev0.get("opciones", [])
	# Contralor por perfil (el estado que deja Jefaturas.proponer al aprobarse).
	var sem := m.eventos.semana_abs()
	m.estado.extra["jefes"] = {"contralor": {"sem": sem, "perfil": "carrera"}, "consejero_servel": {"sem": sem, "perfil": "consenso"},
		"consejero_cplt": {"sem": sem, "perfil": "afin"}}
	for cid in ["contralor", "consejero_servel", "consejero_cplt"]:  # el nombre que guarda Jefaturas.proponer
		m.estado.extra["jefes"][cid].merge(JefaturasNombres.elegir(m, cid, sem))
	var cr := nom.cara("contraloria")
	_check(not cr.is_empty(), "la ficha de Contraloría tiene a quien nombraste")
	var ev := _disparar(m, "contralor_montecinos", "reparo_contraloria")
	_hablo(ev, cr, String(voz["frases"].get("carrera", "")), "Raúl Montecinos", "Contralor")
	_check(str(ev.get("opciones", [])) == str(efectos0), "las opciones y sus efectos no cambian con quien habla")
	m.fx.motivos_activos = true
	m.fx.causa_en_curso = ""
	m.eventos.decidir(String(ev.get("id", "")), 0)
	var causas := str(m.fx._motivos.keys())
	_check(causas.contains(AgendasElenco.nombre_corto(String(cr["nombre"]))) and not causas.contains("Montecinos"),
		"«¿Por qué pasó esto?» nombra a quien firmó el evento (%s)" % causas)
	var re := m.mod.agendas.reaccion(String(ev.get("id", "")), 0)
	_check(String(re.get("quien", "")) == String(cr["nombre"]) and String(re.get("texto", "")) == String(voz["reaccion"].get("apoyo", "?")),
		"la reacción tras acatar es del Contralor nombrado (%s: %s)" % [re.get("quien", ""), re.get("texto", "")])
	_check(String(re.get("cargo", "")) == String(cr["cargo"]) and String(re.get("personaje", "")) == String(cr["id"]), "la reacción trae su cargo y su id")
	# Servel y Consejo para la Transparencia: nombras a un consejero, no a quien preside. Sus eventos los sigue firmando quien preside y
	# la persona nombrada aparece a su lado en Instituciones, con la frase de su perfil (antes, con línea vacía).
	for x in [["servel_pacheco", "fiscalizacion_electoral", "servel", "consenso"], ["cplt_bernales", "sumario_transparencia", "consejotransparencia", "afin"]]:
		var evx := _disparar(m, x[0], x[1])
		_check(String(evx.get("personaje", {}).get("id", "")) == x[0], "%s: el evento lo sigue firmando quien preside" % x[2])
		var crx := nom.cara(x[2])
		var filas := m.mod.autoridades.vista().filter(func(f: Dictionary) -> bool: return String(f["institucion"]) == x[2])
		_check(filas.size() == 2 and String(filas[0]["id"]) == x[0] and String(filas[1]["nombre"]) == String(crx.get("nombre", "?")),
			"%s: en Instituciones, quien preside y a su lado quien nombraste (%s)" % [x[2], filas.map(func(f: Dictionary) -> String: return String(f["nombre"]))])
		_check(filas.size() == 2 and String(filas[1]["linea"]) == String(voz["frases"].get(x[3], "?")), "%s: la persona nombrada dice su frase" % x[2])
	var fc := m.mod.autoridades.vista().filter(func(f: Dictionary) -> bool: return String(f["institucion"]) == "contraloria")
	_check(fc.size() == 1 and String(fc[0]["nombre"]) == String(cr["nombre"]) and String(fc[0]["linea"]) == String(voz["frases"].get("carrera", "?")),
		"Contraloría: la ficha es de quien nombraste, con la misma frase que en sus eventos")
	# Fiscal Nacional por la quina (el estado que deja NombramientosSenado.nombrar): habla con su cara y su frase de la quina.
	var x := nom.candidato("f_belmar")
	nom.st()["jefes"]["fiscal_nacional"] = {"id": "f_belmar", "nombre": String(x["nombre"]), "cargo": "Fiscal Nacional", "sem": sem,
		"perfil": nom.perfil_de(x), "indep": int(x["independencia"]), "cerc": int(x["cercania"]), "merito": int(x["merito"]), "c": m.estado.ciclo, "rem": false}
	var evf := _disparar(m, "fiscal_alarcon", "investigacion_fiscal")
	_hablo(evf, nom.cara("ministeriopublico"), String(x["frase"]), "Héctor Alarcón", "Fiscal")
	_check(str(evf.get("personaje", {}).get("retrato", {})) == str(x["retrato"]), "el Fiscal nombrado trae el retrato de su ficha de la quina")
	# Corte Suprema: nombrar a un ministro no cambia a quien la preside.
	var xs := nom.candidato("q_larrondo")
	nom.st()["jefes"]["ministro_suprema"] = {"id": "q_larrondo", "nombre": String(xs["nombre"]), "cargo": "Ministro de la Corte Suprema", "sem": sem,
		"perfil": nom.perfil_de(xs), "indep": 0, "cerc": 0, "merito": 0, "c": m.estado.ciclo, "rem": false}
	var evs := _disparar(m, "suprema_fuenzalida", "fallo_suprema")
	_check(String(evs.get("personaje", {}).get("id", "")) == "suprema_fuenzalida", "en la Corte Suprema sigue hablando su presidente")


func _hablo(ev: Dictionary, cr: Dictionary, frase: String, anterior: String, que: String) -> void:
	var pj: Dictionary = ev.get("personaje", {})
	_check(String(pj.get("nombre", "")) == String(cr.get("nombre", "?")) and String(pj.get("id", "")) == String(cr.get("id", "?")),
		"%s: el evento lo firma quien nombraste (%s, esperado %s)" % [que, pj.get("nombre", ""), cr.get("nombre", "")])
	_check(String(pj.get("rol", "")) == String(cr.get("cargo", "?")), "%s: con su cargo (%s)" % [que, pj.get("rol", "")])
	_check(frase != "" and String(ev.get("linea", "")) == frase, "%s: dice su frase («%s»)" % [que, ev.get("linea", "")])
	var titulo := String(ev.get("titulo", ""))
	_check(titulo.contains(AgendasElenco.nombre_corto(String(cr.get("nombre", "?")))) and not titulo.contains(anterior), "%s: el título lo nombra a él o ella (%s)" % [que, titulo])
	_check(String(ev.get("descripcion", "")).begins_with(String(cr.get("cargo", "?")) + ". "), "%s: la descripción parte con su cargo" % que)


func _nombres(m: MotorTurno) -> void:
	## Nombres sin repetir: Contralor y Servel nombrados la misma semana (antes coincidían en un 34 % de las semillas), y quien llega a un
	## cargo no se llama como quien sale. Mujer: cargo en femenino y cara femenina.
	_check(JefaturasNombres.lista(m).size() >= 12, "al menos 12 nombres ficticios por perfil")
	var mujeres := JefaturasNombres.lista(m).filter(func(x: Dictionary) -> bool: return bool(x.get("fem", false))).size()
	_check(mujeres >= 5 and JefaturasNombres.lista(m).size() - mujeres >= 5, "nombres de mujeres y hombres, cada uno marcado")
	var choques := 0
	var semilla0 := m.estado.semilla
	for s in range(200):
		m.estado.semilla = 1000 + s
		m.estado.extra["jefes"] = {}
		var sem := 40 + s % 50
		for cid in ["contralor", "consejero_servel", "consejero_cplt", "consejero_bc"]:
			var st: Dictionary = m.estado.extra["jefes"]
			st[cid] = {"sem": sem, "perfil": "carrera"}
			st[cid].merge(JefaturasNombres.elegir(m, cid, sem))
		var vistos := {}
		for cid in m.estado.extra["jefes"]:
			vistos[String(m.estado.extra["jefes"][cid]["nombre"])] = true
		if vistos.size() < 4:
			choques += 1
		var antes := String(m.estado.extra["jefes"]["contralor"]["nombre"])
		var nuevo := JefaturasNombres.elegir(m, "contralor", sem + 300)
		_check(String(nuevo["nombre"]) != antes, "semilla %d: quien llega a la Contraloría no se llama como quien sale (%s)" % [1000 + s, antes])
	_check(choques == 0, "dos cargos nombrados la misma semana nunca comparten nombre (%d de 200 semillas)" % choques)
	m.estado.semilla = semilla0
	var mujer: Dictionary = JefaturasNombres.lista(m).filter(func(x: Dictionary) -> bool: return bool(x.get("fem", false)))[0]
	m.estado.extra["jefes"] = {"contralor": {"sem": 50, "perfil": "consenso", "nombre": String(mujer["nombre"]), "fem": true},
		"consejero_servel": {"sem": 50, "perfil": "consenso", "nombre": String(mujer["nombre"]) + " (otra)", "fem": true}}
	var c := m.mod.nom.cara("contraloria")
	_check(String(c.get("cargo", "")) == "Contralora General de la República", "Contralora en femenino (%s)" % c.get("cargo", ""))
	_check(bool(c.get("retrato", {}).get("fem", false)), "su cara es de mujer (retrato fem)")
	_check(String(m.mod.nom.cara("servel").get("cargo", "")) == "Consejera del Servicio Electoral", "Consejera del Servicio Electoral en femenino")
	m.estado.extra["jefes"] = {}


func _epoca() -> void:
	## Partida de época desde 1990 (Aylwin): el Ministerio Público no existía hasta 1999, así que no hay vacante de Fiscal Nacional, no se
	## lista entre los cargos del mandato y nadie aparece con ese cargo. Un gobierno desde 2000 sí lo tiene.
	var m := Partida.crear(datos, 5, _partido_epoca("gob_aylwin_1990"))
	var c := Jefaturas.cargo(m, "fiscal_nacional")
	m.elegir_gabinete(m.estado.gabinete.duplicate())
	_check(not Jefaturas.existe(m, c, 100), "1990: en la semana 100 del mandato (1991) no existe el Fiscal Nacional")
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	var vistos := 0
	for _s in range(130):
		if not (m.estado.etapa in MotorTurno.ETAPAS_JUEGO):
			break
		Bots.jugar_turno(m, "experto", rng)
		m.terminar_turno()
		if m.estado.etapa != "gobierno":
			continue
		vistos += 1
		var txt := str(Jefaturas.panel(m)) + str(m.mod.autoridades.vista()) + str(m.mod.nom.cara("ministeriopublico"))
		_check(not txt.contains("Fiscal Nacional") and not bool(Jefaturas.ventana(m, "fiscal_nacional")["abierta"]),
			"1990, semana %d: ningún Fiscal Nacional en Instituciones ni en los nombramientos" % m.estado.turno_actual)
	_check(vistos > 100, "la partida de 1990 pasó más de 100 semanas de gobierno (%d)" % vistos)
	_consejos(m, [], "1990")
	m.cerrar()
	var m2 := Partida.crear(datos, 3, _partido_epoca("gob_presidencia_2000"))
	_check(Jefaturas.existe(m2, c, 100), "2000: el Fiscal Nacional existe")
	_consejos(m2, [], "2000")
	m2.cerrar()
	var m3 := Partida.crear(datos, 4, _partido_epoca("gob_presidencia_2018"))
	_consejos(m3, CONSEJOS, "2018")
	m3.cerrar()


const CONSEJOS := ["consejero_servel", "consejero_cplt", "consejero_adp", "comisionado_cmf"]


func _consejos(m: MotorTurno, esperados: Array, quien: String) -> void:
	## Los consejos nacidos después de 1990 (ADP 2004, CPLT 2009, Servel 2012, CMF 2018) solo existen y se listan desde su año.
	var listados := Jefaturas.panel(m).map(func(f: Dictionary) -> String: return String(f["id"]))
	for id in CONSEJOS:
		var c := Jefaturas.cargo(m, id)
		var existe := (c["semanas"] as Array).any(func(w: Variant) -> bool: return Jefaturas.existe(m, c, int(w)))
		_check(existe == esperados.has(id), "%s: %s %s" % [quien, id, "existe" if esperados.has(id) else "aún no existe"])
		_check(listados.has(id) == esperados.has(id), "%s: %s %s en el panel" % [quien, id, "aparece" if esperados.has(id) else "no aparece"])


func _partido_epoca(gob: String) -> Dictionary:
	var resp: Array[Dictionary] = []
	for p in datos["ideologia"]["preguntas"]:
		resp.append(p["opciones"][1])
	var partido := GeneradorPartido.construir_partido("Época", "EPO", "metropolitana", resp, datos["ideologia"])
	partido["previa"] = true
	partido["semana_partido"] = true
	partido["escenario"] = Epoca.a_escenario(datos, Epoca.epoca_de(gob), gob)
	return partido
