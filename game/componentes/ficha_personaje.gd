class_name FichaPersonaje
extends RefCounted
## V3-20: ficha del personaje del jugador (biografía, habilidad, rasgos, estilo vigente). Se abre desde la pausa (escritorio) y desde la
## hoja «Partido» de Gestión (teléfono). Gobernando ofrece cambiar de estilo una vez por gobierno pagando capital (MotorPersonaje.cambiar_estilo,
## entrada «ext»). V3-17/18/19: reputación y pasado, relaciones con figuras ficticias (gestos «Acercarte» y «Enfrentar», uno por semana)
## y cómo reaccionan ministros, Congreso, oposición y prensa a tu estilo. Atrás (meta «atras») o «Cerrar» la quitan.


static func crear(motor: MotorTurno, avisar: Callable, cambio: Callable) -> Control:
	var raiz := FilasUI.capa_opaca()
	raiz.name = "FichaPersonaje"
	var cerrar := func() -> void: raiz.queue_free()
	raiz.set_meta("atras", cerrar)
	var mc := MarginContainer.new()
	mc.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for lado in ["left", "right"]:
		mc.add_theme_constant_override("margin_" + lado, 20)
	mc.add_theme_constant_override("margin_top", roundi(maxf(40.0, Tema.margen_superior())))
	mc.add_theme_constant_override("margin_bottom", roundi(maxf(24.0, Tema.margen_inferior())))
	raiz.add_child(mc)
	var v := FilasUI.col(8)
	mc.add_child(v)
	v.add_child(Tema.etiqueta("Tu personaje", 22, Tema.TEXTO, true))
	v.add_child(FilasUI.nota(nota(motor.estado.partido)))
	var col := FilasUI.col(8)
	v.add_child(FilasUI.scroll(col))
	_contenido(col, motor, avisar, func() -> void:
		cambio.call()
		raiz.queue_free())
	var b := Tema.boton("Cerrar", Tema.PANEL, Tema.TEXTO, 15, 48)
	b.name = "CerrarFichaPersonaje"
	b.pressed.connect(cerrar)
	v.add_child(b)
	return raiz


static func nota(partido: Dictionary) -> String:
	## §FD, «Jugar como»: «Personaje histórico» solo con el nombre del gobernante en un escenario de las épocas (EpocaModos.de_epoca); con un
	## nombre de un escenario de la comunidad (puede ser inventado), una nota neutra; sin nombre de escenario, el personaje es ficticio.
	if EscenarioModos.nombre_jugador(partido) == "":
		return "Personaje ficticio. Cifras ilustrativas."
	if EpocaModos.de_epoca(partido.get("escenario")):
		return "Personaje histórico: lo que hagas es ficción. Cifras ilustrativas."
	return "Personaje del escenario: lo que hagas es ficción. Cifras ilustrativas."


static func _linea(col: VBoxContainer, titulo: String, texto: String) -> void:
	var c := FilasUI.col(2)
	c.add_child(Tema.etiqueta(titulo, 11, Tema.TEXTO_SUAVE))
	var l := Tema.etiqueta(texto, 13, Tema.TEXTO)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	c.add_child(l)
	col.add_child(FilasUI.tarjeta(c))


## Cara de pixel art (PersonajePixel) quieta, con el ánimo que dice la partida para `id`.
static func cara(id: String, nombre: String, rol: String, escala: int, encuadre: String, pistas: Dictionary = {}) -> PersonajePixel:
	var p := PersonajePixel.new()
	p.id = id
	p.nombre = nombre
	p.rol = rol
	p.pistas = pistas
	p.encuadre = encuadre
	p.escala = escala
	p.animado = false
	p.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	p.emocion_de_estado()
	return p


## Fila con la cara de una figura de data/figuras_entorno.json (FichasPersonajes.entorno: coalición, directiva del partido, entorno,
## rival de la campaña) a la izquierda y `texto` a la derecha. Sin la figura en los datos, la cara sale del id (siempre la misma).
static func con_figura(id: String, texto: Control, escala: int = 2) -> HBoxContainer:
	var f: Dictionary = FichasPersonajes.entorno().get(id, {})
	var c := cara(id, String(f.get("nombre", "")), "partido" if String(f.get("grupo", "")) in ["partido", "coalicion"] else "", escala, "cara", {"retrato": f.get("retrato", {})})
	c.name = "Cara"
	return _con_cara(texto, c)


static func _con_cara(texto: Control, c: PersonajePixel) -> HBoxContainer:
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 12)
	h.add_child(c)
	texto.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	h.add_child(texto)
	return h


static func _contenido(col: VBoxContainer, motor: MotorTurno, avisar: Callable, tras_cambio: Callable) -> void:
	var cfg: Dictionary = motor.catalogo_leyes.get("personaje", {})
	if cfg.is_empty():
		col.add_child(Tema.etiqueta("Esta partida no tiene personaje.", 13, Tema.TEXTO_SUAVE))
		return
	var mp: MotorPersonaje = motor.mod.personaje
	var pj := mp.personaje()
	var yo := FilasUI.col(2)
	yo.add_child(Tema.etiqueta("Nombre", 11, Tema.TEXTO_SUAVE))
	var nombre := EscenarioModos.nombre_jugador(motor.estado.partido)  # §FD, «Jugar como»: el nombre del gobernante de la época
	if nombre == "":
		nombre = String(pj.get("nombre", ""))
	var nom := Tema.etiqueta(nombre if nombre != "" else Idioma.t("Tú"), 16, Tema.TEXTO, true)
	nom.name = "NombreJugador"
	nom.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	yo.add_child(nom)
	var gob := motor.estado.etapa == "gobierno"
	yo.add_child(Tema.etiqueta(Idioma.t("Presidencia de la República") if gob else Idioma.t("Candidatura presidencial"), 12, Tema.TEXTO_SUAVE))
	var busto := cara("jugador", nombre, "presidente" if gob else "", 3, "busto")
	busto.premios = PremiosVisuales.puestos()
	if EscenarioModos.nombre_jugador(motor.estado.partido) == "":  # la de un gobernante de la época no se cambia
		var b_cara := Tema.boton("Cambiar la cara", Tema.OCEANO.lightened(0.14), Tema.TEXTO, 13, 44)
		b_cara.name = "CambiarCara"
		b_cara.pressed.connect(func() -> void:
			var quien := Animo.nombre_jugador()
			HojaCara.abrir(b_cara, quien, CaraJugador.de_la_partida(), func(c: Dictionary) -> void:
				CaraJugador.guardar(quien, c)
				busto.pistas = {"cara": c}))
		yo.add_child(b_cara)
	col.add_child(FilasUI.tarjeta(_con_cara(yo, busto)))
	var cargo := EscenarioModos.cargo_en(motor.estado.partido.get("escenario"))  # una figura de la época (EpocaFiguras): quién fue
	if cargo != "":
		_linea(col, Idioma.t("Quién fue"), (cargo + ". " + EscenarioModos.resena_en(motor.estado.partido.get("escenario"))).strip_edges())
	var bio: Array = []
	for et in PasoPersonaje.ETAPAS:
		var o: Dictionary = cfg["etapas"][et[0]].get(String(pj.get("etapas", {}).get(et[0], "")), {})
		if not o.is_empty():
			bio.append("%s: %s (%s)" % [et[1], Idioma.t(String(o["nombre"])), Idioma.t(String(o["etiqueta"]))])
	_linea(col, Idioma.t("Biografía") + (Idioma.t(" (derivada de tu habilidad)") if pj.get("derivado", false) else ""), "\n".join(bio))
	var hab: Dictionary = motor.catalogo_leyes["habilidades"]["opciones"].get(String(motor.estado.partido.get("habilidad", "")), {})
	if not hab.is_empty():
		_linea(col, Idioma.t("Habilidad personal"), "%s. %s" % [Idioma.t(String(hab["nombre"])), Idioma.t(String(hab["descripcion"]))])
	var rs: Array = []
	for id in pj.get("rasgos", []):
		var r: Dictionary = cfg["rasgos"].get(String(id), {})
		if not r.is_empty():
			rs.append("%s: %s" % [Idioma.t(String(r["nombre"])), PasoPersonaje.texto_mods((r["pro"] as Dictionary).merged(r["contra"]))])
	if not rs.is_empty():
		_linea(col, Idioma.t("Rasgos"), "\n".join(rs))
	var est := mp.estilo()
	if cfg["estilos"].has(est):
		_linea(col, Idioma.t("Estilo de liderazgo"), "%s. %s" % [Idioma.t(String(cfg["estilos"][est]["nombre"])), Idioma.t(String(cfg["estilos"][est].get("reaccion", "")))])
	if not mp.activo():
		return
	_pasado(col, mp)
	_relaciones(col, motor, mp, cfg, avisar, tras_cambio)
	_evolucion(col, motor, cfg, avisar, tras_cambio)
	if motor.estado.etapa != "gobierno":
		return
	col.add_child(Tema.etiqueta(Idioma.t("Cambiar de estilo (una vez por gobierno, cuesta %d de capital)") % roundi(float(cfg["costo_cambio_estilo"])), 12, Tema.TEXTO_SUAVE))
	for id in cfg["estilos"]:
		if String(id) == est:
			continue
		var b := Tema.boton(Idioma.t(String(cfg["estilos"][id]["nombre"])), Tema.PANEL, Tema.TEXTO, 14, 48)
		b.name = "EstiloPersonaje_%s" % id
		var ver := mp.verificar_cambio(String(id))
		b.disabled = not bool(ver["ok"])
		b.tooltip_text = "" if bool(ver["ok"]) else Razones.texto(ver)
		b.pressed.connect(func() -> void:
			var r := mp.cambiar_estilo(String(id))
			if bool(r["ok"]):
				avisar.call(Idioma.t("Ahora tu estilo es %s.") % String(cfg["estilos"][id]["nombre"]).to_lower())
				tras_cambio.call()
			else:
				avisar.call(Razones.texto(r)))
		col.add_child(b)


static func _pasado(col: VBoxContainer, mp: MotorPersonaje) -> void:
	var rep := mp.reputacion()
	var lin: Array = [Idioma.t("Reputación: %d de 100 (%s)") % [roundi(rep), Idioma.t("limpia") if rep >= 60.0 else (Idioma.t("dañada") if rep >= 30.0 else Idioma.t("quemada"))]]
	for id in mp.pasado():
		lin.append("%s: %s" % [Idioma.t(String(mp.esqueleto(String(id)).get("nombre", id))), Idioma.t("salió a la luz") if mp.revelados().has(id) else Idioma.t("aún oculto")])
	if mp.pasado().is_empty():
		lin.append(Idioma.t("Sin esqueletos en el clóset."))
	_linea(col, Idioma.t("Pasado y reputación"), "\n".join(lin))
	col.add_child(FilasUI.nota("Hechos ficticios. Un esqueleto puede salir a la luz cualquier semana de gobierno."))


static func _relaciones(col: VBoxContainer, motor: MotorTurno, mp: MotorPersonaje, cfg: Dictionary, avisar: Callable, tras: Callable) -> void:
	var rc: Dictionary = cfg["relaciones"]
	col.add_child(Tema.etiqueta(Idioma.t("Relaciones (al llegar a ±%d dan su evento)") % roundi(float(rc["umbral"])), 12, Tema.TEXTO_SUAVE))
	col.add_child(FilasUI.nota("Personajes ficticios. Cifras ilustrativas."))
	for id in mp.figuras():
		var f := mp.figura(String(id))  # §R15c: con el nombre de tu contacto o tu rival si vienes del modo carrera
		var vin := mp.relacion(String(id))
		var fila_f := FilasUI.col(2)
		fila_f.add_child(Tema.etiqueta("%s, %s" % [Idioma.t(String(f["nombre"])), Idioma.t(String(f["papel"]))], 11, Tema.TEXTO_SUAVE))
		fila_f.add_child(Tema.etiqueta(Idioma.t("Vínculo: %+d") % roundi(vin), 13, Tema.TEXTO))
		var fe: Dictionary = FichasPersonajes.entorno().get("entorno:" + String(id), {})  # r7: su cara registrada (data/figuras_entorno.json)
		var c := cara("entorno:" + String(id), String(f["nombre"]), "", 2, "cara", {"alias": String(f["papel"]), "retrato": fe.get("retrato", f.get("retrato", {}))})
		if Animo.de(["entorno:" + String(id), String(id)]) == "neutral":  # sin ánimo en la partida, la cara sigue el vínculo
			c.emocion("contento" if vin >= 20.0 else ("molesto" if vin <= -20.0 else "neutral"))
		col.add_child(FilasUI.tarjeta(_con_cara(fila_f, c)))
		if motor.estado.etapa != "gobierno":
			continue
		var fila := HBoxContainer.new()
		fila.add_theme_constant_override("separation", 8)
		for tipo in [["acercar", Idioma.t("Acercarte (%d de capital)") % roundi(float(rc["gesto_costo_capital"]))], ["enfrentar", Idioma.t("Enfrentar")]]:
			var b := Tema.boton(String(tipo[1]), Tema.PANEL, Tema.TEXTO, 13, 48)
			b.name = "Gesto_%s_%s" % [id, tipo[0]]
			b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			var ver := mp.verificar_gesto(String(id), String(tipo[0]))
			b.disabled = not bool(ver["ok"])
			b.tooltip_text = "" if bool(ver["ok"]) else Razones.texto(ver)
			b.pressed.connect(func() -> void:
				var r := mp.gesto(String(id), String(tipo[0]))
				avisar.call(Idioma.t("Tu vínculo con %s ahora es %+d.") % [Idioma.t(String(f["nombre"])), roundi(mp.relacion(String(id)))] if bool(r["ok"]) else Razones.texto(r))
				if bool(r["ok"]):
					tras.call())
			fila.add_child(b)
		col.add_child(fila)


static func _evolucion(col: VBoxContainer, motor: MotorTurno, cfg: Dictionary, avisar: Callable, tras: Callable) -> void:
	## Evolución en la carrera (V3-23): experiencia, rasgos maduros y, entre gobiernos, cambio de estilo pagando experiencia.
	var ev := motor.mod.evolucion
	var ce: Dictionary = motor.catalogo_leyes["evolucion_personaje"]
	var lin: Array = [Idioma.t("Experiencia: %d (puedes gastar %d)") % [ev.experiencia(), ev.disponible()]]
	lin.append(Idioma.t("Tus rasgos maduraron: sus defectos pesan menos.") if ev.madurado() else Idioma.t("Tus rasgos maduran tras %d semanas sin escándalos (llevas %d).") % [int(ce["semanas_madurar_rasgo"]), ev.semanas_sin_tropiezo()])
	_linea(col, Idioma.t("Evolución en la carrera"), "\n".join(lin))
	col.add_child(FilasUI.nota("Ganas experiencia al cumplir promesas, superar crisis, sobrevivir escándalos y terminar gobiernos."))
	if motor.estado.etapa == "gobierno":
		return
	col.add_child(Tema.etiqueta(Idioma.t("Cambiar de estilo antes del próximo gobierno (cuesta %d de experiencia)") % int(ce["costo_cambio_estilo_exp"]), 12, Tema.TEXTO_SUAVE))
	for id in cfg["estilos"]:
		if String(id) == motor.mod.personaje.estilo():
			continue
		var b := Tema.boton(Idioma.t(String(cfg["estilos"][id]["nombre"])), Tema.PANEL, Tema.TEXTO, 14, 48)
		b.name = "EstiloEntre_%s" % id
		var ver := ev.verificar_cambio(String(id))
		b.disabled = not bool(ver["ok"])
		b.tooltip_text = "" if bool(ver["ok"]) else Razones.texto(ver)
		b.pressed.connect(func() -> void:
			var r := ev.cambiar_estilo(String(id))
			avisar.call(Idioma.t("Ahora tu estilo es %s.") % String(cfg["estilos"][id]["nombre"]).to_lower() if bool(r["ok"]) else Razones.texto(r))
			if bool(r["ok"]):
				tras.call())
		col.add_child(b)
