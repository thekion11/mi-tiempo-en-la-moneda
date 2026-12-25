extends SceneTree
## Figuras de las épocas (docs/EPOCAS.md «Figuras»; dueño, 22-dic-2026: «la idea es tambien poder ser cualquier politico ya fallecido»).
## Comprueba: cada figura de data/epocas/figuras.json murió el 2021-12-22 o antes, trae su fuente, no está entre las formas vetadas y su
## bando es un bando de su gobierno; la copia del escenario de cada figura es válida y sin nombres vetados; jugar como una figura de 1891,
## 1938 y 1970 empieza en la campaña de ese gobierno, en su partido, con su nombre y su cargo a la vista (ficha y afiliación), con el rival
## real cuando corresponde; replay, guardado e instantánea iguales (también sin los paquetes); «Cambiaste la historia» y no «Mejor que el
## original»; campos `jugador.cargo` y `jugador.resena` inválidos rechazados en GDScript y en Python; la lista y la ficha caben en 390 px.

const CORTE := "2021-12-22"
const CARPETA := "user://prueba_figuras"
const MUESTRAS := [  # [gobierno, época, figura, rival esperado ("" = sin rival real), semilla]
	["gob_jorge_montt_1891", "republica_parlamentaria", "fig_federico_errazuriz_echaurren", "", 51],
	["gob_aguirre_cerda_1938", "republica_presidencial_1932_1958", "fig_gustavo_ross_santa_maria", "Pedro Aguirre Cerda", 52],
	["gob_allende_1970", "allende_1970_1973", "fig_radomiro_tomic_romero", "Salvador Allende Gossens", 53],
]

var fallos := 0
var _formas: Array = []


func _check(cond: bool, msg: String) -> void:
	if not cond:
		fallos += 1
		print("FALLO: ", msg)


func _init() -> void:
	_correr.call_deferred()


func _cuadros(n: int) -> void:
	for _i in range(n):
		await process_frame


func _foto(m: MotorTurno) -> String:
	return JSON.stringify(JSON.parse_string(JSON.stringify(Instantanea.leer(Instantanea.tomar(m, "h", "s"))["estado"])), "", true)


func _sin_vetados(texto: String) -> bool:
	for f in _formas:
		if texto.contains(String(f)):
			return false
	return true


func _muerte_ok(f: String) -> bool:
	var p := f.split("-")
	var ultimo := f if p.size() == 3 else (f + "-31" if p.size() == 2 else f + "-12-31")
	return f.length() >= 4 and ultimo <= CORTE


func _datos_figuras() -> void:
	var todo := EpocaFiguras.todo()
	var figs: Array = todo.get("figuras", [])
	_check(figs.size() >= 140, "al menos 140 figuras (%d)" % figs.size())
	_check(String(todo.get("corte", "")) == CORTE, "corte de personas %s" % todo.get("corte"))
	var gobs := {}
	for e in Epoca.indice()["epocas"]:
		for g in Epoca.cargar(String(e["id"]))["gobiernos"]:
			gobs[String(g["id"])] = g
	var tipos := (EpocaFiguras.tipos() as Array).map(func(t: Array) -> String: return String(t[0]))
	var por_tipo := {}
	var por_epoca := {}
	for f in figs:
		var n := String(f["nombre"])
		_check(_muerte_ok(String(f.get("fallecimiento", ""))), "%s murió el %s o antes (%s)" % [n, CORTE, f.get("fallecimiento")])
		_check(String(f.get("fuente", "")).length() > 10, "%s trae su fuente" % n)
		_check(String(f.get("resena", "")) != "" and _sin_vetados(JSON.stringify(f)), "%s: reseña y sin nombres vetados" % n)
		_check(not _formas.has(n), "%s no está en la lista de no utilizables" % n)
		for j in f["jugable"]:
			var g: Dictionary = gobs.get(String(j["gobierno"]), {})
			_check(not g.is_empty(), "%s: el gobierno %s existe" % [n, j["gobierno"]])
			if g.is_empty():
				continue
			_check((g["bandos"] as Array).any(func(b: Dictionary) -> bool: return String(b["id"]) == String(j["bando"])), "%s: «%s» es un bando de %s" % [n, j["bando"], j["gobierno"]])
			_check(String(j["tipo"]) in tipos and String(g["gobernante"]["nombre"]) != n, "%s en %s: tipo conocido y no es el gobernante" % [n, j["gobierno"]])
			por_tipo[String(j["tipo"])] = int(por_tipo.get(String(j["tipo"]), 0)) + 1
			var ep := String(Epoca.epoca_de(String(j["gobierno"])).get("id", ""))
			por_epoca[ep] = int(por_epoca.get(ep, 0)) + 1
	print("Figuras por tipo: ", por_tipo)
	print("Formas de jugar por época: ", por_epoca)
	_check(por_epoca.size() >= 12, "hay figuras en casi todas las épocas (%d)" % por_epoca.size())


func _copias(datos: Dictionary) -> void:
	## Cada gobierno con figuras: todas quedan en su escenario y la copia de cada una es válida y sin nombres vetados.
	var n := 0
	for e in Epoca.indice()["epocas"]:
		var p := Epoca.cargar(String(e["id"]))
		for g in p["gobiernos"]:
			var gid := String(g["id"])
			var figs := EpocaFiguras.de_gobierno(gid)
			if figs.is_empty():
				continue
			var esc := Epoca.a_escenario(datos, p, gid)
			var ops := EpocaFiguras.opciones(datos, p, gid, esc)
			_check(ops.size() == figs.size(), "%s: las %d figuras tienen su partido en el escenario (%d)" % [gid, figs.size(), ops.size()])
			for o in ops:
				var c := EpocaFiguras.con_figura(esc, o)
				var errs := Escenario.errores(c, datos)
				_check(errs.is_empty(), "%s/%s: copia válida: %s" % [gid, o["figura"], str(errs)])
				_check(not c.has("inicio") and not c.has("bancada_propia") and String(c["jugador"]["cargo"]) != "", "%s/%s: desde la campaña, con cargo" % [gid, o["figura"]])
				_check(_sin_vetados(JSON.stringify(c)), "%s/%s: sin nombres no utilizables" % [gid, o["figura"]])
				if c.has("rival"):
					_check(String(c["rival"]["partido"]) != String(c["jugador"]["partido"]), "%s/%s: el rival real es de otro partido" % [gid, o["figura"]])
				n += 1
	_check(n >= 200, "al menos 200 formas de jugar una figura (%d)" % n)


func _respuestas(datos: Dictionary, k: int) -> Array[Dictionary]:
	var r: Array[Dictionary] = []
	for p in (datos["ideologia"]["preguntas"] as Array).slice(0, k):
		r.append(p["opciones"][1])
	return r


func _partido_como(datos: Dictionary, c: Dictionary, previa: bool) -> Dictionary:
	## Como la interfaz: la afiliación «entrar a un partido» con el partido de `jugador` (PantallaAfiliacion._jugar_como).
	var d := Escenario.aplicar(datos, c)
	var base: Dictionary = {}
	for p in d["coalicion"]:
		if String(p["id"]) == String(c["jugador"]["partido"]):
			base = p
	var k := int(datos["leyes"]["afiliacion"]["opciones"]["existente"]["preguntas"])
	var partido := GeneradorPartido.construir_partido_afiliado("existente", base, String(base.get("nombre", "")), String(base.get("sigla", "")), "metropolitana",
			_respuestas(datos, k), datos["ideologia"], datos["leyes"]["afiliacion"])
	if previa:
		partido["previa"] = true
		partido["semana_partido"] = true
	partido["escenario"] = c
	return partido


func _iguales(datos: Dictionary, m: MotorTurno, que: String, epoca: String) -> void:
	var gj: Dictionary = JSON.parse_string(JSON.stringify(m.estado.exportar_guardado("h")))
	_check(ValidarGuardado.guardado_valido(gj), "%s: el guardado valida" % que)
	var r := Partida.reproducir(datos, gj)
	_check(r != null and _foto(r) == _foto(m), "%s: reproducir el guardado da la misma partida" % que)
	var rest := Instantanea.restaurar(datos, int(m.estado.semilla), Instantanea.leer(Instantanea.tomar(m, "h", "s")))
	_check(rest != null and _foto(rest) == _foto(m), "%s: la instantánea restaura la misma partida" % que)
	Epoca._cache.clear()
	Epoca._cache["indice"] = {}
	Epoca._cache[epoca] = {}
	Epoca._cache[EpocaFiguras.ARCHIVO] = {}
	var r2 := Partida.reproducir(datos, gj.duplicate(true))
	Epoca._cache.clear()
	_check(r2 != null and _foto(r2) == _foto(m), "%s: sin data/epocas se reproduce igual" % que)
	for x in [r, rest, r2]:
		if x != null:
			x.cerrar()


func _opcion(datos: Dictionary, gid: String, ep: String, fid: String) -> Array:
	var p := Epoca.cargar(ep)
	var esc := Epoca.a_escenario(datos, p, gid)
	for o in EpocaFiguras.opciones(datos, p, gid, esc):
		if String(o["figura"]) == fid:
			return [esc, o]
	return [esc, {}]


func _muestra(datos: Dictionary, mu: Array) -> MotorTurno:
	var gid := String(mu[0])
	var par := _opcion(datos, gid, String(mu[1]), String(mu[2]))
	var o: Dictionary = par[1]
	_check(not o.is_empty(), "%s: la figura %s se ofrece" % [gid, mu[2]])
	if o.is_empty():
		return null
	var c := EpocaFiguras.con_figura(par[0], o)
	var rv := String(EscenarioModos.rival(c).get("nombre", ""))
	_check(rv == String(mu[3]), "%s: rival real «%s» (esperado «%s»)" % [gid, rv, mu[3]])
	var previa := Partida.crear(datos, int(mu[4]), _partido_como(datos, c, true))
	_check(previa.estado.etapa == "previa", "%s: una partida nueva empieza en la etapa previa de la campaña (%s)" % [gid, previa.estado.etapa])
	previa.cerrar()
	var m := Partida.crear(datos, int(mu[4]), _partido_como(datos, c, false))
	var e := m.estado
	_check(e.etapa == "campana" and e.turno_actual == 1, "%s: empieza en la campaña (%s, %d)" % [gid, e.etapa, e.turno_actual])
	_check(String(e.partido.get("partido_base", "")) == String(o["partido"]) and EscenarioModos.nombre_jugador(e.partido) == String(o["nombre"]), "%s: en su partido y con su nombre" % gid)
	if rv != "":
		_check(String(m.catalogo_leyes["cadena_debates"]["debate"]["rival_campana"]["nombre"]) == rv, "%s: el rival de los debates es %s" % [gid, rv])
	var ficha := FichaPersonaje.crear(m, func(_t: String) -> void: pass, func() -> void: pass)
	var nom := ficha.find_children("NombreJugador", "Label", true, false)
	_check(not nom.is_empty() and (nom[0] as Label).text == String(o["nombre"]), "%s: la ficha muestra el nombre" % gid)
	var textos := ficha.find_children("*", "Label", true, false).map(func(l: Node) -> String: return (l as Label).text)
	_check(textos.any(func(t: String) -> bool: return t.contains(String(o["cargo"]))) and textos.has("Quién fue"), "%s: la ficha dice quién fue (%s)" % [gid, o["cargo"]])
	ficha.free()
	var rng := RandomNumberGenerator.new()
	rng.seed = int(mu[4])
	for _s in range(4):
		Bots.jugar_turno(m, "codicioso", rng)
		m.terminar_turno()
	_iguales(datos, m, gid, String(mu[1]))
	return m


func _logros_epoca(datos: Dictionary, cond: Dictionary, m_aylwin: MotorTurno) -> void:
	## R25: logros propios de cada época (filtro «escenarios» y tipo «final_evitado»).
	var finales := {}
	for l in LogrosEscenario.catalogo():
		var c: Dictionary = l["condicion"]
		for id in c.get("escenarios", []):
			_check(EpocaModos.gobierno_del_escenario(String(id)) != "", "%s: «%s» es un gobierno de las épocas" % [l["id"], id])
		if String(c["tipo"]) == "final_evitado":
			finales[String(c["final"])] = c
	_check(LogrosEscenario.cumple(m_aylwin, cond["esc_ep_transicion"]), "Aylwin con respaldo: «Transición con respaldo»")
	_check(not LogrosEscenario.cumple(m_aylwin, cond["esc_ep_1958"]), "en 1990 no se da el logro de 1958-1970")
	m_aylwin.estado.extra[EscenarioFinales.EXTRA] = ["golpe_1973"]
	_check(not LogrosEscenario.cumple(m_aylwin, cond["esc_ep_1973"]), "el logro del golpe de 1973 solo vale en el gobierno de Allende")
	var p := Epoca.cargar("allende_1970_1973")
	var esc := Epoca.a_escenario(datos, p, "gob_allende_1970")
	var finales_esc := EscenarioFinales.de(esc).map(func(f: Dictionary) -> String: return String(f["id"]))
	_check(finales.has("golpe_1973") and finales_esc.has("golpe_1973"), "el escenario de Allende trae el final que el logro pide")
	var c := EpocaModos.con_modo(esc, EpocaModos.JUGAR_COMO, EpocaModos.info(datos, p, "gob_allende_1970", esc))
	var m := Partida.crear(datos, 61, _partido_como(datos, c, false))
	_check(not LogrosEscenario.cumple(m, cond["esc_ep_1973"]), "sin evitar el golpe no hay «La democracia sigue»")
	m.estado.extra[EscenarioFinales.EXTRA] = ["golpe_1973"]
	_check(LogrosEscenario.cumple(m, cond["esc_ep_1973"]), "evitado el golpe: «La democracia sigue»")
	var com: Dictionary = (m.estado.partido["escenario"] as Dictionary).duplicate(true)
	com["id"] = "allende_copia"
	m.estado.partido["escenario"] = com
	_check(not LogrosEscenario.cumple(m, cond["esc_ep_1973"]), "una copia de la comunidad no da el logro de la época")


func _logros(datos: Dictionary, m_fig: MotorTurno) -> void:
	var cond := {}
	for l in LogrosEscenario.catalogo():
		cond[String(l["id"])] = l["condicion"]
	var p := Epoca.cargar("transicion_1990_hoy")
	var esc := Epoca.a_escenario(datos, p, "gob_aylwin_1990")
	var inf := EpocaModos.info(datos, p, "gob_aylwin_1990", esc)
	var c := EpocaModos.con_modo(esc, EpocaModos.JUGAR_COMO, inf)
	var m_gob := Partida.crear(datos, 54, _partido_como(datos, c, false))
	_check(not LogrosEscenario.cumple(m_fig, cond["esc_historia"]), "sin ganar la elección no hay «Cambiaste la historia»")
	for m in [m_fig, m_gob]:
		m.estado.registrar_accion("eleccion_presidencial", {"voto_final": 55.0, "umbral": 52.0, "electo": true, "ronda": 1, "balotaje": false, "promesas_registradas": 0})
		m.mandato.finalizar("fin_mandato")
		m.estado.resultado_final["aprobacion"] = float(datos["leyes"]["hemiciclo"]["umbral_victoria_presidencial"]) + 5.0
	_check(LogrosEscenario.cumple(m_fig, cond["esc_historia"]) and not LogrosEscenario.cumple(m_fig, cond["esc_mejor"]), "una figura que gana: «Cambiaste la historia», no «Mejor que el original»")
	_check(LogrosEscenario.cumple(m_gob, cond["esc_mejor"]) and not LogrosEscenario.cumple(m_gob, cond["esc_historia"]), "el gobernante: «Mejor que el original», no «Cambiaste la historia»")
	_logros_epoca(datos, cond, m_gob)
	var t := SeccionHistoria.resultado(m_fig)
	_check(t.begins_with("Jugaste como " + EscenarioModos.nombre_jugador(m_fig.estado.partido)) and not t.contains("Gobernaste como"), "la pantalla final dice a quién jugaste: %s" % t)
	var com: Dictionary = (m_fig.estado.partido["escenario"] as Dictionary).duplicate(true)
	com["id"] = "mi_copia"
	_check(EpocaModos.de_epoca(m_fig.estado.partido["escenario"]) and not EpocaModos.de_epoca(com), "una copia con otro id no es de las épocas (no da logros de época)")
	m_gob.cerrar()


func _invalidos(datos: Dictionary) -> void:
	var par := _opcion(datos, "gob_allende_1970", "allende_1970_1973", "fig_radomiro_tomic_romero")
	var base := EpocaFiguras.con_figura(par[0], par[1])
	var pid := String(base["jugador"]["partido"])
	var r := Escenario.reglas(datos)
	var casos := [
		[{"partido": pid, "cargo": "x".repeat(int(r["max_cargo_jugador"]) + 1)}, "«jugador.cargo» tiene más de"],
		[{"partido": pid, "cargo": "   "}, "«jugador.cargo» no puede quedar vacío."], [{"partido": pid, "cargo": 3}, "«jugador.cargo» debe ser texto."],
		[{"partido": pid, "cargo": "<b>Ministro</b>"}, "«jugador.cargo» no puede llevar"],
		[{"partido": pid, "resena": "x".repeat(int(r["max_resena_jugador"]) + 1)}, "«jugador.resena» tiene más de"],
		[{"partido": pid, "resena": "ver [aquí]"}, "«jugador.resena» no puede llevar"], [{"partido": pid, "resena": ""}, "«jugador.resena» no puede quedar vacío."],
	]
	DirAccess.make_dir_recursive_absolute(CARPETA)
	var validar := ProjectSettings.globalize_path("res://tools/validar_escenarios.py")
	for i in range(casos.size()):
		var e: Dictionary = base.duplicate(true)
		e["jugador"] = casos[i][0]
		var errs := Escenario.errores(e, datos)
		_check(errs.any(func(x: String) -> bool: return x.contains(String(casos[i][1]))), "GDScript rechaza %s con «%s»: %s" % [str(casos[i][0]).left(50), casos[i][1], str(errs)])
		var ruta := ProjectSettings.globalize_path("%s/malo_%d.json" % [CARPETA, i])
		var f := FileAccess.open(ruta, FileAccess.WRITE)
		f.store_string(JSON.stringify(e))
		f.close()
		_check(OS.execute("python3", [validar, ruta], [], true) == 1, "Python rechaza %s" % str(casos[i][0]).left(50))
		DirAccess.remove_absolute(ruta)
	var bueno := ProjectSettings.globalize_path("%s/bueno.json" % CARPETA)
	var fb := FileAccess.open(bueno, FileAccess.WRITE)
	fb.store_string(JSON.stringify(base, "  "))
	fb.close()
	var out: Array = []
	_check(OS.execute("python3", [validar, bueno], out, true) == 0, "Python acepta la copia de una figura: %s" % "".join(out).left(300))
	DirAccess.remove_absolute(bueno)
	Idioma.aplicar("en")
	_check(ErroresEscenario.texto("«jugador.cargo» no puede quedar vacío.") != "«jugador.cargo» no puede quedar vacío.", "el error del cargo se traduce")
	Idioma.aplicar("es")


func _cabe(raiz: Node, donde: String) -> void:
	for n in raiz.find_children("*", "Control", true, false):
		var c := n as Control
		if not ((c is Label or c is Button) and c.is_visible_in_tree() and not c.is_queued_for_deletion() and String(c.get("text")).strip_edges() != ""):
			continue
		var rr := c.get_global_rect()
		_check(rr.position.x >= 19.5 and rr.end.x <= 370.5, "%s: «%s» cabe en 390 px (%s)" % [donde, String(c.get("text")).left(40), rr])
		if c is Button:
			_check(rr.size.y >= 44.0, "%s: «%s» mide al menos 44 px (%.0f)" % [donde, String(c.get("text")).left(40), rr.size.y])


func _ui(datos: Dictionary) -> void:
	Movimiento.forzado = 0
	root.content_scale_size = Vector2i(390, 693)
	var largo := ""  # la figura de nombre más largo, en su gobierno
	var gid_largo := ""
	for f in EpocaFiguras.todo()["figuras"]:
		if String(f["nombre"]).length() > largo.length():
			largo = String(f["nombre"])
			gid_largo = String(f["jugable"][0]["gobierno"])
	var paquete := Epoca.epoca_de(gid_largo)
	var esc := Epoca.a_escenario(datos, paquete, gid_largo)
	var modos := EpocaModos.info(datos, paquete, gid_largo, esc)
	modos[EpocaFiguras.CLAVE] = EpocaFiguras.opciones(datos, paquete, gid_largo, esc)
	for idioma in ["es", "en"]:
		Idioma.aplicar(idioma)
		Ajustes.escala_prueba = 1.5 if idioma == "en" else 0.0
		var host := Control.new()
		host.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		root.add_child(host)
		var elegido: Array = []
		HojaInicio.abrir(host, esc, func(c: Dictionary) -> void: elegido.append(c), modos)
		await _cuadros(3)
		var bf := host.find_children("Modo_figuras", "Button", true, false)
		_check(not bf.is_empty(), "%s: la hoja ofrece «Jugar como otra figura»" % idioma)
		_cabe(host, "hoja «Jugar» con figuras (%s)" % idioma)
		if bf.is_empty():
			host.queue_free()
			continue
		(bf[0] as Button).pressed.emit()
		await _cuadros(3)
		var lf := host.find_children("ListaFiguras", "", true, false)
		_check(not lf.is_empty(), "%s: se abre la lista de figuras" % idioma)
		_cabe(lf[0], "lista de figuras (%s)" % idioma)
		var fila: Array = lf[0].find_children("Figura_*", "Button", true, false).filter(func(b: Node) -> bool: return (b as Button).text.begins_with(largo))
		_check(fila.size() == 1, "%s: la fila de «%s» (%d de %d)" % [idioma, largo, fila.size(), lf[0].find_children("Figura_*", "Button", true, false).size()])
		if fila.size() == 1:
			(fila[0] as Button).pressed.emit()
			await _cuadros(3)
			_cabe(lf[0], "ficha de «%s» (%s)" % [largo, idioma])
			var nf := lf[0].find_children("NombreFigura", "Label", true, false)
			_check(not nf.is_empty() and (nf[0] as Label).text == largo, "%s: la ficha muestra el nombre tal cual" % idioma)
			var bj := lf[0].find_children("JugarFigura", "Button", true, false)
			if not bj.is_empty():
				(bj[0] as Button).pressed.emit()
			await _cuadros(2)
			_check(elegido.size() == 1 and String((elegido[0] as Dictionary).get("jugador", {}).get("nombre", "")) == largo and (elegido[0] as Dictionary)["jugador"].has("cargo"), "%s: «Jugar como» juega la copia con la figura" % idioma)
		host.queue_free()
		await _cuadros(1)
	Idioma.aplicar("es")
	Ajustes.escala_prueba = 0.0
	# buscador con un gobierno de muchas figuras (1970) y la vista «Personajes»
	var p70 := Epoca.cargar("allende_1970_1973")
	var esc70 := Epoca.a_escenario(datos, p70, "gob_allende_1970")
	var ops70 := EpocaFiguras.opciones(datos, p70, "gob_allende_1970", esc70)
	var host2 := Control.new()
	host2.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.add_child(host2)
	var capa := ListaFiguras.abrir(host2, esc70, ops70, func(_c: Dictionary) -> void: pass)
	await _cuadros(2)
	var buscar := capa.find_children("BuscarFigura", "LineEdit", true, false)
	_check(ops70.size() > ListaFiguras.UMBRAL_BUSCADOR and not buscar.is_empty(), "1970: %d figuras y buscador" % ops70.size())
	if not buscar.is_empty():
		(buscar[0] as LineEdit).text_changed.emit("tomic")
		await _cuadros(2)
		_check(capa.find_children("Figura_*", "Button", true, false).filter(func(b: Node) -> bool: return not b.is_queued_for_deletion()).size() == 1, "el buscador deja solo a Tomic (sin tildes ni mayúsculas)")
	_cabe(capa, "lista de 1970")
	host2.queue_free()
	var host3 := Control.new()
	host3.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.add_child(host3)
	var jugado: Array = []
	var pers := ListaFiguras.explorar(host3, func(g: String, f: String) -> void: jugado.append([g, f]))
	await _cuadros(3)
	_cabe(pers, "Personajes")
	var filas := pers.find_children("Figura_fig_gustavo_ross_santa_maria", "Button", true, false)
	_check(filas.size() == 1, "«Personajes» lista a Gustavo Ross")
	if filas.size() == 1:
		(filas[0] as Button).pressed.emit()
		await _cuadros(2)
		var bj := pers.find_children("Jugar_gob_aguirre_cerda_1938", "Button", true, false)
		_check(bj.size() == 1, "su ficha ofrece el gobierno de 1938")
		if bj.size() == 1:
			(bj[0] as Button).pressed.emit()
		_check(jugado == [["gob_aguirre_cerda_1938", "fig_gustavo_ross_santa_maria"]], "tocar el gobierno lo juega: %s" % str(jugado))
	host3.queue_free()
	# afiliación con la figura: una sola tarjeta con su nombre y su cargo
	var par := _opcion(datos, "gob_aguirre_cerda_1938", "republica_presidencial_1932_1958", "fig_gustavo_ross_santa_maria")
	FlujoEscenarios.elegir(EpocaFiguras.con_figura(par[0], par[1]), datos)
	var a := PantallaAfiliacion.new()
	a.datos = FlujoEscenarios.datos(datos)
	root.add_child(a)
	await _cuadros(3)
	var tarjeta := a.find_children("JugarComo", "Button", true, false)
	_check(tarjeta.size() == 1 and (tarjeta[0] as Button).text.contains("Gustavo Ross Santa María") and (tarjeta[0] as Button).text.contains(String(par[1]["cargo"])), "la afiliación: entrar como Ross, con su cargo")
	_cabe(a, "afiliación de una figura")
	a.queue_free()
	FlujoEscenarios.elegir(null)
	root.content_scale_size = Vector2i(390, 844)
	await _cuadros(3)


func _correr() -> void:
	LogrosEscenario.prefijo = "user://prueba_figuras_"
	var lista: Variant = JSON.parse_string(FileAccess.get_file_as_string("res://tools/epocas_no_utilizables.json"))
	_formas = (lista as Dictionary).get("formas", {}).keys() if lista is Dictionary else []
	_check(_formas.size() > 20, "se leyeron las formas vetadas (%d)" % _formas.size())
	var datos := Datos.cargar_todo()
	var huella := Datos.huella(datos)
	_datos_figuras()
	_copias(datos)
	var ultimo: MotorTurno = null
	for mu in MUESTRAS:
		var m := _muestra(datos, mu)
		if m != null:
			if ultimo != null:
				ultimo.cerrar()
			ultimo = m
	if ultimo != null:
		_logros(datos, ultimo)
		ultimo.cerrar()
	_invalidos(datos)
	await _ui(datos)
	_check(Datos.huella(Datos.cargar_todo()) == huella, "la huella de los datos no cambia")
	print("test_epocas_figuras: %s (%d fallos)" % ["OK" if fallos == 0 else "FALLO", fallos])
	quit(1 if fallos > 0 else 0)
