class_name TarjetaLegado
extends RefCounted
## §R15 (dueño, 23-dic-2026: «legado debe ser mas importante» y la idea «El Chile que dejaste»). Dos vistas del legado:
## - fin(motor): en la pantalla final, «El Chile que dejaste»: el tramo del gobierno, un mapa de Chile con la aprobación final de cada
##   región y tus obras terminadas, las cifras del acta (obras, deuda, leyes, reformas, aliados y enemigos), lo que hereda tu próximo
##   gobierno y la elección del sello del legado (LegadoGobierno.elegir_sello).
## - gobierno(motor): en la hoja de gestión, el legado en curso (en qué tramo cerrarías hoy y cuánto falta para el siguiente) y lo que
##   heredaste de tu gobierno anterior.
## Solo lee el motor y llama a LegadoGobierno; las cifras salen de ActaLegado y data/leyes.json.

const COLOR_TRAMO := {"recordado": Tema.ORO, "correcto": Tema.CELESTE, "sin_huella": Tema.TEXTO_SUAVE, "caido": Tema.BAJA_TEXTO}
static var _geo: Dictionary = {}


static func fin(motor: MotorTurno) -> Control:
	var caja := FilasUI.col(10)
	caja.set_meta("legado", true)
	_llenar_fin(caja, motor)
	return caja


static func _llenar_fin(caja: VBoxContainer, motor: MotorTurno) -> void:
	for h in caja.get_children():
		h.queue_free()
	var e := motor.estado
	var acta := ActaLegado.armar(motor) if e.etapa in ["fin_mandato", "crisis"] else ActaLegado.ultima(e)
	if acta.is_empty():
		return
	var col := FilasUI.col(8)
	col.add_child(_cabecera("El Chile que dejaste", String(acta["tramo"]), motor))
	var fila := HBoxContainer.new()
	fila.add_theme_constant_override("separation", 12)
	fila.add_child(_mapa(acta))
	var datos := FilasUI.col(6)
	datos.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	for linea in lineas_acta(acta, motor):
		datos.add_child(Tema.etiqueta(linea, 12, Tema.TEXTO))
	fila.add_child(datos)
	col.add_child(fila)
	var hereda := herencia(motor, String(acta["tramo"]), acta)
	if not hereda.is_empty():
		col.add_child(Tema.etiqueta(Idioma.t("Tu próximo gobierno hereda").to_upper(), 11, Tema.ORO, true))
		for h in hereda:
			col.add_child(Tema.etiqueta("· " + h, 11, Tema.TEXTO_SUAVE))
	for linea in PantallaFin.lineas_legado(motor):
		col.add_child(Tema.etiqueta(linea, 12, Tema.ORO))
	var bi := Tema.boton_secundario(Idioma.t("Leer el informe del legado"), Tema.ORO, 48.0)  # dueño, 24-dic-2026: índices, visión y herencias
	bi.name = "InformeLegado"
	bi.pressed.connect(func() -> void:
		var raiz: Node = caja
		while raiz.get_parent() != null and not (raiz is PantallaFin):
			raiz = raiz.get_parent()
		raiz.add_child(InformeLegado.crear(motor, acta, Callable())))
	col.add_child(bi)
	if LegadoGobierno.ciclo_para_sello(motor) >= 0:
		_sellos(col, caja, motor)
	caja.add_child(FilasUI.tarjeta(col, Tema.PANEL, Color(COLOR_TRAMO.get(String(acta["tramo"]), Tema.ORO)).darkened(0.3)))


static func lineas_acta(acta: Dictionary, motor: MotorTurno = null) -> Array[String]:
	## Las cifras del acta en frases cortas: obras, deuda, leyes y reformas, aliados y enemigos.
	var res: Array[String] = []
	res.append(Idioma.t("%s terminadas · %s en curso") % [Tema.cuantos((acta["obras"] as Array).size(), Idioma.t("obra"), Idioma.t("obras")), str((acta["obras_en_curso"] as Array).size())])
	if float(acta["deuda_fin"]) >= 0.0:
		res.append(Idioma.t("Deuda: la tomaste en %s %% del PIB y la dejas en %s %%") % [Tema.dec(float(acta["deuda_inicio"])) if float(acta["deuda_inicio"]) >= 0.0 else "—", Tema.dec(float(acta["deuda_fin"]))])
	res.append(Idioma.t("%s aprobadas · %s vigentes") % [Tema.cuantos((acta["leyes"] as Array).size(), Idioma.t("ley"), Idioma.t("leyes")), Tema.cuantos((acta["reformas"] as Array).size(), Idioma.t("reforma"), Idioma.t("reformas"))])
	var actores := motor == null or not FinEpoca.antigua(motor)  # antes de 1990 los actores son los de hoy, como «Tu relación con los actores»
	if actores and not (acta["aliados"] as Array).is_empty():
		res.append(Idioma.t("Aliados: %s") % ", ".join(_nombres(acta["aliados"])))
	if actores and not (acta["enemigos"] as Array).is_empty():
		res.append(Idioma.t("Enemigos: %s") % ", ".join(_nombres(acta["enemigos"])))
	if acta.has("ruta"):  # §HR: el camino que elegiste y hasta dónde llegaste
		res.append(_linea_ruta(acta["ruta"], motor))
	return res


static func herencia(motor: MotorTurno, tramo: String, acta: Dictionary) -> Array[String]:
	## Lo que tu próximo gobierno hereda de este legado, en palabras (las cifras de legado_gobierno).
	var cfg: Dictionary = motor.catalogo_leyes.get("legado_gobierno", {})
	var res: Array[String] = []
	if cfg.is_empty() or tramo == "":
		return res
	var ancla := float(cfg["ancla_por_tramo"].get(tramo, 0.0))
	if not is_zero_approx(ancla):
		res.append(Idioma.t("Tu aprobación tiende a %s%s puntos más cada semana de gobierno.") % ["+" if ancla > 0.0 else "−", Tema.dec(absf(ancla))])
	if not ActaLegado.obras_por_region(acta).is_empty():
		res.append(Idioma.t("Las regiones donde terminaste obras te recuerdan: parten con más aprobación."))
	if not FinEpoca.antigua(motor) and (not (acta["aliados"] as Array).is_empty() or not (acta["enemigos"] as Array).is_empty()):  # antes de 1990 no se nombran los actores de hoy
		res.append(Idioma.t("Tus aliados te ayudan y tus enemigos te estorban las primeras %s.") % Tema.cuantos(int(cfg["memoria_actores"]["semanas"]), "semana", "semanas"))
	if bool((acta.get("ruta", {}) as Dictionary).get("completo", false)):
		res.append(Idioma.t("La huella de «%s» sigue en tus próximos gobiernos.") % TextosRuta.nombre_camino(motor, String(acta["ruta"]["camino"])))
	return res


static func _cabecera(titulo: String, tramo: String, motor: MotorTurno) -> Control:
	var fila := HBoxContainer.new()
	fila.add_theme_constant_override("separation", 8)
	var t := FilasUI.titulo(titulo)
	t.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	fila.add_child(t)
	if tramo != "":
		var color: Color = COLOR_TRAMO.get(tramo, Tema.ORO)
		var chip := PanelContainer.new()
		var st := Tema.caja(color.darkened(0.55), 12, color, 2)
		st.content_margin_top = 4
		st.content_margin_bottom = 4
		chip.add_theme_stylebox_override("panel", st)
		chip.add_child(Tema.etiqueta_corta(Idioma.t(nombre_tramo(tramo, motor)), 12, color, true))
		chip.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		fila.add_child(chip)
	return fila


static func nombre_tramo(tramo: String, motor: MotorTurno) -> String:
	var lc: Dictionary = motor.catalogo_leyes["legado_carrera"]
	if tramo == "caido":
		return String(lc["caido"]["nombre"])
	for t in lc["tramos"]:
		if String(t["id"]) == tramo:
			return String(t["nombre"])
	return tramo


static func _mapa(acta: Dictionary) -> Control:
	## Chile con la aprobación final de cada región y un marcador por región con obras terminadas. Solo se mira.
	if _geo.is_empty():
		_geo = Datos.leer_json("res://data/geo/regiones_mapa.json")
	var mapa := MapaChile.new()
	mapa.leyenda = false
	mapa.ciudades_visibles = false
	mapa.animar = false
	mapa.estirar_x = 2.2
	mapa.custom_minimum_size = Vector2(110, 260)
	mapa.mouse_filter = Control.MOUSE_FILTER_IGNORE
	mapa.cargar_geo(_geo)
	mapa.actualizar((acta["regiones"] as Dictionary).duplicate(), ActaLegado.obras_por_region(acta))
	mapa.accessibility_name = Idioma.t("Mapa del Chile que dejaste: aprobación final de cada región y tus obras terminadas")
	return mapa


static func _sellos(col: VBoxContainer, caja: VBoxContainer, motor: MotorTurno) -> void:
	## Los sellos del legado: el elegido con borde dorado; tocar otro lo cambia.
	var cfg: Dictionary = motor.catalogo_leyes["legado_gobierno"]["sellos"]
	var ciclo := LegadoGobierno.ciclo_para_sello(motor)
	var actual := LegadoGobierno.sello_de(motor.estado, ciclo, motor.catalogo_leyes)
	col.add_child(Tema.etiqueta(Idioma.t("Elige el sello de tu legado").to_upper(), 11, Tema.ORO, true))
	col.add_child(Tema.etiqueta(Idioma.t("Vale todo tu próximo gobierno, y más cuanto mejor fue este."), 11, Tema.TEXTO_SUAVE))
	for id in cfg["orden"]:
		var s: Dictionary = cfg["lista"][id]
		var elegido := String(id) == actual
		var b := FilasUI.fila_boton([[Idioma.t(String(s["nombre"])), 13, Tema.ORO if elegido else Tema.TEXTO, true], [Idioma.t("Elegido") if elegido else Idioma.t("Tocar para elegir"), 10, Tema.TEXTO_SUAVE]], FilasUI.HONDO, 52.0)
		if elegido:
			for k in ["normal", "hover", "focus", "pressed"]:
				b.add_theme_stylebox_override(k, Tema.caja(FilasUI.HONDO, 14, Tema.ORO, 2))
		b.set_meta("sello", String(id))
		var sid := String(id)
		b.pressed.connect(func() -> void:
			if bool(LegadoGobierno.elegir_sello(motor, sid)["ok"]):
				Feedback.sonar("decision")
				_llenar_fin(caja, motor))
		col.add_child(b)
		col.add_child(Tema.etiqueta(Idioma.t(String(s["texto"])), 10, Tema.TEXTO_SUAVE))


static func gobierno(motor: MotorTurno) -> Control:
	## El legado en curso: en qué tramo cerrarías hoy, cuánto falta para el siguiente y lo que heredaste.
	var e := motor.estado
	var lc: Dictionary = motor.catalogo_leyes["legado_carrera"]
	var puntaje := motor.calcular_puntaje()
	var t := LegadoCarrera.tramo({"resultado": "fin_mandato", "puntaje": puntaje}, lc)
	var col := FilasUI.col(6)
	col.set_meta("legado_en_curso", true)
	col.add_child(_cabecera("Tu legado en curso", String(t.get("id", "")), motor))
	var siguiente: Dictionary = {}
	for x in lc["tramos"]:  # de mayor a menor: el último que supera al actual es el siguiente
		if int(x["min_puntaje"]) > puntaje:
			siguiente = x
	col.add_child(Tema.etiqueta(Idioma.t("Si tu gobierno terminara hoy: %s puntos.") % Tema.miles(puntaje), 12, Tema.TEXTO))
	if not siguiente.is_empty():
		var desde := 0
		for x in lc["tramos"]:
			if int(x["min_puntaje"]) <= puntaje:
				desde = int(x["min_puntaje"])
				break
		col.add_child(FilasUI.chip_barra(100.0 * float(puntaje - desde) / maxf(1.0, float(int(siguiente["min_puntaje"]) - desde)), COLOR_TRAMO.get(String(siguiente["id"]), Tema.ORO)))
		col.add_child(Tema.etiqueta(Idioma.t("Faltan %s puntos para «%s».") % [Tema.miles(int(siguiente["min_puntaje"]) - puntaje), Idioma.t(String(siguiente["nombre"]))], 11, Tema.TEXTO_SUAVE))
	var act: Dictionary = e.extra.get("legado_activo", {})
	if not act.is_empty():
		var linea := Idioma.t("Heredaste un «%s».") % Idioma.t(nombre_tramo(String(act["tramo"]), motor))
		if String(act["sello"]) != "":
			linea += " " + Idioma.t("Tu sello: %s.") % Idioma.t(String(motor.catalogo_leyes["legado_gobierno"]["sellos"]["lista"][String(act["sello"])]["nombre"]))
		col.add_child(Tema.etiqueta(linea, 11, Tema.TEXTO_SUAVE))
	return FilasUI.tarjeta(col, Tema.PANEL)


static func _linea_ruta(r: Dictionary, motor: MotorTurno) -> String:
	var nombre := TextosRuta.nombre_camino(motor, String(r["camino"])) if motor != null else String(r["camino"])
	if bool(r["completo"]):
		return Idioma.t("Hoja de ruta: «%s», completa") % nombre
	return Idioma.t("Hoja de ruta: «%s», %s") % [nombre, Tema.cuantos(int(r["pasos"]), Idioma.t("paso"), Idioma.t("pasos"))]


static func _nombres(lista: Array) -> PackedStringArray:
	var res := PackedStringArray()
	for a in lista:
		res.append(Idioma.t(String(a["nombre"])))
	return res
