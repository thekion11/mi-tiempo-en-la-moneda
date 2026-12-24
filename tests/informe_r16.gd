extends SceneTree
## Informe (no es parte de la suite; ronda 16, 22-dic-2026): facciones del partido y Banco Central con bots. Juega mandatos completos y
## cuenta díscolos por semana, lealtad media por facción, quiebres, demandas, decisiones de tasa, expectativas, vacantes del Consejo,
## votaciones rechazadas y la aprobación final. Con «comparar» juega las mismas semillas sin los dos módulos.
## Con «gestor» el bot además usa las decisiones nuevas (escucha a la facción más baja, reunión trimestral con el Banco, nombra técnicos).
## Con «sin» juega solo sin los módulos (para ver la tasa y la inflación de referencia).
## Uso: godot --headless --path . -s tests/informe_r16.gd -- [partidas=6] [politicas=humano,codicioso] [comparar|gestor|sin] [módulos a quitar=facciones,banco_central]


func _init() -> void:
	var args := OS.get_cmdline_user_args()
	var n := int(args[0]) if args.size() > 0 and args[0].is_valid_int() else 6
	var pols := String(args[1]).split(",") if args.size() > 1 else PackedStringArray(["humano", "codicioso"])
	var modo := String(args[2]) if args.size() > 2 else ""
	var datos := Datos.cargar_todo()
	var sin := datos.duplicate()
	sin["leyes"] = (datos["leyes"] as Dictionary).duplicate()
	var quitar := String(args[3]).split(",") if args.size() > 3 else PackedStringArray(["facciones", "banco_central"])  # qué módulos quitar al comparar
	for k in quitar:
		(sin["leyes"] as Dictionary).erase(k)
	for pol in pols:
		var t := {"sem": 0, "disc_sem": 0, "disc_dip": 0, "disc_sen": 0, "lealtad": [0.0, 0.0, 0.0], "fase": {}, "rpm": [0, 0, 0], "exp": 0.0, "tasa": 0.0,
			"votos": 0, "rech": 0, "ap": 0.0, "ap_sin": 0.0, "rech_sin": 0, "votos_sin": 0, "infl": 0.0, "nom": {}, "fiscal": 0.0, "bajo": 0}
		for i in range(n):
			var m := _jugar(sin if modo == "sin" else datos, 9100 + i, pol, modo == "gestor", t)
			t["ap"] = float(t["ap"]) + m.estado.ind("aprobacion") / n
			_votos(m, t, "votos", "rech")
			if modo == "comparar":
				var m2 := _jugar(sin, 9100 + i, pol, false, {})
				t["ap_sin"] = float(t["ap_sin"]) + m2.estado.ind("aprobacion") / n
				_votos(m2, t, "votos_sin", "rech_sin")
		var s := float(maxi(1, int(t["sem"])))
		print("== %s%s (%d mandatos, %d semanas de gobierno) ==" % [pol, " gestor" if modo == "gestor" else "", n, int(t["sem"])])
		print("semanas con díscolos %.0f %%; díscolos medios diputados %.1f senadores %.1f" % [100.0 * float(t["disc_sem"]) / s, float(t["disc_dip"]) / s, float(t["disc_sen"]) / s])
		print("lealtad media doctrinaria %.1f pragmática %.1f territorial %.1f" % [float(t["lealtad"][0]) / s, float(t["lealtad"][1]) / s, float(t["lealtad"][2]) / s])
		print("hechos de facciones por mandato %s" % str((t["fase"] as Dictionary).keys().map(func(k: String) -> String: return "%s %.1f" % [k, float(t["fase"][k]) / n])))
		print("decisiones de tasa por mandato: suben %.1f, bajan %.1f, mantiene %.1f; expectativas medias %.2f; tasa media %.2f; inflación media %.2f" % [
			float(t["rpm"][0]) / n, float(t["rpm"][1]) / n, float(t["rpm"][2]) / n, float(t["exp"]) / s, float(t["tasa"]) / s, float(t["infl"]) / s])
		print("consejeros nombrados: %s; caja media %.1f; semanas con alguna facción bajo 45: %.0f %%" % [str(t["nom"]), float(t["fiscal"]) / s, 100.0 * float(t["bajo"]) / s])
		print("votaciones por mandato %.1f, rechazadas %.1f %%" % [float(t["votos"]) / n, 100.0 * float(t["rech"]) / maxf(1.0, float(t["votos"]))])
		print("aprobación final media %.1f" % float(t["ap"]))
		if modo == "comparar":
			print("sin los módulos: aprobación final %.1f; rechazadas %.1f %%" % [float(t["ap_sin"]), 100.0 * float(t["rech_sin"]) / maxf(1.0, float(t["votos_sin"]))])
	quit(0)


func _votos(m: MotorTurno, t: Dictionary, kv: String, kr: String) -> void:
	for a in m.estado.registro_acciones:
		if String(a["tipo"]) == "votacion" and String(a["etapa"]) == "gobierno":
			t[kv] = int(t[kv]) + 1
			if not bool(a["detalle"].get("aprobada", true)):
				t[kr] = int(t[kr]) + 1


func _gestor(m: MotorTurno) -> void:
	## Usa las decisiones nuevas como lo haría un jugador atento: escucha a la facción más baja, reunión con el Banco cuando se puede,
	## nombra técnicos, reconcilia tras un quiebre.
	var lista := m.mod.facc.lista()
	if not lista.is_empty():
		lista.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return float(a["l"]) < float(b["l"]))
		var f: Dictionary = lista[0]
		if int(f["quiebre"]) > 0:
			m.mod.facc.decidir(String(f["id"]), "reconciliar")
		elif float(f["l"]) < 50.0:
			if not bool(m.mod.facc.decidir(String(f["id"]), "escuchar")["ok"]) and float(f["l"]) < 40.0:
				m.mod.facc.decidir(String(f["id"]), "cargo")
	if m.mod.bc.verificar("reunion")["ok"]:
		m.mod.bc.decidir("reunion")
	for p in ["tecnico", "halcon", "paloma"]:
		if m.mod.bc.verificar("nombrar", p)["ok"]:
			m.mod.bc.decidir("nombrar", p)
			break


func _jugar(datos: Dictionary, semilla: int, pol: String, gestor: bool, t: Dictionary) -> MotorTurno:
	var rng := RandomNumberGenerator.new()
	rng.seed = semilla * 31 + 7
	var resp: Array[Dictionary] = []
	for p in datos["ideologia"]["preguntas"]:
		resp.append(p["opciones"][rng.randi_range(0, 2)])
	var partido := GeneradorPartido.construir_partido("Partido Prueba", "PRU", "metropolitana", resp, datos["ideologia"])
	var m := Partida.crear(datos, semilla, partido)
	var e := m.estado
	Bots.jugar_previa(m)
	for _s in range(int(datos["leyes"]["hemiciclo"]["semanas_campana"])):
		Bots.jugar_turno(m, pol, rng)
		m.terminar_turno()
	if not Bots.elegir(m, datos, pol, rng):
		return m
	while e.etapa == "gobierno":
		if gestor:
			_gestor(m)
		Bots.jugar_turno(m, pol, rng)
		if not t.is_empty():
			t["sem"] = int(t["sem"]) + 1
			var d := m.mod.facc.total_discolos()
			if d[0] + d[1] > 0:
				t["disc_sem"] = int(t["disc_sem"]) + 1
			t["disc_dip"] = int(t["disc_dip"]) + d[0]
			t["disc_sen"] = int(t["disc_sen"]) + d[1]
			var st := m.mod.facc.estado()
			if not st.is_empty():
				for i in range(3):
					t["lealtad"][i] += float(st["f"][i]["l"])
			t["exp"] = float(t["exp"]) + float(m.mod.bc.estado().get("exp", 0.0)) if not m.mod.bc.estado().is_empty() else float(t["exp"])
			t["tasa"] = float(t["tasa"]) + m.economia.valor("tasa")
			t["infl"] = float(t["infl"]) + m.economia.valor("inflacion")
			t["fiscal"] = float(t["fiscal"]) + e.ind("fiscal")
			if not st.is_empty() and (st["f"] as Array).any(func(f: Dictionary) -> bool: return float(f["l"]) < 45.0):
				t["bajo"] = int(t["bajo"]) + 1
		m.terminar_turno()
	if not t.is_empty():
		for a in e.registro_acciones:
			var tipo := String(a["tipo"])
			if tipo == "faccion":
				var f := String(a["detalle"]["fase"])
				t["fase"][f] = int(t["fase"].get(f, 0)) + 1
			elif tipo == "banco_central":
				var f := String(a["detalle"]["fase"])
				if f == "rpm":
					var p := float(a["detalle"]["paso"])
					t["rpm"][0 if p > 0.0 else (1 if p < 0.0 else 2)] += 1
				elif f == "nombrar":
					var k := "%s_%s" % [a["detalle"]["perfil"], "ok" if bool(a["detalle"]["ok"]) else "rechazo"]
					t["nom"][k] = int(t["nom"].get(k, 0)) + 1
				else:
					t["fase"]["bc_" + f] = int(t["fase"].get("bc_" + f, 0)) + 1
	return m
