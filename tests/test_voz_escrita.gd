extends SceneTree
## Voz escrita de cada personaje (dueño, 15-dic-2026: «los diálogos son muy básicos y con solo una voz, ¿dónde quedan las personalidades
## y las voces de cada uno?»): todo personaje con datos tiene perfil (ministros, asesores, elenco ampliado, autoridades regionales y los
## roles del Elenco), los más visibles con perfil a mano, y uno nuevo lo recibe de sus campos; en la misma situación, personajes distintos
## dicen líneas distintas; las líneas nombran hechos de la partida (la ley vetada, la región en crisis, la aprobación); ninguna pasa de 260
## caracteres ni trae marcas sin llenar; nadie repite su línea dos veces seguidas; la charla con respuesta cambia la relación, una vez por
## semana, y se reproduce igual desde el guardado.

const A_MANO: Array[String] = ["elenco:asistente", "elenco:jefe_gabinete", "elenco:hacienda", "elenco:vocera", "elenco:redes", "elenco:empresas",
	"elenco:congreso", "elenco:mundo", "elenco:oposicion", "min_interior", "min_hacienda", "min_segegob", "min_segpres", "min_salud", "min_educacion",
	"min_seguridad", "min_trabajo", "min_obras", "min_exteriores", "irarrazabal", "fuentealba", "garrido", "riesco", "toledo", "correa", "riquelme"]

var _fallos := 0


func _check(c: bool, msg: String) -> void:
	if not c:
		print("FALLO: ", msg)
		_fallos += 1


func _init() -> void:
	var datos := Datos.cargar_todo()
	_perfiles(datos)
	_generador()
	var m := AyudaV2.gobierno(datos, 7)
	for _i in range(8):
		m.terminar_turno()
	_distintas(m)
	_largo_y_marcas(m)
	_sin_repetir(m)
	_hechos(datos)
	_charla(datos)
	print("test_voz_escrita: ", "OK" if _fallos == 0 else "FALLO")
	quit(1 if _fallos > 0 else 0)


func _perfiles(datos: Dictionary) -> void:
	var ids := VozPerfiles.conocidos()
	var esperados := 0
	for k in ["ministros", "asesores"]:
		esperados += (datos[k] as Array).size()
	esperados += FichasPersonajes.ampliado().size() + Elenco.FICHAS.size()
	_check(ids.size() >= esperados, "todos los personajes con datos están en el catálogo de voces (%d de al menos %d)" % [ids.size(), esperados])
	var regs := {}
	var familias := {}
	for id in ids:
		var p := VozPerfiles.perfil(String(id))
		_check(String(p["registro"]) in ["formal", "semiformal", "coloquial"], "%s: registro válido (%s)" % [id, p["registro"]])
		_check(String(p["trato"]) in ["usted", "tu"], "%s: trato válido" % id)
		_check(String(p["largo"]) in ["corto", "medio", "largo"], "%s: largo válido" % id)
		_check(VozPerfiles.datos()["humor"].has(String(p["humor"])), "%s: humor con banco (%s)" % [id, p["humor"]])
		_check(VozPerfiles.datos()["estilo_animo"]["molesto"].has(String(p["molesto"])), "%s: estilo molesto con banco" % id)
		_check(VozPerfiles.datos()["estilo_animo"]["contento"].has(String(p["contento"])), "%s: estilo contento con banco" % id)
		_check(String(p["oficio"]) == "" or VozPerfiles.datos()["oficios"].has(String(p["oficio"])), "%s: oficio con metáforas" % id)
		_check(not (p["temas"] as Array).is_empty() and String(p["casa"]) != "", "%s: temas y casa" % id)
		_check(not (p["aperturas"] as Array).is_empty() and not (p["cierres"] as Array).is_empty(), "%s: aperturas y cierres propios" % id)
		_check(String(p["resumen"]) != "", "%s: resumen" % id)
		regs[p["registro"]] = true
		familias[str([p["registro"], p["humor"], p["molesto"], p["aperturas"], p["cierres"]])] = true
	_check(regs.size() == 3, "hay personajes en los tres registros")
	_check(float(familias.size()) >= 0.8 * float(ids.size()), "las voces se distinguen: %d combinaciones de %d personajes" % [familias.size(), ids.size()])
	for id in A_MANO:
		_check(bool(VozPerfiles.perfil(id).get("a_mano", false)), "perfil escrito a mano para %s" % id)
	_check(VozPerfiles.perfil("elenco:asistente")["trato"] == "tu", "la asistente tutea (como en sus avisos)")
	_check(VozPerfiles.perfil("min_hacienda")["registro"] == "formal" and VozPerfiles.perfil("min_segegob")["registro"] == "coloquial", "Hacienda habla formal; la vocería, coloquial")


func _generador() -> void:
	# un personaje nuevo, solo con sus campos (como harán las autoridades regionales o los jefes de instituciones)
	var a := VozPerfiles.perfil("jefa_inst_prueba", {"id": "jefa_inst_prueba", "nombre": "Ximena Prueba", "rol": "Contralora General, abogada de carrera", "temperamento": "tecnico"})
	_check(a["registro"] == "formal" and a["oficio"] == "abogado", "una contralora técnica y abogada habla formal y con metáforas de abogada (%s, %s)" % [a["registro"], a["oficio"]])
	var b := VozPerfiles.perfil("alc_prueba", {"id": "alc_prueba", "nombre": "Pedro Prueba", "comuna": "Valparaíso", "grupo": "alcaldes", "temperamento": "caudillo",
		"retrato": {"edad": 70}})
	_check(b["registro"] == "coloquial" and b["origen"] == "Valparaíso" and b["largo"] == "largo", "un alcalde caudillo de Valparaíso, mayor, habla coloquial, largo y con su origen")
	var c := VozPerfiles.perfil("min_prueba", {"id": "min_prueba", "alias": "La Doctora de Prueba", "estilo": "comunicador", "ministerio": "min_salud"})
	_check(c["oficio"] == "medico" and (c["temas"] as Array).has("las listas de espera") and c["casa"] == "Salud", "una ministra nueva de Salud tiene oficio, temas y casa del ministerio")
	_check(VozPerfiles.perfil("gob_arica_t")["casa"] == "el gobierno regional", "los gobernadores de data/regiones_voz.json tienen su casa")
	VozPerfiles.registrar({"id": "fiscal_prueba", "nombre": "Fiscal de Prueba", "rol": "Fiscal nacional, abogado penalista", "temperamento": "combativo"})
	var f := VozPerfiles.perfil("fiscal_prueba")
	_check(f["oficio"] == "abogado" and f["registro"] == "coloquial" and VozEscrita.componer("fiscal_prueba", "crisis", "molesto", {}, "x") != "",
			"un personaje registrado por otro módulo recibe perfil y habla (%s, %s)" % [f["registro"], f["oficio"]])
	var ad := VozEscrita.adornar("elenco:jefe_gabinete", "Tienes 3 leyes en trámite.", 1)
	_check(ad.ends_with("Tienes 3 leyes en trámite.") and ad.length() <= VozEscrita.LARGO_MAX, "adornar conserva el texto informativo")


func _todos_en_escena(m: MotorTurno) -> Array:
	var ids: Array = m.estado.gabinete.duplicate()
	for p in FichasPersonajes.ampliado():
		ids.append(String(p["id"]))
	return ids


func _distintas(m: MotorTurno) -> void:
	VozEscrita.olvidar()
	var ids := _todos_en_escena(m)
	for sit in VozEscrita.SITUACIONES:
		var vistas := {}
		var rep := 0
		for id in ids:
			var t := VozEscrita.decir(m, String(id), sit, {"carta": "Plan de Prueba", "ley": "Ley de Prueba"})
			if vistas.has(t):
				rep += 1
				print("  repetida en %s: %s / %s: %s" % [sit, vistas[t], id, t])
			vistas[t] = id
		_check(rep == 0, "en %s, %d personajes dicen %d líneas iguales" % [sit, ids.size(), rep])
	# dos ministros en el mismo diálogo, con el mismo ánimo forzado, no dicen lo mismo
	var a := String(m.estado.gabinete[0])
	var b := String(m.estado.gabinete[1])
	for sit in ["saludo", "crisis", "sin_caja", "ley_aprobada"]:
		VozEscrita.olvidar()
		var ta := VozEscrita.decir(m, a, sit, {"animo": "molesto", "ley": "Ley X"})
		var tb := VozEscrita.decir(m, b, sit, {"animo": "molesto", "ley": "Ley X"})
		_check(ta != tb, "%s y %s, ambos molestos, dicen distinto en %s" % [a, b, sit])


func _largo_y_marcas(m: MotorTurno) -> void:
	VozEscrita.olvidar()
	var n := 0
	for id in VozPerfiles.conocidos():
		for sit in VozEscrita.SITUACIONES:
			for an in ProfundidadPersonajes.ANIMOS:
				for k in range(2):
					var ctx := {"aprobacion": 30 + k * 30, "fiscal": 20, "sin_caja": true, "semanas": 3, "region": "Magallanes y la Antártica Chilena", "region_aprob": 22,
						"ref": "Ley de Reconstrucción y Fortalecimiento de la Educación Pública Regional", "mem_tipo": "mem_veto",
						"carta": "Plan Nacional de Infraestructura Hospitalaria Regional", "ley": "Ley Marco de Cambio Climático y Recursos Hídricos"}
					var t := VozEscrita.componer(String(id), sit, an, ctx, "k%d" % k)
					n += 1
					_check(t != "", "%s %s %s: hay línea" % [id, sit, an])
					_check(t.length() <= VozEscrita.LARGO_MAX, "%s %s %s: %d caracteres (máx 260): %s" % [id, sit, an, t.length(), t])
					_check(not t.contains("{") and not t.contains("}"), "sin marcas sin llenar: %s" % t)
					_check(not t.contains("  ") and not t.contains(" de el ") and t == t.strip_edges(), "sin espacios dobles ni «de el»: %s" % t)
	_check(n > 5000, "se revisaron %d líneas" % n)


func _sin_repetir(m: MotorTurno) -> void:
	VozEscrita.olvidar()
	for id in ["min_interior", "elenco:asistente", "fuentealba", String(m.estado.gabinete[4]), "gob_arica_t"]:
		var previa := ""
		for semana in range(40):
			var sit: String = ["saludo", "saludo", "crisis", "saludo"][semana % 4]
			var t := VozEscrita.componer(id, sit, "neutral", {"aprobacion": 41}, "s%d" % semana)
			_check(t != previa, "%s no repite su línea dos veces seguidas (semana %d): %s" % [id, semana, t])
			previa = t
		var x := VozEscrita.componer(id, "saludo", "neutral", {"aprobacion": 41}, "fija")
		_check(VozEscrita.componer(id, "saludo", "neutral", {"aprobacion": 41}, "fija") == x, "%s: volver a mostrar la misma línea da el mismo texto" % id)


func _hechos(datos: Dictionary) -> void:
	VozEscrita.olvidar()
	var m := AyudaV2.gobierno(datos, 21)
	m.terminar_turno()
	var n := 0
	while m.mod.veto.pendiente().is_empty() and n < 30:
		m.terminar_turno()
		n += 1
	var p := m.mod.veto.pendiente()
	_check(not p.is_empty(), "llega una moción para vetar")
	if not p.is_empty():
		var slot := String(datos["leyes"]["personajes_profundidad"]["mociones"][String(p["mocion"]["id"])])
		var id := m.gabinete.de_ministerio(slot)
		m.mod.veto.decidir("vetar")
		for _i in range(int(datos["leyes"]["personajes_profundidad"]["lectura_semanas"])):
			m.terminar_turno()
		var titulo := String(p["mocion"]["titulo"])
		_check(VozEscrita.contexto(m, id).get("ref", "") == titulo, "el contexto del ministro trae la ley vetada")
		_check(VozEscrita.recuerdo(m, id).contains(titulo), "su recuerdo, en su voz, nombra la ley vetada: %s" % VozEscrita.recuerdo(m, id))
		var charla := VozEscrita.charla(m, id)
		var nombra := false
		for l in charla:
			nombra = nombra or String(l["texto"]).contains(titulo)
		_check(nombra, "la charla del ministro recuerda el veto (%s)" % str(charla))
	var ctx := VozEscrita.contexto(m, String(m.estado.gabinete[0]))
	_check(ctx.has("region") and ctx.has("region_aprob") and ctx.has("aprobacion"), "el contexto trae la región con menos aprobación y la aprobación")
	var con_region := 0
	var con_aprob := 0
	for k in range(40):
		var t := VozEscrita.componer("min_interior", "saludo", "neutral", {"aprobacion": 33, "region": "Ñuble", "region_aprob": 21}, "h%d" % k)
		con_region += 1 if t.contains("Ñuble") and t.contains("21 %") else 0
		con_aprob += 1 if t.contains("33 %") else 0
	_check(con_region >= 4 and con_aprob >= 4, "las líneas nombran la región en crisis (%d) y la aprobación (%d)" % [con_region, con_aprob])
	var seg := m.gabinete.de_ministerio("min_segpres")
	if seg != "":
		var t2 := VozEscrita.decir(m, seg, "ley_rechazada", {"ley": "Ley de Humedales"})
		_check(t2.contains("Ley de Humedales"), "la línea de ley rechazada nombra la ley: %s" % t2)


func _hasta_gobierno(datos: Dictionary) -> MotorTurno:
	for semilla in [5, 9, 13, 17, 23]:
		var rng := RandomNumberGenerator.new()
		rng.seed = semilla
		var respuestas: Array[Dictionary] = []
		for q in datos["ideologia"]["preguntas"]:
			respuestas.append(q["opciones"][1])
		var m := Partida.crear(datos, semilla, GeneradorPartido.construir_partido("Partido Voz", "PVZ", "metropolitana", respuestas, datos["ideologia"]))
		Bots.jugar_previa(m)
		for _s in range(int(datos["leyes"]["hemiciclo"]["semanas_campana"])):
			Bots.jugar_turno(m, "codicioso", rng)
			m.terminar_turno()
		if Bots.elegir(m, datos, "codicioso", rng) and m.estado.etapa == "gobierno":
			return m
	return null


func _charla(datos: Dictionary) -> void:
	VozEscrita.olvidar()
	var m := _hasta_gobierno(datos)
	_check(m != null, "alguna semilla llega al gobierno")
	if m == null:
		return
	for _i in range(3):
		m.terminar_turno()
	var id := String(m.estado.gabinete[2])
	var ops := VozEscrita.respuestas(m, id)
	_check(ops.size() >= 2 and ops.size() <= 3, "la charla ofrece entre 2 y 3 respuestas (%d)" % ops.size())
	for o in ops:
		_check(String(o["texto"]) != "" and String(o["detalle"]).contains("Relación"), "cada respuesta dice su texto y su efecto en la relación")
	var esc := CharlaPersonajes.efecto(m, id, "escuchar")
	var rel0 := m.mod.profundidad.relacion(id)
	var r := CharlaPersonajes.responder(m, id, "escuchar")
	_check(bool(r["ok"]), "se puede responder escuchando")
	_check(is_equal_approx(m.mod.profundidad.relacion(id) - rel0, minf(float(esc["relacion"]), 100.0 - rel0)) or m.mod.profundidad.relacion(id) > rel0,
			"escuchar sube la relación (%.2f -> %.2f)" % [rel0, m.mod.profundidad.relacion(id)])
	_check(not bool(CharlaPersonajes.responder(m, id, "reconocer")["ok"]), "una sola respuesta por semana al mismo personaje")
	_check(VozEscrita.respuestas(m, id).is_empty(), "tras responder, la charla de la semana ya no ofrece respuestas")
	var reac := VozEscrita.reaccion(m, id, "escuchar")
	_check(String(reac.get("texto", "")) != "" and String(reac.get("quien", "")) != "", "el personaje contesta tu respuesta con su voz")
	var otro := String(m.estado.gabinete[5])
	var rel1 := m.mod.profundidad.relacion(otro)
	_check(bool(CharlaPersonajes.responder(m, otro, "exigir")["ok"]) and m.mod.profundidad.relacion(otro) < rel1, "exigir baja la relación de otro ministro")
	m.terminar_turno()
	_check(CharlaPersonajes.puede(m, id), "a la semana siguiente se puede volver a conversar")
	CharlaPersonajes.responder(m, id, "reconocer")
	m.terminar_turno()
	var g: Dictionary = JSON.parse_string(JSON.stringify(m.estado.exportar_guardado(Datos.huella(datos))))
	var re := Partida.reproducir(datos, g)
	_check(re.estado.calcular_huella() == m.estado.calcular_huella(), "la partida con charlas respondidas se reproduce igual")
	_check(is_equal_approx(re.mod.profundidad.relacion(id), m.mod.profundidad.relacion(id)), "la relación tras las charlas es la misma al reproducir")
