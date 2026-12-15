class_name Regiones
extends RefCounted
## Aprobación regional y su promedio nacional ponderado por población.

var catalogo: Array[Dictionary] = []
var pesos: Dictionary = {}
var _ids := PackedStringArray()  # ids y pesos en arrays paralelos: los recorridos por región son lo más frecuente de la simulación
var _w := PackedFloat64Array()
var proveedor_pisos: Callable = Callable():  # () -> Dictionary id -> piso (PisoIdeologico.pisos); sin él no hay piso
	set(v):
		proveedor_pisos = v
		var o: Object = v.get_object() if v.is_valid() else null
		cota_pisos = float(o.call(&"cota_pisos")) if o != null and o.has_method(&"cota_pisos") else INF
var cota_pisos := INF  # ningún piso del proveedor pasa de esta cifra (la pide a su objeto al asignarlo): una región por encima no necesita consultarlo
var _bajo := false  # en el último aplicar_delta alguna región quedó bajo cota_pisos: el siguiente consulta los pisos antes del recorrido
var piso_nacional: float = 0.0  # promedio ponderado de los pisos regionales vigentes
var piso_frenado: float = 0.0  # puntos de aprobación nacional que el piso evitó perder en la semana (solo salida para la UI; se vacía al cerrar el turno)
var _p := PackedFloat64Array()  # pisos por región, en el orden de _ids
var _ult_pisos: Dictionary = {}  # último diccionario de pisos copiado a _p (caché: si el proveedor devuelve el mismo, no se recopia)
# Aprobación por región en el orden de _ids: la fuente de trabajo de las operaciones de esta clase (aplicar_delta es lo más llamado de la simulación).
# El diccionario estado.aprobacion_regional se pone al día solo cuando alguien lo lee o lo asigna (su getter llama a Regiones.sinc), con los mismos
# valores y el mismo orden de claves que si se escribiera en cada operación; si alguien lo leyó (y pudo cambiarlo), _a se vuelve a leer antes de usarse.
var _a := PackedFloat64Array()
var _e_id := 0  # id de instancia del estado enlazado (sin referencia fuerte)
var _de: Dictionary = {}  # su diccionario de aprobación regional
var _vigente := false  # _a refleja _de
var _sucio := false  # _a tiene cambios que _de aún no tiene


func cargar(p_regiones: Array) -> void:
	## Carga las regiones y calcula los pesos por población.
	if _sucio:
		_volcar()
	_vigente = false
	catalogo.clear()
	pesos.clear()
	var total: float = 0.0
	for r in p_regiones:
		catalogo.append(r)
		total += float(r["poblacion_miles"])
	_ids = PackedStringArray()
	_w = PackedFloat64Array()
	_p = PackedFloat64Array()
	_ult_pisos = {}
	_rb_de = {}
	for r in catalogo:
		pesos[r["id"]] = float(r["poblacion_miles"]) / total if total > 0.0 else 0.0
		_ids.append(r["id"])
		_w.append(float(pesos[r["id"]]))
		_p.append(0.0)


static func sinc(e: Object) -> void:
	## Pone al día el diccionario de aprobación regional del estado `e` (lo llama su getter): vuelca lo que la Regiones enlazada tenga pendiente.
	var f: Callable = e.get_meta(&"sinc_reg", Callable())
	if f.is_valid():
		f.call(e)


func _sinc(e: Object) -> void:
	if e.get_instance_id() != _e_id:
		return
	if _sucio:
		_volcar()
	_vigente = false  # quien leyó el diccionario pudo cambiarlo: se vuelve a leer antes de usar _a


func _volcar() -> void:
	for i in range(_ids.size()):
		_de[_ids[i]] = _a[i]
	_sucio = false


func _enlazar(estado: EstadoSimulacion) -> void:
	## Lee la aprobación regional del estado a _a (solo si cambió de estado o alguien leyó el diccionario desde la última operación).
	if _sucio:
		_volcar()
	var d: Dictionary = estado.aprobacion_regional  # el getter hace volcar a quien estuviera enlazado a este estado
	_e_id = estado.get_instance_id()
	_de = d
	estado.set_meta(&"sinc_reg", _sinc)  # en un meta: la instantánea solo guarda variables del script
	var n := _ids.size()
	_a.resize(n)
	for i in range(n):
		_a[i] = float(d.get(_ids[i], 0.0))
	_vigente = true


func existe(id: String) -> bool:
	## true si el id corresponde a una región.
	return pesos.has(id)


func aprobacion_de(estado: EstadoSimulacion, id: String) -> float:
	## Aprobación vigente de una región (0 si no existe), leída del arreglo de trabajo: no vuelca ni invalida el diccionario del estado.
	if not _vigente or estado.get_instance_id() != _e_id:
		_enlazar(estado)
	var i := _ids.find(id)
	return _a[i] if i >= 0 else 0.0


func aprobaciones(estado: EstadoSimulacion) -> PackedFloat64Array:
	## Copia de la aprobación de todas las regiones, en el orden del catálogo (una lectura para quien recorre las 16).
	if not _vigente or estado.get_instance_id() != _e_id:
		_enlazar(estado)
	return _a.duplicate()


func aplicar_por_region(estado: EstadoSimulacion, deltas: PackedFloat64Array) -> void:
	## Suma a cada región su propio delta (en el orden del catálogo; sin derrame) en una sola pasada, con los pisos como aplicar_delta.
	var n := _ids.size()
	if n == 0 or deltas.size() != n:
		return
	refrescar_pisos()
	if not _vigente or estado.get_instance_id() != _e_id:
		_enlazar(estado)
	var abajo := false
	var s := 0.0
	for i in n:
		var v := clampf(_a[i] + deltas[i], 0.0, 100.0)
		if v < cota_pisos:
			abajo = true
		var p := _p[i]
		if v < p:
			piso_frenado += (p - v) * _w[i] if deltas[i] < 0.0 else 0.0
			v = p
		_a[i] = v
		s += v * _w[i]
	_bajo = abajo
	_sucio = true
	estado.indicadores["aprobacion"] = clampf(s, 0.0, 100.0)


func refrescar_pisos() -> void:
	## Recalcula los pisos regionales y el nacional desde el estado actual (se llama antes de cada operación que los usa: así dependen solo del estado).
	if not proveedor_pisos.is_valid():
		piso_nacional = 0.0
		_ult_pisos = {}
		return
	var d: Dictionary = proveedor_pisos.call()
	if not is_same(d, _ult_pisos):
		_tomar_pisos(d)


func _tomar_pisos(d: Dictionary) -> void:
	## Copia los pisos `d` a _p y recalcula el nacional (si el proveedor devolvió el mismo diccionario, ya están al día).
	_ult_pisos = d
	piso_nacional = 0.0
	for i in range(_ids.size()):
		_p[i] = float(d.get(_ids[i], 0.0))
		piso_nacional += _p[i] * _w[i]


func piso_de(id: String) -> float:
	## Piso vigente de una región (al día con el estado); 0 si no existe.
	refrescar_pisos()
	var i := _ids.find(id)
	return _p[i] if i >= 0 else 0.0


func inicializar(estado: EstadoSimulacion, aprobacion: float, bastion: String, bono_bastion: float, variacion: float = 0.0) -> void:
	## Fija la aprobación regional inicial (bastión y variación determinista por semilla) y recalcula la nacional.
	estado.aprobacion_regional.clear()
	refrescar_pisos()
	for r in catalogo:
		# Variación territorial determinista (semilla + id de región); ilustrativa, no representa encuestas reales.
		var h := Huella.fnv32("%d:%s" % [estado.semilla, r["id"]])  # estable entre versiones de Godot
		var u := float(h % 10001) / 10000.0 * 2.0 - 1.0
		var v := aprobacion + (bono_bastion if r["id"] == bastion else 0.0) + u * variacion
		estado.aprobacion_regional[r["id"]] = clampf(maxf(v, piso_de(String(r["id"]))), 0.0, 100.0)
	estado.aprobacion_base = estado.aprobacion_regional.duplicate()
	recalcular(estado)


func promedio(estado: EstadoSimulacion) -> float:
	## Aprobación nacional: promedio regional ponderado por población.
	if not _vigente or estado.get_instance_id() != _e_id:
		_enlazar(estado)
	var s: float = 0.0
	var a := _a
	var w := _w
	for i in range(a.size()):
		s += a[i] * w[i]
	return s


func mayor_potencial(estado: EstadoSimulacion, tope: float) -> String:
	## Región donde más rinde una jugada regional sin región elegida: la de mayor peso por aprobación que falta (población × (tope − aprobación)); desempata el primer id; "" si no hay regiones.
	if not _vigente or estado.get_instance_id() != _e_id:
		_enlazar(estado)
	var mejor := ""
	var v_mejor := -INF
	var a := _a
	for i in range(a.size()):
		var v := _w[i] * (tope - a[i])
		if v > v_mejor:
			v_mejor = v
			mejor = String(_ids[i])
	return mejor


func recalcular(estado: EstadoSimulacion) -> void:
	## Pone la aprobación nacional igual al promedio regional.
	if not pesos.is_empty():
		estado.indicadores["aprobacion"] = clampf(promedio(estado), 0.0, 100.0)


func aplicar_delta(estado: EstadoSimulacion, delta: float, region: String, derrame: float) -> void:
	## Si hay región objetivo, recibe el delta completo y el resto un derrame; si no, todas por igual. Actualiza y promedia en una sola pasada.
	## Es lo más llamado de la simulación (cada cambio de aprobación): la región objetivo se busca una vez y el recorrido usa arrays paralelos.
	## Los pisos solo pueden frenar a una región que quede bajo cota_pisos: si ninguna queda bajo ella no se consultan; si alguna queda, se
	## consultan después y se aplican en una segunda pasada (mismo resultado que con los pisos de antemano, que es lo que se hace si la vez
	## anterior alguna quedó bajo la cota o si no hay cota).
	var antes := _bajo or cota_pisos == INF
	if antes:
		refrescar_pisos()  # una sola consulta al proveedor (si devuelve el mismo diccionario, los pisos ya están en _p, §EX)
	var n := _ids.size()
	if n == 0:
		return
	if not _vigente or estado.get_instance_id() != _e_id:
		_enlazar(estado)
	if not _nat_visto:
		_ver_nativo()
	if _nat != null:  # = el recorrido de abajo, en C++ (NucleoRegiones, docs/NATIVO.md): mismo resultado
		_a = _nat.delta(_a, _w, _p, delta, -2 if region == "" else _ids.find(region), derrame, cota_pisos, antes, piso_frenado)
		var sn := _a[n]
		_bajo = _a[n + 1] != 0.0
		piso_frenado = _a[n + 2]
		_a.resize(n)
		if _bajo and not antes:  # segunda pasada con los pisos al día, como abajo
			refrescar_pisos()
			_a = _nat.pisos(_a, _w, _p, delta < 0.0, piso_frenado)
			sn = _a[n]
			piso_frenado = _a[n + 1]
			_a.resize(n)
		_sucio = true
		estado.indicadores["aprobacion"] = clampf(sn, 0.0, 100.0)
		return
	var t := cota_pisos
	var abajo := false
	var s := 0.0
	var baja := delta < 0.0
	if region == "":  # sin región objetivo (lo más común): el mismo delta para todas, sin comparar el índice en cada vuelta (§EX)
		for i in n:
			var v := clampf(_a[i] + delta, 0.0, 100.0)
			if v < t:
				abajo = true
				if antes:
					var p := _p[i]
					if v < p:  # el piso ideológico frena la caída (y sube a quien ya estaba debajo)
						piso_frenado += (p - v) * _w[i] if baja else 0.0
						v = p
			_a[i] = v
			s += v * _w[i]
	else:
		var ir := _ids.find(region)
		var d_otras := delta * derrame
		for i in n:
			var v := clampf(_a[i] + (delta if i == ir else d_otras), 0.0, 100.0)
			if v < t:
				abajo = true
				if antes:
					var p := _p[i]
					if v < p:
						piso_frenado += (p - v) * _w[i] if baja else 0.0
						v = p
			_a[i] = v
			s += v * _w[i]
	_bajo = abajo
	if abajo and not antes:  # alguna región quedó bajo la cota: pisos al día y segunda pasada (el promedio se vuelve a sumar en el mismo orden)
		refrescar_pisos()
		s = 0.0
		for i in n:
			var v := _a[i]
			var p := _p[i]
			if v < p:
				piso_frenado += (p - v) * _w[i] if baja else 0.0
				v = p
				_a[i] = v
			s += v * _w[i]
	_sucio = true
	estado.indicadores["aprobacion"] = clampf(s, 0.0, 100.0)


func revertir(estado: EstadoSimulacion, ancla: float, tasa: float, persistencia: float = 0.0) -> void:
	## Acerca cada región hacia un ancla (conservando su carácter) y recalcula la nacional.
	## Los pisos se consultan como en aplicar_delta: solo si alguna región queda bajo cota_pisos (o de antemano si la vez anterior quedó alguna o no hay cota).
	var antes := _bajo or cota_pisos == INF
	if antes:
		refrescar_pisos()
	if not _vigente or estado.get_instance_id() != _e_id:
		_enlazar(estado)
	var base: Dictionary = estado.aprobacion_base
	var bh := base.hash()
	if bh != _rb_h or not is_same(base, _rb_de) or persistencia != _rb_pers:  # la base solo cambia al empezar cada campaña: su media y el sesgo de cada región se calculan una vez (caché por contenido)
		_rb_h = bh
		_rb_de = base
		_rb_pers = persistencia
		var media_base := 0.0
		for i in range(_ids.size()):
			media_base += float(base.get(_ids[i], 0.0)) * _w[i]
		_rb_s = PackedFloat64Array()
		for i in range(_ids.size()):
			_rb_s.append((float(base.get(_ids[i], media_base)) - media_base) * persistencia)  # cada región conserva su carácter
	var sg := _rb_s
	var n := _a.size()
	if not _nat_visto:
		_ver_nativo()
	if _nat != null and sg.size() == n and _w.size() == n and _p.size() == n:  # = el recorrido de abajo, en C++ (NucleoRegiones)
		var r: PackedFloat64Array = _nat.revertir(_a, _w, _p, sg, ancla, tasa, cota_pisos, antes, piso_frenado)
		var sn := r[n]
		_bajo = r[n + 1] != 0.0
		piso_frenado = r[n + 2]
		r.resize(n)
		if _bajo and not antes:
			refrescar_pisos()
			r = _nat.pisos_revertir(r, _a, _w, _p, piso_frenado)
			sn = r[n]
			piso_frenado = r[n + 1]
			r.resize(n)
		_a = r
		_sucio = true
		if not pesos.is_empty():
			estado.indicadores["aprobacion"] = clampf(sn, 0.0, 100.0)
		return
	var nv := PackedFloat64Array()  # valores nuevos aparte: la segunda pasada necesita los de antes
	nv.resize(n)
	var t := cota_pisos
	var abajo := false
	var s := 0.0  # = promedio(estado) tras el recorrido, sumado en el mismo orden (§EX)
	for i in n:
		var a := _a[i]
		var nuevo := clampf(a + (ancla + sg[i] - a) * tasa, 0.0, 100.0)
		if nuevo < t:
			abajo = true
			if antes:
				var p := _p[i]
				if nuevo < p:
					piso_frenado += (p - nuevo) * _w[i] if nuevo < a else 0.0
					nuevo = p
		nv[i] = nuevo
		s += nuevo * _w[i]
	_bajo = abajo
	if abajo and not antes:  # pisos al día y segunda pasada, como en aplicar_delta
		refrescar_pisos()
		s = 0.0
		for i in n:
			var nuevo := nv[i]
			var p := _p[i]
			if nuevo < p:
				piso_frenado += (p - nuevo) * _w[i] if nuevo < _a[i] else 0.0
				nuevo = p
				nv[i] = nuevo
			s += nuevo * _w[i]
	_a = nv
	_sucio = true
	if not pesos.is_empty():
		estado.indicadores["aprobacion"] = clampf(s, 0.0, 100.0)


var _nat: Object = null  # NucleoRegiones (C++, docs/NATIVO.md) o null: ruta GDScript (se decide una vez por objeto)
var _nat_visto := false


func _ver_nativo() -> void:
	_nat_visto = true
	_nat = Nativo.crear("NucleoRegiones")


var _rb_h := 0  # caché de revertir: hash y diccionario de la aprobación base, y persistencia, con que se calculó el sesgo de cada región
var _rb_de: Dictionary = {}
var _rb_pers := NAN
var _rb_s := PackedFloat64Array()


func revertir_a_base(estado: EstadoSimulacion, tasa: float) -> void:
	## Acerca cada región a su aprobación base según la tasa dada.
	refrescar_pisos()
	if not _vigente or estado.get_instance_id() != _e_id:
		_enlazar(estado)
	var base: Dictionary = estado.aprobacion_base
	for i in range(_ids.size()):  # mismo orden que pesos.keys()
		var a := _a[i]
		var b := float(base.get(_ids[i], a))
		_a[i] = clampf(maxf(a + (b - a) * tasa, _p[i]), 0.0, 100.0)
	_sucio = true
	recalcular(estado)
