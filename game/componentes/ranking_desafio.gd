class_name RankingDesafio
extends RefCounted
## Ranking local del desafío de la semana (idea 8 del dueño): tus intentos, guardados solo en este dispositivo
## (user://desafio_ranking.json). No hay servidor ni se envía nada: para comparar, el jugador copia el texto de su resultado
## y lo pega donde quiera (los comentarios de itch.io). Sin datos personales: semana, modificador, puntaje, resultado, aprobación,
## huella corta y fecha UTC.

const RESULTADOS := {"fin_mandato": "mandato completo", "crisis": "gobierno caído", "derrota_electoral": "derrota electoral"}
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


static func resultado_de(motor: MotorTurno) -> Dictionary:
	## Intento de la partida que acaba de terminar: semana, modificador, puntaje del legado, resultado, aprobación, huella corta y código.
	var est := motor.estado
	var d: Dictionary = est.partido["desafio"]
	var puntaje := int(est.resultado_final.get("puntaje", 0))
	var huella := est.calcular_huella().substr(0, 16)
	return {"semana": String(d["semana"]), "modificador": String(d["modificador"]), "puntaje": puntaje, "resultado": est.etapa,
		"aprobacion": snappedf(est.ind("aprobacion"), 0.1), "huella": huella, "semilla": "%08X" % est.semilla,
		"codigo": DesafioSemanal.verificador(String(d["semana"]), puntaje, huella), "fecha": Time.get_date_string_from_system(true),
		"trucos": motor.mod.trucos.con_trucos()}


static func registrar(motor: MotorTurno, maximo: int = 10) -> Dictionary:
	## Anota el intento de una partida de desafío que terminó su primer periodo (una vez por huella: volver a ver el final no lo
	## repite). Las partidas con trucos no entran. Conserva los `maximo` mejores de cada semana. Devuelve el intento con su lugar
	## en la semana («lugar»), o {} si no corresponde.
	if not es_desafio(motor) or motor.estado.ciclo != 1 or MotorTurno.ETAPAS_JUEGO.has(motor.estado.etapa):
		return {}
	var r := resultado_de(motor)
	if bool(r["trucos"]):
		return {}
	var lista := leer()
	if not lista.any(func(x: Dictionary) -> bool: return String(x.get("huella", "")) == String(r["huella"])):
		lista.append(r)
	var semana := lista.filter(func(x: Dictionary) -> bool: return String(x["semana"]) == String(r["semana"]))
	semana.sort_custom(_mejor)
	var resto := lista.filter(func(x: Dictionary) -> bool: return String(x["semana"]) != String(r["semana"]))
	_escribir(resto + semana.slice(0, maxi(1, maximo)))
	for i in range(semana.size()):
		if String(semana[i]["huella"]) == String(r["huella"]):
			r["lugar"] = i + 1
	return r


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
