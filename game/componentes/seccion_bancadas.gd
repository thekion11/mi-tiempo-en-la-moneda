class_name SeccionBancadas
extends RefCounted
## Bancadas del Congreso en la pestaña Congreso (sim/bancadas.gd; dueño, 15-dic-2026, idea 1). Arriba, las jefaturas de bancada con su
## cara, sus escaños y su confianza en ti (y si recuerdan una promesa rota). Abajo, cada proyecto que todavía se vota: votos esperados contra
## el mínimo y, al abrirlo, las bancadas que aún pueden cambiar su voto. «Negociar» abre una charla con la jefatura de esa bancada: dice
## cómo vota y qué recuerda, y ofrece las cartas de la negociación (cargo, obra en su región o cambio al proyecto) con su costo y los votos
## que ganas. Solo presentación: las acciones van a motor.mod.bancadas.negociar.

static var abierto: String = ""  # proyecto con las bancadas desplegadas
const FILAS_MAX := 5  # bancadas negociables que se muestran por proyecto


static func crear(motor: MotorTurno, cambio: Callable, a: ArmadoPorPartes = null) -> Control:
	## Tarjeta de bancadas y negociación (null si no aplica: fuera del gobierno o sin la sección en los datos). Con `a`, las caras y
	## cada proyecto son piezas del armado por partes del Congreso (FPS 29-dic-2026).
	var bc := motor.mod.bancadas
	if not bc.activo() or motor.estado.etapa != "gobierno":
		return null
	var col := FilasUI.col(8)
	col.name = "SeccionBancadas"
	col.add_child(Tema.etiqueta(Idioma.t("BANCADAS DEL CONGRESO"), 10, Tema.ORO, true))
	col.add_child(Tema.etiqueta(Idioma.t("Cada bancada vota según su línea, lo que pide y lo que recuerda de ti. Antes de una votación puedes negociar con su jefatura."), 12, Tema.TEXTO_SUAVE))
	ArmadoPorPartes.en(a, col, func() -> Node: return _caras(motor))
	var lista := bc.negociables()
	if lista.is_empty():
		ArmadoPorPartes.en(a, col, func() -> Node: return Tema.etiqueta(Idioma.t("No hay proyectos por votar: cuando presentes uno podrás negociar sus votos aquí."), 12, Tema.TEXTO_SUAVE))
	for x in lista:
		ArmadoPorPartes.en(a, col, func() -> Node: return _proyecto(motor, x, cambio))
	var prom := bc.promesas()
	if not prom.is_empty():
		ArmadoPorPartes.en(a, col, func() -> Node: return Tema.etiqueta(Idioma.t("Obras prometidas: %s") % ", ".join(prom.map(func(p: Dictionary) -> String:
			return Idioma.t("%s en %s (vence en %d sem.)") % [String(motor.coalicion.partidos[p["b"]]["sigla"]), Bancadas.nombre_region(motor, String(p["region"])), maxi(0, int(p["vence"]) - motor.eventos.semana_abs())])), 11, Tema.ORO, false, 600))
	ArmadoPorPartes.en(a, col, func() -> Node: return FilasUI.nota(Idioma.t("Partidos y jefaturas de bancada ficticios; votos, cargos y costos ilustrativos.")))
	return FilasUI.tarjeta(col, Tema.PANEL)


static func _caras(motor: MotorTurno) -> Control:
	## Las jefaturas de bancada con su cara, sigla, escaños en la Cámara y confianza (rojo si recuerdan una promesa rota).
	var flujo := HFlowContainer.new()
	flujo.name = "CarasBancadas"
	flujo.add_theme_constant_override("h_separation", 6)
	flujo.add_theme_constant_override("v_separation", 6)
	var cam := motor.legal.composicion(motor.estado, true)
	var sen := motor.legal.composicion(motor.estado, false)
	flujo.add_child(_chip(Elenco.de("congreso")["nombre"], "", "congreso", Idioma.t("TU BANCADA"), Idioma.t("%d dip. · %d sen.") % [int(cam["propios"]), int(sen["propios"])], Tema.ORO))
	var bs := motor.mod.bancadas.lista()
	var dip := motor.mod.bancadas.asientos_de(bs, true, int(cam["total"]) - int(cam["propios"]))  # los mismos escaños de la proyección
	var sena := motor.mod.bancadas.asientos_de(bs, false, int(sen["total"]) - int(sen["propios"]))
	for i in range(bs.size()):
		var b: Dictionary = bs[i]
		var mem := motor.mod.bancadas.memoria(String(b["id"]))
		var color := Tema.mal() if int(mem["rotas"]) > 0 or float(b["rencor"]) > 0.0 else (Tema.bien() if bool(b["aliado"]) else Tema.TEXTO_SUAVE)
		flujo.add_child(_chip(String(b["lider"].get("nombre", "")), String(b["lider"].get("id", "")), "", String(b["sigla"]), Idioma.t("%d dip. · %d sen.") % [dip[i], sena[i]], color))
	return flujo


static func _chip(nombre: String, id: String, rol: String, sigla: String, escanos: String, color: Color) -> Control:
	var caja := PanelContainer.new()
	var sb := Tema.caja(Tema.OCEANO.lightened(0.08), 10, color, 1)
	sb.content_margin_left = 4
	sb.content_margin_right = 6
	sb.content_margin_top = 3
	sb.content_margin_bottom = 3
	caja.add_theme_stylebox_override("panel", sb)
	caja.tooltip_text = nombre
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 4)
	var cara := PersonajePixel.new()
	cara.id = id
	cara.nombre = nombre
	cara.rol = rol
	cara.encuadre = "cara"
	cara.escala = 1
	cara.animado = false
	cara.mouse_filter = Control.MOUSE_FILTER_IGNORE
	h.add_child(cara)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 0)
	v.add_child(Tema.etiqueta_corta(sigla, 11, color, true))
	v.add_child(Tema.etiqueta_corta(escanos, 10, Tema.TEXTO_SUAVE))
	h.add_child(v)
	caja.add_child(h)
	return caja


static func _proyecto(motor: MotorTurno, x: Dictionary, cambio: Callable) -> Control:
	var bc := motor.mod.bancadas
	var cid := String(x["carta_id"])
	var camara := String(x["camara"]) != "senado"
	var pr := bc.proyeccion(cid, camara)
	var v := FilasUI.col(4)
	v.add_child(Tema.etiqueta(Idioma.t(String(x["titulo"])), 13, Tema.TEXTO, true))
	var si := int(pr.get("si", 0))
	var minimo := int(pr.get("minimo", 0))
	var ok := si >= minimo
	var nombres: Dictionary = motor.catalogo_leyes["congreso"]["nombres"]
	v.add_child(Tema.etiqueta(Idioma.t("%s: %d votos esperados de %d necesarios · %s") % [Idioma.t(String(nombres["camara" if camara else "senado"])), si, minimo,
		(Idioma.t("sobran %d") % (si - minimo)) if ok else (Idioma.t("faltan %d") % (minimo - si))], 12, Tema.bien() if ok else Tema.mal(), false, 600))
	v.add_child(FilasUI.chip_barra(100.0 * float(si) / float(maxi(1, int(pr.get("total", 1)))), Tema.bien() if ok else Tema.mal()))
	var neg: Dictionary = bc.proyecto(cid).get("neg", {})
	if not neg.is_empty():
		v.add_child(Tema.etiqueta(Idioma.t("Negociado: +%d diputados y +%d senadores · %s") % [int(neg["camara"]), int(neg["senado"]), Tema.cuantos((neg["ofertas"] as Array).size(), "oferta", "ofertas")], 11, Tema.ORO, false, 600))
	var b := Tema.boton(Idioma.t("Ocultar bancadas") if abierto == cid else Idioma.t("Ver bancadas y negociar"), Tema.PANEL.lightened(0.12), Tema.TEXTO, 13, 44)
	b.name = "NegociarProyecto"
	b.pressed.connect(func() -> void:
		abierto = "" if abierto == cid else cid
		cambio.call(""))
	v.add_child(b)
	if abierto == cid:
		var filas: Array = (pr.get("filas", []) as Array).filter(func(f: Dictionary) -> bool: return int(f["escanos"]) > int(f["si"]))
		filas.sort_custom(func(a: Dictionary, c: Dictionary) -> bool: return int(a["escanos"]) - int(a["si"]) > int(c["escanos"]) - int(c["si"]))
		for f in filas.slice(0, FILAS_MAX):
			v.add_child(_fila_bancada(motor, cid, f, cambio))
		if filas.is_empty():
			v.add_child(Tema.etiqueta(Idioma.t("Todas las bancadas que podían sumarse ya votan contigo."), 11, Tema.TEXTO_SUAVE))
	return FilasUI.tarjeta(v, Tema.OCEANO.lightened(0.06), Tema.ORO if abierto == cid else Color(0, 0, 0, 0))


static func _fila_bancada(motor: MotorTurno, cid: String, f: Dictionary, cambio: Callable) -> Control:
	var bid := String(f["id"])
	var p: Dictionary = motor.coalicion.partidos[bid]
	var l: Dictionary = p.get("lider", {})
	var h := HBoxContainer.new()
	h.name = "Bancada_" + bid
	h.add_theme_constant_override("separation", 8)
	var cara := PersonajePixel.new()
	cara.id = String(l.get("id", ""))
	cara.nombre = String(l.get("nombre", ""))
	cara.encuadre = "cara"
	cara.escala = 2
	cara.animado = false
	cara.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	h.add_child(cara)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 1)
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	v.add_child(Tema.etiqueta("%s · %s" % [String(p["sigla"]), String(l.get("nombre", ""))], 12, Tema.TEXTO, false, 600))
	var mem := motor.mod.bancadas.memoria(bid)
	var extra := Idioma.t(" · recuerda una promesa rota") if int(mem["rotas"]) > 0 else (Idioma.t(" · negociado +%d") % int(f["neg"]) if int(f["neg"]) > 0 else "")
	v.add_child(Tema.etiqueta(Idioma.t("%d de %d a favor%s") % [int(f["si"]), int(f["escanos"]), extra], 11, Tema.mal() if int(mem["rotas"]) > 0 else Tema.TEXTO_SUAVE))
	h.add_child(v)
	var b := Tema.boton(Idioma.t("Negociar"), Tema.ROJO, Tema.TEXTO, 13, 44)
	b.name = "Negociar"
	b.disabled = int(f["neg"]) > 0
	b.pressed.connect(func() -> void: charla(b, motor, cid, bid, cambio))
	h.add_child(b)
	return h


static func linea_jefatura(motor: MotorTurno, bid: String, cid: String) -> String:
	## Lo que dice la jefatura al sentarse a negociar: cómo vota su bancada y qué recuerda.
	var mem := motor.mod.bancadas.memoria(bid)
	var cat := String(motor._cartas_por_id[cid].get("categoria", ""))
	var p: Dictionary = motor.coalicion.partidos[bid]
	var base := Idioma.t("Este proyecto es justo lo que pedimos, pero los votos no salen gratis.") if p["categorias_pedidas"].has(cat) else \
		(Idioma.t("A mi bancada este proyecto no le gusta nada. Para moverla, necesito algo concreto.") if p["categorias_rechazadas"].has(cat) else Idioma.t("Mi bancada todavía no decide. ¿Qué nos ofrece?"))
	if int(mem["rotas"]) > 0:
		base = Idioma.t("La última vez nos prometió una obra y no cumplió. ") + base
	elif int(mem["ap"]) > 1:
		base += Idioma.t(" Ya le hemos ayudado antes: esta vez sale más caro.")
	return base


static func charla(desde: Node, motor: MotorTurno, cid: String, bid: String, cambio: Callable) -> DialogoPersonaje:
	## Charla con la jefatura de la bancada: su línea y las ofertas como cartas (costo y votos que ganas).
	var bc := motor.mod.bancadas
	var p: Dictionary = motor.coalicion.partidos[bid]
	var l: Dictionary = p.get("lider", {})
	var quien := String(l.get("nombre", ""))
	var mem := bc.memoria(bid)
	var linea := {"quien": quien, "id": String(l.get("id", "")), "rol": "", "cargo": Idioma.t("Jefatura de bancada · %s") % String(p["sigla"]),
		"texto": linea_jefatura(motor, bid, cid), "emocion": "molesto" if int(mem["rotas"]) > 0 else "neutral"}
	var ops: Array = []
	for o in bc.cfg()["ofertas"]:
		var oid := String(o["id"])
		var v := bc.verificar(cid, bid, oid)
		var g := bc.ganancia(cid, bid, oid)
		var cs := bc.costos(oid, bid)
		var detalle := (Idioma.t("+%d diputados y +%d senadores · %s") % [g[0], g[1], _costo_texto(cs, o)]) if bool(v["ok"]) else Razones.texto(v)
		ops.append({"texto": Idioma.t(String(o["titulo"])), "detalle": detalle, "accion": func() -> void:
			var r := bc.negociar(cid, bid, oid)
			cambio.call((Idioma.t("%s acepta: ganas %d diputados y %d senadores.") % [String(p["sigla"]), int(r["ganancia"][0]), int(r["ganancia"][1])]) if bool(r["ok"]) else Razones.texto(r))})
	ops.append({"texto": Idioma.t("Dejarlo para otra vez"), "detalle": Idioma.t("No ofreces nada y la bancada vota como iba a votar."), "accion": func() -> void: pass})
	return DialogoPersonaje.abrir(PrimeraVez.capa_de(desde), [linea], ops)


static func _costo_texto(cs: Dictionary, o: Dictionary) -> String:
	var partes: Array[String] = []
	if float(cs["capital"]) > 0.0:
		partes.append(Idioma.t("%s de capital") % Tema.num(float(cs["capital"])))
	if float(cs["cohesion"]) > 0.0:
		partes.append(Idioma.t("%s de cohesión") % Tema.num(float(cs["cohesion"])))
	if float(cs["aprobacion"]) > 0.0:
		partes.append(Idioma.t("%s de aprobación") % Tema.num(float(cs["aprobacion"])))
	if float(cs["fiscal"]) > 0.0:
		partes.append(Idioma.t("%s de caja en %d semanas") % [Tema.num(float(cs["fiscal"])), int(o.get("semanas", 0))])
	if o.has("recorte"):
		partes.append(Idioma.t("el proyecto rinde %s menos") % Tema.pct(float(o["recorte"]) * 100.0))
	return Idioma.t("cuesta ") + (", ".join(partes) if not partes.is_empty() else Idioma.t("nada"))
