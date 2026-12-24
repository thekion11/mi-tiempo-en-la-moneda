class_name ListaFiguras
extends RefCounted
## «Jugar como…» con cualquier figura política fallecida de la época (docs/EPOCAS.md «Figuras»; dueño, 22-dic-2026: «la idea es tambien
## poder ser cualquier politico ya fallecido»). Dos vistas, solo presentación (los datos y la copia del escenario son de EpocaFiguras):
## - `abrir`: desde la hoja «Jugar» de un gobierno (HojaInicio), las figuras de ese gobierno agrupadas por tipo de cargo, con buscador si son
##   muchas; al tocar una, su ficha (años, cargo de partida, partido, reseña, fuente y rival real) y «Jugar como …».
## - `explorar`: «Personajes» de la pestaña «Épocas», todas las figuras por época; la ficha ofrece cada gobierno donde se puede jugar.
## Filas de 52 px o más, ancho que se ajusta a 390 px (las palabras pasan a otra línea). Los nombres van tal cual; el resto, con Idioma.t.

const UMBRAL_BUSCADOR := 8  # con más figuras que esto, la lista trae buscador
const ALTO_FILA := 56.0


static func _capa(padre: Control, nombre: String) -> Array:
	## [capa, contenedor de la lista] a pantalla completa (opaca, como HojaInicio); Atrás la cierra.
	var capa := ColorRect.new()
	capa.name = nombre
	capa.color = Tema.OCEANO
	capa.set_anchors_preset(Control.PRESET_FULL_RECT)
	capa.set_meta("atras", capa.queue_free)
	padre.add_child(capa)
	var mc := MarginContainer.new()
	mc.set_anchors_preset(Control.PRESET_FULL_RECT)
	for lado in ["left", "right"]:
		mc.add_theme_constant_override("margin_" + lado, 20)
	mc.add_theme_constant_override("margin_top", roundi(Tema.margen_superior(40.0)))
	mc.add_theme_constant_override("margin_bottom", 20)
	capa.add_child(mc)
	var sc := ScrollContainer.new()
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	mc.add_child(sc)
	var c := VBoxContainer.new()
	c.name = "Contenido"
	c.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	c.add_theme_constant_override("separation", 10)
	sc.add_child(c)
	return [capa, c]


static func _vaciar(c: Control) -> void:
	for h in c.get_children():
		c.remove_child(h)
		h.queue_free()


static func _etiqueta_tipo(tipo: String) -> String:
	for t in EpocaFiguras.tipos():
		if String(t[0]) == tipo:
			return Idioma.t(String(t[1]))
	return tipo


static func _fila(texto: String, nombre_nodo: String, al_tocar: Callable) -> Button:
	var b := Tema.boton(texto, Tema.PANEL, Tema.TEXTO, 13, ALTO_FILA)
	b.name = nombre_nodo
	b.alignment = HORIZONTAL_ALIGNMENT_LEFT
	b.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b.custom_minimum_size.x = 0.0
	Tema.estilo_tarjeta(b)
	b.pressed.connect(al_tocar)
	return b


static func _texto_wrap(t: String, tam: int, color: Color, nombre_nodo := "") -> Label:
	var l := Tema.etiqueta(t, tam, color)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	if nombre_nodo != "":
		l.name = nombre_nodo
	return l


static func coincide(f: Dictionary, filtro: String) -> bool:
	## Búsqueda sin mayúsculas ni tildes en el nombre, el cargo y el partido.
	var q := _plano(filtro)
	return q == "" or _plano("%s %s %s" % [f.get("nombre", ""), f.get("cargo", ""), f.get("partido_nombre", "")]).contains(q)


static func _plano(t: String) -> String:
	var s := t.to_lower().strip_edges()
	for par in [["á", "a"], ["é", "e"], ["í", "i"], ["ó", "o"], ["ú", "u"], ["ü", "u"], ["ñ", "n"]]:
		s = s.replace(par[0], par[1])
	return s


static func abrir(padre: Control, esc: Dictionary, opciones: Array, al_elegir: Callable) -> Control:
	## Lista de las figuras del gobierno (EpocaFiguras.opciones); al elegir una y confirmar, llama a `al_elegir` con la copia del escenario
	## (EpocaFiguras.con_figura) y se cierra.
	var par := _capa(padre, "ListaFiguras")
	var capa: ColorRect = par[0]
	var c: VBoxContainer = par[1]
	var estado := {"filtro": ""}
	var lista := VBoxContainer.new()
	lista.name = "Figuras"
	lista.add_theme_constant_override("separation", 8)
	capa.tree_exited.connect(func() -> void: estado.clear())  # rompe el ciclo estado -> lambda -> estado al cerrar (si no, el script queda vivo)
	estado["llenar"] = func() -> void:  # en el diccionario: una lambda no se ve a sí misma por su variable
		_vaciar(lista)
		var tipo := ""
		var n := 0
		for o in opciones:
			if not coincide(o, String(estado["filtro"])):
				continue
			if String(o["tipo"]) != tipo:
				tipo = String(o["tipo"])
				lista.add_child(Tema.etiqueta(_etiqueta_tipo(tipo), 12, Tema.ORO, false, 600))
			n += 1
			lista.add_child(_fila("%s (%s)\n%s · %s" % [o["nombre"], EpocaFiguras.vida(o), Idioma.t(String(o["cargo"])), o["partido_nombre"]], "Figura_" + String(o["figura"]),  # i18n: no (nombre del nodo)
				func() -> void: _detalle(c, capa, esc, o, al_elegir, func() -> void: _lista(c, capa, esc, opciones, lista, estado))))
		if n == 0:
			lista.add_child(Tema.etiqueta("Ninguna figura coincide con la búsqueda.", 12, Tema.TEXTO_SUAVE))
	_lista(c, capa, esc, opciones, lista, estado)
	return capa


static func _lista(c: VBoxContainer, capa: Control, esc: Dictionary, opciones: Array, lista: VBoxContainer, estado: Dictionary) -> void:
	if lista.get_parent() != null:
		lista.get_parent().remove_child(lista)
	_vaciar(c)
	c.add_child(Tema.etiqueta("Jugar como…", 20, Tema.TEXTO, true))
	c.add_child(Tema.etiqueta(Idioma.t(str(esc.get("titulo", ""))), 14, Tema.ORO, true))
	c.add_child(_texto_wrap(Idioma.t("Políticos de la época que murieron hace más de 5 años. Empiezas en la campaña, en su partido y con su nombre: lo que hagas es ficción."), 11, Tema.TEXTO_SUAVE))
	if opciones.size() > UMBRAL_BUSCADOR:
		var buscar := Tema.campo(Idioma.t("Buscar por nombre, cargo o partido"), 40, String(estado["filtro"]))
		buscar.name = "BuscarFigura"
		buscar.text_changed.connect(func(t: String) -> void:
			estado["filtro"] = t
			(estado["llenar"] as Callable).call())
		c.add_child(buscar)
	c.add_child(lista)
	(estado["llenar"] as Callable).call()
	var volver := Tema.boton("Volver", Tema.OCEANO.lightened(0.14), Tema.TEXTO, 14, 48)
	volver.name = "VolverFiguras"
	volver.pressed.connect(capa.queue_free)
	c.add_child(volver)


static func _detalle(c: VBoxContainer, capa: Control, esc: Dictionary, o: Dictionary, al_elegir: Callable, volver_a: Callable) -> void:
	## Ficha de una figura: quién fue y con qué empieza la partida.
	_vaciar(c)
	c.add_child(_texto_wrap(String(o["nombre"]), 20, Tema.TEXTO, "NombreFigura"))
	c.add_child(Tema.etiqueta("%s · %s" % [EpocaFiguras.vida(o), Idioma.t(str(esc.get("titulo", "")))], 12, Tema.ORO, false, 600))
	c.add_child(_texto_wrap(Idioma.t("Empiezas como: %s") % String(o["cargo"]), 13, Tema.TEXTO, "CargoFigura"))
	c.add_child(_texto_wrap(Idioma.t("Partido: %s") % Idioma.t(String(o.get("partido_nombre", ""))), 13, Tema.TEXTO))
	c.add_child(_texto_wrap(String(o["resena"]), 13, Tema.CREMA, "ResenaFigura"))
	if o.get("rival") is Dictionary:
		c.add_child(_texto_wrap(Idioma.t("En la campaña te mides con %s, quien ganó en la historia real.") % String((o["rival"] as Dictionary)["nombre"]), 12, Tema.TEXTO_SUAVE))
	c.add_child(_texto_wrap(Idioma.t("Fuente: %s") % TextosEpoca.fuente(String(o.get("fuente", ""))), 11, Tema.TEXTO_SUAVE, "FuenteFigura"))
	c.add_child(_texto_wrap(Idioma.t("Personaje histórico: lo que hagas es ficción. Cifras ilustrativas."), 11, Tema.TEXTO_SUAVE))
	var jugar := Tema.boton(Idioma.t("Jugar como %s") % String(o["nombre"]), Tema.ORO, Tema.TINTA, 15, 52)
	jugar.name = "JugarFigura"
	jugar.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	jugar.custom_minimum_size.x = 0.0
	jugar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	jugar.pressed.connect(func() -> void:
		capa.queue_free()
		al_elegir.call(EpocaFiguras.con_figura(esc, o)))
	c.add_child(jugar)
	var volver := Tema.boton_secundario(Idioma.t("Volver a la lista"), Tema.CREMA, 48)
	volver.name = "VolverALista"
	volver.pressed.connect(volver_a)
	c.add_child(volver)
	if Disposicion.escritorio:
		jugar.grab_focus.call_deferred()


static func explorar(padre: Control, al_jugar: Callable) -> Control:
	## «Personajes»: todas las figuras por época (EpocaFiguras.por_epoca). En la ficha, cada gobierno donde se puede jugar; al tocar uno,
	## llama a `al_jugar(gobierno, figura)` y se cierra.
	var par := _capa(padre, "Personajes")  # i18n: no (nombre de nodo)
	var capa: ColorRect = par[0]
	var c: VBoxContainer = par[1]
	var grupos := EpocaFiguras.por_epoca()
	var estado := {"filtro": ""}
	var lista := VBoxContainer.new()
	lista.name = "Figuras"
	lista.add_theme_constant_override("separation", 8)
	capa.tree_exited.connect(func() -> void: estado.clear())
	estado["llenar"] = func() -> void:
		_vaciar(lista)
		for gr in grupos:
			var visibles: Array = (gr["figuras"] as Array).filter(func(f: Dictionary) -> bool: return coincide(f, String(estado["filtro"])))
			if visibles.is_empty():
				continue
			lista.add_child(Tema.etiqueta(Idioma.t(String(gr["epoca"]["titulo"])), 13, Tema.ORO, true))
			for f in visibles:
				lista.add_child(_fila("%s (%s)\n%s" % [f["nombre"], EpocaFiguras.vida(f), Idioma.t(String((f["jugable"] as Array)[0]["cargo"]))], "Figura_" + String(f["figura"]),  # i18n: no (nombre del nodo)
					func() -> void: _detalle_explorar(c, capa, f, al_jugar, func() -> void: _cabecera_explorar(c, capa, lista, estado))))
	_cabecera_explorar(c, capa, lista, estado)
	return capa


static func _cabecera_explorar(c: VBoxContainer, capa: Control, lista: VBoxContainer, estado: Dictionary) -> void:
	if lista.get_parent() != null:
		lista.get_parent().remove_child(lista)
	_vaciar(c)
	c.add_child(Tema.etiqueta("Personajes de la historia", 20, Tema.TEXTO, true))
	c.add_child(_texto_wrap(Idioma.t("Candidatos, ministros, parlamentarios, alcaldes y dirigentes que murieron hace más de 5 años, cada uno con su fuente. Elige uno y el gobierno donde quieres jugarlo."), 11, Tema.TEXTO_SUAVE))
	var buscar := Tema.campo(Idioma.t("Buscar por nombre o cargo"), 40, String(estado["filtro"]))
	buscar.name = "BuscarFigura"
	buscar.text_changed.connect(func(t: String) -> void:
		estado["filtro"] = t
		(estado["llenar"] as Callable).call())
	c.add_child(buscar)
	c.add_child(lista)
	(estado["llenar"] as Callable).call()
	var volver := Tema.boton("Volver", Tema.OCEANO.lightened(0.14), Tema.TEXTO, 14, 48)
	volver.name = "VolverFiguras"
	volver.pressed.connect(capa.queue_free)
	c.add_child(volver)


static func _detalle_explorar(c: VBoxContainer, capa: Control, f: Dictionary, al_jugar: Callable, volver_a: Callable) -> void:
	_vaciar(c)
	c.add_child(_texto_wrap(String(f["nombre"]), 20, Tema.TEXTO, "NombreFigura"))
	c.add_child(Tema.etiqueta(EpocaFiguras.vida(f), 12, Tema.ORO, false, 600))
	c.add_child(_texto_wrap(String(f["resena"]), 13, Tema.CREMA, "ResenaFigura"))
	c.add_child(_texto_wrap(Idioma.t("Fuente: %s") % TextosEpoca.fuente(String(f.get("fuente", ""))), 11, Tema.TEXTO_SUAVE, "FuenteFigura"))
	c.add_child(Tema.etiqueta("Dónde puedes jugarlo", 13, Tema.ORO, true))
	for j in f["jugable"]:
		var b := _fila("%s (%s)\n%s" % [j["gobernante"], String(j["desde"]).left(4), Idioma.t(String(j["cargo"]))], "Jugar_" + String(j["gobierno"]), func() -> void:  # i18n: no (nombre del nodo)
			capa.queue_free()
			al_jugar.call(String(j["gobierno"]), String(f["figura"])))
		c.add_child(b)
	var volver := Tema.boton_secundario(Idioma.t("Volver a la lista"), Tema.CREMA, 48)
	volver.name = "VolverALista"
	volver.pressed.connect(volver_a)
	c.add_child(volver)
