extends SceneTree
## §R15c, fase 3 del modo «Carrera desde cero»: gobiernos ficticios que nombran subsecretarios y ministros (gestión, interpelación,
## salida), Alta Dirección Pública por mérito, ascensos, emprendimiento y puertas giratorias (inhabilidad de la Ley 18.575),
## directiva y presidencia del partido, partido propio, retiro con epílogo y logros, concejo por listas (más difícil), distrito
## elegible al mudarse y herencia reproducible en la partida presidencial. Bots por camino (40 vidas en los de balance) y
## reproducción exacta del guardado de cada vida.

var _fallos := 0


func _check(c: bool, msg: String) -> void:
	if not c:
		_fallos += 1
		print("FALLO CARRERA FASE 3: ", msg)


static func bot(v: CarreraVida, plan: Dictionary) -> Dictionary:
	## Bot de prueba configurable: estudia, milita o no, acepta ofertas del gobierno, postula a la ADP, compite en la interna,
	## funda partido, emprende, postula a cargos electos de una escalera y se retira a cierta edad.
	var reg := {"ofertas": 0, "interpelaciones": 0, "concursos": 0, "internas": 0, "candidaturas": 0}
	var guardia := 0
	var max_edad := int(plan.get("max_edad", 64))
	while guardia < 600 and not v.terminada() and v.edad() <= max_edad:
		guardia += 1
		if String(v.st["pendiente"]) != "":
			v.decidir(String(v.st["pendiente"]), int(plan.get("opcion", 0)))
			continue
		if not (v.st["oferta"] as Dictionary).is_empty():
			reg["ofertas"] += 1
			CarreraGobierno.responder(v, "aceptar" if bool(plan.get("acepta", false)) else "rechazar")
			continue
		if String(v.st["interpelacion"]) != "":
			reg["interpelaciones"] += 1
			CarreraGobierno.interpelar(v, "datos")
			continue
		if String(v.st["votacion"]) != "":
			var b := CarreraMandato.bancada(v, String(v.st["votacion"]))
			CarreraMandato.votar(v, String(v.st["votacion"]), b if b != "" else "a_favor")
			continue
		if CarreraPolitica.en_campana(v):
			var sem := int(v.st["candidatura"]["semana"])
			CarreraPolitica.campana(v, "propaganda" if float(v.st["ahorros"]) >= 3.0 else ["puerta", "alianza", "debate"][sem % 3])
			continue
		if int(plan.get("retiro", 0)) > 0 and v.edad() >= int(plan["retiro"]):
			CarreraEpilogo.retirarse(v)
			break
		if v.st["titulos"].is_empty() and not v.estudiando():
			v.estudiar(String(plan.get("carrera", "derecho")), "universidad", "gratuidad" if v.pago_disponible("gratuidad") else "credito")
		elif bool(plan.get("magister", false)) and not v.tiene_titulo_de("magister_politicas") and not v.estudiando() and v.edad() >= 25 and String(v.st["cargo"]) == "":
			v.estudiar("magister_politicas", "postgrado", "credito")
		if String(plan.get("partido", "")) != "" and String(v.st["partido"]) == "" and v.st["partido_propio"].is_empty():
			v.afiliar(String(plan["partido"]))
		if bool(plan.get("interna", false)):
			for c in ["presidencia", "directiva"]:
				if bool(CarreraPartido.requisitos(v, c)["ok"]):
					CarreraPartido.competir(v, c)
					reg["internas"] += 1
					break
		if bool(plan.get("fundar", false)) and CarreraPartido.requisitos_fundar(v) == "":
			CarreraPartido.fundar(v, "Movimiento de Prueba", "mp", "centro")
		if bool(plan.get("adp", false)) and String(v.st["cargo"]) == "":
			for s in CarreraAdp.abiertos(v):
				if bool(CarreraAdp.postular(v, String(s))["ok"]):
					reg["concursos"] += 1
					break
		var hecho := false
		for cargo in plan.get("escalera", []):
			if bool(CarreraPolitica.requisitos(v, String(cargo))["ok"]):
				CarreraPolitica.postular(v, String(cargo))
				reg["candidaturas"] += 1
				hecho = true
				break
		if hecho:
			continue
		if String(v.st["trabajo"]) == "" and not v.estudiando() and String(v.st["cargo"]) == "":
			for w in plan.get("trabajos", ["profesional_publico", "funcionario", "honorarios_muni"]):
				if bool(v.tomar_trabajo(String(w))["ok"]):
					break
		if bool(plan.get("empresa", false)) and String(v.st["trabajo"]) == "emprender":
			var n := int(v.st["empresa"])
			if n + 1 < (v.cat["empresa"]["niveles"] as Array).size() and float(v.st["ahorros"]) >= float(v.cat["empresa"]["niveles"][n]["crecer"]) + 2.0:
				CarreraPrivado.empresa(v, "crecer")
		v.avanzar_semestre(_foco(v, plan))
	return reg


static func _foco(v: CarreraVida, plan: Dictionary) -> String:
	var fv := v.focos_validos()
	var t := int(v.st["t"])
	match String(v.st["cargo"]):
		"ministro":
			return ["agenda", "gestion", "congreso", "agenda", "terreno"][t % 5]
		"subsecretario":
			return ["gestion", "coordinacion", "agenda"][t % 3]
		"jefe_servicio":
			return ["convenio", "modernizar", "convenio", "equipo"][t % 4]
	if fv.has("firmas") and t % 2 == 0:
		return "firmas"
	if not v.cat["focos_cargo"].has(String(v.st["cargo"])):
		if float(v.st["bienestar"]) < 35.0:
			return "descansar"
		if v.estudiando():
			return "estudiar"
		var lista: Array = plan.get("focos", ["militar", "contactos", "voluntariado", "militar"])
		return String(lista[t % lista.size()])
	return String(fv.keys()[t % fv.size()])


func _vida(cat: Dictionary, coal: Array, semilla: int, region: String, origen: String = "medios") -> CarreraVida:
	return CarreraVida.crear(cat, coal, semilla, {"nombre": "Prueba %d" % semilla, "region": region, "origen": origen})


func _replay(cat: Dictionary, coal: Array, v: CarreraVida, que: String) -> void:
	var g := v.exportar(Huella.sha(cat))
	_check(CarreraGuardado.valido(g), "%s: guardado válido" % que)
	var rep := CarreraGuardado.reproducir(cat, coal, JSON.parse_string(JSON.stringify(g)))
	_check(rep != null and Huella.sha(rep.st) == Huella.sha(v.st), "%s: el guardado reproduce la vida exacta" % que)


func _tuvo(v: CarreraVida, cargo: String) -> bool:
	return (v.st["cargos"] as Array).any(func(c: Dictionary) -> bool: return String(c["cargo"]) == cargo)


func _init() -> void:
	var datos := Datos.cargar_todo()
	var cat: Dictionary = datos["carrera_vida"]
	var coal: Array = datos["coalicion"]
	var regiones := ["metropolitana", "valparaiso", "biobio", "maule", "araucania", "coquimbo", "loslagos", "antofagasta"]
	var grande := ""  # el partido más grande del bloque más probable: el que más veces gobierna
	for p in coal:
		if String(p["alias_bloque"]) == "Bloque de la Aurora" and (grande == "" or int(p["escanos_camara"]) > int(coal.filter(func(x: Dictionary) -> bool: return String(x["id"]) == grande)[0]["escanos_camara"])):
			grande = String(p["id"])
	# 1) Datos, cargos y fuentes.
	for c in ["subsecretario", "ministro", "jefe_servicio"]:
		_check(bool(cat["cargos"][c]["jugable"]) and cat["cargos"][c].has("nombramiento"), "%s es jugable y por nombramiento" % c)
		_check(datos["fuentes"].any(func(f: Dictionary) -> bool: return String(f["id"]) == String(cat["cargos"][c]["fuente"])), "la fuente de %s existe" % c)
	for f in ["cpr_art32_nombramientos", "cpr_art52_fiscalizacion", "ley_18575_art56_inhabilidad", "ley_20880_probidad", "ley_20720_insolvencia", "ley_18695_concejo_listas"]:
		var fu: Array = datos["fuentes"].filter(func(x: Dictionary) -> bool: return String(x["id"]) == f)
		_check(fu.size() == 1 and not bool(fu[0]["verificado_contra_texto"]), "la fuente %s existe y no se da por verificada (bcn.cl no estuvo al alcance)" % f)
	var v0 := _vida(cat, coal, 1, "biobio")
	v0.st["t"] = 10
	_check(String(CarreraPolitica.requisitos(v0, "ministro")["razon"]) == "por_nombramiento", "a ministro no se postula: lo nombra el Presidente")
	# 2) Gobiernos ficticios: calendario, bloque y presidente reproducibles.
	_check(CarreraGobierno.ciclo(v0, 0) == -1 and CarreraGobierno.ciclo(v0, 4) == 0 and CarreraGobierno.inicio(v0, 0) == 4 and CarreraGobierno.fin(v0, 0) == 11, "el gobierno 0 asume a los 20 (t 4) y gobierna 4 años")
	var pres := CarreraGobierno.presidente_de(v0, 2)
	_check(String(pres["nombre"]) != "" and String(pres["partido"]) != "" and pres == CarreraGobierno.presidente_de(v0, 2), "el presidente ficticio tiene nombre y partido, siempre el mismo")
	var bloques := {}
	for k in range(12):
		bloques[CarreraGobierno.bloque(v0, k)] = true
	_check(bloques.size() >= 2, "en 12 gobiernos se alternan al menos dos bloques (%d)" % bloques.size())
	# 3) Oferta, aceptar (deja el cargo electo y el trabajo), interpelación y salida.
	var g := _vida(cat, coal, 31, "metropolitana")
	g.afiliar(String(CarreraGobierno.presidente_de(g, 1)["partido"]))
	g.st["t"] = CarreraGobierno.inicio(g, 1)
	g.st["cargo"] = "diputado"
	g.st["cargo_hasta"] = g.st["t"] + 6
	g.tomar_trabajo("")
	g.st["oferta"] = {"cargo": "ministro", "cartera": "salud", "k": 1}
	_check(g.bloqueo() == "oferta_pendiente", "una oferta del gobierno bloquea avanzar hasta responderla")
	_check(bool(CarreraGobierno.responder(g, "aceptar")["ok"]) and String(g.st["cargo"]) == "ministro", "acepta el ministerio")
	_check(String(g.st["ex_cargo"]["cargo"]) == "diputado", "al aceptar deja su escaño (arts. 58 y 59)")
	_check(int(g.st["cargo_hasta"]) == CarreraGobierno.fin(g, 1), "el ministerio dura lo que el gobierno")
	g.st["interpelacion"] = "salud"
	g.st["gestion"] = 90.0
	var bien := CarreraGobierno.resultado_interpelacion(g, "datos")
	_check(bien, "con gestión alta, responder con datos sale bien")
	var r0 := float(g.st["mandato"]["respaldo"])
	CarreraGobierno.interpelar(g, "datos")
	_check(float(g.st["mandato"]["respaldo"]) > r0 and String(g.st["interpelacion"]) == "", "la interpelación bien respondida sube el respaldo del Presidente")
	CarreraGobierno.salir(g, "crisis")
	_check(String(g.st["cargo"]) == "" and String(g.st["ex_regula"].get("sector", "")) == "salud", "al salir del Ministerio de Salud corre la inhabilidad del sector salud")
	_check(String(CarreraPolitica.requisitos(g, "diputado")["razon"]) in ["inhabilidad", "fuera_de_plazo"], "un exministro está inhabilitado para el Congreso por un año (art. 57)")
	# 4) Puerta giratoria: inhabilidad de seis meses (un semestre) y su costo.
	g.st["titulos"] = [{"carrera": "derecho", "institucion": "universidad", "promedio": 5.5}]
	_check(g.requisito_trabajo("directorio_regulado") == "inhabilidad_post_cargo", "no puede ir al directorio de una empresa que fiscalizaba en el semestre siguiente")
	g.st["t"] = int(g.st["t"]) + 1
	_check(g.requisito_trabajo("directorio_regulado") == "inhabilidad_post_cargo", "tampoco al semestre siguiente (seis meses)")
	g.st["t"] = int(g.st["t"]) + 1
	var rep0 := float(g.st["reputacion"])
	_check(bool(g.tomar_trabajo("directorio_regulado")["ok"]), "pasado el plazo sí puede (es legal)")
	_check(float(g.st["reputacion"]) < rep0 and (g.st["flags"] as Array).has("puerta_giratoria") and CarreraRed.lastre(g) > 0.0, "pero cuesta reputación y deja una marca que resta votos")
	var sin := _vida(cat, coal, 2, "maule")
	sin.st["titulos"] = [{"carrera": "derecho", "institucion": "universidad", "promedio": 5.5}]
	_check(sin.requisito_trabajo("directorio_regulado") == "sin_sector_regulado", "quien nunca fiscalizó un sector no tiene esa puerta")
	# 5) Concejo por listas: más difícil que antes.
	var cj := _vida(cat, coal, 3, "metropolitana")
	_check(CarreraPolitica.modo(cj, "concejal") == "lista" and CarreraListas.escanos(cj, "concejal") in [6, 8, 10], "concejal se elige por listas en un concejo de 6, 8 o 10")
	var f2: GDScript = load("res://tests/test_carrera_fase2.gd")
	var logrados := 0
	var cand := 0
	var gan := 0
	for i in range(40):
		var bv := _vida(cat, coal, 5000 + i, String(regiones[i % regiones.size()]), ["bajos", "medios", "altos"][i % 3])
		var r: Dictionary = f2.bot(bv, "concejal", 40, 0)
		cand += int(r["candidaturas"])
		gan += (bv.st["historia"] as Array).filter(func(h: Dictionary) -> bool: return String(h["k"]) == "gana" and String(h["a"]) == "concejal").size()
		logrados += 1 if bool(r["logrado"]) else 0
	var tasa := float(gan) / maxf(float(cand), 1.0)
	print("concejal: %d de 40 vidas, %d de %d candidaturas ganadas (%d %%)" % [logrados, gan, cand, roundi(tasa * 100.0)])
	_check(tasa <= 0.7 and tasa >= 0.3, "ganar un escaño de concejal ya no es casi seguro (%d %% de las candidaturas)" % roundi(tasa * 100.0))
	# 6) Distrito elegible al mudarse.
	var dm := _vida(cat, coal, 4, "maule")
	while int(dm.st["t"]) < 6:
		if String(dm.st["pendiente"]) != "":
			dm.decidir(String(dm.st["pendiente"]), 0)
		else:
			dm.avanzar_semestre("descansar")
	var ds: Array = CarreraListas.distritos(dm, "metropolitana")
	var elegido := int(ds[2][0])
	_check(bool(CarreraRed.mudarse(dm, "metropolitana", elegido)["ok"]) and int(CarreraListas.distrito(dm)[0]) == elegido, "al mudarse elige su distrito (el %d)" % elegido)
	_check(String(CarreraRed.mudarse(dm, "biobio", 8)["razon"]) == "distrito_invalido", "no se puede elegir un distrito de otra región")
	var res_t := int(dm.st["residencia_t"])
	var otro := int(ds[4][0])
	_check(bool(CarreraRed.mudarse(dm, "metropolitana", otro)["ok"]) and int(CarreraListas.distrito(dm)[0]) == otro and int(dm.st["residencia_t"]) == res_t, "cambiarse de distrito en la misma región no reinicia la residencia")
	_replay(cat, coal, dm, "mudanzas con distrito")
	# 7) Bots por camino (40 vidas en gobierno y ADP).
	var n_sub := 0
	var n_min := 0
	var n_inter := 0
	for i in range(40):
		var bv := _vida(cat, coal, 7000 + i, String(regiones[i % regiones.size()]), ["bajos", "medios", "altos"][i % 3])
		var r := bot(bv, {"partido": grande, "acepta": true, "magister": true, "max_edad": 60, "focos": ["militar", "contactos", "militar", "voluntariado"]})
		n_sub += 1 if _tuvo(bv, "subsecretario") else 0
		n_min += 1 if _tuvo(bv, "ministro") else 0
		n_inter += int(r["interpelaciones"])
		if i < 3:
			_replay(cat, coal, bv, "bot de gobierno %d" % i)
	print("gobierno: subsecretario %d/40, ministro %d/40, interpelaciones %d" % [n_sub, n_min, n_inter])
	_check(n_sub >= 12 and n_min >= 6 and n_min <= 34, "el camino del gobierno lleva a subsecretarías y ministerios sin ser seguro (%d y %d de 40)" % [n_sub, n_min])
	_check(n_inter >= 3, "los ministros enfrentan interpelaciones (%d)" % n_inter)
	var n_adp := 0
	var postulaciones := 0
	var ganados := 0
	for i in range(40):
		var bv := _vida(cat, coal, 8000 + i, String(regiones[i % regiones.size()]), ["bajos", "medios", "altos"][i % 3])
		bot(bv, {"carrera": "ing_comercial", "adp": true, "magister": true, "max_edad": 45, "trabajos": ["profesional_publico", "profesional_privado"], "focos": ["contactos", "voluntariado", "ahorrar"]})
		n_adp += 1 if _tuvo(bv, "jefe_servicio") else 0
		postulaciones += (bv.st["historia"] as Array).filter(func(h: Dictionary) -> bool: return String(h["k"]) == "concurso").size()
		ganados += (bv.st["historia"] as Array).filter(func(h: Dictionary) -> bool: return String(h["k"]) == "concurso_gana").size()
		if i < 2:
			_replay(cat, coal, bv, "bot de ADP %d" % i)
	var tasa_adp := float(ganados) / maxf(float(postulaciones), 1.0)
	print("alta dirección pública: %d/40 llegan a jefe de servicio sin militar; %d de %d postulaciones ganadas (%d %%)" % [n_adp, ganados, postulaciones, roundi(tasa_adp * 100.0)])
	_check(n_adp >= 15 and tasa_adp >= 0.1 and tasa_adp <= 0.45, "por mérito y sin militar se llega a dirigir un servicio, pero cada concurso es difícil (%d de 40; %d %%)" % [n_adp, roundi(tasa_adp * 100.0)])
	# Privado: ascensos y emprendimiento.
	var ger := 0
	var grande_emp := 0
	for i in range(20):
		var pv := _vida(cat, coal, 9000 + i, String(regiones[i % regiones.size()]))
		bot(pv, {"carrera": "ing_comercial", "max_edad": 36, "trabajos": ["profesional_privado"], "focos": ["ahorrar", "contactos"]})
		ger += 1 if int(pv.st["hitos"].get("laboral", 0)) >= 2 else 0
		var ev := _vida(cat, coal, 9500 + i, String(regiones[i % regiones.size()]), "altos")
		bot(ev, {"carrera": "ing_comercial", "max_edad": 50, "empresa": true, "trabajos": ["emprender"], "focos": ["ahorrar", "contactos"]})
		grande_emp += 1 if int(ev.st["hitos"].get("empresa", 0)) >= 2 else 0
		if i == 0:
			_replay(cat, coal, ev, "bot emprendedor")
	print("privado: gerencia %d/20, empresa mediana o grande %d/20" % [ger, grande_emp])
	_check(ger >= 4 and ger <= 17 and grande_emp >= 4 and grande_emp <= 18, "se asciende a gerencia y las empresas crecen, sin ser seguro (%d y %d de 20)" % [ger, grande_emp])
	var ve := _vida(cat, coal, 9600, "maule")
	ve.tomar_trabajo("emprender")
	ve.st["ahorros"] = 1.0
	_check(String(CarreraPrivado.empresa(ve, "crecer")["razon"]) == "sin_ahorros" and String(CarreraPrivado.empresa(ve, "vender")["razon"]) == "no_vendible", "crecer pide ahorros y una microempresa no se vende")
	# 8) Partido: directiva y presidencia; partido propio.
	var n_pres := 0
	for i in range(20):
		var pv := _vida(cat, coal, 9700 + i, String(regiones[i % regiones.size()]))
		bot(pv, {"partido": String(coal[i % coal.size()]["id"]), "interna": true, "max_edad": 34})
		n_pres += 1 if String(pv.st["hitos"].get("lider", "")) == "presidencia" else 0
		if i == 0:
			_replay(cat, coal, pv, "bot de partido")
	print("partido: presidencia del partido %d/20" % n_pres)
	_check(n_pres >= 4 and n_pres <= 17, "se llega a presidir el partido por elección interna, sin ser seguro (%d de 20)" % n_pres)
	var fp := _vida(cat, coal, 9800, "araucania", "altos")
	bot(fp, {"fundar": true, "max_edad": 50, "trabajos": ["profesional_privado"], "focos": ["contactos", "voluntariado", "redes"]})
	_check(CarreraPartido.inscrito(fp) and String(fp.st["partido"]) == "propio" and String(fp.st["partido_cargo"]) == "presidencia", "funda e inscribe su propio partido y lo preside")
	_check(fp.info_partido("propio").has("ideologia") and String(fp.info_partido("propio")["sigla"]) == "MP", "su partido tiene sigla (en mayúsculas) e ideología para las listas y la bancada")
	_replay(cat, coal, fp, "bot fundador")
	# 9) Retiro, epílogo y logros.
	var rt := _vida(cat, coal, 9900, "coquimbo")
	bot(rt, {"partido": grande, "acepta": true, "retiro": 52, "escalera": ["concejal"]})
	_check(rt.terminada() and String(rt.st["fin"]) == "retiro", "se retira cuando quiere")
	var vida := CarreraEpilogo.resumen(rt)
	var dest := CarreraEpilogo.destino(vida, cat)
	var lg := CarreraEpilogo.logros(vida, cat)
	_check(not dest.is_empty() and lg.has("vida_titulo"), "el epílogo tiene destino (%s) y logros (%s)" % [dest.get("id", ""), lg])
	_check(CarreraEpilogo.logros(CarreraEpilogo.con_gobierno(vida, "fin_mandato"), cat).has("vida_mandato") and String(CarreraEpilogo.destino(CarreraEpilogo.con_gobierno(vida, "fin_mandato"), cat)["id"]) == "expresidente", "terminar el mandato da el logro y el destino de expresidente")
	_check(not CarreraEpilogo.logros(CarreraEpilogo.con_gobierno(vida, "derrota_electoral"), cat).has("vida_presidente"), "perder la elección no da el logro de Presidente")
	_replay(cat, coal, rt, "retiro")
	# 10) Herencia en la partida presidencial, reproducible.
	var hv := _vida(cat, coal, 4321, "valparaiso")
	bot(hv, {"partido": grande, "max_edad": 34, "escalera": ["concejal", "alcalde"], "opcion": 0})
	hv.st["flags"].append("aporte_irregular")
	CarreraRed.agregar(hv, "mentor")
	CarreraRed.crear_rival(hv)
	CarreraPresidencia.cerrar(hv, "independiente")
	var res := CarreraPresidencia.resumen_presidencial(hv, datos["leyes"])
	var her: Dictionary = res["herencia"]["personaje"]
	_check((her["pasado"] as Array).has("carrera_aporte_irregular") and (her["pasado_def"] as Dictionary).has("carrera_aporte_irregular"), "el aporte sin boleta de la carrera es un esqueleto en el clóset")
	_check(String(her["nombres"].get("mentor", "")) == String(CarreraRed.contacto(hv, "mentor")["nombre"]), "tu mentor de la carrera es la figura «mentor» con su nombre")
	_check(String(res["vida"]["rival"]["nombre"]) == String(hv.st["rival"]["nombre"]), "tu rival de generación llega a la partida")
	var partido := GeneradorPartido.construir_partido_afiliado("independiente", {}, "X", "X", "valparaiso", [], datos["ideologia"], datos["leyes"]["afiliacion"])
	MotorPersonaje.crear(partido, res["personaje"], datos["leyes"])
	var coh0 := float(partido["indicadores_iniciales"]["cohesion"])
	CarreraPresidencia.aplicar_a_partido(partido, res)
	_check(ValidarGuardado.partido_valido(partido), "el partido con la herencia es válido")
	_check(float(partido["indicadores_iniciales"]["cohesion"]) >= coh0, "la cohesión no baja por la herencia")
	var m := Partida.crear(datos, 77, partido)
	var mp: MotorPersonaje = m.mod.personaje
	_check(mp.pasado().has("carrera_aporte_irregular") and String(mp.esqueleto("carrera_aporte_irregular")["titulo"]) != "", "en la partida el esqueleto de la carrera existe")
	_check(is_equal_approx(mp.reputacion(), clampf(float(her["reputacion_ini"]) - float(datos["leyes"]["personaje"]["pasado"]["reputacion_por_esqueleto"]) * mp.pasado().size(), 0.0, 100.0)), "la reputación del personaje parte de la de la carrera")
	_check(mp.figuras().has("mentor") and String(mp.figura("mentor")["nombre"]) == String(her["nombres"]["mentor"]), "la figura «mentor» lleva el nombre de tu mentor")
	_check(mp.figuras().has("rival") and String(mp.figura("rival")["nombre"]) == String(hv.st["rival"]["nombre"]) and mp.relacion("rival") < 0.0, "tu rival es una figura de tu entorno, con vínculo negativo")
	_check(String(m.mod.debate._rival_de("")["nombre"]) == String(hv.st["rival"]["nombre"]), "en el debate presidencial te mides con tu rival de generación")
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	var bots_g: GDScript = load("res://tests/bots.gd")
	for _i in range(12):
		bots_g.jugar_turno(m, "codicioso", rng)
		if m.estado.eleccion_pendiente(int(datos["leyes"]["hemiciclo"]["semanas_campana"])):
			bots_g.elegir(m, datos, "codicioso", rng)
		else:
			m.terminar_turno()
	var guard := m.estado.exportar_guardado()
	var m2 := Partida.reproducir(datos, JSON.parse_string(JSON.stringify(guard)))
	_check(m2 != null and Huella.sha(m2.estado.exportar_resumen()) == Huella.sha(m.estado.exportar_resumen()) and m2.mod.personaje.figura("rival")["nombre"] == mp.figura("rival")["nombre"], "la partida con herencia se reproduce igual desde su guardado")
	m.cerrar()
	if m2 != null:
		m2.cerrar()
	print("CARRERA FASE 3: %s" % ("OK" if _fallos == 0 else "%d fallos" % _fallos))
	quit(1 if _fallos > 0 else 0)
