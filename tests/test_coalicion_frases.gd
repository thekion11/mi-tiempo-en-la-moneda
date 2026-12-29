extends SceneTree
## Semana 29-dic, punto 22: quien preside cada partido de la coalición tiene frases propias (data/figuras_entorno.json › lineas), todas
## distintas, y el panel de coalición muestra una bajo su nombre: del tipo que pide su ánimo (saludo, apoyo o crítica), fija en la semana y
## distinta otras semanas. Solo presentación: mirar el panel no cambia la huella.

var _fallos := 0


func _check(c: bool, msg: String) -> void:
	if not c:
		print("FALLO: ", msg)
		_fallos += 1


func _textos(n: Node, res: Array) -> void:
	if n is Label:
		res.append((n as Label).text)
	for h in n.get_children():
		_textos(h, res)


func _init() -> void:
	var datos := Datos.cargar_todo()
	var lideres := 0
	var vistas := {}
	for id in FichasPersonajes.entorno():
		var f: Dictionary = FichasPersonajes.entorno()[id]
		if not String(id).begins_with("coalicion:"):
			continue
		lideres += 1
		var propias := 0
		for tipo in ["saludo", "apoyo", "critica"]:
			for x in f.get("lineas", {}).get(tipo, []):
				propias += 1
				_check(not vistas.has(x), "%s repite una frase de %s: %s" % [id, str(vistas.get(x, "")), x])
				vistas[x] = id
				_check(not ("Presidente" in String(x) or "Presidenta" in String(x)), "%s: la frase no trata al jugador con género: %s" % [id, x])
		_check(propias >= 4, "%s tiene al menos 4 frases propias (%d)" % [id, propias])
	_check(lideres == 15, "hay 15 líderes de partidos aliados (%d)" % lideres)
	_check(vistas.size() >= 60, "al menos 60 frases distintas entre los 15 (%d)" % vistas.size())
	var m := AyudaV2.gobierno(datos, 38)
	m.unirse_coalicion("compromiso_civico")
	var h0 := m.estado.calcular_huella()
	var pc := PanelCoalicion.crear(m, func(_t: String) -> void: pass, func() -> void: pass)
	var tx: Array = []
	_textos(pc, tx)
	var mostradas := 0
	for pid in m.coalicion.partidos:
		var lider: Dictionary = FichasPersonajes.entorno().get("coalicion:" + String(pid), {})
		if lider.is_empty() or m.coalicion.partidos[pid].has("basado_en"):
			continue
		var fr := PanelCoalicion.frase_lider(m, String(pid), lider)
		_check(fr != "" and not "{sigla}" in fr, "%s: el panel tiene una frase con la sigla puesta" % pid)
		if tx.has("«%s»" % fr):
			mostradas += 1
		else:
			_check(false, "%s: su frase no aparece en el panel: %s" % [pid, fr])
		_check(PanelCoalicion.frase_lider(m, String(pid), lider) == fr, "%s: la misma semana, la misma frase" % pid)
	_check(mostradas >= 10, "el panel muestra la frase de cada líder (%d)" % mostradas)
	_check(m.estado.calcular_huella() == h0, "mirar el panel y sus frases no cambia la huella")
	_check(PanelCoalicion.animo_lider(m, "compromiso_civico") in ["saludo", "apoyo", "critica"], "un aliado tiene ánimo")
	var no_aliado := ""
	for pid in m.coalicion.partidos:
		if not m.estado.coalicion.has(pid):
			no_aliado = String(pid)
			break
	_check(no_aliado == "" or PanelCoalicion.animo_lider(m, no_aliado) == "saludo", "quien no es aliado saluda")
	m.estado.coalicion["compromiso_civico"]["satisfaccion"] = 5.0
	_check(PanelCoalicion.animo_lider(m, "compromiso_civico") == "critica", "con malestar, critica")
	m.estado.coalicion["compromiso_civico"]["satisfaccion"] = 100.0
	_check(PanelCoalicion.animo_lider(m, "compromiso_civico") == "apoyo" or not m.mod.tension.amenaza("compromiso_civico").is_empty(), "satisfecho, apoya")
	var lc: Dictionary = FichasPersonajes.entorno()["coalicion:compromiso_civico"]
	var distintas := {}
	for _s in range(4):
		distintas[PanelCoalicion.frase_lider(m, "compromiso_civico", lc)] = true
		m.terminar_turno()
	_check(distintas.size() >= 2, "la frase cambia entre semanas (%d en 4 semanas)" % distintas.size())
	pc.free()
	m.cerrar()
	print("líderes: %d · frases distintas: %d · mostradas en el panel: %d" % [lideres, vistas.size(), mostradas])
	if _fallos == 0:
		print("OK test_coalicion_frases")
	quit(1 if _fallos > 0 else 0)
