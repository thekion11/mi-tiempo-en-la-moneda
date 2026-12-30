class_name HojaInicio
extends RefCounted
## Dónde empieza la partida, elegido por el jugador en cada partida (§FD; dueño, 22-dic-2026: un escenario puede empezar directo en el
## gobierno «pero uno decide»). Al tocar «Jugar» en una tarjeta de escenario (Del juego, Míos, Importados y los gobiernos de Épocas) se
## abre esta hoja con «Jugar desde la campaña» y «Jugar desde el gobierno»; el `inicio` del escenario sale marcado como sugerencia del autor.
## La elección se escribe en la copia del escenario que viaja en partido.escenario (con EditorInicio.poner_inicio), así el guardado, el
## replay, la instantánea, «Volver a jugar» y los logros de escenario la ven sin nada nuevo. Solo presentación: no toca sim/.

const OPCIONES := [
	["campana", "Jugar desde la campaña", "Empiezas antes de la elección: etapa previa, campaña y votación. Si ganas, gobiernas."],
	["gobierno", "Jugar desde el gobierno", "Empiezas en la primera semana de gobierno, como si acabaras de ganar: nombras a tu gabinete y gobiernas."],
]


static func sugerido(esc: Variant) -> String:
	## El inicio que trae el escenario («campana» si no dice nada).
	return "gobierno" if InicioEscenario.es_gobierno(esc) else "campana"


static func con_memoria(esc: Variant) -> bool:
	## true si el escenario trae hechos de memoria (EscenarioEventos `memoria`: derechos humanos, matanzas) o se mide por legitimidad
	## (el régimen militar): la hoja avisa antes de jugar.
	if not Escenario.hay(esc):
		return false
	if EscenarioLegitimidad.hay(esc):
		return true
	var evs: Variant = (esc as Dictionary).get("eventos", [])
	return evs is Array and (evs as Array).any(func(ev: Variant) -> bool: return ev is Dictionary and bool(ev.get("memoria", false)))


static func que_cambia(esc: Variant) -> String:
	## «Sin Congreso · inflación media de 20 % · se mide por legitimidad · mandato desde el 11 de septiembre de 1973»: lo que cambia frente a la partida de
	## hoy, en una línea ("" si nada de eso cambia). Solo lee el escenario.
	if not Escenario.hay(esc):
		return ""
	var e: Dictionary = esc
	var partes: Array[String] = []
	if EscenarioCamaras.es_sin(e):
		partes.append(Idioma.t("sin Congreso: se gobierna por decreto"))
	elif e.get(EscenarioCamaras.CAMPO) is Dictionary:
		partes.append(Idioma.t("Senado de %d y Cámara de %d") % [int(e["congreso"].get("senadores", 0)), int(e["congreso"].get("diputados", 0))])
	var inf: Variant = (e.get("economia", {}) as Dictionary).get("indicadores", {}).get("inflacion") if e.get("economia") is Dictionary and e["economia"].get("indicadores") is Dictionary else null
	if inf is Dictionary and inf.has("media"):
		partes.append(Idioma.t("inflación media de %s %%") % Tema.dec(float(inf["media"])))
	if EscenarioLegitimidad.hay(e):
		partes.append(Idioma.t("se mide por legitimidad"))
	if EscenarioCalendario.hay(e):
		partes.append(Idioma.t("mandato desde el %s") % HojaMemoria.fecha(String(e["calendario"].get("inicio_mandato", ""))))  # revisión 0.10.0: antes la fecha cruda (1990-03-11)
	if e.get("bancada_propia") is Dictionary and InicioEscenario.es_gobierno(e):
		partes.append(Idioma.t("tu bancada: %d senadores y %d diputados") % [int(e["bancada_propia"].get("senadores", 0)), int(e["bancada_propia"].get("diputados", 0))])
	if partes.is_empty():
		return ""
	var t := " · ".join(partes)
	return t.left(1).to_upper() + t.substr(1)


static func con_inicio(esc: Dictionary, inicio: String) -> Dictionary:
	## Copia del escenario que empieza donde eligió el jugador. Si eligió lo sugerido, la copia es idéntica al escenario; si eligió la
	## campaña en un escenario de gobierno, se va también la bancada propia (solo sirve al empezar en el gobierno).
	var c := esc.duplicate(true)
	if inicio in ["campana", "gobierno"] and inicio != sugerido(esc):
		EditorInicio.poner_inicio(c, inicio)
	return c


static func _modos(c: VBoxContainer, capa: Control, esc: Dictionary, modos: Dictionary, al_elegir: Callable) -> void:
	## Modos de la época (§FD; dueño: «asi puedes ganarle al presidente real de la epoca y cambiar la historia o poder usar personajes reales
	## muertos»): «Jugar como» el gobernante (desde el gobierno, en su partido) y «Enfrentar al presidente real» (desde la campaña, solo con
	## la fecha de la elección real). `modos` es EpocaModos.info; cada botón juega la copia de EpocaModos.con_modo.
	var jc: Dictionary = modos.get(EpocaModos.JUGAR_COMO, {})
	var en: Dictionary = modos.get(EpocaModos.ENFRENTAR, {})
	var figs: Array = modos.get(EpocaFiguras.CLAVE, [])  # otras figuras fallecidas de la época (EpocaFiguras.opciones; ListaFiguras)
	if jc.is_empty() and en.is_empty() and figs.is_empty():
		return
	c.add_child(Tema.etiqueta("Modos de la época", 13, Tema.ORO, true))
	var filas: Array = []
	if not jc.is_empty():
		var nom := String(jc.get("nombre", ""))
		filas.append([EpocaModos.JUGAR_COMO, Idioma.t("Jugar como %s") % nom if nom != "" else Idioma.t("Jugar en el papel de quien gobernaba"),
			(Idioma.t("Empiezas en la primera semana de su gobierno, en su partido (%s). Sus decisiones ahora son tuyas: puedes cambiar la historia.") if nom != ""
			else Idioma.t("Empiezas en la primera semana de ese gobierno, en su partido (%s), con tu propio nombre: el juego solo nombra a personas fallecidas hace al menos 5 años.")) % AvisoTextos.sin_parentesis(Idioma.t(String(jc.get("partido_nombre", ""))))])
	if not en.is_empty():
		var txt := Idioma.t("Empiezas en la campaña y tu rival es %s (%s). Si ganas la elección, cambias la historia.") % [TextosEpoca.nombre(String(en.get("nombre", ""))), AvisoTextos.sin_parentesis(Idioma.t(String(en.get("partido_nombre", ""))))]  # un nombre o «la candidatura que ganó la elección real»
		if bool(en.get("congreso", false)):  # 1946, 1952, 1958 y 1970 (tools/epocas_elecciones.json): dicho con honestidad
			txt += " " + Idioma.t("En la elección real nadie sacó mayoría absoluta y el Congreso Pleno eligió entre las dos primeras mayorías; aquí decide tu votación.")
		filas.append([EpocaModos.ENFRENTAR, Idioma.t("Enfrentar al presidente real"), txt])
	for f in filas:
		var b := Tema.boton_secundario(String(f[1]), Tema.ORO, 52)
		b.name = "Modo_" + String(f[0])
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.custom_minimum_size.x = 0.0
		b.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		b.pressed.connect(func() -> void:
			capa.queue_free()
			al_elegir.call(EpocaModos.con_modo(esc, String(f[0]), modos)))
		c.add_child(b)
		var d := Tema.etiqueta(String(f[2]), 11, Tema.TEXTO_SUAVE)
		d.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		c.add_child(d)
	if not figs.is_empty():
		var bf := Tema.boton_secundario(Idioma.t("Jugar como otra figura de la época (%d)") % figs.size(), Tema.ORO, 52)
		bf.name = "Modo_figuras"
		bf.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		bf.custom_minimum_size.x = 0.0
		bf.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		bf.pressed.connect(func() -> void: ListaFiguras.abrir(capa, esc, figs, func(copia: Dictionary) -> void:
			capa.queue_free()
			al_elegir.call(copia)))
		c.add_child(bf)
		c.add_child(Tema.etiqueta("Alguien de ese tiempo con candidatura, ministerio, escaño, alcaldía o cargo en su partido, desde la campaña.", 11, Tema.TEXTO_SUAVE))
	c.add_child(Tema.etiqueta("Juego libre", 13, Tema.ORO, true))


static func abrir(padre: Control, esc: Dictionary, al_elegir: Callable, modos: Dictionary = {}) -> Control:
	## Hoja sobre `padre`; al elegir llama a `al_elegir` con la copia del escenario (con_inicio, o con el modo de la época: _modos) y se
	## cierra. Atrás o «Cancelar» la cierran. `modos` (EpocaModos.info) solo lo pasan los gobiernos de la pestaña «Épocas».
	var capa := ColorRect.new()
	capa.name = "HojaInicio"
	capa.color = Tema.OCEANO  # opaca: con 0,97 la lista de abajo se veía como un fantasma detrás de los textos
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
	c.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	c.add_theme_constant_override("separation", 10)
	sc.add_child(c)
	c.add_child(Tema.etiqueta("¿Desde dónde quieres jugar?", 20, Tema.TEXTO, true))
	c.add_child(Tema.etiqueta(Idioma.t(str(esc.get("titulo", ""))), 14, Tema.ORO, true))
	if con_memoria(esc):  # R1-dictadura: aviso de contexto antes de jugar 1973-1990 y los gobiernos con matanzas
		var av := Tema.etiqueta("Incluye hechos de violaciones de derechos humanos, contados como memoria y con fuente.", 12, Tema.CREMA)
		av.name = "AvisoContexto"
		av.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		c.add_child(av)
	var cambia := que_cambia(esc)  # R2-editor: una línea con lo que distingue la época o el escenario
	if cambia != "":
		var qc := Tema.etiqueta(cambia, 12, Tema.TEXTO_SUAVE)
		qc.name = "QueCambia"
		qc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		c.add_child(qc)
	var antes := c.get_child_count()
	_modos(c, capa, esc, modos, al_elegir)
	var dil := DilemaEntrada.tarjeta(esc, func() -> void:  # §C5-4: la primera decisión del escenario, y entrar directo a ella
		capa.queue_free()
		FlujoEscenarios.directo = true
		al_elegir.call(con_inicio(esc, "gobierno")))
	if dil != null:
		c.add_child(dil)
	var con_modos := c.get_child_count() > antes  # en las épocas los modos van primero: el juego libre no se destaca en dorado
	var sug := sugerido(esc)
	var primero: Button = null
	for op in OPCIONES:
		var id := String(op[0])
		var marcado := id == sug
		var caja := VBoxContainer.new()
		caja.add_theme_constant_override("separation", 4)
		if marcado:
			caja.add_child(Tema.etiqueta("Sugerencia del autor", 11, Tema.TEXTO_SUAVE if con_modos else Tema.ORO, false, 600))
		var b := Tema.boton(String(op[1]), Tema.ORO, Tema.TINTA, 15, 52) if marcado and not con_modos else Tema.boton_secundario(String(op[1]), Tema.CREMA, 52)
		b.name = "JugarDesde_" + id
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.custom_minimum_size.x = 0.0
		b.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		b.pressed.connect(func() -> void:
			capa.queue_free()
			al_elegir.call(con_inicio(esc, id)))
		caja.add_child(b)
		if marcado:
			primero = b
		caja.add_child(Tema.etiqueta(String(op[2]), 11, Tema.TEXTO_SUAVE))
		c.add_child(caja)
	var cerrar := Tema.boton("Cancelar", Tema.OCEANO.lightened(0.14), Tema.TEXTO, 14, 48)
	cerrar.name = "CancelarInicio"
	cerrar.pressed.connect(capa.queue_free)
	c.add_child(cerrar)
	if dil != null:
		primero = dil.find_child("DecidirYa", true, false) as Button
	if Disposicion.escritorio and primero != null:  # con teclado, Enter elige la sugerencia
		primero.grab_focus.call_deferred()
	return capa
