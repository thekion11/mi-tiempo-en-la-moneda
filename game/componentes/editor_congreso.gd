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
	var avisos := VBoxContainer.new()
	caja.add_child(avisos)
	poner_avisos(ed, avisos)
	var cat := ed.catalogo()
	var hc: Dictionary = EscenarioCamaras.datos_con(ed.datos, ed.escenario)["leyes"]["hemiciclo"]  # las cámaras de la época, si las trae
	for camara in [["escanos_camara", "total_diputados", "Cámara"], ["escanos_senado", "total_senadores", "Senado"]]:
		var bloques: Array = []
		var suma := 0
		for i in cat.size():
			var n := int(cat[i].get(camara[0], 0))
			suma += n
			if n > 0:
				bloques.append([n, EditorPartidos.color_en(ed, cat[i], i)])
		var total := int(hc[camara[1]])
		bloques.append([maxi(0, total - suma), Color("#3D5873")])  # los escaños que no son de los partidos del escenario (tu bancada y otros)
		var rotulo := ed.tr("%s: %d de %d escaños son de los partidos del escenario") % [ed.tr(String(camara[2])), suma, total]
		if suma > total:
			rotulo += " · " + ed.tr("%d de más") % (suma - total)
		var et := Tema.etiqueta(rotulo, 12, Tema.mal() if suma > total else Tema.CREMA, false, 600)
		et.name = "Suma_" + String(camara[0])
		caja.add_child(et)
		var h := Hemiciclo.new()
		h.name = "Hemiciclo_" + String(camara[0])
		h.custom_minimum_size = Vector2(0, 150)  # con 120 la cifra del centro tapaba la fila de adentro
		h.configurar_bloques(total, bloques, suma, ed.tr("de los partidos"))
		caja.add_child(h)
	var ley := GridContainer.new()
	ley.columns = 3
	ley.add_theme_constant_override("h_separation", 10)
	for i in cat.size():
		var fila := HBoxContainer.new()
		fila.add_theme_constant_override("separation", 4)
		var punto := ColorRect.new()
		punto.color = EditorPartidos.color_en(ed, cat[i], i)
		punto.custom_minimum_size = Vector2(10, 10)
		punto.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		fila.add_child(punto)
		fila.add_child(Tema.etiqueta_corta("%s %d/%d" % [String(cat[i]["sigla"]), int(cat[i].get("escanos_senado", 0)), int(cat[i].get("escanos_camara", 0))], 11, Tema.TEXTO))  # sin ajuste de línea: en la grilla no se parte letra por letra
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
	op.clip_text = true  # el nombre largo de la región no ensancha la pestaña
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


# --- Escaños que no caben ---

static func cuentas(ed: PantallaEditorEscenario) -> Array:
	## [{camara, partidos, bancada, total}] del Senado y la Cámara con el escenario que se edita. La bancada propia cuenta solo si es
	## fija y el escenario empieza en el gobierno (las mismas sumas que revisa InicioEscenario).
	var hc: Dictionary = EscenarioCamaras.datos_con(ed.datos, ed.escenario)["leyes"]["hemiciclo"]  # las cámaras de la época, si las trae
	var b: Dictionary = ed.escenario["bancada_propia"] if ed.escenario.get("bancada_propia") is Dictionary and InicioEscenario.es_gobierno(ed.escenario) else {}
	var cat := ed.catalogo()
	var out: Array = []
	for par in [["Senado", "escanos_senado", "total_senadores", "senadores"], ["Cámara", "escanos_camara", "total_diputados", "diputados"]]:
		var suma := 0
		for p in cat:
			suma += int(p.get(par[1], 0))
		var propia := int(b[par[3]]) if Escenario._entero(b.get(par[3])) else 0
		out.append({"camara": String(par[0]), "partidos": suma, "bancada": propia, "total": int(hc[par[2]])})
	return out


static func avisos(ed: PantallaEditorEscenario) -> Array[String]:
	## Un aviso por cámara cuyos escaños no caben, con qué hacer.
	var out: Array[String] = []
	for c in cuentas(ed):
		var usados := int(c["partidos"]) + int(c["bancada"])
		if usados <= int(c["total"]):
			continue
		if int(c["bancada"]) > 0:
			out.append(ed.tr("%s: los partidos (%d) y tu bancada (%d) ocupan %d escaños y hay %d. Sobran %d: quita escaños a un partido o a tu bancada.") % [ed.tr(String(c["camara"])), int(c["partidos"]), int(c["bancada"]), usados, int(c["total"]), usados - int(c["total"])])
		else:
			out.append(ed.tr("%s: los partidos ocupan %d escaños y hay %d. Sobran %d: quita escaños a algún partido.") % [ed.tr(String(c["camara"])), usados, int(c["total"]), usados - int(c["total"])])
	return out


static func poner_avisos(ed: PantallaEditorEscenario, caja: VBoxContainer) -> void:
	## Llena `caja` con los avisos de escaños que no caben (vacía si todo cabe). Se puede llamar de nuevo tras cada cambio.
	caja.name = "AvisoEscanos"
	caja.add_theme_constant_override("separation", 4)
	for h in caja.get_children():
		caja.remove_child(h)
		h.queue_free()
	for t in avisos(ed):
		caja.add_child(Tema.etiqueta(t, 12, Tema.mal(), false, 600))
	caja.visible = caja.get_child_count() > 0


static func resumen_escanos(ed: PantallaEditorEscenario) -> void:
	## Revisar: cuántos escaños ocupa el escenario en cada cámara (en rojo y con lo que sobra si no caben).
	var caja := VBoxContainer.new()
	caja.name = "ResumenEscanos"
	caja.add_theme_constant_override("separation", 4)
	caja.add_child(Tema.etiqueta("Escaños", 12, Tema.TEXTO_SUAVE))
	for c in cuentas(ed):
		var usados := int(c["partidos"]) + int(c["bancada"])
		var total := int(c["total"])
		var t := ed.tr("%s: %d de %d escaños") % [ed.tr(String(c["camara"])), usados, total]
		if int(c["bancada"]) > 0:
			t += " " + ed.tr("(tu bancada: %d)") % int(c["bancada"])
		t += " · " + (ed.tr("%d de más") % (usados - total) if usados > total else (ed.tr("queda 1 libre") if total - usados == 1 else ed.tr("quedan %d libres") % (total - usados)))
		var et := Tema.etiqueta(t, 13, Tema.mal() if usados > total else Tema.TEXTO, false, 600)
		et.name = "Resumen_" + String(c["camara"])
		caja.add_child(et)
	var av := VBoxContainer.new()
	caja.add_child(av)
	poner_avisos(ed, av)
	ed.cuerpo.add_child(caja)
