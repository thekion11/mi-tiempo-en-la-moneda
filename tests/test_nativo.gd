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
		fotos.append(var_to_bytes([x.get("prensa", {}), x.get("encuestas_prensa", []), x.get("tendencia", {}), m.estado.indicadores]))
		fotos.append(var_to_bytes([x.get("personajes", {}), x.get("personajes_arcos", {}), x.get("voz_regional", {}), m.regiones.aprobaciones(m.estado)]))  # personajes y voces (NucleoPersonajes, NucleoVoz)
		fotos.append(var_to_bytes(m.redes.muro()))  # muro de la semana (NucleoTendencia.elegir_muro, r14-rendimiento)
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
		_check((n[2] as MotorTurno).mod.profundidad._nativa._nat != null and (g[2] as MotorTurno).mod.profundidad._nativa._nat == null, "semilla %d: la profundidad de personajes va por C++ solo sin forzar" % sd)
		_check((n[2] as MotorTurno).mod.voz._nativa._nat != null and (g[2] as MotorTurno).mod.voz._nativa._nat == null, "semilla %d: el pase de las voces regionales va por C++ solo sin forzar" % sd)
		_check((n[2] as MotorTurno).redes._nat != null and (g[2] as MotorTurno).redes._nat == null, "semilla %d: el muro se elige en C++ solo sin forzar" % sd)
		var fg: Array = g[1]
		var fn: Array = n[1]
		_check(fg.size() == fn.size(), "semilla %d: mismas semanas de gobierno (%d y %d)" % [sd, fg.size(), fn.size()])
		var primera := -1
		for i in range(mini(fg.size(), fn.size())):
			if fg[i] != fn[i]:
				primera = i
				break
		_check(primera < 0, "semilla %d: prensa, encuestas, tendencia, eventos e indicadores idénticos byte a byte cada semana (primera diferencia: semana %d)" % [sd, primera])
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
			_check(int(np.fnv32_mas(2166136261, t)) == Huella.fnv32_gd(2166136261, t), "fnv32 de C++ = Huella.fnv32 (GDScript) para «%s»" % t)
			_check(Huella.fnv32(t) == Huella.fnv32_gd(2166136261, t), "Huella.fnv32 (con la extensión) = la de GDScript para «%s»" % t)
	_probar_mazo(datos, hay)  # mazo y mano (NucleoMazo, ronda 10 «cartas»)
	if hay:
		_eventos_nativo()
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
	_leyes(datos)  # economía y vecinos (NucleoEconomia, NucleoExterior)
	print("test_nativo: ", "OK" if _fallos == 0 else "FALLO")
	quit(1 if _fallos > 0 else 0)


# ---------------------------------------------------------------- Mazo y mano (NucleoMazo) y aprobación regional (NucleoRegiones); ronda 10 «cartas»
func _foto_mazo(m: MotorTurno) -> PackedByteArray:
	## Lo que escriben robar, refiltrar_mano y descartar_fin_semana: mano (ids, en orden), mazo, descarte, anotaciones #154 y ejecutadas.
	var e := m.estado
	var mano: Array[String] = []
	for c in e.mano:
		mano.append(String(c["id"]))
	return var_to_bytes([mano, e.mazo, e.descarte, e.extra.get("mano_rec"), e.cartas_ejecutadas, e.indicadores, e.aprobacion_regional,
			m.regiones.piso_frenado])  # aprobación regional y piso: NucleoRegiones


func _partida_mazo(datos: Dictionary, sd: int, gdscript: bool, politica: String) -> Array:
	## [huella final, fotos del mazo después de cada turno, motor]. En la semana 30 una carta del mazo pasa a ser una copia (carta
	## suelta: la ruta nativa debe preguntarle a GDScript) y a veces se juega con la caja fiscal bajo el umbral de «sin caja».
	Nativo.forzar_gdscript = gdscript
	var resp: Array[Dictionary] = []
	for p in datos["ideologia"]["preguntas"]:
		resp.append(p["opciones"][2])
	var m := Partida.crear(datos, sd, GeneradorPartido.construir_partido("R", "RRR", "metropolitana", resp, datos["ideologia"]))
	var rng := RandomNumberGenerator.new()
	rng.seed = sd
	var fotos: Array[PackedByteArray] = []
	for _i in range(8):
		Bots.jugar_turno(m, politica, rng)
		m.terminar_turno()
		fotos.append(_foto_mazo(m))
	Bots.elegir(m, datos, politica, rng)
	var turnos := 0
	while m.estado.etapa == "gobierno" and turnos < 160:
		if turnos == 30 and not m.estado.mazo.is_empty():
			var id := m.estado.mazo[m.estado.mazo.size() - 1]
			m._cartas_por_id[id] = (m._cartas_por_id[id] as Dictionary).duplicate()
		if turnos % 20 == 10:
			m.estado.indicadores["fiscal"] = 12.0  # bajo leyes › mano › sin_caja › umbral: robar omite cartas de gasto
		if turnos % 10 == 5:  # #154: las recién descartadas, al tope del mazo (robar las aplaza y entran solo si faltan cartas)
			var rec: Dictionary = m.estado.extra.get("mano_rec", {})
			for id in rec:
				if m.estado.descarte.has(id):
					m.estado.descarte.erase(id)
					m.estado.mazo.append(id)
			if turnos % 20 == 15:
				m.estado.mazo.resize(clampi(rec.size() - 1, 0, m.estado.mazo.size()))  # mazo casi vacío: se repone con el descarte
		Bots.jugar_turno(m, politica, rng)
		fotos.append(_foto_mazo(m))
		m.terminar_turno()
		turnos += 1
		fotos.append(_foto_mazo(m))
	Nativo.forzar_gdscript = false
	return [m.estado.calcular_huella(), fotos, m]


func _probar_mazo(datos: Dictionary, hay: bool) -> void:
	_check(Nativo.disponible("NucleoMazo") == hay and Nativo.disponible("NucleoRegiones") == hay, "NucleoMazo y NucleoRegiones vienen en la misma biblioteca que los otros núcleos")
	for caso in [[101, "codicioso"], [105, "azar"]]:
		var sd: int = caso[0]
		var g: Array = _partida_mazo(datos, sd, true, caso[1])
		_check((g[2] as MotorTurno).mazo._nv.nat == null and (g[2] as MotorTurno).regiones._nat == null, "semilla %d: con forzar_gdscript el mazo y las regiones van por GDScript" % sd)
		if not hay:
			continue
		var n: Array = _partida_mazo(datos, sd, false, caso[1])
		_check((n[2] as MotorTurno).mazo._nv.nat != null and (n[2] as MotorTurno).regiones._nat != null, "semilla %d: sin forzar, el mazo y las regiones van por la ruta nativa" % sd)
		var fg: Array = g[1]
		var fn: Array = n[1]
		var primera := -1
		for i in range(mini(fg.size(), fn.size())):
			if fg[i] != fn[i]:
				primera = i
				break
		_check(fg.size() == fn.size() and primera < 0, "semilla %d: mano, mazo, descarte, anotaciones e indicadores idénticos tras cada turno (primera diferencia: %d)" % [sd, primera])
		_check(String(g[0]) == String(n[0]), "semilla %d: misma huella final con y sin el mazo nativo" % sd)
		# disponibilidad de cada carta del catálogo (cartas de evento, fiscal mínimo, meta y años): C++ = DisponibilidadMazo._disp
		var m: MotorTurno = n[2]
		var malas := 0
		for opo in [false, true]:
			if opo:
				m.estado.etapa = "oposicion"
			for c in m.catalogo_cartas:
				m.mazo._preparar_disp(m, m.estado)
				if bool(m.mazo._nv.nat.disponible(m.estado, m.mazo._nv, c)) != m.mazo._disp(c):
					malas += 1
		_check(malas == 0, "semilla %d: disponibilidad de C++ = la de GDScript en todo el catálogo (%d diferencias)" % [sd, malas])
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

