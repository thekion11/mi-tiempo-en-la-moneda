extends SceneTree
## R2-editor (23-dic-2026): mide cuánto cambia cada escenario de muestra frente a la partida base (chile_2025, que es el juego tal cual),
## jugando desde el gobierno con un bot, 208 semanas. Imprime una línea «MUESTRA|id|semilla|aprobación|leyes aprobadas|votaciones» por partida.
## Uso: godot --headless --path . -s tests/medir_muestras.gd -- [política] [semillas separadas por coma] [ids separados por coma o «todos»] [escribir]
## (por omisión: experto, 13,7 y los 7 escenarios de data/escenarios/). Con «escribir» guarda la dificultad medida (promedio de las
## semillas) en data/escenarios/medidas.json, que leen la ficha y la lista (DificultadEscenario y tools/ficha_escenario.py; después
## corre python3 tools/ficha_escenario.py --escribir). La tabla del repositorio se midió con la política «humano» y las semillas 13,7,21.
## Con «epocas» en lugar de los ids juega cada gobierno de las épocas (Epoca.a_escenario, hasta que termine el mandato) y, con «escribir»,
## guarda su nivel en la sección «gobiernos» de medidas.json (la tarjeta de cada gobierno lo muestra; DificultadEscenario.de_gobierno).
## Las épocas cambian con su contenido: vuelve a medirlas después de tocar data/epocas/.

const RUTA := "res://data/escenarios/medidas.json"
const UMBRALES := [[50.0, "facil"], [35.0, "normal"], [20.0, "dificil"]]  # aprobación final media del bot: desde aquí, ese nivel; bajo el último, muy difícil
const IDS := ["chile_2025", "dos_bloques", "congreso_fragmentado", "sin_el_centro", "presidente_sin_mayoria", "coalicion_siete", "regiones_primero"]


static func partido(datos: Dictionary, esc: Variant) -> Dictionary:
	var respuestas: Array[Dictionary] = []
	for p in datos["ideologia"]["preguntas"]:
		respuestas.append(p["opciones"][1])
	var pa := GeneradorPartido.construir_partido("Partido Prueba", "PRU", "metropolitana", respuestas, datos["ideologia"])
	if esc != null:
		pa["escenario"] = esc
	return pa


static func jugar(datos: Dictionary, esc: Dictionary, semilla: int, politica: String, tope: int = 208) -> Dictionary:
	## Juega el escenario desde el gobierno y devuelve {aprob, leyes, votos, semanas}.
	var e := esc.duplicate(true)
	e["inicio"] = "gobierno"
	var m := Partida.crear(datos, semilla, partido(datos, e))
	var est := m.estado
	m.elegir_gabinete(est.gabinete.duplicate())
	var rng := RandomNumberGenerator.new()
	rng.seed = semilla
	var n := 0
	for _s in range(tope):
		if not (est.etapa in MotorTurno.ETAPAS_JUEGO):
			break
		Bots.jugar_turno(m, politica, rng)
		m.terminar_turno()
		n += 1
	var ok := 0
	var votos := 0
	for r in est.registro_acciones:
		if String(r.get("tipo", "")) == "votacion":
			votos += 1
			var dd: Variant = r.get("detalle")
			if dd is Dictionary and bool((dd as Dictionary).get("aprobada", false)):
				ok += 1
	return {"aprob": float(est.indicadores["aprobacion"]), "leyes": ok, "votos": votos, "semanas": n}


func _init() -> void:
	var args := OS.get_cmdline_user_args()
	var politica := args[0] if args.size() > 0 else "experto"
	var semillas: Array = (args[1] if args.size() > 1 else "13,7").split(",")
	var ids: Array = (args[2] as String).split(",") if args.size() > 2 and args[2] != "todos" else IDS
	var escribir := args.size() > 3 and args[3] == "escribir"
	var datos := Datos.cargar_todo()
	if args.size() > 2 and args[2] == "epocas":
		_epocas(datos, politica, semillas, escribir)
		quit(0)
		return
	var suma := {}
	for s in semillas:
		for id in ids:
			var esc: Dictionary = Datos.leer_json("res://data/escenarios/%s.json" % id)
			var r := jugar(datos, esc, int(s), politica)
			print("MUESTRA|%s|%s|%d|aprob=%.1f|leyes=%d|votos=%d|sem=%d" % [id, politica, int(s), float(r["aprob"]), int(r["leyes"]), int(r["votos"]), int(r["semanas"])])
			var t: Array = suma.get(id, [0.0, 0.0, 0])
			suma[id] = [float(t[0]) + float(r["aprob"]), float(t[1]) + 100.0 * float(r["leyes"]) / maxf(1.0, float(r["votos"])), int(t[2]) + 1]
	if escribir:
		var tabla := {}
		for id in suma:
			var a := float(suma[id][0]) / float(suma[id][2])
			tabla[id] = {"nivel": nivel(a), "aprobacion": roundi(a), "leyes_pct": roundi(float(suma[id][1]) / float(suma[id][2]))}
		var doc := _doc()
		doc.merge({"nota": "R2-editor (23-dic-2026): dificultad medida de los escenarios del juego con tests/medir_muestras.gd (política %s, semillas %s, desde el gobierno, 208 semanas): aprobación final media y porcentaje de leyes aprobadas; nivel fácil desde 50, normal desde 35, difícil desde 20 y muy difícil bajo 20. La leen game/componentes/dificultad_escenario.gd y tools/ficha_escenario.py. No es balance: no entra en la huella de los datos." % [politica, ",".join(semillas)], "escenarios": tabla}, true)
		_guardar(doc)
	quit(0)


static func nivel(aprob: float) -> String:
	for u in UMBRALES:
		if aprob >= float(u[0]):
			return String(u[1])
	return "muy_dificil"


static func _doc() -> Dictionary:
	var v: Variant = Datos.leer_json(RUTA) if FileAccess.file_exists(RUTA) else {}
	return v if v is Dictionary else {}


static func _guardar(doc: Dictionary) -> void:
	var f := FileAccess.open(ProjectSettings.globalize_path(RUTA), FileAccess.WRITE)
	f.store_string(JSON.stringify(doc, "  ", true))
	f.close()
	print("escrito ", RUTA)


static func _epocas(datos: Dictionary, politica: String, semillas: Array, escribir: bool) -> void:
	## Cada gobierno de las épocas, desde su inicio hasta que termina el mandato (tope de 10 años de semanas).
	var tabla := {}
	for ep in Epoca.indice().get("epocas", []):
		var paquete := Epoca.cargar(String(ep["id"]))
		for g in ep.get("gobiernos", []):
			var gid := String(g["id"])
			var esc := Epoca.a_escenario(datos, paquete, gid)
			if not Escenario.errores(esc, datos).is_empty():
				continue
			var suma := 0.0
			for s in semillas:
				var r := jugar(datos, esc, int(s), politica, 520)
				suma += float(r["aprob"])
				print("GOBIERNO|%s|%s|%d|aprob=%.1f|leyes=%d|votos=%d|sem=%d" % [gid, politica, int(s), float(r["aprob"]), int(r["leyes"]), int(r["votos"]), int(r["semanas"])])
			var a := suma / float(semillas.size())
			tabla[gid] = {"nivel": nivel(a), "aprobacion": roundi(a)}
	if escribir:
		var doc := _doc()
		doc["gobiernos"] = tabla
		doc["nota_gobiernos"] = "Gobiernos de las épocas medidos con la política %s, semillas %s, desde el inicio del gobierno hasta el fin del mandato; mismos niveles." % [politica, ",".join(semillas)]
		_guardar(doc)
