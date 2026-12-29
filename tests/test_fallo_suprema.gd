extends SceneTree
## «{candidato} votó contra ti» detiene algo real (registro de la semana 29-dic-2026, punto 14: «la Corte Suprema dice que detuvo tu
## decreto, y no detiene nada»; sim/fallo_suprema.gd). Sin decretos ni obras el fallo nunca aparece y, pasada la espera, se descarta;
## con decretos, detiene el más reciente (lo nombra y le devuelve la mitad de sus efectos); si lo último fue una obra en construcción,
## la paraliza; un decreto ya detenido no se detiene dos veces; y el perfil del ministro que nombraste pesa en la probabilidad
## (independiente > neutro > cercano > 0), como dice el diseño de instituciones §5.

const TIPO := "tu_juez_falla_en_contra"
const D1 := "hac_regla_fiscal"
const D2 := "eco_pyme_credito"
const OBRA := "obr_hospital_regional"

var _fallos := 0
var datos: Dictionary


func _check(c: bool, msg: String) -> void:
	if not c:
		_fallos += 1
		print("FALLO SUPREMA: ", msg)


func _init() -> void:
	datos = Datos.cargar_todo()
	_sin_decretos()
	_decreto()
	_obra()
	_perfiles()
	print("FALLO SUPREMA: %s" % ("OK" if _fallos == 0 else "%d fallos" % _fallos))
	quit(1 if _fallos > 0 else 0)


func _motor(semilla: int) -> MotorTurno:
	## Gobierno con un ministro independiente de la Suprema nombrado y su fallo en contra programado para esta semana.
	var m := AyudaV2.gobierno(datos, semilla)
	var nom := m.mod.nom
	_check(nom.activo(), "la quina corre en esta partida")
	var s := nom.st()
	var x := nom.candidato("q_larrondo")
	s["jefes"]["ministro_suprema"] = {"id": "q_larrondo", "nombre": String(x["nombre"]), "cargo": "Ministro de la Corte Suprema", "sem": m.eventos.semana_abs(),
		"perfil": nom.perfil_de(x), "indep": int(x["independencia"]), "cerc": int(x["cercania"]), "merito": int(x["merito"]), "c": m.estado.ciclo, "rem": false}
	s["prog"] = [{"sem": m.eventos.semana_abs(), "tipo": TIPO, "cargo": "ministro_suprema", "cand": "q_larrondo"}]
	return m


func _jugar(m: MotorTurno, id: String, region: String = "") -> void:
	m.estado.mano.append(m._cartas_por_id[id])
	m.estado.pa_actual = 99
	var r := m.jugar_carta(m.estado.mano.size() - 1, "", region)
	_check(bool(r.get("ok", false)) and not r.has("representado"), "%s se juega y rige (%s)" % [id, str(r.get("razon", ""))])


func _fallo(m: MotorTurno) -> Dictionary:
	## Corre la semana de los nombrados y devuelve el fallo en contra si llegó ({} si no).
	NombramientosSenado.semana(m, m.mod.nom, m.mod.nom.st(), m.eventos.semana_abs())
	for e in m.mod.nom.eventos_semana():
		if String(e["id"]).begins_with(Nombramientos.PREFIJO + TIPO):
			return e
	return {}


func _sin_decretos() -> void:
	var m := _motor(9100)
	var vistos := 0
	for _k in range(12):  # semanas reales de gobierno sin jugar cartas: el fallo no tiene qué detener
		m.estado.semanas_en_crisis = 0
		m.terminar_turno()
		vistos += m.ultimos_eventos.filter(func(e: Dictionary) -> bool: return String(e["id"]).begins_with(Nombramientos.PREFIJO + TIPO)).size()
		vistos += m.mod.nom.pendientes().filter(func(e: Dictionary) -> bool: return String(e["id"]).begins_with(Nombramientos.PREFIJO + TIPO)).size()
	_check(vistos == 0, "sin decretos ni obras el fallo no aparece (%d veces)" % vistos)
	var s := m.mod.nom.st()
	_check((s["prog"] as Array).size() == 1, "el fallo sigue esperando algo que detener")
	var sem := m.eventos.semana_abs()
	var espera := int(m.mod.nom.cfg()["eventos"][TIPO].get("detiene", {}).get("espera_semanas", 52))
	for k in range(espera + 2):
		NombramientosSenado.semana(m, m.mod.nom, s, sem + k)
		_check(m.mod.nom.eventos_semana().is_empty(), "semana +%d: sin decretos no llega el fallo" % k)
	_check((s["prog"] as Array).is_empty(), "pasada la espera, el fallo sin objeto se descarta")
	m.cerrar()


func _decreto() -> void:
	var m := _motor(9200)
	_jugar(m, D1)
	_jugar(m, D2)
	var cfg: Dictionary = m.mod.nom.cfg()["eventos"][TIPO].get("detiene", {"revierte_ind": [], "revierte": 0.0, "obra_dias": -1})  # en main no existe: falla, no se cae
	var f0 := m.estado.ind("fiscal")
	var k0 := m.estado.ind("capital")
	var ev := _fallo(m)
	var titulo := String(m._cartas_por_id[D2]["titulo"])
	_check(not ev.is_empty(), "con decretos, llega el fallo")
	_check(String(ev.get("descripcion", "")).contains("«%s»" % titulo), "el fallo nombra el decreto más reciente (%s)" % ev.get("descripcion", ""))
	_check(not String(ev.get("descripcion", "")).contains(String(m._cartas_por_id[D1]["titulo"])), "y no el anterior")
	var esperado := {}
	for x in m._cartas_por_id[D2]["efectos"]:
		if (cfg["revierte_ind"] as Array).has(String(x["ind"])):
			esperado[String(x["ind"])] = -float(x["delta"]) * float(cfg["revierte"])
	_check(is_equal_approx(m.estado.ind("fiscal") - f0, float(esperado.get("fiscal", 0.0))), "el decreto deja de regir: la caja vuelve %.2f (%.2f)" % [esperado.get("fiscal", 0.0), m.estado.ind("fiscal") - f0])
	_check(is_equal_approx(m.estado.ind("capital") - k0, float(esperado.get("capital", 0.0))), "y el capital vuelve %.2f (%.2f)" % [esperado.get("capital", 0.0), m.estado.ind("capital") - k0])
	var lista: Array = ev.get("efectos", [])
	_check(lista.any(func(e: Dictionary) -> bool: return String(e["ind"]) == "fiscal" and is_equal_approx(float(e["delta"]), float(esperado.get("fiscal", 0.0)))), "la hoja muestra lo que se pierde")
	var reg: Array = m.estado.registro_acciones.filter(func(a: Dictionary) -> bool: return String(a["tipo"]) == "fallo_suprema")
	_check(reg.size() == 1 and String(reg[0]["detalle"]["carta"]) == D2 and String(reg[0]["detalle"]["tipo"]) == "decreto", "queda en el registro qué decreto se detuvo")
	_check(bool(m.mod.nom.decidir(String(ev.get("id", "")), 1).get("ok", false)), "se responde el fallo (acatar en silencio)")
	m.mod.nom.st()["prog"] = [{"sem": m.eventos.semana_abs(), "tipo": TIPO, "cargo": "ministro_suprema", "cand": "q_larrondo"}]
	var ev2 := _fallo(m)
	_check(String(ev2.get("descripcion", "")).contains("«%s»" % String(m._cartas_por_id[D1]["titulo"])), "un decreto detenido no se vuelve a detener: el siguiente fallo cae sobre el anterior")
	m.cerrar()


func _obra() -> void:
	var m := _motor(9300)
	_jugar(m, D1)
	_jugar(m, OBRA, "metropolitana")
	var o: Dictionary = {}
	for x in m.estado.obras_en_curso:
		if String(x["carta_id"]) == OBRA:
			o = x
	_check(not o.is_empty(), "la obra queda en construcción")
	if o.is_empty():
		m.cerrar()
		return
	var dias := int(o["dias_totales"])
	var f0 := m.estado.ind("fiscal")
	var ev := _fallo(m)
	var cfg: Dictionary = m.mod.nom.cfg()["eventos"][TIPO].get("detiene", {"revierte_ind": [], "revierte": 0.0, "obra_dias": -1})  # en main no existe: falla, no se cae
	_check(String(ev.get("descripcion", "")).contains("«%s»" % String(o["nombre"])), "lo último fue la obra: el fallo la nombra (%s)" % ev.get("descripcion", ""))
	_check(int(o["dias_totales"]) == dias + int(cfg["obra_dias"]), "la obra se paraliza %d días (%d -> %d)" % [int(cfg["obra_dias"]), dias, int(o["dias_totales"])])
	_check(is_equal_approx(m.estado.ind("fiscal"), f0), "detener la obra no toca el decreto anterior")
	m.cerrar()


func _perfiles() -> void:
	## El perfil del ministro que nombraste pesa en la probabilidad de que llegue el fallo (NombramientosSenado.nombrar).
	var m := AyudaV2.gobierno(datos, 9400)
	var nom := m.mod.nom
	var tasa := {}
	for cand in ["q_larrondo", "q_oyanedel", "q_cienfuegos"]:  # independiente, neutro, cercano
		var x := nom.candidato(cand)
		var n := 0
		for k in range(400):
			nom.st()["prog"] = []
			NombramientosSenado.nombrar(m, nom, {"cargo": "ministro_suprema", "ini": 1000 + k, "clave": "ministro_suprema@%d" % (1000 + k), "motivo": "edad"}, x, {})
			n += (nom.st()["prog"] as Array).filter(func(p: Dictionary) -> bool: return String(p["tipo"]) == TIPO).size()
		tasa[nom.perfil_de(x)] = float(n) / 400.0
	_check(tasa.keys().size() == 3, "hay un candidato de cada perfil (%s)" % str(tasa))
	_check(float(tasa.get("independiente", 0)) > float(tasa.get("neutro", 0)) and float(tasa.get("neutro", 0)) > float(tasa.get("cercano", 0)) and float(tasa.get("cercano", 0)) > 0.0,
		"independiente > neutro > cercano > 0 (%s)" % str(tasa))
	m.cerrar()
