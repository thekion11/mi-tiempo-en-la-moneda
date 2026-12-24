extends SceneTree
## Informe (no es parte de la suite; ronda 17, 22-dic-2026): tabla del Congreso, glosas, ecos con memoria y foco de la semana, medidos
## con bots antes y después. Juega mandatos completos y cuenta, por semana de gobierno: decisiones de pantalla, foco ofrecido y tomado,
## semanas sin ninguna decisión; votaciones, rechazos y proyectos archivados en comisión (fracaso legislativo); ecos de cartas y cuántos
## repiten un texto ya visto en el mismo mandato; congelamientos, indicaciones, urgencias, postergaciones por la tabla y glosas.
## Corre igual en la rama base (sin los módulos nuevos): lo que no existe cuenta 0.
## «gestor» usa las decisiones nuevas (indicaciones o urgencia en los congelados, foco en el tema más bajo, glosas con caja).
## Uso: godot --headless --path . -s tests/informe_r17.gd -- [partidas=6] [politicas=humano,codicioso] [gestor]


func _init() -> void:
	var args := OS.get_cmdline_user_args()
	var n := int(args[0]) if args.size() > 0 and args[0].is_valid_int() else 6
	var pols := String(args[1]).split(",") if args.size() > 1 else PackedStringArray(["humano", "codicioso"])
	var gestor := args.size() > 2 and String(args[2]) == "gestor"
	var datos := Datos.cargar_todo()
	for pol in pols:
		var t := {"sem": 0, "dec": 0, "sin_pantalla": 0, "sin_nada": 0, "foco_of": 0, "foco_tom": 0, "votos": 0, "rech": 0, "arch": 0,
			"ecos": 0, "ecos_rep": 0, "ecos_id_rep": 0, "acc": {}, "ap": 0.0, "mandatos": 0}
		for i in range(n):
			_partida(datos, 9100 + i, pol, gestor, t)
		var s := float(maxi(1, int(t["sem"])))
		var mn := float(maxi(1, int(t["mandatos"])))
		print("== %s%s (%d mandatos, %d semanas de gobierno) ==" % [pol, " gestor" if gestor else "", int(t["mandatos"]), int(t["sem"])])
		print("decisiones de pantalla por semana %.2f; semanas sin decisión de pantalla %.0f %%; foco ofrecido %.0f %% y tomado %.0f %% de las semanas; semanas sin ninguna decisión %.0f %%" % [
			float(t["dec"]) / s, 100.0 * float(t["sin_pantalla"]) / s, 100.0 * float(t["foco_of"]) / s, 100.0 * float(t["foco_tom"]) / s, 100.0 * float(t["sin_nada"]) / s])
		var fall := int(t["rech"]) + int(t["arch"])
		print("votaciones por mandato %.1f; rechazadas %.1f %%; archivadas en comisión %.1f por mandato; fracaso legislativo %.1f %%" % [float(t["votos"]) / mn,
			100.0 * float(t["rech"]) / maxf(1.0, float(t["votos"])), float(t["arch"]) / mn, 100.0 * float(fall) / maxf(1.0, float(int(t["votos"]) + int(t["arch"])))])
		print("ecos de cartas por mandato %.1f; con un texto ya visto en el mandato %.1f (%.0f %%); con un id ya visto %.1f" % [float(t["ecos"]) / mn, float(t["ecos_rep"]) / mn,
			100.0 * float(t["ecos_rep"]) / maxf(1.0, float(t["ecos"])), float(t["ecos_id_rep"]) / mn])
		var acc: Dictionary = t["acc"]
		var ks: Array = acc.keys()
		ks.sort()
		print("tabla, glosas y foco por mandato: %s" % str(ks.map(func(k: String) -> String: return "%s %.1f" % [k, float(acc[k]) / mn])))
		print("aprobación final media %.1f" % (float(t["ap"]) / mn))
	quit(0)


func _partida(datos: Dictionary, semilla: int, pol: String, gestor: bool, t: Dictionary) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = semilla * 31 + 7
	var r2 := RandomNumberGenerator.new()  # azar del bot para el foco (no toca el del motor ni el de las cartas)
	r2.seed = semilla * 17 + 3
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
		return
	t["mandatos"] = int(t["mandatos"]) + 1
	var textos := {}
	var ids := {}
	var desde := e.registro_acciones.size()
	var fm: Variant = m.mod.get("foco")  # null en la rama base
	while e.etapa == "gobierno":
		t["sem"] = int(t["sem"]) + 1
		var dec := 0
		for ev in m.ultimos_eventos:
			var id := String(ev.get("id", ""))
			if ev.has("opciones") and not (ev["opciones"] as Array).is_empty():
				dec += 1
			if id.begins_with("dif_"):
				t["ecos"] = int(t["ecos"]) + 1
				var k := "%s|%s" % [id, String(ev.get("descripcion", ""))]
				if textos.has(k):
					t["ecos_rep"] = int(t["ecos_rep"]) + 1
				if ids.has(id):
					t["ecos_id_rep"] = int(t["ecos_id_rep"]) + 1
				textos[k] = true
				ids[id] = true
		if not m.mod.sala.pendiente().is_empty():
			dec += 1
		t["dec"] = int(t["dec"]) + dec
		if dec == 0:
			t["sin_pantalla"] = int(t["sin_pantalla"]) + 1
		var foco := false
		if fm != null and fm.ofrecido():
			t["foco_of"] = int(t["foco_of"]) + 1
			if gestor or pol == "codicioso" or r2.randf() < 0.7:
				foco = bool(fm.elegir(fm.sugerido())["ok"])
		if foco:
			t["foco_tom"] = int(t["foco_tom"]) + 1
		if dec == 0 and not foco:
			t["sin_nada"] = int(t["sin_nada"]) + 1
		if fm != null and gestor:
			_gestionar(m)
		Bots.jugar_turno(m, pol, rng)
		m.terminar_turno()
	t["ap"] = float(t["ap"]) + e.ind("aprobacion")
	for k in range(desde, e.registro_acciones.size()):
		var a: Dictionary = e.registro_acciones[k]
		var tipo := String(a["tipo"])
		if tipo == "votacion":
			t["votos"] = int(t["votos"]) + 1
			if not bool((a["detalle"] as Dictionary).get("aprobada", true)):
				t["rech"] = int(t["rech"]) + 1
		elif tipo == "tabla" or tipo == "glosa" or tipo == "foco":
			var acc := "%s_%s" % [tipo, String((a["detalle"] as Dictionary).get("accion", ""))]
			t["acc"][acc] = int(t["acc"].get(acc, 0)) + 1
			if acc == "tabla_archivo":
				t["arch"] = int(t["arch"]) + 1


func _gestionar(m: MotorTurno) -> void:
	## Bot «gestor»: responde los congelados (indicaciones si el recorte es aceptable, si no urgencia suma con capital) y acepta glosas con caja.
	if m.mod.ley_presupuestos.pendiente() and m.mod.debate_lp.actual().is_empty():  # abre el debate (la interfaz lo hace así) para que haya glosas
		m.mod.debate_lp.decidir("abrir", "neutro", "recomendado")
	var tb: Variant = m.mod.get("tabla")
	var gl: Variant = m.mod.get("glosas")
	for p in tb.en_comision():
		if not bool(p["congelado"]):
			continue
		var cid := String(p["carta_id"])
		if not bool(tb.decidir("indicaciones", cid)["ok"]):
			tb.decidir("urgencia", cid, "suma")
	for g in gl.ofertas():
		if m.estado.ind("fiscal") > 20.0 and String(g["estado"]) == "":
			gl.decidir("aceptar", String(g["bancada"]))
