class_name SaboresReales
extends RefCounted
## §R10 (evaluación del 22-dic-2026, «Cartas de proyectos reales: 50/100»): sabor de una línea o dos para las 1.685 cartas de
## data/cartas_reales.json, que no se regenera (D18). Se arma con la ficha de la propia carta: tema del título oficial del
## boletín (o su categoría) y su estado real (urgencia, trámite, año de ingreso, mensaje o moción); en las obras, su sector y
## su modo o etapa. Textos en data/sabores_reales.json (tools/generar_sabores_reales.py), fuera de la huella: solo presentación.

const RUTA := "res://data/sabores_reales.json"
const INICIO_MANDATO := "2026-03-11"  # un mensaje anterior lo firmó otro gobierno (CLAUDE.md §2: mandato desde el 11-mar-2026)
const ANIO_ANTIGUA := 2022  # en primer trámite y sin urgencia desde este año o antes: «espera desde {anio}»

static var _datos: Dictionary = {}


static func datos() -> Dictionary:
	if _datos.is_empty():
		var d: Variant = Datos.leer_json(RUTA) if FileAccess.file_exists(RUTA) else null
		_datos = d if d is Dictionary else {"vacio": true}
	return _datos


static func de(carta: Dictionary) -> String:
	## Sabor que muestra la ficha ampliada: el propio de la carta (curadas) o, en una carta de proyecto real, el de su familia
	## y su estado, ya traducido. "" si no hay.
	if String(carta.get("sabor", "")) != "":
		return String(carta["sabor"])
	if not String(carta.get("id", "")).begins_with("real_"):
		return ""
	var m: Variant = carta.get("meta", {})
	if not m is Dictionary or datos().has("vacio"):
		return ""
	var meta: Dictionary = m
	var id := String(carta["id"])
	var partes: Array[String] = []
	if String(meta.get("tipo", "")) == "proyecto_publico":
		partes.append(_elegir((datos()["sectores"] as Dictionary).get(String(meta.get("sector", "")), []), id))
		partes.append(_obra_estado(meta, id))
	else:
		partes.append(_elegir(_lineas_ley(carta, meta), id))
		partes.append(_ley_estado(meta, id))
	return " ".join(partes.filter(func(t: String) -> bool: return t != "")).strip_edges()


static func _elegir(lineas: Array, id: String) -> String:
	## Una línea fija por carta (hash del id): la misma carta dice siempre lo mismo.
	if lineas.is_empty():
		return ""
	return Idioma.t(String(lineas[posmod(Huella.fnv32(id), lineas.size())]))


static func _lineas_ley(carta: Dictionary, meta: Dictionary) -> Array:
	var tipos: Dictionary = datos()["tipos"]
	var tipo := String(meta.get("tipo", ""))
	if tipos.has(tipo):
		return tipos[tipo]
	var titulo := String(meta.get("titulo_completo", carta.get("titulo", ""))).to_lower()
	for t: Dictionary in datos()["temas"]:
		for p: String in t["palabras"]:
			if titulo.contains(p):
				return t["lineas"]
	return (datos()["categorias"] as Dictionary).get(String(carta.get("categoria", "")), [])


static func _ley_estado(meta: Dictionary, id: String) -> String:
	var est: Dictionary = datos()["estado"]
	var urg := String(meta.get("urgencia", ""))
	var etapa := String(meta.get("etapa", ""))
	var ingreso := String(meta.get("fecha_ingreso", ""))
	var clave := ""
	if urg == "Discusión inmediata":
		clave = "urgencia_inmediata"
	elif urg == "Suma":
		clave = "urgencia_suma"
	elif etapa.contains("Tribunal Constitucional"):
		clave = "tribunal"
	elif etapa.contains("Comisión Mixta"):
		clave = "mixta"
	elif etapa.begins_with("Segundo trámite"):
		clave = "segundo"
	elif etapa.begins_with("Primer trámite") and urg == "Sin urgencia" and ingreso.left(4).is_valid_int() and int(ingreso.left(4)) <= ANIO_ANTIGUA:
		return _elegir(est["antigua"], id + ":estado").format({"anio": ingreso.left(4)})
	elif String(meta.get("iniciativa", "")) == "mensaje" and ingreso != "" and ingreso < INICIO_MANDATO:
		clave = "mensaje"
	elif String(meta.get("iniciativa", "")) == "mocion":
		clave = "mocion"
	return _elegir(est.get(clave, []), id + ":estado") if clave != "" else ""


static func _obra_estado(meta: Dictionary, id: String) -> String:
	var modo := String(meta.get("modo", ""))
	var modos: Dictionary = datos()["modos"]
	if modos.has(modo):
		return _elegir(modos[modo], id + ":modo")
	var etapa := String((datos()["etapas"] as Dictionary).get(String(meta.get("estado_real", "")), ""))
	return Idioma.t(etapa) if etapa != "" else ""
