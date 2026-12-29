extends SceneTree
## Quien nombraste habla por su institución (registro de la semana 29-dic-2026, punto 9: «nombras un nuevo Contralor o Fiscal
## Nacional y los eventos de esa institución siguen llegando con la cara y el nombre del anterior. El nuevo nunca habla»).
## Tras nombrar Contralor (por perfil), Fiscal Nacional (por la quina) y consejeros del Servel y del Consejo para la Transparencia,
## el próximo evento de agenda de esa institución trae su nombre, su cargo, su cara y su frase (la de la quina o la de su perfil), y
## la reacción tras tu respuesta también es suya. Sin nombramiento sigue el jefe del elenco; en la Corte Suprema, nombrar a un ministro
## no cambia a quien la preside. Los efectos del evento no cambian.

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
		m.cerrar()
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
	var cr := nom.cara("contraloria")
	_check(not cr.is_empty(), "la ficha de Contraloría tiene a quien nombraste")
	var ev := _disparar(m, "contralor_montecinos", "reparo_contraloria")
	_hablo(ev, cr, String(voz["frases"].get("carrera", "")), "Raúl Montecinos", "Contralor")
	_check(str(ev.get("opciones", [])) == str(efectos0), "las opciones y sus efectos no cambian con quien habla")
	var re := m.mod.agendas.reaccion(String(ev.get("id", "")), 0)
	_check(String(re.get("quien", "")) == String(cr["nombre"]) and String(re.get("texto", "")) == String(voz["reaccion"].get("apoyo", "?")),
		"la reacción tras acatar es del Contralor nombrado (%s: %s)" % [re.get("quien", ""), re.get("texto", "")])
	_check(String(re.get("cargo", "")) == String(cr["cargo"]) and String(re.get("personaje", "")) == String(cr["id"]), "la reacción trae su cargo y su id")
	# Servel y Consejo para la Transparencia: consejeros por perfil.
	_hablo(_disparar(m, "servel_pacheco", "fiscalizacion_electoral"), nom.cara("servel"), String(voz["frases"].get("consenso", "")), "Andrés Pacheco", "Servel")
	_hablo(_disparar(m, "cplt_bernales", "sumario_transparencia"), nom.cara("consejotransparencia"), String(voz["frases"].get("afin", "")), "Lucía Bernales", "Transparencia")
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
