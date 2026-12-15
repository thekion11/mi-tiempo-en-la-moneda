class_name IndicesCartas
extends RefCounted
## Índices de solo lectura derivados del catálogo de cartas (que no cambia durante una partida): por id, cartas reales y diseñadas, y cartas ligadas
## a una condición de disponibilidad. Se construyen una vez al cargar los datos (Datos.cargar_todo) y se comparten entre partidas y reproducciones:
## armarlos en cada partida costaba ~15 ms de los ~100 ms que debe tardar cargar un guardado.

const TIPOS_REALES := ["proyecto_publico", "proyecto_de_ley", "reforma_constitucional", "propuesta_constitucional"]

var n: int = 0
var por_id: Dictionary = {}
var es_real: Dictionary = {}  # id -> bool
var reales: Array[Dictionary] = []
var no_reales: Array[Dictionary] = []
var r_ids := PackedStringArray()  # cartas reales en arrays paralelos: id, categoría (índice en r_cats) y si tienen condiciones de disponibilidad
var r_cat := PackedInt32Array()
var r_cond := PackedByteArray()
var r_cats: Array[String] = []
var disp: Dictionary = {}  # clave de disponibilidad -> valor normalizado -> cartas, en el orden del catálogo
var cats: Array[String] = []  # todas las categorías del catálogo, en orden de aparición
var info: Dictionary = {}  # id -> índice de su categoría en `cats` * 2 + 1 si tiene condiciones de disponibilidad (para revisar mazos sin llamar a disponible por carta)
var nr_ids := PackedStringArray()  # cartas diseñadas (no_reales) en arrays paralelos: id y su `info`
var nr_info := PackedInt32Array()
var nr_d := PackedInt32Array()  # posición de cada carta diseñada en los arreglos d_* (-1 si otra carta del catálogo repite su id)
var por_propuesta: Dictionary = {}  # propuesta del Comité -> ids de las cartas que la abren, en el orden del catálogo (§EX)
var d_ix: Dictionary = {}  # id -> posición en los arreglos d_*: la disponibilidad fija de cada carta, leída una vez (DisponibilidadMazo)
var d_cartas: Array[Dictionary] = []  # la carta de esa posición (solo se usa el precálculo si es la misma carta)
var d_k := PackedInt32Array()  # su clase: posición en k_* (misma categoría y mismos años de disponibilidad)
var k_cat := PackedInt32Array()  # por clase: índice de la categoría en `cats`
var k_desde := PackedInt32Array()  # por clase: disponibilidad.anio_desde (o el mínimo entero si no tiene)
var k_hasta := PackedInt32Array()  # por clase: disponibilidad.anio_hasta (o el máximo entero si no tiene)
var _k_de: Dictionary = {}  # "categoría|desde|hasta" -> clase (solo al construir)
var d_rara := PackedInt32Array()  # -1, o posición en d_marca/d_ev/d_fmin/d_meta si pide evento, fiscal mínimo o meta
var d_marca := PackedByteArray()  # 1 evento, 2 fiscal_min, 4 meta
var d_ev := PackedStringArray()
var d_fmin := PackedFloat64Array()
var d_meta := PackedStringArray()
var ids_disp: Dictionary = {}  # caché de MotorMazo.ids_con_disponibilidad: clave -> valor -> [ids, ids sin las cartas reales]
var fichas: Dictionary = {}  # id -> ficha compilada de la carta (FichasCartas): se comparte entre partidas como el resto de los índices


static func clave(v: Variant) -> String:
	## Normaliza un valor de disponibilidad (los enteros float como 3.0 se vuelven «3») para usarlo como clave de índice.
	return str(int(v)) if (v is float or v is int) and float(v) == floorf(float(v)) else str(v)


static func tipo_real(c: Dictionary) -> bool:
	## true si la carta corresponde a un proyecto, ley o reforma real (por el tipo en su meta).
	var meta: Variant = c.get("meta", null)
	return meta != null and TIPOS_REALES.has(meta.get("tipo", ""))


static func construir(cartas: Array) -> IndicesCartas:
	## Construye los índices de solo lectura del catálogo de cartas (por id, reales, diseñadas y por condición de disponibilidad).
	var x := IndicesCartas.new()
	x.n = cartas.size()
	for c in cartas:
		var id: String = c["id"]
		x.por_id[id] = c
		var real := tipo_real(c)
		x.es_real[id] = real
		var ca := String(c["categoria"])
		if not x.cats.has(ca):
			x.cats.append(ca)
		var inf := x.cats.find(ca) * 2 + (1 if c.get("disponibilidad", null) != null else 0)
		x.info[id] = inf
		if real:
			x.reales.append(c)
			x.r_ids.append(id)
			var cat := String(c["categoria"])
			if not x.r_cats.has(cat):
				x.r_cats.append(cat)
			x.r_cat.append(x.r_cats.find(cat))
			x.r_cond.append(1 if c.get("disponibilidad", null) != null else 0)
		else:
			x.no_reales.append(c)
			x.nr_ids.append(id)
			x.nr_info.append(inf)
		x._precalcular_disp(c, id, x.cats.find(ca))
		var pr: Variant = c.get("abre_propuesta_comite", null)
		if pr != null:
			if not x.por_propuesta.has(pr):
				x.por_propuesta[pr] = []
			x.por_propuesta[pr].append(id)
		var d: Variant = c.get("disponibilidad", null)
		if d == null:
			continue
		for k in d.keys():
			if d[k] == null:
				continue
			if not x.disp.has(k):
				x.disp[k] = {}
			var vk := clave(d[k])
			if not x.disp[k].has(vk):
				x.disp[k][vk] = []
			x.disp[k][vk].append(c)
	for c in x.no_reales:
		var v: int = x.d_ix[String(c["id"])]
		x.nr_d.append(v if is_same(x.d_cartas[v], c) else -1)
	x._k_de = {}
	return x


func _precalcular_disp(c: Dictionary, id: String, icat: int) -> void:
	## Arreglos d_* y k_*: lo que MotorGabinete.disponible lee de la carta (categoría, años, evento, fiscal y meta), convertido como allí.
	var d: Variant = c.get("disponibilidad", null)
	var dd: Dictionary = d if d != null else {}
	d_ix[id] = d_k.size()
	d_cartas.append(c)
	var desde: Variant = dd.get("anio_desde", null)
	var hasta: Variant = dd.get("anio_hasta", null)
	var de := int(desde) if desde != null else -2147483648
	var ha := int(hasta) if hasta != null else 2147483647
	var kk := "%d|%d|%d" % [icat, de, ha]
	if not _k_de.has(kk):
		_k_de[kk] = k_cat.size()
		k_cat.append(icat)
		k_desde.append(de)
		k_hasta.append(ha)
	d_k.append(int(_k_de[kk]))
	var ev: Variant = dd.get("evento", null)
	var fmin: Variant = dd.get("fiscal_min", null)
	var meta: Variant = dd.get("meta", null)
	if ev == null and fmin == null and meta == null:
		d_rara.append(-1)
		return
	d_rara.append(d_marca.size())
	d_marca.append((1 if ev != null else 0) | (2 if fmin != null else 0) | (4 if meta != null else 0))
	d_ev.append(String(ev) if ev != null else "")
	d_fmin.append(float(fmin) if fmin != null else 0.0)
	d_meta.append(String(meta) if meta != null else "")


func ids_con(clave_disp: String, valor: Variant, solo_no_reales: bool) -> Array[String]:
	## = MotorMazo.ids_con_disponibilidad: ids de las cartas ligadas a esa condición (sin las reales si `solo_no_reales`), en el orden
	## del catálogo. Se arma una vez por condición: los índices no cambian y se comparten entre partidas.
	var vk := clave(valor)
	var por_v: Dictionary = ids_disp.get(clave_disp, _NADA_D)
	var hecho: Variant = por_v.get(vk)  # [ids, ids sin las reales]
	if hecho == null:
		var todos: Array[String] = []
		var nr: Array[String] = []
		for c in disp.get(clave_disp, _NADA_D).get(vk, []):
			todos.append(String(c["id"]))
			if not (bool(es_real[String(c["id"])]) if es_real.has(String(c["id"])) else tipo_real(c)):  # = MotorCartas.es_real
				nr.append(String(c["id"]))
		if not ids_disp.has(clave_disp):
			ids_disp[clave_disp] = {}
		hecho = [todos, nr]
		ids_disp[clave_disp][vk] = hecho
	return (hecho[1] if solo_no_reales else hecho[0]).duplicate()


const _NADA_D := {}


func que_abren(prop_id: String, catalogo: Array) -> Array[String]:
	## Ids de las cartas que abren la propuesta del Comité, en el orden del catálogo. Usa el índice si el catálogo es el indexado
	## (una prueba puede agregar cartas sueltas: entonces se recorre el catálogo como antes).
	var res: Array[String] = []
	if n == catalogo.size():
		res.assign(por_propuesta.get(prop_id, []))
		return res
	for c in catalogo:
		if c.get("abre_propuesta_comite", null) == prop_id:
			res.append(String(c["id"]))
	return res
