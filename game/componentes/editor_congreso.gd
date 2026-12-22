class_name EditorCongreso
extends RefCounted
## §FD, Fase 3: pestaña Congreso del editor de escenarios. Dos modos: «fijo» (los escaños que tú das a cada partido en la pestaña
## Partidos) o «por región» (la fuerza de cada partido en cada región; el juego reparte con D'Hondt y lleva el resultado al peso
## total de los partidos del juego: sim/escenario_congreso.gd). Dos hemiciclos en vivo con el color de cada partido.

static var region := "metropolitana"  # región elegida en el modo por región (se recuerda al rearmar la pestaña)


static func construir(ed: PantallaEditorEscenario) -> void:
	var c := ed.cuerpo
	var por_region := EscenarioCongreso.hay(ed.escenario)
	var modos := HBoxContainer.new()
	modos.add_theme_constant_override("separation", 6)
	for m in [["fijo", "Escaños fijos"], ["region", "Fuerza por región"]]:
		var b := Tema.boton_secundario(ed.tr(String(m[1])), Tema.CREMA, 44)
		b.name = "Modo_" + String(m[0])
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var activo: bool = (m[0] == "region") == por_region
		Tema.colorear(b, Tema.ORO if activo else Color(Tema.PANEL, 0.78), Tema.TINTA if activo else Tema.CREMA, 14, Color("#2A6290"), 1)
		b.pressed.connect(func() -> void:
			cambiar_modo(ed, String(m[0]))
			ed.ir("congreso"))
		modos.add_child(b)
	c.add_child(modos)
	c.add_child(Tema.etiqueta("Tú repartes los escaños de cada partido en la pestaña Partidos." if not por_region else "Das a cada partido su fuerza en cada región y el juego reparte los escaños como en una elección (D'Hondt). Los aliados pesan en total lo mismo que en una partida normal.", 11, Tema.TEXTO_SUAVE))
	var hemis := VBoxContainer.new()
	hemis.name = "Hemiciclos"
	c.add_child(hemis)
	_hemiciclos(ed, hemis)
	if por_region:
		_fuerzas(ed, hemis)


static func cambiar_modo(ed: PantallaEditorEscenario, modo: String) -> void:
	## «fijo» quita la fuerza por región; «region» parte de una región con la fuerza que hoy dan los escaños de cada partido.
	if modo == "fijo":
		if ed.escenario.has(EscenarioCongreso.CAMPO):
			ed.escenario.erase(EscenarioCongreso.CAMPO)
			ed.cambio()
		return
	if EscenarioCongreso.hay(ed.escenario):
		return
	ed.escenario[EscenarioCongreso.CAMPO] = {region: _fuerza_inicial(ed)}
	ed.cambio()


static func _fuerza_inicial(ed: PantallaEditorEscenario) -> Dictionary:
	var fila := {}
	for p in ed.catalogo():
		fila[String(p["id"])] = _peso(ed, String(p["id"]))
	if fila.values().all(func(v: int) -> bool: return v == 0):
		for k in fila.keys():
			fila[k] = 10
	return fila


static func _hemiciclos(ed: PantallaEditorEscenario, caja: VBoxContainer) -> void:
	for h in caja.get_children():
		caja.remove_child(h)
		h.queue_free()
	var cat := ed.catalogo()
	var hc: Dictionary = ed.datos["leyes"]["hemiciclo"]
	for camara in [["escanos_camara", "total_diputados", "Cámara"], ["escanos_senado", "total_senadores", "Senado"]]:
		var bloques: Array = []
		var suma := 0
		for i in cat.size():
			var n := int(cat[i].get(camara[0], 0))
			suma += n
			if n > 0:
				bloques.append([n, EditorPartidos.color_de(cat[i], i)])
		var total := int(hc[camara[1]])
		bloques.append([maxi(0, total - suma), Color("#3D5873")])  # los escaños que no son de los partidos del escenario (tu bancada y otros)
		caja.add_child(Tema.etiqueta(ed.tr("%s: %d de %d escaños son de los partidos del escenario") % [ed.tr(String(camara[2])), suma, total], 12, Tema.CREMA, false, 600))
		var h := Hemiciclo.new()
		h.name = "Hemiciclo_" + String(camara[0])
		h.custom_minimum_size = Vector2(0, 120)
		h.configurar_bloques(total, bloques, suma, ed.tr("de los partidos"))
		caja.add_child(h)
	var ley := GridContainer.new()
	ley.columns = 3
	ley.add_theme_constant_override("h_separation", 10)
	for i in cat.size():
		var fila := HBoxContainer.new()
		fila.add_theme_constant_override("separation", 4)
		var punto := ColorRect.new()
		punto.color = EditorPartidos.color_de(cat[i], i)
		punto.custom_minimum_size = Vector2(10, 10)
		punto.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		fila.add_child(punto)
		fila.add_child(Tema.etiqueta("%s %d/%d" % [String(cat[i]["sigla"]), int(cat[i].get("escanos_senado", 0)), int(cat[i].get("escanos_camara", 0))], 11, Tema.TEXTO))
		ley.add_child(fila)
	caja.add_child(ley)
	caja.add_child(Tema.etiqueta("Sigla senadores/diputados.", 10, Tema.TEXTO_SUAVE))


static func _fuerzas(ed: PantallaEditorEscenario, hemis: VBoxContainer) -> void:
	var c := ed.cuerpo
	var fz: Dictionary = ed.escenario[EscenarioCongreso.CAMPO]
	c.add_child(Tema.etiqueta("Región", 12, Tema.TEXTO_SUAVE))
	var op := OptionButton.new()
	op.fit_to_longest_item = false  # el nombre más largo no ensancha la pantalla
	op.name = "RegionFuerza"
	op.custom_minimum_size = Vector2(0, 48)
	for r in ed.datos["regiones"]:
		var id := String(r["id"])
		op.add_item(NombreRegion.largo(String(r["nombre"])) + (ed.tr(" · con fuerza propia") if fz.has(id) else ""))
		op.set_item_metadata(op.item_count - 1, id)
		if id == region:
			op.select(op.item_count - 1)
	op.item_selected.connect(func(i: int) -> void:
		region = String(op.get_item_metadata(i))
		ed.ir("congreso"))
	c.add_child(op)
	c.add_child(Tema.etiqueta("Una región sin fuerza propia usa los escaños que cada partido trae." if not fz.has(region) else "Fuerza de cada partido en esta región (0 a 100).", 11, Tema.TEXTO_SUAVE))
	var cat := ed.catalogo()
	var fila_fz: Dictionary = fz.get(region, {})
	for i in cat.size():
		var pid := String(cat[i]["id"])
		var v := int(fila_fz.get(pid, 0)) if fz.has(region) else _peso(ed, pid)
		var et := Tema.etiqueta("%s: %d" % [String(cat[i]["sigla"]), v], 12, Tema.TEXTO, false, 600)
		c.add_child(et)
		var s := HSlider.new()
		s.name = "Fuerza_" + pid
		s.min_value = 0
		s.max_value = 100
		s.step = 1
		s.value = v
		s.custom_minimum_size = Vector2(0, 44)
		s.value_changed.connect(func(x: float) -> void:
			poner_fuerza(ed, region, pid, int(x))
			et.text = "%s: %d" % [String(cat[i]["sigla"]), int(x)]
			_hemiciclos(ed, hemis))
		c.add_child(s)
	if fz.has(region):
		var q := Tema.boton_secundario(ed.tr("Usar los escaños de cada partido en esta región"), Tema.CREMA, 46)
		q.name = "QuitarRegion"
		q.pressed.connect(func() -> void:
			fz.erase(region)
			if fz.is_empty():
				ed.escenario.erase(EscenarioCongreso.CAMPO)
			ed.cambio()
			ed.ir("congreso"))
		c.add_child(q)


static func poner_fuerza(ed: PantallaEditorEscenario, reg: String, pid: String, valor: int) -> void:
	## Fija la fuerza de un partido en una región. La primera vez que se toca una región, se copia la fuerza que tenía por defecto.
	var fz: Dictionary = ed.escenario.get(EscenarioCongreso.CAMPO, {})
	if not fz.has(reg):
		var base := {}
		for p in ed.catalogo():
			base[String(p["id"])] = _peso(ed, String(p["id"]))
		fz[reg] = base
	(fz[reg] as Dictionary)[pid] = clampi(valor, 0, 100)
	ed.escenario[EscenarioCongreso.CAMPO] = fz
	ed.cambio()


static func _peso(ed: PantallaEditorEscenario, pid: String) -> int:
	## Fuerza por defecto de un partido en una región sin fuerza propia: sus diputados fijos (los mismos que usa el juego).
	return clampi(int(ed.valor(pid, "escanos_camara")), 0, 100)
