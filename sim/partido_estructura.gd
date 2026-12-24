class_name PartidoEstructura
extends RefCounted
## Partido estructurado (etapa 5 de docs/DISENO_CONGRESO_ELECCION.md, docs/DECISIONES.md §EB): en la etapa previa el jugador elige el
## estilo de la directiva central (una vez), pone un cabeza de lista por región (figura local, rostro nacional o dirigente) y ve crecer
## la militancia; tras la elección parlamentaria cobra un aporte estatal por voto (en capital). Real: directiva y afiliados (Ley 18.603),
## aporte por voto (Ley 19.884); cifras ilustrativas en data/leyes.json › partido_estructura.
## Cargos de la directiva (§ER): en la semana del partido se asignan presidencia, secretaría general, tesorería y vocerías a figuras
## ficticias del partido (› cargos); cada cargo da un efecto pequeño una vez (o, la secretaría, preparación extra por carta).
## Estado: estado.extra["partido_org"] = {ciclo, directiva, figuras: {region: tipo}, militantes, fondos, cargos?: {puesto: [figura]}}.
## Solo existe con etapa previa; «cargos» se crea al asignar el primero (las partidas sin cargos no cambian de huella).

var _ref: WeakRef  # referencia débil: evita el ciclo RefCounted motor <-> módulo
var m: MotorTurno:
	get:
		return _ref.get_ref() as MotorTurno


func _init(p_motor: MotorTurno) -> void:
	_ref = weakref(p_motor)


func cfg() -> Dictionary:
	## Fila data/leyes.json › partido_estructura ({} si no existe).
	return (_ref.get_ref() as MotorTurno).catalogo_leyes.get("partido_estructura", {})


func iniciar() -> void:
	## Al empezar la etapa previa: crea la estructura del partido con la militancia inicial.
	var _m: MotorTurno = _ref.get_ref()  # una sola resolución de la referencia débil por llamada (§EX)
	if not bool(cfg().get("activo", false)) or _m.estado.etapa != "previa":
		return
	_m.estado.extra["partido_org"] = {"ciclo": _m.estado.ciclo, "directiva": "", "figuras": {}, "militantes": float(cfg()["militancia_inicial"]), "fondos": -1.0}


func _st() -> Dictionary:
	var _m: MotorTurno = _ref.get_ref()  # una sola resolución de la referencia débil por llamada (§EX)
	var st: Dictionary = _m.estado.extra.get("partido_org", {})
	return st if int(st.get("ciclo", -1)) == _m.estado.ciclo else {}


func activa() -> bool:
	## true si este periodo tiene partido estructurado (partida nueva con etapa previa).
	return not _st().is_empty()


func directiva() -> String:
	## Estilo de directiva elegido («tecnica», «territorial», «mediatica») o vacío.
	return String(_st().get("directiva", ""))


func figura(region: String) -> String:
	## Tipo de cabeza de lista de la región o vacío.
	return String(_st().get("figuras", {}).get(region, ""))


func militantes() -> int:
	## Afiliados al partido (ilustrativo).
	return int(_st().get("militantes", 0.0))


func _rostros() -> int:
	var n := 0
	for r in _st().get("figuras", {}):
		n += 1 if String(_st()["figuras"][r]) == "nacional" else 0
	return n


func verificar(accion: String, region: String, valor: String) -> Dictionary:
	## {ok} o {ok: false, razon}: directiva una vez; figura solo en regiones con lista inscrita y con tope de rostros nacionales.
	var _m: MotorTurno = _ref.get_ref()  # una sola resolución de la referencia débil por llamada (§EX)
	if not activa() or _m.estado.etapa != "previa" or not _m.mod.previa.inscripcion_abierta():
		return {"ok": false, "razon": "fuera_de_previa"}
	if accion == "cargo":
		return verificar_cargo(region, valor)
	if accion == "directiva":
		if directiva() != "":
			return {"ok": false, "razon": "directiva_elegida"}
		return {"ok": true} if cfg()["directivas"].has(valor) else {"ok": false, "razon": "opcion_invalida"}
	if accion != "figura" or not cfg()["figuras"].has(valor):
		return {"ok": false, "razon": "opcion_invalida"}
	if _m.mod.previa.lista(region).is_empty():
		return {"ok": false, "razon": "sin_lista"}
	if figura(region) == valor:
		return {"ok": false, "razon": "opcion_invalida"}
	if valor == "nacional" and _rostros() >= int(cfg()["max_rostros_nacionales"]):
		return {"ok": false, "razon": "rostros_agotados", "maximo": int(cfg()["max_rostros_nacionales"])}
	var costo := float(cfg()["figuras"][valor].get("costo_capital", 0.0))
	if costo > _m.estado.ind("capital"):
		return {"ok": false, "razon": "capital_rostro"}
	return {"ok": true}


func actuar(accion: String, region: String, valor: String) -> Dictionary:
	## Elige la directiva o un cabeza de lista. Sin costo en movimientos; se registra la entrada «partido_org».
	var _m: MotorTurno = _ref.get_ref()  # una sola resolución de la referencia débil por llamada (§EX)
	var v := verificar(accion, region, valor)
	if not bool(v["ok"]):
		return v
	_m.estado.registrar_entrada("partido_org", {"accion": accion, "region": region, "valor": valor})
	var st := _st()
	var motivo := "Estructura del partido"
	if accion == "cargo":
		_asignar_cargo(st, region, valor)
	elif accion == "directiva":
		st["directiva"] = valor
		_m.fx.sumar_ind("cohesion", float(cfg()["directivas"][valor].get("cohesion", 0.0)), motivo)
	else:
		var f: Dictionary = cfg()["figuras"][valor]
		(st["figuras"] as Dictionary)[region] = valor
		_m.fx.sumar_ind("capital", -float(f.get("costo_capital", 0.0)), motivo)
		_m.fx.sumar_ind("cohesion", float(f.get("cohesion", 0.0)), motivo)
	_m.estado.registrar_accion("partido_org", {"accion": accion, "region": region, "valor": valor})
	return {"ok": true}


func calidad_extra() -> float:
	## Preparación extra por carta jugada en la etapa previa (directiva técnica y secretaría general, §ER).
	if not activa():
		return 0.0
	var extra := 0.0
	for id in cargo("secretaria"):
		extra += float(_puestos()["secretaria"].get("calidad_extra", 0.0)) * _oficio("secretaria", String(id))
	return float(cfg()["directivas"].get(directiva(), {}).get("calidad_extra", 0.0)) + extra


# ---------------------------------------------------------------- Cargos de la directiva (§ER)
func _cfg_cargos() -> Dictionary:
	return cfg().get("cargos", {})


func _puestos() -> Dictionary:
	return _cfg_cargos().get("puestos", {})


func figuras_partido() -> Dictionary:
	## Figuras ficticias del partido que pueden ocupar cargos: {id: {nombre, papel, oficio}}.
	return _cfg_cargos().get("figuras_partido", {})


func cargo(puesto: String) -> Array:
	## Ids de las figuras que ocupan el puesto (vacío si nadie).
	return _st().get("cargos", {}).get(puesto, [])


func cargo_de(figura_id: String) -> String:
	## Puesto que ocupa la figura o vacío.
	for p in _st().get("cargos", {}):
		if (_st()["cargos"][p] as Array).has(figura_id):
			return String(p)
	return ""


func _oficio(puesto: String, figura_id: String) -> float:
	## Multiplicador del efecto: mayor si el oficio (o, algo menos, una fortaleza del currículum, §R12-estructura) coincide con el cargo.
	return (_ref.get_ref() as MotorTurno).mod.personal.rinde(puesto, figura_id)


func verificar_cargo(puesto: String, figura_id: String) -> Dictionary:
	## {ok} o {ok: false, razon}: solo en la semana del partido, puesto con cupo libre y figura sin otro cargo.
	if not activa() or not (_ref.get_ref() as MotorTurno).mod.previa.es_semana_partido():
		return {"ok": false, "razon": "fuera_semana_partido"}
	if not _puestos().has(puesto) or not figuras_partido().has(figura_id):
		return {"ok": false, "razon": "opcion_invalida"}
	if not (_ref.get_ref() as MotorTurno).mod.personal.existe(puesto):  # cargo opcional aún no creado en el organigrama (§R12-estructura)
		return {"ok": false, "razon": "cargo_no_creado"}
	if cargo_de(figura_id) != "":
		return {"ok": false, "razon": "figura_con_cargo"}
	if cargo(puesto).size() >= int(_puestos()[puesto].get("cupos", 1)):
		return {"ok": false, "razon": "cargo_ocupado"}
	return {"ok": true}


func _asignar_cargo(st: Dictionary, puesto: String, figura_id: String) -> void:
	var _m: MotorTurno = _ref.get_ref()  # una sola resolución de la referencia débil por llamada (§EX)
	if not st.has("cargos"):
		st["cargos"] = {}
	if not st["cargos"].has(puesto):
		st["cargos"][puesto] = []
	(st["cargos"][puesto] as Array).append(figura_id)
	var c: Dictionary = _puestos()[puesto]
	var k := _oficio(puesto, figura_id)
	for ind in ["cohesion", "capital", "aprobacion"]:
		if c.has(ind):
			_m.fx.sumar_ind(ind, float(c[ind]) * k, "Cargos del partido")
	_m.mod.personal.al_contratar(figura_id)  # pretensión del currículum, en capital (§R12-estructura)


func bono(region: String) -> float:
	## Puntos de voto que la estructura suma a la lista de la región: directiva, cabeza de lista y militancia (con tope).
	if not activa():
		return 0.0
	var c := cfg()
	var b := float(c["directivas"].get(directiva(), {}).get("bono_voto", 0.0))
	b += float(c["figuras"].get(figura(region), {}).get("bono_voto", 0.0))
	return b + minf(float(c["tope_bono_militancia"]), float(militantes()) / float(c["militantes_por_punto_voto"]))


func semana() -> void:
	## Cierre de semana de la etapa previa o de la campaña: la militancia crece con la aprobación (y la directiva mediática).
	var st := _st()
	if st.is_empty() or int(st.get("fondos", -1.0)) >= 0:
		return
	var tasa := float(cfg()["militancia_semanal_por_aprobacion"]) * (1.0 + float(cfg()["directivas"].get(directiva(), {}).get("militancia_extra", 0.0)))
	st["militantes"] = float(st["militantes"]) + tasa * (_ref.get_ref() as MotorTurno).estado.ind("aprobacion")


func cobrar_fondos(resultado: Dictionary) -> float:
	## Tras la elección parlamentaria: aporte estatal por voto de tus listas (votos ilustrativos por región), en capital y con tope.
	var _m: MotorTurno = _ref.get_ref()  # una sola resolución de la referencia débil por llamada (§EX)
	var st := _st()
	if st.is_empty() or float(st["fondos"]) >= 0.0:
		return 0.0
	var votos := 0.0
	for r in _m.regiones.catalogo:
		var pr: Dictionary = resultado.get("por_region", {}).get(String(r["id"]), {})
		votos += float(pr.get("voto_lista", 0.0)) / 100.0 * float(r["poblacion_miles"]) * float(cfg()["electores_por_mil_habitantes"])
	var fondos := minf(float(cfg()["tope_fondos_capital"]), votos * float(cfg()["aporte_por_voto_capital"]))
	st["fondos"] = fondos
	st["votos"] = votos
	_m.fx.sumar_ind("capital", fondos, "Aporte estatal por voto")
	return fondos


func vista() -> Dictionary:
	## Resumen para la interfaz.
	return {"directiva": directiva(), "cargos": _st().get("cargos", {}).duplicate(true), "militantes": militantes(), "rostros": _rostros(), "fondos": float(_st().get("fondos", -1.0)), "votos": float(_st().get("votos", 0.0))}


func peso_secretaria() -> float:
	## Peso de la secretaría general para las listas delegadas (R12): 0 sin titular, 1 por titular y el multiplicador si tiene el oficio.
	var p := 0.0
	for id in cargo("secretaria"):
		p += _oficio("secretaria", String(id))
	return p


func sumar_militantes(n: float) -> void:
	## Suma afiliados (coordinación territorial del organigrama, §R12-estructura).
	var st := _st()
	if not st.is_empty():
		st["militantes"] = float(st["militantes"]) + n
