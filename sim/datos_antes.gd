class_name DatosAntes
extends RefCounted
## Los datos con que sigue una partida empezada antes de una versión que sumó contenido (ReglasGuardado): si el sorteo de cada semana viera los
## eventos nuevos, el historial se rehacería distinto y el jugador perdería decisiones. data/antes/N.json guarda solo lo que cambió después
## de la versión N (lo escribe tools/generar_antes.gd comparando con los datos de esa versión) y aquí se deshace, sobre copias. Un parche es
## un diccionario: `quita` (claves o ids que antes no estaban), `pone` ({clave o id: valor de entonces}), `entra` ({clave o id: parche}) y,
## para una lista de objetos con id cuyo orden cambió, `orden`.

const RUTA := "res://data/antes/%d.json"
## Lo que no decide nada en la simulación y se ve como hoy: textos (el inglés de los viejos ya no existe) y claves que solo lee una pantalla.
const TEXTOS: Array[String] = ["titulo", "texto", "nombre", "descripcion", "sabor", "corto", "detalle", "frase", "fuente", "dato_real", "dato_fuente", "dato_desde", "fuentes", "fuente_fecha",
	"anios_bueno", "anios_max", "referencias"]

static var _cache: Array = []  # [datos de hoy, versión, datos de entonces]


static func para(datos: Dictionary, partido: Dictionary) -> Dictionary:
	## Los datos de la partida: los mismos si es de hoy; si trae la marca de una versión anterior, con los cambios de después deshechos.
	var marca: Variant = partido.get(ReglasGuardado.MARCA)
	var v := maxi(int(marca), 1) if marca is int or marca is float else ValidarGuardado.VERSION  # una marca sin sentido la descarta ValidarGuardado
	if v >= ValidarGuardado.VERSION:
		return datos
	if not _cache.is_empty() and is_same(_cache[0], datos) and int(_cache[1]) == v:
		return _cache[2]
	var d := datos
	for n in range(ValidarGuardado.VERSION - 1, v - 1, -1):  # del cambio más nuevo al más antiguo
		if FileAccess.file_exists(RUTA % n):
			var p: Variant = Datos.leer_json(RUTA % n)
			if p is Dictionary:
				d = aplicar(d, p["parche"])
	if not is_same(d, datos) and not is_same(d.get("cartas"), datos.get("cartas")):
		d["indices_cartas"] = IndicesCartas.construir(d["cartas"])
	_cache = [datos, v, d]
	return d


static func aplicar(x: Variant, p: Dictionary) -> Variant:
	## `x` (diccionario o lista de objetos con id) con el parche aplicado: una copia que comparte lo que no cambia.
	var quita: Array = p.get("quita", [])
	var pone: Dictionary = p.get("pone", {})
	var entra: Dictionary = p.get("entra", {})
	if x is Dictionary:
		var r: Dictionary = (x as Dictionary).duplicate()
		for k in quita:
			r.erase(k)
		for k in entra:
			if r.has(k):
				r[k] = aplicar(r[k], entra[k])
		return r.merged(pone, true)
	if not (x is Array):
		return x
	var por_id := {}
	var orden: Array = []
	for o in x:
		var id := String(o["id"])
		if quita.has(id):
			continue
		por_id[id] = pone.get(id, aplicar(o, entra[id]) if entra.has(id) else o)
		orden.append(id)
	for id in pone:
		if not por_id.has(id):
			por_id[id] = pone[id]
			orden.append(id)
	if p.has("orden"):
		orden = p["orden"]
	return orden.map(func(id: String) -> Variant: return por_id[id])


static func diferencia(hoy: Variant, antes: Variant) -> Dictionary:
	## Parche que lleva de `hoy` a `antes` ({} si son iguales, sin contar notas ni textos). Lo usan tools/generar_antes.gd y su prueba.
	var p := {"quita": [], "pone": {}, "entra": {}}
	var a := _tabla(hoy)
	var b := _tabla(antes)
	for k in a:
		if not b.has(k) and not _texto(k):
			(p["quita"] as Array).append(k)
	for k in b:
		if _texto(k):
			continue
		if not a.has(k):
			p["pone"][k] = b[k]
		elif not igual(a[k], b[k]):
			if _se_entra(a[k], b[k]):
				var s := diferencia(a[k], b[k])
				if not s.is_empty():
					p["entra"][k] = s
			else:
				p["pone"][k] = b[k]
	if antes is Array:
		var queda: Array = a.keys().filter(func(k: String) -> bool: return b.has(k))
		queda.append_array(b.keys().filter(func(k: String) -> bool: return not a.has(k)))
		if queda != b.keys():
			p["orden"] = b.keys()
	for c in ["quita", "pone", "entra"]:
		if p[c].is_empty():
			p.erase(c)
	return p


static func igual(a: Variant, b: Variant) -> bool:
	## ¿Valen lo mismo? (5 y 5.0 son iguales: así vienen del JSON.)
	return JSON.stringify(a, "", true, true) == JSON.stringify(b, "", true, true)


static func _texto(k: String) -> bool:
	return k.begins_with("nota") or k.begins_with("_") or TEXTOS.has(k)


static func _con_id(x: Variant) -> bool:
	return x is Array and not (x as Array).is_empty() and (x as Array).all(func(o: Variant) -> bool: return o is Dictionary and o.has("id"))


static func _se_entra(a: Variant, b: Variant) -> bool:
	return (a is Dictionary and b is Dictionary) or (_con_id(a) and _con_id(b) and _tabla(a).size() == (a as Array).size() and _tabla(b).size() == (b as Array).size())


static func _tabla(x: Variant) -> Dictionary:
	if x is Dictionary:
		return x
	var t := {}
	for o in x:
		t[String(o["id"])] = o
	return t
