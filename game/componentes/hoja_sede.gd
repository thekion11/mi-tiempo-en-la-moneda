class_name HojaSede
extends Control
## Ser sede (docs/VITRINA.md › «Ser sede», 27-dic-2026): la carpeta de candidatura como carta interactiva, con el mismo formato que la
## hoja de la reforma de reelección. Eliges el tipo de sede y una opción por pregunta (recintos, villa, dónde se compite y quién paga);
## la hoja muestra lo que cuesta y qué tan probable es ganar, y «Presentar la candidatura» llama a MotorVitrina.postular. El resultado
## llega a las pocas semanas como evento. Solo presentación.

var motor: MotorTurno
var al_postular := Callable()
var _tipo := ""
var _carpeta := {}
var _cuerpo: VBoxContainer
var _resumen: Label
var _presentar: Button


static func crear(p_motor: MotorTurno, p_al_postular: Callable = Callable()) -> HojaSede:
	var h := HojaSede.new()
	h.name = "HojaSede"
	h.motor = p_motor
	h.al_postular = p_al_postular
	h.set_meta("atras", h.queue_free)  # botón Atrás de Android
	return h


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	var velo := ColorRect.new()
	velo.color = Color(0.02, 0.07, 0.12, 0.78)
	velo.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	velo.gui_input.connect(func(ev: InputEvent) -> void:
		if ev is InputEventMouseButton and ev.pressed:
			queue_free())
	add_child(velo)
	var col := FilasUI.col(10)
	col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	col.add_child(Tema.etiqueta(Idioma.t("CARPETA DE CANDIDATURA"), 10, Tema.ORO, true))
	col.add_child(Tema.etiqueta(Idioma.t("¿Qué juegos quieres traer?"), 18, Tema.TEXTO, true))
	var nota := Tema.etiqueta(Idioma.t("Lo decide una comisión internacional en unas semanas. Si ganas, hay que pagar las obras; parte vuelve en impuestos, pero no se paga sola."), 12, Tema.TEXTO_SUAVE)
	nota.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	col.add_child(nota)
	_cuerpo = VBoxContainer.new()
	_cuerpo.name = "Cuerpo"
	_cuerpo.add_theme_constant_override("separation", 8)
	col.add_child(_cuerpo)
	_resumen = Tema.etiqueta("", 13, Tema.TEXTO)
	_resumen.name = "Resumen"
	_resumen.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	col.add_child(_resumen)
	_presentar = Tema.boton(Idioma.t("Presentar la candidatura"), Tema.ORO, Tema.TINTA, 15, 52)
	_presentar.name = "Presentar"
	_presentar.pressed.connect(_postular)
	col.add_child(_presentar)
	var cerrar := Tema.boton_secundario(Idioma.t("Ahora no"))
	cerrar.name = "Cerrar"
	cerrar.pressed.connect(queue_free)
	col.add_child(cerrar)
	var sc := ScrollContainer.new()
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	sc.size_flags_vertical = Control.SIZE_EXPAND_FILL
	sc.add_child(col)
	var tarjeta := FilasUI.tarjeta(sc)
	tarjeta.name = "Tarjeta"
	HojaCentrada.ubicar(tarjeta)
	add_child(tarjeta)
	elegir_tipo(String(motor.mod.sede.sede_tipos()[0]["id"]))


func elegir_tipo(id: String) -> void:
	## Cambia el tipo de sede: la carpeta parte con la primera opción de cada pregunta que el tipo hace.
	_tipo = id
	_carpeta = {}
	for t in motor.mod.sede.sede_tipos():
		if String(t["id"]) == id:
			for q in t["pregunta"]:
				_carpeta[String(q)] = String(motor.mod.sede.sede_opciones(String(q))[0]["id"])
	_armar()


func elegir(pregunta: String, opcion: String) -> void:
	_carpeta[pregunta] = opcion
	_armar()


func _armar() -> void:
	for h in _cuerpo.get_children():
		h.queue_free()
	var vit := motor.mod.sede
	_cuerpo.add_child(_titulo(Idioma.t("Tipo de sede")))
	var tipo_sel: Dictionary = {}
	for t in vit.sede_tipos():
		var sel := String(t["id"]) == _tipo
		if sel:
			tipo_sel = t
		_cuerpo.add_child(_opcion("Tipo_" + String(t["id"]), Idioma.t(String(t["nombre"])), Idioma.t(String(t["texto"])), sel, elegir_tipo.bind(String(t["id"]))))
	var preguntas: Dictionary = motor.catalogo_leyes["vitrina"]["sede"]["preguntas"]
	for q in tipo_sel.get("pregunta", []):
		_cuerpo.add_child(_titulo(Idioma.t(String(preguntas[q]))))
		for o in vit.sede_opciones(String(q)):
			_cuerpo.add_child(_opcion("Opcion_" + String(q) + "_" + String(o["id"]), Idioma.t(String(o["nombre"])), _detalle(o, bool(tipo_sel.get("cadena", false))), String(_carpeta.get(q, "")) == String(o["id"]), elegir.bind(String(q), String(o["id"]))))
	var pv := vit.sede_previa(_tipo, _carpeta)
	var pp := vit.puede_postular()
	var cap_ok := motor.estado.ind("capital") >= float(pv["capital"])
	_resumen.text = Idioma.t("Costo estimado para la caja: %s puntos, más lo que se pase del presupuesto. Cuesta ahora %s de capital político. Ganar es %s.") % [
		Tema.dec(float(pv["gasto"]), 1), Tema.dec(float(pv["capital"]), 0), _chance(float(pv["prob"]))]
	if float(pv["gasto_mandato"]) < float(pv["gasto"]):  # los Universales: tu mandato paga las primeras obras; el resto cae fuera de él
		_resumen.text = Idioma.t("Costo de los juegos para la caja: unos %s puntos en total. En tu mandato se pagan %s, más lo que se pase del presupuesto; el resto, unos %s, es lo que falta para terminar de construirlos, fuera de este mandato. Cuesta ahora %s de capital político. Ganar es %s.") % [
			Tema.dec(float(pv["gasto"]), 1), Tema.dec(float(pv["gasto_mandato"]), 1), Tema.dec(float(pv["gasto"]) - float(pv["gasto_mandato"]), 1), Tema.dec(float(pv["capital"]), 0), _chance(float(pv["prob"]))]
	var a_tiempo := vit.a_tiempo(_tipo)
	_presentar.disabled = not bool(pp["ok"]) or not cap_ok or not a_tiempo
	if not cap_ok:
		_resumen.text += " " + Idioma.t("Te falta capital político para postular.")
	elif not a_tiempo:
		_resumen.text += " " + Idioma.t("Estos juegos no alcanzan a abrir antes de que termine tu mandato.")


static func _chance(p: float) -> String:
	## Palabra para la probabilidad de ganar (sin mostrar una cifra que el azar puede desmentir).
	if p >= 0.75:
		return Idioma.t("muy probable")
	if p >= 0.5:
		return Idioma.t("probable")
	if p >= 0.25:
		return Idioma.t("difícil")
	if p > 0.0:
		return Idioma.t("muy difícil")
	return Idioma.t("casi imposible")


static func _detalle(o: Dictionary, cadena: bool = false) -> String:
	## «Más votos, cuesta 30 % más y sube el riesgo de las obras.» a partir de los números de la opción. Con la cadena (los juegos se
	## abren en tu mandato), avisa si los recintos pueden quedar como elefante blanco.
	var partes: Array[String] = []
	var v := float(o.get("voto", 0.0))
	if v > 0.0:
		partes.append(Idioma.t("más votos"))
	elif v < 0.0:
		partes.append(Idioma.t("menos votos"))
	var c := float(o.get("costo", o.get("fiscal", 1.0)))
	if c > 1.0:
		partes.append(Idioma.t("cuesta %d %% más") % roundi((c - 1.0) * 100.0))
	elif c < 1.0:
		partes.append(Idioma.t("cuesta %d %% menos") % roundi((1.0 - c) * 100.0))
	if float(o.get("riesgo", 0.0)) > 0.0:
		partes.append(Idioma.t("más riesgo de atrasos y sobrecostos"))
	if o.has("viviendas"):
		partes.append(Idioma.t("después suma %s viviendas") % Tema.miles(int(o["viviendas"])))
	if float(o.get("aprobacion", 0.0)) > 0.0:
		partes.append(Idioma.t("gusta en regiones"))
	elif float(o.get("aprobacion", 0.0)) < 0.0:
		partes.append(Idioma.t("molesta a la gente"))
	if float(o.get("capital", 0.0)) < 0.0:
		partes.append(Idioma.t("cuesta capital negociarlo"))
	var elefante := Idioma.t("Si después no hay quién los use, pueden quedar como elefante blanco.") if cadena and bool(o.get("elefante", false)) else ""
	if partes.is_empty():
		return elefante if elefante != "" else Idioma.t("Sin cambios: la opción de siempre.")
	var t := ", ".join(partes)
	return t.substr(0, 1).to_upper() + t.substr(1) + "." + (" " + elefante if elefante != "" else "")


func _titulo(t: String) -> Label:
	return Tema.etiqueta_corta(t.to_upper(), 11, Tema.ORO, false, 600)


func _opcion(nombre: String, titulo: String, texto: String, sel: bool, al_tocar: Callable) -> Control:
	var caja := FilasUI.col(2)
	var b := Tema.boton(("✓ " if sel else "") + titulo, Tema.ORO if sel else Tema.PANEL, Tema.TINTA if sel else Tema.TEXTO, 14, 46)
	b.name = nombre
	b.pressed.connect(al_tocar)
	caja.add_child(b)
	var t := Tema.etiqueta(texto, 11, Tema.TEXTO_SUAVE)
	t.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	caja.add_child(t)
	return caja


func _postular() -> void:
	var r := motor.mod.sede.postular(_tipo, _carpeta)
	if bool(r.get("ok", false)):
		Feedback.sonar("decision")
		queue_free()
		if al_postular.is_valid():
			al_postular.call()
	else:
		_presentar.disabled = true
		_resumen.text = Idioma.t("No se pudo presentar la candidatura ahora. Cierra la carpeta y revisa el estado de la sede.")
