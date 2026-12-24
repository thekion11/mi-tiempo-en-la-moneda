extends SceneTree
## §R15: modo «Carrera desde cero». Vida desde los 18 años (estudios, notas, trabajo, militancia, eventos), requisitos legales de los cargos,
## campaña y elección de concejal y alcalde, salto a la candidatura presidencial con la partida de siempre, y reproducción exacta del guardado.

var _fallos := 0


func _check(c: bool, msg: String) -> void:
	if not c:
		_fallos += 1
		print("FALLO CARRERA VIDA: ", msg)


static func jugar_bot(v: CarreraVida, partido: String, objetivo_alcalde: bool) -> Dictionary:
	## Bot de prueba: estudia Derecho con gratuidad, milita, trabaja, postula a concejal y luego a alcalde, y salta a la presidencia a los 35.
	var registro := {"concejal": 0, "alcalde": 0, "candidaturas": 0, "eventos": 0}
	v.estudiar("derecho", "universidad", "gratuidad")
	v.afiliar(partido)
	var guardia := 0
	while not v.terminada() and guardia < 400:
		guardia += 1
		if String(v.st["pendiente"]) != "":
			v.decidir(String(v.st["pendiente"]), 0)
			registro["eventos"] += 1
			continue
		if not (v.st["oferta"] as Dictionary).is_empty():  # fase 3: este bot sigue la vía electoral
			CarreraGobierno.responder(v, "rechazar")
			continue
		if CarreraPolitica.en_campana(v):
			var acc := "propaganda" if float(v.st["ahorros"]) >= 1.5 else ("alianza" if int(v.st["candidatura"]["semana"]) % 2 == 0 else "puerta")
			CarreraPolitica.campana(v, acc)
			var res: Dictionary = v.st["resultado"]
			if not (v.st["candidatura"] as Dictionary).size() and bool(res.get("gano", false)) and int(res["t"]) == int(v.st["t"]):
				registro[String(res["cargo"])] += 1
			continue
		if bool(CarreraPolitica.requisitos(v, "presidente", "partido")["ok"]):
			CarreraPresidencia.ir_a_presidencia(v, "partido")
			break
		if String(CarreraPolitica.requisitos(v, "presidente", "partido")["razon"]) == "sin_apoyo_partido" and bool(CarreraPolitica.primaria(v, "presidente").get("gano", false)):
			break
		if bool(CarreraPolitica.requisitos(v, "presidente", "independiente")["ok"]) and v.edad() >= 38:
			CarreraPresidencia.ir_a_presidencia(v, "independiente")
			break
		var cargo := "alcalde" if objetivo_alcalde and String(v.st["cargo"]) == "concejal" else "concejal"
		if String(v.st["cargo"]) == "alcalde":
			cargo = "alcalde"
		if cargo == "alcalde" and String(CarreraPolitica.requisitos(v, cargo)["razon"]) == "sin_apoyo_partido":
			cargo = "concejal"
		if bool(CarreraPolitica.requisitos(v, cargo)["ok"]):
			CarreraPolitica.postular(v, cargo)
			registro["candidaturas"] += 1
			continue
		if String(v.st["trabajo"]) == "" and not v.estudiando():
			for w in ["profesional_publico", "funcionario", "honorarios_muni"]:
				if bool(v.tomar_trabajo(w)["ok"]):
					break
		var foco := "estudiar" if v.estudiando() else "militar"
		if v.focos_validos() != v.cat["focos"]:
			foco = (v.focos_validos().keys()[int(v.st["t"]) % v.focos_validos().size()]) as String
		elif float(v.st["bienestar"]) < 35.0:
			foco = "descansar"
		elif not v.estudiando() and int(v.st["t"]) % 3 == 0:
			foco = "voluntariado"
		v.avanzar_semestre(foco)
	return registro


func _init() -> void:
	var datos := Datos.cargar_todo()
	var cat: Dictionary = datos["carrera_vida"]
	var partidos: Array = (datos["coalicion"] as Array).map(func(p: Dictionary) -> String: return String(p["id"]))
	# 1) Inicio a los 18 años.
	var v := CarreraVida.crear(cat, partidos, 4242, {"nombre": "Valentina Rojas Soto Pérez de Arce Larga", "region": "biobio", "origen": "medios"})
	_check(v.edad() == 18 and v.anio() == 0 and v.semestre_anio() == 0, "parte a los 18, año 0, primer semestre")
	_check(String(v.inicio["nombre"]).length() <= int(cat["largo_nombre_max"]), "el nombre se acorta al máximo")
	_check((v.st["historia"] as Array).size() == 1 and String(v.st["historia"][0]["k"]) == "inicio", "la historia empieza con el inicio")
	# 2) Estudios: combinaciones inválidas y financiamiento según el origen.
	_check(not bool(v.estudiar("derecho", "cft", "credito")["ok"]), "Derecho no se dicta en un CFT")
	_check(String(v.estudiar("derecho", "universidad", "familia")["razon"]) == "pago_invalido", "una familia de clase media no paga sola el arancel")
	_check(not v.pago_disponible("familia") and v.pago_disponible("gratuidad") and v.pago_disponible("credito"), "clase media: gratuidad y crédito sí, familia no")
	var rica := CarreraVida.crear(cat, partidos, 1, {"nombre": "X", "region": "maule", "origen": "altos"})
	_check(not rica.pago_disponible("gratuidad") and rica.pago_disponible("familia"), "familia acomodada: no opta a la gratuidad (Ley 21.091), su familia paga")
	_check(bool(v.estudiar("derecho", "universidad", "gratuidad")["ok"]) and v.estudiando(), "se matricula en Derecho con gratuidad")
	_check(String(v.estudiar("periodismo", "universidad", "credito")["razon"]) == "ya_estudias", "no dos carreras a la vez")
	_check(String(v.tomar_trabajo("profesional_privado")["razon"]) == "requiere_titulo", "sin título no hay trabajo profesional")
	_check(bool(v.tomar_trabajo("vendedor")["ok"]), "puede trabajar en el comercio sin título")
	_check(String(v.avanzar_semestre("fiscalizar")["razon"]) == "foco_invalido", "sin cargo no hay focos de concejal")
	v.avanzar_semestre("estudiar")
	_check(v.edad() == 18 and v.semestre_anio() == 1 and (v.st["estudio"]["notas"] as Array).size() == 1, "un semestre: primera nota (%s)" % str(v.st["estudio"].get("notas", [])))
	var nota := float(v.st["estudio"]["notas"][0])
	_check(nota >= 1.0 and nota <= 7.0 and is_equal_approx(nota, snappedf(nota, 0.1)), "nota en la escala 1,0 a 7,0 con un decimal")
	# 3) Requisitos legales de los cargos.
	_check(String(CarreraPolitica.requisitos(v, "presidente", "independiente")["razon"]) == "edad", "a los 18 no se puede postular a Presidente (35 años, art. 25)")
	_check(String(CarreraPolitica.requisitos(v, "diputado")["razon"]) == "edad", "a los 18 no se puede ir a diputado (21 años, art. 48)")
	_check(String(CarreraPolitica.requisitos(v, "ministro")["razon"]) == "por_nombramiento", "ministro es por nombramiento (fase 3): no se inscribe")
	_check(String(CarreraPolitica.requisitos(v, "concejal")["razon"]) == "fuera_de_plazo", "segundo semestre: no es plazo de inscripción")
	_check(int(cat["cargos"]["diputado"]["edad_min"]) == 21 and int(cat["cargos"]["senador"]["edad_min"]) == 35 and int(cat["cargos"]["presidente"]["edad_min"]) == 35, "edades de la Constitución: 21, 35 y 35")
	for c in cat["cargos"]:
		_check(datos["fuentes"].any(func(f: Dictionary) -> bool: return String(f["id"]) == String(cat["cargos"][c]["fuente"])), "el cargo %s cita una fuente que existe" % c)
		_check(String(cat["cargos"][c]["requisitos"]).length() <= 260, "requisitos de %s caben en 260 caracteres" % c)
	_check(CarreraPolitica.es_anio_eleccion(v, "municipal", 4) and CarreraPolitica.es_anio_eleccion(v, "presidencial", 17) and not CarreraPolitica.es_anio_eleccion(v, "presidencial", 16), "calendario: municipales cada 4 años y presidencial un año después; a los 35 hay presidencial")
	_check(CarreraPolitica.proxima_inscripcion(v, "municipal") == 8, "la próxima inscripción municipal es el semestre 8 (a los 22)")
	# 4) Un bot juega toda la vida hasta la presidencia.
	var b := CarreraVida.crear(cat, partidos, 77, {"nombre": "Camila Fuentes", "region": "valparaiso", "origen": "bajos"})
	var reg := jugar_bot(b, String(partidos[0]), true)
	print("bot: ", reg, " edad ", b.edad(), " fin ", b.st["fin"], " cargos ", b.st["cargos"], " rep ", snappedf(float(b.st["reputacion"]), 0.1), " red ", snappedf(float(b.st["red"]), 0.1), " apoyo ", snappedf(float(b.st["apoyo_partido"]), 0.1), " ahorros ", snappedf(float(b.st["ahorros"]), 0.1), " deuda ", snappedf(float(b.st["deuda"]), 0.1), " titulos ", b.st["titulos"])
	_check(String(b.st["fin"]) == "presidencia", "el bot llega a la candidatura presidencial")
	_check(b.edad() >= 34 and b.edad(int(b.st["t"]) + 1) >= 35, "con 35 años al día de la elección (%d)" % b.edad())
	_check(int(reg["candidaturas"]) >= 2 and not (b.st["cargos"] as Array).is_empty(), "postuló y ganó al menos un cargo local")
	_check((b.st["titulos"] as Array).size() == 1, "se tituló de Derecho")
	_check((b.st["historia"] as Array).size() >= 8, "la vida deja una historia (%d hechos)" % (b.st["historia"] as Array).size())
	# 5) Reproducción exacta del guardado.
	var g := b.exportar(Huella.sha(cat))
	_check(CarreraGuardado.valido(g), "el guardado es válido")
	var json: Variant = JSON.parse_string(JSON.stringify(g))
	var r := CarreraGuardado.reproducir(cat, partidos, json)
	_check(r != null and Huella.sha(r.st) == Huella.sha(b.st), "misma semilla + mismas entradas (pasadas por JSON) = misma vida")
	_check(not CarreraGuardado.valido({"version": 1, "semilla": 1, "inicio": {"nombre": "a", "region": "b", "origen": "c"}, "entradas": [{"tipo": "v_semestre"}]}), "una entrada sin sus claves se rechaza")
	_check(not CarreraGuardado.valido({"version": 99, "semilla": 1, "inicio": {"nombre": "a", "region": "b", "origen": "c"}, "entradas": []}), "una versión futura se rechaza")
	var otra := CarreraVida.crear(cat, partidos, 78, {"nombre": "Camila Fuentes", "region": "valparaiso", "origen": "bajos"})
	jugar_bot(otra, String(partidos[0]), true)
	_check(Huella.sha(otra.st) != Huella.sha(b.st), "otra semilla, otra vida")
	# 6) Límite de reelecciones (Ley 21.238) y fin del cargo.
	var al := CarreraVida.crear(cat, partidos, 5, {"nombre": "A", "region": "maule", "origen": "medios"})
	al.st["t"] = 16  # año 8: inscripción municipal
	al.st["cargo"] = "alcalde"
	al.st["terminos"] = 3
	al.st["cargo_hasta"] = 17
	al.st["red"] = 90.0
	_check(String(CarreraPolitica.requisitos(al, "alcalde")["razon"]) == "reelecciones", "tras tres periodos sucesivos no hay otra reelección")
	_check(bool(CarreraPolitica.requisitos(al, "concejal")["ok"]), "pero puede ir a concejal")
	al.st["t"] = 18
	CarreraPolitica.al_cambiar_semestre(al)
	_check(String(al.st["cargo"]) == "" and int(al.st["terminos"]) == 0, "el cargo termina al pasar su periodo")
	# 7) Al saltar a la presidencia: personaje válido, bonos acotados y la partida de siempre empieza.
	var res := CarreraPresidencia.resumen_presidencial(b, datos["leyes"])
	_check(bool(MotorPersonaje.validar(res["personaje"], datos["leyes"]["personaje"])["ok"]), "el personaje que deja la carrera es válido: %s" % str(res["personaje"]))
	_check(absf(float(res["bono_aprobacion"])) <= float(cat["presidencia"]["tope_aprobacion"]) and absf(float(res["bono_capital"])) <= float(cat["presidencia"]["tope_capital"]), "bonos acotados")
	_check(String(res["afiliacion"]) == "existente" and String(res["partido_base"]) == String(partidos[0]), "llega como militante de su partido")
	var base: Dictionary = (datos["coalicion"] as Array)[0]
	var resp: Array[Dictionary] = []
	for q in datos["ideologia"]["preguntas"]:
		resp.append(q["opciones"][2])
	var partido := GeneradorPartido.construir_partido_afiliado("existente", base, "X", "X", "valparaiso", resp, datos["ideologia"], datos["leyes"]["afiliacion"])
	var ap0 := float(partido["indicadores_iniciales"]["aprobacion"])
	MotorPersonaje.crear(partido, res["personaje"], datos["leyes"])
	CarreraPresidencia.aplicar_a_partido(partido, res)
	_check(is_equal_approx(float(partido["indicadores_iniciales"]["aprobacion"]), clampf(ap0 + float(res["bono_aprobacion"]), 0.0, 100.0)), "el bono de aprobación entra al partido")
	_check(ValidarGuardado.partido_valido(partido) and partido.has("vida") and partido.has("personaje"), "el partido sigue siendo válido y lleva la vida y el personaje")
	var m := Partida.crear(datos, 99, partido)
	_check(m != null and MotorTurno.ETAPAS_JUEGO.has(m.estado.etapa), "la partida presidencial empieza (%s)" % (m.estado.etapa if m != null else "null"))
	if m != null:
		m.cerrar()
	print("CARRERA VIDA: %s" % ("OK" if _fallos == 0 else "%d fallos" % _fallos))
	quit(1 if _fallos > 0 else 0)
