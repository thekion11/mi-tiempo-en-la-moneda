class_name RankingDesafio
extends RefCounted
## Ranking local del desafío de la semana (idea 8 del dueño): tus intentos, guardados solo en este dispositivo
## (user://desafio_ranking.json). No hay servidor ni se envía nada: para comparar, el jugador copia el texto de su resultado
## y lo pega donde quiera (Reddit, itch.io, un chat). Sin datos personales: semana, modificador, puntaje, resultado, aprobación,
## huella corta, fecha UTC y (v2, 24-dic-2026) el código verificable (CodigoDesafio) y el resumen que muestra la tabla de la semana.

const RESULTADOS := {"fin_mandato": "mandato completo", "crisis": "gobierno caído", "derrota_electoral": "derrota electoral"}
const SEMANAS_CON_CODIGO := 8  # el código completo (unos 3 KB) se guarda solo en las semanas recientes; las viejas quedan con su resumen
static var ruta := "user://desafio_ranking.json"  # las pruebas la cambian a un archivo temporal


static func leer() -> Array:
	## Todos los intentos registrados (lista vacía si no hay archivo o está dañado).
	var v: Variant = JSON.parse_string(FileAccess.get_file_as_string(ruta)) if FileAccess.file_exists(ruta) else null
	return (v as Array).filter(func(x: Variant) -> bool: return x is Dictionary and x.get("semana") is String) if v is Array else []


static func _escribir(lista: Array) -> void:
	var tmp := ruta + ".tmp"
	var f := FileAccess.open(tmp, FileAccess.WRITE)
	if f == null:
		return
	f.store_string(JSON.stringify(lista))
	f.close()
	DirAccess.rename_absolute(ProjectSettings.globalize_path(tmp), ProjectSettings.globalize_path(ruta))


static func es_desafio(motor: MotorTurno) -> bool:
	## ¿La partida es un desafío de la semana? (el partido inicial lo lleva escrito).
	return motor != null and motor.estado.partido.get("desafio") is Dictionary


static func resultado_de(motor: MotorTurno, datos: Dictionary = {}) -> Dictionary:
	## Intento de la partida que acaba de terminar: semana, modificador, puntaje del legado, resultado, aprobación, huella corta, el
	## resumen de DesafioVerificar (escenario, indicadores, crisis) y, con `datos`, el código verificable.
	var est := motor.estado
	var d: Dictionary = est.partido["desafio"]
	var r := DesafioVerificar.resumen(motor)
	r.merge({"semana": String(d["semana"]), "modificador": String(d["modificador"]), "puntaje": int(est.resultado_final.get("puntaje", 0)),
		"resultado": est.etapa, "aprobacion": snappedf(est.ind("aprobacion"), 0.1), "semilla": "%08X" % est.semilla,
		"fecha": Time.get_date_string_from_system(true), "trucos": motor.mod.trucos.con_trucos()}, true)
	if datos.is_empty():
		r["codigo"] = DesafioSemanal.verificador(String(r["semana"]), int(r["puntaje"]), String(r["huella"]))
	else:
		var c := DesafioVerificar.carga(motor, datos, CodigoDesafio.huella_datos(datos))
		r["huella"] = String(c["huella"])  # la del código (sin los nombres que escribió el jugador): pegar el propio código no lo repite en la tabla
		r["codigo"] = CodigoDesafio.codigo(c)
	return r


static func registrar(motor: MotorTurno, maximo: int = 10, datos: Dictionary = {}) -> Dictionary:
	## Anota el intento de una partida de desafío que terminó su primer periodo (una vez por huella: volver a ver el final no lo
	## repite). Las partidas con trucos no entran. Conserva los `maximo` mejores de cada semana. Devuelve el intento con su lugar
	## en la semana («lugar»), o {} si no corresponde.
	if not es_desafio(motor) or motor.estado.ciclo != 1 or MotorTurno.ETAPAS_JUEGO.has(motor.estado.etapa):
		return {}
	var r := resultado_de(motor, datos)
	if bool(r["trucos"]):
		return {}
	var lista := leer()
	var ya := lista.filter(func(x: Dictionary) -> bool: return String(x.get("huella", "")) == String(r["huella"]))
	if ya.is_empty():
		lista.append(r)
	var semana := lista.filter(func(x: Dictionary) -> bool: return String(x["semana"]) == String(r["semana"]))
	semana.sort_custom(_mejor)
	var resto := lista.filter(func(x: Dictionary) -> bool: return String(x["semana"]) != String(r["semana"]))
	var viejas := DesafioSemanal.numero_semana(String(r["semana"])) - SEMANAS_CON_CODIGO
	for x in resto:
		if DesafioSemanal.numero_semana(String(x["semana"])) < viejas:
			(x as Dictionary).erase("codigo")
	_escribir(resto + semana.slice(0, maxi(1, maximo)))
	for i in range(semana.size()):
		if String(semana[i]["huella"]) == String(r["huella"]):
			r["lugar"] = i + 1
	return r


static func racha(clave: String) -> Dictionary:
	## {actual, mejor}: semanas seguidas con al menos un intento terminado. La actual cuenta hasta esta semana o, si todavía no la
	## juegas, hasta la anterior (la racha sigue viva hasta el lunes).
	var jugadas := {}
	for x in leer():
		var n := DesafioSemanal.numero_semana(String(x["semana"]))
		if n >= 0:
			jugadas[n] = true
	var hoy := DesafioSemanal.numero_semana(clave)
	var desde := hoy if jugadas.has(hoy) else hoy - 1
	var actual := 0
	while jugadas.has(desde - actual):
		actual += 1
	var nums: Array = jugadas.keys()
	nums.sort()
	var mejor := 0
	var corrida := 0
	for i in range(nums.size()):
		corrida = corrida + 1 if i > 0 and int(nums[i]) == int(nums[i - 1]) + 1 else 1
		mejor = maxi(mejor, corrida)
	return {"actual": actual, "mejor": mejor, "esta_semana": jugadas.has(hoy)}


static func _mejor(a: Dictionary, b: Dictionary) -> bool:
	return int(a.get("puntaje", 0)) > int(b.get("puntaje", 0)) or (int(a.get("puntaje", 0)) == int(b.get("puntaje", 0)) and String(a.get("fecha", "")) < String(b.get("fecha", "")))


static func de_semana(clave: String) -> Array:
	## Intentos de la semana `clave`, del mejor al peor puntaje.
	var r := leer().filter(func(x: Dictionary) -> bool: return String(x["semana"]) == clave)
	r.sort_custom(_mejor)
	return r


static func mejores_semanas(excepto: String, cuantas: int = 5) -> Array:
	## Tu mejor intento de cada semana anterior (las más recientes primero), sin la semana `excepto`.
	var mejor := {}
	for x in leer():
		var s := String(x["semana"])
		if s != excepto and (not mejor.has(s) or _mejor(x, mejor[s])):
			mejor[s] = x
	var claves: Array = mejor.keys()
	claves.sort()
	claves.reverse()
	return claves.slice(0, cuantas).map(func(s: String) -> Dictionary: return mejor[s])


static func texto_compartir(r: Dictionary, leyes: Dictionary) -> String:
	## Texto corto para pegar en los comentarios de itch.io: semana, modificador, puntaje, resultado, semilla y código.
	var mod := DesafioSemanal.modificador(leyes, String(r["modificador"]))
	return Idioma.t("Mis Años en La Moneda · Desafío %s (%s): %s puntos, %s con %s %% de aprobación · semilla %s · código %s") % [
		String(r["semana"]), String(mod.get("nombre", r["modificador"])), Tema.miles(int(r["puntaje"])),
		Idioma.t(String(RESULTADOS.get(String(r["resultado"]), r["resultado"]))), Tema.dec(float(r["aprobacion"])), String(r["semilla"]), String(r["codigo"])]
