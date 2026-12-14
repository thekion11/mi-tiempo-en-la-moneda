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
var por_propuesta: Dictionary = {}  # propuesta del Comité -> ids de las cartas que la abren, en el orden del catálogo (§EX)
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
	return x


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
