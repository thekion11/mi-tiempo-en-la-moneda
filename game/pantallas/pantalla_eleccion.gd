class_name PantallaEleccion
extends RefCounted
## Resultado de la elección presidencial (1ª y 2ª vuelta): voto nacional frente al umbral, con cada región pesada por su
## población (pedido del usuario del 27-nov-2026: «Las elecciones deben tomar en cuenta la población»; salida del motor
## en docs/ELECCION_POBLACION.md), mapa de quién gana cada región y aviso de segunda vuelta. Solo lee.


## Ítem 200 (MEJORAS_PRUEBA_03DIC): voto obligatorio desde la Ley 21.524 (2023), Art. 15 CPR (fuentes.json#cpr_leychile_2026)
const NOTA_VOTO := "El voto es obligatorio (Art. 15 CPR, desde 2023)."
const MAYORIA_ABSOLUTA := 50.0  # Art. 26 CPR: se elige con más de la mitad de los votos válidamente emitidos (regla real, no balance)


static func nota_umbral(umbral: float) -> String:
	## Issue #104 (ítems 180 y 265): la regla real es «más del 50 %»; lo que pasa de ahí es margen de dificultad del juego
	## (la aprobación no es lo mismo que los votos válidos). Se rotula para no enseñar una cifra legal equivocada.
	var margen := umbral - MAYORIA_ABSOLUTA
	if absf(margen) < 0.05:
		return Idioma.t("Regla real: mayoría absoluta, más del 50 % (Art. 26 CPR).")
	var n := Tema.dec(absf(margen), 0 if is_equal_approx(margen, roundf(margen)) else 1)
	if margen > 0.0:  # §R9: frases completas (antes «the game suma 1 punto by difficulty» en inglés)
		return Idioma.t("Regla real: mayoría absoluta, más del 50 %% (Art. 26 CPR); por la dificultad, el juego te exige %s más.") % (Idioma.t("1 punto") if n == "1" else Idioma.t("%s puntos") % n)
	return Idioma.t("Regla real: mayoría absoluta, más del 50 %% (Art. 26 CPR); por la dificultad, el juego te exige %s menos.") % (Idioma.t("1 punto") if n == "1" else Idioma.t("%s puntos") % n)


static func _barra_umbral(valor: float, umbral: float, piso: float) -> Control:
	## Barra del voto nacional con las marcas del umbral y del piso. Ocupa todo el ancho de su tarjeta (en escritorio horizontal la tarjeta es más ancha que en el teléfono).
	var c := Control.new()
	c.custom_minimum_size = Vector2(0, 34)
	var fondo := ColorRect.new()
	fondo.color = Color("#274A66")
	fondo.position = Vector2(0, 10)
	fondo.size = Vector2(310.0, 14)
	c.add_child(fondo)
	var relleno := ColorRect.new()
	relleno.color = Tema.color_aprobacion(valor + 12.0)
	relleno.position = Vector2(0, 10)
	relleno.size = Vector2(0, 14)
	c.add_child(relleno)
	var marcas: Array = []
	for par in [[umbral, Tema.ORO, 4.0], [piso, Tema.TEXTO_SUAVE, 2.0]]:
		if float(par[0]) <= 0.0:
			continue
		var m := ColorRect.new()
		m.color = par[1]
		m.size = Vector2(float(par[2]), 30)
		m.position.y = 2
		c.add_child(m)
		marcas.append([m, float(par[0]), float(par[2])])
	var colocar := func(primera: bool) -> void:
		var w := maxf(c.size.x, 1.0)
		fondo.size.x = w
		for mk in marcas:
			(mk[0] as ColorRect).position.x = w * float(mk[1]) / 100.0 - float(mk[2]) * 0.5
		var lleno := w * clampf(valor, 0.0, 100.0) / 100.0
		if primera:
			Movimiento.ancho(relleno, lleno, 0.25, 1.1)  # la barra se llena; las marcas de umbral quedan fijas
		else:
			relleno.size.x = lleno
	var estado := {"primera": true}
	c.resized.connect(func() -> void:
		if c.size.x <= 0.0:
			return
		colocar.call(bool(estado["primera"]))
		estado["primera"] = false)
	return c


static func veredicto(res: Dictionary) -> Array:
	## [título, color, texto del botón]
	if res["electo"]:
		return [Idioma.t("Ganaste la Presidencia") if int(res["ronda"]) == 1 else Idioma.t("Ganas la segunda vuelta"), Tema.bien(), Idioma.t("Asumir el gobierno")]
	if res["balotaje"]:
		return [Idioma.t("Vas a segunda vuelta"), Tema.ORO, Idioma.t("Ir a la segunda vuelta")]
	return [Idioma.t("No alcanzaste la presidencia"), FilasUI.ROJO_TEXTO, Idioma.t("Ver resultado final")]


static func crear(motor: MotorTurno, regiones: Array, regional: Dictionary, res: Dictionary, al_continuar: Callable, geo: Dictionary = {}) -> Control:
	var h: Dictionary = motor.catalogo_leyes["hemiciclo"]
	var ruido := float(motor.catalogo_leyes["campana"]["ruido_eleccion"])
	var ronda := int(res["ronda"])
	var umbral := float(res["umbral"])
	var piso := float(h["umbral_pasa_balotaje"]) if ronda == 1 else 0.0
	var valor := float(res["voto_final"])
	var ver := veredicto(res)
	Feedback.sonar("urna")  # §R11: la noche electoral abre con el voto que cae en la urna
	var raiz := FilasUI.capa_opaca()
	var dos_col := Disposicion.activa()  # R2-interfaz: en horizontal, el veredicto y la cifra a la izquierda; regiones y mapa a la derecha
	var m := MarginContainer.new()
	m.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	m.add_theme_constant_override("margin_left", roundi(Disposicion.lado(24.0, 1180.0 if dos_col else 900.0)))
	m.add_theme_constant_override("margin_right", roundi(Disposicion.lado(24.0, 1180.0 if dos_col else 900.0)))
	m.add_theme_constant_override("margin_top", roundi(maxf(36.0, Tema.margen_superior())))  # muesca o cámara
	m.add_theme_constant_override("margin_bottom", 113)  # deja libre el botón principal del pie
	raiz.add_child(m)
	var v := FilasUI.col(8)
	m.add_child(v)
	v.add_child(Tema.etiqueta(Idioma.t("ELECCIÓN PRESIDENCIAL · %s") % (Idioma.t("PRIMERA VUELTA") if ronda == 1 else Idioma.t("SEGUNDA VUELTA")), 10, Tema.ORO, true))
	v.add_child(Tema.etiqueta(String(ver[0]), 26, ver[1], true))
	v.add_child(Tema.etiqueta(porque(res, piso), 13, Tema.TEXTO, false, 600))  # el porqué en una lectura de 10 segundos
	var tarjeta := FilasUI.col(4)
	var ue: Dictionary = motor.estado.ultima_eleccion
	for k in ["voto_duro_nacional", "voto_blando_nacional", "gano_por", "rival_nemesis"]:  # el resultado real trae el desglose en estado.ultima_eleccion
		if not res.has(k) and ue.has(k):
			res[k] = ue[k]
	var por_region: Array = res.get("regiones", [])
	tarjeta.add_child(Tema.etiqueta(Idioma.t("Voto nacional el día de la elección") if not por_region.is_empty() else Idioma.t("Aprobación el día de la elección"), 12, Tema.TEXTO_SUAVE))
	var cifra := Tema.etiqueta("", 22, Tema.TEXTO, true)
	Movimiento.contar(cifra, valor, func(x: float) -> String: return Idioma.t("%s %% · umbral %.0f %%") % [Tema.dec(x), umbral], 0.0, 1.1, 0.25)
	tarjeta.add_child(cifra)
	tarjeta.add_child(_barra_umbral(valor, umbral, piso))
	var leyenda := Idioma.t("Marca dorada: umbral de victoria (%.0f %%). %s") % [umbral, nota_umbral(umbral)]
	if ronda == 1:
		leyenda += Idioma.t(" Marca clara: piso para la segunda vuelta (%.0f %%).") % piso
	leyenda += " " + Idioma.t(NOTA_VOTO)
	var aporte := texto_campana(motor)  # §R9: lo que tu campaña dejó y tu rival, a la vista
	if aporte != "":
		tarjeta.add_child(Tema.etiqueta(aporte, 12, Tema.TEXTO, false, 600))
	var balance := BalanceCampanaUI.crear(motor)  # qué te dio cada jugada de la campaña
	if balance != null:
		tarjeta.add_child(balance)
	if res.has("voto_duro_nacional") and not por_region.is_empty():  # piso ideológico: tu base vota igual; el resto es voto blando
		tarjeta.add_child(Tema.etiqueta(Idioma.t("Voto duro (tu base, el piso ideológico): %s · voto blando: %s") % [Tema.pct(float(res["voto_duro_nacional"])), Tema.pct(float(res["voto_blando_nacional"]))], 12, Tema.TEXTO, false, 600))
	if res.has("rival_nemesis"):  # el rival con nombre que dejó tu gobierno (r14): cuánto te sumó o restó
		tarjeta.add_child(linea_rival(motor, float(res["rival_nemesis"])))
	var detalle := FilasUI.col(4)  # §R9: el detalle legal va plegado (antes, dos barras de desplazamiento de texto legal)
	detalle.name = "DetalleLegal"
	detalle.visible = false
	detalle.add_child(Tema.etiqueta(leyenda, 11, Tema.TEXTO_SUAVE))
	detalle.add_child(Tema.etiqueta(Idioma.t("Se mide tu aprobación al cierre, con un margen de ±%.0f puntos propio de la jornada.") % ruido if por_region.is_empty() else texto_poblacion(res, ruido), 11, Tema.TEXTO_SUAVE))
	var ver_det := Tema.boton(Idioma.t("Ver la regla y el detalle"), FilasUI.HONDO, Tema.TEXTO_SUAVE, 12, Tema.TACTIL)
	ver_det.name = "VerDetalle"
	ver_det.pressed.connect(func() -> void: detalle.visible = not detalle.visible)
	tarjeta.add_child(ver_det)
	tarjeta.add_child(detalle)
	var cuerpo := FilasUI.col(8)  # todo lo que sigue al veredicto se desplaza: con letra ×1,5 en 360×640 no cabe entero
	var marco := FilasUI.tarjeta(tarjeta)
	marco.name = "TarjetaVoto"
	for c: Control in [marco, ver_det]:
		c.mouse_filter = Control.MOUSE_FILTER_PASS  # deslizar el dedo encima mueve la pantalla
	if dos_col:
		v.add_child(FilasUI.scroll(marco))  # con la lista o el detalle abiertos no cabe: se desplaza sobre el botón del pie
	else:
		cuerpo.add_child(marco)
	if res["balotaje"]:
		var av := Tema.etiqueta(Idioma.t("Aviso: no llegaste al umbral, pero superaste el piso. Tienes %d semanas más de campaña para subir tu aprobación; en la segunda vuelta necesitas más del %.0f %%, sin ajuste por dificultad.") % [int(h["semanas_balotaje"]), UmbralEleccion.de_ronda(motor, 2)], 12, Tema.TINTA, false, 600)
		cuerpo.add_child(FilasUI.tarjeta(av, Tema.ORO))
	elif not res["electo"] and ronda == 2:  # en primera vuelta el porqué ya dice el piso y el umbral en una sola frase (§R9)
		cuerpo.add_child(Tema.etiqueta(Idioma.t("La aprobación no pasó del %.0f %%.") % umbral, 12, FilasUI.ROJO_TEXTO, false, 600))
	var lista := FilasUI.col(5)
	if por_region.is_empty():
		cuerpo.add_child(FilasUI.titulo("Aprobación por región"))
		_lista_aprobacion(lista, regiones, regional)
		cuerpo.add_child(lista)
	else:
		cuerpo.add_child(FilasUI.titulo("Voto por región, de la más poblada a la menos poblada"))
		_lista_poblacion(lista, regiones, por_region, umbral)
		var fila := HBoxContainer.new()
		fila.add_theme_constant_override("separation", 10)
		fila.custom_minimum_size.y = maxf(300.0, Tema.alto_util() - 480.0)  # mapa y lista con alto propio: con letra grande el resto se desplaza
		var conteo := Tema.etiqueta("", 12, Tema.ORO, false, 700)  # «Regiones ganadas: 9 de 16 · 70 % del país», cuenta mientras se pinta el mapa
		cuerpo.add_child(conteo)
		var mapa: MapaChile = null
		if not geo.is_empty():
			mapa = _mapa_ganador(geo, regiones, por_region)
			fila.add_child(mapa)
		fila.add_child(FilasUI.scroll(lista))
		cuerpo.add_child(fila)
		_animar_recuento(raiz, mapa, conteo, por_region, ver)
	cuerpo.add_child(FilasUI.nota("Cifras ilustrativas"))
	if dos_col:
		var columnas := HBoxContainer.new()
		columnas.add_theme_constant_override("separation", 28)
		m.remove_child(v)
		m.add_child(columnas)
		v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		columnas.add_child(v)
		var der := FilasUI.scroll(cuerpo)
		der.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		der.size_flags_stretch_ratio = 1.3
		columnas.add_child(der)
	else:
		v.add_child(FilasUI.scroll(cuerpo))
	Movimiento.escalonar(v, 0.05, 0.05)
	Movimiento.escalonar(lista, 0.45, 0.035, 18)
	if res["electo"]:
		var conf := Particulas.new()
		conf.modo = "confeti"
		conf.cantidad = 46
		conf.estilo = "tricolor"  # ítem 55: confeti de la bandera al ganar
		raiz.add_child(conf)
		raiz.move_child(conf, 1)  # sobre el fondo y bajo el contenido: el confeti no tapa el título ni las cifras
	var b := FilasUI.boton_pie(String(ver[2]), 900.0)
	b.pressed.connect(func() -> void:
		raiz.queue_free()
		Musica.etapa(motor.estado.etapa)  # sale la pista de la noche electoral (balotaje: vuelve la de campaña; al ganar, CambioMando pone la de gobierno)
		al_continuar.call())
	raiz.add_child(b)
	raiz.set_meta("atras", "Toca el botón de abajo para seguir.")  # Atrás no salta el resultado de la elección
	return Tapa.cubrir(raiz, false)  # opaca a pantalla completa: lo de abajo (el día y el fondo de Main) no se dibuja


static func texto_poblacion(res: Dictionary, ruido: float) -> String:
	## «El voto nacional pesa cada región según sus habitantes. Mayoría por población… Votos estimados: 6,1 millones…» (las regiones ganadas van en porque()).
	var por := {"ambas": Idioma.t(" Mayoría en población y en número de regiones."), "solo_poblacion": Idioma.t(" Mayoría por población, aunque no en número de regiones."),
		"solo_regiones": Idioma.t(" Más regiones, pero no la mayoría de la población."), "ninguna": Idioma.t(" Ni mayoría de población ni de regiones.")}
	return Idioma.t("El voto nacional pesa cada región según sus habitantes.%s Votos estimados: %s millones (margen de ±%.0f puntos propio de la jornada).") % [
		String(por.get(String(res.get("gano_por", "")), "")), Tema.dec(float(res.get("votos_estimados_miles", 0.0)) / 1000.0), ruido]


static func _nombre(regiones: Array, id: String) -> String:
	for r in regiones:
		if String(r["id"]) == id:
			return NombreRegion.largo(String(r["nombre"])).replace(" y la Antártica Chilena", "")  # #252: fila con espacio
	return id


static func _lista_poblacion(lista: VBoxContainer, regiones: Array, por_region: Array, umbral: float) -> void:
	## Una fila por región, de la más poblada a la menos: voto (con la marca del umbral), peso y habitantes.
	var filas := por_region.duplicate()
	filas.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return float(a["habitantes_miles"]) > float(b["habitantes_miles"]))
	for r: Dictionary in filas:
		var voto := float(r["voto"])
		var gana := bool(r["gana_gobierno"])
		var caja := FilasUI.col(2)
		var arriba := HBoxContainer.new()
		var nombre := Tema.etiqueta_corta(_nombre(regiones, String(r["id"])), 11, Tema.TEXTO, false, 600)
		nombre.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		nombre.clip_text = true
		nombre.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		arriba.add_child(nombre)
		arriba.add_child(Tema.etiqueta_corta(Tema.pct(voto), 11, Tema.bien() if gana else FilasUI.ROJO_TEXTO, true))
		caja.add_child(arriba)
		var barra := FilasUI.chip_barra(voto, Tema.color_aprobacion(70.0 if gana else 25.0))
		var marca := ColorRect.new()  # umbral de victoria sobre la barra
		marca.color = Tema.ORO
		marca.size = Vector2(2, 12)
		marca.mouse_filter = Control.MOUSE_FILTER_IGNORE
		barra.add_child(marca)
		barra.resized.connect(func() -> void: marca.position = Vector2(barra.size.x * umbral / 100.0 - 1.0, -2.0))
		caja.add_child(barra)
		caja.add_child(Tema.etiqueta_corta(Idioma.t("pesa %s · %s mil hab.%s") % [Tema.pct_frac(float(r["peso"])), Tema.miles(roundi(float(r["habitantes_miles"]))), (Idioma.t(" · duro ") + Tema.pct(float(r["voto_duro"]))) if r.has("voto_duro") else ""], 10, Tema.TEXTO_SUAVE))
		lista.add_child(caja)


static func _lista_aprobacion(lista: VBoxContainer, regiones: Array, regional: Dictionary) -> void:
	## Respaldo sin desglose del motor: aprobación por región, de mayor a menor.
	var filas: Array = []
	for r in regiones:
		filas.append([_nombre(regiones, String(r["id"])), float(regional.get(r["id"], 0.0))])
	filas.sort_custom(func(a: Array, b: Array) -> bool: return a[1] > b[1])
	for f in filas:
		var fila := HBoxContainer.new()
		fila.add_theme_constant_override("separation", 8)
		var nombre := Tema.etiqueta_corta(String(f[0]), 11, Tema.TEXTO)
		nombre.custom_minimum_size = Vector2(150, 0)
		nombre.clip_text = true
		fila.add_child(nombre)
		var barra := FilasUI.chip_barra(float(f[1]), Tema.color_aprobacion(float(f[1]) + 12.0))
		barra.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		barra.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		fila.add_child(barra)
		fila.add_child(Tema.etiqueta_corta(Tema.pct(float(f[1])), 11, Tema.TEXTO, false, 600))
		lista.add_child(fila)


static func _texto_conteo(ganadas: int, total: int, pct: float) -> String:
	return Idioma.t("Regiones ganadas: %d de %d · %d %% del país") % [ganadas, total, roundi(pct)]


static func _animar_recuento(raiz: Control, mapa: MapaChile, conteo: Label, por_region: Array, ver: Array) -> void:
	## Recuento: el mapa se pinta región por región, de la más poblada a la menos, mientras el contador sube; al final,
	## un sello con el veredicto. Sin movimiento (o en pruebas sin animación), todo aparece ya contado.
	var orden := por_region.duplicate()
	orden.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return float(a["habitantes_miles"]) > float(b["habitantes_miles"]))
	var total_hab := 0.0
	for r in orden:
		total_hab += float(r["habitantes_miles"])
	var final := {"g": 0, "h": 0.0}
	for r in orden:
		if bool(r["gana_gobierno"]):
			final["g"] = int(final["g"]) + 1
			final["h"] = float(final["h"]) + float(r["habitantes_miles"])
	conteo.text = _texto_conteo(int(final["g"]), orden.size(), float(final["h"]) / maxf(1.0, total_hab) * 100.0)
	if not Movimiento.activo() or mapa == null:
		return
	var valores := {}
	for r in orden:
		valores[String(r["id"])] = 45.0  # todavía sin contar: tono neutro
	mapa.actualizar.call_deferred(valores)
	var paso := {"i": 0, "g": 0, "h": 0.0}
	conteo.text = _texto_conteo(0, orden.size(), 0.0)
	var tw := raiz.create_tween()
	tw.tween_interval(0.6)
	for r in orden:
		tw.tween_callback(func() -> void:
			var gana := bool(r["gana_gobierno"])
			valores[String(r["id"])] = 70.0 if gana else 25.0
			mapa.actualizar(valores.duplicate())
			if gana:
				paso["g"] = int(paso["g"]) + 1
				paso["h"] = float(paso["h"]) + float(r["habitantes_miles"])
			conteo.text = _texto_conteo(int(paso["g"]), orden.size(), float(paso["h"]) / maxf(1.0, total_hab) * 100.0)
			Feedback.sonar("toque"))
		tw.tween_interval(0.09)
	var palabra := Idioma.t("TRIUNFO") if String(ver[2]) == Idioma.t("Asumir el gobierno") else (Idioma.t("SEGUNDA VUELTA") if String(ver[2]) == Idioma.t("Ir a la segunda vuelta") else Idioma.t("DERROTA"))
	tw.tween_callback(func() -> void: _sello(raiz, mapa, palabra, ver[1]))


static func _sello(raiz: Control, mapa: Control, texto: String, color: Color) -> void:
	## Sello del veredicto sobre el mapa: cae girado, rebota y se desvanece (no tapa la lista).
	if not is_instance_valid(mapa) or not mapa.is_inside_tree():
		return
	var s := Tema.etiqueta_corta(texto, 20, color, true)
	s.add_theme_stylebox_override("normal", Tema.caja(Color(Tema.OCEANO, 0.85), 8, color, 3))
	(s.get_theme_stylebox("normal") as StyleBoxFlat).content_margin_left = 10.0
	(s.get_theme_stylebox("normal") as StyleBoxFlat).content_margin_right = 10.0
	s.top_level = true
	s.mouse_filter = Control.MOUSE_FILTER_IGNORE
	raiz.add_child(s)
	s.reset_size()
	var centro := mapa.get_global_rect().get_center()
	s.global_position = Vector2((Tema.ANCHO - s.size.x) * 0.5, centro.y - s.size.y * 0.5)  # centrado en la pantalla, a la altura del mapa
	s.pivot_offset = s.size * 0.5
	s.rotation_degrees = -12.0
	s.scale = Vector2.ONE * 2.4
	s.modulate.a = 0.0
	var tw := s.create_tween()
	tw.tween_property(s, "scale", Vector2.ONE, 0.28).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.parallel().tween_property(s, "modulate:a", 1.0, 0.18)
	tw.tween_interval(1.4)
	tw.tween_property(s, "modulate:a", 0.0, 0.5)
	tw.tween_callback(s.queue_free)
	Feedback.vibrar(25)


static func _mapa_ganador(geo: Dictionary, regiones: Array, por_region: Array) -> MapaChile:
	## Chile coloreado por quién gana cada región (verde: tú; rojo: el rival). Solo se mira: no recibe toques.
	var mapa := MapaChile.new()
	mapa.leyenda = false
	mapa.ciudades_visibles = false
	mapa.animar = false
	mapa.estirar_x = 2.2
	mapa.custom_minimum_size = Vector2(96, 0)
	mapa.mouse_filter = Control.MOUSE_FILTER_IGNORE
	mapa.cargar_geo(geo)
	var valores := {}
	for r in por_region:
		valores[String(r["id"])] = 70.0 if bool(r["gana_gobierno"]) else 25.0
	for r in regiones:
		valores.get_or_add(String(r["id"]), 25.0)
	mapa.actualizar(valores)
	mapa.accessibility_name = Idioma.t("Mapa de Chile: quién gana en cada región")  # solo se mira
	return mapa


static func con_poblacion(motor: MotorTurno, res: Dictionary) -> Dictionary:
	## Para vistas previas y capturas: completa un resultado armado a mano con el desglose por región del motor (sin votar).
	var lim: Dictionary = motor.catalogo_leyes["limites_indicadores"]
	var desplaza := float(res["voto_final"]) - motor.estado.ind("aprobacion")
	var r := res.duplicate()
	r.merge(VotoRegional.calcular(motor.regiones, motor.estado.aprobacion_regional, desplaza, float(lim["min"]), float(lim["max"]), float(res["umbral"]), 0.0, 0, 1, int(res.get("ronda", 1)), motor.piso.pisos(), ReglasGuardado.rige(motor.estado, ReglasGuardado.CONTENIDO)))
	return r


static func linea_rival(motor: MotorTurno, ef: float) -> Label:
	## Rival con nombre (r14): su nombre, su fuerza y los puntos de voto que te restó (o sumó) en esta elección.
	var nm := motor.mod.nemesis
	var que := Idioma.t("te restó %s puntos") % Tema.dec(absf(ef)) if ef < 0.0 else Idioma.t("te sumó %s puntos") % Tema.dec(ef)
	var l := Tema.etiqueta(Idioma.t("Tu rival, %s, llegó con fuerza %d de 100: %s de voto.") % [String(nm.ficha()["nombre"]), roundi(nm.fuerza()), que], 12, Tema.mal() if ef < 0.0 else Tema.bien(), false, 600)
	l.name = "LineaRival"
	return l


static func porque(res: Dictionary, piso: float) -> String:
	## Una frase: cuánto sacaste frente a la meta, por cuánto, y en cuántas regiones y qué parte del país ganaste.
	var voto := float(res["voto_final"])
	var umbral := float(res["umbral"])
	var filas: Array = res.get("regiones", [])
	var regiones := ""
	if not filas.is_empty():
		var hab := 0.0
		for r in filas:
			hab += float(r["habitantes_miles"]) if bool(r["gana_gobierno"]) else 0.0
		regiones = Idioma.t(" Ganas en %d de %d regiones, donde vive el %d %% del país.") % [int(res.get("regiones_ganadas", 0)), filas.size(), roundi(hab / maxf(1.0, float(res.get("total_habitantes_miles", 1.0))) * 100.0)]
	if res["electo"]:
		return Idioma.t("Sacaste %s frente a un umbral de %s: %s de ventaja.%s") % [Tema.pct(voto), Tema.pct(umbral), _puntos(voto - umbral), regiones]
	if res["balotaje"]:
		return Idioma.t("Te faltaron %s para el umbral de %s, pero pasaste el piso de %s: hay segunda vuelta.%s") % [_puntos(umbral - voto), Tema.pct(umbral), Tema.pct(piso), regiones]
	if int(res["ronda"]) == 1:  # §R9: un solo relato coherente (antes «necesitabas 38 %» arriba y «umbral 52 %» abajo)
		return Idioma.t("Sacaste %s: para ganar hacía falta %s y para pasar a segunda vuelta, %s. Te faltaron %s para la segunda vuelta.%s") % [Tema.pct(voto), Tema.pct(umbral), Tema.pct(piso), _puntos(piso - voto), regiones]
	return Idioma.t("Sacaste %s y necesitabas más del %s: te faltaron %s.%s") % [Tema.pct(voto), Tema.pct(umbral), _puntos(umbral - voto), regiones]


static func texto_campana(motor: MotorTurno) -> String:
	## §R9: «Tu campaña dejó +3,2 puntos (spots, terreno, debates y apoyos). Rival: …» ("" sin huella ni rival).
	if motor == null or not motor.mod.campana_dec.activo():
		return ""
	var cd := motor.mod.campana_dec
	var total := cd.nacional() + cd.equivalente_nacional()
	var riv := cd.rival()
	var t := "" if absf(total) < 0.05 else Idioma.t("Tu campaña dejó %s para hoy (spots, terreno, debates y apoyos).") % (Idioma.t("%s puntos") % Tema.dec_signo(total))  # sin «+0,0»
	if not riv.is_empty():
		t += (" " if t != "" else "") + Idioma.t("Rival: %s.") % String(riv["nombre"])
	return t


static func _puntos(x: float) -> String:
	var n := maxi(1, roundi(absf(x)))
	return Tema.cuantos(n, "punto", "puntos")
