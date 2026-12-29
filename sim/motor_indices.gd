class_name MotorIndices
extends RefCounted
## Índices sociales con fuente oficial (dueño, 23-dic-2026: «nos faltan índices sociales en el juego, un apartado solo de los indicadores
## generales»; docs/INDICES_SOCIALES.md). Ocho índices (pobreza multidimensional, Gini, informalidad, déficit habitacional, victimización,
## percepción de inseguridad, confianza en el Gobierno y participación cultural) parten de su última cifra oficial y se mueven cada semana de
## gobierno hacia una meta: inicial + Σ sigue[x] × (x − su valor de partida) + impulso. El impulso es lo que dejan las cartas (por categoría;
## las leyes pesan factor_ley) y los eventos (por familia o id), que llega «rezago» semanas después y se desgasta cada semana. Sin azar: el
## replay da lo mismo. En un gobierno de época (calendario anterior a anio_base) los índices no se calculan ni se muestran.
## También guarda la foto de todos los indicadores al empezar cada gobierno (y la del final del anterior), para el apartado «Indicadores» y
## el informe del legado: resumen_mandato(). Cifras en data/leyes.json › indices_sociales. Valores en vivo (contrato con el informe del legado,
## sim/bitacora_legado.gd): estado.extra["indices_sociales"] = {id: x}, solo si la partida los calcula. El resto en estado.extra["indices"]:
## {imp: {id: x}, cola: {"s<semana>": {id: delta}}, sem: n, serie: [{s, v}], inicio: foto, previos: [{inicio, fin}]}.

const CLAVE := "indices"
const CLAVE_VALORES := "indices_sociales"  # contrato: {id: valor}, lo lee la bitácora del legado
const CABECERA := ["aprobacion", "capital", "cohesion", "fiscal"]

var _ref: WeakRef  # referencia débil: evita el ciclo RefCounted motor <-> módulo
var _cfg_c: Dictionary = {}
var _activo := -1  # -1 sin calcular; 0 o 1 (los datos y el calendario no cambian durante la partida)
var _ids: Array[String] = []  # tablas armadas una vez (ver _preparar)
var _defs: Dictionary = {}
var _ent: Array = []  # indicadores que siguen los índices, sin repetir: [es_eco, id, ref]
var _dif := PackedFloat64Array()  # x − ref de cada uno esta semana (se reescribe en cada paso)
var _sig_pos: Array[PackedInt32Array] = []  # por índice: posiciones en _ent de lo que sigue y su peso
var _sig_peso: Array[PackedFloat64Array] = []
var _claves: Dictionary = {}  # semana -> "s<semana>" (clave de la cola)
var _rez: Dictionary = {}  # id -> semanas de rezago (al menos 1)
var _par: Array[PackedFloat64Array] = []  # por índice: [inicial, 1 - desgaste, ajuste, min, max] (el paso semanal no lee diccionarios)


func _init(p_motor: MotorTurno) -> void:
	_ref = weakref(p_motor)


func _cfg() -> Dictionary:
	if _cfg_c.is_empty():
		_cfg_c = (_ref.get_ref() as MotorTurno).catalogo_leyes.get("indices_sociales", {})
	return _cfg_c


func hay() -> bool:
	## ¿Trae la partida la sección de índices? (datos viejos o recortados no la tienen).
	return not _cfg().is_empty()


static func anio_inicio(m: MotorTurno) -> int:
	## Año en que empieza el mandato con el calendario de la partida (corrido por un escenario de época).
	return String(m.catalogo_leyes["calendario"]["fecha_inicio_mandato"]).substr(0, 4).to_int()


func epoca() -> bool:
	## ¿Es un gobierno de época (empieza antes de anio_base)? Entonces no hay cifras de hoy que valgan.
	return hay() and anio_inicio(_ref.get_ref() as MotorTurno) < int(_cfg()["anio_base"])


func activo() -> bool:
	## Los índices nuevos existen en esta partida: hay datos y el gobierno no es de época.
	if _activo < 0:
		_activo = 1 if hay() and not epoca() else 0
	return _activo == 1


func _preparar() -> void:
	var m: MotorTurno = _ref.get_ref()
	var ref_eco := {}
	for ind in m.catalogo_leyes["economia"]["indicadores"]:
		ref_eco[String(ind["id"])] = float(ind["inicial"])
	var nuc: Dictionary = _cfg()["nucleo"]
	var pos := {}
	for ind in _cfg()["indices"]:
		var id := String(ind["id"])
		_ids.append(id)
		_defs[id] = ind
		_rez[id] = maxi(1, int(ind["rezago"]))
		_par.append(PackedFloat64Array([float(ind["inicial"]), 1.0 - float(ind["desgaste"]), float(ind["ajuste"]), float(ind["min"]), float(ind["max"])]))
		var ps := PackedInt32Array()
		var pesos := PackedFloat64Array()
		for x in ind["sigue"]:
			if not pos.has(x):
				var es_eco := ref_eco.has(x)
				pos[x] = _ent.size()
				_ent.append([es_eco, String(x), float(ref_eco[x]) if es_eco else float(nuc[x]["ref"])])
			ps.append(pos[x])
			pesos.append(float(ind["sigue"][x]))
		_sig_pos.append(ps)
		_sig_peso.append(pesos)
	_dif.resize(_ent.size())


func _st(crear: bool = true) -> Dictionary:
	## Estado de los índices; con crear = false (lecturas de la interfaz) no escribe nada en la partida: mirar no cambia la huella.
	if _ids.is_empty():
		_preparar()
	var e := (_ref.get_ref() as MotorTurno).estado
	var st: Variant = e.extra.get(CLAVE)
	if st is Dictionary:
		return st
	var imp := {}
	for id in _ids:
		imp[id] = 0.0
	var nuevo := {"imp": imp, "cola": {}, "sem": 0, "serie": [], "inicio": {}, "previos": []}
	if crear:
		if activo():
			e.extra[CLAVE_VALORES] = _iniciales()
		e.extra[CLAVE] = nuevo
	return nuevo


func _iniciales() -> Dictionary:
	var v := {}
	for id in _ids:
		v[id] = float(_defs[id]["inicial"])
	return v


func _vals() -> Dictionary:
	## Valores en vivo (sin escribir en la partida: antes del primer gobierno son las cifras de partida).
	if _ids.is_empty():
		_preparar()
	var v: Variant = (_ref.get_ref() as MotorTurno).estado.extra.get(CLAVE_VALORES)
	return v if v is Dictionary else _iniciales()


func valor(id: String) -> float:
	## Valor actual de un índice social (su inicial si la partida no los calcula).
	if not activo():
		return float(_def(id).get("inicial", 0.0))
	return float(_vals().get(id, 0.0))


func _def(id: String) -> Dictionary:
	if _ids.is_empty() and hay():
		_preparar()
	return _defs.get(id, {})


func ids() -> Array[String]:
	## Ids de los índices sociales, en el orden de los datos.
	if _ids.is_empty() and hay():
		_preparar()
	return _ids


func amanecer() -> void:
	## Paso semanal de gobierno: llega el impulso que vence esta semana, el impulso se desgasta y cada índice avanza hacia su meta.
	## Cada semanas_serie semanas guarda un punto de la serie (índices y los cuatro de arriba). Unas decenas de operaciones por semana.
	if not hay():
		return
	var m: MotorTurno = _ref.get_ref()
	var st := _st()
	var sem := int(st["sem"]) + 1
	st["sem"] = sem
	if activo():
		_paso(m, st, sem)
	var cada := int(_cfg()["semanas_serie"])
	if sem % cada == 0:
		var serie: Array = st["serie"]
		serie.append({"s": sem, "v": _punto(m)})
		if serie.size() > int(_cfg()["max_puntos_serie"]):
			serie.pop_front()


func _paso(m: MotorTurno, st: Dictionary, sem: int) -> void:
	var v: Dictionary = m.estado.extra[CLAVE_VALORES]
	var imp: Dictionary = st["imp"]
	var cola: Dictionary = st["cola"]
	var k := _clave(sem)
	if cola.has(k):
		var d: Dictionary = cola[k]
		for id in d:
			imp[id] = float(imp[id]) + float(d[id])
		cola.erase(k)
	var eco := m.economia.valores()
	var nucleo := m.estado.indicadores
	for j in range(_ent.size()):
		var en: Array = _ent[j]
		var r: float = en[2]
		_dif[j] = (float(eco.get(en[1], r)) if en[0] else float(nucleo.get(en[1], 0.0))) - r
	for i in range(_ids.size()):
		var id := _ids[i]
		var pa := _par[i]
		var meta := pa[0]
		var ps := _sig_pos[i]
		var pesos := _sig_peso[i]
		for j in range(ps.size()):
			meta += pesos[j] * _dif[ps[j]]
		var im := float(imp[id]) * pa[1]
		imp[id] = im
		var x0 := float(v[id])
		v[id] = clampf(x0 + pa[2] * (meta + im - x0), pa[3], pa[4])


func _punto(m: MotorTurno) -> Dictionary:
	var p := {}
	for id in CABECERA:
		p[id] = m.estado.ind(id)
	if activo():
		var v := _vals()
		for id in _ids:
			p[id] = float(v[id])
	return p


func _clave(sem: int) -> String:
	var k: Variant = _claves.get(sem)
	if k == null:
		k = "s%d" % sem
		_claves[sem] = k
	return k


func _encolar(deltas: Dictionary, f: float) -> void:
	if f == 0.0 or deltas.is_empty():
		return
	var st := _st()
	var cola: Dictionary = st["cola"]
	var sem := int(st["sem"])
	for id in deltas:
		var k := _clave(sem + int(_rez[id]))
		var b: Variant = cola.get(k)
		if b == null:
			b = {}
			cola[k] = b
		b[id] = float(b.get(id, 0.0)) + float(deltas[id]) * f


func carta_jugada(categoria: String, escala: float, es_ley: bool, area: String = "", area_peso: float = 1.0) -> void:
	## Una carta ejecutada en el gobierno deja su impulso por categoría (las leyes pesan factor_ley), que llega con el rezago de cada índice.
	## Una carta de deporte, ciencia o cultura (campo «area», docs/VITRINA.md) deja además lo de su área (vitrina › indices_por_area) por su
	## area_peso (las leyes marcadas, 0,5: como en el nivel de la vitrina); si su área y su categoría mueven el mismo índice, cuenta solo lo
	## del área (no se suma dos veces la participación cultural).
	if not activo() or (_ref.get_ref() as MotorTurno).estado.etapa != "gobierno":
		return
	var d: Variant = (_cfg()["cartas"] as Dictionary).get(categoria) if area == "" else _deltas(categoria, area, area_peso)
	if d != null and not (d as Dictionary).is_empty():
		_encolar(d, escala * (float(_cfg()["factor_ley"]) if es_ley else 1.0))


func _deltas(categoria: String, area: String, area_peso: float = 1.0) -> Dictionary:
	var d: Dictionary = (_cfg()["cartas"] as Dictionary).get(categoria, {})
	if area == "":
		return d
	var pa: Dictionary = ((_ref.get_ref() as MotorTurno).catalogo_leyes.get("vitrina", {}).get("indices_por_area", {}) as Dictionary).get(area, {})
	if pa.is_empty():
		return d
	var out := d.duplicate()
	for id in pa:
		out[id] = float(pa[id]) * area_peso
	return out


func efectos_carta(categoria: String, es_ley: bool = false, area: String = "", area_peso: float = 1.0) -> Array:
	## Lo que una carta de esa categoría (y de esa área por su area_peso, si es de deporte, ciencia o cultura) deja en los índices, como efectos
	## [{"ind": id, "delta": x}] (contrato con el informe del legado: «qué decisiones los movieron»). Es el impulso total antes del rezago y
	## del desgaste; [] si la partida no calcula índices.
	var out: Array = []
	if not activo():
		return out
	var f := float(_cfg()["factor_ley"]) if es_ley else 1.0
	var d := _deltas(categoria, area, area_peso)
	for id in d:
		out.append({"ind": String(id), "delta": float(d[id]) * f})
	return out


func en_camino(id: String) -> float:
	## Impulso que ya dejaron las cartas y los eventos y todavía no llega a ese índice (por el rezago). Solo lectura.
	var st := _st(false)
	var t := 0.0
	for k in st["cola"]:
		t += float((st["cola"][k] as Dictionary).get(id, 0.0))
	return t


func choque_evento(evt: Dictionary) -> void:
	## Un evento del gobierno empuja los índices por su familia (desastres naturales) o por su id (choques del empleo y la inversión).
	if not activo() or (_ref.get_ref() as MotorTurno).estado.etapa != "gobierno":
		return
	var c := _cfg()
	var d: Variant = (c["familias_evento"] as Dictionary).get(String(evt.get("familia", "")))
	if d != null: _encolar(d, 1.0)
	d = (c["eventos"] as Dictionary).get(String(evt.get("id", "")))
	if d != null: _encolar(d, 1.0)


func foto() -> Dictionary:
	## Todos los indicadores del apartado ahora: {sem, sem_eco, turno, ciclo, v: {id: x}} (los cuatro de arriba, la economía y los índices).
	var m: MotorTurno = _ref.get_ref()
	var st := _st(false)
	var v := _punto(m)
	var eco := m.economia.valores()
	for id in eco:
		v[id] = float(eco[id])
	return {"sem": int(st["sem"]), "sem_eco": int(m.estado.economia.get("semana", 0)), "turno": m.estado.turno_actual, "ciclo": m.estado.ciclo, "v": v}


func al_asumir() -> void:
	## Empieza un gobierno: guarda la foto de partida (y cierra la del gobierno anterior) y reinicia la serie del mandato.
	if not hay():
		return
	var st := _st()
	var f := foto()
	if not (st["inicio"] as Dictionary).is_empty():
		var previos: Array = st["previos"]
		previos.append({"inicio": st["inicio"], "fin": f})
		if previos.size() > int(_cfg()["max_mandatos"]):
			previos.pop_front()
	st["inicio"] = f
	st["serie"] = [{"s": int(st["sem"]), "v": _punto(_ref.get_ref() as MotorTurno)}]


func resumen_mandato(n: int = -1) -> Dictionary:
	## Resumen para el apartado «Indicadores» y el informe del legado (docs/INDICES_SOCIALES.md): con n = -1, el gobierno en curso (fin = hoy);
	## con n ≥ 0, el gobierno cerrado n de los guardados (0 = el más antiguo). {inicio: {id: x}, fin: {id: x}, semanas, cerrado,
	## filas: [{id, seccion, nombre, unidad, decimales, bueno_si_sube, inicio, fin, cambio, mejora}]} con solo los indicadores visibles.
	## mejora: 1 si el cambio es bueno, -1 si es malo, 0 si no se movió al redondear. {} sin datos.
	if not hay():
		return {}
	return IndicesVista.resumen(_ref.get_ref() as MotorTurno, self, n)
