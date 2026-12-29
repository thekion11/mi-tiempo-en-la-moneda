extends SceneTree
## Textos que sim/ arma en español con cifras, vistos en inglés (repaso 28-dic-2026): los avisos del plebiscito, el Corrector de la caja
## fiscal, los hitos del mandato, la cola del medidor en las opciones de un evento de época, la economía de la época y tres cifras de la
## interfaz. sim/ los guarda o devuelve en español y así deben quedar (guardado, huella y Desafío no dependen del idioma): la pantalla los
## traduce (game/frases_sim.gd, game/componentes/economia_epoca_texto.gd) y pone las cifras con punto decimal. Aquí la misma partida se juega
## en español y en inglés: el estado y la huella son idénticos, lo que se muestra en inglés no trae español ni coma decimal entre dígitos, y
## en español la pantalla queda tal cual.

var _fallos := 0
var _coma := RegEx.create_from_string("\\d,\\d")
## Lo que sim/plebiscito.gd escribe a una semana del voto (en español queda así; en inglés, en singular).
const SEMANA := "Faltan 1 semanas para votar %s. Puedes hacer una acción de campaña por semana en el Congreso."
## Una opción de época cortada sin traducción propia: en inglés se ve tal cual con el rótulo del medidor traducido.
const CORTADA := "Llamar a los trabajadores a ocupar las industr… (Polarización +10)"


func _check(c: bool, msg: String) -> void:
	if not c:
		_fallos += 1
		print("FALLO TEXTOS_INGLES: ", msg)


func _init() -> void:
	_correr.call_deferred()  # con Idioma.aplicar("en") dentro de _init, Godot aborta al salir (código 134)


func _correr() -> void:
	Tutorial.ruta = "user://preferencias_textos_ingles.json"
	var datos := Datos.cargar_todo()
	IdiomaDatos.al_cargar_datos(datos)
	Idioma.aplicar("es")
	var es := _partida(datos)
	Idioma.aplicar("en")
	var en := _partida(datos)
	_cortes_ambiguos(datos)
	_falsos_positivos()
	Idioma.aplicar("es")
	for k in ["huella", "guardado", "sim_pleb", "sim_fiscal", "sim_hitos", "esc_aylwin", "esc_allende", "sim_corrector", "sim_agenda", "sim_avisos"]:
		_check(es[k] == en[k], "«%s» no depende del idioma" % k)
	_check(String(es["huella"]).length() > 8, "hay huella")
	_espanol(es)
	_ingles(en)
	DirAccess.remove_absolute(ProjectSettings.globalize_path(Tutorial.ruta))
	print("test_textos_ingles_pantalla: %s" % ("OK" if _fallos == 0 else "%d fallos" % _fallos))
	quit(1 if _fallos > 0 else 0)


func _partida(datos: Dictionary) -> Dictionary:
	## La misma partida corta (plebiscito, caja fiscal sin fondos, elección) y los mismos escenarios de época; lo que guarda sim/ y lo que
	## muestra la pantalla en el idioma actual.
	var m := AyudaV2.gobierno(datos, 35)
	var e := m.estado
	var carta: Dictionary = (datos["cartas"] as Array).filter(func(c: Dictionary) -> bool: return c["requisitos"]["ley"] == "reforma_constitucional" and String(c.get("categoria", "")) not in ["", "oposicion"])[0]
	var cid := String(carta["id"])
	m.agenda.abrir(carta, 1.0, "", "simple", false)
	e.cartas_ejecutadas[cid] = true
	e.indicadores["capital"] = 60.0
	m.mod.plebiscito.convocar("reforma", cid)
	var pleb: Array = []
	var n := 0
	while m.mod.plebiscito.en_campana() and n < 30:
		m.fx.delta_aprobacion(62.0 - e.ind("aprobacion"), "")
		for ev in m.terminar_turno():
			if String(ev["id"]).begins_with("pleb_"):
				pleb.append(ev.duplicate())
		n += 1
	var r: Dictionary = {}
	for c in datos["cartas"]:  # una carta con costo fiscal: la caja alcanza para la versión viable (r) y no alcanza (r2)
		var cf := MotorLegal.costo_fiscal(c["efectos"])
		if cf >= 4.0:
			e.indicadores["fiscal"] = cf * 0.55 + 0.25
			r = m.legal.presupuesto_carta(c, e)
			e.indicadores["fiscal"] = cf * 0.05 + 0.15
			r["corto"] = m.legal.presupuesto_carta(c, e)
			break
	e.registrar_accion("eleccion_presidencial", {"voto_final": 52.34, "electo": true, "balotaje": false})
	e.registrar_accion("eleccion_presidencial", {"voto_final": 38.6, "electo": false, "balotaje": true})
	e.registrar_accion("eleccion_presidencial", {"voto_final": 31.6, "electo": false, "balotaje": false})
	var hitos := m.mandato.hitos(20)
	var aylwin := Epoca.a_escenario(datos, Epoca.epoca_de("gob_aylwin_1990"), "gob_aylwin_1990")
	var allende := Epoca.a_escenario(datos, Epoca.epoca_de("gob_allende_1970"), "gob_allende_1970")
	var opciones: Array[String] = []
	for ev in allende["eventos"]:
		for o in ev.get("opciones", []):
			if String(o["texto"]).contains("(Polarización "):
				opciones.append(String(o["texto"]))
	var out := {"huella": e.calcular_huella(), "guardado": e.exportar_json(), "sim_pleb": JSON.stringify(pleb), "sim_fiscal": JSON.stringify(r),
		"sim_hitos": JSON.stringify(hitos), "esc_aylwin": JSON.stringify(aylwin), "esc_allende": JSON.stringify(allende)}
	_corrector(m, datos, out)  # después de la huella: fuerza indicadores para que el Corrector de cada carta aplique
	_avisos(m, datos, out)
	m.cerrar()
	# lo que muestra la pantalla, por los mismos caminos que la interfaz
	var vistos: Array[String] = []
	for ev in pleb:
		vistos.append(Idioma.t(String(ev["titulo"])))  # hoja del evento y titulares (OverlaysDia, Noticiero)
		vistos.append(TextosEvento.descripcion(ev))
	out["pleb"] = vistos
	out["cinta"] = Noticiero.cinta_de(pleb)
	out["fiscal"] = Razones.texto(r)
	out["fiscal_corto"] = Razones.texto(r["corto"])
	out["hitos"] = hitos.map(func(h: Dictionary) -> String: return Idioma.t(String(h["texto"])))  # PantallaFin
	out["opciones"] = opciones.map(func(t: String) -> String: return Idioma.t(t))  # CartaOpcion, OverlaysDia
	out["opciones_es"] = opciones
	out["economia"] = Idioma.t("La economía de la época: %s") % EconomiaEpocaTexto.texto(String(aylwin["economia"]["contexto"]))  # HojasGestion
	out["economia_es"] = String(aylwin["economia"]["contexto"])
	out["ui"] = [PanelEquipo._num(0.25), PanelEquipo._num(-1.5), PanelCambioGabinete._num(2.5), FichaEscenario.texto(aylwin, datos)]
	# una opción de época cortada con «…» (sin traducción propia) y la de un aviso del plebiscito a una semana del voto
	var base := opciones[0].get_slice(" (Polarización ", 0)
	out["cortada_es"] = [base.substr(0, base.length() / 2) + "… (Polarización " + opciones[0].get_slice(" (Polarización ", 1), CORTADA]
	out["cortada"] = (out["cortada_es"] as Array).map(func(t: String) -> String: return Idioma.t(t))
	out["semana"] = [Idioma.t(SEMANA % "el plebiscito de prueba")]
	for ev in pleb:
		if String(ev["descripcion"]).begins_with("Faltan 1 semanas"):
			out["semana"].append(TextosEvento.descripcion(ev))
	return out


func _corrector(m: MotorTurno, datos: Dictionary, out: Dictionary) -> void:
	## El Corrector de realismo de cada carta que lo tiene (sim/motor_legal.gd › corregir): lo que arma sim/ y la franja bajo la mano.
	var e := m.estado
	e.indicadores["capital"] = 100.0
	e.indicadores["fiscal"] = 100.0
	var sim_msg: Array[String] = []
	var vistos: Array[String] = []
	var ids: Array[String] = []
	var alcanza: Array[String] = []  # obras del Comité que hoy la caja paga enteras (precios reales, 29-dic-2026): el Corrector no aparece
	for c: Dictionary in datos["cartas"]:
		if not c.get("corrector") is Dictionary:
			continue
		if not c["corrector"].has("capacidad_ind") and float(c["corrector"]["capacidad"]) >= float(c["corrector"]["meta"]):
			_check(not bool(m.legal.corregir(c, e)["aplica"]) and String(m.legal.corregir(c, e)["mensaje"]) == "", "%s: si la caja alcanza, el Corrector no dice nada" % c["id"])
			alcanza.append(String(c["id"]))
			c = c.merged({"corrector": c["corrector"].merged({"capacidad": float(c["corrector"]["meta"]) * 0.73}, true)}, true)  # su frase se revisa igual, con menos caja
		if c["corrector"].has("capacidad_ind"):
			e.indicadores[String(c["corrector"]["capacidad_ind"])] = float(c["corrector"]["meta"]) * 0.73
		var corr := m.legal.corregir(c, e)
		ids.append(String(c["id"]))
		sim_msg.append(String(corr["mensaje"]))
		e.mano.clear()
		e.mano.append(c)
		e.pa_actual = 8
		vistos.append(LineaCarta.texto(m, datos["leyes"], 0))
	# el Corrector de la agenda (sim/motor_agenda.gd › corrector_de): otras urgencias y esperar, como las muestra PanelAgenda._opciones
	var agenda := m.agenda.corrector_de(datos["cartas"].filter(func(c: Dictionary) -> bool: return c["requisitos"].get("ley") is String)[0], "simple", "")
	var ag_sim: Array[String] = []
	for o in agenda["opciones"]:
		if String(o["tipo"]) != "tramos":
			ag_sim.append(String(o["texto"]))
	out["sim_agenda"] = JSON.stringify(ag_sim)
	out["agenda_es"] = ag_sim
	out["agenda"] = ag_sim.map(func(t: String) -> String: return Idioma.t(t))
	_check(alcanza == ["com_buses_maipu", "com_metro_norte", "com_tranvia_oriente"], "las tres que se pagan enteras: %s" % [alcanza])
	out["sim_corrector"] = JSON.stringify(sim_msg)
	out["corrector_ids"] = ids
	out["corrector"] = sim_msg.map(func(t: String) -> String: return Idioma.t(t))
	out["corrector_es"] = sim_msg
	out["corrector_linea"] = vistos


func _avisos(m: MotorTurno, datos: Dictionary, out: Dictionary) -> void:
	## Títulos de las consecuencias diferidas (sim/ecos_memoria.gd › titulo: carta con título corto, con título cortado con «…» y sin
	## origen conocido) y los avisos de la coalición y de las bancadas (título, descripción y línea), como los arma sim/ y como se muestran.
	var n := int(m.catalogo_leyes["director_eventos"]["largo_titulo_consecuencia"])
	var corta := ""
	var larga := ""
	for c in datos["cartas"]:
		if String(c["titulo"]).length() > n and larga == "":
			larga = String(c["id"])
		elif String(c["titulo"]).length() <= n and corta == "":
			corta = String(c["id"])
	out["eco_titulos"] = [String(m._cartas_por_id[corta]["titulo"]), String(m._cartas_por_id[larga]["titulo"])]
	out["eco_vistos"] = [Idioma.t(out["eco_titulos"][0]), TextoEs.recortar(Idioma.t(out["eco_titulos"][1]), n)]  # el título en el idioma, cortado igual
	var sim_t: Array[String] = []
	for origen in [corta, larga, "origen_sin_titulo"]:
		sim_t.append(m.mod.ecos.titulo(origen))
	var e := m.estado
	var socios := e.coalicion.keys().filter(func(k: String) -> bool: return m.coalicion.partidos.has(k))
	var pid := String(socios[0] if not socios.is_empty() else m.coalicion.partidos.keys()[0])
	var reg := String(m.regiones.catalogo[0]["id"])
	var evs: Array = []
	for plazo in [3, 0]:  # plazo 0: el ultimátum vence esta semana y sim/ escribe «1 semanas»
		(e.coalicion.get_or_add(pid, {}) as Dictionary)["am"] = {"mot": "rumbo", "sem": m.eventos.semana_abs(), "vence": m.eventos.semana_abs() + plazo}
		e.extra["coal_av"] = [{"id": pid, "t": "ruptura"}, {"id": pid, "t": "ultimatum", "mot": "rumbo"}, {"id": pid, "t": "ultimatum", "mot": "cargos"},
			{"id": pid, "t": "ultimatum", "mot": "malestar"}]
		evs.append_array(m.mod.tension.eventos_semana())
	m.mod.bancadas._st()["av"] = [{"b": pid, "region": reg, "ok": true, "costo": 1.0}, {"b": pid, "region": reg, "ok": false, "costo": 1.0}]
	evs.append_array(m.mod.bancadas.eventos_semana())
	var sim_a: Array[String] = sim_t.duplicate()
	var vistos: Array[String] = []
	for t in sim_t:
		vistos.append(Idioma.t(t))  # hoja del evento y titulares (OverlaysDia, Noticiero)
	for ev in evs:
		sim_a.append_array([String(ev["titulo"]), String(ev["descripcion"]), String(ev["linea"])])
		vistos.append_array([Idioma.t(String(ev["titulo"])), TextosEvento.descripcion(ev), Idioma.t(String(ev["linea"]))])  # CabeceraPersonaje
	out["sim_avisos"] = JSON.stringify(sim_a)
	out["avisos_es"] = sim_a
	out["avisos"] = vistos


func _cortes_ambiguos(datos: Dictionary) -> void:
	## Repaso del 29-dic: títulos de datos distintos que sim/ corta igual («Rehabilita la nacionalidad chilena…» es el corte de 18 leyes
	## (I), (II)…; «Plataformas digitales deberán fijar domicilio…» el de dos). Antes se tomaba el primero de get_message_list(), sin orden.
	## Ahora: si todas sus traducciones se cortan igual, ese corte; si no, lo que comparten con «…»; si nada, el español tal cual. Y las
	## comillas del título dentro de las de «Consequence: “%s”» pasan a simples.
	var n := int(datos["leyes"]["director_eventos"]["largo_titulo_consecuencia"])
	var tr: Translation = IdiomaDatos._cargados.get("en")
	var grupos := {}
	for id in tr.get_message_list():
		if id.contains(char(4)):  # «contexto\u0004texto»: traducción con contexto (IdiomaDatos.CONTEXTOS), no la que sim/ corta
			continue
		if id.length() > n and not id.contains("%s") and not id.contains("%d"):  # con marcas es una plantilla: sim/ la llena antes de cortar
			(grupos.get_or_add(TextoEs.recortar(id, n), []) as Array).append(IdiomaDatos.exacta(id))
	var ambiguos := 0
	for corte in grupos:
		var trad: Array = grupos[corte]
		var cortes := {}
		for x in trad:
			cortes[TextoEs.recortar(String(x), n)] = true
		var visto := Idioma.t("Consecuencia: «%s»" % corte).trim_prefix("Consequence: “").trim_suffix("”")
		if cortes.size() == 1:
			_check(visto == String(cortes.keys()[0]).replace("“", "‘").replace("”", "’"), "corte único en inglés: %s -> %s" % [corte, visto])
			continue
		ambiguos += 1
		var comun := visto.trim_suffix("…")
		_check(visto == corte or (visto.ends_with("…") and visto.length() <= n and trad.all(func(x: String) -> bool: return x.begins_with(comun) and _fin_de_palabra(x, comun.length()))), "corte ambiguo %s (%d títulos): «%s» debe ser lo que comparten sus traducciones" % [corte, trad.size(), visto])
	_check(ambiguos >= 2, "hay títulos distintos que se cortan igual (%d)" % ambiguos)
	_check(Idioma.t("Consecuencia: «Rehabilita la nacionalidad chilena…»") == "Consequence: “Restores one person's Chilean nationality…”", "18 leyes con el mismo corte: %s" % Idioma.t("Consecuencia: «Rehabilita la nacionalidad chilena…»"))
	_check(Idioma.t("Consecuencia: «Plataformas digitales deberán fijar domicilio…»") == "Consequence: “Digital platforms must have an address in Chile…”", "dos leyes con el mismo corte: %s" % Idioma.t("Consecuencia: «Plataformas digitales deberán fijar domicilio…»"))
	var cita := "«Quiero trabajar por la gente»"
	var con_cita := Idioma.t("Consecuencia: «%s»" % cita)
	_check(con_cita == "Consequence: “%s”" % IdiomaDatos.exacta(cita).replace("“", "‘").replace("”", "’") and con_cita.count("“") == 1 and con_cita.contains("‘"), "comillas dentro de comillas: %s" % con_cita)


static func _fin_de_palabra(x: String, k: int) -> bool:
	## ¿Termina una palabra en la posición k de x? (fin del texto, espacio o signo, no una letra ni un dígito)
	return k >= x.length() or RegEx.create_from_string("^[^\\p{L}\\p{N}'’]").search(x.substr(k, 1)) != null


func _falsos_positivos() -> void:
	## Lo que FrasesSim reconoce, no lo que devuelve (la traducción exacta gana antes y taparía una plantilla demasiado ancha): ningún texto
	## de la interfaz (en.po), de los datos (data/**/*.json, sin data/i18n) ni de los escenarios de las 79 épocas calza con una plantilla de
	## PLANTILLAS, CORRECTOR o AGENDA. Se miran los textos que llegan a reconocerse (FrasesSim._get_message deja fuera los cortos y los que
	## traen marcas: esos los traduce en.po). FIJAS no se reconocen (las traduce en.po enteras) y CIFRAS solo se aplican a las piezas del
	## Corrector. Si un texto calza con la cola de una opción de época, la opción tiene traducción exacta (si no, saldría a medias).
	# el corpus solo trae textos fijos: una plantilla hecha casi solo de marcas y signos («%s (%d %%)») calzaría con textos que se arman
	# jugando y aquí no aparecen, así que cada plantilla debe tener al menos 6 letras fijas (la más corta de hoy, «Gana el Sí: %s», tiene 8) (tercer repaso 28-dic)
	for lista: Array[String] in [FrasesSim.PLANTILLAS, FrasesSim.CORRECTOR, FrasesSim.AGENDA, FrasesSim.SIGLAS]:
		for p in lista:
			var letras := RegEx.create_from_string("%[sd%]|[^\\p{L}]").sub(p, "", true).length()
			_check(letras >= 6, "la plantilla «%s» tiene solo %d letras fijas (mínimo 6)" % [p, letras])
	var corpus := {}
	for id: String in _po("res://game/i18n/en.po"):
		corpus[id] = true
	var n_po := corpus.size()
	_textos_datos("res://data", corpus)
	var n_datos := corpus.size() - n_po
	var datos_ep := Datos.cargar_todo()
	var n_gob := 0
	for ep in Epoca.indice().get("epocas", []):
		var paquete := Epoca.cargar(String(ep["id"]))
		for g in paquete.get("gobiernos", []):
			_cadenas(Epoca.a_escenario(datos_ep, paquete, String(g["id"])), corpus)
			n_gob += 1
	var listas := {"PLANTILLAS": ErroresEscenario._lista(FrasesSim.PLANTILLAS), "CORRECTOR": ErroresEscenario._lista(FrasesSim.CORRECTOR), "AGENDA": ErroresEscenario._lista(FrasesSim.AGENDA),
		"SIGLAS": ErroresEscenario._lista(FrasesSim.SIGLAS)}
	var malos: Array[String] = []
	var colas: Array[String] = []
	var mirados := 0
	for t: String in corpus:
		if t.length() < 8 or t.contains("%s") or t.contains("%d") or t.contains("%%"):
			continue
		mirados += 1
		for nombre: String in listas:
			for c in listas[nombre]:
				var mm := (c[0] as RegEx).search(t)
				if mm != null and t != String(c[1]) and not (nombre == "SIGLAS" and mm.get_string(1).contains(" ")):  # SIGLAS: la marca es una palabra
					malos.append("%s «%s» calza con «%s»" % [nombre, t, c[1]])
		var m := FrasesSim._cola.search(t)
		if m != null and IdiomaDatos.exacta(m.get_string(1)) == "":
			colas.append(t)
	print("corpus de FrasesSim: %d de en.po, %d de datos, %d gobiernos de época, %d textos mirados" % [n_po, n_datos, n_gob, mirados])
	_check(n_po > 5000 and n_datos > 20000 and n_gob == 79 and mirados > 30000, "corpus: %d de en.po, %d de datos, %d gobiernos de época, %d textos mirados" % [n_po, n_datos, n_gob, mirados])
	_check(malos.is_empty(), "FrasesSim reconoce %d textos que no son suyos: %s" % [malos.size(), str(malos.slice(0, 5))])
	_check(colas.is_empty(), "%d textos con cola de época sin traducción exacta de la opción: %s" % [colas.size(), str(colas.slice(0, 5))])


static func _textos_datos(carpeta: String, corpus: Dictionary) -> void:
	for sub in DirAccess.get_directories_at(carpeta):
		if sub != "i18n":
			_textos_datos(carpeta + "/" + sub, corpus)
	for f in DirAccess.get_files_at(carpeta):
		if f.ends_with(".json"):
			_cadenas(JSON.parse_string(FileAccess.get_file_as_string(carpeta + "/" + f)), corpus)


static func _cadenas(v: Variant, corpus: Dictionary) -> void:
	if v is String:
		corpus[v] = true
	elif v is Dictionary:
		for x in (v as Dictionary).values():
			_cadenas(x, corpus)
	elif v is Array:
		for x in v:
			_cadenas(x, corpus)


static func _po(ruta: String) -> Dictionary:
	## msgid -> msgstr de un catálogo gettext (sin la cabecera).
	var out := {}
	var campo := ""
	var id := ""
	var st := ""
	for linea in FileAccess.get_file_as_string(ruta).split("\n"):
		if linea.begins_with("msgid "):
			if id != "":
				out[id] = st
			id = _cadena(linea.substr(6))
			st = ""
			campo = "id"
		elif linea.begins_with("msgstr "):
			st = _cadena(linea.substr(7))
			campo = "str"
		elif linea.begins_with("\""):
			if campo == "id":
				id += _cadena(linea)
			elif campo == "str":
				st += _cadena(linea)
		else:
			campo = ""
	if id != "":
		out[id] = st
	return out


static func _cadena(t: String) -> String:
	t = t.strip_edges()
	return t.substr(1, t.length() - 2).c_unescape()


func _espanol(es: Dictionary) -> void:
	## En español la pantalla muestra lo que escribió sim/, byte a byte.
	var pleb: Array = JSON.parse_string(String(es["sim_pleb"]))
	_check(not pleb.is_empty(), "el plebiscito publica avisos")
	for i in pleb.size():
		_check(es["pleb"][i * 2] == String(pleb[i]["titulo"]) and es["pleb"][i * 2 + 1] == String(pleb[i]["descripcion"]), "en español el aviso queda igual: %s" % pleb[i]["titulo"])
	_check((es["pleb"] as Array).any(func(t: String) -> bool: return t.begins_with("Gana el ")), "hay resultado del plebiscito")
	_check((es["pleb"] as Array).any(func(t: String) -> bool: return _coma.search(t) != null and t.contains("el Sí obtiene")), "en español el resultado lleva coma decimal")
	_check(String(es["fiscal"]).begins_with("La caja fiscal tiene ") and String(es["fiscal"]).contains("Te propongo una versión viable"), "Corrector en español: %s" % es["fiscal"])
	_check(not String(es["fiscal_corto"]).contains("Te propongo") and String(es["fiscal_corto"]).ends_with("espera a que la caja se recupere."), "Corrector sin versión viable: %s" % es["fiscal_corto"])
	_check((es["hitos"] as Array).has("Ganaste la elección con 52,3 % de apoyo.") and (es["hitos"] as Array).has("Pasaste a segunda vuelta con 38,6 %.") and (es["hitos"] as Array).has("Perdiste la elección con 31,6 % de apoyo."), "hitos en español: %s" % str(es["hitos"]))
	_check(es["opciones"] == es["opciones_es"] and (es["opciones"] as Array).size() > 5, "opciones de época en español, tal cual (%d)" % (es["opciones"] as Array).size())
	_check(es["economia"] == "La economía de la época: " + String(es["economia_es"]) and String(es["economia_es"]).begins_with("Inflación de 1990: 26,0 %"), "economía de la época en español: %s" % es["economia"])
	_check(es["corrector"] == es["corrector_es"] and (es["corrector"] as Array).size() == 7, "Corrector de las cartas en español, tal cual (%d)" % (es["corrector"] as Array).size())
	for i in (es["corrector_linea"] as Array).size():
		_check(String(es["corrector_linea"][i]).ends_with("[b]Corrector:[/b] " + FichaCarta.caber(String(es["corrector_es"][i]))), "franja del Corrector en español: %s" % es["corrector_linea"][i])
	_check(es["agenda"] == es["agenda_es"] and (es["agenda_es"] as Array).size() == 3 and String(es["agenda_es"][0]).begins_with("Prueba con urgencia suma ("), "Corrector de la agenda en español, tal cual: %s" % str(es["agenda"]))
	_check((es["corrector"] as Array).any(func(t: String) -> bool: return RegEx.create_from_string("\\d{4}").search(t) != null), "en español la cifra del Corrector queda como la escribe sim/ («1900»): %s" % str(es["corrector"]))
	_check(es["cortada"] == es["cortada_es"], "opción cortada en español, tal cual: %s" % str(es["cortada"]))
	_check(es["semana"][0] == SEMANA % "el plebiscito de prueba", "aviso a una semana en español, tal cual: %s" % es["semana"][0])
	_check(es["avisos"] == es["avisos_es"] and (es["avisos_es"] as Array).size() == 3 + 30, "avisos de consecuencia, coalición y bancadas en español, tal cual: %s" % str((es["avisos"] as Array).slice(0, 4)))
	_check(es["avisos_es"][0] == "Consecuencia: «%s»" % es["eco_titulos"][0] and String(es["avisos_es"][1]).begins_with("Consecuencia: «") and String(es["avisos_es"][1]).ends_with("…»") and es["avisos_es"][2] == "Consecuencia de tu decisión", "títulos de consecuencia en español: %s" % str((es["avisos_es"] as Array).slice(0, 3)))
	_check(es["ui"][0] == "+0,25" and es["ui"][1] == "−1,50" and es["ui"][2] == "+2,5" and String(es["ui"][3]).contains(" KB") and _coma.search(String(es["ui"][3]).get_slice(" KB", 0).right(6)) != null, "cifras de la interfaz en español: %s" % str((es["ui"] as Array).slice(0, 3)))


func _ingles(en: Dictionary) -> void:
	var todos: Array[String] = []
	for k in ["pleb", "cinta", "hitos", "opciones"]:
		for t in en[k]:
			todos.append(String(t))
	todos.append_array([String(en["fiscal"]), String(en["fiscal_corto"]), String(en["economia"]), String(en["ui"][0]), String(en["ui"][1]), String(en["ui"][2])])
	for t in todos:
		_check(_coma.search(t) == null, "sin coma decimal entre dígitos en inglés: %s" % t)
		for palabra in [" el ", " la ", " de ", " con ", " Sí ", "Gana ", "Faltan ", "caja fiscal", "Ganaste", "Perdiste", "Polarización", "Inflación", "Exportaciones"]:
			_check(not t.contains(palabra), "«%s» en un texto en inglés: %s" % [palabra.strip_edges(), t])
	var pleb: Array = en["pleb"]
	_check(pleb.any(func(t: String) -> bool: return t.begins_with("Yes wins: ") or t.begins_with("No wins: ")), "resultado del plebiscito en inglés: %s" % str(pleb))
	_check(pleb.any(func(t: String) -> bool: return t.contains(": Yes gets ") and RegEx.create_from_string("Yes gets \\d+\\.\\d %\\.").search(t) != null), "porcentaje del Sí con punto decimal: %s" % str(pleb))
	_check(pleb.any(func(t: String) -> bool: return t.begins_with("Plebiscite: Yes is at ")), "encuesta del plebiscito en inglés")
	_check(pleb.any(func(t: String) -> bool: return t.contains(" weeks left until the vote on ")), "semanas para votar en inglés")
	_check((en["cinta"] as Array).any(func(t: String) -> bool: return String(t).begins_with("Plebiscite: Yes is at ")), "la cinta del noticiero en inglés: %s" % str(en["cinta"]))
	_check(String(en["fiscal"]).begins_with("The treasury has ") and String(en["fiscal"]).contains(" points and this action needs ") and String(en["fiscal"]).contains("I propose a viable version: ") and String(en["fiscal"]).ends_with("wait for the treasury to recover."), "Corrector en inglés: %s" % en["fiscal"])
	_check(RegEx.create_from_string("^The treasury has \\d+(\\.\\d)? points and this action needs \\d+(\\.\\d)?\\.").search(String(en["fiscal_corto"])) != null and not String(en["fiscal_corto"]).contains("I propose"), "Corrector sin versión viable en inglés: %s" % en["fiscal_corto"])
	var h: Array = en["hitos"]
	_check(h.has("You won the election with 52.3 % support.") and h.has("You went to the runoff with 38.6 %.") and h.has("You lost the election with 31.6 % support."), "hitos en inglés: %s" % str(h))
	var ops: Array = en["opciones"]
	var traducidas := ops.filter(func(t: String) -> bool: return t.contains("(Polarization "))
	_check(traducidas.size() == ops.size() and ops.size() > 5, "opciones de época con su cola en inglés: %d de %d (%s)" % [traducidas.size(), ops.size(), str(ops.filter(func(t: String) -> bool: return not t.contains("(Polarization ")).slice(0, 3))])
	_check(ops.any(func(t: String) -> bool: return t.ends_with("(Polarization +10)")), "la cifra de la cola se conserva: %s" % str(ops.slice(0, 3)))
	_check(String(en["economia"]).begins_with("The economy of the era: Inflation in 1990: 26.0 % (World Bank via FRED, annual average); the game represents it with its maximum, 15.0 %."), "economía de la época en inglés: %s" % en["economia"])
	_check(String(en["economia"]).contains("Main exports: copper, fruit, pulp, fishmeal.") and String(en["economia"]).contains("The economic model was kept with fiscal prudence"), "exportaciones y hechos en inglés: %s" % en["economia"])
	_check(en["ui"][0] == "+0.25" and en["ui"][1] == "−1.50" and en["ui"][2] == "+2.5", "cifras de la interfaz en inglés: %s" % str((en["ui"] as Array).slice(0, 3)))
	var kb := String(en["ui"][3]).get_slice(" KB", 0).right(6)
	_check(_coma.search(kb) == null and RegEx.create_from_string("\\d\\.\\d$").search(kb) != null, "tamaño del escenario con punto decimal: %s" % kb)
	# Corrector de realismo de las 7 cartas que lo tienen (data/cartas.json)
	var corr: Array = en["corrector"]
	_check(corr.size() == 7, "7 cartas con Corrector: %s" % str(en["corrector_ids"]))
	for i in corr.size():
		var t := String(corr[i])
		_check(t.begins_with("The goal calls for ") and t.contains(" and current capacity is ~"), "Corrector de %s en inglés: %s" % [en["corrector_ids"][i], t])
		_check(t.contains("I offer to build it in stretches: the first one covers ") or t.contains("I propose a viable version ("), "variante del Corrector de %s: %s" % [en["corrector_ids"][i], t])
		_check(RegEx.create_from_string("\\d{4}").search(t) == null, "cifra del Corrector con coma de miles en inglés: %s" % t)
		for palabra in [" mil ", "meta", "capacidad", "viviendas", "tramos", "versión"]:
			_check(not t.contains(palabra), "«%s» en el Corrector en inglés: %s" % [palabra.strip_edges(), t])
		var linea := String(en["corrector_linea"][i])
		_check(linea.ends_with(FichaCarta.caber(t)) and not linea.contains("La meta"), "franja del Corrector en inglés, cortada en inglés: %s" % linea)
	var por_id := {}
	for i in corr.size():
		por_id[en["corrector_ids"][i]] = String(corr[i])
	_check(String(por_id.get("viv_acelerar", "")) == "The goal calls for 75 thousand homes/year and current capacity is ~55 thousand homes/year. I propose a viable version (73 % of the goal).", "Corrector de viviendas en inglés: %s" % por_id.get("viv_acelerar", ""))
	_check(String(por_id.get("com_metro_suroriente", "")).begins_with("The goal calls for 1,700 US$ M and current capacity is ~1,100 US$ M. I offer to build it in stretches: the first one covers "), "Corrector por tramos en inglés: %s" % por_id.get("com_metro_suroriente", ""))
	var ag: Array = en["agenda"]
	_check(ag == ["Try urgency: urgent (%s %% estimated approval)." % _ag_pct(ag, 0), "Try urgency: immediate discussion (%s %% estimated approval)." % _ag_pct(ag, 1), "Wait until you have more political capital and cohesion: support in Congress rises with both."], "Corrector de la agenda en inglés: %s" % str(ag))
	# opción de época cortada: la opción queda tal cual, el rótulo y la cifra en inglés (nunca a medias por las plantillas de datos)
	var cort: Array = en["cortada"]
	for i in cort.size():
		var orig := String(en["cortada_es"][i])
		_check(String(cort[i]) == orig.get_slice(" (Polarización ", 0) + " (Polarization " + orig.get_slice(" (Polarización ", 1).replace(",", "."), "opción cortada con la cola en inglés: %s" % cort[i])
	# a una semana del voto, en singular
	var sem: Array = en["semana"]
	_check(sem.size() >= 2, "la partida llega a una semana del voto: %s" % str(sem))
	for t in sem:
		_check(String(t).begins_with("1 week left until the vote on ") and not String(t).contains("weeks"), "una semana para votar, en singular: %s" % t)
	_check(not (en["pleb"] as Array).any(func(t: String) -> bool: return t.begins_with("1 weeks")), "ningún «1 weeks» en el plebiscito: %s" % str(en["pleb"]))
	# consecuencias diferidas, coalición y bancadas: ni el marco ni la carta en español (la cortada se corta en inglés)
	var av: Array = en["avisos"]
	_check(av.size() == 3 + 30, "avisos en inglés: %d" % av.size())
	for i in 2:
		_check(av[i] == "Consequence: “%s”" % en["eco_vistos"][i] and en["eco_vistos"][i] != en["eco_titulos"][i], "consecuencia de una carta en inglés (%s): %s" % [en["eco_titulos"][i], av[i]])
	_check(av[2] == "Consequence of your decision", "consecuencia sin título en inglés: %s" % av[2])
	for t in av:
		for palabra in ["Consecuencia", "decisión", " de ", " la ", " tu ", "coalición", "Coalición", "bancada", "rompe", "amenaza", "Cumpli", "promesa", "Nos ", "semanas", "1 weeks", "«", "»"]:
			_check(not String(t).contains(palabra), "«%s» en un aviso en inglés: %s" % [palabra.strip_edges(), t])
	_check(av.any(func(t: String) -> bool: return String(t).contains(" gives you 1 week to respond")) and av.any(func(t: String) -> bool: return String(t).contains(" gives you 3 weeks to respond")), "plazo del ultimátum en inglés: %s" % str(av.slice(3, 12)))


static func _ag_pct(ag: Array, i: int) -> String:
	## La cifra entre paréntesis de una opción de urgencia («97»), para comparar el resto del texto entero.
	return String(ag[i]).get_slice("(", 1).get_slice(" ", 0) if ag.size() > i else "?"
