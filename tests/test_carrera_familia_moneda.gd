extends SceneTree
## La familia y los estudios de tu Carrera llegan a La Moneda (docs/DECISIONES.md § «La familia de tu Carrera llega a La Moneda», entradas
## 8, 12 y 53 del registro de contenido perdido): (a) datos: nombres, ganchos y eventos con «reglas»; (b) cada decisión de la Carrera deja la
## familia que corresponde (pareja e hija, sin pareja, separado, tus padres contigo) y así llega al partido; (c) una vida guardada antes
## (sin «reglas» ni familia) carga, sortea lo mismo que sin los eventos nuevos y se le supone la familia de su historia; (d) de noche salen
## solo quienes existen, con su nombre, su papel y su cara, y las escenas que calzan con su edad y su casa; (e) sin Carrera, las escenas
## nuevas no salen (salvo la promesa rota, que vuelve semanas después en toda partida); (f) ningún texto queda con marcadores «{» en español
## ni en inglés, para cada familia posible; (g) los puntos de habilidad, con su tope; (h) replay e instantánea iguales; (i) datos raros fuera.

var _fallos := 0
var _d: Dictionary
var _coal: Array


func _check(c: bool, msg: String) -> void:
	if not c:
		print("FALLO CARRERA FAMILIA: ", msg)
		_fallos += 1


func _init() -> void:
	_correr.call_deferred()  # como test_i18n: cambiar de idioma antes del primer cuadro aborta Godot al salir


func _correr() -> void:
	_d = Datos.cargar_todo()
	_coal = _d["coalicion"]
	_datos()
	_casado_con_hija()
	_otras_casas()
	_vida_de_antes()
	_sin_carrera()
	_textos()
	_puntos()
	_replay()
	_raros()
	await _interfaz()
	print("test_carrera_familia_moneda: ", "OK" if _fallos == 0 else "%d fallos" % _fallos)
	quit(1 if _fallos > 0 else 0)


# ---------------------------------------------------------------- ayudas
func _vida(semilla: int, nueva: bool = true) -> CarreraVida:
	var ini := {"nombre": "Alex Soto Rivas", "region": "maule", "origen": "medios"}
	if nueva:
		ini["reglas"] = CarreraFamilia.REGLAS
	return CarreraVida.crear(_d["carrera_vida"], _coal, semilla, ini)


func _decide(v: CarreraVida, id: String, idx: int, edad: int) -> void:
	## La decisión `idx` del evento `id` a esa edad (se deja pendiente a mano: aquí importa lo que cambia, no el sorteo).
	v.st["t"] = (edad - int(v.cat["edad_inicio"])) * int(v.cat["semestres_por_anio"])
	v.st["pendiente"] = id
	_check(bool(CarreraEventos.decidir(v, id, idx)["ok"]), "se decide «%s»" % id)


func _semilla_hijo(fem: bool) -> int:
	for s in range(500, 600):
		if bool(CarreraFamilia.persona(_vida(s), "hijo")["fem"]) == fem:
			return s
	return -1


func _partido(vida: Dictionary) -> Dictionary:
	var p := GeneradorPartido.construir_partido_afiliado("existente", _coal[0], "X", "X", "valparaiso", [], _d["ideologia"], _d["leyes"]["afiliacion"])
	p["vida"] = vida
	return p


func _gob(vida: Dictionary, hasta: int = 4) -> MotorTurno:
	## Un gobierno con esa vida en el partido, en la semana `hasta`.
	var m := AyudaV2.gobierno(_d, 811)
	m.estado.partido = EstadoSimulacion.normalizar(_partido(vida)) if not vida.is_empty() else {}
	m.estado.extra.erase("noche")
	while m.estado.turno_actual < hasta:
		for k in ["aprobacion", "cohesion", "capital", "fiscal"]:
			m.estado.indicadores[k] = maxf(m.estado.ind(k), 50.0)
		m.terminar_turno()
	return m


func _fam(roles: Array, separado := false, padres := "", tensa := 0, edad := 12, fem := true) -> Dictionary:
	var x := {}
	for r in roles:
		x[r] = {"nombre": {"pareja": "Valeria", "hijo": "Antonia" if fem else "Diego", "madre": "Olga", "amistad": "Rocío" if fem else "Martín"}[r], "fem": fem or r == "madre"}
	if x.has("hijo"):
		x["hijo"]["edad"] = edad
	return {"familia": {"roles": x, "separado": separado, "padres": padres, "tensa": tensa}}


func _elegibles(m: MotorTurno) -> Dictionary:
	## {escena: protagonista} de las escenas de familia que hoy podrían ofrecerse, sin mirar lo ya visto.
	var n := m.mod.noche
	var st := n._st()
	var out := {}
	for e in NocheEscenas.todas(n.cfg()):
		if NocheEscenas.grupo(String(e["quien"])) != "familia" or bool(e.get("cola", false)):
			continue
		var x := {"id": String(e["id"]), "quien": String(e["quien"]), "si": e.get("si", []), "repite": true}
		var pj := NocheEscenas._candidata(m, n, st, x, m.eventos.semana_abs(), {})
		if pj != "":
			out[String(e["id"])] = pj
	return out


# ---------------------------------------------------------------- pruebas
func _datos() -> void:
	var f: Dictionary = _d["carrera_vida"]["familia"]
	for k in ["nombres_fem", "nombres_masc", "nombres_madre"]:
		var vistos := {}
		for x in f[k]:
			vistos[x] = true
		_check(vistos.size() == (f[k] as Array).size() and vistos.size() >= 4, "%s: al menos cuatro nombres, sin repetir (cuatro papeles)" % k)
	var claves := {}
	for e in _d["carrera_vida"]["eventos"]:
		for o in e["opciones"]:
			if o.has("familia"):
				claves[String(o["familia"])] = true
	for k in ["pareja", "hijo", "hijo_antes", "separacion", "padres_contigo", "padres_residencia"]:
		_check(claves.has(k), "alguna decisión cambia tu familia con «%s»" % k)
	for flag in ["cuidas_padres", "familia_tensa", "ausente"]:
		_check((_d["carrera_vida"]["eventos"] as Array).any(func(e: Dictionary) -> bool: return int(e.get("reglas", 1)) == 2 and String(e["cuando"].get("flag", "")) == flag),
			"«%s» tiene continuación en la Carrera" % flag)
	var es: Dictionary = FichasPersonajes.lineas_es()["noche"]["escenas"]
	var en: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/i18n/en/lineas_personajes.json"))["textos"]
	for e in _d["leyes"]["noche_moneda"]["escenas_carrera"] + [{"id": "f_promesa_casa", "op": [0, 0, 0]}]:
		var n := (e["op"] as Array).size()
		_check(es.has(e["id"]) and (es[e["id"]]["op"] as Array).size() == n and (es[e["id"]]["res"] as Array).size() == n, "%s tiene sus textos" % e["id"])
		for k in ["titulo", "texto", "op.%d" % (n - 1), "res.%d" % (n - 1)]:
			_check(en.has("noche.escenas.%s.%s" % [e["id"], k]), "%s.%s está en inglés" % [e["id"], k])
	var v := _vida(77)
	var nombres := {}
	for r in CarreraFamilia.ROLES:
		var p := CarreraFamilia.persona(v, r)
		_check(p == CarreraFamilia.persona(_vida(77), r), "%s: la misma persona para la misma semilla" % r)
		nombres[p["nombre"]] = true
	_check(nombres.size() == CarreraFamilia.ROLES.size(), "nadie de tu familia se llama igual")


func _casado_con_hija() -> void:
	var v := _vida(_semilla_hijo(true))
	_decide(v, "pareja", 0, 28)
	_check(CarreraEventos.cumple(v, {"hijo_edad_min": 0}) == false, "sin hijos, la condición de edad no se cumple")
	_decide(v, "hijo", 1, 30)
	_decide(v, "padres_mayores", 0, 34)
	_check(not CarreraEventos.cumple(v, {"hijo_edad_min": 5}), "con 4 años todavía no hay presentación del colegio")
	v.st["t"] = int(v.st["t"]) + 2
	_check(CarreraEventos.cumple(v, {"hijo_edad_min": 5}), "con 5 años, sí")
	var h := CarreraFamilia.herencia(v)
	_check((h["roles"] as Dictionary).keys() == ["pareja", "hijo", "madre"] and not bool(h["separado"]) and String(h["padres"]) == "contigo", "casado con hija y tus padres en casa (%s)" % str(h))
	_check(bool(h["roles"]["hijo"]["fem"]) and int(h["roles"]["hijo"]["edad"]) == 5, "la hija llega con su edad")
	for id in ["pareja", "hijo", "padres_mayores"]:
		_check(not CarreraTextos.evento_txt(v, id, "texto").contains("{"), "«%s» con su nombre" % id)
	for x in v.st["historia"]:
		_check(not CarreraTextos.linea_historia(v, _d, x).contains("{"), "«Tu historia» con nombres: %s" % CarreraTextos.linea_historia(v, _d, x))
	var m := _gob({"familia": h})
	_check(NocheFamilia.roles(m) == (["pareja", "hijo", "madre"] as Array[String]), "de noche te esperan los tres")
	_check(String(NocheTextos.persona(m, "hijo")["nombre"]) == String(h["roles"]["hijo"]["nombre"]) and String(NocheTextos.persona(m, "hijo")["cargo"]) == "Tu hija", "«Tu hija», con su nombre")
	_check(int(RostroRasgos.calcular("x", NocheTextos.persona(m, "hijo")["pistas"], 0)["fem"]) == 1, "su cara es la de una niña")
	_check(is_equal_approx(m.mod.noche.cercania("madre"), 75.0), "tu madre vive contigo: empieza más cerca (%.0f)" % m.mod.noche.cercania("madre"))
	var el := _elegibles(m)
	_check(el.has("f_hijo_dibujo") and not el.has("f_hijo_acto") and not el.has("f_hijo_redes"), "con 5 años dibuja; todavía no opina en redes (%s)" % str(el.keys()))
	_check(el.has("f_padres_casa") and not el.has("f_madre_control") and not el.has("f_madre_recortes"), "tu madre en casa no llama por teléfono ni viene a conocer la residencia")
	m.mod.noche._st()["fam"]["hijo"] = 5.0
	_check(NocheEscenas.quien(m, m.mod.noche, m.mod.noche._st(), "familia_lejos", m.eventos.semana_abs(), {}) == "", "una niña no sale en la revista")
	_check(int(NocheFamilia.edad_hijo(m, 52 * 3, m.mod.noche.cfg())) == 8, "en tres años de gobierno crece")


func _otras_casas() -> void:
	# Sin pareja
	var sola := _vida(901)
	_decide(sola, "pareja", 1, 30)
	sola.st["t"] = 40
	var h := CarreraFamilia.herencia(sola)
	_check((h["roles"] as Dictionary).keys() == ["madre", "amistad"] and int(h["tensa"]) == 0, "sin pareja te esperan tu madre y una amistad (%s)" % str(h["roles"].keys()))
	var m := _gob({"familia": h})
	_check(String(NocheTextos.papel(m, "amistad")) in ["Tu amiga de siempre", "Tu amigo de siempre"], "la amistad tiene papel")
	var el := _elegibles(m)
	_check(el.has("f_amistad_visita") and not el.values().has("pareja") and not el.values().has("hijo"), "nadie que no existe te busca (%s)" % str(el))
	# Separado, después de una promesa rota
	var sep := _vida(902)
	_decide(sep, "pareja", 0, 26)
	_decide(sep, "hijo", 0, 27)
	_decide(sep, "hijo_tiempo", 1, 33)
	_check(int(CarreraFamilia.herencia(sep)["tensa"]) == 1, "faltar a la presentación deja la casa algo tensa")
	_decide(sep, "reclamo_familiar", 1, 34)
	_check(int(CarreraFamilia.herencia(sep)["tensa"]) == 2 and CarreraEventos.cumple(sep, sep.evento("promesa_cobrada")["cuando"]), "prometer y seguir igual pesa más, y te la cobran")
	var tensa := _gob({"familia": CarreraFamilia.herencia(sep)})
	_check(tensa.mod.noche.cercania("pareja") < float(tensa.mod.noche.cfg()["familia"]["inicial"]["pareja"]), "la pareja llega más lejos a La Moneda")
	_decide(sep, "separacion", 0, 36)
	h = CarreraFamilia.herencia(sep)
	_check(bool(h["separado"]) and not h["roles"].has("pareja") and h["roles"].has("hijo") and h["roles"].has("amistad"), "separado: sin pareja, con tu hija o hijo (%s)" % str(h))
	_check(CarreraTextos.evento_txt(sep, "separacion", "texto").begins_with(String(sep.st["familia"]["ex"]["nombre"])), "la historia sigue nombrando a tu expareja")
	m = _gob({"familia": h})
	_check(_elegibles(m).has("f_separado"), "separado: la semana contigo")
	# La promesa cumplida cierra el asunto
	var ok := _vida(903)
	ok.st["flags"].append_array(["familia", "familia_tensa"])
	ok.st["familia"]["pareja"] = CarreraFamilia.persona(ok, "pareja")
	_decide(ok, "promesa_cobrada", 0, 35)
	_check(int(CarreraFamilia.herencia(ok)["tensa"]) == 0 and not CarreraEventos.cumple(ok, ok.evento("separacion")["cuando"]), "cumplir la promesa evita la separación")
	# Residencia, y una edad en que tu madre ya no está
	var res := _vida(904)
	_decide(res, "padres_mayores", 1, 40)
	h = CarreraFamilia.herencia(res)
	el = _elegibles(_gob({"familia": h}))
	_check(String(h["padres"]) == "residencia" and el.has("f_madre_control") and not el.has("f_madre_recortes") and not el.has("f_padres_casa"), "desde una residencia te llama, pero no te invita a su casa")
	res.st["t"] = 100
	_check(CarreraFamilia.herencia(res)["roles"].has("madre"), "a los 68 sigue, porque cuidas de tus padres")
	res.st["t"] = 106
	h = CarreraFamilia.herencia(res)
	_check(not h["roles"].has("madre") and String(h["padres"]) == "", "a los 71 tu madre ya no está")
	# Sexo de cada quien: nunca sale del de quien juega (no existe en la vida) y hay de los dos
	var fems := {}
	for s in range(40):
		fems[bool(CarreraFamilia.persona(_vida(s), "pareja")["fem"])] = true
	_check(fems.size() == 2, "hay parejas mujeres y hombres")


func _vida_de_antes() -> void:
	var de_antes: Dictionary = (_d["carrera_vida"] as Dictionary).duplicate(true)
	de_antes["eventos"] = (de_antes["eventos"] as Array).filter(func(e: Dictionary) -> bool: return not e.has("reglas"))
	for e in de_antes["eventos"]:
		(e["cuando"] as Dictionary).erase("hijo_edad_min")
		(e["cuando"] as Dictionary).erase("hijo_edad_max")
	var otro_cargo: GDScript = load("res://tests/test_otro_cargo.gd")
	var con_familia := 0
	for s in range(20, 32):
		var ini := {"nombre": "Rut Vidal", "region": "biobio", "origen": "bajos"}
		var a := CarreraVida.crear(_d["carrera_vida"], _coal, s, ini)
		var b := CarreraVida.crear(de_antes, _coal, s, ini)
		for _i in range(36):
			otro_cargo.avanzar(a)
			otro_cargo.avanzar(b)
		_check(JSON.stringify(a.st) == JSON.stringify(b.st), "semilla %d: una vida sin «reglas» sortea lo mismo que sin los eventos nuevos" % s)
		var g: Variant = JSON.parse_string(JSON.stringify(a.exportar("x")))
		_check(not (g["inicio"] as Dictionary).has("reglas") and CarreraGuardado.valido(g), "semilla %d: el guardado de antes es válido" % s)
		var r := CarreraGuardado.reproducir(_d["carrera_vida"], _coal, g)
		_check(r != null and JSON.stringify(r.st) == JSON.stringify(a.st), "semilla %d: y se reproduce igual" % s)
		var fam: Dictionary = a.st["familia"].duplicate(true)
		con_familia += 0 if (fam["hijo"] as Dictionary).is_empty() else 1
		CarreraFamilia.rehacer(a)
		_check(JSON.stringify(a.st["familia"]) == JSON.stringify(fam), "semilla %d: desde «Tu historia» sale la misma familia" % s)
	_check(con_familia > 0, "alguna de esas vidas tuvo hijos")
	var vieja := _vida(31, false)
	_decide(vieja, "pareja", 0, 28)
	_decide(vieja, "hijo_tiempo", 0, 30)
	_check(CarreraFamilia.edad_hijo(vieja) == int(_d["carrera_vida"]["familia"]["edad_hijo_antes"]), "si ya iba al colegio, ya había nacido")
	for x in [0, 3, 1.5, "2", null]:
		_check(not CarreraGuardado.valido({"version": 5, "semilla": 1, "inicio": {"nombre": "a", "region": "b", "origen": "c", "reglas": x}, "entradas": []}), "«reglas» %s se rechaza" % str(x))


func _sin_carrera() -> void:
	var m := _gob({}, 24)
	var n := m.mod.noche
	_check(NocheFamilia.roles(m) == NocheFamilia.SIEMPRE and String(NocheTextos.persona(m, "hijo")["nombre"]) == "Tomás" and String(NocheTextos.papel(m, "hijo")) == "Tu hijo", "sin Carrera, la familia de siempre")
	var ini: Dictionary = n.cfg()["familia"]["inicial"]
	_check(JSON.stringify(NocheFamilia.inicial(m, n.cfg())) == JSON.stringify(ini), "y con la cercanía de siempre")
	var el := _elegibles(m)
	for e in n.cfg()["escenas_carrera"]:
		_check(not el.has(String(e["id"])), "sin Carrera no sale «%s»" % e["id"])
	for id in ["f_hijo_acto", "f_hijo_redes", "f_madre_control"]:
		_check(el.has(id), "sin Carrera sigue saliendo «%s»" % id)
	# La promesa rota vuelve, en toda partida
	var st := n._st()
	var sem := m.eventos.semana_abs()
	st["ult"] = sem
	st["resp"] = -1
	n._cache = {"k": "%d:%d" % [int(st["ciclo"]), sem], "of": {"sem": sem, "esc": "f_domingo", "pj": "pareja"}}
	_check(NocheTextos.escena(m, "f_domingo", "pareja")["pistas"][1].contains("Se recordará"), "la respuesta avisa que se recordará")
	var r := n.elegir(1)
	_check(bool(r["secuela"]) and (st["mar"] as Dictionary).has("promesa_rota_casa"), "romper la promesa del domingo queda anotado")
	var en := -1
	for i in range(1, 12):
		m.terminar_turno()
		if String(n.oferta().get("esc", "")) == "f_promesa_casa":
			en = i
			break
	_check(en >= 6, "y vuelve semanas después (%d)" % en)
	_check(String(n.oferta().get("pj", "")) == "pareja", "quien te la cobra es tu pareja")


func _textos() -> void:
	## Para cada familia posible y en los dos idiomas: cada escena, respuesta y secuela con su protagonista, sin marcadores ni nombres vacíos.
	var esc: Dictionary = FichasPersonajes.lineas_es()["noche"]["escenas"]
	for e in NocheEscenas.todas(_d["leyes"]["noche_moneda"]):
		var crudo := JSON.stringify(esc[String(e["id"])])
		for r in ["pareja", "hijo", "madre"]:
			_check(not crudo.contains("{%s}" % r) or String(e["quien"]) == r, "%s nombra a {%s} sin ser su escena" % [e["id"], r])
		if String(e["quien"]) in ["pareja", "hijo", "amistad"]:
			for x in ["él ", "ella ", "el hijo de", "la hija de", "presidente", "presidenta", " los dos"]:
				_check(not crudo.contains(x), "%s supone el género de alguien («%s»)" % [e["id"], x])
	var casos := [{}, _fam(["pareja", "hijo", "madre"], false, "contigo", 0, 5), _fam(["madre", "amistad"]), _fam(["hijo", "madre", "amistad"], true, "", 2, 12, false),
		_fam(["pareja"], false, "", 1), _fam(["amistad"], true), _fam(["pareja", "hijo"], false, "", 0, 27), _fam(["pareja", "hijo", "madre"], false, "residencia", 1, 17, false)]
	for idioma in ["es", "en"]:
		Idioma.aplicar(idioma)
		for i in range(casos.size()):
			var m := _gob(casos[i], 4)
			var roles := NocheFamilia.roles(m)
			for e in NocheEscenas.todas(m.mod.noche.cfg()):
				var q := String(e["quien"])
				var pjs: Array = roles if q.begins_with("familia_") else ([q] if roles.has(q) else [])
				for pj in pjs:
					var t := NocheTextos.escena(m, String(e["id"]), pj)
					var todo: Array = [t["titulo"], t["texto"]] + t["ops"] + t["pistas"]
					for o in range((t["ops"] as Array).size()):
						todo.append(NocheTextos.respuesta(m, String(e["id"]), o, pj, {}))
					for x in todo:
						_check(not String(x).contains("{") and not String(x).contains("  ") and not String(x).begins_with(" ") and String(x) != "", "[%s, familia %d] %s: «%s»" % [idioma, i, e["id"], x])
			for r in roles:
				var p := NocheTextos.persona(m, r)
				_check(String(p["nombre"]) != "" and String(p["cargo"]) != "", "[%s, familia %d] %s con nombre y papel" % [idioma, i, r])
				for k in ["familia_prensa", "familia_calma"]:
					_check(not NocheTextos.secuela(m, {"k": k, "pj": r}).contains("{"), "[%s] secuela %s llena" % [idioma, k])
			m.cerrar()
	var v := _vida(5)
	v.st["familia"]["pareja"] = CarreraFamilia.persona(v, "pareja")
	for e in v.cat["eventos"]:
		if e.has("reglas") or e["opciones"].any(func(o: Dictionary) -> bool: return o.has("familia")):
			for campo in ["titulo", "texto"]:
				var x := CarreraTextos.evento_txt(v, String(e["id"]), campo)
				_check(not x.contains("{") and x != String(e[campo]), "[en] evento %s.%s traducido y lleno: %s" % [e["id"], campo, x])
	Idioma.aplicar("es")


func _puntos() -> void:
	var leyes: Dictionary = (_d["leyes"] as Dictionary).duplicate(true)
	var tope := int(leyes["puntos_habilidad"]["tope_carrera"])
	leyes["puntos_habilidad"]["tope_carrera"] = 99
	var v := _vida(1)
	_check(CarreraHerencia.puntos_habilidad(v, leyes) == 0, "sin estudios ni cargos, nada")
	v.st["titulos"].append({"carrera": "derecho", "institucion": "universidad"})
	var con_titulo := CarreraHerencia.puntos_habilidad(v, leyes)
	v.st["hitos"]["laboral"] = 2
	var con_trabajo := CarreraHerencia.puntos_habilidad(v, leyes)
	v.st["cargos"].append({"cargo": "senador"})
	v.st["titulos"].append({"carrera": "magister_politicas", "institucion": "postgrado"})
	var completa := CarreraHerencia.puntos_habilidad(v, leyes)
	_check(con_titulo >= 1 and con_trabajo > con_titulo and completa > con_trabajo, "estudiar, trabajar y tener un cargo suman (%d, %d, %d)" % [con_titulo, con_trabajo, completa])
	_check(CarreraHerencia.puntos_habilidad(v, _d["leyes"]) == tope and tope < completa, "con tope (%d)" % tope)
	var m := Partida.crear(_d, 99, _partido({"habilidad": 50}))
	_check(m.mod.habilidad.puntos_externos("carrera") == tope and m.mod.habilidad.disponibles() == tope, "la partida empieza con los puntos, con el tope vigente aunque el partido traiga más")
	var sin := Partida.crear(_d, 99, _partido({}))
	_check(sin.mod.habilidad.disponibles() == 0 and not sin.estado.extra.has("habilidad"), "sin puntos, el estado es el de siempre")
	m.cerrar()
	sin.cerrar()


func _replay() -> void:
	## Una vida jugada de verdad llega a La Moneda; noches, puntos y familia se reproducen igual, también desde la instantánea.
	var bot: GDScript = load("res://tests/test_carrera_vida.gd")
	var v := _vida(77)
	bot.jugar_bot(v, String(_coal[0]["id"]), true)
	_check(String(v.st["fin"]) == "presidencia", "la vida llega a la candidatura")
	var g: Variant = JSON.parse_string(JSON.stringify(v.exportar("x")))
	var rv := CarreraGuardado.reproducir(_d["carrera_vida"], _coal, g)
	_check(CarreraGuardado.valido(g) and rv != null and JSON.stringify(rv.st) == JSON.stringify(v.st), "la vida con familia se reproduce igual")
	var res := CarreraPresidencia.resumen_presidencial(v, _d["leyes"])
	_check(int(res["vida"]["habilidad"]) > 0 and not (res["vida"]["familia"] as Dictionary).is_empty(), "el resumen lleva los puntos y la familia")
	var huella := Datos.huella(_d)
	var m: MotorTurno = null
	var rng := RandomNumberGenerator.new()
	for s in range(8800, 8840):
		rng.seed = s
		var p := GeneradorPartido.construir_partido_afiliado("existente", _coal[0], "X", "X", "valparaiso", [], _d["ideologia"], _d["leyes"]["afiliacion"])
		MotorPersonaje.crear(p, res["personaje"], _d["leyes"])
		CarreraPresidencia.aplicar_a_partido(p, res)
		_check(ValidarGuardado.partido_valido(p), "el partido con la vida es válido")
		var x := Partida.crear(_d, s, p)
		Bots.jugar_previa(x)
		for _i in range(int(_d["leyes"]["hemiciclo"]["semanas_campana"])):
			Bots.jugar_turno(x, "humano", rng)
			x.terminar_turno()
		if Bots.elegir(x, _d, "humano", rng) and x.estado.etapa == "gobierno":
			m = x
			break
		x.cerrar()
	_check(m != null, "llega al gobierno para el replay")
	if m == null:
		return
	var hechas := 0
	for _i in range(45):
		if m.estado.etapa != "gobierno":
			break
		var of := m.mod.noche.oferta()
		if not of.is_empty():
			hechas += 1 if bool(m.mod.noche.elegir(hechas % (m.mod.noche.escena(String(of["esc"]))["op"] as Array).size())["ok"]) else 0
		Bots.jugar_turno(m, "humano", rng)
		m.terminar_turno()
	_check(hechas >= 8, "respondió noches (%d)" % hechas)
	var gm: Dictionary = JSON.parse_string(JSON.stringify(m.estado.exportar_guardado(huella)))
	_check(ValidarGuardado.guardado_valido(gm), "el guardado es válido")
	var re := Partida.reproducir(_d, gm)
	_check(re != null and re.estado.calcular_huella() == m.estado.calcular_huella() and str(re.estado.extra) == str(m.estado.extra), "el replay es idéntico")
	var ins := Partida.cargar(_d, gm, Instantanea.leer(Instantanea.tomar(m, huella, "abc")))
	_check(ins != null and ins.estado.calcular_huella() == m.estado.calcular_huella(), "la instantánea da el mismo estado")
	for x in [re, ins]:
		x.terminar_turno()
	m.terminar_turno()
	_check(re.estado.calcular_huella() == m.estado.calcular_huella() and ins.estado.calcular_huella() == m.estado.calcular_huella(), "y las tres siguen iguales")
	for x in [m, re, ins]:
		x.cerrar()


func _raros() -> void:
	var bueno: Dictionary = _fam(["pareja", "hijo"])["familia"]
	_check(ValidarGuardado.partido_valido(_partido({"familia": bueno, "habilidad": 2})) and ValidarGuardado.partido_valido(_partido({})), "con y sin familia, válido")
	var malos: Array = [{"habilidad": -1}, {"habilidad": 1.5}, {"habilidad": "2"}, {"familia": []}, {"familia": {}}]
	for cambio in [["padres", "luna"], ["tensa", 3], ["tensa", "1"], ["separado", 1], ["roles", []], ["roles", {"tio": {"nombre": "A", "fem": true}}],
			["roles", {"pareja": {"nombre": "", "fem": true}}], ["roles", {"pareja": {"nombre": "{info}", "fem": true}}], ["roles", {"pareja": {"nombre": "A"}}],
			["roles", {"hijo": {"nombre": "A", "fem": false}}], ["roles", {"hijo": {"nombre": "A", "fem": false, "edad": -4}}]]:
		var f := bueno.duplicate(true)
		f[cambio[0]] = cambio[1]
		malos.append({"familia": f})
	for x in malos:
		_check(not ValidarGuardado.partido_valido(_partido(x)), "se descarta %s" % JSON.stringify(x))


func _interfaz() -> void:
	var casos := [[_fam(["hijo", "madre", "amistad"], true, "", 1, 8), "f_separado", "hijo", 3], [_fam(["amistad"]), "f_amistad_visita", "amistad", 1]]
	for caso in casos:
		var m := _gob(caso[0])
		var n := m.mod.noche
		var st := n._st()
		var sem := m.eventos.semana_abs()
		st["ult"] = sem
		st["resp"] = -1
		n._cache = {"k": "%d:%d" % [int(st["ciclo"]), sem], "of": {"sem": sem, "esc": caso[1], "pj": caso[2]}}
		for tam in [Vector2(390, 844), Vector2(1280, 720)]:
			root.size = Vector2i(tam)
			var p := PanelNoche.crear(m, Callable())
			root.add_child(p)
			await process_frame
			await process_frame
			_check((p.find_child("Tarjeta", true, false) as Control).get_combined_minimum_size().x <= tam.x, "la hoja cabe en %d px" % int(tam.x))
			var gente := p.find_children("Gente_*", "", true, false)
			_check(gente.size() == int(caso[3]) + 1, "«Tu gente» muestra solo a quienes existen y al jefe de gabinete (%d)" % gente.size())
			p.queue_free()
			await process_frame
	var m2 := Partida.crear(_d, 99, _partido({"habilidad": 2}))
	var cab := SeccionHabilidades._cabecera(m2)
	_check(cab.find_child("PuntosCarrera", true, false) != null and (cab.find_child("PuntosCarrera", true, false) as Label).text == "De ellos, 2 puntos por tu vida antes de La Moneda", "el árbol dice de dónde salen los puntos")
	cab.free()
	var v := _vida(77)
	v.st["titulos"].append({"carrera": "derecho", "institucion": "universidad"})
	var her := CarreraTarjetasVida.herencia(v, _d["leyes"])
	_check(her.size() == 2, "al inscribir la candidatura se ven los puntos y quién te espera")
	for x in her:
		x.free()
