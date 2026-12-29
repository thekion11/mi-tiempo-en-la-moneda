class_name MotorMovimientos
extends RefCounted
## Movimientos internos de la coalición (DISENO_V2 §6): buscar metas, ajustar sectores, reducir errores y acelerar proyectos.
## Solo en gobierno; presupuesto propio por turno (leyes.json › movimientos_internos.por_turno), aparte de los movimientos de cartas.

var _ref: WeakRef  # referencia débil: evita el ciclo RefCounted motor <-> módulo
var m: MotorTurno:
	get:
		return _ref.get_ref() as MotorTurno
var metas: Dictionary = {}  # id -> meta (data/metas.json)


func _init(p_motor: MotorTurno) -> void:
	_ref = weakref(p_motor)


func cargar(lista: Array) -> void:
	## Carga el catálogo de metas y movimientos internos.
	metas.clear()
	for meta in lista:
		metas[String(meta["id"])] = meta


func amanecer() -> void:
	var _m: MotorTurno = _ref.get_ref()  # una sola resolución de la referencia débil por llamada (cada acceso a `m` cuesta ~0,5 us)
	## Paso 1 del turno: renueva delegaciones y movimientos internos, y abre las cartas cuya ventana de año comienza.
	var e := _m.estado
	e.delegadas_turno = 0
	e.internos_actual = int(_m.catalogo_leyes["movimientos_internos"]["por_turno"]) + int(_m.mod.reglas.suma("internos_extra")) if e.etapa == "gobierno" else 0  # §R8: reformas, habilidades y tecnologías
	if e.etapa == "gobierno" and _m.gabinete.anio_gobierno() > 1:
		var dias_anio := int(_m._h("duracion_mandato_dias")) / int(_m.catalogo_leyes["gabinete"]["anios_mandato"])
		if (e.turno_actual - 1) * e.dias_por_turno % dias_anio < e.dias_por_turno:
			_m.mazo.incorporar(_m.mazo.ids_con_disponibilidad("anio_desde", _m.gabinete.anio_gobierno(), true))


func bono_aprobacion() -> int:
	## DISENO_V2 §11: movimientos extra por cada umbral de aprobación superado (tramos en leyes.json › bono_movimientos).
	var _m: MotorTurno = _ref.get_ref()  # una sola resolución de la referencia débil por llamada (§EX)
	var tramos: Array = _m.catalogo_leyes["bono_movimientos"]["tramos"]
	if not is_same(tramos, _bt_de) or tramos.size() != _bt_n:  # umbrales armados una vez (los datos no se cambian durante la partida, §EX)
		_bt_de = tramos
		_bt_n = tramos.size()
		var pares: Array = []  # [umbral, movimientos] de menor a mayor; _bt_mov guarda la suma hasta cada umbral
		for t in tramos:
			var u := float(t["desde"])
			while u <= float(t["hasta"]) + 0.0001:
				pares.append([u, int(t["mov"])])
				u += float(t["paso"])
		pares.sort_custom(func(x: Array, y: Array) -> bool: return x[0] < y[0])
		_bt_u.clear()
		_bt_mov.clear()
		var suma := 0
		for x: Array in pares:
			suma += int(x[1])
			_bt_u.append(x[0])
			_bt_mov.append(suma)
	var apr := float(_m.estado.indicadores.get("aprobacion", 0.0))
	var k := _bt_u.bsearch(apr, false)  # umbrales alcanzados (apr >= umbral)
	var total := _bt_mov[k - 1] if k > 0 else 0
	return mini(total, int(_m.catalogo_leyes["bono_movimientos"].get("tope", total)))  # §R7: tope del bono (antes hasta +6)


var _bt_de: Variant = null  # caché de bono_aprobacion: tramos con que se armó, su tamaño, y cada umbral con los movimientos que suma llegar hasta él
var _bt_n := -1
var _bt_u := PackedFloat64Array()
var _bt_mov := PackedInt32Array()


func fijar_movimientos() -> void:
	var _m: MotorTurno = _ref.get_ref()  # una sola resolución de la referencia débil por llamada (cada acceso a `m` cuesta ~0,5 us)
	## Fin del amanecer: movimientos del turno = ahorro anterior + (base + bono por aprobación (solo gobierno) + asesores), con tope mano.tope_ahorro; y efectos de asesores.
	var e := _m.estado
	var gob := e.etapa == "gobierno"
	var b_apr := bono_aprobacion() if gob else 0
	var b_ase := _m.equipo.movimientos_extra() + (int(_m.mod.reglas.suma("movimientos_extra")) if gob else 0)
	e.bono_mov = {"aprobacion": b_apr, "asesores": b_ase}  # §R8: el equipo suma los nodos que dan un movimiento
	var ingreso: int = e.pa_maximo + b_apr + b_ase
	# Ahorro (BL): lo que sobró de la semana anterior se suma al ingreso, con tope; el tope nunca baja del ingreso de la semana.
	e.pa_actual = mini(maxi(int(_m.catalogo_leyes["mano"]["tope_ahorro"]), ingreso), maxi(0, e.pa_actual) + ingreso)
	if gob:
		_m.equipo.efectos_amanecer()
		_m.coalicion.amanecer()
	else:
		Encuestas.registrar(_m)  # campaña y oposición: encuesta de la semana


func ahorro_movimientos() -> Dictionary:
	## Salida para la UI (solo lectura): {disponibles, ingreso, tope, tope_efectivo, se_guardan, se_pierden}. `ingreso` = base + bono + asesores de esta semana;
	## `tope` es el del ahorro (mano.tope_ahorro) y `tope_efectivo` = max(tope, ingreso); lo que sobra al cerrar la semana se guarda hasta ese tope.
	var _m: MotorTurno = _ref.get_ref()  # una sola resolución de la referencia débil por llamada (§EX)
	var e := _m.estado
	var ingreso: int = e.pa_maximo + int(e.bono_mov["aprobacion"]) + int(e.bono_mov["asesores"])
	var tope := int(_m.catalogo_leyes["mano"]["tope_ahorro"])
	var guardan := mini(e.pa_actual, maxi(0, maxi(tope, ingreso) - ingreso))
	return {"disponibles": e.pa_actual, "ingreso": ingreso, "tope": tope, "tope_efectivo": maxi(tope, ingreso), "se_guardan": guardan, "se_pierden": e.pa_actual - guardan}


func costo_capital_meta() -> float:
	## §R12: capital político que cuesta cumplir una meta interna (sistemas_r8 › metas › costo_capital; 0 si no está).
	return float(_cfg_metas().get("costo_capital", 0.0))


func _cobrar(costo: int) -> Dictionary:
	var _m: MotorTurno = _ref.get_ref()  # una sola resolución de la referencia débil por llamada (§EX)
	if _m.estado.etapa != "gobierno":
		return {"ok": false, "razon": "solo_en_gobierno"}
	if costo > _m.estado.internos_actual:
		return {"ok": false, "razon": "movimientos_insuficientes", "costo": costo}
	if costo_capital() > 0.0 and _m.estado.ind("capital") < costo_capital():  # R1-equilibrio: los internos ya no son gratis
		return {"ok": false, "razon": "internos_sin_capital", "costo": costo_capital()}
	return {"ok": true}


func costo_capital() -> float:
	## Capital político que cuesta cada movimiento interno (leyes.json › movimientos_internos.costo_capital; R1-equilibrio, 22-dic-2026).
	return float((_ref.get_ref() as MotorTurno).catalogo_leyes["movimientos_internos"].get("costo_capital", 0.0))


func _pagar(costo: int) -> void:
	## Descuenta los movimientos internos y su capital político (ya verificados en _cobrar).
	var _m: MotorTurno = _ref.get_ref()
	_m.estado.internos_actual -= costo
	if costo_capital() > 0.0:
		_m.fx.sumar_ind("capital", -costo_capital(), "movimientos internos")


func metas_disponibles() -> Array[Dictionary]:
	## Metas que el jugador puede intentar ahora (sector con ministro, requisito previo cumplido, sin cumplir).
	var res: Array[Dictionary] = []
	for id in metas.keys():
		if _motivo_meta(metas[id]) == "":
			res.append(metas[id])
	return res


func _motivo_meta(meta: Dictionary) -> String:
	var _m: MotorTurno = _ref.get_ref()  # una sola resolución de la referencia débil por llamada (cada acceso a `m` cuesta ~0,5 us)
	if _m.estado.metas_cumplidas.has(String(meta["id"])):
		return "meta_cumplida"
	if not _m.gabinete.categoria_activa(String(meta["sector"])):
		return "sector_sin_ministro"
	if not excluida_por(String(meta["id"])).is_empty():  # §R8: metas que compiten (la rival ya se cumplió)
		return "meta_excluida"
	if meta["requiere"] != null and not _m.estado.metas_cumplidas.has(String(meta["requiere"])):
		return "requiere_meta_previa"
	if metas_este_anio() >= tope_anual():  # §R8: foco de gestión, tope de metas por año de gobierno
		return "metas_tope_anual"
	return ""


func _cfg_metas() -> Dictionary:
	return (_ref.get_ref() as MotorTurno).catalogo_leyes["sistemas_r8"]["metas"]


func tope_anual() -> int:
	## §R8: metas internas que se pueden cumplir en un año de gobierno.
	return int(_cfg_metas()["tope_anual"])


func metas_este_anio() -> int:
	## §R8: metas cumplidas en el año de gobierno en curso (las cumplidas guardan la semana de gobierno).
	var _m: MotorTurno = _ref.get_ref()
	var sem_anio := int(_m._h("duracion_mandato_dias")) / int(_m.catalogo_leyes["gabinete"]["anios_mandato"]) / _m.estado.dias_por_turno
	var desde := (_m.gabinete.anio_gobierno() - 1) * sem_anio
	var n := 0
	for id in _m.estado.metas_cumplidas:
		var t := int(_m.estado.metas_cumplidas[id])
		if t > desde and t <= desde + sem_anio:
			n += 1
	return n


func rival_de(meta_id: String) -> Dictionary:
	## §R8: {meta: id de la rival, texto} si la meta compite con otra, o {}.
	for x in _cfg_metas()["excluyentes"]:
		if String(x["a"]) == meta_id:
			return {"meta": String(x["b"]), "texto": String(x["texto"])}
		if String(x["b"]) == meta_id:
			return {"meta": String(x["a"]), "texto": String(x["texto"])}
	return {}


func excluida_por(meta_id: String) -> String:
	## §R8: id de la meta rival ya cumplida que cierra esta ("" si ninguna).
	var r := rival_de(meta_id)
	if not r.is_empty() and (_ref.get_ref() as MotorTurno).estado.metas_cumplidas.has(String(r["meta"])):
		return String(r["meta"])
	return ""


func buscar_meta(meta_id: String) -> Dictionary:
	## Movimiento interno: cumple una meta (aplica sus efectos y desbloquea cartas); devuelve {ok, razon}.
	var _m: MotorTurno = _ref.get_ref()  # una sola resolución de la referencia débil por llamada (cada acceso a `m` cuesta ~0,5 us)
	if not metas.has(meta_id):
		return {"ok": false, "razon": "meta_inexistente"}
	var meta: Dictionary = metas[meta_id]
	var motivo := _motivo_meta(meta)
	if motivo != "":
		return {"ok": false, "razon": motivo}
	var cobro := _cobrar(int(meta["costo_mov"]))
	if not bool(cobro["ok"]):
		return cobro
	var cc := costo_capital_meta()
	if _m.estado.etapa == "gobierno" and _m.estado.ind("capital") < cc + costo_capital():
		return {"ok": false, "razon": "meta_sin_capital", "costo": cc}  # §R12: cada meta también cuesta capital político
	_m.estado.registrar_entrada("meta", {"meta": meta_id})
	_pagar(int(meta["costo_mov"]))
	if cc > 0.0:
		_m.fx.sumar_ind("capital", -cc, String(meta["nombre"]))
	for ef in meta["efectos"]:
		_m.fx.aplicar_efecto(ef, 1.0, "")
	_m.estado.metas_cumplidas[meta_id] = _m.estado.turno_actual
	var ids: Array = Array(meta["desbloquea"]) + _m.mazo.ids_con_disponibilidad("meta", meta_id)
	var nuevas := _m.mazo.incorporar(ids)
	_m.estado.registrar_accion("meta", {"meta": meta_id, "desbloquea": nuevas})
	return {"ok": true, "meta": meta_id, "desbloqueadas": nuevas, "trato": TratoMinistros.aplicar(_m, "meta", meta_id)}


func cartas_de_meta(meta_id: String) -> Array[String]:
	## Read-only: the cards that fulfilling this goal really opens, taken from the same two sources `buscar_meta` grants from (the
	## goal's own list and every card whose availability names it), without repeats, cards missing from this game's catalog, cards
	## already played or cards whose government-year window is already over. The goal panel shows how many there are.
	var _m: MotorTurno = _ref.get_ref()
	var res: Array[String] = []
	if not metas.has(meta_id):
		return res
	var anio := _m.gabinete.anio_gobierno()
	for id in Array(metas[meta_id]["desbloquea"]) + _m.mazo.ids_con_disponibilidad("meta", meta_id):
		var sid := String(id)
		if res.has(sid) or not _m._cartas_por_id.has(sid) or _m.estado.cartas_ejecutadas.has(sid):
			continue
		var disp: Variant = _m._cartas_por_id[sid].get("disponibilidad", null)
		var hasta: Variant = disp.get("anio_hasta", null) if disp is Dictionary else null
		if hasta != null and anio > int(hasta):
			continue
		res.append(sid)
	return res


func cartas_de_meta_ya(meta_id: String) -> Array[String]:
	## Read-only: of `cartas_de_meta`, the ones that would enter the deck right now if the goal were fulfilled today (the same
	## availability rule as the deck, the goal itself counted as met); the rest open in later government years or on other conditions.
	var _m: MotorTurno = _ref.get_ref()
	var res: Array[String] = []
	for sid in cartas_de_meta(meta_id):
		var b := _m.gabinete.bloqueo(_m._cartas_por_id[sid])
		if b.is_empty() or (String(b["codigo"]) == "meta" and String(b["valor"]) == meta_id):
			res.append(sid)
	return res

func ajustar_sector(sector: String, direccion: int) -> Dictionary:
	## Movimiento interno: sube o baja el énfasis de un sector (dirección ±1); devuelve {ok, razon}.
	var _m: MotorTurno = _ref.get_ref()  # una sola resolución de la referencia débil por llamada (cada acceso a `m` cuesta ~0,5 us)
	var cfg: Dictionary = _m.catalogo_leyes["movimientos_internos"]["ajustar_sector"]
	if direccion != 1 and direccion != -1:
		return {"ok": false, "razon": "direccion_invalida"}
	if not _m.gabinete.categoria_activa(sector):
		return {"ok": false, "razon": "sector_sin_ministro"}
	var cobro := _cobrar(int(cfg["costo"]))
	if not bool(cobro["ok"]):
		return cobro
	var actual := float(_m.estado.indices_sector.get(sector, cfg["inicial"]))
	var nuevo := clampf(actual + float(direccion) * float(cfg["paso"]), float(cfg["min"]), float(cfg["max"]))
	if is_equal_approx(nuevo, actual):
		return {"ok": false, "razon": "sin_efecto"}
	_m.estado.registrar_entrada("sector", {"sector": sector, "dir": direccion})
	_pagar(int(cfg["costo"]))
	_m.estado.indices_sector[sector] = nuevo
	for ef in cfg["efectos_subir" if direccion > 0 else "efectos_bajar"]:
		_m.fx.aplicar_efecto(ef, 1.0, "")
	_m.estado.registrar_accion("sector", {"sector": sector, "indice": nuevo}, true)
	return {"ok": true, "indice": nuevo, "trato": TratoMinistros.aplicar(_m, "subir" if direccion > 0 else "bajar", sector)}


func reducir_errores() -> Dictionary:
	## Movimiento interno: baja el riesgo de ejecución; devuelve {ok, razon}.
	var _m: MotorTurno = _ref.get_ref()  # una sola resolución de la referencia débil por llamada (cada acceso a `m` cuesta ~0,5 us)
	var cfg: Dictionary = _m.catalogo_leyes["movimientos_internos"]["reducir_errores"]
	var cobro := _cobrar(int(cfg["costo"]))
	if not bool(cobro["ok"]):
		return cobro
	if _m.estado.ind("riesgo_ejecucion") <= float(_m.catalogo_leyes["limites_indicadores"]["min"]):
		return {"ok": false, "razon": "sin_efecto"}
	_m.estado.registrar_entrada("errores", {})
	_pagar(int(cfg["costo"]))
	_m.fx.sumar_ind("riesgo_ejecucion", float(cfg["delta_riesgo"]))
	_m.estado.registrar_accion("reducir_errores", {"riesgo": snappedf(_m.estado.ind("riesgo_ejecucion"), 0.01)}, true)
	return {"ok": true, "riesgo": _m.estado.ind("riesgo_ejecucion"), "trato": TratoMinistros.aplicar(_m, "errores")}


func acelerar_proyecto(idx: int) -> Dictionary:
	## Movimiento interno: adelanta la obra en curso indicada; devuelve {ok, razon}.
	var _m: MotorTurno = _ref.get_ref()  # una sola resolución de la referencia débil por llamada (cada acceso a `m` cuesta ~0,5 us)
	var cfg: Dictionary = _m.catalogo_leyes["movimientos_internos"]["acelerar_proyecto"]
	if idx < 0 or idx >= _m.estado.obras_en_curso.size():
		return {"ok": false, "razon": "indice_invalido"}
	var obra: Dictionary = _m.estado.obras_en_curso[idx]
	if int(obra.get("pausa", 0)) > 0:
		return {"ok": false, "razon": "obra_detenida"}
	var cobro := _cobrar(int(cfg["costo"]))
	if not bool(cobro["ok"]):
		return cobro
	if int(obra["dias_avanzados"]) >= int(obra["dias_totales"]):
		return {"ok": false, "razon": "sin_efecto"}
	_m.estado.registrar_entrada("acelerar", {"idx": idx})
	_pagar(int(cfg["costo"]))
	obra["dias_avanzados"] = mini(int(obra["dias_avanzados"]) + int(cfg["dias"]), int(obra["dias_totales"]))
	obra["fase"] = MotorObras.fase_de(obra)
	_m.estado.registrar_accion("acelerar_proyecto", {"obra": obra["id"], "dias_avanzados": obra["dias_avanzados"]}, true)
	return {"ok": true, "obra": obra["id"], "dias_avanzados": obra["dias_avanzados"], "trato": TratoMinistros.aplicar(_m, "acelerar", idx)}
