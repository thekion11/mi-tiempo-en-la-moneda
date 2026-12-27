class_name NombrarLinea
extends RefCounted
## Lo que se elige bajo el análisis: el ritmo de la obra y los nombres de la línea y de sus estaciones (lo que se deja vacío usa la
## sugerencia en gris).


static func crear(p: PantallaLinea) -> Control:
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 6)
	var cuerpo := VBoxContainer.new()
	cuerpo.add_theme_constant_override("separation", 6)
	cuerpo.visible = p.has_meta("nombrar")
	var b := PantallaLinea._boton("Ponerles nombre (opcional)", 13)
	b.name = "Nombrar"
	b.pressed.connect(func() -> void:
		cuerpo.visible = not cuerpo.visible
		if cuerpo.visible: p.set_meta("nombrar", true)
		else: p.remove_meta("nombrar"))
	col.add_child(b)
	if p.linea == "":
		cuerpo.add_child(Tema.etiqueta("Nombre de la línea", 12, Tema.TINTA, false, 700))
		var campo := Tema.campo(Idioma.t("Línea P%d") % (p.motor.estado.lineas_jugador.size() + 1), 30, p.nombre)
		_claro(campo)
		campo.text_changed.connect(func(t: String) -> void: p.nombre = t)
		cuerpo.add_child(campo)
	cuerpo.add_child(Tema.etiqueta("Estaciones, en orden", 12, Tema.TINTA, false, 700))
	var sug := sugeridos(p)
	for i in range(p.mapa.est.size()):
		var lugar := p.mapa.est[i]
		var c := Tema.campo("%d · %s" % [i + 1, sug[i]], 26, String(p.nombres.get(lugar, "")))
		_claro(c)
		c.text_changed.connect(func(t: String) -> void: p.nombres[lugar] = t)
		cuerpo.add_child(c)
	col.add_child(cuerpo)
	return col


static func _claro(c: LineEdit) -> void:
	## El campo de texto del juego, en claro: esta pantalla es de fondo blanco.
	c.add_theme_color_override("font_color", Tema.TINTA)
	c.add_theme_color_override("font_placeholder_color", Tema.GRIS_CLARO)
	c.add_theme_color_override("caret_color", Tema.TINTA)
	c.add_theme_stylebox_override("normal", Tema.caja(Color.WHITE, 10, Color("#C9C2B0"), 1))
	c.add_theme_stylebox_override("focus", Tema.caja(Color.WHITE, 10, Tema.TINTA, 2))


static func sugeridos(p: PantallaLinea) -> Array[String]:
	## Nombre sugerido por estación: el de la existente si combina y, si no, el de un lugar cercano.
	var sug := NombresEstacion.sugerir(LineasLibres._pares(p.mapa.est))
	var primera := 0 if p.linea == "" else 1
	for i in p.mapa.combina:
		var k := int(i) - primera
		if k >= 0 and k < sug.size() and String(p.mapa.combina[i]) != "":
			sug[k] = String(p.mapa.combina[i])
	var usados := {}
	if p.linea != "":
		for x in p.l.linea(p.linea)["nombres_estaciones"]:
			usados[String(x)] = true
	for k in range(sug.size()):
		sug[k] = _en_letrero(sug[k])
		var base := sug[k]
		var n := 2
		while usados.has(sug[k]):  # dos estaciones junto a la misma: no llevan el mismo nombre
			sug[k] = "%s %d" % [base.left(24), n]
			n += 1
		usados[sug[k]] = true
	return sug


static func _en_letrero(t: String) -> String:
	## Sin cortar palabras. NombresEstacion entrega sus nombres cortados en 22 letras justas; en un letrero caben 26. Los de las estaciones
	## reales van completos si caben.
	var tope := 26
	if t.length() == 22 and not UrbanoBase.datos()["estaciones"].any(func(e: Dictionary) -> bool: return String(e["n"]) == t):
		tope = 21
	if t.length() <= tope:
		return t
	var palabras := t.left(tope + 1).split(" ")
	palabras.resize(palabras.size() - 1)
	while palabras.size() > 1 and palabras[palabras.size() - 1].to_lower() in ["de", "del", "la", "las", "los", "el", "y"]:
		palabras.resize(palabras.size() - 1)
	return " ".join(palabras) if not palabras.is_empty() else t.left(tope)


static func ritmos(p: PantallaLinea) -> Control:
	## Normal o rápido: cuánto acorta, encarece y arriesga la obra.
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 6)
	v.add_child(Tema.etiqueta("Ritmo de la obra", 14, Tema.TINTA, true))
	var fila := HBoxContainer.new()
	fila.add_theme_constant_override("separation", 6)
	for r in p.l.cfg()["ritmos"]:
		var b := PantallaLinea._boton(Idioma.t(String(r["nombre"])), 13)
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		PantallaLinea._marcar(b, String(r["id"]) == p.ritmo)
		b.pressed.connect(func() -> void:
			p.ritmo = String(r["id"])
			p._analizar())
		fila.add_child(b)
	v.add_child(fila)
	var ra: Dictionary = p.l.cfg()["ritmos"][1]
	v.add_child(Tema.etiqueta(Idioma.t("El rápido tarda %d %% menos, cuesta %d %% más y suma %s de riesgo.") % [roundi((1.0 - float(ra["plazo"])) * 100.0), roundi((float(ra["costo"]) - 1.0) * 100.0), Tema.num(float(ra["riesgo"]))], 11, Tema.GRIS_CLARO))
	return v
