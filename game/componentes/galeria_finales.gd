class_name GaleriaFinales
extends Control
## Galería «Finales y logros» del menú (mejora 3 del estudio de mercado): los finales con nombre (Desenlaces: leyes.json › desenlaces;
## sin él, › finales), los logros del gobierno (› logros) y los logros para rejugar (LogrosCarrera, 14-dic-2026), con los ya alcanzados
## en alguna partida (Coleccion) a la vista, y aparte los logros de escenario (LogrosEscenario, §FD). Un final no alcanzado muestra «???» y su pista; un logro secreto, «Logro secreto»; los
## logros que piden una cifra muestran tu mejor marca.

var leyes: Dictionary = {}
var vida: Array = []  # §R15c: catálogo de logros de la vida del modo carrera (data/carrera_vida.json › logros)


static func crear(p_leyes: Dictionary, p_vida: Array = []) -> GaleriaFinales:
	var g := GaleriaFinales.new()
	g.name = "GaleriaFinales"
	g.leyes = p_leyes
	g.vida = p_vida
	g.set_meta("atras", g.queue_free)  # botón Atrás de Android
	return g


static func filas(p_leyes: Dictionary, col: Dictionary) -> Dictionary:
	## {finales: [{id, titulo, texto, logrado}], logros: [...], carrera: [...], n_finales, n_logros, n_carrera}: un final no alcanzado va
	## como «???» con su pista; los logros para rejugar traen secreto, progreso y meta (LogrosCarrera.filas).
	var res := {"finales": [], "logros": [], "carrera": [], "n_finales": 0, "n_logros": 0, "n_carrera": 0}
	var vistos: Dictionary = {}
	var nuevos := Desenlaces.activo(p_leyes)
	var lista: Array = Desenlaces.catalogo(p_leyes) if nuevos else p_leyes.get("finales", {}).get("lista", [])
	for f in lista:
		if vistos.has(f["id"]):
			continue
		vistos[f["id"]] = true
		var ok: bool = (col["finales"] as Dictionary).has(String(f["id"]))
		res["n_finales"] += 1 if ok else 0
		var texto := String(f["pista"]) if nuevos else (Idioma.t(String(f["texto"])) if ok else Idioma.t("Final por descubrir."))
		res["finales"].append({"id": f["id"], "titulo": f["titulo"] if ok else "???", "texto": texto, "logrado": ok})
	var pr: Dictionary = col.get("progreso", {})
	res["carrera"] = LogrosCarrera.filas(p_leyes, col["logros"], pr.get("mejores", {}))
	for l in res["carrera"]:
		res["n_carrera"] += 1 if bool(l["logrado"]) else 0
	for l in p_leyes.get("logros", {}).get("catalogo", []):
		var ok: bool = (col["logros"] as Dictionary).has(String(l["id"]))
		res["n_logros"] += 1 if ok else 0
		res["logros"].append({"id": l["id"], "titulo": l["nombre"], "texto": l["texto"], "logrado": ok})
	for k in ["finales", "logros", "carrera"]:  # lo alcanzado primero, en el orden del catálogo
		var a: Array = (res[k] as Array).filter(func(x: Dictionary) -> bool: return x["logrado"])
		res[k] = a + (res[k] as Array).filter(func(x: Dictionary) -> bool: return not x["logrado"])
	return res


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	var velo := ColorRect.new()
	velo.color = Color(0.02, 0.07, 0.12, 0.86)
	velo.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(velo)
	var d := filas(leyes, Coleccion.cargar())
	var col := FilasUI.col(8)
	col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	col.add_child(Tema.etiqueta("TU COLECCIÓN", 10, Tema.ORO, true))
	col.add_child(Tema.etiqueta("Finales y logros", FilasUI.TAM_TITULO_PANTALLA, Tema.TEXTO, true))
	col.add_child(Tema.etiqueta("Se guardan entre partidas. Las partidas con trucos no suman.", 11, Tema.TEXTO_SUAVE))
	var premios := FilasUI.col(0)
	_premios(premios)
	col.add_child(premios)
	col.add_child(FilasUI.titulo(tr("Finales: %d de %d") % [d["n_finales"], d["finales"].size()]))
	for f in d["finales"]:
		col.add_child(_ficha(f))
	col.add_child(FilasUI.titulo(tr("Logros del gobierno: %d de %d") % [d["n_logros"], d["logros"].size()]))
	for l in d["logros"]:
		col.add_child(_ficha(l))
	if not (d["carrera"] as Array).is_empty():
		col.add_child(FilasUI.titulo(tr("Logros para rejugar: %d de %d") % [d["n_carrera"], d["carrera"].size()]))
		for l in d["carrera"]:
			col.add_child(_ficha({"id": l["id"], "titulo": l["nombre"], "texto": l["texto"], "logrado": l["logrado"], "progreso": l["progreso"], "meta": l["meta"]}))
	if not vida.is_empty():  # §R15c: logros del modo carrera (los secretos no logrados se ven como «Logro secreto»)
		var logrados: Dictionary = Coleccion.cargar()["logros"]
		var fichas: Array = vida.map(func(l: Dictionary) -> Dictionary:
			var ok := logrados.has(String(l["id"]))
			var oculto := bool(l.get("secreto", false)) and not ok
			return {"id": l["id"], "titulo": "Logro secreto" if oculto else l["nombre"], "texto": "Se descubre al lograrlo." if oculto else l["texto"], "logrado": ok})
		col.add_child(FilasUI.titulo(tr("Logros de tu vida (modo carrera): %d de %d") % [fichas.filter(func(f: Dictionary) -> bool: return f["logrado"]).size(), fichas.size()]))
		for f in fichas.filter(func(f: Dictionary) -> bool: return f["logrado"]) + fichas.filter(func(f: Dictionary) -> bool: return not f["logrado"]):
			col.add_child(_ficha(f))
	var esc := LogrosEscenario.filas()  # §FD: los logros de escenario van aparte (las partidas con escenario no suman a lo de arriba)
	if not esc.is_empty():
		col.add_child(FilasUI.titulo(tr("Logros de escenario: %d de %d") % [esc.filter(func(x: Dictionary) -> bool: return x["logrado"]).size(), esc.size()]))
		for l in esc:
			col.add_child(_ficha(l))
	var sc := ScrollContainer.new()
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	sc.size_flags_vertical = Control.SIZE_EXPAND_FILL
	sc.add_child(col)
	var v := FilasUI.col(8)
	v.add_child(sc)
	var botones := HBoxContainer.new()  # «Estadísticas»: el contador anónimo de partidas, finales y logros (PanelEstadisticas)
	botones.add_theme_constant_override("separation", 8)
	var est := Tema.boton_secundario("Estadísticas", Tema.ORO, 48.0)
	est.name = "Estadisticas"
	est.pressed.connect(func() -> void: add_child(PanelEstadisticas.crear(leyes)))
	var cerrar := Tema.boton("Cerrar", Tema.ROJO, Tema.TEXTO, 14, 48)
	cerrar.name = "Cerrar"
	cerrar.pressed.connect(queue_free)
	for b in [est, cerrar]:
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.custom_minimum_size.x = 0.0
		botones.add_child(b)
	v.add_child(botones)
	var tarjeta := FilasUI.tarjeta(v)
	tarjeta.set_anchors_preset(Control.PRESET_FULL_RECT)
	tarjeta.offset_left = Disposicion.lado(12.0, 900.0)
	tarjeta.offset_right = -Disposicion.lado(12.0, 900.0)
	tarjeta.offset_top = Tema.margen_superior(24.0)
	tarjeta.offset_bottom = -maxf(12.0, Tema.margen_inferior(12.0))
	add_child(tarjeta)


func _premios(caja: Control) -> void:
	## Los premios visuales; al usar o quitar uno se rehacen en su lugar.
	for h in caja.get_children():
		h.queue_free()
	caja.add_child(PremiosVisuales.seccion(func() -> void: _premios(caja)))


func _ficha(f: Dictionary) -> Control:
	var v := FilasUI.col(2)
	v.name = "Ficha_" + String(f["id"])
	var ok := bool(f["logrado"])
	v.add_child(Tema.etiqueta(Idioma.t(String(f["titulo"])), 14, Tema.ORO if ok else Tema.TEXTO_SUAVE, true))
	var t := Tema.etiqueta(Idioma.t(String(f["texto"])), 11, Tema.TEXTO if ok else Tema.TEXTO_SUAVE)
	t.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	v.add_child(t)
	if float(f.get("meta", -1.0)) > 0.0:  # progreso hacia la cifra que pide el logro (mejor marca guardada)
		var meta := float(f["meta"])
		var pr := float(f["progreso"])
		var fila := HBoxContainer.new()
		fila.add_theme_constant_override("separation", 8)
		var barra := FilasUI.chip_barra(pr / meta * 100.0, Tema.ORO)
		barra.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		barra.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		fila.add_child(barra)
		fila.add_child(Tema.etiqueta_corta(tr("%s de %s") % [RelatoDesenlace.cifra(snappedf(pr, 1.0 if meta >= 10.0 else 0.1)), RelatoDesenlace.cifra(meta)], 11, Tema.TEXTO_SUAVE))
		v.add_child(fila)
	return FilasUI.tarjeta(v, FilasUI.HONDO if ok else Tema.OCEANO, Tema.ORO if ok else Color(0, 0, 0, 0))
