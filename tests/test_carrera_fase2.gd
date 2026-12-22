extends SceneTree
## §R15 fase 2 del modo «Carrera desde cero»: consejero regional, gobernador (segunda vuelta del 40 %), diputado y senador por listas
## con D'Hondt, primarias (Ley 20.640), inhabilidad del art. 57 de la Constitución, residencia de dos años al cambiarse de región,
## red de contactos con nombre, rival que te sigue la carrera, eventos que se recuerdan, votaciones en sala, comisión y moción,
## proyecto regional; un bot llega por cada camino (diputado, senador, gobernador) y todo se reproduce igual desde el guardado.

var _fallos := 0
const INHABILITANTES := ["concejal", "alcalde", "core", "gobernador"]


func _check(c: bool, msg: String) -> void:
	if not c:
		_fallos += 1
		print("FALLO CARRERA FASE 2: ", msg)


static func _escalera(objetivo: String) -> Array:
	match objetivo:
		"diputado":
			return ["diputado", "concejal"]
		"senador":
			return ["senador", "diputado", "concejal"]
		"gobernador":
			return ["gobernador", "alcalde", "core", "concejal"]
	return [objetivo, "concejal"]


static func bot(v: CarreraVida, objetivo: String, max_edad: int = 64, extra: int = 0, parar: Callable = Callable()) -> Dictionary:
	## Bot de prueba que persigue un cargo: estudia, milita, sube por la escalera local o regional, renuncia a tiempo si el art. 57
	## lo exige, usa primarias si el partido no lo nomina directo, vota con su bancada y cuida su mandato (`extra` semestres más tras
	## lograrlo, para ver leyes propias y obras; `parar(v)` lo detiene antes, para capturas).
	var reg := {"logrado": false, "candidaturas": 0, "primarias": 0, "votos": 0, "renuncias": 0, "obras": 0, "leyes": 0}
	if v.st["titulos"].is_empty() and not v.estudiando():
		v.estudiar("derecho", "universidad", "gratuidad" if v.pago_disponible("gratuidad") else "credito")
	if String(v.st["partido"]) == "":
		v.afiliar(String(v.partidos[0]))
	var guardia := 0
	var t_fin := -1
	while guardia < 500 and not v.terminada() and v.edad() <= max_edad:
		guardia += 1
		if parar.is_valid() and bool(parar.call(v)):
			break
		if t_fin < 0 and (v.st["cargos"] as Array).any(func(c: Dictionary) -> bool: return String(c["cargo"]) == objetivo):
			reg["logrado"] = true
			t_fin = int(v.st["t"]) + extra
		if t_fin >= 0 and int(v.st["t"]) >= t_fin and v.bloqueo() == "":
			break
		if String(v.st["pendiente"]) != "":
			v.decidir(String(v.st["pendiente"]), 0)
			continue
		if not (v.st["oferta"] as Dictionary).is_empty():  # fase 3: estos bots siguen la vía electoral
			CarreraGobierno.responder(v, "rechazar")
			continue
		if String(v.st["interpelacion"]) != "":
			CarreraGobierno.interpelar(v, "asumir")
			continue
		if String(v.st["votacion"]) != "":
			var b := CarreraMandato.bancada(v, String(v.st["votacion"]))
			CarreraMandato.votar(v, String(v.st["votacion"]), b if b != "" else "a_favor")
			reg["votos"] += 1
			continue
		if CarreraPolitica.en_campana(v):
			var sem := int(v.st["candidatura"]["semana"])
			var acc: String = "propaganda" if float(v.st["ahorros"]) >= 3.0 else ["puerta", "alianza", "debate"][sem % 3]
			CarreraPolitica.campana(v, acc)
			continue
		var hecho := false
		for cargo in ([objetivo] if t_fin >= 0 else _escalera(objetivo)):
			if objetivo in ["diputado", "senador"] and INHABILITANTES.has(String(cargo)) and not (v.st["cargos"] as Array).is_empty():
				continue  # quien apunta al Congreso no vuelve a lo local después de su primer cargo
			var r: Dictionary = CarreraPolitica.requisitos(v, String(cargo))
			if bool(r["ok"]):
				CarreraPolitica.postular(v, String(cargo))
				reg["candidaturas"] += 1
				hecho = true
				break
			if String(r["razon"]) == "sin_apoyo_partido" and bool(CarreraPolitica.primaria(v, String(cargo)).get("ok", false)):
				reg["primarias"] += 1
				hecho = true
				break
		if hecho:
			continue
		if objetivo in ["diputado", "senador"] and INHABILITANTES.has(String(v.st["cargo"])) and v.semestre_anio() == 0 and CarreraPolitica.es_anio_eleccion(v, "municipal", v.anio()):
			var t_parl := int(v.st["t"]) + 3
			if v.edad(t_parl) >= int(v.cat["cargos"][objetivo if objetivo == "diputado" else "diputado"]["edad_min"]):
				CarreraPolitica.renunciar(v)
				reg["renuncias"] += 1
				continue
		if CarreraMandato.en_congreso(v) and String(v.st["mandato"]["comision"]) == "":
			CarreraMandato.elegir_comision(v, "hacienda")
		if String(v.st["cargo"]) == "gobernador" and String(v.st["mandato"]["proyecto"]) == "":
			for p in v.cat["gobierno_regional"]["proyectos"]:
				if bool(CarreraMandato.elegir_proyecto(v, String(p["id"]))["ok"]):
					break
		if String(v.st["trabajo"]) == "" and not v.estudiando() and String(v.st["cargo"]) == "":
			for w in ["profesional_publico", "funcionario", "honorarios_muni"]:
				if bool(v.tomar_trabajo(w)["ok"]):
					break
		v.avanzar_semestre(_foco(v))
	reg["obras"] = (v.st["obras"] as Array).size()
	reg["leyes"] = (v.st["leyes"] as Array).size()
	return reg


static func _foco(v: CarreraVida) -> String:
	var fv := v.focos_validos()
	var t := int(v.st["t"])
	if fv != v.cat["focos"]:
		if String(v.st["cargo"]) == "gobernador":
			return "consejo" if float(v.st["mandato"]["consejo"]) < 55.0 else "proyecto"
		if CarreraMandato.en_congreso(v):
			return ["legislar", "bancada", "territorio"][t % 3]
		return String(fv.keys()[t % fv.size()])
	if float(v.st["bienestar"]) < 35.0:
		return "descansar"
	if v.estudiando():
		return "estudiar"
	return ["militar", "contactos", "voluntariado", "militar"][t % 4]


func _vida(cat: Dictionary, coal: Array, semilla: int, region: String, origen: String = "medios") -> CarreraVida:
	return CarreraVida.crear(cat, coal, semilla, {"nombre": "Prueba %d" % semilla, "region": region, "origen": origen})


func _init() -> void:
	var datos := Datos.cargar_todo()
	var cat: Dictionary = datos["carrera_vida"]
	var coal: Array = datos["coalicion"]
	var fuentes: Array = datos["fuentes"]
	# 1) Datos y requisitos legales.
	for c in ["core", "gobernador", "diputado", "senador"]:
		_check(bool(cat["cargos"][c]["jugable"]), "%s es jugable en la fase 2" % c)
	for id in [cat["inhabilidad"]["fuente"], cat["primarias"]["fuente"], cat["balotaje"]["fuente"], cat["listas"]["fuente_distritos"], cat["listas"]["fuente_listas"]]:
		_check(fuentes.any(func(f: Dictionary) -> bool: return String(f["id"]) == String(id)), "la fuente %s existe en data/fuentes.json" % id)
	var leyes_ce: Dictionary = datos["leyes"]["congreso_electo"]
	for r in cat["distritos"]:
		var s := 0
		for d in cat["distritos"][r]:
			s += int(d[1])
		_check(s == int(leyes_ce["diputados_por_region"][r]), "los distritos de %s suman sus diputados reales (%d)" % [r, s])
	_check((cat["eventos"] as Array).size() >= 37, "al menos 20 eventos nuevos (%d en total)" % (cat["eventos"] as Array).size())
	_check(EleccionParlamentaria.dhondt([40.0, 30.0, 20.0, 10.0], 5) == [2, 2, 1, 0], "D'Hondt de referencia: 40/30/20/10 con 5 escaños = 2, 2, 1, 0")
	var v := _vida(cat, coal, 11, "metropolitana")
	v.st["t"] = 8  # 22 años, inscripción municipal
	_check(String(CarreraPolitica.requisitos(v, "diputado")["razon"]) == "fuera_de_plazo", "en año municipal no se inscribe diputado")
	v.st["t"] = 10  # 23 años, inscripción parlamentaria
	v.afiliar(String(coal[0]["id"]))
	v.st["apoyo_partido"] = 100.0
	_check(bool(CarreraPolitica.requisitos(v, "diputado")["ok"]), "a los 23, con apoyo del partido, puede ir a diputado")
	_check(String(CarreraPolitica.requisitos(v, "senador")["razon"]) == "edad", "senador pide 35 años (art. 50)")
	v.st["cargo"] = "concejal"
	_check(String(CarreraPolitica.requisitos(v, "diputado")["razon"]) == "inhabilidad", "un concejal en ejercicio no puede ir al Congreso (art. 57)")
	v.st["cargo"] = ""
	v.st["ex_cargo"] = {"cargo": "concejal", "hasta": 9}
	_check(String(CarreraPolitica.requisitos(v, "diputado")["razon"]) == "inhabilidad", "tampoco quien dejó de ser concejal dentro del año anterior")
	v.st["ex_cargo"] = {"cargo": "concejal", "hasta": 8}
	_check(bool(CarreraPolitica.requisitos(v, "diputado")["ok"]), "quien renunció con más de un año de anticipación sí puede")
	# 2) Cambio de región: residencia de dos años, contactos locales y trabajo.
	CarreraRed.agregar(v, "dirigente")
	CarreraRed.agregar(v, "periodista")
	v.tomar_trabajo("vendedor")
	var red0 := float(v.st["red"])
	_check(bool(CarreraRed.mudarse(v, "biobio")["ok"]) and v.region() == "biobio", "se muda a Biobío")
	_check(CarreraRed.contacto(v, "dirigente").is_empty() and not CarreraRed.contacto(v, "periodista").is_empty(), "pierde el contacto local y conserva el periodista")
	_check(String(v.st["trabajo"]) == "" and float(v.st["red"]) < red0, "deja su trabajo y parte de su red")
	_check(String(CarreraPolitica.requisitos(v, "diputado")["razon"]) == "residencia", "recién llegado no cumple los dos años de residencia")
	v.st["t"] = 14  # dos años después
	_check(CarreraRed.residencia_ok(v, 15), "a los dos años cumple la residencia")
	_check(String(CarreraRed.mudarse(v, "biobio")["razon"]) == "sin_cambio", "no se muda a la región donde vive")
	v.st["cargo"] = "alcalde"
	_check(String(CarreraRed.mudarse(v, "maule")["razon"]) == "cargo_te_ata", "con un cargo electo no se cambia de región")
	v.st["cargo"] = ""
	# 3) Senado por mitades: tu región vota una presidencial sí y otra no.
	var w := _vida(cat, coal, 3, "valparaiso")
	_check(CarreraListas.renueva_senado(w, 17) and not CarreraListas.renueva_senado(w, 13), "Valparaíso (grupo A) elige senadores a los 35 y no a los 31")
	var w2 := _vida(cat, coal, 3, "metropolitana")
	_check(not CarreraListas.renueva_senado(w2, 17) and CarreraListas.renueva_senado(w2, 13), "la Metropolitana va en la otra mitad")
	# 4) Primarias: perderla deja fuera de esa elección.
	var pr := _vida(cat, coal, 5, "maule")
	pr.afiliar(String(coal[0]["id"]))
	pr.st["t"] = 8
	pr.st["apoyo_partido"] = 30.0
	_check(String(CarreraPolitica.requisitos(pr, "alcalde")["razon"]) == "sin_apoyo_partido", "con 30 de apoyo el partido no la nomina directo a alcaldía")
	pr.st["apoyo_partido"] = 5.0
	_check(String(CarreraPolitica.primaria(pr, "alcalde")["razon"]) == "sin_primaria", "con muy poco apoyo ni siquiera hay primaria")
	pr.st["apoyo_partido"] = 30.0
	var rp: Dictionary = CarreraPolitica.primaria(pr, "alcalde")
	_check(bool(rp["ok"]), "va a primarias")
	if bool(rp["gano"]):
		_check(String(pr.st["candidatura"].get("cargo", "")) == "alcalde", "ganar la primaria inscribe la candidatura")
	else:
		_check(String(CarreraPolitica.requisitos(pr, "alcalde")["razon"]) == "perdio_primaria", "perder la primaria impide competir por ese cargo")
	# 5) Contactos y rival en la elección; eventos que se recuerdan.
	var cn := _vida(cat, coal, 9, "coquimbo")
	var b0 := CarreraRed.bono(cn, "alcalde")
	CarreraRed.agregar(cn, "dirigente")
	_check(CarreraRed.bono(cn, "alcalde") > b0, "un dirigente cercano suma votos a alcalde")
	cn.st["flags"].append("aporte_irregular")
	_check(CarreraRed.bono(cn, "alcalde") < b0 + 3.0, "un aporte irregular abierto resta votos")
	cn.st["t"] = 8
	cn.st["red"] = 60.0
	CarreraPolitica.postular(cn, "concejal")
	_check(not (cn.st["rival"] as Dictionary).is_empty(), "con la primera candidatura aparece un rival con nombre")
	_check(CarreraEventos.cumple(cn, {"flag": "aporte_irregular"}) and not CarreraEventos.cumple(cn, {"sin_flag": "aporte_irregular"}), "las marcas abren eventos posteriores")
	var fiscalia: Dictionary = cn.evento("fiscalia_aportes")
	_check(String(fiscalia["cuando"].get("flag", "")) == "aporte_irregular", "el aporte sin boleta llega años después a la fiscalía")
	# 6) Votación en sala: bancada, díscolo y reproducción.
	var dp := _vida(cat, coal, 21, "metropolitana")
	dp.afiliar(String(coal[0]["id"]))
	dp.st["cargo"] = "diputado"
	dp.st["cargo_hasta"] = 30
	CarreraMandato.iniciar(dp, "diputado")
	CarreraMandato.al_iniciar_semestre(dp)
	var ley := String(dp.st["votacion"])
	_check(ley != "" and dp.bloqueo() == "votacion_pendiente", "en el Congreso cada semestre hay un proyecto en sala que bloquea avanzar")
	var bancada := CarreraMandato.bancada(dp, ley)
	var contra := "en_contra" if bancada == "a_favor" else "a_favor"
	var ap0 := float(dp.st["apoyo_partido"])
	dp.st["apoyo_partido"] = 50.0
	CarreraMandato.votar(dp, ley, contra)
	_check(float(dp.st["apoyo_partido"]) < 50.0, "votar contra la bancada cuesta apoyo del partido (%s → %s)" % [ap0, dp.st["apoyo_partido"]])
	CarreraMandato.al_iniciar_semestre(dp)
	CarreraMandato.votar(dp, String(dp.st["votacion"]), "en_contra" if CarreraMandato.bancada(dp, String(dp.st["votacion"])) == "a_favor" else "a_favor")
	_check((dp.st["flags"] as Array).has("discolo"), "dos votos contra la bancada te marcan como díscolo")
	# 7) Un bot llega por cada camino; el guardado lo reproduce igual.
	var caminos := [["diputado", "metropolitana", 101], ["senador", "valparaiso", 202], ["gobernador", "biobio", 303], ["diputado", "araucania", 104], ["gobernador", "maule", 305]]
	for cm in caminos:
		var bv := _vida(cat, coal, int(cm[2]), String(cm[1]))
		var reg := bot(bv, String(cm[0]), 64, 10)
		print("camino %s (%s): %s edad %d cargos %s rep %d red %d apoyo %d contactos %d rival %s" % [cm[0], cm[1], reg, bv.edad(), (bv.st["cargos"] as Array).map(func(c: Dictionary) -> String: return "%s@%d" % [c["cargo"], c["t"]]), roundi(float(bv.st["reputacion"])), roundi(float(bv.st["red"])), roundi(float(bv.st["apoyo_partido"])), (bv.st["contactos"] as Array).size(), bv.st["rival"].get("nombre", "-")])
		_check(bool(reg["logrado"]), "el bot llega a %s desde %s" % [cm[0], cm[1]])
		var g := bv.exportar(Huella.sha(cat))
		var rep := CarreraGuardado.reproducir(cat, coal, JSON.parse_string(JSON.stringify(g)))
		_check(rep != null and Huella.sha(rep.st) == Huella.sha(bv.st), "el guardado reproduce la vida del camino %s" % cm[0])
		_check((bv.st["historia"] as Array).size() >= 12, "la vida deja una historia larga (%d hechos)" % (bv.st["historia"] as Array).size())
		if String(cm[0]) == "gobernador":
			_check(int(reg["obras"]) >= 1, "en el gobierno regional inaugura su proyecto emblemático (%d obras)" % int(reg["obras"]))
		else:
			_check(int(reg["votos"]) >= 5 and int(reg["leyes"]) >= 1, "en el Congreso vota en sala y su moción llega a ser ley (%d votos, %d leyes)" % [int(reg["votos"]), int(reg["leyes"])])
	print("CARRERA FASE 2: %s" % ("OK" if _fallos == 0 else "%d fallos" % _fallos))
	quit(1 if _fallos > 0 else 0)
