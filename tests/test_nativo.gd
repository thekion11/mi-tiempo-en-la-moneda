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
		fotos.append(var_to_bytes([x.get("personajes", {}), x.get("personajes_arcos", {}), x.get("voz_regional", {}), m.regiones.aprobaciones(m.estado)]))  # personajes y voces (NucleoPersonajes, NucleoVoz)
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
		_check((n[2] as MotorTurno).mod.profundidad._nativa._nat != null and (g[2] as MotorTurno).mod.profundidad._nativa._nat == null, "semilla %d: la profundidad de personajes va por C++ solo sin forzar" % sd)
		_check((n[2] as MotorTurno).mod.voz._nativa._nat != null and (g[2] as MotorTurno).mod.voz._nativa._nat == null, "semilla %d: el pase de las voces regionales va por C++ solo sin forzar" % sd)
		var fg: Array = g[1]
		var fn: Array = n[1]
		_check(fg.size() == fn.size(), "semilla %d: mismas semanas de gobierno (%d y %d)" % [sd, fg.size(), fn.size()])
		var primera := -1
		for i in range(mini(fg.size(), fn.size())):
			if fg[i] != fn[i]:
				primera = i
				break
		_check(primera < 0, "semilla %d: prensa, encuestas, tendencia, indicadores, personajes y voces idénticos byte a byte cada semana (primera diferencia: foto %d)" % [sd, primera])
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
	if hay:
		# sorteo de los arcos de personajes (ArcosPersonajes._azar): enteros que se desbordan en int64, mismos bits en C++
		var mp := Partida.crear(datos, 5, GeneradorPartido.construir_partido("R", "RRR", "metropolitana", [], datos["ideologia"]))
		var npj: Object = Nativo.crear("NucleoPersonajes")
		var difs := 0
		var rr := RandomNumberGenerator.new()
		rr.seed = 11
		for i in range(3000):
			mp.estado.semilla = [0, 5, 123456789, 9007199254740993, -42, rr.randi()][i % 6] if i < 600 else rr.randi() * 65536 + rr.randi()
			var tipo: String = ["traicion", "ascenso", "escandalo", "esc_marca", "otro"][i % 5]
			var idp: String = ["", "min_hacienda_a", "ñandú «x»", "pj_%d" % rr.randi()][i % 4]
			var sem := rr.randi_range(-50, 5000)
			if mp.mod.profundidad.arcos._azar(mp, sem, tipo, idp) != float(npj.sorteo(mp.estado.semilla, sem, int(ArcosPersonajes._TIPO_AZAR.get(tipo, 0)), idp)):
				difs += 1
		_check(difs == 0, "sorteo de arcos de C++ = ArcosPersonajes._azar (%d diferencias)" % difs)
	print("test_nativo: ", "OK" if _fallos == 0 else "FALLO")
	quit(1 if _fallos > 0 else 0)
