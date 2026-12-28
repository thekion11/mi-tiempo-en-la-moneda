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
	var campos: Array[LineEdit] = []
	for i in range(p.mapa.est.size()):
		var c := Tema.campo("%d · %s" % [i + 1, sug[i]], 26, String(p.nombres.get(p.mapa.id_de(i), "")))
		campos.append(c)
		_claro(c)
		c.text_changed.connect(func(t: String) -> void:
			p.nombrar(i, t)
			var nuevos := sugeridos(p)  # lo escrito ya no se le sugiere a otra
			for k in range(campos.size()):
				campos[k].placeholder_text = "%d · %s" % [k + 1, nuevos[k]])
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
	## Nombre sugerido por estación: el de la existente si combina y, si no, el de un lugar cercano. Ninguno se repite en la línea, con
	## lo que ya escribió el jugador, ni con una estación real o de otra línea suya con la que no combina.
	var sug := NombresEstacion.sugerir(LineasLibres._pares(p.mapa.est), true)
	var primera := 0 if p.linea == "" else 1
	var combina := {}
	for i in p.mapa.combina:
		var k := int(i) - primera
		if k >= 0 and k < sug.size() and String(p.mapa.combina[i]) != "":
			sug[k] = String(p.mapa.combina[i])
			combina[k] = true
	var ajenas := {}
	for e in UrbanoBase.datos().get("estaciones", []):
		ajenas[_en_letrero(String(e["n"])).to_lower()] = true
	var usados := {}
	for ln in p.l.propias():
		for parte in [ln] + (ln.get("ampliaciones", []) as Array):
			for x in parte["nombres_estaciones"]:
				(usados if String(ln["id"]) == p.linea else ajenas)[String(x).to_lower()] = true
	for k in range(sug.size()):
		usados[p.nombre_propio(k).to_lower()] = true
	for k in range(sug.size()):
		var entero := sug[k]
		var sin_lugar := entero == Idioma.t("Estación %d") % (k + 1)  # sin nada cerca: se cuenta, no se numera dos veces
		sug[k] = _en_letrero(entero)
		var n := k + 1 if sin_lugar else 0
		while usados.has(sug[k].to_lower()) or (ajenas.has(sug[k].to_lower()) and not combina.has(k)):
			n += 1
			sug[k] = Idioma.t("Estación %d") % n if sin_lugar else _en_letrero(entero, 23) + (" %d" % n if n > 1 else "")
		if p.nombre_propio(k) == "":  # la que ya tiene nombre no gasta su sugerencia
			usados[sug[k].to_lower()] = true
	return sug


static func _en_letrero(t: String, tope: int = 26) -> String:
	## El nombre en las letras que caben, sin cortar palabras: se quitan del principio y se conserva el punto cardinal («Hernando de
	## Magallanes Poniente» queda «Magallanes Poniente»).
	var palabras := t.split(" ", false)
	var quito := false
	while palabras.size() > 1 and " ".join(palabras).length() > tope:
		palabras.remove_at(0)
		quito = true
	while quito and palabras.size() > 1 and palabras[0] in ["de", "del", "la", "las", "los", "el", "y"]:
		palabras.remove_at(0)
	return " ".join(palabras).left(tope)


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
