class_name RecorridoFicha
extends RefCounted
## Traduce la ficha de una línea (FichaLinea.de(motor, id), versión 1, acordada con Líneas libres) al registro que dibuja la
## inauguración (RecorridoObra3D.poner_linea): la misma entrada para líneas libres, del Comité y reales. Solo presentación.
## Campos que usa: nombre, color, modo, vehiculo, niveles [{desde, nivel}], trazado, estaciones [{pos, nombre, combina,
## baños}], material {coches, modelo, inventado}, fuera_del_mapa. Un campo ausente deja el valor de siempre.

const VERSION := 1
const ELEVADOS := ["viaducto", "puente"]  # niveles que van en alto, con pilares
const VEHICULOS := {"metro": "metro", "tren": "tren", "tranvia": "tranvia", "bus": "bus"}


static func linea(f: Dictionary) -> Dictionary:
	## {nombre, trazado, estaciones, nombres_estaciones, elevada, tipo, niveles, combina, color, coches, ya_suave, fuera_del_mapa}.
	if int(f.get("version", VERSION)) != VERSION:
		push_warning("RecorridoFicha: versión %s de la ficha, se esperaba %d" % [f.get("version"), VERSION])
	var res := {"nombre": String(f.get("nombre", "")), "trazado": f.get("trazado", []), "estaciones": [], "nombres_estaciones": [],
			"combina": [], "banos": [], "niveles": f.get("niveles", []), "ya_suave": true, "fuera_del_mapa": bool(f.get("fuera_del_mapa", false))}
	for e in f.get("estaciones", []):
		res["estaciones"].append(e["pos"])
		res["nombres_estaciones"].append(String(e.get("nombre", "")))
		res["combina"].append(e.get("combina", []))
		res["banos"].append(e.get("baños", -1))
	res["elevada"] = res["niveles"].any(func(n: Dictionary) -> bool: return String(n.get("nivel", "")) in ELEVADOS)
	res["tipo"] = VEHICULOS.get(String(f.get("vehiculo", "metro")), "metro")
	if f.has("color"):
		res["color"] = Color(String(f["color"]))
	var mat: Dictionary = f.get("material", {})
	if mat.has("coches"):
		res["coches"] = int(mat["coches"])
	return res


static func insignias(combina: Array, previas: Array) -> Array:
	## [{texto, color}] de las combinaciones abiertas de una estación de la ficha: el número de la línea de Metro, o el nombre de
	## la línea del jugador (sin «Línea») con su color.
	var res: Array = []
	for c in combina:
		if not bool(c.get("abierta", true)):
			continue
		var id := String(c.get("id", ""))
		var real: Dictionary = {}
		for l in UrbanoBase.datos().get("metro", []):
			if String(l["id"]) == id:
				real = l
		if not real.is_empty():
			res.append({"texto": id.substr(1), "color": Color(String(real["color"]))})
			continue
		var nombre := String(c.get("nombre", id))
		var color := Tema.GRIS_CLARO
		for pv in previas:
			if String(pv["linea"].get("nombre", "")) == nombre or String(pv["linea"].get("id", "")) == id:
				color = pv["color"]
		res.append({"texto": nombre.trim_prefix("Línea ").trim_prefix("Linea "), "color": color})
	return res


static func nivel_en(niveles: Array, k: int) -> String:
	## El nivel del punto k del trazado: el del último corte con desde <= k (superficie si no hay ninguno).
	var res := "superficie"
	for n in niveles:
		if int(n.get("desde", 0)) <= k:
			res = String(n.get("nivel", res))
	return res


static func elevado_en(niveles: Array, k: int) -> bool:
	return nivel_en(niveles, k) in ELEVADOS
