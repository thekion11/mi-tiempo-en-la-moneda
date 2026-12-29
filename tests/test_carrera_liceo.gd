extends SceneTree
## §R24 «Carrera desde el liceo» (docs/DECISIONES.md §R24, diseño en data/carrera_liceo.json): (1) una vida desde los 18 da exactamente
## lo mismo que antes (huellas de main a57d622 en tests/oro/carrera_adulto.json; los ecos van al final y piden marca); (2) una vida desde
## el liceo se reproduce exacta pasando por JSON; (3) `t` vale 0 al cumplir 18 y la primera inscripción municipal está abierta; (4) todo
## tipo de jugador se gradúa y tiene al menos un camino; (5) no se vota, milita ni postula antes de los 18; (6) cada pregunta tiene 4
## opciones distintas y una correcta, y ninguna se repite en una vida. El punto 7 (390 px, «Texto grande», inglés) está en
## tests/test_carrera_liceo_ui.gd. Regenerar el oro de (1) solo si cambian a propósito las reglas de la vida adulta: `-- --regenerar`.

const ORO := "res://tests/oro/carrera_adulto.json"
const BOT_ADULTO := preload("res://tests/test_carrera_vida.gd")
const PERFILES := ["estudioso", "estudia_mitad", "politico", "todo", "azar", "flojo", "flojo_falla"]

var _fallos := 0


func _check(c: bool, msg: String) -> void:
	if not c:
		_fallos += 1
		print("FALLO CARRERA LICEO: ", msg)


static func _h(s: int, clave: String) -> int:
	return Huella.fnv32("%d|bot|%s" % [s, clave])


static func _respuesta(v: CarreraVida, perfil: String, id: String, s: int) -> int:
	var q := CarreraLiceoPaes.pregunta(v, id)
	var bien := int(q["correcta"])
	var mal := (bien + 1) % (q["opciones"] as Array).size()
	match perfil:
		"estudioso":
			return bien
		"estudia_mitad", "todo":
			return bien if _h(s, id) % 2 == 0 else mal
		"politico":
			return bien if _h(s, id) % 3 == 0 else -1
		"flojo":
			return -1
		"flojo_falla":
			return mal
	return int(_h(s, "r" + id) % 5) - 1


static func _foco(v: CarreraVida, perfil: String, s: int) -> String:
	var fv := CarreraLiceo.focos(v)
	var sem := int(v.st["liceo"]["sem"])
	var lista: Array = {"estudioso": ["estudiar", "estudiar", "preu", "estudiar"], "estudia_mitad": ["estudiar", "preu", "preu", "estudiar"],
		"politico": ["debate", "delegado", "barrio", "debate"], "todo": ["estudiar", "debate", "barrio", "amigos", "preu", "deporte"],
		"flojo": ["amigos"], "flojo_falla": ["amigos", "deporte"]}.get(perfil, fv.keys())
	if float(v.st["bienestar"]) < 30.0 and perfil != "azar":
		return "amigos"
	var f := String(lista[(sem + (_h(s, "f%d" % sem) % lista.size() if perfil == "azar" else 0)) % lista.size()])
	return f if fv.has(f) else String(fv.keys()[0])


static func jugar_liceo(v: CarreraVida, perfil: String, s: int) -> void:
	## Bot del liceo: elige el tipo, la infancia, las situaciones, responde según su perfil, el centro de estudiantes, la PAES y se gradúa.
	CarreraLiceo.elegir_tipo(v, "ch" if _h(s, "tipo") % 3 != 0 else "tp")
	var guardia := 0
	while CarreraLiceo.en_liceo(v) and guardia < 200:
		guardia += 1
		var L: Dictionary = v.st["liceo"]
		match CarreraLiceo.pendiente(v):
			"infancia", "evento":
				var e := CarreraLiceo.escena(v)
				var n := (e["opciones"] as Array).size()
				var idx := {"estudioso": 2, "estudia_mitad": 2, "politico": 0, "flojo": 1, "flojo_falla": 1}.get(perfil, _h(s, String(e["id"])) % n) as int
				CarreraLiceo.decidir(v, String(e["id"]), mini(idx, n - 1))
			"pregunta":
				CarreraLiceoPaes.responder(v, String(L["pregunta"]), _respuesta(v, perfil, String(L["pregunta"]), s))
			"ceal":
				var rol := {"politico": "postular", "todo": "postular", "azar": ["postular", "apoyar", "pasar"][_h(s, "ceal") % 3]}.get(perfil, "pasar") as String
				CarreraLiceoPaes.ceal(v, rol, "goteras" if perfil != "azar" else "recreo", "salas" if perfil == "todo" else "debate")
			"paes":
				if not (L["paes"] as Dictionary).has("preguntas"):
					CarreraLiceoPaes.rendir(v, "historia" if _h(s, "electiva") % 2 == 0 else "ciencias")
				else:
					for id in L["paes"]["preguntas"]:
						if not (L["paes"]["resp"] as Dictionary).has(id):
							CarreraLiceoPaes.responder(v, String(id), _respuesta(v, perfil, String(id), s))
							break
			"graduacion":
				CarreraLiceo.graduar(v, _h(s, "grad") % CarreraLiceo.GRADUACION.size())
			_:
				CarreraLiceo.cerrar_semestre(v, _foco(v, perfil, s))


func _vida_liceo(datos: Dictionary, s: int, origen: String) -> CarreraVida:
	return CarreraVida.crear(datos["carrera_vida"], datos["coalicion"], s, {"nombre": "Ana Liceo", "region": "biobio", "origen": origen, "desde": "liceo"}, datos["carrera_liceo"])


func _init() -> void:
	var datos := Datos.cargar_todo()
	var cat: Dictionary = datos["carrera_vida"]
	var lic: Dictionary = datos["carrera_liceo"]
	_adulto_igual(datos)
	# 2) Una vida desde el liceo: arranque, bloqueos (5), recorrido, 18 años (3) y reproducción exacta por JSON.
	var v := _vida_liceo(datos, 2412, "medios")
	_check(CarreraLiceo.en_liceo(v) and String(v.inicio["desde"]) == "liceo" and (v.st["historia"] as Array).is_empty(), "parte en el liceo, sin historia adulta")
	_check(CarreraLiceo.pendiente(v) == "tipo" and String(CarreraLiceo.cerrar_semestre(v, "estudiar")["razon"]) == "decision_pendiente", "primero se elige el tipo de liceo")
	for r in [v.avanzar_semestre("estudiar"), v.afiliar(String(v.partidos[0])), CarreraPolitica.postular(v, "concejal"), v.estudiar("derecho", "universidad", "credito"),
			v.tomar_trabajo("vendedor"), CarreraRed.mudarse(v, "maule"), CarreraEpilogo.retirarse(v), CarreraPresidencia.ir_a_presidencia(v, "independiente"),
			CarreraPolitica.primaria(v, "alcalde"), CarreraPartido.fundar(v, "Liceo", "LIC", String((cat["partido_propio"]["orientaciones"] as Dictionary).keys()[0]))]:
		_check(not bool(r.get("ok", false)) and String(r.get("razon", "")) in ["etapa_liceo", "cargo_invalido", "sin_apoyo_partido"], "antes de los 18 nada de la vida adulta: %s" % str(r))
	_check(String(v.afiliar(String(v.partidos[0]))["razon"]) == "etapa_liceo" and String(CarreraPolitica.requisitos(v, "concejal")["razon"]) == "etapa_liceo", "no se milita ni se postula en el liceo (Ley 18.603, art. 18)")
	_check(v.entradas.is_empty(), "las acciones rechazadas no se anotan")
	jugar_liceo(v, "todo", 2412)
	_check(not CarreraLiceo.en_liceo(v) and CarreraLiceo.desde_liceo(v), "se gradúa y pasa a la vida adulta")
	_check(int(v.st["t"]) == 0 and v.edad() == 18 and v.semestre_anio() == 0, "cumple 18 con t = 0, primer semestre")
	_check(CarreraPolitica.inscripcion_abierta(v, "municipal"), "a los 18 la primera inscripción municipal está abierta")
	_check((v.st["liceo"]["notas"] as Array).size() == int(lic["semestres"]), "ocho notas en la libreta")
	_check((v.st["liceo"]["paes"] as Dictionary).has("postulacion") and not (v.st["liceo"]["ceal"] as Dictionary).is_empty(), "rindió la PAES y votó en el centro de estudiantes")
	var hist: Array = v.st["historia"]
	_check(hist.filter(func(h: Dictionary) -> bool: return h.has("e") and int(h["e"]) < 18).size() >= 12 and String(hist.filter(func(h: Dictionary) -> bool: return not h.has("e"))[0]["k"]) == "inicio", "la historia guarda la edad de cada hecho del liceo y luego el inicio adulto")
	for r in [v.avanzar_semestre("estudiar"), v.tomar_trabajo("vendedor")]:
		_check(bool(r.get("ok", false)), "a los 18 ya se puede: %s" % str(r))
	var g := v.exportar("x")
	_check(int(g["version"]) == 5 and CarreraGuardado.valido(g), "guardado versión 5 válido")
	var tipos := {}
	for e in g["entradas"]:
		tipos[String(e["tipo"])] = true
	for t in ["v_liceo_inicio", "v_liceo_decision", "v_liceo_respuesta", "v_liceo_semestre", "v_liceo_ceal", "v_paes", "v_graduar"]:
		_check(tipos.has(t), "el guardado anota %s" % t)
	var r2 := CarreraGuardado.reproducir(cat, datos["coalicion"], JSON.parse_string(JSON.stringify(g)), lic)
	_check(r2 != null and Huella.sha(r2.st) == Huella.sha(v.st), "una vida desde el liceo se reproduce exacta por JSON")
	var otra := _vida_liceo(datos, 2413, "medios")
	jugar_liceo(otra, "todo", 2412)
	_check(Huella.sha(otra.st) != Huella.sha(v.st), "otra semilla, otro liceo")
	_check(not CarreraGuardado.valido({"version": 5, "semilla": 1, "inicio": {"nombre": "a", "region": "b", "origen": "c", "desde": "kinder"}, "entradas": []}), "un «desde» desconocido se rechaza")
	_perfiles(datos)
	_preguntas(lic)
	_paes_adulto(datos)
	_datos(cat, lic)
	_vida_completa(datos)
	_convertir(datos)
	print("test_carrera_liceo: ", "OK" if _fallos == 0 else "FALLO (%d)" % _fallos)
	quit(1 if _fallos > 0 else 0)


static func bot_azar_adulto(v: CarreraVida, s: int) -> void:
	## Bot de azar para la vida desde los 18 (estudios, trabajo, partido, candidaturas, eventos, ofertas, votos y campañas).
	var g := 0
	while not v.terminada() and g < 300:
		g += 1
		var h := Huella.fnv32("%d|%d" % [s, g])
		if String(v.st["pendiente"]) != "":
			v.decidir(String(v.st["pendiente"]), h % 2)
			continue
		if not (v.st["oferta"] as Dictionary).is_empty():
			CarreraGobierno.responder(v, "aceptar" if h % 2 == 0 else "rechazar")
			continue
		if String(v.st["interpelacion"]) != "":
			var ops: Array = (v.cat["gobierno"]["interpelacion"]["opciones"] as Dictionary).keys()
			CarreraGobierno.interpelar(v, String(ops[h % ops.size()]))
			continue
		if String(v.st["votacion"]) != "":
			CarreraMandato.votar(v, String(v.st["votacion"]), ["a_favor", "en_contra", "abstencion"][h % 3])
			continue
		if CarreraPolitica.en_campana(v):
			var acc: Array = (v.cat["campana"]["acciones"] as Dictionary).keys()
			CarreraPolitica.campana(v, String(acc[h % acc.size()]))
			continue
		match h % 9:
			0: v.estudiar(["derecho", "contabilidad", "tec_enfermeria"][h % 3], ["universidad", "instituto", "cft"][h % 3], "credito")
			1: v.tomar_trabajo(String(v.cat["trabajos"][h % (v.cat["trabajos"] as Array).size()]["id"]))
			2: v.afiliar(String(v.partidos[h % v.partidos.size()]))
			3: CarreraPolitica.postular(v, ["concejal", "alcalde", "core", "diputado"][h % 4])
		var fv := v.focos_validos()
		v.avanzar_semestre(String(fv.keys()[h % fv.size()]))


static func _huella_adulta(v: CarreraVida) -> String:
	## Sin `familia` (29-dic-2026): solo anota con quién vives a partir de las mismas decisiones; todo lo demás debe seguir idéntico, y así
	## el oro de main a57d622 sigue valiendo sin regenerarlo.
	var st := v.st.duplicate()
	st.erase("familia")
	return Huella.sha({"st": st, "e": v.entradas})


func _adulto_igual(datos: Dictionary) -> void:
	## (1) Treinta y seis vidas desde los 18 (dos bots, tres orígenes, seis semillas) con la misma huella que en main a57d622.
	var partidos: Array = (datos["coalicion"] as Array).map(func(p: Dictionary) -> String: return String(p["id"]))
	var bot: GDScript = BOT_ADULTO
	var out := {}
	for s in [77, 78, 4242, 9, 31, 1001]:
		for origen in ["bajos", "medios", "altos"]:
			var v := CarreraVida.crear(datos["carrera_vida"], partidos, s, {"nombre": "Bot", "region": "valparaiso", "origen": origen})
			bot.jugar_bot(v, String(partidos[s % partidos.size()]), s % 2 == 0)
			out["bot|%d|%s" % [s, origen]] = _huella_adulta(v)
			var w := CarreraVida.crear(datos["carrera_vida"], datos["coalicion"], s, {"nombre": "Azar", "region": "metropolitana", "origen": origen})
			bot_azar_adulto(w, s)
			out["azar|%d|%s" % [s, origen]] = _huella_adulta(w)
			_check(not (w.st["flags"] as Array).any(func(f: String) -> bool: return f.begins_with("liceo_")) and not (w.st["vistos"] as Array).any(func(e: String) -> bool: return e.begins_with("eco_")), "una vida desde los 18 no ve ecos del liceo")
	if "--regenerar" in OS.get_cmdline_user_args():
		var f := FileAccess.open(ORO, FileAccess.WRITE)
		f.store_string(JSON.stringify(out, "\t", true) + "\n")
		print("oro regenerado: ", ORO)
		return
	var oro: Variant = Datos.leer_json(ORO)
	_check(oro is Dictionary and (oro as Dictionary).size() == out.size(), "el oro de las vidas desde los 18 existe")
	if oro is Dictionary:
		for k in out:
			_check(String(oro.get(k, "")) == String(out[k]), "la vida desde los 18 «%s» cambió respecto de main" % k)


func _perfiles(datos: Dictionary) -> void:
	## (4) Siete perfiles de jugador, tres orígenes y cuarenta semillas: todos se gradúan con un camino; el resumen va al informe.
	var lic: Dictionary = datos["carrera_liceo"]
	var cortes: Dictionary = lic["paes"]["cortes"]
	for perfil in PERFILES:
		var prom := 0.0
		var post: Array = []
		var alcance := 0.0
		var derecho := 0
		var ceal_ganados := 0
		var ceal_postulo := 0
		var rep := 0.0
		var red := 0.0
		var n := 0
		for origen in ["bajos", "medios", "altos"]:
			for s in range(40):
				var semilla := 500 + s * 13
				var v := _vida_liceo(datos, semilla, origen)
				var rep0 := float(v.st["reputacion"])
				var red0 := float(v.st["red"])
				jugar_liceo(v, perfil, semilla)
				n += 1
				_check(not CarreraLiceo.en_liceo(v), "%s/%s/%d se gradúa" % [perfil, origen, semilla])
				var camino := false
				for c in v.cat["carreras"]:
					for inst in c["instituciones"]:
						if String(inst) != "universidad" and String(inst) != "postgrado" and CarreraLiceoPaes.requisito_estudiar(v, String(c["id"]), String(inst)) == "":
							camino = true
				_check(camino and v.requisito_trabajo("vendedor") == "", "%s/%s/%d tiene instituto, centro técnico o trabajo" % [perfil, origen, semilla])
				prom += CarreraLiceo.promedio(v)
				post.append(int(v.st["liceo"]["paes"]["postulacion"]))
				for k in cortes:
					if CarreraLiceoPaes.requisito_estudiar(v, String(k), "universidad") == "":
						alcance += 1.0
				derecho += 1 if CarreraLiceoPaes.requisito_estudiar(v, "derecho", "universidad") == "" else 0
				if String(v.st["liceo"]["ceal"].get("rol", "")) == "postular":
					ceal_postulo += 1
					ceal_ganados += 1 if bool(v.st["liceo"]["ceal"]["gano"]) else 0
				rep += float(v.st["reputacion"]) - rep0
				red += float(v.st["red"]) - red0
		post.sort()
		print("perfil %-13s promedio %s · postulación mediana %d · carreras %s de %d · Derecho %d %% · centro de estudiantes %s · reputación %s y red %s" % [perfil,
			str(snappedf(prom / n, 0.1)), int(post[post.size() / 2]), str(snappedf(alcance / n, 0.1)), cortes.size(), roundi(100.0 * derecho / n),
			("%d %%" % roundi(100.0 * ceal_ganados / ceal_postulo)) if ceal_postulo > 0 else "no postula", str(snappedf(rep / n, 0.1)), str(snappedf(red / n, 0.1))])
		if perfil == "estudioso":
			_check(derecho * 2 > n, "estudiar y responder bien abre Derecho a la mayoría (%d de %d)" % [derecho, n])
		if perfil == "estudia_mitad":
			_check(derecho * 10 >= n * 6 and derecho * 20 <= n * 19, "estudiar mucho y responder la mitad abre Derecho cerca de 8 de cada 10 veces (%d de %d)" % [derecho, n])
		if perfil == "flojo_falla":
			_check(derecho == 0, "sin esfuerzo no se entra a Derecho")
		if perfil == "politico":
			_check(ceal_ganados * 2 > ceal_postulo and rep > 0.0, "volcarse a la política gana el centro de estudiantes y suma reputación")


func _preguntas(lic: Dictionary) -> void:
	## (6) Cada pregunta: 4 opciones distintas, una correcta y su explicación; las lecturas tienen sus tres preguntas.
	var ids := {}
	for q in lic["preguntas"]:
		var ops: Array = q["opciones"]
		var distintas := {}
		for o in ops:
			distintas[String(o)] = true
		_check(ops.size() == 4 and distintas.size() == 4, "la pregunta %s tiene 4 opciones distintas" % q["id"])
		_check(int(q["correcta"]) >= 0 and int(q["correcta"]) < ops.size() and String(q["explica"]) != "", "la pregunta %s tiene una correcta y su explicación" % q["id"])
		_check(not ids.has(String(q["id"])), "el id %s no se repite" % q["id"])
		ids[String(q["id"])] = true
	for lec in lic["lecturas"]:
		_check((lic["preguntas"] as Array).filter(func(q: Dictionary) -> bool: return String(q.get("lectura", "")) == lec).size() == int(lic["paes"]["preguntas_por_prueba"]), "la lectura %s tiene sus preguntas" % lec)
	var datos := Datos.cargar_todo()
	for s in range(40):
		var v := _vida_liceo(datos, 9000 + s, ["bajos", "medios", "altos"][s % 3])
		jugar_liceo(v, PERFILES[s % PERFILES.size()], 9000 + s)
		var usadas: Array = v.st["liceo"]["preguntas"]
		var vistas := {}
		for id in usadas:
			vistas[String(id)] = true
		_check(vistas.size() == usadas.size(), "semilla %d: ninguna pregunta se repite en la vida" % (9000 + s))
		_check((v.st["liceo"]["paes"]["preguntas"] as Array).size() == 3 * int(lic["paes"]["preguntas_por_prueba"]), "semilla %d: la PAES tiene sus nueve preguntas" % (9000 + s))
		var areas := {}
		for e in v.entradas:
			if String(e["tipo"]) == "v_liceo_respuesta" and not (v.st["liceo"]["paes"]["preguntas"] as Array).has(String(e["pregunta"])):
				var a := String(CarreraLiceoPaes.pregunta(v, String(e["pregunta"]))["area"])
				areas[a] = int(areas.get(a, 0)) + 1
		_check(areas.values().all(func(x: int) -> bool: return x <= int(lic["clase_max_por_area"])), "semilla %d: a lo más dos preguntas en clase por área (%s)" % [9000 + s, areas])


func _paes_adulto(datos: Dictionary) -> void:
	## La PAES con 18: la universidad la pide (mínimo, corte, vigencia de 4 semestres), el instituto no, y «Preparar la PAES otra vez» mejora.
	var v := _vida_liceo(datos, 77, "bajos")
	jugar_liceo(v, "flojo_falla", 77)
	var paes: Dictionary = v.st["liceo"]["paes"]
	_check(CarreraLiceoPaes.requisito_estudiar(v, "derecho", "universidad") in ["paes_minimo", "paes_corte"], "con poco puntaje no entra a Derecho (%s, %d)" % [CarreraLiceoPaes.requisito_estudiar(v, "derecho", "universidad"), int(paes["postulacion"])])
	_check(String(v.estudiar("derecho", "universidad", "gratuidad")["razon"]) in ["paes_minimo", "paes_corte"], "estudiar revisa la PAES")
	_check(v.focos_validos().has("preparar_paes"), "aparece «Preparar la PAES otra vez»")
	var antes := int(paes["postulacion"])
	v.avanzar_semestre("preparar_paes")
	_check(int(paes["intentos"]) == 2 and int(paes["postulacion"]) >= antes, "la rinde otra vez y se queda con el mejor puntaje (%d → %d)" % [antes, int(paes["postulacion"])])
	_check(bool(v.estudiar("contabilidad", "instituto", "gratuidad")["ok"]), "un instituto pide solo la licencia de enseñanza media")
	var w := _vida_liceo(datos, 78, "medios")
	jugar_liceo(w, "estudioso", 78)
	var guardia := 0
	while int(w.st["t"]) < int(datos["carrera_liceo"]["paes"]["vigencia_semestres"]) and guardia < 20:
		guardia += 1
		if String(w.st["pendiente"]) != "":
			w.decidir(String(w.st["pendiente"]), 0)
		else:
			w.avanzar_semestre("descansar")
	_check(String(w.estudiar("derecho", "universidad", "gratuidad").get("razon", "")) == "paes_faltante", "el puntaje dura 4 semestres")
	var hijo := CarreraVida.crear(datos["carrera_vida"], datos["coalicion"], 5, {"nombre": "Adulto", "region": "maule", "origen": "medios"})
	_check(bool(hijo.estudiar("derecho", "universidad", "credito")["ok"]) and not hijo.focos_validos().has("preparar_paes"), "la Carrera a los 18 no pide PAES")


func _datos(cat: Dictionary, lic: Dictionary) -> void:
	## Cuidados del diseño (§4 y §9): ecos con marca, al final, que cuestan a lo más 2 de reputación; las marcas nunca son lastres ni esqueletos.
	var ecos: Array = (cat["eventos"] as Array).filter(func(e: Dictionary) -> bool: return String(e["id"]).begins_with("eco_"))
	_check(ecos.size() == 14 and String((cat["eventos"] as Array)[59]["id"]).begins_with("eco_"), "los 14 ecos van al final de los eventos de la vida")
	for e in ecos:
		_check(String(e["cuando"].get("flag", "")).begins_with("liceo_"), "el eco %s pide una marca del liceo" % e["id"])
		for o in e["opciones"]:
			_check(float(o["efectos"].get("reputacion", 0.0)) >= -2.0, "el eco %s cuesta a lo más 2 de reputación" % e["id"])
	var marcas := {}
	for e in lic["eventos"]:
		for o in e["opciones"]:
			if o.has("flag"):
				marcas[String(o["flag"])] = true
	for f in marcas.keys() + [String(lic["ceal"]["gana"]["flag"]), String(lic["ceal"]["pierde"]["flag"])]:
		_check(not (cat["lastres"] as Dictionary).has(f) and not (cat["herencia"]["esqueletos"] as Dictionary).has(f), "la marca %s no es lastre ni esqueleto" % f)
	_check(not bool(lic["a_los_18"]["marcas_a_esqueletos"]), "las marcas del liceo no pasan a la partida presidencial")
	_check((cat["logros"] as Array).any(func(l: Dictionary) -> bool: return String(l["id"]) == "vida_sala_moneda"), "los logros del liceo entran a la colección de la vida")


func _vida_completa(datos: Dictionary) -> void:
	## Del liceo a La Moneda: los ecos del pasado aparecen de adulto, los logros del liceo se cumplen y el rival es el del patio.
	var bot: GDScript = BOT_ADULTO
	var ecos := 0
	var ceal := 0
	var reencuentros := 0
	for s in range(12):
		var v := _vida_liceo(datos, 3100 + s, ["bajos", "medios", "altos"][s % 3])
		jugar_liceo(v, "politico", 3100 + s)
		var nombre_rival := CarreraRed.nombre_persona(v, "rival")
		bot.jugar_bot(v, String(v.partidos[s % v.partidos.size()]), true)
		ecos += (v.st["vistos"] as Array).filter(func(e: String) -> bool: return e.begins_with("eco_")).size()
		var r := CarreraEpilogo.resumen(v)
		_check(bool(r.get("desde_liceo", false)) and r.has("paes"), "el resumen de la vida sabe que empezó en el liceo")
		if bool(r["liceo_ceal"]):
			ceal += 1
			_check(CarreraEpilogo.logros(r, datos["carrera_vida"]).has("vida_ceal"), "ganar el centro de estudiantes da su logro")
		if not (v.st["rival"] as Dictionary).is_empty():
			reencuentros += 1
			_check(String(v.st["rival"]["nombre"]) == nombre_rival, "el rival adulto es quien enfrentaste en el liceo")
		_check(CarreraEpilogo.logros(CarreraEpilogo.con_gobierno(r, "fin_mandato"), datos["carrera_vida"]).has("vida_sala_moneda") == (String(v.st["fin"]) == "presidencia"), "«De la sala a La Moneda» al gobernar")
	print("vidas desde el liceo: %d ecos vistos en 12 vidas, %d centros de estudiantes ganados, %d rivales del patio" % [ecos, ceal, reencuentros])
	_check(ecos >= 6 and ceal >= 3 and reencuentros >= 6, "el pasado vuelve: ecos, logros y rival")


func _convertir(datos: Dictionary) -> void:
	## (8) Una carrera guardada a medias con la versión anterior (3, datos de main 0a859c2) se convierte: cada entrada vuelve a
	## aplicarse; si una ya no calza (un evento que no llegó), se descarta como antes.
	var g: Dictionary = Datos.leer_json("res://tests/fixtures/carrera_v3.json")
	_check(String(g["huella"]) != FlujoCarrera.huella(datos), "la carrera guardada es de otros datos")
	var v := CarreraGuardado.reproducir(datos["carrera_vida"], datos["coalicion"], g, datos["carrera_liceo"], true)
	_check(v != null and v.entradas.size() == (g["entradas"] as Array).size(), "la carrera de la versión 3 se convierte entera")
	var g2 := g.duplicate(true)
	for e in g2["entradas"]:
		if String(e["tipo"]) == "v_decision":
			e["evento"] = "no_existe"
			break
	_check(CarreraGuardado.reproducir(datos["carrera_vida"], datos["coalicion"], g2, datos["carrera_liceo"], true) == null, "una entrada que no calza la descarta")
	# Versión 4 (salida de La Moneda, §R23; datos de main 87c1f05): se convierte entera y su estado queda igual al guardado en main.
	var g4: Dictionary = Datos.leer_json("res://tests/fixtures/carrera_v4.json")
	_check(int(g4["version"]) == 4 and String(g4["huella"]) != FlujoCarrera.huella(datos), "la carrera de la versión 4 es de otros datos")
	var v4 := CarreraGuardado.reproducir(datos["carrera_vida"], datos["coalicion"], g4, datos["carrera_liceo"], true)
	_check(v4 != null and v4.entradas.size() == (g4["entradas"] as Array).size() and CarreraMoneda.activa(v4), "la carrera de la versión 4 (vuelta de La Moneda) se convierte entera")
	_check(v4 != null and int(v4.exportar("x")["version"]) == 5, "al guardarla queda en la versión 5")

