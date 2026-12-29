extends SceneTree
## Semana 29-dic, punto 21: la gira, el rival con nombre, el foco de la semana y las secuelas de la noche salen en los titulares. Cada módulo
## deja en el registro el tipo de hecho («prensa») y el titular corto («ref»), HechosPrensa los lee igual que GDScript y el núcleo C++, cada
## tipo tiene titulares en todos los tonos (varias plantillas, elegidas con el hash de la edición) y la edición sigue con su tope de hechos.

const NUEVOS := ["gira", "gira_vuelta", "rival_ataca", "rival_retrocede", "foco", "foco_descuido", "noche"]

var _fallos := 0


func _check(c: bool, msg: String) -> void:
	if not c:
		print("FALLO: ", msg)
		_fallos += 1


func _textos(datos: Dictionary) -> void:
	var tit: Dictionary = TextosPrensa.datos()["titulares"]
	var refs: Dictionary = TextosPrensa.datos()["refs"]
	var hechos: Dictionary = datos["leyes"]["prensa"]["hechos"]
	for tipo in NUEVOS:
		_check(hechos.has(tipo), "%s tiene peso y valencia en leyes.json › prensa › hechos" % tipo)
		_check(float(hechos.get(tipo, {}).get("peso", 99.0)) <= 4.0, "%s no le gana a leyes, escándalos ni crisis (peso ≤ 4)" % tipo)
		for tono in ["favorable", "neutral", "hostil"]:
			var l: Array = tit["base"].get(tipo, {}).get(tono, [])
			_check(l.size() >= 3, "%s/%s tiene al menos 3 titulares (%d)" % [tipo, tono, l.size()])
	for t in datos["leyes"]["prensa"]["temas"]:
		_check(refs.has("tema_" + String(t["id"])), "el tema %s tiene su texto para el titular del foco" % t["id"])
	for k in datos["leyes"]["noche_moneda"]["prensa"]:
		var r := String(datos["leyes"]["noche_moneda"]["prensa"][k])
		_check(r.begins_with("@") and refs.has(r.substr(1)), "la secuela %s tiene su texto de prensa" % k)
	var vistos := {}
	for md in datos["leyes"]["prensa"]["medios"]:
		for tipo in NUEVOS:
			for tono in ["favorable", "neutral", "hostil"]:
				for h in range(6):
					var ref := "@tema_salud" if tipo.begins_with("foco") else ("@noche_filtra" if tipo == "noche" else ("Biobío|Arica y Parinacota|Ñuble" if tipo.begins_with("gira") else "Ana Rivas Toro"))
					var s := TextosPrensa.titular({"tipo": tipo, "tono": tono, "ref": ref, "cifra": 0.0, "h": h}, String(md["estilo"]))
					var ini := s.trim_prefix("¡").left(1)
					_check(s != "" and not "{" in s and ini == ini.to_upper(), "titular bien armado: %s" % s)
					_check(not "@" in s, "la referencia se cambia por su texto: %s" % s)
					vistos[s] = true
	print("titulares distintos armados para los tipos nuevos: %d" % vistos.size())
	# Las regiones de una gira se unen con «y» antes de la última (también si una lleva «y» en el nombre), y con «and» en inglés.
	_check(TextosPrensa.ref("Biobío|Arica y Parinacota|Ñuble") == "Biobío, Arica y Parinacota y Ñuble", "lista de regiones: %s" % TextosPrensa.ref("Biobío|Arica y Parinacota|Ñuble"))
	_check(TextosPrensa.ref("Biobío|Ñuble") == "Biobío y Ñuble" and TextosPrensa.ref("Ñuble") == "Ñuble", "dos regiones y una sola")
	_check(not "|" in TextosPrensa.titular({"tipo": "gira", "tono": "neutral", "ref": "Biobío|Ñuble", "cifra": 0.0, "h": 0}, "sobrio"), "el titular no muestra el separador")
	var loc := TranslationServer.get_locale()
	TranslationServer.set_locale("en")
	_check(TextosPrensa.ref("Biobío|Maule|Ñuble") == "Biobío, Maule and Ñuble", "en inglés: %s" % TextosPrensa.ref("Biobío|Maule|Ñuble"))
	_check(Idioma.ref("Biobío|Ñuble") == "Biobío and Ñuble", "Idioma.ref en inglés: %s" % Idioma.ref("Biobío|Ñuble"))
	TranslationServer.set_locale(loc)


func _semana(m: MotorTurno) -> void:
	m.terminar_turno()


func _jugar(datos: Dictionary, gd: bool) -> Dictionary:
	## Misma partida y mismas acciones; devuelve {tipos: {tipo: n}, eds: ediciones, maxh}.
	Nativo.forzar_gdscript = gd
	var m := AyudaV2.gobierno(datos, 29)
	var tipos := {}
	var maxh := 0
	var k := int(datos["leyes"]["prensa"]["hechos_por_edicion"])
	var regs: Array = []
	for r in m.regiones.catalogo:
		if not (datos["leyes"]["giras"]["excluidas"] as Array).has(String(r["id"])) and regs.size() < 2:
			regs.append(String(r["id"]))
	var giro := false
	var eds: Array = []
	for s in range(40):
		if not giro and bool(m.mod.giras.verificar(regs, 1)["ok"]):
			giro = bool(m.mod.giras.iniciar(regs, 1)["ok"])
		if m.mod.foco.ofrecido() and m.mod.foco.elegido() == "":
			m.mod.foco.elegir(String(m.mod.foco.temas()[s % m.mod.foco.temas().size()]["id"]))
		if s == 6:  # el rival y una secuela de la noche, con el detalle que dejan sus módulos
			m.estado.registrar_accion("rival_reaccion", {"rival": "x", "clave": "escandalo", "fuerza": 60.0, "prensa": "rival_ataca", "ref": "Ana Rivas Toro"})
			m.estado.registrar_accion("noche", {"accion": "secuela", "t": "filtra", "k": "filtra", "pj": "x", "prensa": "noche", "ref": "@noche_filtra"})
			m.estado.registrar_accion("noche", {"accion": "secuela", "t": "x", "k": "descanso", "pj": "x"})  # una secuela sin efecto público no es noticia
		_semana(m)
		var ed := m.mod.prensa.ultima()  # se guardan solo las últimas ediciones: se cuentan semana a semana
		maxh = maxi(maxh, (ed.get("hechos", []) as Array).size())
		eds.append(ed.duplicate(true))
		for h in ed.get("hechos", []):
			tipos[String(h["tipo"])] = int(tipos.get(String(h["tipo"]), 0)) + 1
	var hu := m.estado.calcular_huella()
	_check(giro, "la partida sale de gira")
	_check(maxh <= k, "la edición no pasa de %d hechos (%d)" % [k, maxh])
	m.cerrar()
	return {"tipos": tipos, "eds": eds, "huella": hu}


func _init() -> void:
	var datos := Datos.cargar_todo()
	_textos(datos)
	var g := _jugar(datos, true)
	print("hechos por tipo (GDScript): ", g["tipos"])
	for tipo in ["gira", "gira_vuelta", "foco", "rival_ataca", "noche"]:
		_check(int(g["tipos"].get(tipo, 0)) > 0, "«%s» llega a una edición" % tipo)
	for ed in g["eds"]:
		for h in ed["hechos"]:
			_check(String(h["tipo"]) != "noche" or String(h["ref"]) == "@noche_filtra", "una secuela sin efecto público no es noticia")
			_check(not String(h["tipo"]).begins_with("gira") or not ", " in String(h["ref"]), "la gira guarda sus regiones como lista: %s" % h["ref"])
	Nativo.forzar_gdscript = false  # si no, disponible() responde que no hay núcleo C++
	if Nativo.disponible("NucleoPrensa"):
		var n := _jugar(datos, false)
		_check(n["eds"] == g["eds"], "el núcleo C++ arma las mismas ediciones que GDScript")
		_check(n["huella"] == g["huella"], "y la misma huella")
	else:
		print("(sin núcleo C++: solo GDScript)")
	Nativo.forzar_gdscript = false
	if _fallos == 0:
		print("OK test_prensa_hechos_semana")
	quit(1 if _fallos > 0 else 0)
