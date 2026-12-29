class_name VotacionJunta
extends RefCounted
## Una ley en una sola página: las dos cámaras lado a lado, una después de la otra, y debajo lo que pasó (item 70 del plan del
## 29-dic: «votación en una sola página»). La Cámara revisora no empieza a contar hasta que cae el sello de la de origen, así
## que el suspenso se conserva y se ahorra un toque por ley. Se elige en la misma votación o en Ajustes (`Ajustes.votos_juntos`).

const ALTO := 138.0
const ALTO_BAJA := 104.0  # teléfono bajo
const ALTO_ANCHA := 214.0  # escritorio
const LETRA_SELLO := 17


static func toca(v: Variant) -> bool:
	## La acusación constitucional sigue en dos páginas: el Senado solo vota si la Cámara declara que ha lugar.
	return v is Dictionary and Ajustes.votos_juntos and not VotacionAcusacion.es(v)


static func pagina(col: VBoxContainer, camaras: Array, voto: Dictionary, nombres: Dictionary, oficialismo: Dictionary) -> float:
	## Devuelve cuándo cae el último sello: hasta entonces no se cuenta lo que pasó con la ley.
	var titulos := HBoxContainer.new()  # en su propia fila: aunque un nombre ocupe más líneas, los hemiciclos quedan a la misma altura
	titulos.add_theme_constant_override("separation", 10)
	col.add_child(titulos)
	for camara: String in camaras:
		var t := OverlaysDia._centrada(Idioma.t(String(nombres[camara])).to_upper(), 11, Tema.ORO, true)
		t.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		t.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		titulos.add_child(t)
	var fila := HBoxContainer.new()
	fila.name = "DosCamaras"
	fila.add_theme_constant_override("separation", 10)
	col.add_child(fila)
	var demora := 0.0
	var sigue := true
	for camara: String in camaras:
		var lado := VBoxContainer.new()
		lado.add_theme_constant_override("separation", 4)
		lado.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		fila.add_child(lado)
		if sigue:
			demora = _camara(lado, camara, voto, int(oficialismo.get(camara, 0)), demora)
			sigue = int(voto[camara]) >= int(voto["min_" + camara])
		else:
			_no_llego(lado, camara, nombres, demora)
	if oficialismo.values().any(func(n: Variant) -> bool: return int(n) > 0):
		col.add_child(OverlaysDia._centrada("Anillo dorado: los asientos del oficialismo", 11, Tema.TEXTO_SUAVE))
	return demora


static func _camara(lado: VBoxContainer, camara: String, voto: Dictionary, oficialismo: int, demora: float) -> float:
	var total := int(voto["total_" + camara])
	var favor := int(voto[camara])
	var abst := int(voto["abst_" + camara])
	var contra := int(voto["contra_" + camara])
	var minimo := int(voto["min_" + camara])
	var h := Hemiciclo.new()
	h.custom_minimum_size.y = ALTO_ANCHA if Disposicion.activa() else (ALTO_BAJA if Tema.pantalla_baja() else ALTO)
	h.configurar_votos(total, favor, abst, contra)
	h.texto_central = ""  # no cabe dentro del arco: lo dice la cuenta de abajo
	h.oficialismo = mini(oficialismo, total)
	lado.add_child(h)
	var fin := h.animar_votacion(minimo, favor, demora)
	var margen := (Idioma.t("Requiere %d") % minimo) + (Idioma.t(" · faltaron %d") % (minimo - favor) if favor < minimo else Idioma.t(" · sobran %d") % (favor - minimo))
	var votos := Idioma.t("%d a favor, %d en contra") % [favor, contra]
	if abst > 0:
		votos += Idioma.t(", una abstención") if abst == 1 else Idioma.t(", %d abstenciones") % abst
	var cuenta := OverlaysDia._centrada("%s\n%s" % [votos, margen], 11, Tema.TEXTO_SUAVE if favor >= minimo else Tema.mal())
	lado.add_child(cuenta)
	_despues(cuenta, fin)  # nunca contradice la cifra que va contando
	callar(h, fin)
	var sello := SelloVoto.crear(favor >= minimo, fin + 0.05, LETRA_SELLO)
	lado.add_child(sello)
	var golpe := fin + 0.05 + SelloVoto.GOLPE if fin > 0.0 else 0.0
	h.rematar(golpe)
	return golpe


static func _no_llego(lado: VBoxContainer, camara: String, nombres: Dictionary, demora: float) -> void:
	var t := OverlaysDia._centrada(Idioma.t("El proyecto no llegó %s") % OverlaysDia.con_articulo("a", nombres[camara]), 12, Tema.TEXTO_SUAVE)
	t.size_flags_vertical = Control.SIZE_EXPAND_FILL
	t.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	lado.add_child(t)
	_despues(t, demora)  # no se adelanta a la cuenta de la primera


static func armar(cuerpo: VBoxContainer, ev: Dictionary, v: Dictionary, nombres: Dictionary, camaras: Array) -> void:
	## La página entera: las dos cámaras y, cuando cae el último sello, las consecuencias.
	var golpe := pagina(cuerpo, camaras, v["voto"], nombres, v.get("oficialismo", {}))
	Feedback.sonar("mazo")
	var pie := VBoxContainer.new()
	pie.name = "Consecuencias"
	pie.add_theme_constant_override("separation", 10)
	cuerpo.add_child(pie)
	OverlaysDia._consecuencias(pie, ev, v["voto"], v["tc"], nombres, camaras, golpe)
	_despues(pie, golpe)


static func _despues(c: Control, demora: float) -> void:
	## Aparece cuando corresponde. Mientras tanto ocupa su lugar, pero ni se ve ni lo lee el lector de pantalla.
	if demora <= 0.0 or not Movimiento.activo():
		return
	Movimiento.aparecer(c, demora, 0.25)
	EtiquetaCallada.callar_todas(c, demora)


static func despues_desde(col: Control, desde: int, demora: float) -> void:
	## Lo que se agregó a `col` desde ese lugar aparece al caer el sello (votación de a una página y acusación).
	for i in range(desde, col.get_child_count()):
		_despues(col.get_child(i) as Control, demora)


static func al_final(l: Label, texto: String, color: Color, demora: float) -> void:
	## La línea del mínimo recibe el margen, que ya dice cómo terminó, cuando termina la cuenta.
	var poner := func() -> void:
		l.text = texto
		l.add_theme_color_override("font_color", color)
	if demora <= 0.0:
		poner.call()
		return
	var reservar := func() -> void:  # el texto final puede ocupar un renglón más: su alto se aparta desde ya y la hoja no salta
		var f := l.get_theme_font("font")
		var tam := l.get_theme_font_size("font_size")
		var renglon := f.get_multiline_string_size("A", HORIZONTAL_ALIGNMENT_LEFT, -1, tam).y
		var n := roundi(f.get_multiline_string_size(texto, HORIZONTAL_ALIGNMENT_LEFT, l.size.x, tam).y / renglon)
		var alto := float(n) * l.get_line_height() + float(n - 1) * l.get_theme_constant("line_spacing")
		if l.size.x > 1.0 and not is_equal_approx(l.custom_minimum_size.y, alto):
			l.custom_minimum_size.y = alto
	l.resized.connect(reservar)
	l.create_tween().tween_callback(poner).set_delay(demora)


static func callar(h: Hemiciclo, demora: float) -> void:
	## El nombre del hemiciclo trae los votos: el lector de pantalla los dice al terminar la cuenta, no antes.
	if demora <= 0.0:
		return
	var nombre := h.accessibility_name
	var detalle := h.accessibility_description
	h.accessibility_name = Idioma.t("Votación en curso")
	h.accessibility_description = ""
	h.create_tween().tween_callback(func() -> void:
		h.accessibility_name = nombre
		h.accessibility_description = detalle).set_delay(demora)


static func cambiar(al_cambiar: Callable) -> Button:
	## Botón discreto bajo la votación para pasar de una página a dos y al revés; se recuerda para las próximas leyes.
	var b := Tema.boton_secundario("Ver las cámaras de a una" if Ajustes.votos_juntos else "Ver las dos cámaras juntas", Tema.CREMA, 44.0)
	b.name = "CambiarVotacion"
	b.pressed.connect(func() -> void:
		Ajustes.poner("votos_juntos", not Ajustes.votos_juntos)
		Ajustes.guardar()
		var con_foco := b.has_focus()
		var a_la_vista := b.has_focus(true)  # con ratón o toque, el foco nuevo tampoco se marca
		var padre := b.get_viewport()
		al_cambiar.call()
		if con_foco:  # con teclado, el foco pasa al botón que lo reemplaza
			for x: Node in padre.find_children("CambiarVotacion*", "Button", true, false):
				if not x.is_queued_for_deletion() and x != b:
					(x as Button).grab_focus(not a_la_vista)
					if a_la_vista:
						_mostrar(x as Button))
	return b


static func _mostrar(b: Button) -> void:
	## Desplaza la hoja hasta el botón con el foco, cuando los contenedores ya lo ubicaron.
	var ref: WeakRef = weakref(b)
	b.get_tree().create_timer(0.05).timeout.connect(func() -> void:
		var vivo: Button = ref.get_ref()
		var n: Node = vivo
		while n != null and not n is ScrollContainer:
			n = n.get_parent()
		if n != null:
			(n as ScrollContainer).ensure_control_visible(vivo))


static func pasa(v: Dictionary, paginas: Array, i: int) -> bool:
	## La ley (o la acusación) sigue a la otra cámara tras la página `i`.
	if VotacionAcusacion.es(v):  # la acusación pasa al Senado solo si la Cámara declaró que ha lugar
		return i == 0 and VotacionAcusacion.sigue(v)
	var voto: Dictionary = v["voto"]
	var fav: int = int(voto["camara"]) if paginas[i] == "camara" else int(voto["senado"])
	var minimo: int = int(voto["min_camara"]) if paginas[i] == "camara" else int(voto["min_senado"])
	return fav >= minimo
