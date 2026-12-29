class_name GlosarioContextual
extends RefCounted
## R2-interfaz (23-dic-2026, evaluación de la interfaz: «Textos y claridad» 55): glosario contextual. En las hojas de Gestión, los paneles
## del día, las fichas y los eventos, cada sigla o término técnico conocido (TIR, DFL, FEES, quórum, Segegob, Segpres…) queda subrayado
## con puntos; tocarlo abre una definición de una línea junto al texto. El glosario completo (Glosario) sigue en Ajustes y en la pausa.
## La etiqueta deja pasar el toque (MOUSE_FILTER_PASS): las listas siguen deslizándose. Solo presentación.

## [término en español, definición de una línea]; el término en inglés es su traducción en game/i18n/en.po. Las siglas se buscan con
## mayúsculas exactas; las palabras, sin distinguir mayúsculas. Cifras y artículos salen de data/fuentes.json en el glosario completo; aquí solo va la idea.
const TERMINOS := [
	["TIR", "Tasa interna de retorno: cuánto rinde al año cada peso invertido en la obra."],
	["VAN", "Valor actual neto: lo que deja la obra hoy, descontando lo que cuesta y lo que tarda."],
	["DFL", "Decreto con fuerza de ley: norma que dicta el Presidente con permiso del Congreso."],
	["FEES", "Fondo de Estabilización Económica y Social: el ahorro del Fisco para los años malos."],
	["quórum", "Votos que necesita una norma para aprobarse en cada cámara."],
	["LOC", "Ley orgánica constitucional: necesita mayoría absoluta y pasa por el Tribunal Constitucional."],
	["TC", "Tribunal Constitucional: revisa que las leyes respeten la Constitución."],
	["Segegob", "Ministerio Secretaría General de Gobierno: la vocería del gobierno."],
	["Segpres", "Ministerio Secretaría General de la Presidencia: la relación con el Congreso."],
	["DIPRES", "Dirección de Presupuestos: arma y controla el presupuesto del Estado."],
	["SECTRA", "Programa de transporte urbano del Ministerio de Transportes: estudia y evalúa proyectos."],
	["Mandante", "Institución que encarga y paga la obra."],
	["EFE", "Empresa de los Ferrocarriles del Estado: trenes de pasajeros y de carga."],
	["MOP", "Ministerio de Obras Públicas: caminos, puentes, embalses y concesiones."],
	["UF", "Unidad de Fomento: unidad de cuenta que sube con la inflación."],
	["PIB", "Producto interno bruto: todo lo que produce el país en un año."],
	["IPC", "Índice de precios al consumidor: mide la inflación."],
	["ADP", "Alta Dirección Pública: concursos para los jefes de servicio."],
	["Bienes Nacionales", "Ministerio que administra los terrenos y edificios del Fisco."],
	["veto", "Observaciones del Presidente a un proyecto ya aprobado; el Congreso puede insistir con dos tercios."],
	["urgencia", "Plazo que el Presidente fija a una cámara para despachar un proyecto: 30, 15 o 6 días."],
	["balance estructural", "Regla fiscal: el gasto se fija según los ingresos de una economía en su tendencia."],
	["Cuenta Pública", "Discurso anual del Presidente ante el Congreso Pleno, cada 1 de junio."],
	["royalty", "Pago de las mineras al Estado por explotar el cobre."],
]
static var _hallados: Dictionary = {}  # "idioma|texto" -> términos
const META_RAIZ := "glosario_raiz"  # en la raíz ya marcada: lo que se arme después dentro (ArmadoPorPartes) se marca al entrar
const ZONA_TOQUE := 6.0  # holgura alrededor del término al tocarlo (px)
const MOVIMIENTO_MAX := 12.0  # un toque que se movió más que esto es un deslizamiento, no abre nada


static func terminos_en(texto: String) -> Array:
	## [[inicio, largo, índice en TERMINOS]] de cada término que aparece en el texto (español o inglés), en orden. Solo lectura: se guarda
	## por texto, porque cada hoja que se abre vuelve a preguntar por las mismas etiquetas.
	var k := TranslationServer.get_locale() + "|" + texto
	if not _hallados.has(k):
		if _hallados.size() >= 1000:
			_hallados.clear()
		_hallados[k] = _buscar(texto)
	return _hallados[k]


static func _buscar(texto: String) -> Array:
	var res: Array = []
	var bajo := texto.to_lower()
	for i in range(TERMINOS.size()):
		for variante: String in [String(TERMINOS[i][0]), Idioma.t(String(TERMINOS[i][0]))]:
			var sigla := variante == variante.to_upper()
			var donde := texto if sigla else bajo
			var buscar := variante if sigla else variante.to_lower()
			var desde := 0
			while true:
				var p := donde.find(buscar, desde)
				if p < 0:
					break
				desde = p + buscar.length()
				if _borde(texto, p - 1) and _borde(texto, p + buscar.length()) and not _pisa(res, p):
					res.append([p, buscar.length(), i])
	res.sort_custom(func(a: Array, b: Array) -> bool: return int(a[0]) < int(b[0]))
	return res


static func _borde(t: String, i: int) -> bool:
	## Fuera del texto o un carácter que no es letra ni cifra: el término es palabra completa («TC» no calza dentro de «SECTRA»).
	if i < 0 or i >= t.length():
		return true
	var c := t.unicode_at(i)
	return not (TextServerManager.get_primary_interface().is_valid_letter(c) or (c >= 48 and c <= 57))


static func _pisa(res: Array, p: int) -> bool:
	for r: Array in res:
		if p >= int(r[0]) and p < int(r[0]) + int(r[1]):
			return true
	return false


static func definicion(i: int) -> String:
	## «Término: definición», en el idioma en uso.
	var t: Array = TERMINOS[i]
	return "%s: %s" % [Idioma.t(String(t[0])), Idioma.t(String(t[1]))]


static func con_fuente(i: int) -> String:
	## La definición y, si el término es de una ley o de una institución, su fuente (§C5-5).
	var f := FuenteIndicador.de_termino(String(TERMINOS[i][0]))
	return definicion(i) + ("\n" + f if f != "" else "")


static func marcar(raiz: Node) -> int:
	## Recorre las etiquetas de `raiz` y engancha el glosario en las que nombran un término. Devuelve cuántas marcó.
	if raiz == null or not is_instance_valid(raiz):
		return 0
	var n := 0
	raiz.set_meta(META_RAIZ, true)
	var etiquetas: Array = raiz.find_children("*", "Label", true, false)
	if raiz is Label:  # una etiqueta suelta que entra después (ArmadoPorPartes)
		etiquetas.push_front(raiz)
	for l: Label in etiquetas:
		if l.has_meta("glosario") or _en_boton(l) or terminos_en(Idioma.t(l.text)).is_empty():
			continue
		l.set_meta("glosario", true)
		if l.mouse_filter == Control.MOUSE_FILTER_IGNORE:
			l.mouse_filter = Control.MOUSE_FILTER_PASS
		l.draw.connect(_subrayar.bind(l))
		l.gui_input.connect(_al_tocar.bind(l))
		l.queue_redraw()
		n += 1
	return n


static func vigilar(raiz: Control) -> void:
	## Para hojas que rearman su contenido (eventos de varias páginas): marca lo que ya hay y cada etiqueta que entre después.
	var al_entrar := func(n: Node) -> void:
		if n is Label and is_instance_valid(raiz) and raiz.is_ancestor_of(n):
			_marcar_una.call_deferred(n)
	raiz.tree_entered.connect(func() -> void:
		marcar.call_deferred(raiz)
		if not raiz.get_tree().node_added.is_connected(al_entrar):
			raiz.get_tree().node_added.connect(al_entrar))
	raiz.tree_exiting.connect(func() -> void:
		if raiz.get_tree().node_added.is_connected(al_entrar):
			raiz.get_tree().node_added.disconnect(al_entrar))


static func _marcar_una(l: Label) -> void:
	if is_instance_valid(l) and l.is_inside_tree():
		marcar(l.get_parent())


static func _en_boton(l: Node) -> bool:
	var p := l.get_parent()
	while p != null:
		if p is BaseButton:
			return true
		p = p.get_parent()
	return false


static func _cajas(l: Label) -> Array:
	## [[rectángulo, índice]] de cada término visible en la etiqueta (coordenadas de la etiqueta).
	var res: Array = []
	var txt := Idioma.t(l.text) if l.auto_translate_mode != Node.AUTO_TRANSLATE_MODE_DISABLED else l.text  # el texto que se ve
	for t: Array in terminos_en(txt):
		var r := Rect2()
		for k in range(int(t[0]), int(t[0]) + int(t[1])):
			var c := l.get_character_bounds(k)
			if c.size.x <= 0.0:
				continue
			r = c if r.size.x <= 0.0 else r.merge(c)
		if r.size.x > 0.0:
			res.append([r, int(t[2])])
	return res


static func _subrayar(l: Label) -> void:
	## Subrayado de puntos bajo cada término: indica que se puede tocar.
	var color := Color(l.get_theme_color("font_color"), 0.85)
	for c: Array in _cajas(l):
		var r: Rect2 = c[0]
		var x := r.position.x
		while x < r.end.x:
			l.draw_rect(Rect2(x, r.end.y - 1.5, 2.0, 1.2), color)
			x += 4.0


static func _al_tocar(ev: InputEvent, l: Label) -> void:
	var pulsa: bool = (ev is InputEventMouseButton and (ev as InputEventMouseButton).button_index == MOUSE_BUTTON_LEFT) or ev is InputEventScreenTouch
	if not pulsa:
		return
	if ev.is_pressed():
		l.set_meta("glosario_p0", ev.position)
		return
	if not l.has_meta("glosario_p0") or (ev.position as Vector2).distance_to(l.get_meta("glosario_p0")) > MOVIMIENTO_MAX:
		return
	l.remove_meta("glosario_p0")
	for c: Array in _cajas(l):
		if (c[0] as Rect2).grow(ZONA_TOQUE).has_point(ev.position):
			mostrar(l, int(c[1]), (c[0] as Rect2).position + l.get_global_rect().position)
			return


static func mostrar(l: Control, i: int, donde: Vector2) -> CanvasLayer:
	## Definición de una línea bajo el término; se cierra con otro toque en cualquier parte o sola a los 6 segundos.
	var raiz := l.get_tree().root
	var previa := raiz.get_node_or_null("GlosarioContextual")
	if previa != null:
		previa.free()
	var capa := CanvasLayer.new()
	capa.name = "GlosarioContextual"
	capa.layer = 90
	var fondo := Control.new()
	fondo.set_anchors_preset(Control.PRESET_FULL_RECT)
	fondo.mouse_filter = Control.MOUSE_FILTER_STOP
	fondo.gui_input.connect(func(ev: InputEvent) -> void:
		if (ev is InputEventMouseButton or ev is InputEventScreenTouch) and not ev.is_pressed() and is_instance_valid(capa):
			capa.queue_free())
	capa.add_child(fondo)
	var tarjeta := PanelContainer.new()
	tarjeta.add_theme_stylebox_override("panel", Tema.caja(Tema.CREMA, 10, Tema.ORO, 2))
	var txt := Tema.etiqueta(con_fuente(i), 13, Tema.TINTA, false, 600)
	txt.accessibility_name = con_fuente(i)
	tarjeta.add_child(txt)
	var area := l.get_viewport_rect().size
	var ancho := minf(area.x - 24.0, 420.0)
	tarjeta.custom_minimum_size.x = ancho
	txt.custom_minimum_size.x = ancho - 20.0
	fondo.add_child(tarjeta)
	tarjeta.size = Vector2(ancho, 0.0)
	var alto := tarjeta.get_combined_minimum_size().y
	var y := donde.y + 22.0
	if y + alto > area.y - 12.0:
		y = maxf(8.0, donde.y - alto - 8.0)
	tarjeta.position = Vector2(clampf(donde.x - 20.0, 12.0, area.x - ancho - 12.0), y)
	raiz.add_child(capa)
	l.tree_exiting.connect(func() -> void:  # la definición se va con su texto (cambio de hoja o de pantalla)
		if is_instance_valid(capa):
			capa.queue_free(), CONNECT_ONE_SHOT)
	raiz.get_tree().create_timer(6.0).timeout.connect(func() -> void:
		if is_instance_valid(capa):
			capa.queue_free())
	return capa
