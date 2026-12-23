extends SceneTree
## Redacción de los textos armados por sim/ (R1-contenido, 22-dic-2026): contracciones «de el» -> «del» (TextoEs.contraer, aplicado a todos
## los eventos de la semana, a los titulares y a las líneas de los personajes), títulos de consecuencias cortados por palabra y no a
## mitad de palabra (TextoEs.recortar con director_eventos › largo_titulo_consecuencia), el balance de la sala de crisis en español y en
## inglés, y en una partida completa ningún evento, titular ni publicación con «de el» o «a el».

var _fallos := 0


func _check(c: bool, msg: String) -> void:
	if not c:
		print("FALLO: ", msg)
		_fallos += 1


func _contraer() -> void:
	_check(TextoEs.contraer("Balance de las primeras horas de el terremoto") == "Balance de las primeras horas del terremoto", "de el -> del")
	_check(TextoEs.contraer("Viaje a el Maule y vuelta") == "Viaje al Maule y vuelta", "a el -> al")
	_check(TextoEs.contraer("De el estallido no se habla") == "Del estallido no se habla", "De el al comienzo")
	_check(TextoEs.contraer("Embajada de El Salvador") == "Embajada de El Salvador", "con mayúscula es nombre propio: no se contrae")
	_check(TextoEs.contraer("Pide ayuda a ella") == "Pide ayuda a ella", "«a ella» no es «a el»")
	var t := "Gestión de el megaincendio (de el sur)"
	_check(TextoEs.contraer(TextoEs.contraer(t)) == TextoEs.contraer(t), "contraer es idempotente")


func _recortar() -> void:
	_check(TextoEs.recortar("Corto", 48) == "Corto", "un título corto queda igual")
	var largo := "Becas de nivelación en matemáticas para estudiantes de liceos técnicos"
	var r := TextoEs.recortar(largo, 48)
	_check(r.length() <= 48 and r.ends_with("…"), "recorta a 48 con «…» (%s)" % r)
	_check(largo.begins_with(r.trim_suffix("…")) and largo[r.length() - 1] == " ", "corta en un espacio, no a mitad de palabra (%s)" % r)
	_check(not r.trim_suffix("…").ends_with(" de") and not r.trim_suffix("…").ends_with(" para"), "no termina en preposición (%s)" % r)


func _partida(datos: Dictionary) -> void:
	## Una partida completa del bot: nada de lo que ve el jugador dice «de el» ni «a el»; los títulos de consecuencia no cortan palabras.
	var resp: Array[Dictionary] = []
	for p in datos["ideologia"]["preguntas"]:
		resp.append(p["opciones"][1])
	var partido := GeneradorPartido.construir_partido("Texto", "TXT", "metropolitana", resp, datos["ideologia"])
	var m := Partida.crear(datos, 7313, partido)
	var rng := RandomNumberGenerator.new()
	rng.seed = 7313
	var malos := []
	var cortes := []
	var n_cons := 0
	Bots.jugar_previa(m)
	var guard := 0
	var re := RegEx.create_from_string("(^|[ (])(de|a|De) el ")
	var ult := {}  # plantilla de redes -> semana en que salió
	var rep := []
	var en_region := ""
	var sin_rep := int(datos["leyes"]["redes"]["sin_repetir_semanas"])
	var cols := {}  # columnas de opinión vistas (título + cuerpo)
	var tit_col := {}
	while guard < 400:
		guard += 1
		for ev in m.ultimos_eventos:
			for k in ["titulo", "descripcion"]:
				if re.search(String(ev.get(k, ""))) != null:
					malos.append(String(ev.get(k, "")))
			var tit := String(ev.get("titulo", ""))
			if tit.begins_with("Consecuencia: «") and tit.contains("…"):
				n_cons += 1
				var dentro := tit.trim_prefix("Consecuencia: «").trim_suffix("»").trim_suffix("…")
				if dentro.length() > int(datos["leyes"]["director_eventos"]["largo_titulo_consecuencia"]):
					cortes.append(tit)
		if m.estado.etapa == "gobierno":
			var sem := m.eventos.semana_abs()
			for p in m.redes.muro():
				var pid := String(p["pid"])
				if ult.has(pid) and sem - int(ult[pid]) < sin_rep:
					rep.append("%s (semanas %d y %d)" % [pid, int(ult[pid]), sem])
				ult[pid] = sem
				if re.search(String(p["texto"])) != null or String(p["texto"]).contains("{"):
					malos.append(String(p["texto"]))
				if pid.begins_with("reg_") and en_region == "":
					en_region = String(p["texto"])
			var col := TextosPrensa.columna(m.mod.prensa.ultima().get("columna", {}))
			if not col.is_empty() and not cols.has(String(col["titulo"]) + String(col["cuerpo"])):
				cols[String(col["titulo"]) + String(col["cuerpo"])] = true
				tit_col[String(col["titulo"])] = int(tit_col.get(String(col["titulo"]), 0)) + 1
				for k in ["titulo", "cuerpo"]:
					if re.search(String(col[k])) != null:
						malos.append(String(col[k]))
			for t in m.mod.prensa.titulares(m.mod.prensa.ultima()):
				var s := TextosPrensa.titular(t, "")
				if re.search(s) != null:
					malos.append(s)
		if m.estado.etapa == "campana" and m.estado.eleccion_pendiente(int(datos["leyes"]["hemiciclo"]["semanas_campana"])):
			if not Bots.elegir(m, datos, "humano", rng):
				break
			continue
		if not MotorTurno.ETAPAS_JUEGO.has(m.estado.etapa):
			break
		Bots.jugar_turno(m, "humano", rng)
		m.terminar_turno()
	_check(malos.is_empty(), "%d textos con «de el» o «a el», p. ej. %s" % [malos.size(), str(malos.slice(0, 3))])
	_check(cortes.is_empty(), "títulos de consecuencia más largos que el límite: %s" % str(cortes.slice(0, 3)))
	print("partida: %d títulos de consecuencia recortados por palabra; %d plantillas de redes distintas" % [n_cons, ult.size()])
	print("columnas: %d distintas, %d títulos distintos" % [cols.size(), tit_col.size()])
	_check(tit_col.size() >= 20, "las columnas de un mandato traen al menos 20 títulos distintos (%d)" % tit_col.size())
	_check(rep.is_empty(), "plantillas de redes repetidas antes de %d semanas: %s" % [sin_rep, str(rep.slice(0, 3))])
	_check(ult.size() >= 60, "un mandato muestra al menos 60 plantillas de redes distintas (%d)" % ult.size())
	_check(en_region != "", "salió al menos una publicación con la región de la semana")
	if en_region != "":
		Idioma.aplicar("en")
		var en := Idioma.t(en_region)
		_check(en != en_region, "la publicación con región se traduce al inglés («%s» -> «%s»)" % [en_region, en])
		Idioma.aplicar("es")


func _balance_ingles() -> void:
	## El balance de la sala de crisis («… del terremoto») se sigue traduciendo con la plantilla «… de %s».
	var titulo := TextoEs.contraer("Balance de las primeras horas de %s" % "el terremoto")
	_check(titulo == "Balance de las primeras horas del terremoto", "balance en español: %s" % titulo)
	Idioma.aplicar("en")
	var en := Idioma.t(titulo)
	_check(en != titulo and en.begins_with("Review of the first hours of"), "balance en inglés: %s" % en)
	Idioma.aplicar("es")


func _init() -> void:
	_correr.call_deferred()


func _correr() -> void:
	var datos := Datos.cargar_todo()
	IdiomaDatos.al_cargar_datos(datos)
	_contraer()
	_recortar()
	_balance_ingles()
	_partida(datos)
	if _fallos == 0:
		print("TEXTOS DE CONTENIDO OK")
	quit(1 if _fallos > 0 else 0)
