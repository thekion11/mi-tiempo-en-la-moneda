class_name NombrarLinea
extends RefCounted
## Nombres de la línea trazada y de sus estaciones, plegados bajo el análisis: lo que se deja vacío usa la sugerencia en gris.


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
		campo.text_changed.connect(func(t: String) -> void: p.nombre = t)
		cuerpo.add_child(campo)
	cuerpo.add_child(Tema.etiqueta("Estaciones, en orden", 12, Tema.TINTA, false, 700))
	var sug := p.sugeridos()
	for i in range(p.mapa.est.size()):
		var lugar := p.mapa.est[i]
		var c := Tema.campo("%d · %s" % [i + 1, sug[i]], 26, String(p.nombres.get(lugar, "")))
		c.text_changed.connect(func(t: String) -> void: p.nombres[lugar] = t)
		cuerpo.add_child(c)
	col.add_child(cuerpo)
	return col
