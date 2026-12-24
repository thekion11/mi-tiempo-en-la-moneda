class_name MotorEconomia
extends RefCounted
## Indicadores económicos ilustrativos (docs/DECISIONES.md §CL; pedidos del usuario del 1-dic-2026: «falta indicadores economicos» y «el detalle
## debe ser como lo hace el banco central»): los de data/leyes.json › economia › indicadores, por secciones. Cada semana vuelven
## hacia su media con un ruido propio (derivado de la semilla y la semana: no consume el azar de la partida), se influyen entre sí por los
## enlaces de los datos, reciben el choque de los eventos económicos y el empuje de las cartas, y en gobierno mueven un poco la aprobación y la
## caja fiscal. No se muestran siempre: cada trimestre sale un informe con cifras, metas y proyección. Cifras en data/leyes.json › economia.
## Estado: estado.economia = {semana: n, acum: [aprobación, fiscal], valores: {id: x}, serie: [{semana, valores}]}. `semana` es un contador propio (no se reinicia entre periodos).

var _ids: Array[String] = []  # tablas del paso semanal (ver _preparar)
var _media := PackedFloat64Array()
var _rev := PackedFloat64Array()
var _ruido := PackedFloat64Array()
var _min := PackedFloat64Array()
var _max := PackedFloat64Array()
var _p_apr := PackedFloat64Array()
var _p_fis := PackedFloat64Array()
var _nz_apr := PackedInt32Array()  # índices con peso no nulo en la aprobación y en la caja
var _nz_fis := PackedInt32Array()
var _ids_u: Array = []  # _ids sin tipo (se compara con las claves de los valores)
var _pos := {}  # id -> primera posición en _ids (= _ids.find(id))
var _defs := {}  # id -> definición del indicador en data/leyes.json (ver _def)
var _enlaces: Array[Array] = []  # [de, a, peso] con índices
var _en_de := PackedInt32Array()  # los mismos enlaces en arrays paralelos (el paso semanal los recorre sin leer arreglos genéricos)
var _en_a := PackedInt32Array()
var _en_w := PackedFloat64Array()
var _azar := RandomNumberGenerator.new()  # ruido propio de la economía
var _pre_sem := 0  # semilla con que se calculó _pre_h = fnv32("semilla:")
var _pre_h := -1
var _ref: WeakRef  # referencia débil: evita el ciclo RefCounted motor <-> módulo
var m: MotorTurno:
	get:
		return _ref.get_ref() as MotorTurno


func _init(p_motor: MotorTurno) -> void:
	_ref = weakref(p_motor)


var _cfg_c: Dictionary = {}  # caché de la sección de leyes (los datos no se reemplazan durante la partida; solo se ajustan en su lugar)


func _cfg() -> Dictionary:
	if _cfg_c.is_empty():
		_cfg_c = (_ref.get_ref() as MotorTurno).catalogo_leyes["economia"]
	return _cfg_c


func _asegurar() -> Dictionary:
	var _m: MotorTurno = _ref.get_ref()  # una sola resolución de la referencia débil por llamada (§EX)
	var e := _m.estado
	var eco := e.economia
	if is_same(eco, _as_eco):  # mismo estado económico que la última vez: sus valores ya están completos si son el mismo diccionario (§EX)
		var v0: Variant = eco.get("valores")
		if is_same(v0, _as_vals) and (v0 as Dictionary).size() == _as_n:
			return v0
	var r := _asegurar_lento(e)
	_as_eco = e.economia
	_as_vals = r
	_as_n = r.size()
	return r


var _as_eco: Variant = null  # caché de _asegurar: estado.economia y sus valores ya completados (con su tamaño)
var _as_vals: Variant = null
var _as_n := -1


func _asegurar_lento(e: EstadoSimulacion) -> Dictionary:
	if not e.economia.has("valores"):
		var v := {}
		for ind in _cfg()["indicadores"]:
			v[String(ind["id"])] = float(ind["inicial"])
		e.economia = {"semana": 0, "acum": [0.0, 0.0], "valores": v, "serie": [{"semana": 0, "valores": v.duplicate()}]}
	var vals: Dictionary = e.economia["valores"]
	if vals.size() < (_cfg()["indicadores"] as Array).size():  # §FB: un estado armado con menos indicadores recibe los nuevos en su valor inicial
		for ind in _cfg()["indicadores"]:
			if not vals.has(String(ind["id"])):
				vals[String(ind["id"])] = float(ind["inicial"])
	return vals


func _def(id: String) -> Dictionary:
	## Definición del indicador por id ({} si no existe), desde un índice armado una vez (el catálogo no cambia en la partida).
	if _defs.is_empty():
		for ind in _cfg()["indicadores"]:
			if not _defs.has(String(ind["id"])):
				_defs[String(ind["id"])] = ind
	return _defs.get(id, {})


func _visible(x: float, decimales: int) -> float:
	return ("%.*f" % [decimales, x]).to_float()


func tiene(id: String) -> bool:
	## ¿Existe el indicador `id` en los datos? (§FB: los indicadores nuevos pueden faltar en datos viejos).
	return not _def(id).is_empty()


func valor(id: String) -> float:
	## Valor actual de un indicador económico (ids en leyes.json › economia › indicadores).
	return float(_asegurar().get(id, 0.0))


func valores() -> Dictionary:
	## Todos los valores actuales {id: x} (compartido: no modificar; para leer varios indicadores en un mismo paso).
	return _asegurar()


func media(id: String) -> float:
	## Media de largo plazo de un indicador económico (0 si no existe).
	var ind := _def(id)
	return float(ind["media"]) if not ind.is_empty() else 0.0


func _empujar(deltas: Dictionary, escala: float = 1.0) -> void:
	if _ids.is_empty():
		_preparar()
	var v := _asegurar()
	for id in deltas:
		var i: int = _pos.get(String(id), -1)  # = _ids.find(id)
		v[id] = clampf(float(v[id]) + float(deltas[id]) * escala, _min[i], _max[i])


func ajustar(deltas: Dictionary) -> void:
	## Empuje directo de una decisión de gobierno (p. ej. la Ley de Presupuestos): {id: delta}, dentro de los límites de cada indicador.
	_empujar(deltas)


func choque_evento(evento_id: String) -> void:
	## Un evento con efecto económico (leyes.json › economia › eventos) mueve los indicadores una vez, al ocurrir.
	var c: Dictionary = _cfg()["eventos"]
	if c.has(evento_id):
		_empujar(c[evento_id])


func carta_jugada(categoria: String, escala: float = 1.0, carta: Dictionary = {}) -> void:
	## Una carta ejecutada empuja la economía según su categoría (leyes.json › economia › cartas), en proporción a lo que se ejecutó.
	## §DT-5: si es una ley que sube la caja, una parte de ese impulso queda como recaudación permanente (ver `recaudacion_semanal`).
	var _m: MotorTurno = _ref.get_ref()  # una sola resolución de la referencia débil por llamada (§EX)
	var rq: Variant = carta.get("requisitos", null)
	if rq != null and (rq as Dictionary).get("ley", null) != null:
		var suma := 0.0
		for ef in carta.get("efectos", []):
			suma += maxf(0.0, float(ef["delta"])) * escala if String(ef["ind"]) == "fiscal" else 0.0
		if suma > 0.0:
			_asegurar()
			_m.estado.economia["leyes_fiscales"] = float(_m.estado.economia.get("leyes_fiscales", 0.0)) + suma
	var c: Dictionary = _cfg()["cartas"]
	if c.has(categoria):
		_empujar(c[categoria], escala)
	_m.mod.indices.carta_jugada(categoria, escala, rq != null and (rq as Dictionary).get("ley", null) != null, String(carta.get("area", "")))  # índices sociales
	_m.mod.vitrina.carta_jugada(carta, escala)  # deporte, ciencia y cultura: el nivel del área y lo invertido (docs/VITRINA.md)


func _preparar() -> void:
	## Tablas del paso semanal, armadas una vez por partida a partir de los datos (el paso corre cada semana y debe costar microsegundos).
	var cfg := _cfg()
	var pos := {}
	for ind in cfg["indicadores"]:
		if not _pos.has(String(ind["id"])):
			_pos[String(ind["id"])] = _ids.size()
		pos[String(ind["id"])] = _ids.size()
		_ids.append(String(ind["id"]))
		_media.append(float(ind["media"]))
		_rev.append(float(ind["reversion"]))
		_ruido.append(float(ind["ruido"]))
		_min.append(float(ind["min"]))
		_max.append(float(ind.get("max", INF)))  # §FB: sin «max» el indicador no tiene techo (dueño: «el crecimiento maximo del pib ... no deberian existir»)
	for en in cfg["enlaces"]:
		_enlaces.append([int(pos[String(en["de"])]), int(pos[String(en["a"])]), float(en["peso"])])
		_en_de.append(int(pos[String(en["de"])]))
		_en_a.append(int(pos[String(en["a"])]))
		_en_w.append(float(en["peso"]))
	_p_apr.resize(_ids.size())
	_p_fis.resize(_ids.size())
	for i in range(_ids.size()):
		_p_apr[i] = float(cfg["efectos"]["aprobacion"].get(_ids[i], 0.0))
		_p_fis[i] = float(cfg["efectos"]["fiscal"].get(_ids[i], 0.0))
		if _p_apr[i] != 0.0:
			_nz_apr.append(i)
		if _p_fis[i] != 0.0:
			_nz_fis.append(i)
	_ids_u = Array(_ids)


func amanecer() -> void:
	## Paso semanal: vuelta a la media, ruido de la semana y enlaces entre indicadores (todo calculado sobre los valores de la semana anterior);
	## cada `semanas_informe` guarda un punto de la serie; en gobierno, la economía mueve la aprobación y la caja fiscal dentro de sus topes.
	var _m: MotorTurno = _ref.get_ref()  # una sola resolución de la referencia débil por llamada (§EX)
	if _ids.is_empty():
		_preparar()
	var cfg := _cfg()
	var e := _m.estado
	var v := _asegurar()
	if not _nat_visto:  # ruta nativa (sim/nativo.gd, docs/NATIVO.md): se decide una vez por motor
		_nat_visto = true
		_nat = Nativo.crear("NucleoEconomia")
		if _nat != null and not bool(_nat.configurar(cfg)):
			_nat = null  # datos que la ruta nativa no conoce: sigue la de GDScript
	if _nat != null:  # = lo de abajo, en C++ (mismo resultado): valores, serie y acumulado; devuelve lo que toca aplicar
		var r: PackedFloat64Array = _nat.amanecer(e.economia, v, e.semilla, e.etapa == "gobierno")
		if not r.is_empty():
			_aplicar_acumulado(r[0], r[1])
		return
	var n := _ids.size()
	var semana := int(e.economia["semana"]) + 1  # contador propio: el calendario de la partida reinicia la semana al pasar de campaña a gobierno
	e.economia["semana"] = semana
	if e.semilla != _pre_sem or _pre_h < 0:
		_pre_sem = e.semilla
		_pre_h = Huella.fnv32("%d:" % e.semilla)
	_azar.seed = Huella.fnv32_mas(_pre_h, "%d:economia" % semana)  # = fnv32("semilla:semana:economia"): generador propio, sembrado por semilla y semana (no consume el azar de la partida)
	var ids := _ids  # locales: leer un campo del objeto en cada vuelta cuesta más (§EX)
	var antes: PackedFloat64Array
	if v.size() == n and v.keys() == _ids_u:  # valores en el orden de los indicadores: se leen de una vez, sin buscar cada id (§EX)
		antes = PackedFloat64Array(v.values())
	else:
		antes.resize(n)
		for i in range(n):
			antes[i] = float(v[ids[i]])
	var ahora := PackedFloat64Array()
	ahora.resize(n)
	var med := _media
	var rev := _rev
	var ru := _ruido
	var az := _azar
	for i in range(n):
		ahora[i] = antes[i] + (med[i] - antes[i]) * rev[i] + az.randf_range(-ru[i], ru[i])
	var de := _en_de
	var a := _en_a
	var w := _en_w
	for k in range(de.size()):  # p. ej. más inflación empuja la tasa; menos crecimiento, más desempleo
		ahora[a[k]] += w[k] * (antes[de[k]] - med[de[k]])
	var apr := 0.0
	var fis := 0.0
	var mn := _min
	var mx := _max
	for i in range(n):
		ahora[i] = clampf(ahora[i], mn[i], mx[i])
		v[ids[i]] = ahora[i]
	var pa := _p_apr
	var pf := _p_fis
	for i in _nz_apr:  # solo los indicadores con peso: un término nulo no cambia la suma (mismo orden de suma, §EX)
		apr += (ahora[i] - med[i]) * pa[i]
	for i in _nz_fis:
		fis += (ahora[i] - med[i]) * pf[i]
	var serie: Array = e.economia["serie"]
	if semana - int(serie.back()["semana"]) >= int(cfg["semanas_informe"]):
		serie.append({"semana": semana, "valores": v.duplicate()})
		while serie.size() > int(cfg["puntos_serie"]):
			serie.pop_front()
	if e.etapa != "gobierno":
		return
	var ef: Dictionary = cfg["efectos"]
	var ac: Array = e.economia["acum"]  # se acumula cada semana (acotado) y se aplica cada `cada_semanas`: mover la aprobación recorre las 16 regiones
	ac[0] = float(ac[0]) + clampf(apr, -float(ef["tope_aprobacion"]), float(ef["tope_aprobacion"]))
	ac[1] = float(ac[1]) + clampf(fis, -float(ef["tope_fiscal"]), float(ef["tope_fiscal"])) + recaudacion_semanal()
	if semana % int(ef["cada_semanas"]) != 0:
		return
	apr = float(ac[0])
	fis = float(ac[1])
	e.economia["acum"] = [0.0, 0.0]
	_aplicar_acumulado(apr, fis)


var _nat: Object = null  # NucleoEconomia (C++) o null: ruta GDScript
var _nat_visto := false


func _aplicar_acumulado(apr: float, fis: float) -> void:
	## Lo acumulado de las últimas `cada_semanas` semanas mueve la aprobación y la caja (compartido por la ruta GDScript y la nativa).
	var _m: MotorTurno = _ref.get_ref()
	var cfg := _cfg()
	var e := _m.estado
	if not is_zero_approx(apr):
		var a0 := e.ind("aprobacion")
		_m.fx.delta_aprobacion(apr, "")
		_m.fx.anotar("aprobacion", String(cfg["texto_motivo"]), e.ind("aprobacion") - a0)
	if not is_zero_approx(fis):
		_m.fx.sumar_ind("fiscal", fis, String(cfg["texto_motivo_fiscal"]))


func recaudacion_semanal() -> float:
	## §DT-5 (8-dic-2026): recaudación permanente de las leyes que subieron la caja, menor que su impulso inicial («boom») y movida
	## por la actividad: crecimiento y consumo sobre su media la suben, bajo su media la bajan (economia › recaudacion).
	var r: Dictionary = _cfg()["recaudacion"]
	var base := float((_ref.get_ref() as MotorTurno).estado.economia.get("leyes_fiscales", 0.0)) * float(r["fraccion_semanal"])
	if base <= 0.0:
		return 0.0
	var v := _asegurar()
	var act := 1.0 + float(r["peso_crecimiento"]) * (float(v["crecimiento"]) - media("crecimiento")) + float(r["peso_consumo"]) * (float(v["consumo"]) - media("consumo"))
	return minf(base * clampf(act, float(r["actividad_min"]), float(r["actividad_max"])), float(r["tope_semanal"]))


func informe_visible() -> bool:
	## ¿Se publica el informe trimestral? Un escenario de época anterior a 1960 lo oculta (EscenarioEconomia: cita instituciones y series de hoy).
	return bool(_cfg().get(EscenarioEconomia.VISIBLE, true))


func contexto() -> String:
	## Texto de la economía de la época que trae el escenario, con su fuente ("" sin escenario): solo presentación (Hacienda).
	return String(_cfg().get(EscenarioEconomia.CONTEXTO, ""))


func toca_informe() -> bool:
	## ¿Esta semana se publicó un punto nuevo de la serie (informe trimestral)?
	var _m: MotorTurno = _ref.get_ref()  # una sola resolución de la referencia débil por llamada (§EX)
	_asegurar()
	var serie: Array = _m.estado.economia["serie"]
	return serie.size() > 1 and int(serie.back()["semana"]) == int(_m.estado.economia["semana"])


func proyeccion(id: String, semanas: int = 0) -> Dictionary:
	## Rango proyectado para un indicador a `semanas` (por defecto, un año): el valor esperado por la vuelta a la media, más y menos su banda,
	## que se abre con la raíz del horizonte. {min, max}.
	return _proyectar(_def(id), valor(id), float(_cfg()["semanas_proyeccion"]), semanas)


static func _proyectar(ind: Dictionary, x: float, base: float, semanas: int) -> Dictionary:
	## Cálculo de `proyeccion` con la definición, el valor y el horizonte base ya leídos (el informe lo repite ~40 veces por publicación).
	var h := base if semanas <= 0 else float(semanas)
	var esperado := float(ind["media"]) + (x - float(ind["media"])) * pow(1.0 - float(ind["reversion"]), h)
	var banda := float(ind["banda"]) * sqrt(h / base)
	return {"min": maxf(float(ind["min"]), esperado - banda), "max": minf(float(ind.get("max", INF)), esperado + banda)}


func informe(diferir: bool = false) -> Dictionary:
	## Informe al estilo de un banco central (solo lectura): {semana, filas: [{id, nombre, unidad, decimales, valor, anterior, cambio, meta, proy_min,
	## proy_max, bueno_si_sube}], tasa: {valor, anterior, decision}, comunicado, serie}. `anterior` es el informe previo (o el inicio).
	var _m: MotorTurno = _ref.get_ref()  # una sola resolución de la referencia débil por llamada (§EX)
	var v := _asegurar()
	var serie: Array = _m.estado.economia["serie"]
	var previo: Dictionary = serie[serie.size() - 2]["valores"] if toca_informe() else serie.back()["valores"]
	if diferir:  # todo el informe se arma después (completar_informe) con lo de hoy, que se guarda aquí; los puntos de la serie no cambian tras agregarse (§EX)
		return {"_diferido": {"valores": v.duplicate(), "previo": previo, "semana": int(_m.estado.economia["semana"]), "serie": serie.duplicate(), "fiscal": _m.estado.ind("fiscal")}}
	var inf_base := _informe_base(v, previo, int(_m.estado.economia["semana"]), serie.duplicate())
	inf_base.merge(InformeEconomia.ampliar(self, _cfg(), inf_base))  # resumen, tabla a tres años, corredor de la tasa, escenarios y riesgos
	return inf_base


func _informe_base(v: Dictionary, previo: Dictionary, semana: int, serie: Array) -> Dictionary:
	## Filas, tasa, inflación y comunicado del informe (la parte corta), con los valores dados.
	var cfg := _cfg()
	var paso := float(cfg["paso_tasa"])
	var filas: Array[Dictionary] = []
	var base_h := float(cfg["semanas_proyeccion"])
	for ind in cfg["indicadores"]:
		var id := String(ind["id"])
		var p := _proyectar(_def(id), float(v.get(id, 0.0)), base_h, 0)  # = proyeccion(id), sin volver a leer el estado por cada indicador
		var grano := paso if id == "tasa" else 0.0  # la tasa se informa en múltiplos de su paso, como la fija un banco central
		var ahora := _visible(snappedf(float(v[id]), grano), int(ind["decimales"]))  # lo que se informa es lo que se ve: el cambio y la meta se miden con las cifras mostradas
		var antes := _visible(snappedf(float(previo[id]), grano), int(ind["decimales"]))
		filas.append({"id": id, "grupo": String(ind["grupo"]), "nombre": String(ind["nombre"]), "unidad": String(ind["unidad"]), "decimales": int(ind["decimales"]), "valor": ahora,
				"anterior": antes, "cambio": ahora - antes, "meta": ind.get("meta", null), "proy_min": snappedf(float(p["min"]), grano), "proy_max": snappedf(float(p["max"]), grano),
				"bueno_si_sube": ind.get("bueno_si_sube", null)})
		if ind.has("sectores"):  # #178: desglose de referencia (ilustrativo, con fuente) que la interfaz muestra bajo la fila
			filas.back()["sectores"] = ind["sectores"]
	var d_tasa := snappedf(float(v["tasa"]), paso) - snappedf(float(previo["tasa"]), paso)
	var decision := "mantiene" if is_zero_approx(d_tasa) else ("sube" if d_tasa > 0.0 else "baja")
	var meta_inf: Dictionary = _def("inflacion")["meta"]
	var inf := _visible(float(v["inflacion"]), int(_def("inflacion")["decimales"]))
	var clave := "en_meta" if inf >= float(meta_inf["min"]) and inf <= float(meta_inf["max"]) else ("sobre_meta" if inf > float(meta_inf["max"]) else "bajo_meta")
	var te: Dictionary = cfg["textos_estado"]
	var inf_base := {"semana": semana, "filas": filas, "grupos": cfg["grupos"], "inflacion": {"estado": clave, "texto": String(te[clave])}, "texto_tasa": String(te[decision]), "tasa": {"valor": snappedf(float(v["tasa"]), paso), "anterior": snappedf(float(previo["tasa"]), paso), "cambio": d_tasa, "decision": decision},
			"comunicado": "%s %s" % [String(cfg["comunicados"]["tasa"][decision]), String(cfg["comunicados"]["inflacion"][clave])], "serie": serie}  # copia superficial: los puntos de la serie no se modifican tras agregarse (cada uno es un diccionario nuevo)
	return inf_base


var diferir_informe := false  # Partida.reproducir: los avisos de las semanas ya jugadas nadie los ve; la parte larga del informe se arma solo si se pide (§EX)


func completar_informe(inf: Dictionary) -> void:
	## Arma la parte larga de un informe diferido con los valores guardados al publicarlo: queda igual que si se hubiera armado entonces.
	if not inf.has("_diferido"):
		return
	var d: Dictionary = inf["_diferido"]
	inf.erase("_diferido")
	inf.merge(_informe_base(d["valores"], d["previo"], int(d["semana"]), d["serie"]))
	inf.merge(InformeEconomia.ampliar(self, _cfg(), inf, d["valores"], float(d["fiscal"])))


func descripcion_informe(inf: Dictionary) -> String:
	## Texto del aviso del informe (el comunicado y la advertencia de que es ilustrativo); "" si el informe está diferido.
	return "" if inf.has("_diferido") else "%s %s" % [String(inf["comunicado"]), String(_cfg()["texto_ilustrativo"])]


func evento_informe() -> Dictionary:
	## Si esta semana toca informe, el aviso que acompaña a los eventos de la semana (no entra al catálogo ni al reloj del director); si no, {}.
	if not toca_informe() or not informe_visible():
		return {}
	var cfg := _cfg()
	var inf := informe(diferir_informe)
	return {"id": "eco_informe", "titulo": String(cfg["titulo_informe"]), "descripcion": descripcion_informe(inf), "hora": String(cfg["hora_informe"]),
			"votacion": null, "efectos": [], "menor": not informe_completo(), "informe": inf}


func informe_completo() -> bool:
	## El informe de este trimestre abre su hoja; los otros llegan como aviso breve y se leen en Gestión (§C5: el espacio es para decidir).
	return posmod(int((_ref.get_ref() as MotorTurno).estado.economia["semana"]) / maxi(1, int(_cfg()["semanas_informe"])) - 1, int(_cfg().get("pantalla_cada", 1))) == 0
