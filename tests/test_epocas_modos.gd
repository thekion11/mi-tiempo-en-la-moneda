extends SceneTree
## Modos de época (§FD; docs/EPOCAS.md «Modos»; dueño, 22-dic-2026: «14 si pero uno decide, asi puedes ganarle al presidente real de la
## epoca y cambiar la historia o poder usar personajes reales muertos y poder vivir su historia y quizas cambiarla»). Comprueba:
## «Jugar como» Aylwin (1990) empieza en el gobierno, en su partido y con su nombre a la vista; un gobernante sin nombre utilizable (2000)
## sale como «quien gobernaba en esa época» y su nombre real nunca aparece; «Enfrentar al presidente real» (1990) empieza en la campaña con
## Aylwin como rival de los debates y los bots llegan a la elección; guardado e instantánea iguales; los campos `jugador`, `rival` e
## `historia_siguiente` inválidos se rechazan en GDScript y en Python (y la ficha es la misma en los dos); los logros «Cambiaste la
## historia» y «Mejor que el original» solo se dan en su modo; «Cambiar la historia» en la pantalla final; la hoja «Jugar» y la
## afiliación caben en 390 px con botones de 44 px o más.

const EPOCA_1990 := "transicion_1990_hoy"
const GOB_1990 := "gob_aylwin_1990"
const GOB_2000 := "gob_presidencia_2000"
const AYLWIN := "Patricio Aylwin Azócar"
const PDC := "ep_pdc_aylwin"
const CARPETA := "user://prueba_modos"

var fallos := 0


class FalsoMain:
	extends Node
	var llamado := ""

	func mostrar_partido() -> void:
		llamado = "partido"

	func mostrar_afiliacion() -> void:
		llamado = "afiliacion"

var _formas: Array = []  # formas de nombre de personas no utilizables (tools/epocas_no_utilizables.json)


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


func _respuestas(datos: Dictionary, n: int) -> Array[Dictionary]:
	var r: Array[Dictionary] = []
	for p in (datos["ideologia"]["preguntas"] as Array).slice(0, n):
		r.append(p["opciones"][1])
	return r


func _partido_propio(datos: Dictionary, esc: Variant, previa := false) -> Dictionary:
	var p := GeneradorPartido.construir_partido("Partido Prueba", "PRU", "metropolitana", _respuestas(datos, 99), datos["ideologia"])
	if previa:
		p["previa"] = true
		p["semana_partido"] = true
	if esc != null:
		p["escenario"] = esc
	return p


func _partido_como(datos: Dictionary, c: Dictionary) -> Dictionary:
	## Como la interfaz: la afiliación «entrar a un partido» con el partido de `jugador` (PantallaAfiliacion._jugar_como).
	var d := Escenario.aplicar(datos, c)
	var base: Dictionary = {}
	for p in d["coalicion"]:
		if String(p["id"]) == String(c["jugador"]["partido"]):
			base = p
	var n := int(datos["leyes"]["afiliacion"]["opciones"]["existente"]["preguntas"])
	var partido := GeneradorPartido.construir_partido_afiliado("existente", base, String(base.get("nombre", "")), String(base.get("sigla", "")), "metropolitana",
			_respuestas(datos, n), datos["ideologia"], datos["leyes"]["afiliacion"])
	partido["previa"] = true  # como una partida nueva de la interfaz: el inicio en el gobierno la quita
	partido["semana_partido"] = true
	partido["escenario"] = c
	return partido


func _sin_vetados(texto: String) -> bool:
	for f in _formas:
		if texto.contains(String(f)):
			return false
	return true


func _iguales(datos: Dictionary, m: MotorTurno, que: String) -> void:
	var gj: Dictionary = JSON.parse_string(JSON.stringify(m.estado.exportar_guardado("h")))
	_check(ValidarGuardado.guardado_valido(gj), "%s: el guardado valida" % que)
	var r := Partida.reproducir(datos, gj)
	_check(r != null and _foto(r) == _foto(m), "%s: reproducir el guardado da la misma partida" % que)
	var rest := Instantanea.restaurar(datos, int(m.estado.semilla), Instantanea.leer(Instantanea.tomar(m, "h", "s")))
	_check(rest != null and _foto(rest) == _foto(m), "%s: la instantánea restaura la misma partida" % que)
	var sin_paquete := gj.duplicate(true)  # el escenario es autocontenido: sin data/epocas se reproduce igual
	Epoca._cache.clear()
	Epoca._cache["indice"] = {}
	Epoca._cache[EPOCA_1990] = {}
	var r2 := Partida.reproducir(datos, sin_paquete)
	Epoca._cache.clear()
	_check(r2 != null and _foto(r2) == _foto(m), "%s: sin los paquetes de época se reproduce igual" % que)
	for x in [r, rest, r2]:
		if x != null:
			x.cerrar()


func _todos(datos: Dictionary) -> void:
	## Los 79 gobiernos: «Jugar como» donde se conoce el bando del gobernante, «Enfrentar» donde hay elección, copias válidas y sin nombres vetados.
	var como := 0
	var enfr := 0
	var historia := 0
	for e in Epoca.indice()["epocas"]:
		var p := Epoca.cargar(String(e["id"]))
		for g in p["gobiernos"]:
			var gid := String(g["id"])
			var esc := Epoca.a_escenario(datos, p, gid)
			historia += 1 if EscenarioModos.historia(esc) != "" else 0
			var inf := EpocaModos.info(datos, p, gid, esc)
			var tiene_bando: bool = g["gobernante"].get("bando") is String
			var hay_como := not (inf[EpocaModos.JUGAR_COMO] as Dictionary).is_empty()
			var hay_enf := not (inf[EpocaModos.ENFRENTAR] as Dictionary).is_empty()
			_check(tiene_bando == hay_como, "%s: «Jugar como» solo con el bando del gobernante" % gid)
			_check(hay_enf == (g.has("eleccion") and tiene_bando), "%s: «Enfrentar» solo con la elección real" % gid)
			for modo in [EpocaModos.JUGAR_COMO, EpocaModos.ENFRENTAR]:
				if (inf[modo] as Dictionary).is_empty():
					continue
				como += 1 if modo == EpocaModos.JUGAR_COMO else 0
				enfr += 1 if modo == EpocaModos.ENFRENTAR else 0
				var c := EpocaModos.con_modo(esc, modo, inf)
				_check(Escenario.errores(c, datos).is_empty(), "%s/%s: la copia es válida: %s" % [gid, modo, str(Escenario.errores(c, datos))])
				_check(_sin_vetados(JSON.stringify(c)), "%s/%s: sin nombres de personas no utilizables" % [gid, modo])
				if not bool(g["gobernante"].get("real", false)):
					_check(not (c.get("jugador", {}) as Dictionary).has("nombre"), "%s: un gobernante no utilizable no da nombre al jugador" % gid)
	_check(como == 78 and enfr == 17 and historia == 79, "78 gobiernos con «Jugar como», 17 con «Enfrentar» (9 de la transición y 8 de 1932-1970, tools/epocas_elecciones.json) y los 79 con lo que vino después (%d, %d, %d)" % [como, enfr, historia])


func _jugar_como(datos: Dictionary, esc: Dictionary, inf: Dictionary) -> MotorTurno:
	var jc: Dictionary = inf[EpocaModos.JUGAR_COMO]
	_check(String(jc.get("nombre", "")) == AYLWIN and String(jc.get("partido", "")) == PDC and String(jc.get("partido_nombre", "")) == "Partido Demócrata Cristiano", "1990: jugar como Aylwin, en la DC: %s" % str(jc))
	var c := EpocaModos.con_modo(esc, EpocaModos.JUGAR_COMO, inf)
	_check(String(c.get("inicio", "")) == "gobierno" and c.get("jugador") == {"partido": PDC, "nombre": AYLWIN}, "la copia empieza en el gobierno y trae «jugador»")
	_check(not esc.has("jugador"), "el escenario de la época no cambia (se juega una copia)")
	var m := Partida.crear(datos, 41, _partido_como(datos, c))
	var e := m.estado
	_check(e.etapa == "gobierno" and e.turno_actual == 1, "«Jugar como» empieza en la semana 1 de gobierno (%s, %d)" % [e.etapa, e.turno_actual])
	_check(String(e.partido.get("partido_base", "")) == PDC and String(e.partido.get("afiliacion", "")) == "existente", "en el partido del gobernante: %s" % e.partido.get("partido_base"))
	_check(EscenarioModos.nombre_jugador(e.partido) == AYLWIN, "el jugador se llama como el gobernante")
	var ficha := FichaPersonaje.crear(m, func(_t: String) -> void: pass, func() -> void: pass)
	var nom := ficha.find_children("NombreJugador", "Label", true, false)
	_check(not nom.is_empty() and (nom[0] as Label).text == AYLWIN, "la ficha muestra «%s»" % ((nom[0] as Label).text if not nom.is_empty() else "?"))
	ficha.free()
	m.elegir_gabinete(e.gabinete.duplicate())
	var rng := RandomNumberGenerator.new()
	rng.seed = 41
	for _s in range(10):
		Bots.jugar_turno(m, "codicioso", rng)
		m.terminar_turno()
	_iguales(datos, m, "jugar como")
	return m


func _generico(datos: Dictionary) -> void:
	var p := Epoca.cargar(EPOCA_1990)
	var esc := Epoca.a_escenario(datos, p, GOB_2000)
	var inf := EpocaModos.info(datos, p, GOB_2000, esc)
	var jc: Dictionary = inf[EpocaModos.JUGAR_COMO]
	var en: Dictionary = inf[EpocaModos.ENFRENTAR]
	_check(String(jc.get("nombre", "x")) == "" and String(jc.get("partido", "")) == "ep_ppd_2000", "2000: sin nombre, en el partido del gobernante (PPD): %s" % str(jc))
	_check(String(en.get("nombre", "")) == String(Epoca.indice()["escenario"]["modos"]["rival_generico"]) and not bool(en.get("real", true)), "2000: el rival es genérico: %s" % str(en))
	var c := EpocaModos.con_modo(esc, EpocaModos.JUGAR_COMO, inf)
	_check(c.get("jugador") == {"partido": "ep_ppd_2000"}, "la copia no trae nombre")
	var m := Partida.crear(datos, 42, _partido_como(datos, c))
	_check(m.estado.etapa == "gobierno" and EscenarioModos.nombre_jugador(m.estado.partido) == "", "juegas con tu propio nombre")
	var ficha := FichaPersonaje.crear(m, func(_t: String) -> void: pass, func() -> void: pass)
	var nom := ficha.find_children("NombreJugador", "Label", true, false)
	_check(not nom.is_empty() and _sin_vetados((nom[0] as Label).text) and not (nom[0] as Label).text.contains("2000-2006"), "la ficha no muestra al gobernante")
	ficha.free()
	m.cerrar()


func _enfrentar(datos: Dictionary, esc: Dictionary, inf: Dictionary) -> MotorTurno:
	var en: Dictionary = inf[EpocaModos.ENFRENTAR]
	_check(String(en.get("nombre", "")) == AYLWIN and bool(en.get("real", false)) and String(en.get("partido", "")) == PDC and String(en.get("estilo", "")) != "", "1990: enfrentas a Aylwin (DC, con su estilo): %s" % str(en))
	var c := EpocaModos.con_modo(esc, EpocaModos.ENFRENTAR, inf)
	_check(not c.has("inicio") and not c.has("jugador") and String(c["rival"]["nombre"]) == AYLWIN and String(c["rival"]["partido"]) == PDC, "la copia empieza en la campaña y trae «rival»")
	_check(Escenario.errores(c, datos).is_empty(), "la copia es válida")
	var con_previa := Partida.crear(datos, 43, _partido_propio(datos, c, true))
	_check(con_previa.estado.etapa == "previa", "con la etapa previa de una partida nueva empieza antes de la campaña (%s)" % con_previa.estado.etapa)
	con_previa.cerrar()
	var m := Partida.crear(datos, 44, _partido_propio(datos, c))
	var e := m.estado
	_check(e.etapa == "campana" and e.turno_actual == 1, "«Enfrentar» empieza en la campaña (%s)" % e.etapa)
	var rc: Dictionary = m.catalogo_leyes["cadena_debates"]["debate"]["rival_campana"]
	_check(String(rc["nombre"]) == AYLWIN and String(rc["cargo"]) == "Partido Demócrata Cristiano", "el rival de los debates es Aylwin, de la DC: %s" % str(rc))
	_check(String(datos["leyes"]["cadena_debates"]["debate"]["rival_campana"]["nombre"]) != AYLWIN, "las leyes del juego no cambian (copia)")
	var rng := RandomNumberGenerator.new()
	rng.seed = 44
	var sem := int(m.catalogo_leyes["hemiciclo"]["semanas_campana"])
	var guardia := 40
	while guardia > 0 and e.etapa == "campana":
		guardia -= 1
		if e.eleccion_pendiente(sem):
			var r := m.resolver_eleccion_presidencial()
			if bool(r["electo"]) or bool(r["balotaje"]):
				m.iniciar_turno()  # como la pantalla del día (y Partida.reproducir)
			continue
		Bots.jugar_turno(m, "codicioso", rng)
		m.terminar_turno()
	_check(e.registro_acciones.any(func(a: Dictionary) -> bool: return String(a["tipo"]) == "eleccion_presidencial"), "los bots llegan a la elección contra el presidente real (%s)" % e.etapa)
	if e.etapa == "gobierno":  # ganaron: gabinete y dos semanas de gobierno
		m.elegir_gabinete(e.gabinete.duplicate())
		for _s in range(2):
			Bots.jugar_turno(m, "codicioso", rng)
			m.terminar_turno()
	_iguales(datos, m, "enfrentar")
	return m


func _logros(datos: Dictionary, esc: Dictionary, m_como: MotorTurno, m_enf: MotorTurno) -> void:
	var cond := {}
	for l in LogrosEscenario.catalogo():
		cond[String(l["id"])] = l["condicion"]
	_check(cond.has("esc_historia") and cond.has("esc_mejor"), "los dos logros nuevos están en data/escenarios/logros.json")
	var libre := Partida.crear(datos, 45, _partido_propio(datos, esc))  # la época sin modo (juego libre, desde el gobierno)
	for m in [m_como, m_enf, libre]:
		m.estado.registrar_accion("eleccion_presidencial", {"voto_final": 55.0, "umbral": 52.0, "electo": true, "ronda": 1, "balotaje": false, "promesas_registradas": 0})
		m.mandato.finalizar("fin_mandato")
	var umbral := float(datos["leyes"]["hemiciclo"]["umbral_victoria_presidencial"])
	for par in [[m_enf, true, false], [m_como, false, true], [libre, false, false]]:
		var m: MotorTurno = par[0]
		m.estado.resultado_final["aprobacion"] = umbral + 5.0
		_check(LogrosEscenario.cumple(m, cond["esc_historia"]) == bool(par[1]), "«Cambiaste la historia» solo al ganarle al presidente real (%s)" % str(EscenarioModos.rival(m.estado.partido.get("escenario"))))
		_check(LogrosEscenario.cumple(m, cond["esc_mejor"]) == bool(par[2]), "«Mejor que el original» solo jugando como el gobernante (%s)" % str(EscenarioModos.jugador(m.estado.partido.get("escenario"))))
	m_como.estado.resultado_final["aprobacion"] = umbral - 1.0
	_check(not LogrosEscenario.cumple(m_como, cond["esc_mejor"]), "«Mejor que el original» pide la aprobación de ganar en 1ª vuelta")
	m_como.estado.resultado_final["aprobacion"] = umbral + 5.0
	var nuevos := LogrosEscenario.revisar(m_como, "2026-12-22")
	_check(nuevos.has("esc_mejor") and not nuevos.has("esc_historia"), "revisar suma «Mejor que el original» (%s)" % str(nuevos))
	_check(LogrosEscenario.revisar(m_enf, "2026-12-22").has("esc_historia"), "revisar suma «Cambiaste la historia»")
	# pantalla final: «Cambiar la historia» con tu resultado y lo que vino después
	var t_como := SeccionHistoria.resultado(m_como)
	_check(t_como.contains(AYLWIN) and t_como.contains("Terminaste el mandato"), "tu partida: %s" % t_como)
	_check(SeccionHistoria.resultado(m_enf).contains("Le ganaste la elección a " + AYLWIN), "contra el presidente real: %s" % SeccionHistoria.resultado(m_enf))
	var s := SeccionHistoria.crear(m_como)
	var hist := EscenarioModos.historia(m_como.estado.partido.get("escenario"))
	_check(s != null and hist.contains("1994") and hist.contains("elección popular"), "lo que vino después (1994): %s" % hist)
	if s != null:
		s.free()
	var normal := Partida.crear(datos, 46, _partido_propio(datos, AlmacenEscenarios.del_juego()[0]))
	_check(SeccionHistoria.crear(normal) == null, "un escenario sin historia no muestra la sección")
	normal.cerrar()
	var pf := PantallaFin.new()
	pf.motor = m_como
	pf.datos = datos
	root.add_child(pf)
	await _cuadros(2)
	_check(not pf.find_children("CambiarLaHistoria", "", true, false).is_empty(), "la pantalla final muestra «Cambiar la historia»")
	pf.queue_free()
	await _cuadros(1)
	libre.cerrar()


func _invalidos(datos: Dictionary, esc: Dictionary, inf: Dictionary) -> Array:
	## Campos inválidos rechazados en GDScript (con su mensaje); devuelve los casos para Python.
	var base := EpocaModos.con_modo(esc, EpocaModos.JUGAR_COMO, inf)
	base.erase("jugador")
	var casos := [
		[{"jugador": "x"}, "«jugador» debe ser un objeto."], [{"jugador": {}}, "«jugador.partido» debe ser un partido del escenario."],
		[{"jugador": {"partido": "no_existe"}}, "«jugador.partido»"], [{"jugador": {"partido": PDC, "edad": 70}}, "«jugador»: campo desconocido «edad»."],
		[{"jugador": {"partido": PDC, "nombre": "x".repeat(61)}}, "«jugador.nombre» tiene más de"], [{"jugador": {"partido": PDC, "nombre": "<b>Rey</b>"}}, "«jugador.nombre» no puede llevar"],
		[{"jugador": {"partido": PDC, "nombre": 5}}, "«jugador.nombre» debe ser texto."], [{"rival": []}, "«rival» debe ser un objeto."],
		[{"rival": {}}, "«rival.nombre» debe ser texto."], [{"rival": {"nombre": ""}}, "«rival.nombre» no puede quedar vacío."],
		[{"rival": {"nombre": "Ana", "partido": "no_existe"}}, "«rival.partido»"], [{"rival": {"nombre": "Ana", "estilo": "x".repeat(321)}}, "«rival.estilo» tiene más de"],
		[{"rival": {"nombre": "Ana", "voto": 40}}, "«rival»: campo desconocido «voto»."], [{"rival": {"nombre": "Ana", "cargo": "x".repeat(81)}}, "«rival.cargo» tiene más de"], [{"historia_siguiente": ""}, "«historia_siguiente» no puede quedar vacío."],
		[{"historia_siguiente": 3}, "«historia_siguiente» debe ser texto."], [{"historia_siguiente": "ver [aquí]"}, "«historia_siguiente» no puede llevar"],
	]
	for c in casos:
		var e: Dictionary = base.merged(c[0], true)
		var errs := Escenario.errores(e, datos)
		_check(errs.any(func(x: String) -> bool: return x.contains(String(c[1]))), "%s se rechaza con «%s»: %s" % [str(c[0]).left(60), c[1], str(errs)])
	_check(Escenario.forma_valida(base), "la forma del guardado acepta el escenario bueno")
	_check(not Escenario.forma_valida(base.merged({"jugador": "x"})) and not Escenario.forma_valida(base.merged({"historia_siguiente": 3}, true)), "la forma del guardado rechaza tipos malos")
	var inseguro := Partida.crear(datos, 47, _partido_propio(datos, base.merged({"jugador": {"partido": "no_existe"}})))
	_check(not inseguro.estado.partido.has("escenario"), "un escenario con un «jugador» inseguro no se aplica")
	inseguro.cerrar()
	Idioma.aplicar("en")
	var en := ErroresEscenario.texto("«jugador.partido» debe ser un partido del escenario.")
	_check(en == "«jugador.partido» must be a party of the scenario.", "el error se traduce: %s" % en)
	_check(ErroresEscenario.texto("«rival.nombre» no puede quedar vacío.") == "The field «rival.nombre» cannot be empty.", "con su motivo traducido: %s" % ErroresEscenario.texto("«rival.nombre» no puede quedar vacío."))
	Idioma.aplicar("es")
	return casos.map(func(c: Array) -> Dictionary: return base.merged(c[0], true))


func _python(datos: Dictionary, buenos: Array, malos: Array) -> void:
	## Las mismas reglas en tools/validar_escenarios.py y la misma ficha en tools/ficha_escenario.py.
	DirAccess.make_dir_recursive_absolute(CARPETA)
	var validar := ProjectSettings.globalize_path("res://tools/validar_escenarios.py")
	var ficha := ProjectSettings.globalize_path("res://tools/ficha_escenario.py")
	for i in range(buenos.size()):
		var c: Dictionary = JSON.parse_string(JSON.stringify(buenos[i]))  # como lo deja «Copiar texto» y lo lee quien lo importa
		var ruta := ProjectSettings.globalize_path("%s/bueno_%d.json" % [CARPETA, i])
		var f := FileAccess.open(ruta, FileAccess.WRITE)
		f.store_string(JSON.stringify(c, "  "))
		f.close()
		var out: Array = []
		_check(OS.execute("python3", [validar, ruta], out, true) == 0, "Python acepta el modo %d: %s" % [i, "".join(out).left(400)])
		out = []
		_check(OS.execute("python3", [ficha, ruta], out) == 0 and "".join(out) == FichaEscenario.texto(c, datos), "la ficha es igual en Python y en el juego (%d):\n%s\n---\n%s" % [i, "".join(out), FichaEscenario.texto(c, datos)])
		_check(FichaEscenario.texto(c, datos).contains("- Historia real después: "), "la ficha dice lo que vino después")
		DirAccess.remove_absolute(ruta)
	for i in range(malos.size()):
		var ruta := ProjectSettings.globalize_path("%s/malo_%d.json" % [CARPETA, i])
		var f := FileAccess.open(ruta, FileAccess.WRITE)
		f.store_string(JSON.stringify(malos[i]))
		f.close()
		var out: Array = []
		_check(OS.execute("python3", [validar, ruta], out, true) == 1, "Python rechaza el caso %d: %s" % [i, str(malos[i].get("jugador", malos[i].get("rival", malos[i].get("historia_siguiente")))).left(60)])
		DirAccess.remove_absolute(ruta)


func _cabe(raiz: Node, donde: String) -> void:
	## Botones de 44 px o más y nada fuera de la columna de 390 (márgenes de 20) ni cortado.
	for n in raiz.find_children("*", "Control", true, false):
		var c := n as Control
		if not ((c is Label or c is Button) and c.is_visible_in_tree() and not c.is_queued_for_deletion() and String(c.get("text")).strip_edges() != ""):
			continue
		var r := c.get_global_rect()
		var corto := (c is Button and (c as Button).autowrap_mode == TextServer.AUTOWRAP_OFF and c.get_minimum_size().x > r.size.x + 1.0) \
				or (c is Label and (c as Label).autowrap_mode == TextServer.AUTOWRAP_OFF and c.get_minimum_size().x > r.size.x + 1.0)
		_check(r.position.x >= 19.5 and r.end.x <= 370.5 and not corto, "%s: «%s» cabe en 390 px (%s)" % [donde, String(c.get("text")).left(40), r])
		if c is Button:
			_check(r.size.y >= 44.0, "%s: «%s» mide al menos 44 px (%.0f)" % [donde, String(c.get("text")).left(40), r.size.y])


func _ui(datos: Dictionary, esc: Dictionary, inf: Dictionary) -> void:
	Movimiento.forzado = 0
	root.content_scale_size = Vector2i(390, 693)
	for idioma in ["es", "en"]:
		Idioma.aplicar(idioma)
		Ajustes.escala_prueba = 1.5 if idioma == "en" else 0.0
		var host := Control.new()
		host.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		root.add_child(host)
		var elegido: Array = []
		HojaInicio.abrir(host, esc, func(c: Dictionary) -> void: elegido.append(c), inf)
		await _cuadros(3)
		var bj := host.find_children("Modo_jugar_como", "Button", true, false)
		var be := host.find_children("Modo_enfrentar", "Button", true, false)
		_check(not bj.is_empty() and not be.is_empty() and not host.find_children("JugarDesde_gobierno", "Button", true, false).is_empty(), "%s: la hoja ofrece los dos modos y el juego libre" % idioma)
		if idioma == "es" and not bj.is_empty():
			_check((bj[0] as Button).text == "Jugar como " + AYLWIN and (be[0] as Button).text == "Enfrentar al presidente real", "los botones dicen «%s» y «%s»" % [(bj[0] as Button).text, (be[0] as Button).text])
		_cabe(host, "hoja «Jugar» (%s)" % idioma)
		if not bj.is_empty():
			(bj[0] as Button).pressed.emit()
		_check(elegido.size() == 1 and (elegido[0] as Dictionary).get("jugador") == {"partido": PDC, "nombre": AYLWIN}, "%s: tocar «Jugar como» juega la copia con «jugador»" % idioma)
		host.queue_free()
		await _cuadros(1)
	Idioma.aplicar("es")
	Ajustes.escala_prueba = 0.0
	var p := Epoca.cargar(EPOCA_1990)
	var esc2 := Epoca.a_escenario(datos, p, GOB_2000)
	var host2 := Control.new()
	host2.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.add_child(host2)
	HojaInicio.abrir(host2, esc2, func(_c: Dictionary) -> void: pass, EpocaModos.info(datos, p, GOB_2000, esc2))
	await _cuadros(2)
	var b2 := host2.find_children("Modo_jugar_como", "Button", true, false)
	_check(not b2.is_empty() and (b2[0] as Button).text == "Jugar en el papel de quien gobernaba", "2000: «Jugar en el papel de quien gobernaba»")
	for n in host2.find_children("*", "Control", true, false):
		if (n is Label or n is Button) and not _sin_vetados(String(n.get("text"))):
			_check(false, "2000: la hoja no muestra un nombre no utilizable: «%s»" % String(n.get("text")))
	host2.queue_free()
	# afiliación: con «jugador», una sola tarjeta (su partido); con «rival», su partido no se ofrece
	for par in [[EpocaModos.JUGAR_COMO, "JugarComo"], [EpocaModos.ENFRENTAR, ""]]:
		var c := EpocaModos.con_modo(esc, String(par[0]), inf)
		FlujoEscenarios.elegir(c, datos)
		_check(Escenario.hay(FlujoEscenarios.elegido), "%s: la copia se puede elegir" % par[0])
		var a := PantallaAfiliacion.new()
		a.datos = FlujoEscenarios.datos(datos)
		root.add_child(a)
		await _cuadros(3)
		if String(par[1]) != "":
			var bs := a.find_children("JugarComo", "Button", true, false)
			_check(bs.size() == 1 and (bs[0] as Button).text.contains(AYLWIN) and (bs[0] as Button).text.contains("Partido Demócrata Cristiano"), "la afiliación ofrece entrar como Aylwin a la DC")
			_check(a.find_children("*", "Button", true, false).size() == 2, "solo esa tarjeta y Escenarios")
			_cabe(a, "afiliación «Jugar como»")
		else:
			a._elegir("existente")
			await _cuadros(2)
			var textos := a.find_children("*", "Button", true, false).map(func(b: Node) -> String: return (b as Button).text)
			_check(not textos.is_empty() and not textos.any(func(t: String) -> bool: return t.contains("Partido Demócrata Cristiano")), "con el presidente real de rival, su partido no se ofrece")
		var fm := FalsoMain.new()  # «Intentar de nuevo» tras perder (main.gd): con «jugador» vuelve a la afiliación, no a un partido propio
		FlujoEscenarios.reintentar(fm)
		_check(fm.llamado == ("afiliacion" if String(par[1]) != "" else "partido"), "%s: «Intentar de nuevo» va a %s" % [par[0], fm.llamado])
		fm.free()
		a.queue_free()
		await _cuadros(1)
	FlujoEscenarios.elegir(null)
	root.content_scale_size = Vector2i(390, 844)


func _correr() -> void:
	LogrosEscenario.prefijo = "user://prueba_modos_"
	if FileAccess.file_exists(LogrosEscenario.ruta()):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(LogrosEscenario.ruta()))
	var lista: Variant = JSON.parse_string(FileAccess.get_file_as_string("res://tools/epocas_no_utilizables.json"))
	_formas = (lista as Dictionary).get("formas", {}).keys() if lista is Dictionary else []
	_check(_formas.size() > 20, "se leyeron las formas de nombre vetadas (%d)" % _formas.size())
	var datos := Datos.cargar_todo()
	var huella := Datos.huella(datos)
	var p := Epoca.cargar(EPOCA_1990)
	var esc := Epoca.a_escenario(datos, p, GOB_1990)
	var inf := EpocaModos.info(datos, p, GOB_1990, esc)
	_todos(datos)
	var m_como := _jugar_como(datos, esc, inf)
	_generico(datos)
	var m_enf := _enfrentar(datos, esc, inf)
	await _logros(datos, esc, m_como, m_enf)
	var malos := _invalidos(datos, esc, inf)
	_python(datos, [EpocaModos.con_modo(esc, EpocaModos.JUGAR_COMO, inf), EpocaModos.con_modo(esc, EpocaModos.ENFRENTAR, inf)], malos)
	await _ui(datos, esc, inf)
	m_como.cerrar()
	m_enf.cerrar()
	_check(Datos.huella(datos) == huella, "los datos del juego (y su huella) no cambian")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(LogrosEscenario.ruta()))
	LogrosEscenario.prefijo = "user://"
	print("test_epocas_modos: ", "OK" if fallos == 0 else "%d fallos" % fallos)
	quit(1 if fallos > 0 else 0)
