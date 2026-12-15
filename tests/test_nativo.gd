extends SceneTree
## Extensión nativa opcional (nativo/, sim/nativo.gd, docs/NATIVO.md; dueño, 15-dic-2026: «Reescribir en C++»).
## Las mismas partidas con la ruta nativa y con la ruta GDScript deben dar EXACTAMENTE lo mismo: cada semana se comparan, byte a byte
## (var_to_bytes: los double sin redondear), lo que escriben los núcleos portados (prensa, encuestas y tendencia de redes; eventos de la
## semana: agendas del elenco, cupo compartido, eventos ocurridos, pendientes y decisiones) y los indicadores, y al final la huella completa.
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
		fotos.append(var_to_bytes([x.get("prensa", {}), x.get("encuestas_prensa", []), x.get("tendencia", {}), m.estado.indicadores,
				x.get("agendas", {}), x.get("ritmo", {}), m.estado.eventos_ocurridos, m.estado.pendientes, m.estado.decisiones]))
	Nativo.forzar_gdscript = false
	return [m.estado.calcular_huella(), fotos, m]


func _init() -> void:
	var datos := Datos.cargar_todo()
	var hay := Nativo.disponible("NucleoPrensa")
	_check(hay == Nativo.disponible("NucleoTendencia") and hay == Nativo.disponible("NucleoEventos"), "las clases nativas vienen juntas (misma biblioteca)")
	print("ruta nativa de la prensa: ", "sí" if hay else "no (sin binario para esta plataforma o SIM_SIN_NATIVO=1): solo se prueba la ruta GDScript")
	Nativo.forzar_gdscript = true
	_check(not Nativo.disponible("NucleoPrensa") and Nativo.crear("NucleoPrensa") == null, "forzar_gdscript apaga la ruta nativa")
	Nativo.forzar_gdscript = false
	_check(not Nativo.disponible("ClaseQueNoExiste"), "una clase nativa desconocida no está disponible")
	for sd in SEMILLAS:
		var g: Array = _partida(datos, sd, true)
		_check((g[2] as MotorTurno).mod.prensa._nat == null and (g[2] as MotorTurno).mod.tendencia._nat == null, "semilla %d: con forzar_gdscript la prensa y la tendencia van por GDScript" % sd)
		_check((g[2] as MotorTurno).eventos.nat == null and (g[2] as MotorTurno).mod.agendas._nat_ag == -1 and (g[2] as MotorTurno).eventos.ritmo._nat == null, "semilla %d: con forzar_gdscript los eventos van por GDScript" % sd)
		_check(not (g[1] as Array).is_empty() and not (g[2] as MotorTurno).mod.prensa.ediciones().is_empty(), "semilla %d: hubo semanas de gobierno con prensa" % sd)
		if not hay:
			continue
		var n: Array = _partida(datos, sd, false)
		_check((n[2] as MotorTurno).mod.prensa._nat != null and (n[2] as MotorTurno).mod.tendencia._nat != null, "semilla %d: sin forzar, la prensa y la tendencia van por la ruta nativa" % sd)
		_check((n[2] as MotorTurno).mod.agendas._nat_ag == 1 and (n[2] as MotorTurno).eventos.ritmo._nat != null, "semilla %d: sin forzar, las agendas y el cupo van por la ruta nativa" % sd)
		var fg: Array = g[1]
		var fn: Array = n[1]
		_check(fg.size() == fn.size(), "semilla %d: mismas semanas de gobierno (%d y %d)" % [sd, fg.size(), fn.size()])
		var primera := -1
		for i in range(mini(fg.size(), fn.size())):
			if fg[i] != fn[i]:
				primera = i
				break
		_check(primera < 0, "semilla %d: prensa, encuestas, tendencia, eventos e indicadores idénticos byte a byte cada semana (primera diferencia: semana %d)" % [sd, primera])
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
		_eventos_nativo()
	print("test_nativo: ", "OK" if _fallos == 0 else "FALLO")
	quit(1 if _fallos > 0 else 0)


func _eventos_nativo() -> void:
	## Piezas sueltas de NucleoEventos contra su ruta GDScript: el orden de las fuentes del cupo (con empates y fuentes sin cuota), los
	## programados de la semana, el vencimiento de lo pendiente y el desempate de las agendas (Huella.mezcla32, que en GDScript desborda int64).
	var ne: Object = Nativo.crear("NucleoEventos")
	var c := {"fichas_tope": 2.0, "fichas_semana": 0.5, "fichas_piso": -1.0, "prob_semana": 0.3, "cuotas": {"a": 0.5, "b": 0.25, "c": 0.25}, "orden": ["c", "x", "a", "b"]}
	var d := {"silencio_max": 8, "prob_max": 0.9, "ajuste_silencio": 0.1, "silencio_libre": 2}
	_check(bool(ne.configurar_ritmo(c, d)), "configurar_ritmo acepta la sección del cupo")
	for n in [{}, {"a": 1}, {"a": 2, "b": 1, "c": 1}, {"b": 3, "x": 7}, {"a": 1, "b": 1, "c": 1, "x": 1}]:
		var orden: Array = c["orden"].duplicate()
		var total := 1.0
		for k in n:
			total += float(n[k])
		var at := {}
		for k in orden:
			at[k] = float(c["cuotas"].get(k, 0.0)) * total - float(n.get(k, 0))
		var pos := {"c": 0, "x": 1, "a": 2, "b": 3}
		orden.sort_custom(func(a: Variant, b: Variant) -> bool: return float(at[a]) > float(at[b]) or (float(at[a]) == float(at[b]) and int(pos[a]) < int(pos[b])))
		_check(ne.orden(n) == orden, "orden del cupo igual a RitmoEventos._orden para %s" % str(n))
	var dias := PackedInt32Array([5, 12, 8, 30, 9, 11, 8])
	_check(ne.en_rango(dias, 8, 11) == PackedInt32Array([2, 4, 5, 6]), "programados de la semana: posiciones con día dentro, en orden")
	_check(bool(ne.vence([{"semana": 9}, {"semana": 4.0}], 5)) and not bool(ne.vence([{"semana": 9}], 5)), "vence lo pendiente cuya semana ya llegó")
	var malos := 0
	var rng := RandomNumberGenerator.new()
	rng.seed = 11
	for i in range(3000):
		var x := rng.randi()
		if int(ne.mezcla(x)) != Huella.mezcla32(x):
			malos += 1
	_check(malos == 0, "mezcla32 de C++ = Huella.mezcla32 (%d diferencias)" % malos)
