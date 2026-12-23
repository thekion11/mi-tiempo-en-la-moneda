class_name PantallaIntermedias
extends RefCounted
## Noche electoral de las elecciones regionales y municipales de mitad de mandato (PR-19; pedido del usuario del
## 30-nov-2026: «las eleciones a miedo tiempo en base al servel»; diseño en docs/ELECCIONES_INTERMEDIAS.md §4). Misma
## escenografía que la presidencial: el mapa se pinta de la región más poblada a la menos, los contadores de
## gobernaciones y alcaldías suben y cae un sello. En la segunda votación solo aparecen las regiones que la tuvieron.
## Solo lee el resultado (IntermediasUI.resultado o .simular, con la forma de la API del motor).

const COLOR_VALOR := {"oficialismo": 70.0, "oposicion": 25.0, "otros": 33.0, "segunda_vuelta": 40.0}  # tono del mapa por ganador (la segunda vuelta, ámbar)
const ETIQUETA := {"oficialismo": "Gobernador tuyo", "oposicion": "Gobernador opositor", "otros": "Gobernador independiente", "segunda_vuelta": "Segunda vuelta"}


static func veredicto(res: Dictionary) -> Array:
	## [título, color, palabra del sello]. En la segunda votación, cuántas de las disputadas ganaste.
	if int(res.get("vuelta", 1)) == 2:
		var disputadas := filas(res)
		var tuyas := disputadas.filter(func(r: Dictionary) -> bool: return String(r["segunda"]["ganador"]) == "oficialismo").size()
		var mitad := tuyas * 2 >= disputadas.size()
		return [Idioma.t("Ganas %d de %d segundas vueltas") % [tuyas, disputadas.size()], Tema.bien() if mitad else FilasUI.ROJO_TEXTO, Idioma.t("%d DE %d") % [tuyas, disputadas.size()]]
	match String(res.get("veredicto", "")):
		"ganada":
			return [Idioma.t("Triunfo en regiones"), Tema.bien(), Idioma.t("TRIUNFO")]
		"castigo":
			return [Idioma.t("Castigo en las urnas"), FilasUI.ROJO_TEXTO, Idioma.t("CASTIGO")]
	return [Idioma.t("Resultado dividido"), Tema.ORO, Idioma.t("DIVIDIDO")]


static func _fecha(iso: String) -> String:
	var p := iso.split("-")
	return "%d %s %s" % [int(p[2]), Idioma.t(Barras.MESES[int(p[1]) - 1]), p[0]] if p.size() == 3 else iso


static func filas(res: Dictionary) -> Array:
	## En la segunda votación, solo las regiones que la tuvieron; en la primera, todas.
	var todas: Array = res.get("regiones", [])
	if int(res.get("vuelta", 1)) == 2:
		return todas.filter(func(r: Dictionary) -> bool: return not (r.get("segunda", {}) as Dictionary).is_empty())
	return todas


static func total_gobernaciones(res: Dictionary) -> int:
	return int(res.get("gobernadores_total", (res.get("regiones", []) as Array).size()))  # el motor no lo trae: una por región


static func texto_gobernaciones(n: int, total: int, en_segunda: int) -> String:
	return Idioma.t("Gobernaciones: %d de %d%s") % [n, total, "" if en_segunda <= 0 else Idioma.t(" · %d a segunda vuelta") % en_segunda]


static func texto_alcaldias(n: int, total: int) -> String:
	return Idioma.t("Alcaldías: %s de %s") % [Tema.miles(n), Tema.miles(total)]


static func porque(res: Dictionary) -> String:
	var alc := int(res["alcaldias_oficialismo"])
	var tot := maxi(1, int(res["alcaldias_total"]))
	var base := Idioma.t("Tu coalición gana %d de %d gobernaciones y %s de %s alcaldías (%s).") % [int(res["gobernadores_oficialismo"]), total_gobernaciones(res), Tema.miles(alc), Tema.miles(tot), Tema.pct(float(alc) / float(tot) * 100.0)]
	if int(res.get("vuelta", 1)) == 1 and int(res["gobernadores_en_segunda"]) > 0:
		base += Idioma.t(" En %d %s nadie llegó al 40 %%: hay segunda votación en 4 semanas.") % [int(res["gobernadores_en_segunda"]), Idioma.t("región") if int(res["gobernadores_en_segunda"]) == 1 else Idioma.t("regiones")]
	var ap := float(res.get("aprobacion_nacional", -1.0))
	if ap >= 50.0 and String(res.get("veredicto", "")) != "castigo":  # la buena aprobación empuja a tus candidatos (indicación del usuario)
		return base + Idioma.t(" Tu buena aprobación (%s) empujó a tus candidatos en las regiones.") % Tema.pct(ap)
	return base + Idioma.t(" El voto de cada región sale de tu aprobación allí y de tu piso ideológico.")


const POR := {"ganada": "mitad de mandato ganada", "empate": "resultado dividido", "castigo": "castigo en las urnas",
	"regiones": "el voto en las regiones", "gobernadores": "gobernadores regionales y ejecución de obras"}  # códigos `por` del motor


static func texto_efectos(res: Dictionary) -> String:
	## «Capital +2 · Cohes. +2 (mitad de mandato ganada) · Aprob. +1 (el voto en las regiones)»: cada efecto con su causa.
	var grupos := {}
	var orden: Array[String] = []
	var vuelta := int(res.get("vuelta", 1))
	for ef in res.get("efectos", []):
		if vuelta == 2 and String(ef.get("por", "")) != "gobernadores":
			continue  # en la segunda votación solo cuenta lo que cambian los gobernadores (lo demás ya se vio en la primera)
		var d := float(ef["delta"])
		if absf(d) < 0.05:
			continue
		var por := String(POR.get(String(ef.get("por", "")), ef.get("por", "")))
		if not grupos.has(por):
			grupos[por] = []
			orden.append(por)
		grupos[por].append("%s %s%s" % [String(TableroGabinete.NOMBRES_IND.get(String(ef["ind"]), ef["ind"])), "+" if d >= 0.0 else "−", Tema.dec(absf(d), 0) if absf(d - roundf(d)) < 0.05 else Tema.dec(absf(d))])
	var partes: Array[String] = []
	for por in orden:
		partes.append("%s (%s)" % [" · ".join(grupos[por]), por] if por != "" else " · ".join(grupos[por]))
	return " · ".join(partes)


static func _n_regiones(n: int) -> String:
	return "%d %s" % [n, Idioma.t("región") if n == 1 else Idioma.t("regiones")]


static func texto_obras(res: Dictionary, puntos: float) -> String:
	## V3: qué cambia en las obras de cada región según su gobernador (vacío mientras ninguna región lo tenga definido).
	var propios := 0
	var ajenos := 0
	for fila in res.get("regiones", []):
		propios += 1 if fila.get("gobernador", "") == "oficialismo" else 0
		ajenos += 1 if fila.get("gobernador", "") == "oposicion" else 0
	if propios + ajenos == 0 or puntos <= 0.0:
		return ""
	var p := Tema.dec(puntos, 0) if is_equal_approx(puntos, roundf(puntos)) else Tema.dec(puntos)
	return Idioma.t("Obras por región: Riesgo de ejecución −%s en %s con gobernador tuyo y +%s en %s con gobernador opositor.") % [p, _n_regiones(propios), p, _n_regiones(ajenos)]


static func crear(motor: MotorTurno, regiones: Array, res: Dictionary, al_continuar: Callable, geo: Dictionary = {}) -> Control:
	var vuelta := int(res.get("vuelta", 1))
	var ver := veredicto(res)
	var raiz := FilasUI.capa_opaca()
	var m := MarginContainer.new()
	m.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	m.add_theme_constant_override("margin_left", roundi(Disposicion.lado(24.0, 1200.0)))
	m.add_theme_constant_override("margin_right", roundi(Disposicion.lado(24.0, 1200.0)))
	m.add_theme_constant_override("margin_top", roundi(maxf(36.0, Tema.margen_superior())))
	m.add_theme_constant_override("margin_bottom", 113)  # deja libre el botón principal del pie
	raiz.add_child(m)
	var v := FilasUI.col(8)
	m.add_child(v)
	var cab := Idioma.t("ELECCIONES REGIONALES Y MUNICIPALES") if vuelta == 1 else Idioma.t("SEGUNDA VOTACIÓN DE GOBERNADORES")
	v.add_child(Tema.etiqueta("%s · %s" % [cab, _fecha(String(res.get("fecha_iso", ""))).to_upper()], 10, Tema.ORO, true))
	v.add_child(Tema.etiqueta(String(ver[0]), 26, ver[1], true))
	var lbl_porque := Tema.etiqueta(porque(res), 13, Tema.TEXTO, false, 600)
	v.add_child(lbl_porque)
	var cuerpo := FilasUI.col(8)  # con letra ×1,5 en 360×640 lo que sigue al veredicto se desplaza
	var tarjeta := FilasUI.col(4)
	var gob := Tema.etiqueta("", 18, Tema.TEXTO, true)
	var alc := Tema.etiqueta("", 18, Tema.TEXTO, true)
	tarjeta.add_child(gob)
	tarjeta.add_child(alc)
	var ef := texto_efectos(res)
	var lbl_ef := Tema.etiqueta(ef, 12, ver[1], false, 600)
	lbl_ef.visible = ef != ""
	tarjeta.add_child(lbl_ef)
	var obras := texto_obras(res, float(motor.catalogo_leyes["intermedias"]["riesgo_regional_gobernador"]))
	if obras != "":
		var lbl_obras := Tema.etiqueta(obras, 11, Tema.TEXTO_SUAVE)
		lbl_obras.name = "ObrasPorRegion"
		tarjeta.add_child(lbl_obras)
	tarjeta.add_child(Plegable.con_fuente("Fechas y reglas de Servel: gobernador con 40 % o segunda vuelta (art. 111 CPR).", 11))  # R2: cita en «Fuente»
	tarjeta.add_child(FilasUI.nota("Votos ilustrativos: salen de tu partida"))
	var panel_cifras := FilasUI.tarjeta(tarjeta)
	var horizontal := Disposicion.activa()  # escritorio: las cifras a la izquierda; el mapa y la lista de regiones a la derecha, sin desplazamiento doble
	var der: VBoxContainer = FilasUI.col(8) if horizontal else null  # solo en escritorio: en el teléfono quedaba huérfana (prueba de aguante)
	cuerpo.add_child(panel_cifras)
	var lista := FilasUI.col(5)
	var visibles := filas(res)
	(der if horizontal else cuerpo).add_child(FilasUI.titulo(Idioma.t("Por región, de la más poblada a la menos poblada") if vuelta == 1 else Idioma.t("Regiones con segunda votación")))
	var poblacion := {}
	for r in regiones:
		poblacion[String(r["id"])] = float(r.get("poblacion_miles", 0.0))
	var orden := visibles.duplicate()
	orden.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return float(poblacion.get(a["id"], 0.0)) > float(poblacion.get(b["id"], 0.0)))
	for r: Dictionary in orden:
		lista.add_child(_fila(regiones, r, vuelta))
	var fila := HBoxContainer.new()
	fila.add_theme_constant_override("separation", 10)
	fila.custom_minimum_size.y = 300.0 if horizontal else maxf(300.0, Tema.alto_util() - 480.0)
	fila.size_flags_vertical = Control.SIZE_EXPAND_FILL if horizontal else Control.SIZE_FILL
	var mapa: MapaChile = null
	if not geo.is_empty():
		mapa = _mapa(geo, regiones, res)
		fila.add_child(mapa)
	fila.add_child(FilasUI.scroll(lista))
	if horizontal:
		der.add_child(fila)
		der.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		der.size_flags_vertical = Control.SIZE_EXPAND_FILL
		panel_cifras.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
		var dos := HBoxContainer.new()
		dos.add_theme_constant_override("separation", 16)
		dos.size_flags_vertical = Control.SIZE_EXPAND_FILL
		cuerpo.custom_minimum_size.x = 440.0
		cuerpo.size_flags_horizontal = Control.SIZE_FILL
		dos.add_child(FilasUI.scroll(cuerpo))
		der.size_flags_stretch_ratio = 1.4
		dos.add_child(der)
		v.add_child(dos)
	else:
		cuerpo.add_child(fila)
		v.add_child(FilasUI.scroll(cuerpo))
	_recuento(raiz, mapa, gob, alc, orden, res, ver, [lbl_porque, lbl_ef], panel_cifras)
	Movimiento.escalonar(v, 0.05, 0.05)
	Movimiento.escalonar(lista, 0.45, 0.035, 18)
	var b := FilasUI.boton_pie(Idioma.t("Seguir gobernando"), 1200.0)
	b.pressed.connect(func() -> void:
		raiz.queue_free()
		al_continuar.call())
	raiz.add_child(b)
	raiz.set_meta("atras", "Toca el botón de abajo para seguir.")  # Atrás no salta la noche electoral
	return Tapa.cubrir(raiz, false)  # opaca a pantalla completa: lo de abajo (el día y el fondo de Main) no se dibuja


static func _ganador(r: Dictionary, vuelta: int) -> String:
	var s: Dictionary = r.get("segunda", {})
	return String(s["ganador"]) if vuelta == 2 and not s.is_empty() else String(r["gobernador"])


static func _fila(regiones: Array, r: Dictionary, vuelta: int) -> Control:
	## Nombre, voto del oficialismo (con la marca del 40 %), quién gobierna la región y alcaldías.
	var s: Dictionary = r.get("segunda", {})
	var voto := float(s["oficialismo"]) if vuelta == 2 and not s.is_empty() else float(r["voto_oficialismo"])
	var g := _ganador(r, vuelta)
	var caja := FilasUI.col(2)
	var arriba := HBoxContainer.new()
	var nombre := Tema.etiqueta_corta(PantallaEleccion._nombre(regiones, String(r["id"])), 11, Tema.TEXTO, false, 600)
	nombre.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	nombre.clip_text = true
	nombre.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	arriba.add_child(nombre)
	arriba.add_child(Tema.etiqueta_corta(Tema.pct(voto), 11, Tema.bien() if g == "oficialismo" else (Tema.ORO if g == "segunda_vuelta" else FilasUI.ROJO_TEXTO), true))
	caja.add_child(arriba)
	var barra := FilasUI.chip_barra(voto, Tema.ORO if g == "segunda_vuelta" else Tema.color_aprobacion(COLOR_VALOR.get(g, 35.0)))
	var marca := ColorRect.new()  # 40 % (primera vuelta) o 50 % (segunda): lo que hace falta para ganar la gobernación
	marca.color = Tema.ORO
	marca.size = Vector2(2, 12)
	marca.mouse_filter = Control.MOUSE_FILTER_IGNORE
	barra.add_child(marca)
	var meta := 50.0 if vuelta == 2 else 40.0
	barra.resized.connect(func() -> void: marca.position = Vector2(barra.size.x * meta / 100.0 - 1.0, -2.0))
	caja.add_child(barra)
	var alc := "" if vuelta == 2 else Idioma.t(" · %d de %d alcaldías") % [int(r["alcaldias_oficialismo"]), int(r["alcaldias_total"])]
	caja.add_child(Tema.etiqueta_corta("%s%s" % [Idioma.t(String(ETIQUETA.get(g, g))), alc], 10, Tema.TEXTO_SUAVE))
	return caja


static func _mapa(geo: Dictionary, regiones: Array, res: Dictionary) -> MapaChile:
	var mapa := PantallaEleccion._mapa_ganador(geo, regiones, [])
	if int(res.get("vuelta", 1)) == 2:  # en la segunda votación solo resaltan las regiones en disputa
		var en_juego := filas(res).map(func(r: Dictionary) -> String: return String(r["id"]))
		for r in regiones:
			if not en_juego.has(String(r["id"])):
				mapa.atenuadas[String(r["id"])] = true
	mapa.actualizar(valores_finales(regiones, res))
	return mapa


static func valores_finales(regiones: Array, res: Dictionary) -> Dictionary:
	## Tono de cada región en el mapa al terminar el recuento (las que no votan en la segunda quedan en su color previo).
	var vuelta := int(res.get("vuelta", 1))
	var valores := {}
	for r in regiones:
		valores[String(r["id"])] = 45.0
	for r: Dictionary in res.get("regiones", []):
		valores[String(r["id"])] = float(COLOR_VALOR.get(_ganador(r, vuelta), 35.0))
	return valores


static func _recuento(raiz: Control, mapa: MapaChile, gob: Label, alc: Label, orden: Array, res: Dictionary, ver: Array, textos: Array = [], ancla: Control = null) -> void:
	## Sin movimiento (o sin mapa) todo aparece ya contado; con movimiento, región por región y al final el sello.
	var vuelta := int(res.get("vuelta", 1))
	var tot_g := total_gobernaciones(res)
	var en_seg := int(res["gobernadores_en_segunda"]) if vuelta == 1 else 0
	gob.text = texto_gobernaciones(int(res["gobernadores_oficialismo"]), tot_g, en_seg)
	alc.text = texto_alcaldias(int(res["alcaldias_oficialismo"]), int(res["alcaldias_total"]))
	if vuelta == 2:
		alc.text = "Alcaldías: ya definidas en la primera vuelta"
	if not Movimiento.activo() or mapa == null:
		return
	var finales: Array = textos.map(func(l: Label) -> String: return l.text)  # el porqué y los efectos esperan al final del recuento:
	var visibles: Array = textos.map(func(l: Label) -> bool: return l.visible)
	for l: Label in textos:  # mientras los contadores suben, ninguna cifra escrita los contradice
		l.text = Idioma.t("Contando los votos, región por región…") if l == textos[0] else ""
		l.visible = l == textos[0]
	var valores := valores_finales([], res) if vuelta == 2 else {}
	if vuelta == 1:
		for r: Dictionary in orden:
			valores[String(r["id"])] = 45.0  # todavía sin contar: tono neutro
	else:
		for r: Dictionary in orden:
			valores[String(r["id"])] = 50.0
	mapa.actualizar.call_deferred(valores.duplicate())
	var base_g := int(res["gobernadores_oficialismo"]) - orden.filter(func(r: Dictionary) -> bool: return _ganador(r, vuelta) == "oficialismo").size()
	var paso := {"g": base_g, "s": 0, "a": 0}
	gob.text = texto_gobernaciones(base_g, tot_g, 0)
	if vuelta == 1:
		alc.text = texto_alcaldias(0, int(res["alcaldias_total"]))
	var tw := raiz.create_tween()
	tw.tween_interval(0.6)
	for r: Dictionary in orden:
		tw.tween_callback(func() -> void:
			var g := _ganador(r, vuelta)
			valores[String(r["id"])] = float(COLOR_VALOR.get(g, 35.0))
			mapa.actualizar(valores.duplicate())
			paso["g"] = int(paso["g"]) + (1 if g == "oficialismo" else 0)
			paso["s"] = int(paso["s"]) + (1 if g == "segunda_vuelta" else 0)
			paso["a"] = int(paso["a"]) + (int(r["alcaldias_oficialismo"]) if vuelta == 1 else 0)
			gob.text = texto_gobernaciones(int(paso["g"]), tot_g, int(paso["s"]))
			if vuelta == 1:
				alc.text = texto_alcaldias(int(paso["a"]), int(res["alcaldias_total"]))
			Feedback.sonar("toque"))
		tw.tween_interval(0.09)
	tw.tween_callback(func() -> void:
		for k in range(textos.size()):
			if is_instance_valid(textos[k]):
				(textos[k] as Label).text = String(finales[k])
				(textos[k] as Label).visible = bool(visibles[k]))
	tw.tween_interval(0.08)  # el porqué ocupa más líneas: el sello se ubica cuando la caja ya bajó a su lugar
	tw.tween_callback(func() -> void: _sello(raiz, ancla if ancla != null else mapa, String(ver[2]), ver[1]))


static func _sello(raiz: Control, ancla: Control, texto: String, color: Color) -> void:
	## Sello del veredicto en la esquina superior derecha de la caja de cifras (revisión del usuario: sobre el mapa
	## tapaba los nombres de las regiones). Cae girado, rebota y se desvanece.
	if not is_instance_valid(ancla) or not ancla.is_inside_tree():
		return
	var s := Tema.etiqueta_corta(texto, 16, color, true)
	s.add_theme_stylebox_override("normal", Tema.caja(Color(Tema.OCEANO, 0.9), 8, color, 3))
	(s.get_theme_stylebox("normal") as StyleBoxFlat).content_margin_left = 8.0
	(s.get_theme_stylebox("normal") as StyleBoxFlat).content_margin_right = 8.0
	s.top_level = true
	s.mouse_filter = Control.MOUSE_FILTER_IGNORE
	raiz.add_child(s)
	s.reset_size()
	var r := ancla.get_global_rect()
	s.global_position = Vector2(r.end.x - s.size.x - 10.0, r.position.y + 8.0)  # dentro de la caja, a la derecha de «Gobernaciones»
	s.pivot_offset = s.size * 0.5
	s.rotation_degrees = -8.0
	s.scale = Vector2.ONE * 2.2
	s.modulate.a = 0.0
	var tw := s.create_tween()
	tw.tween_property(s, "scale", Vector2.ONE, 0.28).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.parallel().tween_property(s, "modulate:a", 1.0, 0.18)
	tw.tween_interval(1.6)
	tw.tween_property(s, "modulate:a", 0.0, 0.5)
	tw.tween_callback(s.queue_free)
	Feedback.vibrar(25)
