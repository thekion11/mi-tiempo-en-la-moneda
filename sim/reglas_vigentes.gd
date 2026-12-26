class_name ReglasVigentes
extends RefCounted
## Reglas del juego que cambian con lo que el gobierno hizo (§R8, revisión ronda 8: «sistemas que hoy no cambian nada»). Junta en un solo
## lugar las reglas que dejan las reformas institucionales vigentes (data/leyes.json › instituciones › reformas › reglas), los nodos del
## árbol de habilidades (puntos_habilidad › nodos › mods) y las tecnologías completadas (tecnologias › catalogo › reglas). Cada fuente da
## un diccionario {clave: valor}; las claves numéricas se suman y las listas se concatenan. La simulación lee estas reglas en vivo (no se
## copian en las leyes del motor), así que valen igual al cargar una partida: el estado de reformas, habilidades y tecnologías se reproduce.
## Claves que lee la simulación (ver docs/DECISIONES.md §R8): apoyo_congreso, ruido_votos (MotorLegal); tc_sin_control, tc_exito,
## tc_recurso (MotorLegal.resolver_tc); bono_jefaturas_judiciales (Jefaturas); internos_extra (MotorMovimientos); movimientos_extra
## (MotorMovimientos); riesgo_cartas (MotorCartas); fallo_delegacion (MotorGabinete); velocidad_obras, velocidad_obras_regionales
## (MotorObras, por los enlaces de abajo); §R14: también las reglas temporales de los poderes del árbol de habilidades; balas_vedadas, usos_balas, riesgo_<bala> (MotorBalas); peso_mociones_gasto, insistencia_veto,
## veto_gasto_gratis (MotorVeto); tc_negociar_descuento (PreparacionTC); y las semanales de amanecer(). §HR: los pasos hechos de la hoja de
## ruta (sim/hoja_de_ruta.gd) son una fuente más, solo en el gobierno en que se hicieron; sus huellas, en los gobiernos siguientes.

var _ref: WeakRef
var m: MotorTurno:
	get:
		return _ref.get_ref() as MotorTurno
var _firma: int = 0  # caché de la suma de reglas: se rearma cuando cambian las reformas, los nodos o las tecnologías
var _cache: Dictionary = {}
var _hay_firma := false
# r14-rendimiento (23-dic-2026): _todas() se consulta ~13 veces por semana y el hash de las tres fuentes era lo caro. Si son los mismos
# contenedores, con el mismo tamaño y sin invalidar(), no cambiaron: las reformas se aprueban sobre una copia (MotorInstituciones), y los
# nodos y las tecnologías que cambian en su lugar avisan con invalidar() (MotorHabilidades, MotorTecnologias). Si no, o con poderes
# temporales (§R14 de main), el hash como antes.
var _f_fuentes: Array = [null, null, null, null, null]
var _f_tam := PackedInt32Array([-1, -1, -1, -1, -1])
var _f_ciclo := -1  # §HR: las huellas de la hoja de ruta dependen del ciclo (valen en los gobiernos siguientes)
var _f_temp: Array = []  # los poderes temporales en efecto en la última consulta (cambian sin invalidar(): se comparan siempre)
var _f_leg: Dictionary = {}  # §R15: las reglas del legado activas en la última consulta


func _init(p_motor: MotorTurno) -> void:
	_ref = weakref(p_motor)


func _fuentes() -> Array:
	## Diccionarios de reglas activos ahora: reformas vigentes, nodos comprados y tecnologías completadas.
	var _m: MotorTurno = _ref.get_ref()
	var res: Array = []
	var ex := _m.estado.extra
	var vig: Dictionary = ex.get("inst", {}).get("vigentes", {})
	if not vig.is_empty():
		for r in _m.catalogo_leyes.get("instituciones", {}).get("reformas", []):
			if vig.has(String(r["id"])) and r.has("reglas"):
				res.append(r["reglas"])
	var hab: Array = ex.get("habilidad", {}).get("nodos", [])
	if not hab.is_empty():
		var nodos: Dictionary = _m.catalogo_leyes.get("puntos_habilidad", {}).get("nodos", {})
		for id in hab:
			if nodos.has(id) and (nodos[id] as Dictionary).has("reglas"):
				res.append(nodos[id]["reglas"])
	if ex.get("habilidad", {}).has("temp"):  # §R14: reglas de los poderes que siguen en efecto unas semanas
		res.append_array(_m.mod.maestria.reglas_temporales())
	var leg := LegadoGobierno.reglas_activas(_m)  # §R15: sello del legado del gobierno anterior
	if not leg.is_empty():
		res.append(leg)
	var tec: Array = ex.get("tec", {}).get("completas", [])
	if not tec.is_empty():
		for t in _m.catalogo_leyes.get("tecnologias", {}).get("catalogo", []):
			if tec.has(String(t["id"])) and (t as Dictionary).has("reglas"):
				res.append(t["reglas"])
	if ex.has(HojaDeRuta.MODULO):  # §HR: pasos hechos de la hoja de ruta en este gobierno y huellas de los anteriores
		res.append_array(_m.mod.ruta.fuentes_reglas())
	return res


const _VACIO := {}
const _VACIA: Array = []
var _sin_fuentes := false  # la caché es la de ninguna fuente activa (reformas, nodos, tecnologías y poderes vacíos)


func _todas() -> Dictionary:
	var _m: MotorTurno = _ref.get_ref()
	var ex := _m.estado.extra
	if _sin_fuentes and _hay_firma and not (ex.has("inst") or ex.has("tec") or ex.has("legado_activo") or ex.has(HojaDeRuta.MODULO)):  # lo común: siguen sin haber fuentes (se lee del estado, sin caché que pueda quedar vieja; §HR: la hoja de ruta es una fuente)
		var h: Variant = ex.get("habilidad")
		if h == null or not (h.has("temp") or h.get("nodos", _VACIA)):  # sin poderes en efecto ni nodos (un arreglo vacío es falso)
			return _cache
	var hab: Dictionary = ex.get("habilidad", _VACIO)
	var vig: Dictionary = (ex.get("inst", _VACIO) as Dictionary).get("vigentes", _VACIO)
	var nod: Array = hab.get("nodos", _VACIA)
	var com: Array = (ex.get("tec", _VACIO) as Dictionary).get("completas", _VACIA)
	var temp := hab.has("temp")
	var ru: Dictionary = ex.get(HojaDeRuta.MODULO, _VACIO)  # §HR: hoja de ruta (lo común: no existe)
	var rh: Array = _VACIA
	var rf: Dictionary = _VACIO
	var rc := 0
	if not ru.is_empty():
		rf = ru["huellas"]
		rh = ru["hechos"] if int(ru["ciclo"]) == _m.estado.ciclo else _VACIA
		rc = _m.estado.ciclo if not rf.is_empty() else 0
	var leg := LegadoGobierno.reglas_activas(_m)  # §R15
	var vacio := vig.is_empty() and nod.is_empty() and com.is_empty() and not temp and leg.is_empty() and rh.is_empty() and rf.is_empty()  # lo común (los bots no compran nodos ni investigan)
	if vacio and _hay_firma and _sin_fuentes:
		return _cache  # sin fuentes la suma es {} y no hace falta la firma: se pregunta ~14 veces por semana (§R12-R14 rendimiento)
	var ft: Array = _m.mod.maestria.firma_temporales() if temp else _VACIA  # poderes en efecto (cambian con la semana: se comparan siempre)
	if _hay_firma and not vacio and not _sin_fuentes and ft == _f_temp and leg == _f_leg and is_same(vig, _f_fuentes[0]) and is_same(nod, _f_fuentes[1]) \
			and is_same(com, _f_fuentes[2]) and vig.size() == _f_tam[0] and nod.size() == _f_tam[1] and com.size() == _f_tam[2] \
			and is_same(rh, _f_fuentes[3]) and rh.size() == _f_tam[3] and is_same(rf, _f_fuentes[4]) and rf.size() == _f_tam[4] and rc == _f_ciclo:
		return _cache  # r14: los mismos contenedores, sin invalidar() y los mismos poderes en efecto: no cambiaron
	_f_fuentes = [vig, nod, com, rh, rf]
	_f_tam = PackedInt32Array([vig.size(), nod.size(), com.size(), rh.size(), rf.size()])
	_f_temp = ft
	_f_ciclo = rc
	_f_leg = leg
	var f := 0 if vacio else hash([vig, nod, com, ft, leg, rh, rf, rc])
	if _hay_firma and not vacio and not _sin_fuentes and f == _firma:
		return _cache
	var suma := {}
	for fuente in _fuentes():
		for k in fuente:
			var v: Variant = fuente[k]
			if v is Array:
				suma[k] = (suma.get(k, []) as Array) + (v as Array)
			elif v is Dictionary:
				var d: Dictionary = suma.get(k, {})
				for k2 in v:
					d[k2] = float(d.get(k2, 0.0)) + float(v[k2])
				suma[k] = d
			else:
				suma[k] = float(suma.get(k, 0.0)) + float(v)
	_cache = suma
	_firma = f
	_sin_fuentes = vacio
	_hay_firma = true
	return suma


func invalidar() -> void:
	## Los nodos comprados o las tecnologías completas cambiaron en su lugar: la próxima consulta vuelve a comparar las fuentes.
	_f_fuentes = [null, null, null, null, null]


func suma(clave: String) -> float:
	## Suma de la regla numérica `clave` en todas las fuentes activas (0 si nadie la toca).
	var t := _todas()
	return 0.0 if t.is_empty() else float(t.get(clave, 0.0))


func factor(clave: String) -> float:
	## 1 + suma(clave), con piso en reglas_vigentes.factor_min (data/leyes.json): para reglas que escalan una probabilidad o una velocidad.
	return maxf(float((_ref.get_ref() as MotorTurno).catalogo_leyes["reglas_vigentes"]["factor_min"]), 1.0 + suma(clave))


func lista(clave: String) -> Array:
	## Regla de lista (p. ej. balas_vedadas): unión de las fuentes activas.
	return _todas().get(clave, [])


func dic(clave: String) -> Dictionary:
	## Regla de diccionario (p. ej. economia_semanal {indicador: delta}): suma por clave interna.
	return _todas().get(clave, {})


func activa(clave: String) -> bool:
	## ¿Alguna fuente activa toca la regla `clave`?
	return _todas().has(clave)


func enlazar() -> void:
	## Envuelve los enlaces de MotorObras (velocidad de las constructoras y cooperación regional) para sumar velocidad_obras y
	## velocidad_obras_regionales; se llama una vez al armar los módulos.
	var _m: MotorTurno = _ref.get_ref()
	var b0: Callable = _m.obras.bono
	var c0: Callable = _m.obras.coop
	var yo: WeakRef = weakref(self)
	_m.obras.bono = func() -> Dictionary:
		var b: Dictionary = b0.call() if b0.is_valid() else {}
		var r: ReglasVigentes = yo.get_ref()
		var v: float = r.suma("velocidad_obras") if r != null else 0.0
		if v == 0.0:
			return b
		var b2 := b.duplicate()
		b2["velocidad"] = float(b.get("velocidad", 0.0)) + v
		return b2
	_m.obras.coop = func() -> Dictionary:
		var c: Dictionary = c0.call() if c0.is_valid() else {}
		var r: ReglasVigentes = yo.get_ref()
		var v: float = r.suma("velocidad_obras_regionales") if r != null else 0.0
		if v == 0.0 or r.m == null:
			return c
		var c2 := c.duplicate()
		var centro := String(r.m.catalogo_leyes["reglas_vigentes"]["region_central"])
		for reg in r.m.regiones.catalogo:
			var id := String(reg["id"])
			if id != centro:
				c2[id] = float(c.get(id, 0.0)) + v
		return c2


func reglas_de_reforma(id: String) -> Dictionary:
	## Reglas que deja una reforma (para la interfaz): {clave: valor} o {}.
	for r in m.catalogo_leyes.get("instituciones", {}).get("reformas", []):
		if String(r["id"]) == id:
			return r.get("reglas", {})
	return {}


func amanecer() -> void:
	## Cada semana de gobierno: aplica las reglas de efecto semanal (gasto permanente, aprobación en regiones, riesgo, economía, desgaste).
	var _m: MotorTurno = _ref.get_ref()
	if _m.estado.etapa != "gobierno":
		return
	var t := _todas()
	if t.is_empty():
		return
	var cfg: Dictionary = _m.catalogo_leyes["reglas_vigentes"]
	var motivo := String(cfg["texto_motivo"])
	var fs := float(t.get("fiscal_semanal", 0.0))
	if fs != 0.0:
		_m.fx.sumar_ind("fiscal", fs, motivo)
	var rr := float(t.get("riesgo_regen", 0.0))
	if rr != 0.0:
		_m.fx.sumar_ind("riesgo_ejecucion", -rr, motivo)
	var ap := float(t.get("aprobacion_semanal", 0.0))
	if ap != 0.0:
		_m.fx.delta_aprobacion(ap, "")
	var dg := float(t.get("desgaste_aprobacion", 0.0))  # negativo = devuelve parte del desgaste semanal (como el nodo de Comunicación)
	if dg != 0.0:
		_m.fx.delta_aprobacion(float(_m.catalogo_leyes["dinamica"]["desgaste_aprobacion_semanal"]) * -dg, "")
	var eco: Dictionary = t.get("economia_semanal", {})
	if not eco.is_empty():
		_m.economia.ajustar(eco)
	_regiones(t, cfg)


func _regiones(t: Dictionary, cfg: Dictionary) -> void:
	## aprobacion_regiones: todas menos la región central; aprobacion_regiones_bajas: las n regiones con menos aprobación.
	var _m: MotorTurno = _ref.get_ref()
	var ar := float(t.get("aprobacion_regiones", 0.0))
	var ab := float(t.get("aprobacion_regiones_bajas", 0.0))
	var cat := _m.regiones.catalogo
	if (ar == 0.0 and ab == 0.0) or cat.is_empty():
		return
	var d := PackedFloat64Array()
	d.resize(cat.size())
	var centro := String(cfg["region_central"])
	for i in cat.size():
		d[i] = ar if String(cat[i]["id"]) != centro else 0.0
	if ab != 0.0:
		var ap := _m.regiones.aprobaciones(_m.estado)
		var orden: Array = range(cat.size())
		orden.sort_custom(func(a: int, b: int) -> bool: return ap[a] < ap[b] or (ap[a] == ap[b] and a < b))
		for k in mini(int(cfg["n_regiones_bajas"]), orden.size()):
			d[orden[k]] += ab
	_m.regiones.aplicar_por_region(_m.estado, d)
