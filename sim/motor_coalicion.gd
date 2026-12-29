class_name MotorCoalicion
extends RefCounted
## Coalición (DISENO_V2 §10): partidos aliados ficticios con ideología propia que piden cuotas de poder (ministerios, asesores, cartas).
## Su satisfacción afecta la cohesión, los escaños que votan con el gobierno y los movimientos internos.

var _ref: WeakRef  # referencia débil: evita el ciclo RefCounted motor <-> módulo
var m: MotorTurno:
	get:
		return _ref.get_ref() as MotorTurno
var partidos: Dictionary = {}  # id -> partido aliado posible (data/coalicion.json)
var _bloques := false  # true si el escenario declaró bloques que votan unidos (sim/escenario_bloques.gd)


func _init(p_motor: MotorTurno) -> void:
	_ref = weakref(p_motor)


func cargar(lista: Array) -> void:
	## Carga el catálogo de los partidos de la coalición.
	partidos.clear()
	for p in lista:
		partidos[String(p["id"])] = p
	_bloques = EscenarioBloques.hay(lista)


var _cfg_c: Dictionary = {}  # caché de la sección de leyes (los datos no se reemplazan durante la partida; solo se ajustan en su lugar)


func _cfg() -> Dictionary:
	if _cfg_c.is_empty():
		_cfg_c = (_ref.get_ref() as MotorTurno).catalogo_leyes["coalicion"]
	return _cfg_c


func afinidad(id: String) -> float:
	## 1 = misma ideología que el partido del jugador; 0 = distancia >= distancia_max (ejes eco/inst).
	var _m: MotorTurno = _ref.get_ref()  # una sola resolución de la referencia débil por llamada (§EX)
	var ide: Dictionary = partidos[id]["ideologia"]
	var dist := Vector2(float(ide["eco"]) - float(_m.estado.partido.get("eje_eco", 0.0)), float(ide["inst"]) - float(_m.estado.partido.get("eje_inst", 0.0))).length()
	return clampf(1.0 - dist / float(_cfg()["distancia_max"]), 0.0, 1.0)


func adoptar_partido_propio(id: String) -> void:
	## PR-01: quien entra a un partido existente lo lleva como aliado permanente que pide poder (sus ministerios) y castiga si se le ignora.
	var _m: MotorTurno = _ref.get_ref()  # una sola resolución de la referencia débil por llamada (§EX)
	if not partidos.has(id):
		return
	var pet: Dictionary = partidos[id]["peticion"]
	var mins: Array = []
	for mid in partidos[id]["ministerios_pedidos"]:
		if _m.gabinete.tiene_ministerio(String(mid)) and mins.size() < int(pet["ministerios"]):
			mins.append(mid)  # las cuotas se guardan por ministerio (cargo), no por persona
	_m.estado.coalicion[id] = {"satisfaccion": _sat_inicial(id), "ministros": mins, "asesores": [], "propio": true}


func _sat_inicial(id: String) -> float:
	## Satisfacción con que parte un partido al entrar: la de leyes.json más su apoyo inicial del escenario (sim/escenario_apoyo.gd; 0 sin él).
	return float(_cfg()["satisfaccion_inicial"]) + EscenarioApoyo.de(partidos[id])


func _n_aliados() -> int:
	return (_ref.get_ref() as MotorTurno).estado.coalicion.values().filter(func(c: Dictionary) -> bool: return not bool(c.get("propio", false))).size()


func unirse(id: String) -> Dictionary:
	## Invita a un partido a la coalición del gobierno; devuelve {ok, razon}.
	var est := (_ref.get_ref() as MotorTurno).estado
	if est.etapa != "campana" and est.etapa != "gobierno" and est.etapa != "oposicion":
		return {"ok": false, "razon": "partida_terminada"}
	if not partidos.has(id):
		return {"ok": false, "razon": "partido_inexistente"}
	if est.coalicion.has(id):
		return {"ok": false, "razon": "ya_aliado"}
	if EscenarioCamaras.es_institucional((_ref.get_ref() as MotorTurno).catalogo_leyes["hemiciclo"], id):
		return {"ok": false, "razon": "institucional"}  # senadores designados y vitalicios (1990-2006): votan, no se alían
	if _n_aliados() >= int(_cfg()["max_aliados"]):
		return {"ok": false, "razon": "limite_aliados"}
	if est.etapa == "gobierno" and (_ref.get_ref() as MotorTurno).mod.tension.bloquea_union(id):
		return {"ok": false, "razon": "rencor_coalicion"}  # rompió contigo: vuelve solo reconciliándose
	est.registrar_entrada("coalicion", {"accion": "unirse", "id": id})
	est.coalicion[id] = {"satisfaccion": _sat_inicial(id), "ministros": [], "asesores": []}
	_recalcular_apoyo()
	est.registrar_accion("coalicion_unirse", {"id": id, "afinidad": snappedf(afinidad(id), 0.01)})
	return {"ok": true, "afinidad": afinidad(id)}


func salir(id: String, ruptura: bool = false) -> Dictionary:
	## Saca a un partido de la coalición (con ruptura si se va enojado); devuelve {ok, razon}.
	var _m: MotorTurno = _ref.get_ref()  # una sola resolución de la referencia débil por llamada (cada acceso a `m` cuesta ~0,5 us)
	var est := _m.estado
	if not est.coalicion.has(id):
		return {"ok": false, "razon": "no_aliado"}
	if not ruptura and bool(est.coalicion[id].get("propio", false)):
		return {"ok": false, "razon": "partido_propio"}  # tu partido no se abandona: se rompe solo si lo desatiendes
	if not ruptura:
		est.registrar_entrada("coalicion", {"accion": "salir", "id": id})
	est.coalicion.erase(id)
	_recalcular_apoyo()
	if est.etapa == "gobierno":  # romper un pacto cuesta cohesión y capital político
		var dep := dependencia()
		_m.fx.sumar_ind("cohesion", -float(_cfg()["penal_ruptura_cohesion"]) * dep, "un aliado rompió la coalición")
		_m.fx.sumar_ind("capital", -float(_cfg()["penal_ruptura_capital"]) * dep)
		if ruptura:
			_m.mod.tension.al_romper(id)  # aprobación, rencor en el Congreso y aviso (sim/coalicion_tension.gd)
	est.registrar_accion("coalicion_ruptura" if ruptura else "coalicion_salida", {"id": id})
	return {"ok": true}


func asignar_cuota(id: String, tipo: String, valor: String, quitar: bool = false) -> Dictionary:
	var _m: MotorTurno = _ref.get_ref()  # una sola resolución de la referencia débil por llamada (cada acceso a `m` cuesta ~0,5 us)
	## tipo "ministerio" (id de ministro del gabinete) o "asesor" (id de asesor contratado), entregado al partido aliado.
	var est := _m.estado
	if not est.coalicion.has(id):
		return {"ok": false, "razon": "no_aliado"}
	if tipo != "ministerio" and tipo != "asesor":
		return {"ok": false, "razon": "tipo_invalido"}
	var clave := "ministros" if tipo == "ministerio" else "asesores"
	var lista: Array = est.coalicion[id][clave]
	if tipo == "ministerio":
		valor = _m.gabinete.slot_de(valor)
	if quitar:
		if not lista.has(valor):
			return {"ok": false, "razon": "no_asignado"}
	else:
		if tipo == "ministerio":
			valor = _m.gabinete.slot_de(valor)  # se acepta el id de un candidato: la cuota es del ministerio
		if not (_m.gabinete.tiene_ministerio(valor) if tipo == "ministerio" else est.asesores.has(valor)):
			return {"ok": false, "razon": "fuera_del_gabinete" if tipo == "ministerio" else "asesor_no_contratado"}
		for otro in est.coalicion.values():
			if otro[clave].has(valor):
				return {"ok": false, "razon": "ya_asignado"}
	est.registrar_entrada("cuota", {"id": id, "clase": tipo, "valor": valor, "quitar": quitar})
	if quitar:
		lista.erase(valor)
	else:
		lista.append(valor)
	return {"ok": true, "cumplimiento": cumplimiento(id)}


func cumplimiento(id: String) -> float:
	var _m: MotorTurno = _ref.get_ref()  # una sola resolución de la referencia débil por llamada (cada acceso a `m` cuesta ~0,5 us)
	## Fracción 0..1 de la petición del partido (ministerios y asesores asignados que siguen vigentes).
	var pet: Dictionary = partidos[id]["peticion"]
	var c: Dictionary = _m.estado.coalicion[id]
	var vig_min: int = c["ministros"].filter(func(x: String) -> bool: return _m.gabinete.tiene_ministerio(x)).size()
	var vig_ase: int = c["asesores"].filter(func(x: String) -> bool: return _m.estado.asesores.has(x)).size()
	var demanda := int(pet["ministerios"]) + int(pet["asesores"])
	if demanda == 0:
		return 1.0
	return float(mini(vig_min, int(pet["ministerios"])) + mini(vig_ase, int(pet["asesores"]))) / float(demanda)


func objetivo(id: String) -> float:
	## Satisfacción hacia la que tiende un aliado según se cumplan sus peticiones y su afinidad ideológica.
	var _m: MotorTurno = _ref.get_ref()  # una sola resolución de la referencia débil por llamada (§EX)
	var luna := LunaDeMiel.valor(_m.catalogo_leyes, LunaDeMiel.intensidad(_m.estado, _m.catalogo_leyes), "bono_satisfaccion")  # luna de miel: los aliados parten más contentos
	return minf(100.0, 100.0 * cumplimiento(id) * (1.0 - float(_cfg()["peso_ideologia"]) * (1.0 - afinidad(id))) + luna)


func carta_jugada(carta: Dictionary) -> void:
	## Jugar cartas de las categorías que pide un aliado mejora su satisfacción.
	## Y las de una categoría que rechaza la empeoran.
	var _m: MotorTurno = _ref.get_ref()  # una sola resolución de la referencia débil por llamada (§EX)
	var cambio := false
	var coal: Dictionary = _m.estado.coalicion  # una sola resolución de la referencia débil; el recorrido solo cambia valores, no claves (§EX)
	var cat: Variant = carta["categoria"]
	for id in coal:
		var c: Dictionary = coal[id]
		if partidos[id]["categorias_pedidas"].has(cat):
			c["satisfaccion"] = minf(100.0, float(c["satisfaccion"]) + float(_cfg()["bono_carta_afin"]))
			cambio = true
			if _m.estado.etapa == "gobierno":
				_m.mod.tension.carta_jugada(c, true)  # rumbo: lo acercas a su línea
		elif partidos[id]["categorias_rechazadas"].has(cat):
			c["satisfaccion"] = maxf(0.0, float(c["satisfaccion"]) - float(_cfg()["penal_carta_rechazada"]))
			cambio = true
			if _m.estado.etapa == "gobierno":
				_m.mod.tension.carta_jugada(c, false)  # rumbo: te alejas de su línea
	if cambio:  # el apoyo en el Congreso solo se recalcula si cambió alguna satisfacción
		_recalcular_apoyo()


func mult_carta(carta: Dictionary) -> float:
	## Multiplicador del efecto de una carta de gobierno: un aliado satisfecho potencia las cartas de las categorías que pide;
	## uno descontento (bajo el umbral de malestar) frena las que rechaza. Sin aliados vale 1.
	var _m: MotorTurno = _ref.get_ref()  # una sola resolución de la referencia débil por llamada (§EX)
	var coal: Dictionary = _m.estado.coalicion  # una sola resolución de la referencia débil (cada acceso a `m` cuesta ~0,5 us)
	if coal.is_empty():
		return 1.0
	var cfg := _cfg()
	var bono := 0.0
	var cat: Variant = carta["categoria"]
	for id in coal:
		var sat := float(coal[id]["satisfaccion"])
		if sat >= float(cfg["umbral_satisfechos"]) and partidos[id]["categorias_pedidas"].has(cat):
			bono += float(cfg["bono_efecto_afin"])
		elif sat < float(cfg["umbral_malestar"]) and partidos[id]["categorias_rechazadas"].has(cat):
			bono -= float(cfg["penal_efecto_rechazada"])
	return 1.0 + clampf(bono, -float(cfg["tope_bono_efecto"]), float(cfg["tope_bono_efecto"]))


func amanecer() -> void:
	## Cada turno de gobierno: la satisfacción converge a su objetivo y se aplican cohesión, votos y movimientos internos.
	var _m: MotorTurno = _ref.get_ref()
	var est := _m.estado
	if est.coalicion.is_empty():  # sin aliados no hay ánimo, cargos, ultimátums ni votos que mover (= el resto con las listas vacías)
		est.apoyo_coalicion = {"senado": 0, "camara": 0}
		return
	var cfg := _cfg()
	var cohesion := 0.0
	var todos_satisfechos := not est.coalicion.is_empty()
	for id in est.coalicion.keys():
		var c: Dictionary = est.coalicion[id]
		c["satisfaccion"] = float(c["satisfaccion"]) + (objetivo(id) - float(c["satisfaccion"])) * float(cfg["convergencia"])
		cohesion += (float(c["satisfaccion"]) - 50.0) / 50.0 * float(cfg["cohesion_por_aliado"])
		todos_satisfechos = todos_satisfechos and float(c["satisfaccion"]) >= float(cfg["umbral_satisfechos"])
	if cohesion < 0.0:
		cohesion *= dependencia()  # §ED: el independiente depende menos de los partidos
	if cohesion != 0.0:
		_m.fx.sumar_ind("cohesion", cohesion, "ánimo de los partidos de tu coalición")
	_exigir_cargos(est, cfg)
	_m.mod.tension.amanecer()  # ultimátums, rumbo y salidas al vencer el plazo (sim/coalicion_tension.gd)
	for id in est.coalicion.keys():  # un aliado muy insatisfecho rompe el pacto
		if float(est.coalicion[id]["satisfaccion"]) < float(cfg["umbral_ruptura"]):
			salir(id, true)
	var malestar := est.coalicion.values().any(func(c: Dictionary) -> bool: return float(c["satisfaccion"]) < float(cfg["umbral_malestar"]))
	if malestar:
		est.internos_actual = maxi(0, est.internos_actual - int(cfg["penal_internos_malestar"]))
	elif todos_satisfechos:
		est.internos_actual += int(cfg["bono_internos_satisfechos"])
	_recalcular_apoyo()


func dependencia() -> float:
	## §ED («3 menos dependencia»): multiplicador de lo que te cuestan los aliados enojados (1 = normal; menor si tu afiliación lo fija).
	var _m: MotorTurno = _ref.get_ref()  # una sola resolución de la referencia débil por llamada (§EX)
	var op: Dictionary = _m.catalogo_leyes["afiliacion"]["opciones"].get(String(_m.estado.partido.get("afiliacion", "")), {})
	return float(op.get("factor_dependencia", 1.0))


func exige_cargos(id: String) -> bool:
	## Partido que pide poder y castiga (§ED, «4 si»): el marcado en data/coalicion.json y tu partido si entraste a uno existente.
	return bool(partidos.get(id, {}).get("exige_cargos", false)) or bool((_ref.get_ref() as MotorTurno).estado.coalicion.get(id, {}).get("propio", false))


func _cargos_faltan(id: String) -> bool:
	var pedidos := int(partidos[id]["peticion"]["ministerios"])
	var _m: MotorTurno = _ref.get_ref()
	var vig: int = m.estado.coalicion[id]["ministros"].filter(func(x: String) -> bool: return _m.gabinete.tiene_ministerio(x)).size()
	return vig < pedidos


func _exigir_cargos(est: EstadoSimulacion, cfg: Dictionary) -> void:
	## Cuenta las semanas sin los ministerios pedidos; pasada la gracia, castiga cada semana con capital y cohesión.
	var _m: MotorTurno = _ref.get_ref()  # una sola resolución de la referencia débil por llamada (§EX)
	if est.etapa != "gobierno" or not cfg.has("exigencia"):
		return
	var ex: Dictionary = cfg["exigencia"]
	for id in est.coalicion.keys():
		if not exige_cargos(id):
			continue
		var c: Dictionary = est.coalicion[id]
		c["semanas_sin_cargos"] = int(c.get("semanas_sin_cargos", 0)) + 1 if _cargos_faltan(id) else 0
		if int(c["semanas_sin_cargos"]) > int(ex["semanas_gracia"]):
			var dep := dependencia()
			_m.fx.sumar_ind("capital", -float(ex["castigo_capital"]) * dep, "%s exige sus cargos" % String(partidos[id]["sigla"]))
			_m.fx.sumar_ind("cohesion", -float(ex["castigo_cohesion"]) * dep, "%s exige sus cargos" % String(partidos[id]["sigla"]))


func _recalcular_apoyo() -> void:
	var _m: MotorTurno = _ref.get_ref()  # una sola resolución de la referencia débil por llamada (cada acceso a `m` cuesta ~0,5 us)
	if _m.estado.coalicion.is_empty():  # nadie aporta votos: las sumas de abajo dan 0
		_m.estado.apoyo_coalicion = {"senado": 0, "camara": 0}
		return
	var sen := 0.0
	var cam := 0.0
	var pacto: Array = _m.estado.extra["previa"].get("pacto", []) if _m.estado.extra.has("previa") and _m.mod.previa.hay_previa() else []
	if _bloques:  # escenario con bloques declarados: el bloque vota unido con el ánimo del socio más descontento (EscenarioBloques)
		var fac := EscenarioBloques.factores(partidos, _m.estado.coalicion, pacto)
		for id in fac:
			sen += float(partidos[id]["escanos_senado"]) * float(fac[id])
			cam += float(partidos[id]["escanos_camara"]) * float(fac[id])
	else:
		for id in _m.estado.coalicion.keys():
			if bool(_m.estado.coalicion[id].get("propio", false)) or (not pacto.is_empty() and pacto.has(id)):
				continue  # sus escaños ya son «propios» (partido de origen, o elegidos en tu lista común del pacto, §EA)
			var f := float(_m.estado.coalicion[id]["satisfaccion"]) / 100.0
			sen += float(partidos[id]["escanos_senado"]) * f
			cam += float(partidos[id]["escanos_camara"]) * f
	var electo: Dictionary = _m.estado.extra.get("congreso", {})
	if not electo.is_empty():  # revisión 16-dic (B3): con Congreso electo, los aliados se reparten lo que tu lista no ganó (antes se sumaban encima)
		var h: Dictionary = _m.catalogo_leyes["hemiciclo"]
		var tot_s := 0.0
		var tot_c := 0.0
		for pid in partidos:
			tot_s += 0.0 if EscenarioCamaras.es_institucional(h, pid) else float(partidos[pid]["escanos_senado"])  # los no electos no se reparten
			tot_c += float(partidos[pid]["escanos_camara"])
		var resto_c := float(maxi(0, int(h["total_diputados"]) - int(electo["diputados"]) - int(electo.get("pacto_diputados", 0))))
		var resto_s := float(maxi(0, int(h["total_senadores"]) - EscenarioCamaras.institucionales(h) - int(electo["senadores"]) - int(electo.get("pacto_senadores", 0))))
		cam *= minf(1.0, resto_c / maxf(1.0, tot_c))
		sen *= minf(1.0, resto_s / maxf(1.0, tot_s))
	_m.estado.apoyo_coalicion = {"senado": roundi(sen), "camara": roundi(cam)}
