class_name PanelDiplomacia
extends RefCounted
## Diplomacia multilateral (docs/DECISIONES.md §CY): los organismos internacionales con la situación de Chile en cada uno y las gestiones de
## ingreso, y el Consejo de Seguridad (reglas reales, candidatura, gestiones por grupo, votación y resoluciones). Lo usa PanelMundo.
## Solo presentación: todo lo decide MotorDiplomacia.

const ESTADOS := {"miembro": "Miembro", "asociado": "Asociado", "observador": "Observador", "socio": "Socio", "no_miembro": "No es miembro", "en_adhesion": "En proceso de adhesión"}
const GRUPOS := {"GRULAC": "América Latina y el Caribe", "África": "África", "Asia-Pacífico": "Asia-Pacífico", "Europa Oriental": "Europa Oriental", "Europa Occidental y otros": "Europa Occidental y otros"}
const POSTURAS := [["favor", "A favor"], ["abstencion", "Abstención"], ["contra", "En contra"]]


static func texto_estado(o: Dictionary, estado: String) -> String:
	var t := Idioma.t(String(ESTADOS.get(estado, estado)))
	return Idioma.t("%s desde %d") % [t, int(o["desde"])] if o["desde"] != null and estado == String(o["estado_chile"]) else t


static func texto_resultado(motor: MotorTurno, accion: String, r: Dictionary) -> String:
	if not bool(r.get("ok", false)):
		return Razones.texto(r)
	match accion:
		"ingreso":
			return Idioma.t("Gestión abierta: en %s podrás cerrarla.") % Tema.cuantos(int(r["semanas"]), "semana", "semanas")
		"cerrar_ingreso":
			return Idioma.t("La gestión resultó: %s.") % PanelRedes.texto_efectos(r["efectos"]) if bool(r["exito"]) else Idioma.t("La gestión no resultó: los países clave no dieron su apoyo.")
		"candidatura":
			return Idioma.t("Candidatura lanzada: la votación es en %s.") % Tema.cuantos(int(r["semanas"]), "semana", "semanas")
		"gestion":
			return Idioma.t("Gestión hecha: se estiman %d votos de %d.") % [int(r["estimado"]), motor.mod.diplomacia.votos_necesarios()]
		"votacion":
			return Idioma.t("%s %d votos de %d necesarios. %s.") % [Idioma.t("Chile fue elegido:") if bool(r["gano"]) else Idioma.t("Chile no fue elegido:"), int(r["votos"]), int(r["necesarios"]), PanelRedes.texto_efectos(r["efectos"])]
	return Idioma.t("Voto emitido: %s.") % PanelRedes.texto_efectos(r["efectos"]) if not (r["efectos"] as Array).is_empty() else Idioma.t("Voto emitido.")


static func _accion(texto: String, meta: String, activo: bool, al_tocar: Callable, alto: float = 52.0) -> Button:
	var b := Tema.boton(texto, FilasUI.HONDO, Tema.TEXTO, 12, alto)
	b.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	b.set_meta("accion", meta)
	b.disabled = not activo
	b.pressed.connect(al_tocar)
	return b


static func organismos(col: VBoxContainer, motor: MotorTurno, avisar: Callable) -> void:
	var dip := motor.mod.diplomacia
	var v := dip.vista()
	var ing: Dictionary = motor.catalogo_leyes["diplomacia"]["ingresos"]
	var por_id := {}
	for c in ing["candidatos"]:
		por_id[String(c["id"])] = c
	var g: Dictionary = v["gestion"]
	if not g.is_empty():
		var lista := int(g["semanas"]) == 0
		var caja := FilasUI.col(6)
		caja.add_child(Tema.etiqueta(Idioma.t("Gestión en curso: %s") % _sigla(motor, String(g["id"])), 13, Tema.ORO, false, 600))
		caja.add_child(Tema.etiqueta(Idioma.t("Lista para cerrar.") if lista else Idioma.t("Faltan %s.") % Tema.cuantos(int(g["semanas"]), "semana", "semanas"), 12, Tema.TEXTO_SUAVE))
		caja.add_child(_accion(Idioma.t("Cerrar la gestión · %d %% de éxito") % roundi(100.0 * dip.prob_ingreso(String(g["id"]))), "cerrar_ingreso", lista and motor.estado.etapa == "gobierno", func() -> void: avisar.call("cerrar_ingreso", dip.actuar("cerrar_ingreso")), 44.0))
		col.add_child(FilasUI.tarjeta(caja))
	var destino: Container = col
	if Disposicion.activa():  # escritorio: los organismos en dos columnas
		var grilla := GridContainer.new()
		grilla.columns = 2
		grilla.add_theme_constant_override("h_separation", 8)
		grilla.add_theme_constant_override("v_separation", 8)
		grilla.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		col.add_child(grilla)
		destino = grilla
	for o in motor.mod.mundo.catalogo.get("organismos", []):
		var id := String(o["id"])
		var estado := dip.estado_organismo(id)
		var cuerpo := FilasUI.col(4)
		var cab := HBoxContainer.new()
		var nombre := Tema.etiqueta("%s · %s" % [Idioma.t(String(o["sigla"])), Idioma.t(String(o["nombre"]))], 13, Tema.TEXTO, false, 600)
		nombre.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		cab.add_child(nombre)
		cuerpo.add_child(cab)
		cuerpo.add_child(Tema.etiqueta(Idioma.t("Chile: %s") % texto_estado(o, estado), 12, Tema.bien() if estado == "miembro" else (Tema.ORO if estado != "no_miembro" else Tema.TEXTO_SUAVE), false, 600))
		cuerpo.add_child(Tema.etiqueta(String(o["que_hace"]), 11, Tema.TEXTO_SUAVE))
		if por_id.has(id) and estado != "miembro" and motor.estado.etapa == "gobierno" and not (g.get("id", "") == id):
			var c: Dictionary = por_id[id]
			var ver := dip.verificar_ingreso(id)
			cuerpo.add_child(_accion(Idioma.t("%s · %d %% de éxito\nCuesta %s de capital y tarda %s. Si resulta: %s") % [Idioma.t(String(c["meta"])), roundi(100.0 * dip.prob_ingreso(id)), Tema.dec(float(ing["costo_capital"])), Tema.cuantos(int(ing["semanas_gestion"]), "semana", "semanas"), PanelRedes.texto_efectos(c["efectos"])],
					"ingreso:" + id, bool(ver["ok"]), func() -> void: avisar.call("ingreso", dip.actuar("ingreso", id)), 64.0))
		var tarjeta := FilasUI.tarjeta(cuerpo)
		tarjeta.set_meta("organismo", id)
		tarjeta.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		destino.add_child(tarjeta)
	col.add_child(FilasUI.nota("Situación de Chile en cada organismo: dato real con fuente (corte 2-dic-2026). Las gestiones de ingreso y sus efectos son ilustrativos del juego."))


static func _sigla(motor: MotorTurno, id: String) -> String:
	for o in motor.mod.mundo.catalogo.get("organismos", []):
		if String(o["id"]) == id:
			return Idioma.t(String(o["sigla"]))
	return id


static func consejo(col: VBoxContainer, motor: MotorTurno, avisar: Callable) -> void:
	var dip := motor.mod.diplomacia
	var v := dip.vista()
	var cfg: Dictionary = motor.catalogo_leyes["diplomacia"]["consejo"]
	var real: Dictionary = motor.mod.mundo.catalogo["consejo"]
	var gobierno := motor.estado.etapa == "gobierno"
	var reglas := FilasUI.col(4)
	reglas.add_child(Tema.etiqueta("Consejo de Seguridad de la ONU", 15, Tema.TEXTO, true))
	var periodos: Array[String] = []
	for p in real["periodos_chile"]:
		periodos.append("%d-%d" % [int(p[0]), int(p[1])])
	reglas.add_child(Tema.etiqueta(Idioma.t("%d miembros permanentes y %d no permanentes con mandato de %s. %s %s %s") % [(real["permanentes"] as Array).size(), int(real["no_permanentes"]), Tema.cuantos(int(real["duracion_anios"]), Idioma.t("año"), Idioma.t("años")), Idioma.t(String(real["regla_eleccion"])), Idioma.t(String(real["regla_reeleccion"])), Idioma.t(String(real["regla_veto"]))], 11, Tema.TEXTO_SUAVE))
	reglas.add_child(Tema.etiqueta(Idioma.t("Chile fue miembro no permanente en %s.") % ", ".join(periodos), 11, Tema.TEXTO_SUAVE))
	col.add_child(FilasUI.tarjeta(reglas))
	var estado := Tema.etiqueta("", 13, Tema.ORO, false, 600)
	estado.name = "EstadoConsejo"
	col.add_child(estado)
	match String(v["fase"]):
		"":
			estado.text = Idioma.t("Chile no tiene asiento. Puedes lanzar una candidatura: se necesitan %d votos de %d.") % [int(v["necesarios"]), int(cfg["votantes"])]
			col.add_child(_accion(Idioma.t("Lanzar la candidatura\nCuesta %s de capital. La votación es en %s.") % [Tema.dec(float(cfg["costo_capital_candidatura"])), Tema.cuantos(int(cfg["semanas_campana"]), "semana", "semanas")], "candidatura", bool(dip.verificar_candidatura()["ok"]), func() -> void: avisar.call("candidatura", dip.actuar("candidatura"))))
		"campana":
			var s := int(v["semanas_votacion"])
			estado.text = Idioma.t("Candidatura en campaña: se estiman %d votos de los %d necesarios. %s") % [int(v["estimado"]), int(v["necesarios"]), Idioma.t("La Asamblea General puede votar ya.") if s == 0 else Idioma.t("La votación es en %s.") % Tema.cuantos(s, "semana", "semanas")]
			col.add_child(FilasUI.titulo("Gestiones por grupo regional"))
			var g: Dictionary = cfg["gestion_grupo"]
			for grupo in GRUPOS.keys():
				var hechas := int(v["apoyo"].get(grupo, 0))
				col.add_child(_accion(Idioma.t("%s · %d de %d gestiones\nCuesta %s de capital y suma apoyo en todo el grupo.") % [Idioma.t(String(GRUPOS[grupo])), hechas, int(g["max_por_grupo"]), Tema.dec(float(g["costo_capital"]))], "gestion:" + String(grupo), bool(dip.verificar_gestion(String(grupo))["ok"]), func() -> void: avisar.call("gestion", dip.actuar("gestion", String(grupo)))))
			col.add_child(_accion(Idioma.t("Ir a la votación de la Asamblea General"), "votacion", gobierno and s == 0, func() -> void: avisar.call("votacion", dip.actuar("votacion")), 48.0))
		"asiento":
			estado.text = Idioma.t("Chile es miembro no permanente del Consejo: le quedan %s.") % Tema.cuantos(int(v["semanas_asiento"]), "semana", "semanas")
			var r := dip.resolucion_pendiente()
			if r.is_empty():
				col.add_child(Tema.etiqueta("No hay resoluciones en votación esta semana.", 12, Tema.TEXTO_SUAVE))
			else:
				var caja := FilasUI.col(6)
				caja.add_child(Tema.etiqueta(Idioma.t(String(r["titulo"])), 14, Tema.TEXTO, true))
				caja.add_child(Tema.etiqueta(Idioma.t(String(r["descripcion"])), 12, Tema.TEXTO_SUAVE))
				for par in POSTURAS:
					var ef: Array = r["opciones"][par[0]]["efectos"]
					caja.add_child(_accion("%s%s" % [Idioma.t(String(par[1])), "" if ef.is_empty() else "\n" + PanelRedes.texto_efectos(ef)], "voto:" + String(par[0]), gobierno, func() -> void: avisar.call("voto", dip.actuar("voto", String(par[0])))))
				caja.add_child(FilasUI.nota("Resolución inventada para el juego. Cada voto mueve la relación con los miembros permanentes."))
				col.add_child(FilasUI.tarjeta(caja))
		"espera":
			estado.text = "Chile no puede postular todavía: un miembro saliente no es reelegible para el periodo siguiente, y tras una derrota hay que esperar."
	col.add_child(FilasUI.nota("Reglas y periodos de Chile: Carta de la ONU y sitio del Consejo de Seguridad. La candidatura, los votos y sus efectos son ilustrativos del juego."))
