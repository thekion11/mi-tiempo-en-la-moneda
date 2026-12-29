extends SceneTree
## Lo que piden los bandos de las épocas (29-dic-2026; sim/epoca.gd › _partido, sim/escenario.gd › LISTAS; docs/EPOCAS.md):
## - en los 79 gobiernos, cada bando llega a la partida con sus propias `categorias_pedidas`, `categorias_rechazadas` y
##   `ministerios_pedidos` (no las del partido de hoy en que se basa): ninguno pide lo que rechaza ni rechaza lo que pide;
## - las cartas que pide son de su primer tema con cartas de gobierno en el mazo de la época (nunca las de la oposición), si tiene alguno;
## - los encomenderos de 1541 piden economía y seguridad (antes, educación, salud y social), también dentro del motor;
## - la seguridad del escenario rechaza listas con ids que el juego no tiene, repetidos o que no son listas.

var fallos := 0


func _check(cond: bool, msg: String) -> void:
	if not cond:
		fallos += 1
		print("FALLO: ", msg)


func _partido(datos: Dictionary, esc: Variant) -> Dictionary:
	var respuestas: Array[Dictionary] = []
	for p in datos["ideologia"]["preguntas"]:
		respuestas.append(p["opciones"][1])
	var partido := GeneradorPartido.construir_partido("Partido Prueba", "PRU", "metropolitana", respuestas, datos["ideologia"])
	partido["escenario"] = esc
	return partido


func _cruza(a: Array, b: Array) -> bool:
	for x in a:
		if b.has(x):
			return true
	return false


func _gobiernos() -> Array:
	var out: Array = []
	for e in Epoca.indice().get("epocas", []):
		for g in e.get("gobiernos", []):
			out.append(String(g["id"]))
	return out


func _todos(datos: Dictionary) -> void:
	var gobs := _gobiernos()
	_check(gobs.size() >= 79, "están los 79 gobiernos (hay %d)" % gobs.size())
	var bandos := 0
	var malos: Array = []
	var sin_cartas: Array = []
	for gid in gobs:
		var esc := Epoca.a_escenario(datos, Epoca.epoca_de(gid), gid)
		_check(Escenario.errores(esc, datos).is_empty(), "%s: el escenario pasa la revisión (%s)" % [gid, str(Escenario.errores(esc, datos))])
		var cat := {}
		for p in Escenario.catalogo_partidos(datos, esc):
			cat[String(p["id"])] = p
		var g := Epoca.gobierno(Epoca.epoca_de(gid), gid)
		var agregar: Array = esc["partidos"]["agregar"]
		var temas := EscenarioCartas.temas(datos, esc)
		for i in (g.get("bandos", []) as Array).size():
			var b: Dictionary = g["bandos"][i]
			var q: Dictionary = cat.get(String(agregar[i]["id"]), {})
			bandos += 1
			var pide: Array = q.get("categorias_pedidas", [])
			var rechaza: Array = q.get("categorias_rechazadas", [])
			if pide != b["categorias_pedidas"] or rechaza != b["categorias_rechazadas"] or q.get("ministerios_pedidos", []) != b["ministerios_pedidos"] \
					or _cruza(pide, b["categorias_rechazadas"]) or _cruza(rechaza, b["categorias_pedidas"]) or not _cruza(pide, b["categorias_pedidas"]) \
					or not (b["categorias_pedidas"] as Array).has(String(q.get("peticion", {}).get("categoria_carta", ""))):
				malos.append("%s/%s" % [gid, String(b["id"])])
			var con_cartas: Array = (b["categorias_pedidas"] as Array).filter(func(x: Variant) -> bool: return temas.has(String(x)))
			if not con_cartas.is_empty() and String(q.get("peticion", {}).get("categoria_carta", "")) != String(con_cartas[0]):
				sin_cartas.append("%s/%s" % [gid, String(b["id"])])
	_check(bandos >= 488, "se revisan los 488 bandos (%d)" % bandos)
	_check(malos.is_empty(), "%d bandos con exigencias que no son las suyas: %s" % [malos.size(), str(malos.slice(0, 8))])
	_check(sin_cartas.is_empty(), "%d bandos piden cartas de un tema sin cartas de gobierno: %s" % [sin_cartas.size(), str(sin_cartas.slice(0, 8))])


func _encomenderos(datos: Dictionary) -> void:
	var gid := "gob_valdivia_1541"
	var esc := Epoca.a_escenario(datos, Epoca.epoca_de(gid), gid)
	var m := Partida.crear(datos, 13, _partido(datos, esc))
	var p: Dictionary = m.coalicion.partidos.get("ep_conquistadores_1541", {})
	_check(not p.is_empty(), "1541: los encomenderos están en la partida")
	var pide: Array = p.get("categorias_pedidas", [])
	_check(pide.has("economia") and pide.has("seguridad"), "1541: los encomenderos piden economía y seguridad (%s)" % str(pide))
	_check(not pide.has("educacion") and not pide.has("salud"), "1541: los encomenderos ya no piden educación ni salud (%s)" % str(pide))
	_check(String(p.get("peticion", {}).get("categoria_carta", "")) in ["seguridad", "economia"], "1541: piden cartas de su tema")
	gid = "gob_balmaceda_1886"
	esc = Epoca.a_escenario(datos, Epoca.epoca_de(gid), gid)
	for q in Escenario.catalogo_partidos(datos, esc):
		if String(q["id"]) == "ep_liberal_opositor_1886":
			_check(String(q["peticion"]["categoria_carta"]) == "politica", "1886: los liberales opositores piden cartas de política, no de oposición (%s)" % str(q["peticion"]))


func _seguridad(datos: Dictionary) -> void:
	var base := {"formato": "escenario-mis-anos-en-la-moneda", "version": 1, "id": "prueba_listas", "titulo": "Prueba"}
	for malo in [["tema_fantasma"], ["economia", "economia"], "economia", [7]]:
		var esc := base.duplicate(true)
		esc["partidos"] = {"cambiar": {String(datos["coalicion"][0]["id"]): {"categorias_pedidas": malo}}}
		_check(not Escenario.errores(esc, datos).is_empty(), "lista mala rechazada: %s" % str(malo))
	var bueno := base.duplicate(true)
	var pid := String(datos["coalicion"][0]["id"])
	bueno["partidos"] = {"cambiar": {pid: {"categorias_pedidas": ["obras"], "categorias_rechazadas": [], "ministerios_pedidos": ["min_obras"]}}}
	_check(Escenario.errores(bueno, datos).is_empty(), "lista buena aceptada: %s" % str(Escenario.errores(bueno, datos)))
	var q: Dictionary = {}
	for p in Escenario.catalogo_partidos(datos, bueno):
		if String(p["id"]) == pid:
			q = p
	_check(q.get("categorias_pedidas") == ["obras"] and (q.get("categorias_rechazadas") as Array).is_empty() and q.get("ministerios_pedidos") == ["min_obras"], "cambiar copia las listas")


func _init() -> void:
	var datos := Datos.cargar_todo()
	_todos(datos)
	_encomenderos(datos)
	_seguridad(datos)
	print("test_bandos_exigencias: %s" % ("OK" if fallos == 0 else "%d FALLOS" % fallos))
	quit(1 if fallos > 0 else 0)
