class_name DesafioSemanal
extends RefCounted
## Desafío de la semana (idea 8 del dueño, 15-dic-2026): la semilla y las condiciones de partida salen de la semana ISO de la
## fecha (UTC), iguales para todos los jugadores. Funciones puras sobre los datos; la única que toca el motor es `aplicar_choque`,
## que Partida.crear llama con lo que quedó escrito en el partido (así el guardado se reproduce sin leer leyes.json › desafio_semanal).
## Cifras en data/leyes.json › desafio_semanal.

const PREFIJO_SEMILLA := "desafio:"
const MESES := ["enero", "febrero", "marzo", "abril", "mayo", "junio", "julio", "agosto", "septiembre", "octubre", "noviembre", "diciembre"]


static func dias_civiles(y: int, m: int, d: int) -> int:
	## Días desde el 1-ene-1970 de una fecha del calendario gregoriano (algoritmo de H. Hinnant; vale para años negativos).
	var yy := y - (1 if m <= 2 else 0)
	var era := (yy if yy >= 0 else yy - 399) / 400
	var yoe := yy - era * 400
	var doy := (153 * (m + (-3 if m > 2 else 9)) + 2) / 5 + d - 1
	var doe := yoe * 365 + yoe / 4 - yoe / 100 + doy
	return era * 146097 + doe - 719468


static func fecha_civil(dias: int) -> Vector3i:
	## Inversa de `dias_civiles`: (año, mes, día) del día número `dias` desde el 1-ene-1970.
	var z := dias + 719468
	var era := (z if z >= 0 else z - 146096) / 146097
	var doe := z - era * 146097
	var yoe := (doe - doe / 1460 + doe / 36524 - doe / 146096) / 365
	var doy := doe - (365 * yoe + yoe / 4 - yoe / 100)
	var mp := (5 * doy + 2) / 153
	var d := doy - (153 * mp + 2) / 5 + 1
	var m := mp + (3 if mp < 10 else -9)
	return Vector3i(yoe + era * 400 + (1 if m <= 2 else 0), m, d)


static func semana_iso(y: int, m: int, d: int) -> Dictionary:
	## Semana ISO 8601 de una fecha: {anio, semana, clave «2026-W51», lunes y domingo «AAAA-MM-DD»}. La semana es de lunes a
	## domingo y pertenece al año de su jueves (el 1-ene-2027, viernes, es la semana 53 de 2026).
	var n := dias_civiles(y, m, d)
	var dow := posmod(n + 3, 7)  # 0 = lunes (el 1-ene-1970 fue jueves)
	var jueves := fecha_civil(n - dow + 3)
	var semana := (n - dow + 3 - dias_civiles(jueves.x, 1, 1)) / 7 + 1
	var lunes := fecha_civil(n - dow)
	var domingo := fecha_civil(n - dow + 6)
	return {"anio": jueves.x, "semana": semana, "clave": "%d-W%02d" % [jueves.x, semana],
		"lunes": "%04d-%02d-%02d" % [lunes.x, lunes.y, lunes.z], "domingo": "%04d-%02d-%02d" % [domingo.x, domingo.y, domingo.z]}


static func semana_de_hoy() -> Dictionary:
	## Semana ISO de la fecha UTC del sistema: la misma en todo el mundo durante la semana (el cambio es el lunes a las 00:00 UTC).
	var f := Time.get_date_dict_from_system(true)
	return semana_iso(int(f["year"]), int(f["month"]), int(f["day"]))


static func fnv32(s: String) -> int:
	## FNV-1a de 32 bits sobre los bytes UTF-8: igual en todas las plataformas y versiones (no depende de String.hash()).
	var h := 2166136261
	for b in s.to_utf8_buffer():
		h = ((h ^ b) * 16777619) & 0xFFFFFFFF
	return h


static func semilla(clave: String) -> int:
	## Semilla de la partida del desafío de la semana `clave` (en el rango de las semillas normales: menos de 2.000.000.000).
	return fnv32(PREFIJO_SEMILLA + clave) % 2000000000


static func _elegir(clave: String, campo: String, n: int) -> int:
	return fnv32("%s:%s" % [clave, campo]) % maxi(1, n)


static func condiciones(clave: String, leyes: Dictionary, regiones: Array, ideologia: Dictionary) -> Dictionary:
	## Condiciones de partida de la semana `clave`, iguales para todos: modificador, dificultad, región bastión, habilidad,
	## respuestas del test (índice de alternativa por pregunta), nombre del partido y semilla.
	var cfg: Dictionary = leyes["desafio_semanal"]
	var mods: Array = cfg["modificadores"]
	var difs: Array = cfg["dificultades"]
	var habs: Array = (leyes["habilidades"]["opciones"] as Dictionary).keys()
	habs.sort()  # el orden de un diccionario JSON es el del archivo; ordenado no cambia si alguien reordena la sección
	var nombres: Array = cfg["nombres_partido"]
	var resp: Array[int] = []
	for i in range((ideologia["preguntas"] as Array).size()):
		resp.append(_elegir(clave, "p%d" % i, (ideologia["preguntas"][i]["opciones"] as Array).size()))
	var nom: Array = nombres[_elegir(clave, "nombre", nombres.size())]
	return {"clave": clave, "semilla": semilla(clave), "modificador": mods[_elegir(clave, "modificador", mods.size())],
		"dificultad": String(difs[_elegir(clave, "dificultad", difs.size())]), "region": String(regiones[_elegir(clave, "region", regiones.size())]["id"]),
		"habilidad": String(habs[_elegir(clave, "habilidad", habs.size())]), "respuestas": resp, "nombre": String(nom[0]), "sigla": String(nom[1]),
		"duracion": String(cfg.get("duracion", "")), "afiliacion": String(cfg.get("afiliacion", "propio"))}


static func partido(cond: Dictionary, datos: Dictionary) -> Dictionary:
	## Partido inicial del desafío: el de un partido propio con las condiciones de la semana y el modificador ya aplicado a los
	## indicadores. Lleva «desafio» {semana, modificador, economia} para el ranking y para el empuje económico al crear la partida.
	var leyes: Dictionary = datos["leyes"]
	var resp: Array[Dictionary] = []
	for i in range((cond["respuestas"] as Array).size()):
		resp.append(datos["ideologia"]["preguntas"][i]["opciones"][int(cond["respuestas"][i])])
	var p := GeneradorPartido.construir_partido_afiliado(String(cond["afiliacion"]), {}, String(cond["nombre"]), String(cond["sigla"]), String(cond["region"]), resp, datos["ideologia"], leyes["afiliacion"])
	var colores: Array = leyes["habilidades"]["colores"]
	GeneradorPartido.aplicar_habilidad(p, String(cond["habilidad"]), String(colores[_elegir(String(cond["clave"]), "color", colores.size())]), leyes["habilidades"])
	p["dificultad"] = String(cond["dificultad"])
	if String(cond["duracion"]) == "corta":
		p["duracion"] = "corta"
	var mod: Dictionary = cond["modificador"]
	var ind: Dictionary = p["indicadores_iniciales"]
	for k in (mod.get("indicadores", {}) as Dictionary):
		if ind.has(k):
			ind[k] = clampf(float(ind[k]) + float(mod["indicadores"][k]), 0.0, 100.0)
	var meta := {"semana": String(cond["clave"]), "modificador": String(mod["id"])}
	if not (mod.get("economia", {}) as Dictionary).is_empty():
		meta["economia"] = (mod["economia"] as Dictionary).duplicate()
	p["desafio"] = meta
	return p


static func aplicar_choque(motor: MotorTurno, partido_ini: Dictionary) -> void:
	## Empuje único a la economía de una partida de desafío (p. ej. «Cobre a la baja»), leído del partido guardado: sin desafío,
	## o sin «economia», no hace nada (las partidas normales y las pruebas de oro no cambian). Ids desconocidos se ignoran.
	var d: Variant = partido_ini.get("desafio")
	if d is Dictionary:
		empujar(motor, (d as Dictionary).get("economia"))


static func empujar(motor: MotorTurno, eco: Variant) -> void:
	## Suma a la economía los deltas {id: número} (desafío de la semana y modo historia) y deja el primer punto de la serie con el
	## empuje. Sin diccionario, vacío o con ids desconocidos o números no finitos, no hace nada con ellos.
	if not (eco is Dictionary):
		return
	var deltas := {}
	for id in eco:
		var v: Variant = eco[id]
		if ((v is float) or (v is int)) and is_finite(float(v)) and motor.economia.tiene(String(id)):
			deltas[String(id)] = float(v)
	if deltas.is_empty():
		return
	motor.economia.ajustar(deltas)
	var serie: Array = motor.estado.economia.get("serie", [])
	if not serie.is_empty():  # el primer punto de la serie (semana 0) ya muestra la economía con el empuje
		serie[0]["valores"] = (motor.estado.economia["valores"] as Dictionary).duplicate()


static func modificador(leyes: Dictionary, id: String) -> Dictionary:
	## Modificador `id` de leyes.json › desafio_semanal (para mostrar su nombre); {} si no existe.
	for m in leyes.get("desafio_semanal", {}).get("modificadores", []):
		if String(m["id"]) == id:
			return m
	return {}


static func verificador(clave: String, puntaje: int, huella: String) -> String:
	## Código corto (8 cifras hexadecimales) que une semana, puntaje y huella de la partida: un resultado copiado a mano con un
	## puntaje cambiado ya no calza con su código.
	return "%08X" % fnv32("%s|%d|%s" % [clave, puntaje, huella])


static func texto_rango(info: Dictionary) -> String:
	## «del 14 al 20 de diciembre de 2026» (o «del 28 de diciembre de 2026 al 3 de enero de 2027») para una semana de `semana_iso`.
	var a := String(info["lunes"]).split("-")
	var b := String(info["domingo"]).split("-")
	var ma := String(MESES[int(a[1]) - 1])
	var mb := String(MESES[int(b[1]) - 1])
	if a[0] != b[0]:
		return "del %d de %s de %s al %d de %s de %s" % [int(a[2]), ma, a[0], int(b[2]), mb, b[0]]
	if a[1] != b[1]:
		return "del %d de %s al %d de %s de %s" % [int(a[2]), ma, int(b[2]), mb, b[0]]
	return "del %d al %d de %s de %s" % [int(a[2]), int(b[2]), mb, b[0]]
