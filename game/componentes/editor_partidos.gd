class_name EditorPartidos
extends RefCounted
## §FD, Fase 3: pestaña Partidos del editor de escenarios (PantallaEditorEscenario). Lista con color, sigla y escaños; formulario
## de cada partido (nombre, sigla, bloque, jefe de bancada, color, ideología, región bastión y escaños); agregar un partido
## nuevo a partir de uno del juego (hereda lo que pide y cómo vota) y quitar o devolver partidos.

const COLORES := ["#C0392B", "#D35400", "#E67E22", "#B7950B", "#27AE60", "#16A085", "#2E86C1", "#1F618D", "#8E44AD", "#6C3483", "#922B21", "#283747"]


static func color_de(p: Dictionary, indice: int) -> Color:
	## Color del partido en el escenario; sin color propio, uno de la paleta según su lugar en la lista.
	var c := str(p.get("color", ""))
	return Color(c) if c.begins_with("#") and c.length() == 7 and Color.html_is_valid(c) else Color(COLORES[indice % COLORES.size()])


static func color_en(ed: PantallaEditorEscenario, p: Dictionary, indice: int) -> Color:
	## Como color_de, pero un partido sin color propio conserva el suyo aunque se quiten o devuelvan otros: los del juego usan su
	## lugar en data/coalicion.json y los agregados van después, en su orden de «agregar».
	var base: Array = ed.datos.get("coalicion", [])
	var id := String(p.get("id", ""))
	for k in base.size():
		if String(base[k]["id"]) == id:
			return color_de(p, k)
	var nuevos: Array = (ed.escenario.get("partidos", {}) as Dictionary).get("agregar", [])
	for k in nuevos.size():
		if nuevos[k] is Dictionary and str(nuevos[k].get("id", "")) == id:
			return color_de(p, base.size() + k)
	return color_de(p, indice)


static func lista(ed: PantallaEditorEscenario) -> void:
	var cat := ed.catalogo()
	var lim := Escenario.reglas(ed.datos)
	var hc: Dictionary = EscenarioCamaras.datos_con(ed.datos, ed.escenario)["leyes"]["hemiciclo"]  # las cámaras de la época, si las trae
	var sen := 0
	var cam := 0
	for p in cat:
		sen += int(p.get("escanos_senado", 0))
		cam += int(p.get("escanos_camara", 0))
	var sobra := sen > int(hc["total_senadores"]) or cam > int(hc["total_diputados"])
	var cab := Tema.etiqueta(ed.tr("%d partidos · Senado: %d de %d · Cámara: %d de %d") % [cat.size(), sen, int(hc["total_senadores"]), cam, int(hc["total_diputados"])], 12, Tema.mal() if sobra else Tema.CREMA, false, 600)
	cab.name = "SumaPartidos"
	ed.cuerpo.add_child(cab)
	var avisos := VBoxContainer.new()
	ed.cuerpo.add_child(avisos)
	EditorCongreso.poner_avisos(ed, avisos)
	if not EscenarioCongreso.hay(ed.escenario):  # R2-editor: llenar las cámaras en proporción a los escaños de hoy
		var rep := Tema.boton_secundario(ed.tr("Repartir en proporción hasta llenar las cámaras"), Tema.ORO, 46)
		rep.name = "RepartirEscanos"
		rep.pressed.connect(func() -> void:
			repartir(ed)
			ed.ir("partidos"))
		ed.cuerpo.add_child(rep)
	ed.cuerpo.add_child(Tema.etiqueta("Toca un partido para cambiarlo o quitarlo.", 11, Tema.TEXTO_SUAVE))
	for i in cat.size():
		var p: Dictionary = cat[i]
		var b := Tema.boton("%s · %s\n%s" % [String(p["sigla"]), Idioma.t(String(p["nombre"])), "%s · %s" % [Tema.cuantos(int(p.get("escanos_senado", 0)), "senador", "senadores"), Tema.cuantos(int(p.get("escanos_camara", 0)), "diputado", "diputados")]], Tema.PANEL, Tema.TEXTO, 13, 60)
		b.name = "Partido_" + String(p["id"])
		Tema.estilo_tarjeta(b)
		b.add_theme_stylebox_override("normal", Tema.caja(Color("#123A58"), 16, color_en(ed, p, i), 3))
		b.pressed.connect(func() -> void:
			ed.partido_abierto = String(p["id"])
			ed.ir("partidos"))
		ed.cuerpo.add_child(b)
	if cat.size() < int(lim.get("max_partidos", 20)):
		_agregar_ui(ed)
	var quitados: Array = (ed.escenario["partidos"] as Dictionary).get("quitar", [])
	var lleno := cat.size() >= int(lim.get("max_partidos", 20))
	if not quitados.is_empty():
		ed.cuerpo.add_child(Tema.etiqueta("Partidos del juego que quitaste", 12, Tema.TEXTO_SUAVE))
		if lleno:
			ed.cuerpo.add_child(Tema.etiqueta(ed.tr("Ya hay %d partidos, el máximo: quita uno para devolver otro.") % cat.size(), 11, Tema.TEXTO_SUAVE))
	for q in quitados:
		var d := Tema.boton_secundario(ed.tr("Devolver %s") % Idioma.t(str(ed._original(String(q), "nombre"))), Tema.CREMA, 44)
		d.name = "Devolver_" + String(q)
		d.disabled = lleno
		d.pressed.connect(func() -> void:
			devolver(ed, String(q))
			ed.ir("partidos"))
		ed.cuerpo.add_child(d)


static func repartir(ed: PantallaEditorEscenario) -> void:
	## Reparte los escaños de cada cámara entre los partidos del escenario, en proporción a los que tienen hoy (restos mayores), hasta
	## llenar lo que deja libre tu bancada fija. Si nadie tiene escaños en una cámara, usa los de la otra y, si tampoco, partes iguales.
	var cat := ed.catalogo()
	if cat.is_empty():
		return
	var cu := EditorCongreso.cuentas(ed)
	for k in 2:
		var campo := "escanos_senado" if k == 0 else "escanos_camara"
		var otro := "escanos_camara" if k == 0 else "escanos_senado"
		var libre := maxi(0, int(cu[k]["total"]) - int(cu[k]["bancada"]))
		var pesos: Array = cat.map(func(p: Dictionary) -> float: return float(p.get(campo, 0)))
		if pesos.all(func(x: float) -> bool: return x <= 0.0):
			pesos = cat.map(func(p: Dictionary) -> float: return float(p.get(otro, 0)))
		if pesos.all(func(x: float) -> bool: return x <= 0.0):
			pesos = cat.map(func(_p: Dictionary) -> float: return 1.0)
		var reparto := EscenarioCongreso.restos_mayores(pesos, libre)
		for i in cat.size():
			ed.poner_partido(String(cat[i]["id"]), campo, int(reparto[i]))


static func _agregar_ui(ed: PantallaEditorEscenario) -> void:
	ed.cuerpo.add_child(Tema.etiqueta("Agregar un partido: elige en cuál se basa (pide lo mismo y vota igual; tú cambias nombre, sigla e ideología).", 11, Tema.TEXTO_SUAVE))
	var fila := HBoxContainer.new()
	fila.add_theme_constant_override("separation", 8)
	var base := OptionButton.new()
	base.fit_to_longest_item = false  # el nombre más largo no ensancha la pantalla
	base.name = "BaseNuevo"
	base.custom_minimum_size = Vector2(0, 48)
	base.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	base.clip_text = true
	for p in ed.datos.get("coalicion", []):
		base.add_item("%s · %s" % [String(p["sigla"]), Idioma.t(String(p["nombre"]))])
		base.set_item_metadata(base.item_count - 1, String(p["id"]))
	fila.add_child(base)
	var ag := Tema.boton(ed.tr("Agregar"), Tema.ORO, Tema.TINTA, 14, 48)
	ag.name = "AgregarPartido"
	ag.pressed.connect(func() -> void:
		ed.partido_abierto = agregar(ed, String(base.get_item_metadata(base.selected)))
		ed.ir("partidos"))
	fila.add_child(ag)
	ed.cuerpo.add_child(fila)


static func agregar(ed: PantallaEditorEscenario, basado_en: String) -> String:
	## Agrega un partido nuevo basado en `basado_en`, con id, nombre y sigla libres. Parte sin escaños. Devuelve su id.
	var ps: Dictionary = ed.escenario["partidos"]
	var usados := {}
	for p in ed.catalogo():
		usados[String(p["id"])] = true
		usados[String(p["sigla"]).to_upper()] = true
	for q in ps.get("quitar", []):
		usados[String(q)] = true
	for p in ed.datos.get("coalicion", []):
		usados[String(p["id"])] = true
	var n := 1
	while usados.has("partido_nuevo_%d" % n) or usados.has("NP%d" % n):  # i18n: no
		n += 1
	var id := "partido_nuevo_%d" % n
	var nuevos: Array = ps.get("agregar", [])
	var sigla := "NP%d" % n  # i18n: no
	nuevos.append({"id": id, "basado_en": basado_en, "nombre": ed.tr("Partido nuevo %d") % n, "sigla": sigla})
	ps["agregar"] = nuevos
	ed.cambio()
	return id


static func quitar(ed: PantallaEditorEscenario, id: String) -> bool:
	## Quita un partido del escenario (uno agregado se borra; uno del juego va a «quitar»). Sus ministros cambiados y su fuerza por
	## región se limpian. No deja menos partidos que el mínimo de las reglas.
	if ed.catalogo().size() <= int(Escenario.reglas(ed.datos).get("min_partidos", 2)):
		ed.avisar(ed.tr("El escenario necesita al menos %d partidos.") % int(Escenario.reglas(ed.datos).get("min_partidos", 2)))
		return false
	var ps: Dictionary = ed.escenario["partidos"]
	var nuevos: Array = ps.get("agregar", [])
	var era_nuevo := nuevos.any(func(a: Variant) -> bool: return a is Dictionary and String(a.get("id", "")) == id)
	if era_nuevo:
		nuevos = nuevos.filter(func(a: Variant) -> bool: return not (a is Dictionary and String(a.get("id", "")) == id))
		if nuevos.is_empty():
			ps.erase("agregar")
		else:
			ps["agregar"] = nuevos
	else:
		var q: Array = ps.get("quitar", [])
		if not q.has(id):
			q.append(id)
		ps["quitar"] = q
		var cambiar: Dictionary = ps.get("cambiar", {})
		if cambiar.get(id) is Dictionary:
			ed.cambios_quitados[id] = (cambiar[id] as Dictionary).duplicate(true)  # «Devolver» repone el color y los demás cambios
		cambiar.erase(id)
		if cambiar.is_empty():
			ps.erase("cambiar")
	var mins: Dictionary = ed.escenario.get("ministros", {})
	for mid in mins.keys():
		if str(mins[mid].get("partido", "")) == id:
			(mins[mid] as Dictionary).erase("partido")
			if (mins[mid] as Dictionary).is_empty():
				mins.erase(mid)
	if ed.escenario.has("ministros") and mins.is_empty():
		ed.escenario.erase("ministros")
	var fz: Variant = ed.escenario.get(EscenarioCongreso.CAMPO)
	if fz is Dictionary:
		for reg in (fz as Dictionary).keys():
			if fz[reg] is Dictionary:
				(fz[reg] as Dictionary).erase(id)
				if (fz[reg] as Dictionary).is_empty():
					(fz as Dictionary).erase(reg)
		if (fz as Dictionary).is_empty():
			ed.escenario.erase(EscenarioCongreso.CAMPO)
	ed.cambio()
	return true


static func devolver(ed: PantallaEditorEscenario, id: String) -> bool:
	## Devuelve un partido del juego que se quitó, con los cambios que tenía (color, nombre…) si se quitó en esta sesión. No pasa del
	## máximo de partidos de las reglas.
	var maximo := int(Escenario.reglas(ed.datos).get("max_partidos", 20))
	if ed.catalogo().size() >= maximo:
		ed.avisar(ed.tr("El escenario ya tiene %d partidos, el máximo: quita uno antes de devolver otro.") % maximo)
		return false
	var ps: Dictionary = ed.escenario["partidos"]
	var q: Array = ps.get("quitar", [])
	if not q.has(id):
		return false
	q.erase(id)
	if q.is_empty():
		ps.erase("quitar")
	if ed.cambios_quitados.get(id) is Dictionary:
		var cambiar: Dictionary = ps.get("cambiar", {})
		cambiar[id] = (ed.cambios_quitados[id] as Dictionary).duplicate(true)
		ps["cambiar"] = cambiar
		ed.cambios_quitados.erase(id)
	ed.cambio()
	return true


static func formulario(ed: PantallaEditorEscenario, id: String) -> void:
	var cat := ed.catalogo()
	var i := cat.find(ed.partido(id))
	if i < 0:
		ed.partido_abierto = ""
		lista(ed)
		return
	var c := ed.cuerpo
	c.add_child(Tema.etiqueta("%s · %s" % [str(ed.valor(id, "sigla")), Idioma.t(str(ed.valor(id, "nombre")))], 16, Tema.ORO, true))
	var lim := Escenario.reglas(ed.datos)
	for f in [["Nombre", "nombre", int(lim.get("max_nombre", 40))], ["Sigla (2 a 5 letras)", "sigla", int(lim.get("max_sigla", 5))], ["Bloque (los partidos con el mismo bloque votan unidos)", "alias_bloque", int(lim.get("max_nombre", 40))], ["Jefe de bancada", "lider_nombre", int(lim.get("max_alias", 60))]]:
		c.add_child(Tema.etiqueta(String(f[0]), 12, Tema.TEXTO_SUAVE))
		var campo := String(f[1])
		var le := Tema.campo("", int(f[2]), str(ed.valor(id, campo)))
		le.name = "Campo_" + campo
		le.text_changed.connect(func(t: String) -> void:
			if campo == "sigla" and t != t.to_upper():  # la sigla se ve como queda: en mayúsculas
				var cursor := le.caret_column
				le.text = t.to_upper()
				le.caret_column = cursor
			ed.poner_partido(id, campo, t.to_upper() if campo == "sigla" else t))
		c.add_child(le)
	_colores(ed, id, color_en(ed, cat[i], i))
	var ide: Dictionary = ed.valor(id, "ideologia")
	_deslizador(ed, id, "eco", "Economía: izquierda ↔ derecha", float(ide.get("eco", 0.0)))
	_deslizador(ed, id, "inst", "Instituciones: cambio ↔ orden", float(ide.get("inst", 0.0)))
	c.add_child(Tema.etiqueta("Región bastión", 12, Tema.TEXTO_SUAVE))
	var reg := OptionButton.new()
	reg.fit_to_longest_item = false  # el nombre más largo no ensancha la pantalla
	reg.name = "Region"
	reg.custom_minimum_size = Vector2(0, 48)
	reg.clip_text = true
	for r in ed.datos["regiones"]:
		reg.add_item(NombreRegion.largo(String(r["nombre"])))
		reg.set_item_metadata(reg.item_count - 1, String(r["id"]))
		if String(r["id"]) == str(ed.valor(id, "region_fuerte")):
			reg.select(reg.item_count - 1)
	reg.item_selected.connect(func(k: int) -> void: ed.poner_partido(id, "region_fuerte", String(reg.get_item_metadata(k))))
	c.add_child(reg)
	if EscenarioCongreso.hay(ed.escenario):
		c.add_child(Tema.etiqueta(ed.tr("Escaños: %d senadores y %d diputados, según la fuerza por región (pestaña Congreso).") % [int(cat[i].get("escanos_senado", 0)), int(cat[i].get("escanos_camara", 0))], 12, Tema.CREMA))
	else:
		var hc: Dictionary = EscenarioCamaras.datos_con(ed.datos, ed.escenario)["leyes"]["hemiciclo"]  # las cámaras de la época, si las trae
		var avisos := VBoxContainer.new()
		var refrescar := func() -> void: EditorCongreso.poner_avisos(ed, avisos)
		_contador(ed, id, "escanos_senado", "Senadores", int(hc["total_senadores"]), refrescar)
		_contador(ed, id, "escanos_camara", "Diputados", int(hc["total_diputados"]), refrescar)
		c.add_child(avisos)
		refrescar.call()
	var listo := Tema.boton(ed.tr("Listo"), Tema.ORO, Tema.TINTA, 14, 48)
	listo.name = "ListoPartido"
	listo.pressed.connect(ed.volver)
	c.add_child(listo)
	var qb := Tema.boton_secundario(ed.tr("Quitar este partido del escenario"), Tema.BAJA, 46)
	qb.name = "QuitarPartido"
	qb.pressed.connect(func() -> void:
		if quitar(ed, id):
			ed.partido_abierto = ""
			ed.ir("partidos"))
	c.add_child(qb)


static func _colores(ed: PantallaEditorEscenario, id: String, actual: Color) -> void:
	ed.cuerpo.add_child(Tema.etiqueta("Color", 12, Tema.TEXTO_SUAVE))
	var grilla := GridContainer.new()
	grilla.columns = 6
	grilla.add_theme_constant_override("h_separation", 6)
	grilla.add_theme_constant_override("v_separation", 6)
	for hexa in COLORES:
		var elegido := Color(String(hexa)).is_equal_approx(actual)
		var cb := Button.new()
		cb.name = "Color_" + String(hexa).trim_prefix("#")
		cb.custom_minimum_size = Vector2(44, 44)
		cb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		cb.tooltip_text = String(hexa)
		cb.accessibility_name = ed.tr("Color %s") % String(hexa)
		cb.add_theme_stylebox_override("normal", Tema.caja(Color(String(hexa)), 10, Tema.ORO if elegido else Color("#0B2236"), 3 if elegido else 1))
		cb.add_theme_stylebox_override("hover", Tema.caja(Color(String(hexa)).lightened(0.1), 10, Tema.CREMA, 2))
		cb.pressed.connect(func() -> void:
			ed.poner_partido(id, "color", String(hexa))
			ed.ir("partidos"))
		grilla.add_child(cb)
	ed.cuerpo.add_child(grilla)


static func _deslizador(ed: PantallaEditorEscenario, id: String, eje: String, rotulo: String, valor: float) -> void:
	ed.cuerpo.add_child(Tema.etiqueta(rotulo, 12, Tema.TEXTO_SUAVE))
	var s := HSlider.new()
	s.name = "Ideologia_" + eje
	s.min_value = -1.0
	s.max_value = 1.0
	s.step = 0.05
	s.value = valor
	s.custom_minimum_size = Vector2(0, 44)
	s.value_changed.connect(func(v: float) -> void:
		var ide: Dictionary = (ed.valor(id, "ideologia") as Dictionary).duplicate()
		ide[eje] = snappedf(v, 0.05)
		ed.poner_partido(id, "ideologia", ide))
	ed.cuerpo.add_child(s)


static func _contador(ed: PantallaEditorEscenario, id: String, campo: String, rotulo: String, tope: int, al_cambiar: Callable) -> void:
	var fila := HBoxContainer.new()
	fila.name = "Contador_" + campo
	fila.add_theme_constant_override("separation", 8)
	var et := Tema.etiqueta("%s: %d" % [ed.tr(rotulo), int(ed.valor(id, campo))], 14, Tema.TEXTO, false, 600)
	et.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	et.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	fila.add_child(et)
	for paso in [-1, 1]:
		var b := Tema.boton_secundario("−" if paso < 0 else "+", Tema.CREMA, 44)
		b.name = "Menos" if paso < 0 else "Mas"
		b.custom_minimum_size = Vector2(52, 44)
		b.accessibility_name = ed.tr("Quitar uno") if paso < 0 else ed.tr("Sumar uno")
		b.pressed.connect(func() -> void:
			var nuevo := clampi(int(ed.valor(id, campo)) + int(paso), 0, tope)
			ed.poner_partido(id, campo, nuevo)
			et.text = "%s: %d" % [ed.tr(rotulo), nuevo]
			al_cambiar.call())
		fila.add_child(b)
	ed.cuerpo.add_child(fila)
