extends SceneTree
## Extensión nativa opcional (nativo/, sim/nativo.gd, docs/NATIVO.md; dueño, 15-dic-2026: «Reescribir en C++»).
## Las mismas partidas con la ruta nativa y con la ruta GDScript deben dar EXACTAMENTE lo mismo: cada semana se comparan, byte a byte
## (var_to_bytes: los double sin redondear), lo que escriben los núcleos portados (prensa, encuestas y tendencia de redes) y los
## indicadores, y al final la huella completa.
## Sin binario para esta plataforma (web, o un equipo donde no se compiló) la prueba comprueba que todo corre por GDScript y pasa.

const SEMILLAS := [100, 103, 107]

var _fallos := 0


func _check(c: bool, msg: String) -> void:
	if not c:
		print("FALLO: ", msg)
		_fallos += 1


func _partida(datos: Dictionary, sd: int, gdscript: bool) -> Array:
	## Partida del bot «codicioso»: [huella final, fotos por semana (bytes de prensa + encuestas + indicadores), motor].
	Nativo.forzar_gdscript = gdscript
	var resp: Array[Dictionary] = []
	for p in datos["ideologia"]["preguntas"]:
		resp.append(p["opciones"][1])
	var m := Partida.crear(datos, sd, GeneradorPartido.construir_partido("R", "RRR", "metropolitana", resp, datos["ideologia"]))
	var rng := RandomNumberGenerator.new()
	rng.seed = sd
	var fotos: Array[PackedByteArray] = []
	for _i in range(8):
		Bots.jugar_turno(m, "codicioso", rng)
		m.terminar_turno()
	Bots.elegir(m, datos, "codicioso", rng)
	var turnos := 0
	while m.estado.etapa == "gobierno" and turnos < 208:
		Bots.jugar_turno(m, "codicioso", rng)
		m.terminar_turno()
		turnos += 1
		var x := m.estado.extra
		fotos.append(var_to_bytes([x.get("prensa", {}), x.get("encuestas_prensa", []), x.get("tendencia", {}), m.estado.indicadores]))
	Nativo.forzar_gdscript = false
	return [m.estado.calcular_huella(), fotos, m]


func _init() -> void:
	var datos := Datos.cargar_todo()
	var hay := Nativo.disponible("NucleoPrensa")
	_check(hay == Nativo.disponible("NucleoTendencia"), "las clases nativas vienen juntas (misma biblioteca)")
	print("ruta nativa de la prensa: ", "sí" if hay else "no (sin binario para esta plataforma o SIM_SIN_NATIVO=1): solo se prueba la ruta GDScript")
	Nativo.forzar_gdscript = true
	_check(not Nativo.disponible("NucleoPrensa") and Nativo.crear("NucleoPrensa") == null, "forzar_gdscript apaga la ruta nativa")
	Nativo.forzar_gdscript = false
	_check(not Nativo.disponible("ClaseQueNoExiste"), "una clase nativa desconocida no está disponible")
	for sd in SEMILLAS:
		var g: Array = _partida(datos, sd, true)
		_check((g[2] as MotorTurno).mod.prensa._nat == null and (g[2] as MotorTurno).mod.tendencia._nat == null, "semilla %d: con forzar_gdscript la prensa y la tendencia van por GDScript" % sd)
		_check(not (g[1] as Array).is_empty() and not (g[2] as MotorTurno).mod.prensa.ediciones().is_empty(), "semilla %d: hubo semanas de gobierno con prensa" % sd)
		if not hay:
			continue
		var n: Array = _partida(datos, sd, false)
		_check((n[2] as MotorTurno).mod.prensa._nat != null and (n[2] as MotorTurno).mod.tendencia._nat != null, "semilla %d: sin forzar, la prensa y la tendencia van por la ruta nativa" % sd)
		var fg: Array = g[1]
		var fn: Array = n[1]
		_check(fg.size() == fn.size(), "semilla %d: mismas semanas de gobierno (%d y %d)" % [sd, fg.size(), fn.size()])
		var primera := -1
		for i in range(mini(fg.size(), fn.size())):
			if fg[i] != fn[i]:
				primera = i
				break
		_check(primera < 0, "semilla %d: prensa, encuestas, tendencia e indicadores idénticos byte a byte cada semana (primera diferencia: semana %d)" % [sd, primera])
		_check(String(g[0]) == String(n[0]), "semilla %d: misma huella final con y sin la ruta nativa" % sd)
	if hay:
		# aritmética y hash: la de C++ debe dar los mismos bits que la de GDScript
		var np: Object = Nativo.crear("NucleoPrensa")
		var rng := RandomNumberGenerator.new()
		rng.seed = 7
		var malos := 0
		var casos: Array[float] = [0.05, 0.15, 0.25, 0.35, -0.05, -0.15, 1.45, 2.675, -2.675, 0.0, -0.0, 99.95, 100.05, 1e-9, 123456.785]
		for i in range(4000):
			casos.append(rng.randf_range(-200.0, 200.0))
		for x in casos:
			for paso in [0.1, 0.01]:
				if var_to_bytes(snappedf(x, paso)) != var_to_bytes(float(np.snapped(x, paso))):
					malos += 1
		_check(malos == 0, "snappedf de C++ = snappedf de GDScript (%d diferencias)" % malos)
		var textos := ["", "a", "123:termometro:encuesta", "ñandú – «prensa»", "%d:%d:columna" % [-5, 42]]
		for t in textos:
			_check(int(np.fnv32_mas(2166136261, t)) == Huella.fnv32(t), "fnv32 de C++ = Huella.fnv32 para «%s»" % t)
	_leyes(datos)
	print("test_nativo: ", "OK" if _fallos == 0 else "FALLO")
	quit(1 if _fallos > 0 else 0)


# ---------------------------------------------------------------- economía y tensiones con los vecinos (NucleoEconomia, NucleoExterior; 15-dic-2026)
func _partida_leyes(datos: Dictionary, sd: int, gdscript: bool) -> Array:
	## Como _partida, pero la foto de cada semana (campaña incluida) es lo que escriben la economía (estado.economia) y el exterior
	## (extra.exterior) y lo que mueven (la aprobación por región, el piso frenado e indicadores). [huella final, fotos, motor].
	Nativo.forzar_gdscript = gdscript
	var resp: Array[Dictionary] = []
	for p in datos["ideologia"]["preguntas"]:
		resp.append(p["opciones"][1])
	var m := Partida.crear(datos, sd, GeneradorPartido.construir_partido("R", "RRR", "metropolitana", resp, datos["ideologia"]))
	var rng := RandomNumberGenerator.new()
	rng.seed = sd
	var fotos: Array[PackedByteArray] = []
	var semanas := 0
	while m.estado.etapa in ["campana", "gobierno"] and semanas < 216:
		if m.estado.etapa == "campana" and semanas == 8:
			Bots.elegir(m, datos, "codicioso", rng)
		Bots.jugar_turno(m, "codicioso", rng)
		m.terminar_turno()
		semanas += 1
		fotos.append(var_to_bytes([m.estado.economia, m.estado.extra.get("exterior", {}), m.estado.aprobacion_regional, m.regiones.piso_frenado, m.estado.indicadores]))
	Nativo.forzar_gdscript = false
	return [m.estado.calcular_huella(), fotos, m]


func _leyes(datos: Dictionary) -> void:
	var hay := Nativo.disponible("NucleoEconomia") and Nativo.disponible("NucleoExterior")
	_check(hay == Nativo.disponible("NucleoPrensa"), "la economía y el exterior nativos vienen en la misma biblioteca que la prensa")
	print("ruta nativa de la economía y el exterior: ", "sí" if hay else "no")
	for sd in [101, 105]:
		var g: Array = _partida_leyes(datos, sd, true)
		_check((g[2] as MotorTurno).economia._nat == null and (g[2] as MotorTurno).mod.exterior._nat == null, "semilla %d: con forzar_gdscript la economía y el exterior van por GDScript" % sd)
		if not hay:
			continue
		var n: Array = _partida_leyes(datos, sd, false)
		_check((n[2] as MotorTurno).economia._nat != null and (n[2] as MotorTurno).mod.exterior._nat != null, "semilla %d: sin forzar, la economía y el exterior van por la ruta nativa" % sd)
		var fg: Array = g[1]
		var fn: Array = n[1]
		_check(fg.size() == fn.size() and fg.size() > 100, "semilla %d: mismas semanas (%d y %d)" % [sd, fg.size(), fn.size()])
		var primera := -1
		for i in range(mini(fg.size(), fn.size())):
			if fg[i] != fn[i]:
				primera = i
				break
		_check(primera < 0, "semilla %d: economía, exterior, aprobación regional, piso frenado e indicadores idénticos byte a byte cada semana (primera diferencia: semana %d)" % [sd, primera])
		_check(String(g[0]) == String(n[0]), "semilla %d: misma huella final con y sin la economía y el exterior nativos" % sd)
		_check(not Dictionary((n[2] as MotorTurno).estado.extra.get("exterior", {})).get("ten", {}).is_empty(), "semilla %d: hubo tensiones con los vecinos" % sd)

