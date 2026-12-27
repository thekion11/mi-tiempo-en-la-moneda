class_name PanelDelegar
extends RefCounted
## Hoja de delegación (DISENO_V2 §5): elige un ministro del gabinete, muestra su probabilidad de fallo ANTES de confirmar
## y ejecuta la carta por delegacion.costo_mov movimientos (menos que jugarla). Máximo `leyes.delegacion.max_por_turno` por turno.


const MANO_ANCHO := 104.0  # tamaño de una carta de la mano (ManoUI.ANCHO y ALTO)
const MANO_ALTO := 170.0


static func color_riesgo(p: float) -> Color:
	return Tema.bien() if p <= 0.25 else (Tema.ORO if p <= 0.45 else FilasUI.ROJO_TEXTO)


static func crear(motor: MotorTurno, idx: int, region: String, al_terminar: Callable, al_cerrar: Callable = Callable()) -> Control:
	var est := motor.estado
	var carta: Dictionary = est.mano[idx]
	var maximo := int(motor.catalogo_leyes["delegacion"]["max_por_turno"])
	var raiz := Control.new()
	raiz.set_anchors_preset(Control.PRESET_FULL_RECT)
	var h := Disposicion.activa()  # escritorio ancho: cuadro centrado de dos columnas (la carta y el riesgo a la izquierda, los ministros a la derecha)
	var velo := ColorRect.new()
	velo.color = Color(0, 0, 0, 0.74 if h else 0.62)
	velo.set_anchors_preset(Control.PRESET_FULL_RECT)
	raiz.add_child(velo)
	var hoja := PanelContainer.new()
	var caja := Tema.caja(Tema.OCEANO, 22, Color("#4C84AE"), 2)
	if h:
		caja.shadow_size = 28  # el cuadro se despega del fondo
		caja.shadow_color = Color(0, 0, 0, 0.55)
		caja.content_margin_left = 22.0
		caja.content_margin_right = 22.0
		caja.content_margin_top = 18.0
		caja.content_margin_bottom = 18.0
	hoja.add_theme_stylebox_override("panel", caja)
	if h:
		var alto := minf(520.0, Disposicion.lienzo().y - 48.0)
		hoja.set_anchors_preset(Control.PRESET_CENTER)
		hoja.offset_left = -440.0
		hoja.offset_right = 440.0
		hoja.offset_top = -alto * 0.5
		hoja.offset_bottom = alto * 0.5
		hoja.grow_horizontal = Control.GROW_DIRECTION_BOTH  # si el contenido pide más alto (título o aviso largos), crece hacia ambos lados y sigue centrado
		hoja.grow_vertical = Control.GROW_DIRECTION_BOTH
	else:
		hoja.anchor_left = 0.0
		hoja.anchor_right = 1.0
		hoja.anchor_top = 1.0
		hoja.anchor_bottom = 1.0
		hoja.offset_left = 8.0
		hoja.offset_right = -8.0
		hoja.offset_top = -560.0
		hoja.offset_bottom = -8.0
	raiz.add_child(hoja)
	var v := FilasUI.col(10 if h else 8)
	hoja.add_child(v)
	var izq: BoxContainer = v  # donde van la carta y el resumen
	var der: BoxContainer = v  # donde va la lista de ministros
	if h:
		var cuerpo := HBoxContainer.new()
		cuerpo.add_theme_constant_override("separation", 22)
		cuerpo.size_flags_vertical = Control.SIZE_EXPAND_FILL
		izq = FilasUI.col(10)
		izq.custom_minimum_size = Vector2(290, 0)
		der = FilasUI.col(8)
		der.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		cuerpo.add_child(izq)
		cuerpo.add_child(der)
		v.add_child(cuerpo)
	izq.add_child(Tema.etiqueta(Idioma.t("DELEGAR EN UN MINISTRO · %d de %d hoy") % [est.delegadas_turno, maximo], 11 if h else 10, Tema.ORO, true))
	var tit_carta := Tema.etiqueta(Idioma.t(String(carta["titulo"])), 20 if h else 16, Tema.TEXTO, true)
	PulsacionLarga.enganchar(tit_carta, carta, motor)  # #24: mantener el dedo sobre el nombre muestra la ficha completa
	izq.add_child(tit_carta)
	if h:  # la carta que se delega, a la vista
		var marco := Control.new()
		marco.custom_minimum_size = Vector2(146.0, 238.0)
		var cu := CartaUI.new()
		cu.configurar(carta, motor.costo_carta(carta, ""))
		cu.size = Vector2(MANO_ANCHO, MANO_ALTO)
		cu.scale = Vector2(1.4, 1.4)
		cu.mouse_filter = Control.MOUSE_FILTER_IGNORE
		marco.add_child(cu)
		izq.add_child(marco)
	izq.add_child(Tema.etiqueta("No gasta movimientos, pero puede salir mal: si falla, el efecto se reduce a la mitad y puede haber polémica.", 12 if h else 11, Tema.TEXTO_SUAVE))
	var n_enc := motor.mod.encargos.disponibles().size()  # 26-dic-2026: los encargos propios usan el mismo cupo
	if n_enc > 0:
		izq.add_child(Tema.etiqueta(Idioma.t("Tus ministros tienen %s listos en Gestión › Encargos.") % Tema.cuantos(n_enc, "encargo propio", "encargos propios"), 11, Tema.ORO))
	if h:
		der.add_child(Tema.etiqueta("Elige quién la ejecuta", 13, Tema.TEXTO, true))
	var cerrar := func() -> void:
		raiz.queue_free()
		if al_cerrar.is_valid():
			al_cerrar.call()
	var motivo := ""
	var costo_mov := int(motor.catalogo_leyes["delegacion"].get("costo_mov", 0))
	if est.etapa != "gobierno":
		motivo = Idioma.t("Solo se puede delegar en gobierno.")
	elif est.delegadas_turno >= maximo:
		motivo = Razones.texto({"razon": "limite_delegaciones"})
	elif est.pa_actual < costo_mov:  # R1-equilibrio: delegar cuesta movimientos
		motivo = Razones.texto({"razon": "pa_insuficiente", "costo": costo_mov})
	elif FrenoDelegacion.de_carta(motor, carta) != "":  # evaluación 3: el ministro no abre obras sin capacidad ni gasta sin caja
		motivo = Razones.texto({"razon": FrenoDelegacion.de_carta(motor, carta)})
	var lista := FilasUI.col(6)
	var elegido := [""]
	var detalle := Tema.etiqueta("", 15 if h else 12, Tema.TEXTO, h, 600)
	var confirmar := Tema.boton("Delegar", Tema.ROJO, Tema.TEXTO, 15, 48)
	var botones := {}
	var elegir := func(id: String) -> void:
		elegido[0] = id
		var p := motor.prob_fallo_delegacion(idx, id)
		var mi: Dictionary = motor.catalogo_ministros[id]
		detalle.text = Idioma.t("%s: %d %% de fallar. %s") % [mi["alias"], roundi(p * 100.0),
				Idioma.t("Es de su área: ejecuta mejor.") if mi["categoria_afin"] == carta["categoria"] else Idioma.t("Fuera de su área: más riesgo.")]
		detalle.add_theme_color_override("font_color", color_riesgo(p))
		confirmar.text = Idioma.t("Delegar con %s de riesgo") % Tema.pct_frac(p) if costo_mov == 0 \
				else Idioma.t("Delegar · %s · %s de riesgo") % [Tema.cuantos(costo_mov, Idioma.t("movimiento"), Idioma.t("movimientos")), Tema.pct_frac(p)]
		confirmar.disabled = motivo != ""
		for k in botones.keys():
			var on: bool = k == id
			for e in ["normal", "hover", "pressed", "focus"]:
				botones[k].add_theme_stylebox_override(e, Tema.caja(Tema.PANEL if not on else Color("#2A6A96"), 14, Tema.ORO if on else Color(0, 0, 0, 0), 2 if on else 0))
	var mejor := ""
	var mejor_p := 2.0
	var orden: Array = est.gabinete.duplicate()
	orden.sort_custom(func(a: String, b: String) -> bool: return motor.prob_fallo_delegacion(idx, a) < motor.prob_fallo_delegacion(idx, b))
	for id in orden:
		var mi: Dictionary = motor.catalogo_ministros[id]
		var p := motor.prob_fallo_delegacion(idx, id)
		if p < mejor_p:
			mejor_p = p
			mejor = id
		var afin: bool = mi["categoria_afin"] == carta["categoria"]
		var b := FilasUI.fila_boton([["%s%s" % [mi["alias"], Idioma.t(" · de su área") if afin else ""], 13, Tema.TEXTO, true],
				[mi["cartera"], 11, Tema.TEXTO_SUAVE], [Idioma.t("Probabilidad de fallo: %s") % Tema.pct_frac(p), 11, color_riesgo(p)]], Tema.PANEL, 68.0 if h else 62.0)
		botones[id] = b
		b.pressed.connect(func() -> void:
			elegir.call(id)
			Movimiento.destello(detalle, Tema.ORO, 0.35))  # el riesgo de quien elegiste, a la vista
		lista.add_child(b)
	var sc := FilasUI.scroll(lista)
	sc.custom_minimum_size = Vector2(0, 290)
	sc.size_flags_vertical = Control.SIZE_EXPAND_FILL
	der.add_child(sc)
	if motivo != "":
		izq.add_child(Tema.etiqueta(motivo, 12, Tema.ORO, true))
	izq.add_child(detalle)
	confirmar.pressed.connect(func() -> void:
		var tit := String(motor.estado.mano[idx].get("titulo", "")) if idx < motor.estado.mano.size() else ""
		var r := motor.delegar_carta(idx, String(elegido[0]), region)
		r["titulo_carta"] = tit  # §FB: avisos más específicos (quién, qué y cuántas delegaciones quedan)
		r["ministro_id"] = String(elegido[0])  # su cara en el aviso (PersonajePixel)
		r["ministro_alias"] = String(motor.catalogo_ministros.get(String(elegido[0]), {}).get("alias", ""))
		r["ministro_cartera"] = String(motor.catalogo_ministros.get(String(elegido[0]), {}).get("cartera", ""))  # #68: cargo en el aviso del ministro
		r["quedan_delegaciones"] = maxi(0, int(motor.catalogo_leyes["delegacion"]["max_por_turno"]) - motor.estado.delegadas_turno)
		r["linea_personaje"] = VozEscrita.linea(motor, String(elegido[0]), "delegacion_bien" if AvisoPersonaje.delegacion_bien(r) else "delegacion_mal", {"carta": Idioma.t(tit)})
		var capa := raiz.get_parent() as Control
		cerrar.call()
		if capa != null and bool(r.get("ok", false)):  # mejora #61: un sello marca la carta delegada
			Feedback.sello(capa, Idioma.t("FALLÓ") if bool(r.get("fallo", false)) or bool(r.get("escandalo", false)) else Idioma.t("DELEGADA"), Tema.ROJO if bool(r.get("escandalo", false)) else Tema.ORO)
		al_terminar.call(r))
	var cancelar := Tema.boton("Cancelar", Tema.PANEL, Tema.TEXTO, 14, 44)
	cancelar.pressed.connect(cerrar)
	if h:  # los dos botones en una fila al pie del cuadro
		var pie := HBoxContainer.new()
		pie.add_theme_constant_override("separation", 12)
		cancelar.custom_minimum_size.y = 48.0
		Ajustes.fijar_ancho(cancelar, 170.0)
		confirmar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		pie.add_child(cancelar)
		pie.add_child(confirmar)
		v.add_child(pie)
	else:
		v.add_child(confirmar)
		v.add_child(cancelar)
	if mejor != "":
		elegir.call(mejor)
	raiz.set_meta("atras", cerrar)  # botón Atrás de Android: cierra la hoja
	CerrarFuera.conectar(velo, cerrar, func() -> bool: return motivo == "" and String(elegido[0]) != "", Idioma.t("Toca fuera otra vez para cerrar sin delegar."))  # #30: hay un ministro elegido sin confirmar
	Movimiento.aparecer(velo, 0.0, 0.16)
	Movimiento.aparecer(hoja)
	return raiz
