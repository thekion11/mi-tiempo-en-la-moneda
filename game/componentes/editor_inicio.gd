class_name EditorInicio
extends RefCounted
## Pestaña General del editor de escenarios (§FD, Fase 4; dueño, 22-dic-2026: «el jugador elige: campaña o directo en el gobierno»):
## selector «Empieza en campaña» / «Empieza en el gobierno» y, en el gobierno, la bancada propia en el Congreso (senadores y diputados).
## Escribe en el escenario solo lo que cambia: sin «inicio» es campaña, y sin «bancada_propia» el Congreso sale de la elección conjunta
## de la 1ª vuelta (sim/inicio_escenario.gd). La bancada cabe en lo que dejan libre los partidos del escenario.

const OPCIONES := [["campana", "Empieza en campaña"], ["gobierno", "Empieza en el gobierno"]]


static func construir(ed: Control, escenario: Dictionary, al_cambiar: Callable) -> void:
	## Agrega el selector al cuerpo del editor (`ed.cuerpo`, o `ed._cuerpo`), escribe en `escenario` y llama a `al_cambiar` en cada cambio.
	var cuerpo: Variant = ed.get("cuerpo")
	if not (cuerpo is VBoxContainer):
		cuerpo = ed.get("_cuerpo")
	if not (cuerpo is VBoxContainer):
		return
	var caja := VBoxContainer.new()
	caja.name = "EditorInicio"
	caja.add_theme_constant_override("separation", 8)
	(cuerpo as VBoxContainer).add_child(caja)
	_armar(caja, ed, escenario, al_cambiar)


static func libres(ed: Control, escenario: Dictionary) -> Dictionary:
	## {senadores, diputados} que dejan libres los partidos del escenario (lo más que puede tener tu bancada).
	var hc: Dictionary = EscenarioCamaras.datos_con(ed.get("datos"), escenario)["leyes"]["hemiciclo"] if ed.get("datos") is Dictionary else {}  # las cámaras de la época, si las trae
	var sen := int(hc.get("total_senadores", 0))
	var dip := int(hc.get("total_diputados", 0))
	var partidos: Array = ed.call("catalogo") if ed.has_method("catalogo") else []
	for p in partidos:
		sen -= int(p.get("escanos_senado", 0))
		dip -= int(p.get("escanos_camara", 0))
	var b: Dictionary = escenario.get("bancada_propia", {}) if escenario.get("bancada_propia") is Dictionary else {}
	return {"senadores": maxi(maxi(0, sen), int(b.get("senadores", 0))), "diputados": maxi(maxi(0, dip), int(b.get("diputados", 0)))}


static func poner_inicio(escenario: Dictionary, inicio: String) -> void:
	## «campana» borra el campo (es lo de siempre) y la bancada propia, que solo sirve al empezar en el gobierno.
	if inicio == "gobierno":
		escenario["inicio"] = "gobierno"
	else:
		escenario.erase("inicio")
		escenario.erase("bancada_propia")


static func _armar(caja: VBoxContainer, ed: Control, escenario: Dictionary, al_cambiar: Callable) -> void:
	for h in caja.get_children():
		caja.remove_child(h)
		h.queue_free()
	var rehacer := func() -> void:
		al_cambiar.call()
		_armar(caja, ed, escenario, al_cambiar)
	var gobierno := InicioEscenario.es_gobierno(escenario)
	caja.add_child(Tema.etiqueta("Cómo empieza la partida", 12, Tema.TEXTO_SUAVE))
	var fila := HBoxContainer.new()
	fila.add_theme_constant_override("separation", 4)
	for op in OPCIONES:
		var b := Tema.boton_secundario(String(op[1]), Tema.CREMA, 44)
		b.name = "Inicio_" + String(op[0])
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.custom_minimum_size.x = 0.0
		b.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		var activa: bool = gobierno == (String(op[0]) == "gobierno")
		Tema.colorear(b, Tema.ORO if activa else Color(Tema.PANEL, 0.78), Tema.TINTA if activa else Tema.CREMA, 14, Color("#2A6290"), 1)
		b.pressed.connect(func() -> void:
			if activa:
				return
			poner_inicio(escenario, String(op[0]))
			rehacer.call())
		fila.add_child(b)
	caja.add_child(fila)
	var nota := Tema.etiqueta("La partida empieza en la primera semana de gobierno, como si acabaras de ganar la elección: nombras a tu gabinete y gobiernas." if gobierno
			else "La partida empieza antes de la elección, con la etapa previa y la campaña.", 11, Tema.TEXTO_SUAVE)
	nota.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	caja.add_child(nota)
	if gobierno:
		_bancada(caja, ed, escenario, rehacer)


static func _bancada(caja: VBoxContainer, ed: Control, escenario: Dictionary, rehacer: Callable) -> void:
	caja.add_child(Tema.etiqueta("Tu bancada en el Congreso", 12, Tema.TEXTO_SUAVE))
	var fija: bool = escenario.get("bancada_propia") is Dictionary
	if not fija:
		var t := Tema.etiqueta("Sin fijarla, tu bancada sale de la elección parlamentaria, con tu aprobación en cada región. Usa + para fijarla.", 11, Tema.TEXTO_SUAVE)
		t.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		caja.add_child(t)
	var tope := libres(ed, escenario)
	for par in [["senadores", "Senadores"], ["diputados", "Diputados"]]:
		var campo := String(par[0])
		var valor := int((escenario["bancada_propia"] as Dictionary).get(campo, 0)) if fija else 0
		var fila := HBoxContainer.new()
		fila.name = "Bancada_" + campo
		fila.add_theme_constant_override("separation", 8)
		var et := Tema.etiqueta("%s: %s" % [Idioma.t(String(par[1])), str(valor) if fija else "—"], 14, Tema.TEXTO, false, 600)
		et.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		et.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		fila.add_child(et)
		for paso in [-1, 1]:
			var b := Tema.boton_secundario("−" if paso < 0 else "+", Tema.CREMA, 44)
			b.name = "Menos" if paso < 0 else "Mas"
			b.custom_minimum_size = Vector2(52, 44)
			b.accessibility_name = Idioma.t("Quitar uno") if paso < 0 else Idioma.t("Sumar uno")
			b.pressed.connect(func() -> void:
				var bp: Dictionary = escenario.get("bancada_propia", {}) if escenario.get("bancada_propia") is Dictionary else {"senadores": 0, "diputados": 0}
				bp[campo] = clampi(int(bp.get(campo, 0)) + int(paso), 0, int(tope[campo]))
				escenario["bancada_propia"] = bp
				rehacer.call())
			fila.add_child(b)
		caja.add_child(fila)
	caja.add_child(Tema.etiqueta(Idioma.t("Caben hasta %d senadores y %d diputados: el resto es de los partidos.") % [int(tope["senadores"]), int(tope["diputados"])], 11, Tema.TEXTO_SUAVE))
	if ed is PantallaEditorEscenario:  # escaños que no caben (partidos más tu bancada), en rojo y con qué hacer
		var avisos := VBoxContainer.new()
		caja.add_child(avisos)
		EditorCongreso.poner_avisos(ed as PantallaEditorEscenario, avisos)
	if fija:
		var quitar := Tema.boton_secundario("Que la elija la elección", Tema.CREMA, 44)
		quitar.name = "BancadaEleccion"
		quitar.pressed.connect(func() -> void:
			escenario.erase("bancada_propia")
			rehacer.call())
		caja.add_child(quitar)
