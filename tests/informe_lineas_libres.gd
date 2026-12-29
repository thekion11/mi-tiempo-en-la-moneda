extends SceneTree
## Medición (no es una prueba): el mismo bot con y sin construcción libre, con las mismas semillas. Compara la aprobación media y final, la
## caja y la legitimidad del camino «llenar la ciudad de líneas» para ver que no regala el gobierno.
## Uso: godot --headless --path . -s tests/informe_lineas_libres.gd -- <primera semilla> <cuántas> [política] [modos separados por coma]
func _init() -> void:
	var a := OS.get_cmdline_user_args()
	var ini := int(a[0]) if a.size() > 0 else 1
	var n := int(a[1]) if a.size() > 1 else 4
	var pol := a[2] if a.size() > 2 else "codicioso"
	var datos := Datos.cargar_todo()
	for modo in (a[3].split(",") if a.size() > 3 else ["sin", "criterio", "a_destajo"]):
		for s in range(ini, ini + n):
			_jugar(datos, s, pol, modo)
	quit()


func _jugar(datos: Dictionary, s: int, pol: String, modo: String) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = s * 31 + 7
	var resp: Array[Dictionary] = []
	for p in datos["ideologia"]["preguntas"]:
		resp.append(p["opciones"][1])
	var m := Partida.crear(datos, s, GeneradorPartido.construir_partido("P", "P", "metropolitana", resp, datos["ideologia"]))
	Bots.jugar_previa(m)
	for _i in range(int(datos["leyes"]["hemiciclo"]["semanas_campana"])):
		Bots.jugar_turno(m, "codicioso", rng)
		m.terminar_turno()
	if not Bots.elegir(m, datos, "codicioso", rng):
		return
	var suma := 0.0
	var semanas := 0
	var caja := 0.0
	while m.estado.etapa == "gobierno" and semanas < 230:
		if modo == "criterio" and m.mod.lineas.en_obras() < 3:
			AyudaLineas.construir(m, 5.0)
		elif modo == "a_destajo":
			AyudaLineas.construir(m, 1.0)
		Bots.jugar_turno(m, pol, rng)
		m.terminar_turno()
		semanas += 1
		suma += m.estado.ind("aprobacion")
		caja += m.estado.ind("fiscal")
	print("FILA|%s|%d|%d|%.1f|%.1f|%.1f|%d|%d|%s" % [modo, s, semanas, suma / maxi(1, semanas), m.estado.ind("aprobacion"), caja / maxi(1, semanas), m.estado.lineas_jugador.size(), m.estado.obras_terminadas.size(), m.estado.etapa])
