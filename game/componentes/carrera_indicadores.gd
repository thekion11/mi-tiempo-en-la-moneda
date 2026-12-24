class_name CarreraIndicadores
extends RefCounted
## Tarjeta de indicadores de «Tu vida»: reputación, red y bienestar en medidores; apoyo del partido y gestión en barras (solo si aplican); ahorros y
## deuda. Cada uno muestra su cambio desde que cerraste el último semestre (CarreraSemestre: el del motor) y cuenta desde lo que se vio la
## última vez. Solo presentación.


static func tarjeta(p: PantallaCarrera) -> Array:
	var v := p.vida
	var s := p.semestre
	var cab := HBoxContainer.new()
	var tit := FilasUI.titulo(Idioma.t("Cómo estás"))
	tit.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	cab.add_child(tit)
	if int(v.st["t"]) > 0:
		var nota := Tema.etiqueta(Idioma.t("cambio del último semestre"), 10, Tema.TEXTO_SUAVE)
		nota.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		nota.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		nota.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		cab.add_child(nota)
	var hijos: Array = [cab]
	var pasos: Array[Callable] = []
	var fila := HBoxContainer.new()
	fila.add_theme_constant_override("separation", 6)
	for k in [["reputacion", "Reputación"], ["red", "Red"], ["bienestar", "Bienestar"]]:
		fila.add_child(_medidor(v, s, String(k[0]), Idioma.t(String(k[1])), pasos))
	hijos.append(fila)
	if String(v.st["partido"]) != "":
		hijos.append(_barra(v, s, "apoyo_partido", Idioma.t("Apoyo de tu partido"), "partido", pasos))
	if String(v.st["cargo"]) != "":
		hijos.append(_barra(v, s, "gestion", Idioma.t("Gestión en el cargo"), "gestion", pasos))
	var plata := HBoxContainer.new()
	plata.add_theme_constant_override("separation", 8)
	plata.add_child(_plata(v, s, "ahorros", Idioma.t("Ahorros"), "dinero", pasos))
	plata.add_child(_plata(v, s, "deuda", Idioma.t("Deuda"), "baja", pasos))
	hijos.append(plata)
	if not pasos.is_empty():
		CarreraAnimar.al_ver(fila, func() -> void:
			for f in pasos:
				f.call())
	return hijos


static func _entero(x: float) -> String:
	return "%d" % roundi(x)


static func _cifra(v: CarreraVida, k: String, l: Label, formato: Callable, pasos: Array[Callable], barra: Callable = Callable()) -> void:
	## La cifra (y su barra) parten de lo último que se vio y, cuando la tarjeta está a la vista, llegan a su valor.
	var x := float(v.st[k])
	var visto := CifraViva.recordar(v, "carrera_" + k, x)
	l.text = formato.call(x)
	if not Movimiento.activo() or absf(x - visto) < CifraViva.MINIMO:
		return
	if not Movimiento.lector():
		l.text = formato.call(visto)
	pasos.append(func() -> void:
		Movimiento.contar(l, x, formato, visto, CifraViva.DUR)
		Movimiento.destello(l, Tema.bien() if (x > visto) != (k == "deuda") else Tema.mal(), 0.9)
		if barra.is_valid():
			barra.call(visto))


static func cambio(delta: float, clave: String, formato: Callable = Callable()) -> Label:
	## «+3,4» verde o «−2,0» coral; «=» si no se movió.
	var quieto := absf(delta) < CifraViva.MINIMO
	var t := "=" if quieto else (String(formato.call(delta)) if formato.is_valid() else Tema.dec_signo(delta))
	var bueno := (delta > 0.0) != (clave == "deuda")
	var l := Tema.etiqueta_corta(t, Tema.tam_corta(12), Tema.TEXTO_SUAVE if quieto else (Tema.bien() if bueno else Tema.mal()).lerp(Tema.CREMA, 0.3), true)
	l.name = "Cambio_" + clave
	l.accessibility_name = Idioma.t("Sin cambio en el último semestre") if quieto else CarreraTextos.tr_f("%s en el último semestre", [t])
	return l


static func _medidor(v: CarreraVida, s: CarreraSemestre, k: String, nombre: String, pasos: Array[Callable]) -> Control:
	var col := FilasUI.col(0)
	col.name = "Ind_" + k
	col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	col.size_flags_stretch_ratio = 1.0
	var x := float(v.st[k])
	var m := CarreraMedidor.crear(k, x, s.previo(v, k))
	col.add_child(m)
	var fila := HBoxContainer.new()
	fila.alignment = BoxContainer.ALIGNMENT_CENTER
	fila.add_theme_constant_override("separation", 5)
	var l := Tema.etiqueta_corta("", Tema.tam_corta(20), Tema.TEXTO, true)
	l.name = "Valor"
	_cifra(v, k, l, _entero, pasos, m.llenar)
	fila.add_child(l)
	var c := cambio(s.cambio(v, k), k)
	c.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	fila.add_child(c)
	col.add_child(fila)
	var n := Tema.etiqueta_corta(nombre, Tema.tam_corta(12), Tema.CREMA)
	n.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	col.add_child(n)
	return col


static func _barra(v: CarreraVida, s: CarreraSemestre, k: String, nombre: String, icono: String, pasos: Array[Callable]) -> Control:
	var x := float(v.st[k])
	var h := HBoxContainer.new()
	h.name = "Ind_" + k
	h.add_theme_constant_override("separation", 10)
	h.add_child(CarreraIcono.medallon(icono, Tema.CREMA, 30.0))
	var col := FilasUI.col(3)
	col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var cab := HBoxContainer.new()
	cab.add_theme_constant_override("separation", 6)
	var n := Tema.etiqueta(nombre, 12, Tema.CREMA)
	n.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	cab.add_child(n)
	cab.add_child(cambio(s.cambio(v, k), k))
	var b := FilasUI.chip_barra(x, Tema.color_aprobacion(x))
	var l := Tema.etiqueta_corta("", Tema.tam_corta(15), Tema.TEXTO, true)
	l.name = "Valor"
	_cifra(v, k, l, _entero, pasos, func(visto: float) -> void: Movimiento.barra(b, x, visto, CifraViva.DUR))
	cab.add_child(l)
	col.add_child(cab)
	col.add_child(b)
	h.add_child(col)
	return h


static func _plata(v: CarreraVida, s: CarreraSemestre, k: String, nombre: String, icono: String, pasos: Array[Callable]) -> Control:
	var caja := PanelContainer.new()
	caja.name = "Ind_" + k
	caja.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var sb := Tema.caja(FilasUI.HONDO, 12)
	sb.content_margin_left = 10
	sb.content_margin_right = 8
	caja.add_theme_stylebox_override("panel", sb)
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 8)
	h.add_child(CarreraIcono.crear(icono, Tema.ORO if k == "ahorros" else Tema.TEXTO_SUAVE, 20.0))
	var col := FilasUI.col(0)
	col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	col.add_child(Tema.etiqueta_corta(nombre, Tema.tam_corta(11), Tema.TEXTO_SUAVE))
	var fila := HFlowContainer.new()
	fila.add_theme_constant_override("h_separation", 6)
	var l := Tema.etiqueta_corta("", Tema.tam_corta(15), Tema.TEXTO, true)
	l.name = "Valor"
	_cifra(v, k, l, CarreraTextos.plata, pasos)
	fila.add_child(l)
	var d := s.cambio(v, k)
	if absf(d) >= CifraViva.MINIMO:
		var c := cambio(d, k, func(x: float) -> String: return ("+" if x > 0.0 else "−") + Tema.dec(absf(x), 1))
		fila.add_child(c)
	col.add_child(fila)
	h.add_child(col)
	caja.add_child(h)
	return caja
