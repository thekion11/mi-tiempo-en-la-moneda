extends SceneTree
## Genera la partida guardada de muestra del año 3 (lista de cambios para el Fondo Audiovisual, punto 2): un bot de pruebas (tests/bots.gd)
## juega con semilla fija la etapa previa, la campaña, la elección y el gobierno hasta el comienzo de la semana `semana` de gobierno (año 3 del
## mandato = semanas 105 a 156) y escribe el guardado con el formato de siempre (docs/FORMATO_GUARDADO.md) en res://muestras/partida_anio3.json.
## Es determinista: con los mismos datos y argumentos sale el mismo archivo. Si con una semilla el bot pierde la elección o el gobierno termina
## antes, prueba la siguiente (hasta `intentos`). Cualquier cambio en data/ cambia la huella y deja la muestra inservible: vuelve a correrlo
## (lo vigila tests/test_partida_muestra.gd).
## Uso: godot --headless --path . -s tools/generar_muestra.gd -- [semana=128] [semilla0=2028] [politica=completo] [intentos=40]

const SALIDA := "res://muestras/partida_anio3.json"


func _init() -> void:
	var a := OS.get_cmdline_user_args()
	var semana := int(a[0]) if a.size() > 0 else 128
	var s0 := int(a[1]) if a.size() > 1 else 2028
	var politica := String(a[2]) if a.size() > 2 else "completo"
	var intentos := int(a[3]) if a.size() > 3 else 40
	var d := Datos.cargar_todo()
	var huella := Datos.huella_rapida(d)
	for i in range(intentos):
		var m := _jugar(d, s0 + i, semana, politica)
		if m == null:
			print("semilla %d: no llegó a la semana %d de gobierno" % [s0 + i, semana])
			continue
		var texto := m.estado.exportar_json(huella)
		var f := FileAccess.open(SALIDA, FileAccess.WRITE)
		if f == null:
			push_error("No se pudo escribir %s" % SALIDA)
			quit(1)
			return
		f.store_string(texto)
		f.close()
		var e := m.estado
		print("MUESTRA OK: semilla %d, politica %s, semana %d de gobierno (año %d), aprobación %.1f, %d entradas, huella %s, %d bytes -> %s" % [
				s0 + i, politica, e.turno_actual, ceili(e.turno_actual / 52.0), e.ind("aprobacion"), e.entradas.size(), huella, texto.length(), SALIDA])
		m.cerrar()
		quit(0)
		return
	push_error("Ninguna semilla llegó a la semana %d de gobierno" % semana)
	quit(1)


static func partido_muestra(d: Dictionary) -> Dictionary:
	## El mismo partido por defecto de «Partida rápida» (Main._repetir_ultima), con la etapa previa y la semana del partido de una partida nueva.
	var resp: Array[Dictionary] = []
	for q in d["ideologia"]["preguntas"]:
		resp.append(q["opciones"][1])
	var p := GeneradorPartido.construir_partido_afiliado("propio", {}, "Movimiento Cívico Austral", "MCA", "metropolitana", resp, d["ideologia"], d["leyes"]["afiliacion"])
	GeneradorPartido.aplicar_habilidad(p, String(d["leyes"]["habilidades"]["defecto"]), String(d["leyes"]["habilidades"]["colores"][0]), d["leyes"]["habilidades"])
	p["dificultad"] = "normal"
	p["previa"] = bool(d["leyes"].get("etapa_previa", {}).get("activo", false))
	p["semana_partido"] = p["previa"] and bool(d["leyes"]["etapa_previa"].get("semana_partido", {}).get("activo", false))
	return p


func _jugar(d: Dictionary, semilla: int, semana: int, politica: String) -> MotorTurno:
	var m := Partida.crear(d, semilla, partido_muestra(d))
	var rng := RandomNumberGenerator.new()
	rng.seed = semilla * 31 + 7
	Bots.jugar_previa(m)
	for _s in range(int(d["leyes"]["hemiciclo"]["semanas_campana"])):
		Bots.jugar_turno(m, politica, rng)
		m.terminar_turno()
	if not Bots.elegir(m, d, politica, rng):
		m.cerrar()
		return null
	var est := m.estado
	while est.etapa == "gobierno" and est.ciclo == 1 and est.turno_actual < semana:
		Bots.jugar_turno(m, politica, rng)
		m.terminar_turno()
	if est.etapa != "gobierno" or est.ciclo != 1 or est.turno_actual != semana:
		m.cerrar()
		return null
	return m
