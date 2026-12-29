class_name MotorEventos
extends RefCounted
## Paso 2 del turno: eventos programados y sorteados con la semilla, con votación bicameral opcional.

const _NADA := {}
var _ref: WeakRef  # referencia débil: evita el ciclo RefCounted motor <-> módulo
var m: MotorTurno:
	get:
		return _ref.get_ref() as MotorTurno


func _init(p_motor: MotorTurno) -> void:
	_ref = weakref(p_motor)
	director = DirectorEventos.new(p_motor)
	ritmo = RitmoEventos.new(p_motor)


var _por_id: Dictionary = {}  # índice del catálogo (se arma una vez; evita recorrer ~150 eventos en cada consulta)
var _por_etapa: Dictionary = {}  # etapa -> {"prog": [...], "alea": [...]}, en el orden del catálogo
var _decisiones_alea: Array[String] = []  # ids de eventos aleatorios con opciones
var _con_actor: Array[Dictionary] = []  # eventos que mueven la relación con un actor
var _ca_ids := PackedStringArray()  # id de cada evento de _con_actor y la relación que da cada opción (se arman con el índice)
var _ca_rel: Array[PackedFloat64Array] = []
var _ca_pos: Dictionary = {}  # id -> posición en _ca_ids (vacío si un id se repite: entonces se recorre _ca_ids entero)
var _con_ventana: Array[Dictionary] = []  # eventos que abren una ventana de oportunidad (PR-07)
var _ventana_cat: Dictionary = {}  # categoría -> eventos de _con_ventana de esa categoría, en el mismo orden (mult_ventana se consulta por cada carta)
var _n_catalogo: int = -1
var _cat_extremos: Array = [null, null]  # primer y último evento del catálogo indexado (identidad: ver _al_dia)


func invalidar_indice() -> void:
	## El catálogo cambió (lo cargó MotorTurno.inicializar o le sumó eventos AgendasElenco.cargar): la próxima consulta rearma el índice.
	## Es la invalidación explícita en los puntos que cambian el catálogo; _al_dia queda como respaldo para cambios directos (pruebas).
	_n_catalogo = -1


func cargar_catalogo(eventos: Array) -> void:
	## Catálogo de eventos del motor (MotorTurno.inicializar): lo asigna e invalida el índice.
	(_ref.get_ref() as MotorTurno).catalogo_eventos.assign(eventos)
	invalidar_indice()


func _al_dia(cat: Array[Dictionary]) -> bool:
	## ¿El índice es del catálogo actual? Tamaño y los mismos objetos en las puntas (O(1): mult_ventana se consulta por cada carta).
	## Solo el tamaño no basta: otro catálogo del mismo largo (un escenario con eventos propios, épocas bloque 2) reusaría un índice ajeno.
	return _n_catalogo == cat.size() and (cat.is_empty() or (is_same(cat[0], _cat_extremos[0]) and is_same(cat[-1], _cat_extremos[1])))


func _indice() -> void:
	var _m: MotorTurno = _ref.get_ref()  # una sola resolución de la referencia débil por llamada (cada acceso a `m` cuesta ~0,5 us)
	var cat := _m.catalogo_eventos
	if _al_dia(cat):
		return
	_n_catalogo = cat.size()
	_cat_extremos = [null, null] if cat.is_empty() else [cat[0], cat[-1]]
	IndiceEventos.armar(self, cat)  # arma (o comparte con el motor anterior) los índices del catálogo


func semana_abs() -> int:
	## Semana absoluta de la carrera (los periodos reinician el turno, no esta cuenta).
	var _m: MotorTurno = _ref.get_ref()
	var e := _m.estado  # quien ya tiene el estado a mano la calcula en línea: 0,08 µs contra 0,45 de esta llamada
	return e.dias_carrera / e.dias_por_turno + e.turno_actual


func procesar_semana() -> Array[Dictionary]:
	## Paso 2 del turno: cumple lo pendiente, aplica los eventos programados de la semana y, en gobierno, reparte el ritmo de las fuentes
	## sin fecha (sim/ritmo_eventos.gd); fuera del gobierno, sortea el aleatorio con el director.
	var _m: MotorTurno = _ref.get_ref()  # una sola resolución de la referencia débil por llamada (cada acceso a `m` cuesta ~0,5 us)
	var e := _m.estado
	var mod := _m.mod
	var dia_inicio := e.dia_actual
	var dia_fin := dia_inicio + e.dias_por_turno - 1
	var ocurridos: Array[Dictionary] = _cumplir_pendientes()
	_indice()
	var grupo: Dictionary = _por_etapa.get(e.etapa, _NADA)
	var dias: PackedInt32Array = grupo["dias"] if grupo.has("dias") else PackedInt32Array()
	if nat != null:  # ruta nativa (docs/NATIVO.md; _cumplir_pendientes ya llamó a nativo()): las posiciones con día en la semana, en orden
		for i in nat.en_rango(dias, dia_inicio, dia_fin):
			_programado(grupo["prog"][i], ocurridos)
	else:
		for i in range(dias.size()):
			if dias[i] < dia_inicio or dias[i] > dia_fin:
				continue
			_programado(grupo["prog"][i], ocurridos)
	var inf := _m.economia.evento_informe()  # informe trimestral de la economía (§CL): un aviso más de la semana, fuera del catálogo
	if not inf.is_empty(): ocurridos.append(inf)
	var lp := mod.ley_presupuestos.evento()  # aviso del ingreso de la Ley de Presupuestos (sistemas v3, G)
	if not lp.is_empty(): ocurridos.append(lp)
	ocurridos.append_array(mod.vecinas.eventos_semana())  # elecciones de los vecinos en sus fechas reales (§EE)
	ocurridos.append_array(mod.personaje.eventos_semana())  # personaje (V3-17..19)
	ocurridos.append_array(mod.debate.eventos_semana(ocurridos))  # debates televisados (tienen fecha)
	ocurridos.append_array(mod.eventos_congreso())  # promesas a las bancadas y plebiscito (tienen fecha)
	if e.etapa == "gobierno":  # ritmo compartido (sim/ritmo_eventos.gd): lo urgente gasta fichas; agendas, voces y azar se turnan un cupo
		var cobrar: Array[Dictionary] = []  # lo que gasta fichas; primero sala de crisis, arcos del elenco y crisis de gabinete
		cobrar.append_array(mod.sala.eventos_semana())
		cobrar.append_array(mod.profundidad.eventos_semana())
		cobrar.append_array(mod.crisis_gab.eventos_semana())
		var urgentes := cobrar.size()
		var choques := mod.choques.eventos_semana()  # choques entre ministros (r12): portazos y salidas; no gastan fichas (el choque nuevo, abajo)
		cobrar.append_array(mod.tension.eventos_semana())  # + ultimátums de la coalición
		cobrar.append_array(mod.movil.eventos_semana())
		cobrar.append_array(mod.casos.eventos_semana())  # movilizaciones de gremios y casos de corrupción (r14)
		cobrar.append_array(mod.exterior.cumbres_semana())  # cumbres APEC, Alianza del Pacífico y Mercosur: con fecha, pero gastan ficha
		cobrar.append_array(mod.opos_gob.eventos_semana(ocurridos + cobrar if not cobrar.is_empty() else ocurridos))  # jugadas de la oposición (§C5-2)
		if urgentes > 0: ocurridos.append_array(cobrar.slice(0, urgentes))
		ocurridos.append_array(choques)
		if cobrar.size() > urgentes: ocurridos.append_array(cobrar.slice(urgentes))  # mismo orden que antes: sala, arcos, crisis, choques, tensión, movilizaciones, casos, cumbres
		ocurridos.append_array(mod.choques.abrir_semana(ocurridos))  # un choque nuevo solo en una semana sin otro evento de pantalla y con ficha (va antes de lo opcional del cupo)
		ocurridos.append_array(ritmo.cupo(ocurridos, cobrar, grupo))
		ocurridos.append_array(mod.vitrina.semana(ocurridos))  # deporte, ciencia y cultura: temporadas como aviso breve, fuera del cupo (docs/VITRINA.md)
	else:
		ocurridos.append_array(mod.profundidad.eventos_semana() + mod.crisis_gab.eventos_semana())
		var elegido := director.elegir_evento(grupo)
		if not elegido.is_empty():
			ocurridos.append(aplicar_evento(elegido))
	ocurridos.append_array(mod.cadena.eventos_semana(ocurridos))  # cadena nacional ofrecida (mira los hechos de la semana)
	if e.etapa == "gobierno":
		ritmo.cerrar_semana(ocurridos)
	for ev in ocurridos:
		TextoEs.contraer_evento(ev)  # «de el terremoto» -> «del terremoto» en todo lo armado con plantillas (R1-contenido)
	return ocurridos


func _programado(evt: Dictionary, ocurridos: Array[Dictionary]) -> void:
	if ((_ref.get_ref() as MotorTurno).estado.ciclo > 1 and evt.has("meta") and evt["meta"].has("fecha_real")) or (evt.has("area") and (_ref.get_ref() as MotorTurno).mod.vitrina.sin_inversion(evt, ocurridos)):
		return  # los hitos con fecha real ocurren una sola vez (primer periodo); los de un área que no se nota llegan como aviso breve (vitrina)
	ocurridos.append(aplicar_evento(MazoCampana.variante(_ref.get_ref() as MotorTurno, evt)))  # §R15: el evento fijo de campaña puede salir en otra versión


var nat: Object = null  # NucleoEventos (C++, sim/nativo.gd) o null: ruta GDScript; lo comparten RitmoEventos y AgendasElenco
var _nat_visto := false


func nativo() -> Object:
	## NucleoEventos (ruta nativa del paso de eventos, docs/NATIVO.md) o null; se decide una vez por motor.
	if not _nat_visto: _nat_visto = true; nat = Nativo.crear("NucleoEventos")
	return nat


func _cumple_requisitos(evt: Dictionary) -> bool:
	## Memoria de las decisiones: un evento puede exigir haber elegido cierta opción antes (`requiere.decision`), una relación mínima/máxima
	## con un actor, un rasgo de tu personaje (`requiere.rasgo`: sin él no es candidato y el sorteo no cambia) o, en una época, un día mínimo (`dia_min`).
	var rq: Variant = evt.get("requiere", null)
	if rq == null: return true
	if rq.has("rasgo") and not (_ref.get_ref() as MotorTurno).estado.partido.get("personaje", _NADA).get("rasgos", []).has(rq["rasgo"]): return false
	if rq.has("decision") and int((_ref.get_ref() as MotorTurno).estado.decisiones.get(String(rq["decision"]["evento"]), -1)) != int(rq["decision"]["idx"]): return false
	if rq.has("sin_sede_jugador") and (_ref.get_ref() as MotorTurno).mod.sede.bloquea_ministro(): return false  # el ministro no pide su candidatura si el jugador ya postuló
	if rq.has("dia_min") and (_ref.get_ref() as MotorTurno).estado.ciclo == 1 and (_ref.get_ref() as MotorTurno).estado.dia_actual < int(rq["dia_min"]): return false  # al azar desde ese día del mandato (mover_eventos de una época, R1 · terremoto de 1965)
	if rq.has("relacion"):
		var rel := relacion_actor(String(rq["relacion"]["actor"]))
		if rq["relacion"].has("max") and rel > float(rq["relacion"]["max"]): return false
		if rq["relacion"].has("min") and rel < float(rq["relacion"]["min"]): return false
	return true


func _cumplir_pendientes() -> Array[Dictionary]:
	var _m: MotorTurno = _ref.get_ref()  # una sola resolución de la referencia débil por llamada (cada acceso a `m` cuesta ~0,5 us)
	## Consecuencias programadas por decisiones anteriores: efectos diferidos y eventos en cadena que ya tocan esta semana.
	var res: Array[Dictionary] = []
	var est := _m.estado
	var ahora := est.dias_carrera / est.dias_por_turno + est.turno_actual  # = semana_abs()
	var vence := false  # la mayoría de las semanas no vence nada: la lista queda tal cual, sin rearmarla (§EX)
	if (nat if _nat_visto else nativo()) != null:
		vence = nat.vence(est.pendientes, ahora)  # = el recorrido de abajo, en C++
	else:
		for p in est.pendientes:
			if int(p["semana"]) <= ahora: vence = true; break
	if not vence: return res
	var quedan: Array[Dictionary] = []
	var fx := _m.fx
	var ecos := _m.mod.ecos
	for p in est.pendientes:
		if int(p["semana"]) > ahora:
			quedan.append(p)
			continue
		if p["tipo"] == "efecto":
			var efs: Array = p["efectos"]
			for ef in efs:
				fx.aplicar_efecto(ef, 1.0, "")
			var origen := String(p["origen"])
			var de_carta := bool(p.get("carta", false))
			res.append({"id": "dif_" + origen, "titulo": String(p["titulo"]) if p.has("titulo") else ecos.titulo(origen), "descripcion": ecos.texto(p) if de_carta else String(p.get("texto", "")), "hora": "09:00", "votacion": null, "efectos": efs, "menor": de_carta})
			est.registrar_accion("consecuencia", {"origen": p["origen"]}, true)
		else:
			_indice()
			if String(p["tipo"]) == "plazo" and _resuelta(p):
				continue  # cuenta regresiva desactivada: respondiste con una opción que resuelve la crisis
			var evt: Dictionary = CrisisLargas.rama(_m, _por_id, String(p["evento"])) if _por_id.has(String(p["evento"])) else {}  # el capítulo puede cambiar según cómo estés (§C5-3)
			if not evt.is_empty():  # vacío: el evento no está o una rama dice que ese capítulo no llega
				_m.estado.decisiones.erase(String(evt["id"]))  # un seguimiento puede repetirse en otro periodo
				res.append(aplicar_evento(evt))
	_m.estado.pendientes = quedan
	return res


var rel := RelacionesActores.new(self)  # marco de actores memoizado (sim/relaciones_actores.gd)


func relacion_actor(id: String) -> float: return rel.relacion(id)  # Relación (0-100) con un actor político según tus decisiones anteriores (memoizada).
func relaciones_memo() -> Array[Dictionary]: return rel.memo()  # Como relaciones_actores, memoizada y compartida (no se debe modificar).


var director: DirectorEventos  # elige el evento aleatorio de la semana (sim/director_eventos.gd)
var ritmo: RitmoEventos  # cupo semanal compartido por las fuentes sin fecha (sim/ritmo_eventos.gd)


func reconstruir() -> void:
	## Reconstruye la memoria del director de eventos a partir de lo ocurrido (tras restaurar un estado).
	director.reconstruir()


func aplicar_evento(evt: Dictionary) -> Dictionary:
	## Aplica un evento (efectos, votación y TC si los tiene), lo registra y desbloquea cartas ligadas; devuelve lo que muestra la interfaz.
	var _m: MotorTurno = _ref.get_ref()  # una sola resolución de la referencia débil por llamada (cada acceso a `m` cuesta ~0,5 us)
	var res := {"id": evt["id"], "titulo": evt["titulo"], "descripcion": evt["descripcion"], "hora": evt["hora_etiqueta"], "votacion": null, "efectos": evt["efectos_base"], "familia": evt.get("familia", "")}  # la familia elige la ilustración (antes no llegaba y casi ningún evento la mostraba)
	_m.economia.choque_evento(String(evt["id"]))
	_m.mod.indices.choque_evento(evt)  # índices sociales: desastres por familia y choques del empleo por id
	if evt.has("opciones") and not _m.legal.sin_congreso() and (evt["opciones"] as Array).any(func(o: Dictionary) -> bool: return o.has("congreso")):
		res["descripcion"] = "%s Con tu bancada y tus aliados, tu postura prospera con un %d %% de probabilidad." % [String(evt["descripcion"]), roundi(100.0 * prob_bloqueo())]
	if evt.has("plazo"):  # crisis con cuenta regresiva (PR-07): si no la resuelves a tiempo, escala
		var pz: Dictionary = evt["plazo"]
		_m.estado.pendientes.append({"tipo": "plazo", "semana": semana_abs() + int(pz["semanas"]), "origen": String(evt["id"]), "evento": String(pz["evento"]), "resuelven": (pz["resuelven"] as Array).map(func(i: Variant) -> int: return int(i))})  # enteros: el JSON los trae como float
		res["descripcion"] = "%s Cuenta regresiva: %d semanas para resolverla antes de que escale. Si la resuelves esta semana, rinde más." % [String(res["descripcion"]), int(pz["semanas"])]
		res["plazo"] = int(pz["semanas"])
	if evt.has("ventana"):  # ventana de oportunidad (PR-07): por unas semanas, las cartas de un área rinden más
		res["descripcion"] = "%s Ventana de oportunidad: %d semanas." % [String(res["descripcion"]), int(evt["ventana"]["semanas"])]
		res["ventana"] = int(evt["ventana"]["semanas"])
	CrisisLargas.capitulo(_m, String(evt["id"]), res)  # «Terremoto · capítulo 3» (§C5-3)
	if evt.has("escena"):
		res["escena"] = evt["escena"]  # debate o entrevista de varias rondas: la interfaz muestra el avance
	if evt.has("modelo_3d"):
		res["modelo_3d"] = evt["modelo_3d"]  # baños del Metro: la interfaz ofrece «Ver en 3D» (game/componentes/banos_3d.gd); solo presentación
	var aplicar := true
	res["menor"] = director.es_menor(evt)  # aviso breve, no pantalla completa
	var opciones: Variant = evt.get("opciones", null)
	if opciones != null:  # evento con decisión (PR-07/PR-08): los efectos dependen de la respuesta del jugador (decidir)
		res["opciones"] = opciones
		res["efectos"] = []
		aplicar = false
	elif evt.has("historia"):  # evento de época sin decisión: lo que pasó se lee junto al aviso (con decisión, después: decidir)
		res["historia"] = evt["historia"]
	if bool(evt.get("memoria", false)):
		res["memoria"] = true  # aviso de memoria (EscenarioEventos): las redes, la cadena nacional, la prensa y el noticiero no lo usan
		res["fuente"] = String(evt.get("fuente", ""))  # R1-dictadura: la hoja de memoria muestra la fuente y la fecha real (solo salida)
		res["fecha_real"] = String((evt.get("meta", {}) as Dictionary).get("fecha_real", "")) if evt.get("meta") is Dictionary else ""; res["fecha_aproximada"] = evt.get("meta") is Dictionary and bool((evt["meta"] as Dictionary).get("fecha_aproximada", false))
	var v: Variant = evt.get("votacion", null) if not _m.legal.sin_congreso() else null  # sin Congreso (EscenarioCamaras): rige como decreto
	if v != null and String(v.get("modo", "")) == "acusacion":  # §FB #110: acusación constitucional (Cámara: ¿ha lugar?; Senado como jurado)
		var ac := _m.legal.acusacion(_m.estado, v["quorum_camara"], v["quorum_senado"], float(v.get("recargo_votos", 0.0)))
		aplicar = not bool(ac["culpable"])
		ac["destituido"] = {} if aplicar else _m.gabinete.revisar_renuncia(String(v["ministerio"]), true)  # culpable: queda destituido (Art. 53 n.º 1)
		if not aplicar:
			_m.fx.sumar_ind("capital", -float(_m.catalogo_leyes["congreso"]["penal_capital_rechazo"]), "el Senado acogió una acusación constitucional")
		res["votacion"] = {"voto": ac, "tc": {"recurso": false, "cae": false}, "aprobada": aplicar, "origen": "camara", "modo": "acusacion"}
	elif v != null:
		var voto := _m.legal.votar(_m.estado, String(v["tipo_ley"]), int(v["votos_firmes_base"]) if v.get("votos_firmes_base", null) != null else -1)
		var tc := _m.legal.resolver_tc(String(v["tipo_ley"]), float(v.get("prob_exito_tc", -1.0)))
		aplicar = bool(voto["aprobada"]) and not bool(tc["cae"])
		res["votacion"] = {"voto": voto, "tc": tc, "aprobada": aplicar, "origen": String(v.get("origen", "camara"))}
		if not bool(voto["aprobada"]):
			_m.fx.sumar_ind("capital", -float(_m.catalogo_leyes["congreso"]["penal_capital_rechazo"]))
		elif bool(tc["cae"]):
			_m.mod.sistemas.cae_tc()  # §R12: capital y aprobación (sim/sistemas_r8.gd)
	if v != null:
		res["votacion"]["oficialismo"] = _m.legal.oficialismo(_m.estado)  # §FB #65: el hemiciclo marca los asientos del gobierno
	if aplicar and opciones == null:
		for ef in evt["efectos_base"]:
			_m.fx.aplicar_efecto(ef, 1.0, "")
	_m.estado.registrar_accion("evento", {"id": evt["id"], "aplicado": aplicar}, true)
	director.registrar(evt, semana_abs())  # deja constancia en lo ocurrido y en el historial del director
	_m.mazo.incorporar(_m.mazo.ids_con_disponibilidad("evento", String(evt["id"])))  # desbloquea cartas ligadas a este evento
	_m.mazo.por_hecho(evt)  # §FB: el hecho trae al tope del mazo una carta para responderlo (no un aviso de memoria: MazoAuxiliar)
	return res


func relacion_exterior(iso: String, base: float) -> float:
	## Relación con un país vecino: valor base (data/vecinos.json) + efecto de los eventos «vecino» ya ocurridos en la partida (sin estado nuevo).
	var _m: MotorTurno = _ref.get_ref()  # una sola resolución de la referencia débil por llamada (§EX)
	var rel := base
	var ocu := _m.estado.eventos_ocurridos
	for ev in gest.eventos_de(_m.catalogo_eventos, iso):  # los eventos de ese país, en el orden del catálogo (GestionesExteriores)
		if ocu.has(ev[0]):
			rel += ev[1]
	for g in gest.gestiones(_m).get(iso, []):
		rel += float(g["relacion"])
	rel += _m.mod.vecinas.delta_relacion(iso)  # elecciones vecinas ya ocurridas (§EE)
	rel += _m.mod.exterior.delta_relacion(iso)  # tensiones, tratados y cumbres con los vecinos (15-dic-2026)
	return clampf(rel, 0.0, 100.0)


func gestiones_exteriores() -> Dictionary:
	## PR-06: cartas de política exterior jugadas en la partida, por país: {iso: [{carta, titulo, relacion, turno}]}. Sirve para
	## la relación con el vecino y para los pines del mapa del continente. Se deriva del registro de acciones (sin estado nuevo), poniéndose
	## al día solo con las acciones nuevas (GestionesExteriores, §R12-R14 rendimiento). Solo lectura.
	return gest.gestiones(_ref.get_ref() as MotorTurno)


var gest := GestionesExteriores.new()  # cachés de gestiones_exteriores y relacion_exterior (no es estado)


func decidir(evento_id: String, idx: int) -> Dictionary:
	var _m: MotorTurno = _ref.get_ref()  # una sola resolución de la referencia débil por llamada (cada acceso a `m` cuesta ~0,5 us)
	## Responde a un evento con opciones (no gasta movimientos): aplica los efectos de la opción y queda registrado para el replay.
	if not evento_id.begins_with("evt_"):  # los del catálogo no son de ningún módulo
		if evento_id.begins_with("pjp_"): return _m.mod.profundidad.decidir(evento_id, idx)  # arcos de los personajes (sim/arcos_personajes.gd)
		if evento_id.begins_with("chq_"): return _m.mod.choques.decidir(evento_id, idx)  # choques entre ministros (sim/choques_ministros.gd)
		if evento_id.begins_with("mov_"): return _m.mod.movil.decidir(evento_id, idx)  # movilizaciones de gremios (sim/movilizaciones.gd)
		if evento_id.begins_with("caso_"): return _m.mod.casos.decidir(evento_id, idx)  # casos de corrupción (sim/casos_corrupcion.gd)
		if evento_id.begins_with(Nombramientos.PREFIJO): return _m.mod.nom.decidir(evento_id, idx)  # nombrados por quina (§IN, sim/nombramientos.gd)
		if evento_id.begins_with("vrg_"): return _m.mod.voz.decidir(evento_id, idx)  # voces regionales (sim/voz_regional_eventos.gd)
		if evento_id.begins_with("exg_"): return _m.mod.exterior.decidir(evento_id, idx)  # incidentes y cumbres con los vecinos (sim/motor_exterior.gd)
		if evento_id.begins_with(OposicionGobierno.PREFIJO): return _m.mod.opos_gob.decidir(evento_id, idx)  # jugadas de la oposición (§C5-2)
		if evento_id.begins_with(CampanaDecisiones.PREFIJO): return _m.mod.campana_dec.decidir(evento_id, idx)  # decisiones de campaña (§R9)
	_indice()
	var evt: Dictionary = MazoCampana.con_variante(_m, _por_id.get(evento_id, {})) if _m.estado.extra.has("camp_var") else _por_id.get(evento_id, {})  # §R15
	if evt.is_empty() or not evt.has("opciones") or not _m.estado.eventos_ocurridos.has(evento_id):
		return {"ok": false, "razon": "evento_sin_decision"}
	if _m.estado.decisiones.has(evento_id):
		return {"ok": false, "razon": "ya_decidido"}
	var ops: Array = evt["opciones"]
	if idx < 0 or idx >= ops.size():
		return {"ok": false, "razon": "opcion_invalida"}
	var op: Dictionary = ops[idx]
	_m.fx.causa_en_curso = "tu decisión en «%s»" % (_m.mod.autoridades.titulo(evt) if evento_id.begins_with("ag_") else String(evt.get("titulo", evento_id)))  # «¿Por qué pasó esto?», solo salida: con quien firmó
	for ef in op["efectos"]:
		_m.fx.aplicar_efecto(ef, 1.0, "")
	var salio_mal := false
	var exito: Array = []
	if op.has("congreso"):  # votación del gobierno rival: tu bancada decide si la postura prospera
		var pb := prob_bloqueo()
		salio_mal = _m.rng.randf() >= pb
		exito = op["congreso"]["exito"] if not salio_mal else []
		for ef in exito:
			_m.fx.aplicar_efecto(ef, 1.0, "")
		if salio_mal:
			for ef in op["congreso"]["derrota"]:
				_m.fx.aplicar_efecto(ef, 1.0, "")
	elif op.has("riesgo") and _m.rng.randf() < float(op["riesgo"]["prob"]):  # opción arriesgada: puede salir mal
		salio_mal = true
		for ef in op["riesgo"]["efectos"]:
			_m.fx.aplicar_efecto(ef, 1.0, "")
	_m.fx.causa_en_curso = ""
	var ahora := semana_abs()
	var futuro := 0
	if op.has("diferido"):
		futuro = int(op["diferido"]["semanas"])
		_m.estado.pendientes.append({"tipo": "efecto", "semana": ahora + futuro, "origen": evento_id, "efectos": op["diferido"]["efectos"], "texto": String(op["diferido"].get("texto", ""))})
	if op.has("cadena"):
		futuro = maxi(futuro, int(op["cadena"]["semanas"]))
		_m.estado.pendientes.append({"tipo": "evento", "semana": ahora + int(op["cadena"]["semanas"]), "origen": evento_id, "evento": String(op["cadena"]["evento"])})
	var rapida := _bono_rapidez(evt, evento_id, idx, ahora)  # §DT-3: crisis resuelta a tiempo (y con ingenio) rinde más
	_m.estado.decisiones[evento_id] = idx
	_m.mod.vitrina.decision(evt, op)  # un evento de deporte, ciencia o cultura con plata sube el nivel del área (docs/VITRINA.md)
	_m.estado.registrar_entrada("decision", {"evento": evento_id, "idx": idx})
	_m.estado.registrar_accion("decision", {"evento": evento_id, "idx": idx, "mal": salio_mal}, true)
	var renuncia := _m.gabinete.revisar_renuncia(String(evt["actor"]["id"])) if evt.has("actor") else {}
	return {"ok": true, "renuncia": renuncia, "efectos": op["efectos"] + exito, "salio_mal": salio_mal, "efectos_riesgo": op.get("riesgo", {}).get("efectos", op.get("congreso", {}).get("derrota", [])) if salio_mal else [], "futuro": futuro, "congreso": op.has("congreso"), "rapida": rapida, "historia": String(evt.get("historia", ""))}  # historia: épocas


func _bono_rapidez(evt: Dictionary, evento_id: String, idx: int, ahora: int) -> Array:
	## §DT-3: si la opción resuelve una crisis con cuenta regresiva aún abierta y se elige dentro de crisis_rapidas.semanas_rapidas
	## desde que ocurrió, aplica bono_rapidez (y bono_ingenio si la opción es la ingeniosa). Devuelve los efectos aplicados ([] si no).
	var _m: MotorTurno = _ref.get_ref()
	if not evt.has("plazo") or not (evt["plazo"]["resuelven"] as Array).any(func(i: Variant) -> bool: return int(i) == idx):
		return []
	var cfg: Dictionary = _m.catalogo_leyes["crisis_rapidas"]
	for p in _m.estado.pendientes:
		if String(p["tipo"]) == "plazo" and String(p["origen"]) == evento_id and ahora - (int(p["semana"]) - int(evt["plazo"]["semanas"])) <= int(cfg["semanas_rapidas"]):
			var efs: Array = (cfg["bono_rapidez"] as Array) + ((cfg["bono_ingenio"] as Array) if bool(evt["opciones"][idx].get("ingenio", false)) else [])
			for ef in efs:
				_m.fx.aplicar_efecto(ef, 1.0, "")
			return efs
	return []


func prob_bloqueo() -> float:
	var _m: MotorTurno = _ref.get_ref()  # una sola resolución de la referencia débil por llamada (cada acceso a `m` cuesta ~0,5 us)
	## Probabilidad de que tu postura prospere en el Congreso (oposición): bancada propia y aliados del Senado más la cohesión del partido.
	var c: Dictionary = _m.catalogo_leyes["oposicion"]["congreso"]
	if _m.legal.sin_congreso():  # época sin Congreso (§FD): no hay votación que bloquear, la postura queda en el mínimo
		return float(c["min"])
	var ce: Dictionary = _m.estado.extra.get("congreso", {})
	var propios := float(ce.get("senadores", _m.estado.partido.get("escanos_propios", _m.catalogo_leyes["congreso"]["escanos_propios_defecto"]))) + float(ce.get("pacto_senadores", 0)) + float(_m.estado.apoyo_coalicion["senado"])  # #190: bancada elegida si la hubo
	var p := float(c["base"]) + float(c["peso_escanos"]) * propios / float(_m.catalogo_leyes["hemiciclo"]["total_senadores"]) + float(c["peso_cohesion"]) * (_m.estado.ind("cohesion") - 50.0)
	return clampf(p + _m.oposicion.bono_bloqueo(), float(c["min"]), float(c["max"]))


func relaciones_actores() -> Array[Dictionary]:
	## Marco de actores (PR-24): [{id, nombre, relacion}] solo de los actores con quienes ya decidiste algo; derivado de estado.decisiones.
	return rel.calcular()


func _resuelta(p: Dictionary) -> bool:
	## La crisis con cuenta regresiva quedó resuelta si se respondió con una de sus opciones que la resuelven (comparación entera:
	## tras una instantánea los números vuelven del JSON como float).
	var idx := int((_ref.get_ref() as MotorTurno).estado.decisiones.get(String(p["origen"]), -1))
	return (p["resuelven"] as Array).any(func(i: Variant) -> bool: return int(i) == idx)


func cuentas_regresivas() -> Array[Dictionary]:
	## Crisis con cuenta regresiva aún abiertas (PR-07): [{id, titulo, semanas}] con las semanas que faltan para que escalen.
	var _m: MotorTurno = _ref.get_ref()
	_indice()
	var res: Array[Dictionary] = []
	var ahora := semana_abs()
	for p in _m.estado.pendientes:
		if String(p["tipo"]) != "plazo" or _resuelta(p):
			continue
		res.append({"id": String(p["origen"]), "titulo": String(_por_id.get(String(p["origen"]), {}).get("titulo", "")), "semanas": int(p["semana"]) - ahora})
	return res


func mult_ventana(categoria: String) -> float:
	## Multiplicador de las cartas de una categoría por las ventanas de oportunidad abiertas (PR-07). Se deriva de lo ocurrido y
	## de las decisiones (sin estado nuevo): la ventana dura `semanas` desde el evento y, si pide una opción, solo se abre con ella.
	var _m: MotorTurno = _ref.get_ref()
	if not _al_dia(_m.catalogo_eventos):  # = _indice() sin volver a resolver el motor (se llama en cada carta jugada, §EX)
		_indice()
	var mult := 1.0
	var lista: Variant = _ventana_cat.get(categoria)
	if lista == null: return mult
	var est := _m.estado
	var ahora := est.dias_carrera / est.dias_por_turno + est.turno_actual  # = semana_abs()
	var ocu := est.eventos_ocurridos
	for evt: Dictionary in lista:
		var cuando: Variant = ocu.get(evt["id"])
		if cuando == null:
			continue
		var v: Dictionary = evt["ventana"]
		if ahora - int(cuando) >= int(v["semanas"]) or (v.has("opcion") and int(est.decisiones.get(evt["id"], -1)) != int(v["opcion"])):
			continue
		mult *= float(v["factor"])
	return mult


func ventanas_abiertas() -> Array[Dictionary]:
	## Ventanas de oportunidad abiertas (PR-07): [{id, titulo, categoria, factor, semanas}] con las semanas que les quedan.
	var _m: MotorTurno = _ref.get_ref()
	_indice()
	var res: Array[Dictionary] = []
	var ahora := semana_abs()
	for evt in _con_ventana:
		var v: Dictionary = evt["ventana"]
		var id := String(evt["id"])
		if not _m.estado.eventos_ocurridos.has(id) or (v.has("opcion") and int(_m.estado.decisiones.get(id, -1)) != int(v["opcion"])):
			continue
		var quedan := int(v["semanas"]) - (ahora - int(_m.estado.eventos_ocurridos[id]))
		if quedan > 0:
			res.append({"id": id, "titulo": String(evt["titulo"]), "categoria": String(v["categoria"]), "factor": float(v["factor"]), "semanas": quedan})
	return res
