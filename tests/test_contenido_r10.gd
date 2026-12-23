extends SceneTree
## §R10 (contenido escrito, 22-dic-2026): leyes reales como decisiones, sabor de las cartas de proyectos reales, asesores con
## historia, consejos y roces, ministros rotulados (sátira o ficción), fichas de países y acuerdos, voces regionales,
## encuestadoras con sesgo propio y rótulos de origen. Todo texto nuevo con su inglés.

var _fallos := 0
const DIGITOS := ["0", "1", "2", "3", "4", "5", "6", "7", "8", "9"]


func _check(c: bool, msg: String) -> void:
	if not c:
		print("FALLO: ", msg)
		_fallos += 1


func _sin_cifras(t: String) -> bool:
	return not DIGITOS.any(func(d: String) -> bool: return t.contains(d))


func _init() -> void:
	var datos := Datos.cargar_todo()
	_eventos_reales(datos)
	_sabores(datos)
	_asesores(datos)
	_ministros(datos)
	_mundo(datos)
	_regiones_y_encuestas(datos)
	print("CONTENIDO R10 OK" if _fallos == 0 else "CONTENIDO R10 FALLÓ (%d)" % _fallos)
	quit(1 if _fallos > 0 else 0)


func _eventos_reales(datos: Dictionary) -> void:
	var reales: Array = datos["eventos"].filter(func(e: Dictionary) -> bool: return String(e["id"]).begins_with("evt_real_"))
	_check(reales.size() >= 36, "eventos reales en el catálogo (%d)" % reales.size())
	var en: Dictionary = Datos.leer_json("res://data/i18n/en/juego_eventos_reales.json")["textos"]
	for e in reales:
		var id := String(e["id"])
		_check(not String(e["titulo"]).begins_with("Se publica"), "%s: el título ya no es el aviso del Diario Oficial" % id)
		_check(not String(e["descripcion"]).ends_with("…"), "%s: la descripción no viene cortada" % id)
		var ops: Array = e.get("opciones", [])
		_check(ops.size() == 3, "%s: es una decisión con 3 opciones" % id)
		for i in range(ops.size()):
			var o: Dictionary = ops[i]
			_check(_sin_cifras(String(o["texto"])), "%s: la opción %d no trae cifras" % [id, i])
			for j in range(ops.size()):
				_check(j == i or not _domina(ops[i], ops[j]), "%s: la opción %d no es mejor que la %d en todo (dilema)" % [id, i, j])
			_check(String((en.get(id, {}) as Dictionary).get("opciones.%d.texto" % i, "")) != "", "%s: la opción %d tiene inglés" % [id, i])
		_check((e["meta"]["fuentes"] as Array).size() >= 1 and String(e["meta"]["fecha_real"]) != "", "%s: conserva fecha y fuente del hecho" % id)
		_check(RotuloOrigen.de_evento(e).begins_with("HECHO REAL"), "%s: rotulado como hecho real" % id)
	var ficticio: Dictionary = datos["eventos"].filter(func(e: Dictionary) -> bool: return String(e["fuente"]).contains("ficticio"))[0]
	_check(RotuloOrigen.de_evento(ficticio).begins_with("SITUACIÓN ILUSTRATIVA"), "un evento inventado se rotula ilustrativo")
	_check(RotuloOrigen.de_evento({"meta": {"fecha_real": "1973-09-11"}}).begins_with("HECHO HISTÓRICO"), "un hecho de época se rotula histórico")


func _valores(o: Dictionary) -> Dictionary:
	## Efecto inmediato y diferido por indicador, con el riesgo de ejecución en signo de «bueno».
	var v := {}
	for ef in (o["efectos"] as Array) + (o.get("diferido", {}).get("efectos", []) as Array):
		var k := String(ef["ind"])
		v[k] = float(v.get(k, 0.0)) + float(ef["delta"]) * (-1.0 if k == "riesgo_ejecucion" else 1.0)
	if o.has("riesgo"):
		v["riesgo"] = -1.0
	return v


func _domina(a: Dictionary, b: Dictionary) -> bool:
	## a es al menos igual en todo y mejor en algo que b.
	var va := _valores(a)
	var vb := _valores(b)
	var mejor := false
	for k in va.keys() + vb.keys():
		var x := float(va.get(k, 0.0))
		var y := float(vb.get(k, 0.0))
		if x < y:
			return false
		mejor = mejor or x > y
	return mejor


func _sabores(datos: Dictionary) -> void:
	var distintos := {}
	var reales := 0
	for c in datos["cartas"]:
		if not String(c["id"]).begins_with("real_"):
			continue
		reales += 1
		var s := SaboresReales.de(c)
		_check(s != "", "%s: tiene sabor" % c["id"])
		_check(not s.contains("{"), "%s: el sabor no deja marcas sin llenar" % c["id"])
		distintos[s] = true
	_check(reales >= 1600, "cartas de proyectos reales (%d)" % reales)
	_check(distintos.size() >= 300, "los sabores no se repiten en bloque (%d distintos)" % distintos.size())
	var curada: Dictionary = datos["cartas"].filter(func(c: Dictionary) -> bool: return String(c.get("sabor", "")) != "")[0]
	_check(SaboresReales.de(curada) == String(curada["sabor"]), "una carta con sabor propio lo conserva")
	var en: Dictionary = Datos.leer_json("res://data/i18n/en/sabores_reales.json")["textos"]
	_check(en.size() >= 100, "el sabor tiene inglés (%d líneas)" % en.size())


func _asesores(datos: Dictionary) -> void:
	var a: Array = datos["asesores"]
	_check(a.size() >= 20, "unos 20 asesores (%d)" % a.size())
	var ids: Array = a.map(func(x: Dictionary) -> String: return String(x["id"]))
	var nombres := {}
	for x in a:
		_check(String(x.get("historia", "")).length() > 40, "%s: tiene historia" % x["id"])
		for s in ["aprobacion_baja", "caja_baja", "congreso_dificil", "equipo_dividido", "buen_momento"]:
			_check(String((x.get("consejos", {}) as Dictionary).get(s, "")) != "", "%s: consejo para %s" % [x["id"], s])
		_check(ids.has(String(x.get("roce", {}).get("con", ""))) and String(x["roce"]["con"]) != String(x["id"]), "%s: su roce es con otro asesor del catálogo" % x["id"])
		_check(not nombres.has(String(x["nombre"])), "%s: nombre único" % x["id"])
		nombres[String(x["nombre"])] = true
	_check(ConsejosAsesores.situacion({"aprobacion": 30.0, "fiscal": 50.0, "capital": 50.0, "cohesion": 50.0}) == "aprobacion_baja", "aprobación baja")
	_check(ConsejosAsesores.situacion({"aprobacion": 38.0, "fiscal": 20.0, "capital": 50.0, "cohesion": 50.0}) == "caja_baja", "gana el indicador más apretado")
	_check(ConsejosAsesores.situacion({"aprobacion": 60.0, "fiscal": 60.0, "capital": 60.0, "cohesion": 60.0}) == "buen_momento", "buen momento")
	var m := AyudaV2.gobierno(datos, 7)
	m.estado.asesores.assign(["as_economista", "as_sindicalista"])
	_check(not ConsejosAsesores.de_la_semana(m).is_empty(), "con asesores hay consejo de la semana")
	_check(not ConsejosAsesores.roce_en_equipo(m).is_empty(), "dos asesores que chocan muestran su roce")
	var en: Dictionary = Datos.leer_json("res://data/i18n/en/asesores.json")["textos"]
	for x in a:
		_check(String((en.get(String(x["id"]), {}) as Dictionary).get("historia", "")) != "", "%s: historia en inglés" % x["id"])


func _ministros(datos: Dictionary) -> void:
	var ms: Array = datos["ministros"]
	var guinos := ms.filter(func(x: Dictionary) -> bool: return bool(x.get("guino", false)))
	_check(guinos.size() == 75, "75 ministros con alias de guiño, rotulados como sátira (%d)" % guinos.size())
	var bios := {}
	for x in ms:
		bios[String(x["bio"]).split(". ")[0]] = true
	_check(bios.size() == ms.size(), "cada ministro tiene una biografía propia (%d de %d)" % [bios.size(), ms.size()])
	_check(TableroGabinete.texto_previa(guinos[0], "").contains("Sátira"), "la ficha del candidato dice si el alias es sátira")
	var en: Dictionary = Datos.leer_json("res://data/i18n/en/ministros.json")["textos"]
	_check(ms.all(func(x: Dictionary) -> bool: return String((en.get(String(x["id"]), {}) as Dictionary).get("alias", "")) != ""), "cada alias tiene inglés")


func _mundo(datos: Dictionary) -> void:
	for iso in ["ARG", "PER", "BOL", "CHN", "USA", "BRA"]:
		_check(not TextosMundo.pais(iso).is_empty(), "%s: ficha escrita" % iso)
	for a in datos["acuerdos"]["lista"]:
		_check(TextosMundo.linea_acuerdo(String(a["id"])) != "", "%s: qué gana y qué cede Chile" % a["id"])
	var en: Dictionary = Datos.leer_json("res://data/i18n/en/mundo.json")["textos"]
	_check(en.size() >= 193 * 5, "los 193 países tienen nombre y región en inglés (%d textos)" % en.size())


func _regiones_y_encuestas(datos: Dictionary) -> void:
	var rv: Dictionary = datos["regiones_voz"]
	for k in rv["regiones"]:
		_check(String(rv["regiones"][k].get("identidad", "")).length() > 40, "%s: perfil escrito" % k)
	for t in rv["lineas"]:
		for s in rv["lineas"][t]:
			_check((rv["lineas"][t][s] as Array).size() >= 7, "%s/%s: al menos 7 líneas" % [t, s])
	for e in datos["leyes"]["prensa"]["encuestadoras"]:
		_check(EncuestasTextos.ficha(String(e["id"])).size() == 3, "%s: ficha de la encuestadora" % e["id"])
