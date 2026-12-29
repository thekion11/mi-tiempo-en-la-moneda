class_name ListaEpocas
extends RefCounted
## §FD, Fase 6: pestaña «Épocas» de la lista de escenarios. Primero las 13 épocas de Chile (data/epocas/indice.json); al abrir una,
## sus gobiernos. «Jugar» arma con Epoca.a_escenario el escenario de ese gobierno (sus bandos y su Congreso) y sigue como cualquier
## escenario; «Editar una copia» lo abre en el editor. Una época cambia los partidos y el Congreso, sugiere empezar en el gobierno (HojaInicio: el jugador elige) y trae los
## hechos del gobierno como eventos (bloque 2); el calendario, las cartas y la economía siguen siendo los de hoy (docs/EPOCAS.md), y la
## pantalla lo dice.

static var abierta := ""  # id de la época cuyos gobiernos se muestran ("" = la lista de épocas)
static var busqueda := ""  # R2-editor: gobernante o año escrito en el buscador
static var decada := ""  # R2-editor: «1970» muestra los gobiernos que tocan esa década (los siglos antes de 1810: «1500»…)
const SIGLOS_HASTA := 1810  # antes de este año se filtra por siglo; desde aquí, por década


static func llenar(pe: PantallaEscenarios, lista: VBoxContainer) -> void:
	var ind := Epoca.indice()
	lista.add_child(Tema.etiqueta("Vives ese gobierno desde La Moneda: sus partidos, su Congreso, su calendario, su inflación y sus hechos como eventos, con lo que pasó en la realidad, sin los eventos ni las cartas de hoy que no calzan con la época. En las épocas antiguas el mazo es corto.", 11, Tema.CREMA))
	if abierta == "":
		_filtros(pe, lista)
		if busqueda.strip_edges() != "" or decada != "":  # con búsqueda o década: los gobiernos de todas las épocas que coinciden
			_hallados(pe, lista)
			return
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


static func _filtros(pe: PantallaEscenarios, lista: VBoxContainer) -> void:
	var busca := Tema.campo(pe.tr("Buscar gobernante o año"), 40, busqueda)
	busca.name = "BuscarGobierno"
	busca.text_changed.connect(func(t: String) -> void:
		busqueda = t
		pe.refrescar.call_deferred())
	lista.add_child(busca)
	var ops: Array = [["", "Todas las décadas"]]
	for d in decadas():
		ops.append([str(d), (pe.tr("Siglo de %d") % d) if d < SIGLOS_HASTA else (pe.tr("Años %d") % d)])
	EditorCampos.selector(lista, "FiltroDecada", "", ops, decada, func(v: Variant) -> void:
		decada = String(v)
		pe.refrescar.call_deferred())


static func decadas() -> Array:
	## Siglos (antes de 1810) y décadas (desde 1810) en que hubo al menos un gobierno, en orden.
	var out := {}
	for e in Epoca.indice().get("epocas", []):
		for g in e.get("gobiernos", []):
			for a in range(int(_anio(g.get("desde"))), int(_anio(g.get("hasta"))) + 1):
				out[_tramo(a)] = true
	var l := out.keys()
	l.sort()
	return l


static func _tramo(anio: int) -> int:
	@warning_ignore("integer_division")
	return anio / 100 * 100 if anio < SIGLOS_HASTA else anio / 10 * 10


static func coincide(g: Dictionary, texto: String, tramo: String) -> bool:
	## true si el gobierno trae lo buscado (nombre o año dentro de su periodo) y toca el siglo o la década elegidos.
	var desde := int(_anio(g.get("desde")))
	var hasta := int(_anio(g.get("hasta")))
	if tramo != "":
		var t := int(tramo)
		var largo := 100 if t < SIGLOS_HASTA else 10
		if hasta < t or desde >= t + largo:
			return false
	var q := ListaFiguras._plano(texto)
	if q == "":
		return true
	if q.is_valid_int() and q.length() == 4:
		return int(q) >= desde and int(q) <= hasta
	return ListaFiguras._plano(str(g.get("gobernante", ""))).contains(q)


static func _hallados(pe: PantallaEscenarios, lista: VBoxContainer) -> void:
	var n := 0
	for e in Epoca.indice().get("epocas", []):
		var paquete: Dictionary = {}
		for g in e.get("gobiernos", []):
			if not coincide(g, busqueda, decada):
				continue
			if paquete.is_empty():
				paquete = Epoca.cargar(str(e.get("id", "")))
			lista.add_child(_tarjeta_gobierno(pe, paquete, g))
			n += 1
	if n == 0:
		lista.add_child(Tema.etiqueta(pe.tr("Ningún gobierno coincide con la búsqueda."), 13, Tema.TEXTO_SUAVE))


static func duracion_real(desde: Variant, hasta: Variant) -> String:
	## Cuánto duró el gobierno: días, meses o años (una cifra).
	var a := str(desde)
	var b := str(hasta)
	if not EscenarioCalendario.fecha_valida(a) or not EscenarioCalendario.fecha_valida(b):
		return ""
	var dias := maxi(1, EscenarioCalendario.dias(b) - EscenarioCalendario.dias(a))
	if dias < 60:
		return Idioma.t("duró 1 día") if dias == 1 else Idioma.t("duró %d días") % dias
	if dias < 730:
		return Idioma.t("duró %d meses") % roundi(float(dias) / 30.44)
	return Idioma.t("duró %d años") % roundi(float(dias) / 365.25)


static func modos_texto(paquete: Dictionary, gid: String) -> String:
	## «Jugar como el gobernante · Enfrentar al rival real · N figuras» según lo que ofrece el gobierno (sin armar el escenario).
	var g := Epoca.gobierno(paquete, gid)
	var partes: Array[String] = []
	if bool((g.get("gobernante", {}) as Dictionary).get("real", false)):
		partes.append(Idioma.t("jugar como el gobernante"))
	if g.get("eleccion") is Dictionary and str((g["eleccion"] as Dictionary).get("fecha", "")) != "":
		partes.append(Idioma.t("enfrentar al presidente real"))
	var nf := EpocaFiguras.de_gobierno(gid).size()
	if nf > 0:
		partes.append(Idioma.t("1 figura") if nf == 1 else Idioma.t("%d figuras") % nf)
	return " · ".join(partes)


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
	var dur := duracion_real(g.get("desde"), g.get("hasta"))
	v.add_child(Tema.etiqueta(pe.tr("%s a %s · %d bandos · %d hechos de la época") % [_anio(g.get("desde")), _anio(g.get("hasta")), int(g.get("bandos", 0)), int(g.get("eventos", 0))] + (" · " + dur if dur != "" else ""), 11, Tema.TEXTO_SUAVE))
	var ofrece := modos_texto(paquete, gid)
	var dif := DificultadEscenario.de_gobierno(gid)
	if dif != "":
		ofrece = dif + (" · " + ofrece if ofrece != "" else "")
	if ofrece != "":
		var mt := Tema.etiqueta(ofrece.left(1).to_upper() + ofrece.substr(1), 11, Tema.CREMA)
		mt.name = "Modos"
		v.add_child(mt)
	var fila := HBoxContainer.new()
	fila.add_theme_constant_override("separation", 6)
	var j := Tema.boton(pe.tr("Jugar"), Tema.ORO, Tema.TINTA, 14, 44)
	j.name = "Jugar"
	j.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	j.pressed.connect(func() -> void: jugar_gobierno(pe, pe.datos, paquete, gid, func(c: Dictionary) -> void: pe.jugar.emit(c), pe.avisar))
	fila.add_child(j)
	var ed := Tema.boton_secundario(pe.tr("Editar una copia"), Tema.CREMA, 44)
	ed.name = "Editar"
	ed.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	ed.pressed.connect(func() -> void: pe.editar.emit(AlmacenEscenarios.copia(Epoca.a_escenario(pe.datos, paquete, gid)), "nuevo"))
	fila.add_child(ed)
	var cm := Tema.boton_secundario(pe.tr("Compartir"), Tema.CREMA, 44)  # R2-editor: código corto, archivo y ficha también para las épocas
	cm.name = "Compartir"
	cm.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	cm.pressed.connect(func() -> void:
		var esc := Epoca.a_escenario(pe.datos, paquete, gid)
		CompartirEscenario.hoja(pe, esc, Escenario.errores(esc, pe.datos).is_empty(), "epocas"))
	fila.add_child(cm)
	v.add_child(fila)
	return panel


static func jugar_gobierno(padre: Control, datos: Dictionary, paquete: Dictionary, gid: String, al_elegir: Callable, avisar: Callable) -> void:
	## «Jugar» un gobierno de la época: arma su escenario y abre sobre `padre` la hoja «¿Desde dónde quieres jugar?» (HojaInicio, con los
	## modos «Jugar como» y «Enfrentar al presidente real»); `al_elegir` recibe la copia elegida. Lo usan la lista de gobiernos y
	## «Jugar el gobierno siguiente» de la pantalla final (PantallaFin): las dos entradas arman la partida igual.
	var esc := Epoca.a_escenario(datos, paquete, gid)
	if not Escenario.errores(esc, datos).is_empty():
		avisar.call(padre.tr("Este gobierno no se pudo armar como escenario. Prueba con «Editar una copia» para ver qué falta."))
		return
	var modos := EpocaModos.info(datos, paquete, gid, esc)
	modos[EpocaFiguras.CLAVE] = EpocaFiguras.opciones(datos, paquete, gid, esc)  # «Jugar como…» otras figuras fallecidas (ListaFiguras)
	HojaInicio.abrir(padre, esc, al_elegir, modos)  # la época sugiere el gobierno; también los modos «Jugar como» y «Enfrentar al presidente real»


static func jugar_figura(pe: PantallaEscenarios, gid: String, fid: String) -> void:
	## «Personajes»: juega la figura `fid` en el gobierno `gid` (desde la campaña, EpocaFiguras.con_figura).
	var paquete := Epoca.epoca_de(gid)
	var esc := Epoca.a_escenario(pe.datos, paquete, gid)
	for o in EpocaFiguras.opciones(pe.datos, paquete, gid, esc):
		if String(o["figura"]) == fid and Escenario.errores(esc, pe.datos).is_empty():
			pe.jugar.emit(EpocaFiguras.con_figura(esc, o))
			return
	pe.avisar(pe.tr("Este gobierno no se pudo armar como escenario. Prueba con «Editar una copia» para ver qué falta."))
