extends SceneTree
## Medición de equilibrio (no es parte de la suite): por política y dificultad, victoria, crisis, aprobación, caja,
## tasa de aprobación del Congreso (total y según la composición) y uso de delegación, internos y redes.
## Uso: godot --headless --path . -s tests/medir_equilibrio.gd -- <partidas> <política,política> [dificultad] [semilla_base] [{"seccion.clave": valor}]
## Imprime una línea «EQ|» por política, fácil de leer con grep.


static func partida(datos: Dictionary, semilla: int, pol: String, dif: String, acc: Dictionary) -> MotorTurno:
	## Como Bots.partida_completa, pero cuenta las votaciones del gobierno según si había mayoría propia en la semana.
	var rng := RandomNumberGenerator.new()
	rng.seed = semilla * 31 + 7
	var respuestas: Array[Dictionary] = []
	for p in datos["ideologia"]["preguntas"]:
		respuestas.append(p["opciones"][rng.randi_range(0, 2)])
	var partido := GeneradorPartido.construir_partido("Partido Prueba", "PRU", "metropolitana", respuestas, datos["ideologia"])
	if dif != "":
		partido["dificultad"] = dif
	var m := Partida.crear(datos, semilla, partido)
	var est := m.estado
	Bots.jugar_previa(m)
	for _s in range(int(datos["leyes"]["hemiciclo"]["semanas_campana"])):
		Bots.jugar_turno(m, pol, rng)
		m.terminar_turno()
	if not Bots.elegir(m, datos, pol, rng):
		return m
	while est.etapa == "gobierno":
		var comp := m.legal.composicion(est, true)
		var cuota := float(comp["propios"]) / float(comp["total"])
		var bloque := "fuerte" if cuota >= 0.4 else ("media" if cuota >= 0.25 else "debil")
		var coal := int(est.apoyo_coalicion["camara"]) > 0
		var n0 := est.registro_acciones.size()
		Bots.jugar_turno(m, pol, rng)
		m.terminar_turno()
		for k in range(n0, est.registro_acciones.size()):
			var r: Dictionary = est.registro_acciones[k]
			if String(r["tipo"]) != "votacion":
				continue
			var ok := bool(r["detalle"]["aprobada"])
			var clave := bloque
			acc["v_" + clave] = int(acc.get("v_" + clave, 0)) + 1
			acc["ok_" + clave] = int(acc.get("ok_" + clave, 0)) + (1 if ok else 0)
			var cc := "coal" if coal else "solo"
			acc["v_" + cc] = int(acc.get("v_" + cc, 0)) + 1
			acc["ok_" + cc] = int(acc.get("ok_" + cc, 0)) + (1 if ok else 0)
	return m


static func _aplicar(datos: Dictionary, cambios: Dictionary) -> Dictionary:
	## Copia de los datos con rutas «a.b.c» de data/leyes.json reemplazadas (a cualquier profundidad).
	var d := datos.duplicate(false)
	d["leyes"] = datos["leyes"].duplicate(true)
	for ruta in cambios.keys():
		var partes: PackedStringArray = String(ruta).split(".")
		var nodo: Dictionary = d["leyes"]
		for k in range(partes.size() - 1):
			nodo = nodo[partes[k]]
		nodo[partes[partes.size() - 1]] = cambios[ruta]
	return d


func _init() -> void:
	var a := OS.get_cmdline_user_args()
	var n := int(a[0]) if a.size() > 0 else 20
	var pols: PackedStringArray = String(a[1] if a.size() > 1 else "humano").split(",")
	var dif := String(a[2]) if a.size() > 2 else "normal"
	var base := int(a[3]) if a.size() > 3 else 5000
	var datos := Datos.cargar_todo()
	if a.size() > 4:  # sobrescrituras de data/leyes.json para comparar variantes: {"seccion.clave": valor}
		datos = _aplicar(datos, JSON.parse_string(a[4]))
	for pol in pols:
		var gana := 0
		var crisis := 0
		var ap: Array[float] = []
		var fis: Array[float] = []
		var pts: Array[int] = []
		var acc := {}
		var vot := 0
		var vok := 0
		var cuentas := {}
		var t0 := Time.get_ticks_msec()
		for i in range(n):
			var m := partida(datos, base + i, pol, dif, acc)
			var e := m.estado
			for r in e.registro_acciones:
				var t := String(r["tipo"])
				if t == "votacion" and String(r["etapa"]) == "gobierno":
					vot += 1
					if bool(r["detalle"]["aprobada"]):
						vok += 1
				elif t in ["carta", "red", "internos", "delegacion"]:
					if t == "carta" and r["detalle"].get("delegada") == true:
						cuentas["delegadas"] = int(cuentas.get("delegadas", 0)) + 1
			if e.etapa != "derrota_electoral":
				gana += 1
				ap.append(e.ind("aprobacion"))
				fis.append(e.ind("fiscal"))
				if e.etapa == "crisis":
					crisis += 1
				if e.etapa == "fin_mandato":
					pts.append(int(e.resultado_final["puntaje"]))
			m.cerrar()
		ap.sort()
		fis.sort()
		pts.sort()
		var med := func(lista: Array) -> float: return float(lista[lista.size() / 2]) if not lista.is_empty() else -1.0
		var tasa := func(k: String) -> String:
			var v := int(acc.get("v_" + k, 0))
			return "%.0f%% (%d)" % [100.0 * int(acc.get("ok_" + k, 0)) / maxf(1.0, float(v)), v]
		print("EQ|%s|%s|n=%d|gana=%.0f%%|crisis=%.0f%%|aprob_med=%.1f|fiscal_med=%.1f|puntaje_med=%d|congreso=%.1f%% (%.1f/partida)|bancada>=40%%=%s|25-40%%=%s|<25%%=%s|con_coalicion=%s|sin_coalicion=%s|delegadas/partida=%.1f|ms=%d" % [
			pol, dif, n, 100.0 * gana / n, 100.0 * crisis / maxf(1.0, float(gana)), med.call(ap), med.call(fis), int(med.call(pts)),
			100.0 * vok / maxf(1.0, float(vot)), float(vot) / n, tasa.call("fuerte"), tasa.call("media"), tasa.call("debil"), tasa.call("coal"), tasa.call("solo"),
			float(cuentas.get("delegadas", 0)) / n, (Time.get_ticks_msec() - t0) / n])
	quit(0)
