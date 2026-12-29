class_name DirectorEventos
extends RefCounted
## Director de eventos v2 (data/leyes.json «director_eventos»): elige el evento aleatorio de la semana. A lo sumo uno por semana, con probabilidad que sube
## con el silencio, decisiones entre un mínimo y un máximo por año, estaciones y contexto, y descansos por evento, familia y decisión. Determinista con la semilla.
## Lleva un historial incremental (última semana por familia, última decisión...) que se actualiza en `registrar` y se rehace con `reconstruir`.

var _ref: WeakRef  # referencia débil: evita el ciclo RefCounted motor <-> módulo
var m: MotorTurno:
	get:
		return _ref.get_ref() as MotorTurno


func _init(p_motor: MotorTurno) -> void:
	_ref = weakref(p_motor)


var _ult_fam: Dictionary = {}  # familia -> semana del último evento de esa familia (se actualiza en aplicar_evento; antes se recorría todo lo ocurrido)
var _ult_dec: int = -1000  # semana de la última decisión
var _dec_sem: Dictionary = {}  # id de decisión aleatoria -> semana en que ocurrió por última vez
var _n_visto: int = 0
var _cd_decision: bool = false  # hubo una decisión hace menos de cooldown_decision (se fija al empezar a elegir)
var _veces: Dictionary = {}  # id de evento al azar -> veces que salió en el periodo; solo en una época (tope_veces_epoca, R1-épocas A-G1)


func exportar_memoria() -> Dictionary:
	## Historial incremental tal como está (para la instantánea): reconstruirlo desde `eventos_ocurridos` no da lo mismo cuando las semanas de la campaña y del gobierno se mezclan.
	var d := {"ult_fam": _ult_fam.duplicate(), "ult_dec": _ult_dec, "dec_sem": _dec_sem.duplicate(), "ultima": _ultima, "ultima_mayor": _ultima_mayor, "n_visto": _n_visto}
	if not _veces.is_empty():
		d["veces"] = _veces.duplicate()  # solo en una época: la instantánea de una partida de hoy no cambia
	return d


func importar_memoria(d: Dictionary) -> void:
	## Restaura el historial exportado con `exportar_memoria`.
	(_ref.get_ref() as MotorTurno).eventos._indice()
	_ult_fam = (d["ult_fam"] as Dictionary).duplicate()
	_ult_dec = int(d["ult_dec"])
	_dec_sem = (d["dec_sem"] as Dictionary).duplicate()
	_ultima = int(d["ultima"])
	_ultima_mayor = int(d.get("ultima_mayor", d["ultima"]))
	_n_visto = int(d["n_visto"])
	var v: Variant = d.get("veces", {})  # una instantánea anterior al tope no lo trae: cuenta desde cero
	_veces = (v as Dictionary).duplicate() if v is Dictionary else {}


func reconstruir() -> void:
	## Tras restaurar una instantánea: rehace el historial incremental del director a partir de lo ocurrido (es lo mismo que fue acumulando aplicar_evento).
	var _m: MotorTurno = _ref.get_ref()  # una sola resolución de la referencia débil por llamada (§EX)
	_m.eventos._indice()
	_ult_fam.clear()
	_ult_dec = -1000
	_dec_sem.clear()
	_ultima = -1000
	_ultima_mayor = -1000
	_veces.clear()  # lo ocurrido guarda solo la última semana de cada evento: las veces no se pueden rehacer
	var oc: Dictionary = _m.estado.eventos_ocurridos
	for id in oc.keys():
		var evt: Dictionary = _m.eventos._por_id.get(String(id), {})
		if evt.is_empty():
			continue
		var sem := int(oc[id])
		if not es_menor(evt):
			_ultima_mayor = maxi(_ultima_mayor, sem)
		if evt.get("ceremonia", false) or evt.get("fuera_ritmo", false):
			continue  # ceremonia anual (§EW) o agenda del elenco: no consume el ritmo, las familias ni el cupo de decisiones de los eventos aleatorios
		_ultima = maxi(_ultima, sem)
		_ult_fam[String(evt.get("familia", ""))] = maxi(int(_ult_fam.get(String(evt.get("familia", "")), -1000)), sem)
		if evt.has("opciones"):
			_ult_dec = maxi(_ult_dec, sem)
			if evt["tipo"] == "aleatorio_semilla":
				_dec_sem[String(id)] = sem
	_n_visto = oc.size()


func _sincronizar() -> void:
	## Si lo ocurrido se reinició (nuevo periodo de la carrera), el historial incremental también.
	var _m: MotorTurno = _ref.get_ref()  # una sola resolución de la referencia débil por llamada (§EX)
	if _m.estado.eventos_ocurridos.size() < _n_visto:
		_ult_fam.clear()
		_ult_dec = -1000
		_dec_sem.clear()
		_ultima = -1000
		_ultima_mayor = -1000
		_veces.clear()
	_n_visto = _m.estado.eventos_ocurridos.size()


func _preparar_cooldowns(cfg: Dictionary, ahora: int) -> void:
	var _m: MotorTurno = _ref.get_ref()
	_m.eventos._indice()
	_sincronizar()
	var ult := _ult_dec
	if _m.estado.etapa == "gobierno":  # con el cupo compartido el descanso es entre sus propias decisiones (las programadas y las de otras fuentes ya van separadas)
		ult = -1000
		for id in _dec_sem:
			ult = maxi(ult, int(_dec_sem[id]))
	_cd_decision = ahora - ult < int(cfg["cooldown_decision"])


func descansado(evt: Dictionary) -> bool:
	## El evento puede salir hoy sin romper los descansos: ni él ni su familia hace poco y, si pide decidir, ninguna decisión al azar reciente.
	var _m: MotorTurno = _ref.get_ref()
	var cfg: Dictionary = _m.catalogo_leyes["director_eventos"]
	var ahora := _m.eventos.semana_abs()
	_preparar_cooldowns(cfg, ahora)
	var tope := _tope(cfg, ahora)
	return not (_cd_decision and evt.has("opciones")) and ahora - int(_ult_fam.get(String(evt.get("familia", "")), -1000)) >= int(cfg["cooldown_familia"]) \
			and ahora - int(_m.estado.eventos_ocurridos.get(evt["id"], -1000)) >= int(cfg["cooldown_evento"]) \
			and (tope <= 0 or int(_veces.get(String(evt["id"]), 0)) < tope)


func _tope(cfg: Dictionary, ahora: int) -> int:
	## Veces que un evento al azar puede haber salido hasta hoy en el periodo, solo en una época (escenario «ep_…» o con su calendario; la
	## hoja de ruta usa la misma prueba); 0 = sin tope (la partida de hoy). R1-épocas A-G1: en los gobiernos largos el sorteo antiguo es de
	## dos a cuatro eventos. Arranca en tope_veces_epoca y suma tope_veces_epoca más por cada semanas_tope_veces_epoca semanas de gobierno
	## (3 por mandato de 4 años): en un gobierno de 4 años ningún evento lo alcanza y uno de 12 no se queda sin eventos al azar a mitad de camino.
	## Si ya pasaron semanas_sin_azar_epoca semanas sin ninguno, vale una vez más: los eventos al día se alternan en vez de juntarse.
	var _m: MotorTurno = _ref.get_ref()
	var base := int(cfg.get("tope_veces_epoca", 0))
	if base <= 0 or not _m.mod.ruta.historico():
		return 0
	var e := _m.estado
	var semanas := maxi(0, e.dia_actual - 1) / maxi(1, e.dias_por_turno) if e.etapa == "gobierno" else 0
	var tope := base + base * semanas / maxi(1, int(cfg["semanas_tope_veces_epoca"]))
	if _veces.is_empty():
		return tope
	var ult := -1000
	for id in _veces:
		ult = maxi(ult, int(e.eventos_ocurridos.get(id, -1000)))
	return tope + (1 if ahora - ult >= int(cfg["semanas_sin_azar_epoca"]) else 0)


func mes_actual() -> int:
	## Mes del calendario (1 a 12) de la semana en curso: desde el ciclo 2 hay un solo reloj; en el ciclo 1 la campaña y el gobierno tienen su fecha base.
	var _m: MotorTurno = _ref.get_ref()  # una sola resolución de la referencia débil por llamada (§EX)
	var cal: Dictionary = _m.catalogo_leyes["calendario"]
	var e := _m.estado
	var base := String(cal["fecha_inicio_mandato"] if (e.etapa == "gobierno" or e.ciclo > 1) else cal["fecha_inicio_campana"])
	if e.etapa == "previa" and e.ciclo == 1:  # desde el ciclo 2 la etapa previa corta va en el reloj de la carrera (PreviaCiclos)
		base = _m.mod.previa.fecha_inicio()  # con la semana del partido parte 7 días antes (§ER)
	var dias := (e.dia_actual - 1) if e.etapa == "gobierno" else (e.turno_actual - 1) * e.dias_por_turno
	var total := dias + (e.dias_carrera if e.ciclo > 1 else 0)
	if total == _mes_dias and base == _mes_base:
		return _mes_val  # misma fecha que la última consulta: no se vuelve a convertir
	if base != _mes_base:
		_mes_unix = Time.get_unix_time_from_datetime_string(base + "T00:00:00")  # leer la fecha base es lo caro: solo cuando cambia
	var t := _mes_unix + total * 86400
	_mes_base = base
	_mes_dias = total
	_mes_val = int(Time.get_datetime_dict_from_unix_time(t)["month"])
	return _mes_val


var _mes_base: String = ""  # última fecha consultada en mes_actual (base y días) y su mes: solo una caché
var _mes_dias: int = -1
var _mes_val: int = 0
var _mes_unix: int = 0  # fecha base de _mes_base en segundos


func _peso_efectivo(evt: Dictionary, cfg: Dictionary, mes: int, ind: Dictionary = {}) -> float:
	## Peso relativo ajustado por estación (`meses`) y por contexto (`contexto`: indicador bajo o alto → multiplicador). `ind`: los indicadores (si no, los del estado).
	var w := float(evt.get("peso_sorteo", 0.0))
	if evt.has("meses"):
		w *= float(cfg["estacion_en"]) if (evt["meses"] as Array).has(mes) else float(cfg["estacion_fuera"])
	var ctx: Variant = evt.get("contexto")
	if ctx == null:
		return w
	if ind.is_empty():
		ind = (_ref.get_ref() as MotorTurno).estado.indicadores
	for c in ctx:
		var v := float(ind.get(String(c["ind"]), 0.0))
		if (c.has("bajo") and v < float(c["bajo"])) or (c.has("alto") and v > float(c["alto"])):
			w *= float(c["mult"])
	return w


var _ultima_mayor: int = -1000  # semana del último evento de pantalla completa (no menor); -1000 si no hubo ninguno en el periodo
var _ultima: int = -1000  # semana del último evento ocurrido (se actualiza en aplicar_evento; con lo ocurrido vacío no vale)


func es_menor(evt: Dictionary) -> bool:
	## Aviso breve (no pantalla completa): evento aleatorio informativo, sin votación, cuyos efectos suman a lo más `umbral_menor`.
	var _m: MotorTurno = _ref.get_ref()  # una sola resolución de la referencia débil por llamada (§EX)
	if evt["tipo"] != "aleatorio_semilla" or evt.has("opciones") or evt["votacion"] != null:
		return bool(evt.get("aviso", false))  # §C5: uno del calendario marcado «aviso» (la presentación del presupuesto, que ya trae su decisión aparte)
	var suma := 0.0
	for ef in evt["efectos_base"]:
		suma += absf(float(ef["delta"]))
	return suma <= float(_m.catalogo_leyes["director_eventos"]["umbral_menor"])


func _silencio(ahora: int) -> int:
	return ahora + 1000 if (_ref.get_ref() as MotorTurno).estado.eventos_ocurridos.is_empty() else ahora - _ultima


func _decisiones_ultimo_anio(ahora: int) -> int:
	var n := 0
	for id in _dec_sem:
		if ahora - int(_dec_sem[id]) < 52:
			n += 1
	return n


func elegir_evento(grupo: Dictionary) -> Dictionary:
	## Elige el evento aleatorio de la semana (o {} si no ocurre ninguno) respetando descansos, estaciones y el ritmo de decisiones del año.
	if grupo.is_empty():
		return {}
	return _elegir(grupo)


func _elegir(grupo: Dictionary) -> Dictionary:
	var _m: MotorTurno = _ref.get_ref()  # una sola resolución de la referencia débil por llamada (cada acceso a `m` cuesta ~0,5 us)
	## Director v2 (data/leyes.json «director_eventos»): a lo sumo un evento aleatorio por semana, con probabilidad que sube con el silencio,
	## decisiones entre un mínimo y un máximo por año, estaciones y contexto. Determinista con la semilla.
	var cfg: Dictionary = _m.catalogo_leyes["director_eventos"]
	var ahora := _m.eventos.semana_abs()
	var silencio := _silencio(ahora)
	var p := minf(float(cfg["prob_max"]), float(cfg["prob_semana"]) + float(cfg["ajuste_silencio"]) * float(maxi(0, silencio - int(cfg["silencio_libre"]))))
	var forzado := not _m.estado.eventos_ocurridos.is_empty() and _ultima_mayor > -1000 and ahora - _ultima_mayor >= int(cfg["silencio_max"])  # demasiadas semanas sin nada de pantalla completa
	if silencio < int(cfg["silencio_max"]) and not forzado and _m.rng.randf() >= p:
		return {}  # la mayoría de las semanas no pasa nada: se sale antes de preparar nada (pasada la espera máxima, el evento es seguro)
	return _elegir_tipo(grupo, cfg, ahora, forzado)


func elegir_en_cupo(grupo: Dictionary) -> Dictionary:
	## En gobierno, con el cupo compartido abierto (sim/ritmo_eventos.gd ya tiró la probabilidad de la semana): sortea el evento al azar,
	## de pantalla completa si hay alguno disponible. {} si no hay candidatos.
	if grupo.is_empty():
		return {}
	var _m: MotorTurno = _ref.get_ref()
	var cfg: Dictionary = _m.catalogo_leyes["director_eventos"]
	var solo_pantalla := _m.rng.randf() >= float(cfg["cupo_compartido"].get("prob_aviso_breve", 0.0))  # revisión 16-dic (E1): a veces vale un aviso breve; si no, nunca salían
	return _elegir_tipo(grupo, cfg, _m.eventos.semana_abs(), solo_pantalla)  # el cupo es para una pantalla: un aviso breve solo si no hay otra


func _elegir_tipo(grupo: Dictionary, cfg: Dictionary, ahora: int, forzado: bool) -> Dictionary:
	## Decide si el evento es una decisión (ritmo anual) y lo sortea entre los candidatos (si no hay del tipo pedido, prueba el otro).
	## Con `forzado`, primero solo eventos de pantalla completa.
	var _m: MotorTurno = _ref.get_ref()
	_preparar_cooldowns(cfg, ahora)
	var quiere_decision := _m.rng.randf() < _prob_decision(cfg, ahora)
	var dec := ["alea_dec", "reg_dec", true]
	var sin := ["alea_sin", "reg_sin", false]
	var orden := [dec, sin] if quiere_decision else [sin, dec]  # si no hay del tipo pedido, se prueba el otro
	for sin_menores in ([true, false] if forzado else [false]):  # si no hay ninguno de pantalla completa disponible, vale un aviso
		for par in orden:
			if par[2] and _cd_decision:
				continue  # una decisión reciente: ninguna decisión esta semana
			var evt := _sortear(grupo, par, cfg, ahora, sin_menores)
			if not evt.is_empty():
				return evt
	return {}


func _prob_decision(cfg: Dictionary, ahora: int) -> float:
	## Probabilidad de que el evento de la semana sea una decisión: sube a 1 bajo el mínimo anual (en gobierno) y cae a 0 sobre el máximo.
	## Cuenta solo sus decisiones. En gobierno, bajo el mínimo sube a cupo_compartido › prob_decision (no a 1: las agendas, los arcos y
	## las voces también traen decisiones y el cupo compartido acota el total).
	var dec_anio := _decisiones_ultimo_anio(ahora)
	var p_dec := float(cfg["prob_decision"])
	if dec_anio < int(cfg["decisiones_min_anio"]):
		return float(cfg["cupo_compartido"]["prob_decision"]) if (_ref.get_ref() as MotorTurno).estado.etapa == "gobierno" else p_dec
	if dec_anio >= int(cfg["decisiones_max_anio"]):
		return 0.0
	return p_dec


func elegir_reserva(grupo: Dictionary, familia: String, mult_raiz: float) -> Dictionary:
	## Cupo propio de la reserva (sim/ritmo_eventos.gd › reserva): un evento de `familia`, con los descansos por evento, por familia y entre
	## decisiones; primero una decisión (salvo sobre el máximo del año) y primero de pantalla completa. Los que abren una
	## cadena pesan `mult_raiz` veces más, para que las cadenas escritas también salgan. {} si la familia no tiene nada disponible.
	if grupo.is_empty():
		return {}
	var _m: MotorTurno = _ref.get_ref()
	var cfg: Dictionary = _m.catalogo_leyes["director_eventos"]
	var ahora := _m.eventos.semana_abs()
	_preparar_cooldowns(cfg, ahora)
	var dec := ["alea_dec", "reg_dec", true]
	var sin := ["alea_sin", "reg_sin", false]
	var orden := [dec, sin] if _decisiones_ultimo_anio(ahora) < int(cfg["decisiones_max_anio"]) else [sin, dec]
	for sin_menores in [true, false]:
		for par in orden:
			if par[2] and _cd_decision:
				continue  # una decisión al azar reciente: esta vez, solo un evento sin decisión
			var evt := _sortear(grupo, par, cfg, ahora, sin_menores, familia, mult_raiz)
			if not evt.is_empty():
				return evt
	return {}


static func abre_cadena(evt: Dictionary) -> bool:
	## El evento tiene alguna opción que encadena otro evento.
	for o in evt.get("opciones", []):
		if (o as Dictionary).has("cadena"):
			return true
	return false


func _sortear(grupo: Dictionary, par: Array, cfg: Dictionary, ahora: int, sin_menores: bool = false, familia: String = "", mult_raiz: float = 1.0) -> Dictionary:
	## Sortea un evento del grupo `par` entre los candidatos fuera de cooldown y con requisitos cumplidos, ponderados por su peso efectivo.
	## Con `familia`, solo de esa familia (reserva), y los que abren una cadena pesan `mult_raiz` veces más.
	var _m: MotorTurno = _ref.get_ref()  # una sola resolución de la referencia débil por llamada (cada acceso a `m` cuesta ~0,5 us)
	var ev := _m.eventos
	var oc: Dictionary = _m.estado.eventos_ocurridos
	var cd_evento := int(cfg["cooldown_evento"])
	var cd_familia := int(cfg["cooldown_familia"])
	var tope := _tope(cfg, ahora)
	var pool: Array = grupo[par[0]]
	var rg: Dictionary = grupo[par[1]]
	var ids: PackedStringArray = rg["ids"]
	var base: PackedFloat64Array = rg["pesos"]
	var flags: PackedInt32Array = rg["flags"]
	var cand: PackedInt32Array = []
	var pesos: PackedFloat64Array = []
	var total := 0.0
	var mes := 0  # se calcula solo si algún candidato depende de la estación
	var uf := _ult_fam
	var ind: Dictionary = _m.estado.indicadores
	if not rg.has("fam_i"):  # familias del pool como índices (se arman una vez): el descanso por familia se mira una vez por familia, no por evento (§EX)
		_familias(rg)
	var fam_n: PackedStringArray = rg["fam_n"]
	var fam_i: PackedInt32Array = rg["fam_i"]
	var bloq := PackedByteArray()
	bloq.resize(fam_n.size())
	for j in range(fam_n.size()):
		var tf: Variant = uf.get(fam_n[j])
		bloq[j] = 1 if tf != null and ahora - int(tf) < cd_familia else 0
	for i in range(ids.size()):
		var t: Variant = oc.get(ids[i])
		if t != null and ahora - int(t) < cd_evento:
			continue
		if tope > 0 and int(_veces.get(ids[i], 0)) >= tope:
			continue  # época: ya salió las veces que le tocan hasta hoy en este gobierno (_tope)
		if bloq[fam_i[i]] == 1 or (familia != "" and fam_n[fam_i[i]] != familia):
			continue
		var f := flags[i]
		if f & 1 and not ev._cumple_requisitos(pool[i]):
			continue
		if sin_menores and es_menor(pool[i]):
			continue
		var w := base[i]
		if f & 2:
			if mes == 0 and (pool[i] as Dictionary).has("meses"):
				mes = mes_actual()
			w = _peso_efectivo(pool[i], cfg, mes, ind)
		if familia != "" and abre_cadena(pool[i]):
			w *= mult_raiz
		cand.append(i)
		pesos.append(w)
		total += w
	if cand.is_empty() or total <= 0.0:
		return {}
	var r := _m.rng.randf() * total
	for j in range(cand.size()):
		r -= pesos[j]
		if r <= 0.0:
			return pool[cand[j]]
	return pool[cand[cand.size() - 1]]


func _familias(rg: Dictionary) -> void:
	## Agrega al registro del pool sus familias distintas (fam_n) y la de cada evento como índice (fam_i).
	var fam_n := PackedStringArray()
	var fam_i := PackedInt32Array()
	for f in (rg["fams"] as PackedStringArray):
		var k := fam_n.find(f)
		if k < 0:
			k = fam_n.size()
			fam_n.append(f)
		fam_i.append(k)
	rg["fam_n"] = fam_n
	rg["fam_i"] = fam_i


func registrar(evt: Dictionary, ahora: int) -> void:
	## Llamado por aplicar_evento: deja constancia de que el evento ocurrió esta semana.
	var _m: MotorTurno = _ref.get_ref()  # una sola resolución de la referencia débil por llamada (§EX)
	_m.eventos._indice()
	_sincronizar()
	_m.estado.eventos_ocurridos[String(evt["id"])] = ahora
	_n_visto = _m.estado.eventos_ocurridos.size()
	if evt["tipo"] == "aleatorio_semilla" and _tope(_m.catalogo_leyes["director_eventos"], ahora) > 0:
		_veces[String(evt["id"])] = int(_veces.get(String(evt["id"]), 0)) + 1
	if not es_menor(evt):  # reloj aparte: semanas sin un evento de pantalla completa (un aviso breve no lo reinicia)
		_ultima_mayor = ahora
	if evt.get("ceremonia", false) or evt.get("fuera_ritmo", false):
		return  # ceremonia anual (§EW): ver reconstruir
	_ultima = ahora
	_ult_fam[String(evt.get("familia", ""))] = ahora
	if evt.has("opciones"):
		_ult_dec = ahora
		if evt["tipo"] == "aleatorio_semilla":
			_dec_sem[String(evt["id"])] = ahora
