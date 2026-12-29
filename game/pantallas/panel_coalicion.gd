class_name PanelCoalicion
extends RefCounted
## Coalición (DISENO_V2 §10): partidos aliados ficticios (máx. 3). Piden cuotas de ministerios y asesores; su satisfacción
## afecta la cohesión, los votos en el Congreso y los movimientos internos. Aviso de malestar y de ruptura.

static var abierto: String = ""  # partido con las cuotas desplegadas


static func _aviso(sat: float, cfg: Dictionary) -> Array:
	if sat < float(cfg["umbral_ruptura"]) + 10.0:
		return [Idioma.t("Riesgo de ruptura: bajo %d %% rompe el pacto y cuesta cohesión y capital.") % roundi(float(cfg["umbral_ruptura"])), FilasUI.ROJO_TEXTO]
	if sat < float(cfg["umbral_malestar"]):
		return [Idioma.t("Malestar: quita %d movimiento interno por semana.") % int(cfg["penal_internos_malestar"]), FilasUI.ROJO_TEXTO]
	if sat >= float(cfg["umbral_satisfechos"]):
		return [Idioma.t("Satisfecho: aporta movimientos internos si todos tus aliados lo están."), Tema.bien()]
	return [Idioma.t("Conforme por ahora."), Tema.TEXTO_SUAVE]


static func _cuotas(motor: MotorTurno, pid: String, avisar: Callable, cambio: Callable) -> Control:
	var est := motor.estado
	var v := FilasUI.col(6)
	var item := func(tipo: String, valor: String, nombre: String) -> void:
		var dueno := ""
		for otro in est.coalicion.keys():
			if est.coalicion[otro]["ministros" if tipo == "ministerio" else "asesores"].has(motor.gabinete.slot_de(valor) if tipo == "ministerio" else valor):
				dueno = String(otro)
		var propio := dueno == pid
		var estado_txt := Idioma.t("Asignado a este partido") if propio else (Idioma.t("Asignado a %s") % motor.coalicion.partidos[dueno]["sigla"] if dueno != "" else Idioma.t("Libre"))
		var b := FilasUI.fila_boton([[nombre, 12, Tema.TINTA if propio else Tema.TEXTO, true], [(Idioma.t("Ministerio · ") if tipo == "ministerio" else Idioma.t("Asesor · ")) + estado_txt, 11, Tema.TINTA if propio else Tema.TEXTO_SUAVE]],
				Tema.ORO if propio else Tema.OCEANO.lightened(0.1), 52.0)
		b.disabled = dueno != "" and not propio
		b.pressed.connect(func() -> void:
			var r := motor.quitar_cuota(pid, tipo, valor) if propio else motor.asignar_cuota(pid, tipo, valor)
			if not bool(r["ok"]):
				avisar.call(Razones.texto(r))
			cambio.call())
		v.add_child(b)
	for mid in est.gabinete:
		item.call("ministerio", mid, String(motor.catalogo_ministros[mid]["alias"]))
	for aid in est.asesores:
		item.call("asesor", aid, String(motor.equipo.asesores[aid]["nombre"]))
	if est.asesores.is_empty():
		v.add_child(Tema.etiqueta("Aún no tienes asesores para ofrecer.", 11, Tema.TEXTO_SUAVE))
	return v


static func animo_lider(motor: MotorTurno, pid: String) -> String:
	## Qué tipo de frase dice esta semana quien preside el partido: «critica» si es aliado con malestar o amenaza con irse, «apoyo» si
	## está satisfecho y «saludo» en otro caso (también si aún no es aliado).
	var est := motor.estado
	if not est.coalicion.has(pid):
		return "saludo"
	var cfg: Dictionary = motor.catalogo_leyes["coalicion"]
	var sat := float(est.coalicion[pid]["satisfaccion"])
	if sat < float(cfg["umbral_malestar"]) or not motor.mod.tension.amenaza(pid).is_empty():
		return "critica"
	return "apoyo" if sat >= float(cfg["umbral_satisfechos"]) else "saludo"


static func frase_lider(motor: MotorTurno, pid: String, lider: Dictionary) -> String:
	## Una frase propia de quien preside el partido (data/figuras_entorno.json › lineas), del tipo que pide su ánimo; cambia cada semana
	## de forma fija (semana y partido), traducida y con {sigla} y {partido} puestos. "" si no tiene frases de ese tipo.
	var lista: Array = lider.get("lineas", {}).get(animo_lider(motor, pid), [])
	if lista.is_empty():
		return ""
	var i := (motor.eventos.semana_abs() + Huella.fnv32(pid)) % lista.size()
	return NombresPartido.resolver(Idioma.t(String(lista[i])), pid, motor.coalicion.partidos)


static func crear(motor: MotorTurno, avisar: Callable, cambio: Callable) -> Control:
	var est := motor.estado
	var cfg: Dictionary = motor.catalogo_leyes["coalicion"]
	var col := FilasUI.col(8)
	col.add_child(Tema.etiqueta(Idioma.t("COALICIÓN · %d DE %d ALIADOS") % [est.coalicion.size(), int(cfg["max_aliados"])], 10, Tema.ORO, true))
	col.add_child(Tema.etiqueta(Idioma.t("Apoyo en el Congreso: %d senadores y %d diputados votan contigo.") % [int(est.apoyo_coalicion["senado"]), int(est.apoyo_coalicion["camara"])], 12, Tema.TEXTO))
	col.add_child(Tema.etiqueta(Idioma.t("Los aliados piden ministerios y asesores. Si no los atiendes, bajan su satisfacción, tu cohesión y tus movimientos internos. Con %d o más, potencian un %d %% las cartas de lo que piden.") % [int(cfg["umbral_satisfechos"]), roundi(100.0 * float(cfg["bono_efecto_afin"]))], 11, Tema.TEXTO_SUAVE))
	for pid in motor.coalicion.partidos.keys():
		var p: Dictionary = motor.coalicion.partidos[pid]
		var aliado := est.coalicion.has(pid)
		var pet: Dictionary = p["peticion"]
		var v := FilasUI.col(4)
		var cab := FilasUI.col(2)  # r7: quien preside el partido, con su cara (data/figuras_entorno.json)
		cab.add_child(EscenarioUI.titulo_partido(p, "%s (%s)%s" % [Idioma.t(String(p["nombre"])), p["sigla"], Idioma.t(" · ALIADO") if aliado else ""], Tema.ORO if aliado else Tema.TEXTO))
		var lider: Dictionary = {} if p.has("basado_en") else FichasPersonajes.entorno().get("coalicion:" + String(pid), {})  # un partido nuevo de escenario no tiene presidente con ficha
		if not lider.is_empty():
			var rol := NombresPartido.resolver(Idioma.t(String(lider["rol"])), String(pid), motor.coalicion.partidos)  # se traduce con {sigla} y se llena después
			cab.add_child(Tema.etiqueta("%s · %s" % [String(lider["nombre"]), rol], 11, Tema.TEXTO_SUAVE))
			var frase := frase_lider(motor, String(pid), lider)  # semana 29-dic, punto 22: lo que dice esta semana quien preside el partido
			if frase != "":
				cab.add_child(Tema.etiqueta(Idioma.t("«%s»") % frase, 11, Tema.TEXTO))
		EscenarioUI.jefe_bancada(cab, p, motor.estado.partido)  # §FD: el jefe de bancada que puso el escenario (el presidente del partido es otra persona)
		v.add_child(FichaPersonaje.con_figura("coalicion:" + String(pid), cab) if not lider.is_empty() else cab)
		v.add_child(Tema.etiqueta(Idioma.t("Afinidad ideológica: %d %% · escaños %d sen. / %d dip.") % [roundi(motor.coalicion.afinidad(pid) * 100.0), int(p["escanos_senado"]), int(p["escanos_camara"])], 11, Tema.TEXTO_SUAVE))
		if EscenarioCamaras.es_institucional(motor.catalogo_leyes["hemiciclo"], pid):  # senadores no electos (1990-2006): su bloque, que dice si la inclinación es aproximada
			var inst := Tema.etiqueta(Idioma.t("Bloque: %s · senadores no electos, votan cada ley pero no entran a la coalición.") % Idioma.t(String(p.get("alias_bloque", ""))), 11, Tema.TEXTO_SUAVE)
			inst.name = "BloqueInstitucional"
			v.add_child(inst)
		v.add_child(Tema.etiqueta(Idioma.t("Pide: %s, %s y cartas de %s.") % [Tema.cuantos(int(pet["ministerios"]), "ministerio", "ministerios"), Tema.cuantos(int(pet["asesores"]), "asesor", "asesores"), BloqueoCarta.nombre_cat(String(pet["categoria_carta"]))], 11, Tema.TEXTO))
		v.add_child(_jefatura(p, aliado and not motor.mod.tension.amenaza(pid).is_empty()))
		if aliado:
			var sat := float(est.coalicion[pid]["satisfaccion"])
			v.add_child(Tema.etiqueta(Idioma.t("Satisfacción %d %% · cumplimiento de cuotas %d %%") % [roundi(sat), roundi(motor.coalicion.cumplimiento(pid) * 100.0)], 11, Tema.TEXTO, false, 600))
			v.add_child(FilasUI.chip_barra(sat, Tema.color_aprobacion(sat + 12.0)))
			var av := _aviso(sat, cfg)
			v.add_child(Tema.etiqueta(String(av[0]), 11, av[1], false, 600))
			var bq := Tema.boton(Idioma.t("Cuotas") if abierto != pid else Idioma.t("Ocultar"), Tema.PANEL.lightened(0.12), Tema.TEXTO, 13, 44)
			bq.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			bq.pressed.connect(func() -> void:
				abierto = "" if abierto == pid else pid
				cambio.call())
			var bs := Tema.boton("Salir", Tema.ROJO, Tema.TEXTO, 13, 44)
			bs.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			bs.pressed.connect(func() -> void:
				var r := motor.salir_coalicion(pid)
				avisar.call((Idioma.t("Pacto roto") + (Idioma.t(": −%d cohesión y −%d capital.") % [roundi(float(cfg["penal_ruptura_cohesion"])), roundi(float(cfg["penal_ruptura_capital"]))] if est.etapa == "gobierno" else ".")) if bool(r["ok"]) else Razones.texto(r))
				cambio.call())
			var fila := HBoxContainer.new()  # solo los aliados llevan esta fila; creada antes del «if», quedaba huérfana una por partido no aliado
			fila.add_theme_constant_override("separation", 8)
			fila.add_child(bq)
			fila.add_child(bs)
			v.add_child(fila)
			_tension(motor, pid, v, avisar, cambio)
			if abierto == pid:
				v.add_child(_cuotas(motor, pid, avisar, cambio))
		elif motor.mod.tension.bloquea_union(pid) and est.etapa == "gobierno":
			_reconciliar(motor, pid, v, avisar, cambio)
		else:
			var bu := Tema.boton("Unirse a la coalición", Tema.ROJO, Tema.TEXTO, 13, 44)
			bu.pressed.connect(func() -> void:
				var r := motor.unirse_coalicion(pid)
				avisar.call((Idioma.t("%s se une a tu coalición.") % p["sigla"]) if bool(r["ok"]) else Razones.texto(r))
				cambio.call())
			v.add_child(bu)
		col.add_child(FilasUI.tarjeta(v, Tema.PANEL, Tema.ORO if aliado else Color(0, 0, 0, 0)))
	return FilasUI.scroll(col)


static func _jefatura(p: Dictionary, molesto: bool) -> Control:
	## Cara y nombre de la jefatura de bancada del partido (15-dic-2026).
	var l: Dictionary = p.get("lider", {})
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 8)
	var cara := PersonajePixel.new()
	cara.id = String(l.get("id", ""))
	cara.nombre = String(l.get("nombre", ""))
	cara.encuadre = "cara"
	cara.escala = 2
	cara.animado = false
	cara.emocion("molesto" if molesto else "neutral")
	h.add_child(cara)
	var v := VBoxContainer.new()
	v.add_child(Tema.etiqueta_corta(String(l.get("nombre", "")), 12, Tema.TEXTO, true))
	v.add_child(Tema.etiqueta_corta(Idioma.t("Jefatura de bancada"), 11, Tema.TEXTO_SUAVE))
	h.add_child(v)
	return h


static func _tension(motor: MotorTurno, pid: String, v: VBoxContainer, avisar: Callable, cambio: Callable) -> void:
	## Rumbo y ultimátum de un socio, con las respuestas como botones (sim/coalicion_tension.gd).
	var t := motor.mod.tension
	if t.cfg().is_empty():
		return
	var c: Dictionary = motor.estado.coalicion[pid]
	var der := float(c.get("der", 0.0))
	var umbral := float(t.cfg()["umbral_deriva"])
	if der >= umbral * 0.5:
		v.add_child(Tema.etiqueta(Idioma.t("Rumbo: te estás alejando de su línea (%s de %s). Juega cartas de lo que pide para acercarte.") % [Tema.dec(der), Tema.dec(umbral, 0)], 11, Tema.mal() if der >= umbral else Tema.ORO, false, 600))
	var am := t.amenaza(pid)
	if am.is_empty():
		return
	var faltan := maxi(0, int(am["vence"]) - motor.eventos.semana_abs())
	var motivo := String({"rumbo": Idioma.t("el gobierno se aleja de su línea"), "cargos": Idioma.t("no tiene los cargos que pide"), "malestar": Idioma.t("su gente está molesta")}.get(String(am["mot"]), ""))
	v.add_child(Tema.etiqueta(Idioma.t("Ultimátum: %s. Si no se calma en %s, rompe la coalición.") % [motivo, Tema.cuantos(faltan, "semana", "semanas")], 12, Tema.mal(), true))
	for r in t.respuestas(pid):
		var rid := String(r["id"])
		var det := Idioma.t(String(r["detalle"])) + (Idioma.t(" · resulta con %s de probabilidad") % Tema.pct(float(r["prob"]) * 100.0) if float(r["prob"]) < 1.0 else "")
		var b := FilasUI.fila_boton([[String(r["titulo"]), 13, Tema.TINTA, true], [det if bool(r["ok"]) else Razones.texto({"razon": r["razon"]}), 11, Tema.GRIS_CLARO]], Tema.CREMA, 60.0)
		b.name = "Responder_" + rid
		b.disabled = not bool(r["ok"])
		b.pressed.connect(func() -> void:
			var x := t.responder(pid, rid)
			avisar.call((Idioma.t("Respuesta aceptada: satisfacción %d %%.") % roundi(float(x["satisfaccion"]))) if bool(x.get("resulto", false)) else (Razones.texto(x) if not bool(x["ok"]) else Idioma.t("No resultó: siguen molestos.")))
			cambio.call())
		v.add_child(b)


static func _reconciliar(motor: MotorTurno, pid: String, v: VBoxContainer, avisar: Callable, cambio: Callable) -> void:
	## Ex socio con rencor: cuánto falta y el botón para pedir la reconciliación.
	var t := motor.mod.tension
	v.add_child(Tema.etiqueta(Idioma.t("Rompió contigo: rencor %s. Su bancada vota más en tu contra.") % Tema.pct(t.rencor(pid) * 100.0), 11, Tema.mal(), false, 600))
	var ver := t.verificar_reconciliar(pid)
	var b := Tema.boton(Idioma.t("Reconciliarse · %s de capital") % Tema.dec(t.costo_reconciliar(pid)), Tema.ROJO, Tema.TEXTO, 13, 44)
	b.name = "Reconciliar"
	b.disabled = not bool(ver["ok"])
	b.pressed.connect(func() -> void:
		var r := t.reconciliar(pid)
		avisar.call(Idioma.t("%s vuelve a tu coalición.") % String(motor.coalicion.partidos[pid]["sigla"]) if bool(r["ok"]) else Razones.texto(r))
		cambio.call())
	v.add_child(b)
	if not bool(ver["ok"]):
		v.add_child(Tema.etiqueta(Razones.texto(ver), 11, Tema.TEXTO_SUAVE))
