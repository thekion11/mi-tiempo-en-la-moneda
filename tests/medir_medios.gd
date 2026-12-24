extends SceneTree
## Medición de los medios interactivos (docs/DECISIONES.md › «Medios interactivos»): las mismas semillas con el bot «codicioso», sin tocar los
## medios (las filtraciones vencen solas) y con un uso razonable de ellos (réplica si la probabilidad es buena, explicar o desmentir según la
## solidez de la fuente, avisaje cada 4 semanas al medio más lejano sin escrutinio). Debe cambiar resultados sin dominar. No es una prueba.
## Uso: godot --headless --path . -s tests/medir_medios.gd -- [semillas] [semilla_inicial] [modo: nada, todo, fil, rep o avi]


func _init() -> void:
	var a := OS.get_cmdline_user_args()
	var n := int(a[0]) if a.size() > 0 else 12
	var s0 := int(a[1]) if a.size() > 1 else 500
	var datos := Datos.cargar_todo()
	var modos: Array = [a[2]] if a.size() > 2 else ["nada", "todo"]
	for usar in modos:
		var t := {"partidas": 0, "gobierno": 0, "fin": 0, "aprob": 0.0, "puntaje": 0.0, "semanas": 0.0, "acciones": 0, "relacion": 0.0, "fil": 0}
		for i in range(n):
			var m := _partida(datos, s0 + i, usar, t)
			if m == null:
				t["partidas"] += 1
				continue
			t["partidas"] += 1
			t["gobierno"] += 1
			t["fin"] += 1 if m.estado.etapa == "fin_mandato" else 0
			t["aprob"] += m.estado.ind("aprobacion")
			t["puntaje"] += float(m.estado.resultado_final.get("puntaje", 0))
			t["semanas"] += m.estado.turno_actual
			var r := 0.0
			for md in m.mod.prensa.cfg().get("medios", []):
				r += m.mod.medios.relacion(String(md["id"]))
			t["relacion"] += r / maxf(1.0, float((m.mod.prensa.cfg().get("medios", []) as Array).size()))
			m.cerrar()
		var g := maxf(1.0, float(t["gobierno"]))
		print("MEDIOS %s: gobiernos %d/%d · terminan el mandato %d · aprobación final %.2f · puntaje %.1f · semanas %.1f · relación media %.1f · acciones %.1f por gobierno · filtraciones %.1f" % [
			usar, t["gobierno"], t["partidas"], t["fin"], t["aprob"] / g, t["puntaje"] / g, t["semanas"] / g, t["relacion"] / g,
			float(t["acciones"]) / g, float(t["fil"]) / g])
	quit()


func _partida(datos: Dictionary, semilla: int, usar: String, t: Dictionary) -> MotorTurno:
	var rng := RandomNumberGenerator.new()
	rng.seed = semilla * 31 + 7
	var resp: Array[Dictionary] = []
	for p in datos["ideologia"]["preguntas"]:
		resp.append(p["opciones"][rng.randi_range(0, 2)])
	var m := Partida.crear(datos, semilla, GeneradorPartido.construir_partido("Partido Prueba", "PRU", "metropolitana", resp, datos["ideologia"]))
	Bots.jugar_previa(m)
	for _s in range(int(datos["leyes"]["hemiciclo"]["semanas_campana"])):
		Bots.jugar_turno(m, "codicioso", rng)
		m.terminar_turno()
	if not Bots.elegir(m, datos, "codicioso", rng):
		m.cerrar()
		return null
	var vista := -1
	while m.estado.etapa == "gobierno":
		var f := m.mod.medios.filtracion()
		if not f.is_empty() and int(f["s"]) != vista:
			vista = int(f["s"])
			t["fil"] += 1
		if usar != "nada":
			t["acciones"] += _medios(m, usar)
		Bots.jugar_turno(m, "codicioso", rng)
		m.terminar_turno()
	return m


func _medios(m: MotorTurno, modo: String) -> int:
	## Uso razonable de los medios por una persona que lee lo que la pantalla muestra (nunca la verdad de la filtración).
	var hechas := 0
	var f := m.mod.medios.filtracion()
	if modo in ["todo", "fil"] and not f.is_empty() and String(f["r"]) == "":
		var op := "desmentir" if String(f["sol"]) == "baja" else "explicar"
		if bool(m.mod.medios.responder(op).get("ok", false)):
			hechas += 1
	var ed := m.mod.prensa.ultima()
	if modo in ["todo", "rep"] and not ed.is_empty():
		for tit in m.mod.prensa.titulares(ed):
			var v := m.mod.medios.replica_vista(String(tit["medio"]))
			if bool(v["ok"]) and float(v["prob"]) >= 0.5 and bool(m.mod.medios.replicar(String(tit["medio"])).get("ok", false)):
				hechas += 1
	if modo in ["todo", "avi"] and m.estado.turno_actual % 4 == 0:
		var lejos := ""
		var menor := 1.0e9
		for md in m.mod.prensa.cfg().get("medios", []):
			var id := String(md["id"])
			var va := m.mod.medios.avisaje_vista(id)
			if bool(va["ok"]) and not bool(va["escrutinio"]) and m.mod.medios.relacion(id) < menor:
				menor = m.mod.medios.relacion(id)
				lejos = id
		if lejos != "" and bool(m.mod.medios.avisar(lejos).get("ok", false)):
			hechas += 1
	return hechas
