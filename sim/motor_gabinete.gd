class_name MotorGabinete
extends RefCounted
## Gabinete (ministros nombrados), disponibilidad de cartas y delegación en ministros (DISENO_V2 §1, §2 y §5).

var _ref: WeakRef  # referencia débil: evita el ciclo RefCounted motor <-> módulo
var m: MotorTurno:
	get:
		return _ref.get_ref() as MotorTurno


func _init(p_motor: MotorTurno) -> void:
	_ref = weakref(p_motor)


var _cfg_c: Dictionary = {}  # caché de la sección de leyes (los datos no se reemplazan durante la partida; solo se ajustan en su lugar)


func _cfg() -> Dictionary:
	if _cfg_c.is_empty():
		_cfg_c = (_ref.get_ref() as MotorTurno).catalogo_leyes["gabinete"]
	return _cfg_c


static var _defecto: Array = []  # los dos últimos [sección gabinete, ministros del catálogo (los mismos diccionarios, en orden), ejes del partido, resultado]


func por_defecto() -> Array[String]:
	## Gabinete inicial determinista: el relleno automático equilibrado sobre un gabinete vacío (con tamaño 25, todos los ministerios).
	## Solo depende de los datos y de los ejes del partido: calcularlo cuesta ~2 ms y se reutiliza entre motores con los mismos datos.
	var _m: MotorTurno = _ref.get_ref()
	var mins := _m.catalogo_ministros.values()
	var ejes := [_m.estado.partido.get("eje_eco", 0.0), _m.estado.partido.get("eje_inst", 0.0)]
	var res: Array[String] = []
	for c in _defecto:
		if is_same(c[0], _cfg()) and c[2] == ejes and (c[1] as Array).size() == mins.size():
			var igual := true
			for i in range(mins.size()):
				if not is_same(c[1][i], mins[i]):
					igual = false
					break
			if igual:
				_defecto.erase(c)
				_defecto.push_front(c)  # el más reciente adelante
				res.assign(c[3])
				return res
	for n in rellenar([], ""):
		res.append(String(n["id"]))
	_defecto.push_front([_cfg(), mins, ejes, res.duplicate()])
	_defecto.resize(mini(_defecto.size(), 2))  # el de las reproducciones (leyes compartidas) y el del último motor con leyes propias
	return res


func slot_de(id: String) -> String:
	## Ministerio (cargo) que ocupa un candidato: cada ministerio tiene 3 candidatos con perfil propio (Fase C).
	var cm: Dictionary = (_ref.get_ref() as MotorTurno).catalogo_ministros  # una sola resolución de la referencia débil
	return String(cm[id].get("ministerio", id)) if cm.has(id) else id


func tiene_ministerio(slot: String) -> bool:
	## true si el gabinete tiene un ministro en ese cargo (ministerio).
	return (_ref.get_ref() as MotorTurno).estado.gabinete.any(func(id: String) -> bool: return slot_de(id) == slot)


func de_ministerio(slot: String) -> String:
	## Id del ministro que ocupa un cargo ('' si está vacío): el primero del gabinete con ese cargo (mapa armado una vez por gabinete).
	var _m: MotorTurno = _ref.get_ref()  # una sola resolución de la referencia débil por llamada (§EX)
	var gab := _m.estado.gabinete
	var firma := gab.hash()
	if firma != _firma_dm or not is_same(_m.catalogo_ministros, _dm_cat):
		_firma_dm = firma
		_dm_cat = _m.catalogo_ministros
		_dm = {}
		for id in gab:
			var s := slot_de(id)
			if not _dm.has(s):
				_dm[s] = id
	return _dm.get(slot, "")


var _firma_dm: int = -1  # r14-rendimiento: cargo -> ministro del gabinete, válido mientras no cambie el gabinete (~20 consultas por semana)
var _dm: Dictionary = {}
var _dm_cat: Dictionary = {}


func afinidad(id: String) -> float:
	var _m: MotorTurno = _ref.get_ref()  # una sola resolución de la referencia débil por llamada (cada acceso a `m` cuesta ~0,5 us)
	## 1 = el ministro piensa como tu partido; 0 = distancia ideológica máxima (ejes eco/inst).
	var pf: Dictionary = _m.catalogo_ministros[id].get("perfil", {"eco": 0.0, "inst": 0.0})
	var d := Vector2(float(pf["eco"]) - float(_m.estado.partido.get("eje_eco", 0.0)), float(pf["inst"]) - float(_m.estado.partido.get("eje_inst", 0.0))).length()
	return clampf(1.0 - d / float(_cfg()["identidad"]["distancia_max"]), 0.0, 1.0)


var _firma_tit: int = -1
var _titulares: Dictionary = {}  # categoría -> ministro titular, válido mientras no cambie el gabinete (se consulta en cada carta jugada)


func titular(categoria: String) -> String:
	## Ministro del gabinete que lleva las cartas de una categoría: el de mejor rendimiento (ahorro de costo y bono de ejecución) entre los de esa área.
	var firma := (_ref.get_ref() as MotorTurno).estado.gabinete.hash()
	if firma != _firma_tit:
		_titulares.clear()
		_firma_tit = firma
	if not _titulares.has(categoria):
		_titulares[categoria] = _calcular_titular(categoria)
	return _titulares[categoria]


func _calcular_titular(categoria: String) -> String:
	var _m: MotorTurno = _ref.get_ref()  # una sola resolución de la referencia débil por llamada (cada acceso a `m` cuesta ~0,5 us)
	var mejor := ""
	var mejor_p := -INF
	for id in _m.estado.gabinete:
		var mi: Dictionary = _m.catalogo_ministros[id]
		if String(mi["categoria_afin"]) != String(_m.catalogo_leyes["gabinete"]["categorias_alias"].get(categoria, categoria)) and String(mi["categoria_afin"]) != categoria:
			continue
		var w: Dictionary = _m.catalogo_leyes["gabinete"]["titular"]
		var pts := float(mi["bono_ejecucion"]) + float(w["peso_reduccion_costo"]) * float(mi["reduccion_costo_pa"]) - float(w["peso_riesgo_escandalo"]) * float(mi["riesgo_escandalo"])
		if pts > mejor_p or (is_equal_approx(pts, mejor_p) and id < mejor):
			mejor_p = pts
			mejor = id
	return mejor


func _puntaje(id: String, w: Dictionary, cubierta: bool) -> float:
	var mi: Dictionary = (_ref.get_ref() as MotorTurno).catalogo_ministros[id]
	return (0.0 if cubierta else float(w["cobertura"])) + float(w["ejecucion"]) * float(mi["bono_ejecucion"]) + float(w["ahorro"]) * float(mi["reduccion_costo_pa"]) \
			- float(w["escandalo"]) * float(mi["riesgo_escandalo"]) + float(w.get("afinidad", 0.0)) * afinidad(id)


func rellenar(elegidos: Array, modo: String = "") -> Array[Dictionary]:
	var _m: MotorTurno = _ref.get_ref()  # una sola resolución de la referencia débil por llamada (cada acceso a `m` cuesta ~0,5 us)
	## PR-05: completa el gabinete sin tocar lo ya escogido, un candidato por ministerio. Determinista (puntaje, desempate por id).
	## No cambia el estado: devuelve [{id, motivo}] solo de los añadidos, para mostrarlos y poder deshacerlos.
	var cfg: Dictionary = _cfg()["relleno"]
	var w: Dictionary = cfg["modos"].get(modo if modo != "" else String(cfg["defecto"]), cfg["modos"][cfg["defecto"]])
	var tam := int(_cfg()["tamano"])
	var actuales: Array[String] = []
	var slots := {}
	var cubiertas := {}
	for id in elegidos:
		if _m.catalogo_ministros.has(String(id)) and not slots.has(slot_de(String(id))):
			actuales.append(String(id))
			slots[slot_de(String(id))] = true
			cubiertas[String(_m.catalogo_ministros[String(id)]["categoria_afin"])] = true
	# El puntaje de cada candidato (sin el término de cobertura) no cambia durante el relleno: se calcula una vez, no en cada vuelta.
	var claves: Array = _m.catalogo_ministros.keys()
	var base := PackedFloat64Array()
	var cats := PackedStringArray()
	var cargos := PackedStringArray()
	var w_cob := float(w["cobertura"])
	for id in claves:
		var mi: Dictionary = _m.catalogo_ministros[id]
		base.append(float(w["ejecucion"]) * float(mi["bono_ejecucion"]) + float(w["ahorro"]) * float(mi["reduccion_costo_pa"]) \
				- float(w["escandalo"]) * float(mi["riesgo_escandalo"]) + float(w.get("afinidad", 0.0)) * afinidad(String(id)))
		cats.append(String(mi["categoria_afin"]))
		cargos.append(slot_de(String(id)))
	return RellenoGabinete.vueltas(_m, claves, base, cats, cargos, w_cob, actuales, slots, cubiertas, tam)


func elegir(ids: Array) -> Dictionary:
	var _m: MotorTurno = _ref.get_ref()  # una sola resolución de la referencia débil por llamada (cada acceso a `m` cuesta ~0,5 us)
	## Nombra el gabinete. Se puede cambiar en campaña o en la primera semana de gobierno (antes de gobernar).
	var est := _m.estado
	if est.etapa != "campana" and not (est.etapa == "gobierno" and est.turno_actual == 1):
		return {"ok": false, "razon": "gabinete_cerrado"}
	if ids.size() != int(_cfg()["tamano"]):
		return {"ok": false, "razon": "tamano_invalido", "tamano": int(_cfg()["tamano"])}
	var nuevo: Array[String] = []
	var slots := {}
	for id in ids:
		if not _m.catalogo_ministros.has(String(id)) or nuevo.has(String(id)) or slots.has(slot_de(String(id))):
			return {"ok": false, "razon": "ministro_invalido"}  # inexistente, repetido o dos candidatos del mismo ministerio
		nuevo.append(String(id))
		slots[slot_de(String(id))] = true
	est.registrar_entrada("gabinete", {"ids": nuevo})
	est.gabinete = nuevo
	est.registrar_accion("gabinete", {"ids": nuevo})
	_m.mazo.refiltrar_mano()
	return {"ok": true, "categorias": categorias_activas().keys()}


var _cats_firma: int = -1  # firma del gabinete con que se calculó _cats (se consulta una vez por carta: ~4.000 veces al rearmar el mazo)
var _cats: Dictionary = {}


func categorias_activas() -> Dictionary:
	## Categorías de cartas habilitadas por el gabinete actual (con caché por firma del gabinete).
	return _categorias((_ref.get_ref() as MotorTurno))


func _categorias(_m: MotorTurno) -> Dictionary:
	## categorias_activas con el motor ya resuelto (abrir_contexto lo resuelve una sola vez, §EX).
	var firma := _m.estado.gabinete.hash()
	if firma != _cats_firma:
		_cats = {}
		for c in _cfg()["categorias_siempre"]:
			_cats[String(c)] = true
		for id in _m.estado.gabinete:
			_cats[String(_m.catalogo_ministros[id]["categoria_afin"])] = true
		_cats_firma = firma
	return _cats


func categoria_activa(cat: String) -> bool:
	## true si la categoría de cartas está habilitada por el gabinete.
	return categorias_activas().has(String(_cfg()["categorias_alias"].get(cat, cat)))


func anio_gobierno() -> int:
	## Año de mandato 1..N (en campaña cuenta como año 1).
	return _anio((_ref.get_ref() as MotorTurno))


func _anio(_m: MotorTurno) -> int:
	var est := _m.estado
	if est.etapa != "gobierno":
		return 1
	var anios := int(_cfg()["anios_mandato"])
	return clampi(1 + (est.turno_actual - 1) * est.dias_por_turno / (int(_m.catalogo_leyes["hemiciclo"]["duracion_mandato_dias"]) / anios), 1, anios)


func bloqueo(carta: Dictionary) -> Dictionary: return GabineteVistas.bloqueo(self, carta)  # Única regla de disponibilidad explicada: {} si la carta circula; si no, {codigo, valor} (sim/gabinete_vistas.gd).


const _VACIO := {}
var _cx_cats: Dictionary = {}  # contexto de disponibilidad fijo mientras dura un recorrido largo del catálogo (ver abrir_contexto), sin armar diccionarios
var _cx_alias: Dictionary = {}
var _cx_anio: int = 0
var _cx_fiscal: float = 0.0
var _cx_opo: bool = false
var _cx_est: EstadoSimulacion  # estado del contexto abierto (evita resolver la referencia débil por carta con condiciones de evento o meta)
var _ctx_nivel: int = 0


func abrir_contexto() -> void:
	## Los recorridos de ~2.000 cartas (rearmar el mazo) consultan lo mismo una y otra vez: categorías activas, año y fiscal se calculan una vez.
	## Entre abrir y cerrar no debe cambiar el estado. Mismo resultado que `bloqueo`, sin crear diccionarios por carta.
	abrir_contexto_m(_ref.get_ref() if _ctx_nivel == 0 else null)


func abrir_contexto_m(_m: MotorTurno) -> void:
	## abrir_contexto con el motor ya resuelto (lo llaman el robo y el mazo en cada carta jugada).
	_ctx_nivel += 1
	if _ctx_nivel == 1:
		var est := _m.estado
		var cfg := _cfg_c if not _cfg_c.is_empty() else _cfg()
		var firma := est.gabinete.hash()  # = _categorias(_m) y _anio(_m), en línea (se abre en cada carta jugada)
		_cx_cats = _cats if firma == _cats_firma else _categorias(_m)
		_cx_alias = cfg["categorias_alias"]
		var anios := int(cfg["anios_mandato"]) if est.etapa == "gobierno" else 1
		_cx_anio = 1 if est.etapa != "gobierno" else clampi(1 + (est.turno_actual - 1) * est.dias_por_turno / (int(_m.catalogo_leyes["hemiciclo"]["duracion_mandato_dias"]) / anios), 1, anios)
		_cx_fiscal = float(est.indicadores.get("fiscal", 0.0))
		_cx_opo = est.etapa == "oposicion"
		_cx_est = est


func cerrar_contexto() -> void:
	## Libera el contexto de consulta abierto con abrir_contexto().
	_ctx_nivel = maxi(0, _ctx_nivel - 1)
	if _ctx_nivel == 0:
		_cx_cats = _VACIO  # sin armar un diccionario en cada cierre
		_cx_est = null


func categoria_circula(cat: String) -> bool:
	## ¿Circulan las cartas de esta categoría (sin condiciones propias)? Igual que las primeras reglas de `bloqueo`.
	var oposicion := (_ref.get_ref() as MotorTurno).estado.etapa == "oposicion"
	if oposicion != (cat == "oposicion"):
		return false
	return oposicion or categoria_activa(cat)


func disponible(carta: Dictionary) -> bool:
	## Misma regla que `bloqueo` (que además explica el motivo), sin crear diccionarios. Dentro de abrir/cerrar_contexto usa valores ya calculados.
	var cat: String = carta["categoria"]
	if _ctx_nivel > 0:  # dentro de un contexto no se resuelve la referencia débil `m` (~0,5 us por acceso) salvo que haga falta
		if _cx_opo != (cat == "oposicion"):
			return false
		if _cx_opo:
			return true
		if not _cx_cats.has(String(_cx_alias.get(cat, cat))):
			return false
		var dc: Variant = carta.get("disponibilidad", null)
		if dc == null:
			return true
		var d: Dictionary = dc  # = _disp_condiciones(dc, _cx_anio, _cx_fiscal, true), en línea: es lo más consultado al robar (§EX)
		var desde: Variant = d.get("anio_desde", null)
		if desde != null and _cx_anio < int(desde):
			return false
		var hasta: Variant = d.get("anio_hasta", null)
		if hasta != null and _cx_anio > int(hasta):
			return false
		var ev: Variant = d.get("evento", null)
		if ev != null and not _cx_est.eventos_ocurridos.has(String(ev)):
			return false
		var fmin: Variant = d.get("fiscal_min", null)
		if fmin != null and _cx_fiscal < float(fmin):
			return false
		var meta: Variant = d.get("meta", null)
		return meta == null or _cx_est.metas_cumplidas.has(String(meta))
	var _m: MotorTurno = _ref.get_ref()
	var opo: bool = _m.estado.etapa == "oposicion"
	if opo != (cat == "oposicion"):
		return false
	if opo:
		return true
	if not categorias_activas().has(String(_cfg()["categorias_alias"].get(cat, cat))):
		return false
	var d: Variant = carta.get("disponibilidad", null)
	return d == null or _disp_condiciones(d, 0, 0.0, false)


func _disp_condiciones(d: Dictionary, anio_cx: int, fiscal_cx: float, en_ctx: bool) -> bool:
	## Condiciones propias de la carta (año, evento, fiscal y meta), en el mismo orden que `bloqueo`; cada clave se lee una vez (§EX).
	## La referencia débil `m` se resuelve solo si hace falta: en un contexto abierto, año y fiscal ya están calculados.
	var _m: MotorTurno = _ref.get_ref()
	var desde: Variant = d.get("anio_desde", null)
	var hasta: Variant = d.get("anio_hasta", null)
	if desde != null or hasta != null:
		var anio: int = anio_cx if en_ctx else anio_gobierno()
		if desde != null and anio < int(desde):
			return false
		if hasta != null and anio > int(hasta):
			return false
	var ev: Variant = d.get("evento", null)
	if ev != null and not _m.estado.eventos_ocurridos.has(String(ev)):
		return false
	var fmin: Variant = d.get("fiscal_min", null)
	if fmin != null and (fiscal_cx if en_ctx else _m.estado.ind("fiscal")) < float(fmin):
		return false
	var meta: Variant = d.get("meta", null)
	if meta != null and not _m.estado.metas_cumplidas.has(String(meta)):
		return false
	return true


# ---------------------------------------------------------------- Identidad (Fase C)
var _firma_ident: int = -1
var _ident_eco: Variant = 0.0  # ejes del partido con que se calculó
var _ident_inst: Variant = 0.0
var _ident_suma: Dictionary = {}
var _ident_afin: float = 0.0


func amanecer() -> void:
	var _m: MotorTurno = _ref.get_ref()  # una sola resolución de la referencia débil por llamada (cada acceso a `m` cuesta ~0,5 us)
	## Efectos semanales del gabinete: el estilo de cada ministro y la afinidad ideológica media con tu partido (leyes.json › gabinete.identidad).
	## Sin cambios en el gabinete ni en tu ideología el resultado es el mismo cada semana: se calcula una vez.
	if _m.estado.etapa != "gobierno" or _m.estado.gabinete.is_empty():
		return
	var cfg: Dictionary = _cfg()["identidad"]
	var firma := _m.estado.gabinete.hash()
	var eco: Variant = _m.estado.partido.get("eje_eco", 0.0)
	var inst: Variant = _m.estado.partido.get("eje_inst", 0.0)
	if firma != _firma_ident or eco != _ident_eco or inst != _ident_inst:
		_firma_ident = firma
		_ident_eco = eco
		_ident_inst = inst
		_ident_suma = {}
		_ident_afin = 0.0
		for id in _m.estado.gabinete:
			var est: Dictionary = cfg["estilos"].get(String(_m.catalogo_ministros[id].get("estilo", "")), {})
			for ind in est.keys():
				_ident_suma[ind] = float(_ident_suma.get(ind, 0.0)) + float(est[ind])
			_ident_afin += afinidad(id)
	for ind in _ident_suma:
		_m.fx.sumar_ind(ind, _ident_suma[ind], "estilo de tu gabinete")
	_m.fx.sumar_ind("cohesion", float(cfg["peso_afinidad"]) * (_ident_afin / float(_m.estado.gabinete.size()) - 0.5), "afinidad del gabinete con tu ideología")


func pendiente_confirmar() -> bool: return GabineteVistas.pendiente_confirmar(self)  # Solo salida: gabinete por confirmar tras ganar la elección (sim/gabinete_vistas.gd).
func efecto_semanal_de(ids: Array) -> Dictionary: return GabineteVistas.efecto_semanal_de(self, ids)  # Solo salida: efecto semanal de ese gabinete.
func ficha_candidato(id: String) -> Dictionary: return GabineteVistas.ficha_candidato(self, id)  # Solo salida: ficha de un candidato.
func efecto_de_nombrar(id: String) -> Dictionary: return GabineteVistas.efecto_de_nombrar(self, id)  # Solo salida: cambio del efecto semanal al nombrar a `id`.


func revisar_renuncia(actor_id: String, forzar: bool = false) -> Dictionary:
	var _m: MotorTurno = _ref.get_ref()  # una sola resolución de la referencia débil por llamada (cada acceso a `m` cuesta ~0,5 us)
	## Si tu relación con el ministro de ese ministerio cae bajo el umbral (o `forzar`, p. ej. un incidente de presupuesto), renuncia y asume el mejor candidato restante (la relación parte de cero).
	var cfg: Dictionary = _cfg()["identidad"]
	var actual := de_ministerio(actor_id)
	if actual == "" or (not forzar and _m.eventos.relacion_actor(actor_id) > float(cfg["renuncia_bajo"])):
		return {}
	var w: Dictionary = _cfg()["relleno"]["modos"][_cfg()["relleno"]["defecto"]]
	var mejor := ""
	var mejor_p := -INF
	for id in _m.catalogo_ministros.keys():
		if slot_de(String(id)) == actor_id and String(id) != actual:
			var pts := _puntaje(String(id), w, true)
			if pts > mejor_p or (is_equal_approx(pts, mejor_p) and String(id) < mejor):
				mejor_p = pts
				mejor = String(id)
	if mejor == "":
		return {}
	_m.estado.gabinete[_m.estado.gabinete.find(actual)] = mejor
	for evt in _m.catalogo_eventos:  # el nuevo ministro empieza sin historia contigo
		if evt.has("actor") and String(evt["actor"]["id"]) == actor_id:
			_m.estado.decisiones.erase(String(evt["id"]))
	_m.estado.registrar_accion("renuncia", {"ministro": actual, "nuevo": mejor}, true)
	return {"ministro": String(_m.catalogo_ministros[actual]["alias"]), "nuevo": String(_m.catalogo_ministros[mejor]["alias"])}


# ---------------------------------------------------------------- Delegación
func validar_delegacion(ministro_id: String) -> Dictionary:
	## Comprueba que se puede delegar en ese ministro (en gobierno, en el gabinete y bajo el tope por turno); devuelve {ok, razon}.
	var _m: MotorTurno = _ref.get_ref()  # una sola resolución de la referencia débil por llamada (cada acceso a `m` cuesta ~0,5 us)
	if _m.estado.etapa != "gobierno":
		return {"ok": false, "razon": "ministro_no_disponible"}
	if not _m.estado.gabinete.has(ministro_id):
		return {"ok": false, "razon": "ministro_fuera_del_gabinete"}
	if _m.estado.delegadas_turno >= int(_m.catalogo_leyes["delegacion"]["max_por_turno"]):
		return {"ok": false, "razon": "limite_delegaciones"}
	return _OK_DELEGAR


const _OK_DELEGAR := {"ok": true}  # respuesta de solo lectura (sin armar un diccionario por carta delegada)


func prob_fallo(carta: Dictionary, ministro_id: String) -> float:
	## Probabilidad de que el ministro falle al ejecutar la carta delegada.
	var _m: MotorTurno = _ref.get_ref()  # una sola resolución de la referencia débil por llamada (cada acceso a `m` cuesta ~0,5 us)
	var d: Dictionary = _m.catalogo_leyes["delegacion"]
	var mi: Dictionary = _m.catalogo_ministros[ministro_id]
	var p := float(d["prob_fallo_base"]) + float(mi["riesgo_escandalo"]) * float(d["peso_riesgo_escandalo"]) \
			+ float(_m.estado.indicadores.get("riesgo_ejecucion", 0.0)) / 100.0 * float(d["peso_riesgo_ejecucion"]) + _m.mod.consultas.recargo_delegacion(ministro_id)  # §R7
	if mi["categoria_afin"] == carta["categoria"]:
		p -= float(mi["bono_ejecucion"]) * float(d["peso_bono_ejecucion"])
	else:
		p += float(d["recargo_fuera_de_area"])
	return clampf(p, float(d["prob_fallo_min"]), float(d["prob_fallo_max"])) * _m.mod.reglas.factor("fallo_delegacion")  # §R8: servicio civil


func resolver_delegacion(carta: Dictionary, ministro_id: String) -> Dictionary:
	var _m: MotorTurno = _ref.get_ref()  # una sola resolución de la referencia débil por llamada (cada acceso a `m` cuesta ~0,5 us)
	## Sortea con la semilla si el ministro lo hace bien. Si falla: efecto reducido y posible escándalo.
	var d: Dictionary = _m.catalogo_leyes["delegacion"]
	var mi: Dictionary = _m.catalogo_ministros[ministro_id]
	var afin: bool = mi["categoria_afin"] == carta["categoria"]
	var p := float(d["prob_fallo_base"]) + float(mi["riesgo_escandalo"]) * float(d["peso_riesgo_escandalo"]) \
			+ float(_m.estado.indicadores.get("riesgo_ejecucion", 0.0)) / 100.0 * float(d["peso_riesgo_ejecucion"]) + _m.mod.consultas.recargo_delegacion(ministro_id)  # = prob_fallo(carta, ministro_id)
	p = clampf(p - float(mi["bono_ejecucion"]) * float(d["peso_bono_ejecucion"]) if afin else p + float(d["recargo_fuera_de_area"]), float(d["prob_fallo_min"]), float(d["prob_fallo_max"])) * _m.mod.reglas.factor("fallo_delegacion")
	var res := {"fallo": false, "escandalo": false, "anulada": false, "prob_fallo": p, "escala": 1.0 + float(mi["bono_ejecucion"]) if afin else 1.0}
	if _m.rng.randf() < p:
		res["fallo"] = true
		res["escala"] = float(res["escala"]) * float(d["escala_si_falla"])
		res["anulada"] = _m.rng.randf() < float(d["prob_anula_si_falla"])  # el ministro la deja sin hacer: la carta se pierde
		_m.mod.consultas.golpe_delegacion(ministro_id)  # §R7: el fallo daña la relación con ese ministro (y sube su próximo riesgo)
		if _m.rng.randf() < float(d["prob_escandalo_si_falla"]):
			res["escandalo"] = true
			var esc: Dictionary = _m.catalogo_leyes["escandalo"]
			_m.fx.delta_aprobacion(-float(esc["penal_aprobacion"]), "")
			_m.fx.sumar_ind("capital", -float(esc["penal_capital"]))
			_m.estado.registrar_accion("escandalo_ministro", {"ministro": ministro_id}, true)
	return res

