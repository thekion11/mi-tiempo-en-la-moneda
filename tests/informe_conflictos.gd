extends SceneTree
## Informe (no es parte de la suite): ¿cuántas movilizaciones de gremios y casos de corrupción trae un mandato y cómo terminan? (dueño,
## 16-dic-2026, «Súmalas todas»: paros y marchas por leyes que golpean a un gremio; casos de corrupción con decisión). Juega partidas
## completas con bots y cuenta, por política: movilizaciones abiertas (por gremio y por ley aprobada o en trámite), fase máxima, cómo
## terminaron; casos abiertos (por escándalo o por sorteo), respuestas y cómo terminaron.
## Con un tercer argumento «comparar» juega además las mismas semillas sin los dos módulos y da la aprobación media al final de cada una.
## Uso: godot --headless --path . -s tests/informe_conflictos.gd -- [partidas=10] [politicas=humano,codicioso,azar] [comparar]


func _init() -> void:
	var args := OS.get_cmdline_user_args()
	var n := int(args[0]) if args.size() > 0 and args[0].is_valid_int() else 10
	var pols := String(args[1]).split(",") if args.size() > 1 else PackedStringArray(["humano", "codicioso", "azar"])
	var datos := Datos.cargar_todo()
	var sin := datos.duplicate()
	sin["leyes"] = (datos["leyes"] as Dictionary).duplicate()
	(sin["leyes"] as Dictionary).erase("movilizaciones")
	(sin["leyes"] as Dictionary).erase("casos_corrupcion")
	var comparar := args.size() > 2 and args[2] == "comparar"
	for pol in pols:
		var t := {"sem": 0, "mov": 0, "mov_tram": 0, "gremios": {}, "fase": [0, 0, 0], "fin": {}, "resp": {}, "casos": 0, "origen": {}, "caso_fin": {},
			"caso_resp": {}, "seg": {}, "esc_min": 0, "arco_esc": 0}
		var ap := [0.0, 0.0]
		for i in range(n):
			var m := Bots.partida_completa(datos, 8100 + i, pol)
			_contar(m, t)
			ap[0] += m.estado.ind("aprobacion") / n
			if comparar:
				ap[1] += Bots.partida_completa(sin, 8100 + i, pol).estado.ind("aprobacion") / n
		if comparar:
			print("aprobación final media con conflictos %.1f, sin ellos %.1f" % [ap[0], ap[1]])
		print("== %s (%d partidas, %d semanas de gobierno) ==" % [pol, n, int(t["sem"])])
		print("movilizaciones: %d (%.1f por mandato; %d por ley en trámite) gremios %s" % [int(t["mov"]), float(t["mov"]) / n, int(t["mov_tram"]), str(t["gremios"])])
		print("  fase máxima marcha/paro/nacional: %s  fin: %s  respuestas: %s" % [str(t["fase"]), str(t["fin"]), str(t["resp"])])
		print("casos: %d (%.1f por mandato) origen %s  respuestas %s  cierre %s  seguimientos %s" % [int(t["casos"]), float(t["casos"]) / n, str(t["origen"]),
			str(t["caso_resp"]), str(t["caso_fin"]), str(t["seg"])])
		print("  escándalos de ministros registrados: %d  arcos de escándalo abiertos: %d" % [int(t["esc_min"]), int(t["arco_esc"])])
	quit(0)


func _sumar(d: Dictionary, k: String) -> void:
	d[k] = int(d.get(k, 0)) + 1


func _contar(m: MotorTurno, t: Dictionary) -> void:
	var fase_mov := -1
	for a in m.estado.registro_acciones:
		var d: Dictionary = a["detalle"]
		if String(a["etapa"]) == "gobierno" and String(a["tipo"]) == "cierre_turno":
			t["sem"] = int(t["sem"]) + 1
		match String(a["tipo"]):
			"movilizacion":
				match String(d.get("fase", "")):
					"abre":
						t["mov"] = int(t["mov"]) + 1
						if String(d.get("ley", "")) == "tramite":
							t["mov_tram"] = int(t["mov_tram"]) + 1
						_sumar(t["gremios"], String(d["g"]))
						fase_mov = 0
					"escala":
						fase_mov = int(d["nivel"])
					"respuesta":
						_sumar(t["resp"], String(d["opcion"]))
					"fin":
						_sumar(t["fin"], String(d["como"]))
						t["fase"][maxi(0, fase_mov)] += 1
			"caso_corrupcion":
				match String(d.get("fase", "")):
					"abre":
						t["casos"] = int(t["casos"]) + 1
						_sumar(t["origen"], String(d["origen"]))
					"respuesta":
						_sumar(t["caso_resp"], String(d["opcion"]))
					"cierra":
						_sumar(t["caso_fin"], String(d["como"]))
					_:
						_sumar(t["seg"], String(d["fase"]))
			"escandalo_ministro":
				t["esc_min"] = int(t["esc_min"]) + 1
			"personaje_arco":
				if String(d.get("fase", "")) == "abre" and String(d.get("arco", "")) == "escandalo":
					t["arco_esc"] = int(t["arco_esc"]) + 1
