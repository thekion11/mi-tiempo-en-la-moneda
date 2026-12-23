class_name ListaEpocas
extends RefCounted
## §FD, Fase 6: pestaña «Épocas» de la lista de escenarios. Primero las 13 épocas de Chile (data/epocas/indice.json); al abrir una,
## sus gobiernos. «Jugar» arma con Epoca.a_escenario el escenario de ese gobierno (sus bandos y su Congreso) y sigue como cualquier
## escenario; «Editar una copia» lo abre en el editor. Una época cambia los partidos y el Congreso, sugiere empezar en el gobierno (HojaInicio: el jugador elige) y trae los
## hechos del gobierno como eventos (bloque 2); el calendario, las cartas y la economía siguen siendo los de hoy (docs/EPOCAS.md), y la
## pantalla lo dice.

static var abierta := ""  # id de la época cuyos gobiernos se muestran ("" = la lista de épocas)


static func llenar(pe: PantallaEscenarios, lista: VBoxContainer) -> void:
	var ind := Epoca.indice()
	lista.add_child(Tema.etiqueta("Vives ese gobierno desde La Moneda: sus partidos, su Congreso, su calendario, su inflación y sus hechos como eventos, con lo que pasó en la realidad, sin los eventos ni las cartas de hoy que no calzan con la época. En las épocas antiguas el mazo es corto.", 11, Tema.CREMA))
	if abierta == "":
		var n := (EpocaFiguras.todo().get("figuras", []) as Array).size()
		if n > 0:  # «Personajes»: todas las figuras jugables por época (ListaFiguras.explorar)
			var bp := Tema.boton_secundario(pe.tr("Personajes de la historia (%d)") % n, Tema.ORO, 48)
			bp.name = "Personajes"
			bp.pressed.connect(func() -> void: ListaFiguras.explorar(pe, func(gid: String, fid: String) -> void: jugar_figura(pe, gid, fid)))
			lista.add_child(bp)
		for e in ind.get("epocas", []):
			lista.add_child(_tarjeta_epoca(pe, e))
		return
	var ep: Dictionary = {}
	for e in ind.get("epocas", []):
		if String(e.get("id", "")) == abierta:
			ep = e
	var atras := Tema.boton_secundario(pe.tr("Todas las épocas"), Tema.CREMA, 44)
	atras.name = "TodasLasEpocas"
	atras.pressed.connect(func() -> void:
		abierta = ""
		pe.refrescar())
	lista.add_child(atras)
	lista.add_child(Tema.etiqueta(Idioma.t(str(ep.get("titulo", ""))), 18, Tema.ORO, true))
	var paquete := Epoca.cargar(abierta)
	for g in ep.get("gobiernos", []):
		lista.add_child(_tarjeta_gobierno(pe, paquete, g))


static func _anio(fecha: Variant) -> String:
	return str(fecha).left(4)


static func _tarjeta_epoca(pe: PantallaEscenarios, e: Dictionary) -> Control:
	var per: Dictionary = e.get("periodo", {})
	var n := (e.get("gobiernos", []) as Array).size()
	var b := Tema.boton("%s\n%s-%s · %s" % [Idioma.t(str(e.get("titulo", ""))), _anio(per.get("desde")), _anio(per.get("hasta")), pe.tr("%d gobiernos") % n], Tema.PANEL, Tema.TEXTO, 14, 64)
	b.name = "Epoca_" + str(e.get("id", ""))
	b.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	Tema.estilo_tarjeta(b)
	b.pressed.connect(func() -> void:
		abierta = str(e.get("id", ""))
		pe.refrescar())
	return b


static func _tarjeta_gobierno(pe: PantallaEscenarios, paquete: Dictionary, g: Dictionary) -> Control:
	var gid := str(g.get("id", ""))
	var panel := PanelContainer.new()
	panel.name = "Gobierno_" + gid
	panel.add_theme_stylebox_override("panel", Tema.caja(Color("#123A58"), 14, Color("#2E6490"), 1))
	var m := MarginContainer.new()
	for lado in ["left", "right", "top", "bottom"]:
		m.add_theme_constant_override("margin_" + lado, 12)
	panel.add_child(m)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 6)
	m.add_child(v)
	v.add_child(Tema.etiqueta(str(g.get("gobernante", "")), 15, Tema.ORO, true))
	v.add_child(Tema.etiqueta(pe.tr("%s a %s · %d bandos · %d hechos de la época") % [_anio(g.get("desde")), _anio(g.get("hasta")), int(g.get("bandos", 0)), int(g.get("eventos", 0))], 11, Tema.TEXTO_SUAVE))
	var fila := HBoxContainer.new()
	fila.add_theme_constant_override("separation", 6)
	var j := Tema.boton(pe.tr("Jugar"), Tema.ORO, Tema.TINTA, 14, 44)
	j.name = "Jugar"
	j.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	j.pressed.connect(func() -> void:
		var esc := Epoca.a_escenario(pe.datos, paquete, gid)
		if Escenario.errores(esc, pe.datos).is_empty():
			var modos := EpocaModos.info(pe.datos, paquete, gid, esc)
			modos[EpocaFiguras.CLAVE] = EpocaFiguras.opciones(pe.datos, paquete, gid, esc)  # «Jugar como…» otras figuras fallecidas (ListaFiguras)
			pe.elegir_inicio(esc, modos)  # la época sugiere el gobierno; también los modos «Jugar como» y «Enfrentar al presidente real»
		else:
			pe.avisar(pe.tr("Este gobierno no se pudo armar como escenario. Prueba con «Editar una copia» para ver qué falta.")))
	fila.add_child(j)
	var ed := Tema.boton_secundario(pe.tr("Editar una copia"), Tema.CREMA, 44)
	ed.name = "Editar"
	ed.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	ed.pressed.connect(func() -> void: pe.editar.emit(AlmacenEscenarios.copia(Epoca.a_escenario(pe.datos, paquete, gid)), "nuevo"))
	fila.add_child(ed)
	v.add_child(fila)
	return panel


static func jugar_figura(pe: PantallaEscenarios, gid: String, fid: String) -> void:
	## «Personajes»: juega la figura `fid` en el gobierno `gid` (desde la campaña, EpocaFiguras.con_figura).
	var paquete := Epoca.epoca_de(gid)
	var esc := Epoca.a_escenario(pe.datos, paquete, gid)
	for o in EpocaFiguras.opciones(pe.datos, paquete, gid, esc):
		if String(o["figura"]) == fid and Escenario.errores(esc, pe.datos).is_empty():
			pe.jugar.emit(EpocaFiguras.con_figura(esc, o))
			return
	pe.avisar(pe.tr("Este gobierno no se pudo armar como escenario. Prueba con «Editar una copia» para ver qué falta."))
