class_name PanelIndulto
extends Control
## Carpeta de indulto (24-dic-2026; docs/DECISIONES.md §IN): una novela corta que se lee por hojas (portada, cuatro páginas, la ficha legal con
## lo que nadie sabe) y termina en tus opciones. Al decidir cae una escena breve; el epílogo llega semanas después y se lee aquí mismo, en
## «Carpetas cerradas». Nunca dice si acertaste. Se abre desde la pastilla «Carpeta» del mapa y desde el Despacho. Solo presentación: todo lo
## decide Indultos.

const VIAS := {"ordinaria": "Cumple los requisitos: puedes firmar por la vía normal.", "fundada": "No cumple los requisitos: solo con decreto fundado, que cuesta más.",
		"improcedente": "La ley no te deja indultar.", "discutida": "Se discute si la ley lo permite."}
const ALTO_HOJA := 380.0  # la hoja mide lo mismo en todas las páginas: los botones no se mueven al leer

var motor: MotorTurno
var al_cambio := Callable()
var _col: VBoxContainer
var _hoja := 0
var _res := {}
var _caso := {}


static func crear(p_motor: MotorTurno, p_al_cambio: Callable) -> PanelIndulto:
	var p := PanelIndulto.new()
	p.name = "PanelIndulto"
	p.motor = p_motor
	p.al_cambio = p_al_cambio
	p.set_meta("atras", p.queue_free)  # botón Atrás de Android
	return p


static func visible_en(m: MotorTurno) -> bool:
	## ¿Hay algo que mostrar? (una carpeta abierta o alguna cerrada)
	return m.mod.indultos.activo() and (not m.mod.indultos.abierta().is_empty() or not m.mod.indultos.cerradas().is_empty())


static func estado_corto(m: MotorTurno) -> String:
	## Una frase para el Despacho y la asistente: la carpeta que espera, un epílogo nuevo o cuántas cerraste.
	var a := m.mod.indultos.abierta()
	if not a.is_empty():
		return Idioma.t("Espera tu firma «%s»: %s.") % [Idioma.t(String(a["datos"]["titulo"])), _quedan(int(a["quedan"]))]
	if m.mod.indultos.sin_leer() > 0:
		return Idioma.t("Hay noticias de un caso que cerraste.")
	return Idioma.t("%s, sin nada pendiente.") % Tema.cuantos(m.mod.indultos.cerradas().size(), "carpeta cerrada", "carpetas cerradas")


static func _quedan(n: int) -> String:
	return Idioma.t("última semana para responder") if n <= 1 else Idioma.t("quedan %d semanas para responder") % n


static func linea(m: MotorTurno) -> Dictionary:
	## Línea de la asistente la semana en que llega una carpeta, vence o hay un epílogo ({} si no hay novedad).
	var i := m.mod.indultos
	if not i.activo():
		return {}
	var a := i.abierta()
	if (not a.is_empty() and (int(a["sem"]) == m.eventos.semana_abs() or int(a["quedan"]) <= 1)) or i.sin_leer() > 0:
		return Elenco.linea("jefe_gabinete", Idioma.t("Justicia: %s Toca «Carpeta» en el mapa.") % estado_corto(m))
	return {}


static func seccion_fin(m: MotorTurno) -> Control:
	## Informe final (registro del 29-dic, punto 48): las carpetas que el fin del gobierno dejó a medias, con el epílogo que no alcanzó a llegar.
	## null si no quedó nada a medias.
	var pend := m.mod.indultos.sin_cerrar()
	if pend.is_empty():
		return null
	var v := FilasUI.col(4)
	v.name = "IndultosAMedias"
	v.add_child(FilasUI.titulo(Idioma.t("Indultos que quedaron a medias")))
	for x in pend:
		var titulo := Idioma.t(String(x["titulo"]))
		match String(x["tipo"]):
			"epilogo":
				v.add_child(Tema.etiqueta(Idioma.t("«%s». Tu gobierno terminó antes de saber cómo siguió. Semanas después:") % titulo, 12, Tema.TEXTO))
				v.add_child(Tema.etiqueta(Idioma.t(String(x["texto"])), 12, Tema.TEXTO_SUAVE))
			"vuelve":
				v.add_child(Tema.etiqueta(Idioma.t("«%s». El caso iba a volver a tu escritorio; quedó en Justicia, sin tu respuesta.") % titulo, 12, Tema.TEXTO))
			_:
				v.add_child(Tema.etiqueta(Idioma.t("«%s». La carpeta seguía en tu escritorio, sin respuesta.") % titulo, 12, Tema.TEXTO))
	return v


static func pastilla(d: PantallaDia) -> Button:
	## Pastilla «Carpeta» sobre el mapa: solo mientras hay una carpeta por responder o un epílogo sin leer.
	var b := BotonPastilla.crear("card", Idioma.t("Carpeta"))
	b.name = "AccesoCarpeta"
	b.tooltip_text = Idioma.t("Carpeta de Justicia: un indulto espera tu decisión")
	var refrescar := func() -> void:
		if not is_instance_valid(b) or d.motor == null:
			return
		var i := d.motor.mod.indultos
		var n := i.sin_leer() + (0 if i.abierta().is_empty() else 1)
		b.visible = n > 0
		BotonPastilla.aviso(b, n)
	refrescar.call()
	d.accion_hecha.connect(refrescar)
	b.pressed.connect(func() -> void: abrir(d))
	return b


static func abrir(d: PantallaDia) -> void:
	## Abre la carpeta sobre la pantalla del día.
	d._capa.add_child(crear(d.motor, func(t: String) -> void: PanelGira.tras_gira(d, t)))


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	var velo := ColorRect.new()
	velo.color = Color(0.02, 0.07, 0.12, 0.86)
	velo.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(velo)  # tocar fuera no la cierra: se perdería la página a mitad de la lectura
	_col = FilasUI.col(10)
	_col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_col.size_flags_vertical = Control.SIZE_EXPAND_FILL
	var tarjeta := FilasUI.tarjeta(_col)
	tarjeta.name = "Tarjeta"
	HojaCentrada.ubicar(tarjeta)
	add_child(tarjeta)
	_caso = motor.mod.indultos.abierta()
	_armar()


func _armar() -> void:
	for h in _col.get_children():
		_col.remove_child(h)
		h.queue_free()
	if not _res.is_empty():
		_final()
	elif _caso.is_empty():
		_cerradas()
	else:
		_lectura()


# ---------------------------------------------------------------- lectura
func _hojas() -> int:
	## Portada, las páginas y la ficha legal; la última hoja son las opciones. Una segunda decisión tiene portada y opciones.
	return 2 if bool(_caso["seg"]) else (_caso["datos"]["paginas"] as Array).size() + 3


func _lectura() -> void:
	var c: Dictionary = _caso["datos"]
	var total := _hojas()
	var papel := _papel()
	if _hoja == 0:
		_portada(papel, c)
	elif _hoja == total - 1:
		_opciones(papel, c)
	elif _hoja == total - 2:
		_ficha(papel, c)
	else:
		_texto(papel, Idioma.t(String(c["paginas"][_hoja - 1])), 18)
	if _hoja < total - 2 or total == 2 and _hoja == 0:  # la viñeta acompaña la lectura; la ficha y las opciones van limpias
		papel.add_child(DibujoIndulto.crear(String(_caso["id"]), float(_hoja) / 4.0))
	var pie := HBoxContainer.new()
	pie.add_theme_constant_override("separation", 8)
	var atras := Tema.boton(Idioma.t("Dejar para después") if _hoja == 0 else Idioma.t("Atrás"), Tema.PANEL.lightened(0.12), Tema.TEXTO, 13, 48)
	atras.name = "Atras"
	atras.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	atras.pressed.connect(func() -> void:
		if _hoja == 0:
			queue_free()
		else:
			_ir(_hoja - 1))
	pie.add_child(atras)
	if _hoja < total - 1:
		var sigue := Tema.boton(Idioma.t("Abrir la carpeta") if _hoja == 0 and total > 2 else (Idioma.t("Decidir") if _hoja == total - 2 else Idioma.t("Seguir")), Tema.ORO, Tema.TINTA, 14, 48)
		sigue.name = "Seguir"
		sigue.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		sigue.pressed.connect(_ir.bind(_hoja + 1))
		pie.add_child(sigue)
	_col.add_child(pie)


func _ir(n: int) -> void:
	_hoja = clampi(n, 0, _hojas() - 1)
	Feedback.sonar("carta")
	_armar()
	var b := _col.find_child("Seguir", true, false) as Button
	if b != null:
		b.grab_focus()


func _papel() -> VBoxContainer:
	## La hoja de papel: crema, con el nombre del caso y los puntos de avance arriba; devuelve la columna donde va el texto.
	var c: Dictionary = _caso["datos"]
	var arriba := HBoxContainer.new()
	var rot := Tema.etiqueta(Idioma.t("CARPETA DE JUSTICIA"), 10, Tema.ORO, true)
	rot.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	arriba.add_child(rot)
	arriba.add_child(Tema.etiqueta_corta("%d / %d" % [_hoja + 1, _hojas()], 11, Tema.TEXTO_SUAVE, true))
	_col.add_child(arriba)
	if _hoja > 0:
		_col.add_child(Tema.etiqueta(Idioma.t(String(c["titulo"])), 16, Tema.TEXTO, true))
	return _hoja_crema()


func _hoja_crema() -> VBoxContainer:
	var sc := ScrollContainer.new()
	sc.name = "Scroll"
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	sc.size_flags_vertical = Control.SIZE_EXPAND_FILL
	sc.custom_minimum_size = Vector2(0, minf(ALTO_HOJA, get_viewport_rect().size.y * 0.5))
	var v := VBoxContainer.new()
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	v.size_flags_vertical = Control.SIZE_EXPAND_FILL
	v.add_theme_constant_override("separation", 12)
	sc.add_child(v)
	var p := PanelContainer.new()
	p.name = "Papel"
	var sb := Tema.caja(Tema.CREMA, 6)
	sb.content_margin_left = 20.0
	sb.content_margin_right = 20.0
	sb.content_margin_top = 20.0
	sb.content_margin_bottom = 20.0
	p.add_theme_stylebox_override("panel", sb)
	p.size_flags_vertical = Control.SIZE_EXPAND_FILL
	p.add_child(sc)
	_col.add_child(p)
	Movimiento.aparecer(p)
	return v


func _texto(v: VBoxContainer, t: String, tam: int = 15, negrita: bool = false, color: Color = Tema.TINTA) -> Label:
	var l := Tema.etiqueta(t, tam, color, negrita)
	l.add_theme_constant_override("line_spacing", 6 if tam >= 15 else 2)
	v.add_child(l)
	return l


func _portada(v: VBoxContainer, c: Dictionary) -> void:
	if c.has("lugar"):
		_texto(v, Idioma.t(String(c["lugar"])).to_upper(), 11, true, Tema.GRIS_CLARO)
	else:
		_texto(v, Idioma.t("VUELVE EL CASO «%s»") % Idioma.t(String(motor.mod.indultos.ficha(String(c["de"]), false)["titulo"])), 11, true, Tema.GRIS_CLARO)
	_texto(v, Idioma.t(String(c["titulo"])), 26, true)
	_texto(v, Idioma.t(String(c["gancho"])), 16)
	_texto(v, _may(_quedan(int(_caso["quedan"]))) + ".", 12, false, Tema.GRIS_CLARO)


static func _may(t: String) -> String:
	return t.left(1).to_upper() + t.substr(1)


func _ficha(v: VBoxContainer, c: Dictionary) -> void:
	var f: Dictionary = c["ficha"]
	_texto(v, Idioma.t(String(f["quien"])), 16, true)
	for par in [["Condena", "%s · %s" % [Idioma.t(String(f["delito"])), Idioma.t(String(f["pena"]))]], ["Pena cumplida", Idioma.t(String(f["cumplido"]))]]:
		_texto(v, "%s: %s" % [Idioma.t(String(par[0])), String(par[1])], 14)
	var via := String(f["via"])
	_texto(v, Idioma.t(String(VIAS[via])), 14, true, Tema.GRIS_CLARO if via == "discutida" else (Tema.bien_tinta() if via == "ordinaria" else Tema.mal_tinta()))
	_texto(v, Idioma.t(String(f["regla"])), 12, false, Tema.GRIS_CLARO)
	_texto(v, Idioma.t("LO QUE NADIE SABE"), 11, true, Tema.GRIS_CLARO)
	_texto(v, Idioma.t(String(c["duda"])), 16)


func _opciones(v: VBoxContainer, c: Dictionary) -> void:
	_texto(v, Idioma.t("¿Qué haces con la carpeta?"), 16, true)
	var ops: Array = c["opciones"]
	for k in ops.size():
		var o: Dictionary = ops[k]
		var op := {"texto": Idioma.t(String(o["texto"])), "efectos": o["efectos"], "diferido": {"semanas": int(o["semanas"]), "efectos": [], "texto": ""}}
		var carta := CartaOpcion.crear(op, k)
		carta.pressed.connect(_decidir.bind(k))
		var aire := MarginContainer.new()  # espacio para la sombra de la carta dentro de la hoja
		for lado in ["left", "right"]:
			aire.add_theme_constant_override("margin_" + lado, 7)
		aire.add_child(carta)
		v.add_child(aire)
	if ops.any(func(o: Dictionary) -> bool: return bool(o.get("concede", false))):
		_texto(v, Idioma.t("El trámite es confidencial, pero una firma puede filtrarse. Un indulto quita la pena, no la condena."), 12, false, Tema.GRIS_CLARO)


func _decidir(k: int) -> void:
	if not _res.is_empty():
		return
	var r := motor.mod.indultos.decidir(k)
	if not bool(r.get("ok", false)):
		if al_cambio.is_valid():
			al_cambio.call(Razones.texto(r))
		queue_free()
		return
	_res = r
	_res["texto"] = Idioma.t(String(_caso["datos"]["opciones"][k]["texto"]))
	if not bool(_caso["datos"].get("sensible", false)):
		Feedback.sonar("decision")  # en los casos sensibles no suena nada
	_armar()


# ---------------------------------------------------------------- después de decidir
func _final() -> void:
	_col.add_child(Tema.etiqueta(Idioma.t(String(_caso["datos"]["titulo"])), 16, Tema.TEXTO, true))
	var v := _hoja_crema()
	_texto(v, String(_res["texto"]).to_upper(), 11, true, Tema.GRIS_CLARO)
	_texto(v, Idioma.t(String(_res["ahora"])) if String(_res["ahora"]) != "" else Idioma.t("Lo que decidiste ya salió de tu oficina."), 18)
	if bool(_res["filtrada"]):
		_texto(v, Idioma.t("La noticia salió antes que el decreto: alguien lo filtró. Baja un poco tu aprobación."), 14, false, Tema.mal_tinta())
	v.add_child(DibujoIndulto.crear(String(_caso["id"]), 1.0))
	_texto(v, Idioma.t("Sabrás algo más en unas %d semanas.") % int(_res["semanas"]), 12, false, Tema.GRIS_CLARO)
	var b := Tema.boton(Idioma.t("Cerrar la carpeta"), Tema.ORO, Tema.TINTA, 14, 48)
	b.name = "Cerrar"
	b.pressed.connect(func() -> void:
		if al_cambio.is_valid():
			al_cambio.call(Idioma.t("Carpeta cerrada: «%s».") % Idioma.t(String(_caso["datos"]["titulo"])))
		queue_free())
	_col.add_child(b)
	b.grab_focus()


func _cerradas() -> void:
	## Sin carpeta abierta: las que ya cerraste, con lo que decidiste y lo que pasó después (la noticia nueva, primero).
	_col.add_child(Tema.etiqueta(Idioma.t("CARPETA DE JUSTICIA"), 10, Tema.ORO, true))
	_col.add_child(Tema.etiqueta(Idioma.t("Carpetas cerradas"), 18, Tema.TEXTO, true))
	var v := _hoja_crema()
	var lista := motor.mod.indultos.cerradas()
	if lista.is_empty():
		_texto(v, Idioma.t("Todavía no llega ninguna carpeta."), 14)
	for x in lista:
		_texto(v, Idioma.t(String(x["datos"]["titulo"])), 16, true)
		var op := int(x["op"])
		if op < 0:
			_texto(v, Idioma.t("Se venció el plazo sin tu respuesta: quedó «en estudio»."), 14)
			continue
		var o: Dictionary = x["datos"]["opciones"][op]
		_texto(v, Idioma.t("Decidiste: %s.") % Idioma.t(String(o["texto"])), 13, false, Tema.GRIS_CLARO)
		_texto(v, Idioma.t(String(o["despues"])) if bool(x["fin"]) and o.has("despues") else (Idioma.t("El caso volvió a tu escritorio.") if bool(x["fin"]) else Idioma.t("Todavía no se sabe nada más.")), 15)
	motor.mod.indultos.leer()
	_col.add_child(FilasUI.nota("Personas y casos ficticios. Límites legales: Constitución y ley 18.050."))
	var b := Tema.boton(Idioma.t("Cerrar"), Tema.PANEL.lightened(0.12), Tema.TEXTO, 13, 48)
	b.name = "Cerrar"
	b.pressed.connect(func() -> void:
		if al_cambio.is_valid():
			al_cambio.call("")
		queue_free())
	_col.add_child(b)
