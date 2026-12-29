class_name DesafioSemanal
extends RefCounted
## Desafío de la semana (idea 8 del dueño, 15-dic-2026; v2 del 24-dic-2026, docs/DECISIONES.md › «Desafío de la semana v2»): la
## semilla y las condiciones de partida salen de la semana ISO de la fecha en hora de Chile, iguales para todos los jugadores: partido,
## escenario de partida (rota por semana), crisis central programada y reglas fijas. Funciones puras sobre los datos; las únicas que tocan
## el motor son `aplicar_choque` (desde Partida.crear) y `al_asumir` (desde InicioEscenario), con lo que quedó escrito en el partido (así el guardado se reproduce sin leer
## leyes.json › desafio_semanal; la crisis programada la abre SalaCrisis con `crisis_programada`). Cifras en data/leyes.json › desafio_semanal.

const PREFIJO_SEMILLA := "desafio:"
const RUTA_ESCENARIOS := "res://data/escenarios/%s.json"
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


static func _domingo_desde(y: int, mes: int, dia_min: int) -> int:
	## Día (desde 1970) del primer domingo en o después del día `dia_min` de `mes` (regla «Sun>=2» de tzdata).
	var n := dias_civiles(y, mes, dia_min)
	return n + posmod(6 - posmod(n + 3, 7), 7)


static func desfase_chile(unix: int, hora: Dictionary) -> int:
	## Desfase en segundos de la hora de Chile continental en el instante `unix` (UTC): verano o invierno según leyes.json ›
	## desafio_semanal › hora_chile ([mes, día mínimo del domingo, hora UTC] de cada cambio).
	var y := fecha_civil(floori(float(unix) / 86400.0)).x
	var iv: Array = hora["inicio_verano"]
	var fv: Array = hora["fin_verano"]
	var desde := _domingo_desde(y, int(iv[0]), int(iv[1])) * 86400 + int(iv[2]) * 3600
	var hasta := _domingo_desde(y, int(fv[0]), int(fv[1])) * 86400 + int(fv[2]) * 3600
	var verano := unix < hasta or unix >= desde
	return int(hora["verano" if verano else "invierno"]) * 3600


static func semana_de_unix(unix: int, hora: Dictionary) -> Dictionary:
	## Semana ISO de la fecha civil en Chile en el instante `unix`: cambia el lunes a las 00:00 de Chile.
	var f := fecha_civil(floori(float(unix + desfase_chile(unix, hora)) / 86400.0))
	return semana_iso(f.x, f.y, f.z)


static func semana_de_hoy(hora: Dictionary = {}) -> Dictionary:
	## Semana del desafío de hoy: la de la fecha en Chile (con `hora` de leyes.json) o, sin ella, la de la fecha UTC.
	var unix := int(Time.get_unix_time_from_system())
	if hora.is_empty():
		var f := Time.get_date_dict_from_system(true)
		return semana_iso(int(f["year"]), int(f["month"]), int(f["day"]))
	return semana_de_unix(unix, hora)


static func segundos_al_cambio(unix: int, hora: Dictionary) -> int:
	## Segundos que faltan para el próximo lunes a las 00:00 de Chile (el cambio de desafío).
	var local := unix + desfase_chile(unix, hora)
	var dia := floori(float(local) / 86400.0)
	var lunes := dia - posmod(dia + 3, 7) + 7
	var fin := lunes * 86400 - desfase_chile(lunes * 86400 - desfase_chile(unix, hora), hora)
	return maxi(0, fin - unix)


static func semana_de_clave(clave: String) -> Dictionary:
	## La semana ISO de una clave «2026-W52» ({} si no tiene esa forma).
	var p := clave.split("-W")
	if p.size() != 2 or not p[0].is_valid_int() or not p[1].is_valid_int() or p[1].length() != 2:
		return {}
	var y := int(p[0])
	var w := int(p[1])
	var cuatro := dias_civiles(y, 1, 4)  # el 4 de enero siempre está en la semana 1
	var lunes := fecha_civil(cuatro - posmod(cuatro + 3, 7) + (w - 1) * 7)
	var s := semana_iso(lunes.x, lunes.y, lunes.z)
	return s if String(s["clave"]) == clave else {}


static func semana_vecina(clave: String, delta: int) -> String:
	## Clave de la semana `delta` semanas antes (negativo) o después de `clave` ("" si la clave no es válida).
	var s := semana_de_clave(clave)
	if s.is_empty():
		return ""
	var l := String(s["lunes"]).split("-")
	var f := fecha_civil(dias_civiles(int(l[0]), int(l[1]), int(l[2])) + delta * 7)
	return String(semana_iso(f.x, f.y, f.z)["clave"])


static func numero_semana(clave: String) -> int:
	## Número correlativo de la semana (semanas desde 1970): semanas seguidas dan números seguidos (rotación y racha).
	var s := semana_de_clave(clave)
	if s.is_empty():
		return -1
	var l := String(s["lunes"]).split("-")
	return floori(float(dias_civiles(int(l[0]), int(l[1]), int(l[2]))) / 7.0)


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
	## respuestas del test (índice de alternativa por pregunta), nombre del partido, semilla y (v2) escenario de la rotación y crisis central.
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
	var c := {"clave": clave, "semilla": semilla(clave), "modificador": mods[_elegir(clave, "modificador", mods.size())],
		"dificultad": String(difs[_elegir(clave, "dificultad", difs.size())]), "region": String(regiones[_elegir(clave, "region", regiones.size())]["id"]),
		"habilidad": String(habs[_elegir(clave, "habilidad", habs.size())]), "respuestas": resp, "nombre": String(nom[0]), "sigla": String(nom[1]),
		"duracion": String(cfg.get("duracion", "")), "afiliacion": String(cfg.get("afiliacion", "propio")), "inicio": String(cfg.get("inicio", ""))}
	var rot: Array = cfg.get("rotacion", [])
	if not rot.is_empty():  # una entrada por semana, en orden: semanas seguidas juegan escenarios distintos
		c["rotacion"] = (rot[posmod(numero_semana(clave), rot.size())] as Dictionary).duplicate()
	var tipos: Array = cfg.get("crisis_tipos", [])
	var rango: Array = cfg.get("crisis_semanas", [])
	if not tipos.is_empty() and rango.size() == 2:
		c["crisis"] = {"tipo": String(tipos[_elegir(clave, "crisis", tipos.size())]),
			"semana": int(rango[0]) + _elegir(clave, "crisis_semana", int(rango[1]) - int(rango[0]) + 1)}
	return c


static func escenario(cond: Dictionary, datos: Dictionary) -> Dictionary:
	## Escenario de partida de la semana (entrada de la rotación): uno de data/escenarios (tipo «juego») o un gobierno de data/epocas
	## (tipo «epoca»), empezando donde dicen las reglas del desafío. {} sin rotación o si la entrada no existe (partida de hoy).
	var r: Dictionary = cond.get("rotacion", {})
	var esc: Dictionary = {}
	if String(r.get("tipo", "")) == "juego":
		var v: Variant = Datos.leer_json(RUTA_ESCENARIOS % String(r["id"]))
		esc = (v as Dictionary).duplicate(true) if v is Dictionary else {}
	elif String(r.get("tipo", "")) == "epoca":
		esc = Epoca.a_escenario(datos, Epoca.epoca_de(String(r["id"])), String(r["id"]))
	if esc.is_empty() or not Escenario.errores(esc, datos, false).is_empty():
		return {}
	if String(cond.get("inicio", "")) == "gobierno":
		esc["inicio"] = "gobierno"
	return esc


static func partido(cond: Dictionary, datos: Dictionary) -> Dictionary:
	## Partido inicial del desafío: el de un partido propio con las condiciones de la semana y el modificador ya aplicado a los
	## indicadores. Lleva «desafio» {semana, modificador, economia, crisis, escenario} para el ranking, el empuje económico al crear la
	## partida y la crisis programada; y, en la v2, el escenario de la semana (empieza en el gobierno).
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
	var meta := {"semana": String(cond["clave"]), "modificador": String(mod["id"])}
	var esc := escenario(cond, datos)
	for k in (mod.get("indicadores", {}) as Dictionary):
		if String(k) == "aprobacion" and float(mod["indicadores"][k]) < 0.0 and InicioEscenario.es_gobierno(esc):
			meta["aprobacion_al_asumir"] = float(mod["indicadores"][k])  # quien asume parte al menos en el umbral de victoria: se resta después (al_asumir)
		elif ind.has(k):
			ind[k] = clampf(float(ind[k]) + float(mod["indicadores"][k]), 0.0, 100.0)
	if not (mod.get("economia", {}) as Dictionary).is_empty():
		meta["economia"] = (mod["economia"] as Dictionary).duplicate()
	var cr := crisis_de_la_semana(cond, datos, esc)
	if not cr.is_empty():
		meta["crisis"] = cr
	if not esc.is_empty():
		p["escenario"] = esc
		meta["escenario"] = String(cond["rotacion"]["id"])
	p["desafio"] = meta
	return p


static func crisis_de_la_semana(cond: Dictionary, datos: Dictionary, esc: Dictionary) -> Dictionary:
	## La crisis central del desafío ({tipo, semana}) con un tipo que cabe en la fecha de esa semana del escenario: en un gobierno de época,
	## si el sorteado no existía (un apagón en 1990), uno de su familia o el primero que quepa (SalaCrisis.equivalente; leyes.json ›
	## sala_crisis › nota_epoca). Las condiciones de la semana no cambian. {} sin crisis.
	if not (cond.get("crisis") is Dictionary):
		return {}
	var c: Dictionary = (cond["crisis"] as Dictionary).duplicate()
	var cal: Variant = esc.get("calendario")
	var inicio := String((cal as Dictionary).get("inicio_mandato", "")) if cal is Dictionary else ""
	if inicio != "":
		var dia := Time.get_unix_time_from_datetime_string(inicio) + (int(c["semana"]) - 1) * 7 * 86400
		var t := SalaCrisis.equivalente(datos["leyes"].get("sala_crisis", {}), String(c["tipo"]), Time.get_date_string_from_unix_time(dia))
		if t != "":
			c["tipo"] = t
	return c


static func crisis_programada(partido_ini: Dictionary) -> Dictionary:
	## Crisis central de un desafío ({tipo, semana} de gobierno), leída del partido guardado; {} sin desafío o sin crisis.
	var d: Variant = partido_ini.get("desafio")
	if not (d is Dictionary) or not ((d as Dictionary).get("crisis") is Dictionary):
		return {}
	var c: Dictionary = d["crisis"]
	return c if c.get("tipo") is String and ((c.get("semana") is int) or (c.get("semana") is float)) else {}


static func aplicar_choque(motor: MotorTurno, partido_ini: Dictionary) -> void:
	## Empuje único a la economía de una partida de desafío (p. ej. «Cobre a la baja»), leído del partido guardado: sin desafío,
	## o sin «economia», no hace nada (las partidas normales y las pruebas de oro no cambian). Ids desconocidos se ignoran.
	var d: Variant = partido_ini.get("desafio")
	if d is Dictionary:
		empujar(motor, (d as Dictionary).get("economia"))


static func al_asumir(motor: MotorTurno) -> void:
	## Aprobación que el modificador quita (o da) a una partida que empieza en el gobierno («Asumes cuesta arriba»), leída del partido
	## guardado: la aplica InicioEscenario después de asumir. Sin el campo (toda partida normal y los guardados de antes) no hace nada.
	var d: Variant = motor.estado.partido.get("desafio")
	var x: Variant = (d as Dictionary).get("aprobacion_al_asumir") if d is Dictionary else null
	if not ((x is float) or (x is int)):
		return
	if motor.regiones.pesos.is_empty():
		motor.estado.indicadores["aprobacion"] = clampf(motor.estado.ind("aprobacion") + float(x), 0.0, 100.0)
	else:
		motor.regiones.aplicar_delta(motor.estado, float(x), "", 0.0)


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
