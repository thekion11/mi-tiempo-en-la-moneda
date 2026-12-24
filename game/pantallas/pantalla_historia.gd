class_name PantallaHistoria
extends Control
## «Modo historia» (ronda 13, «Súmalas todas», dueño, 16-dic-2026: «Modo historia corto: un mandato de 1 año con objetivos fijos,
## para quien no quiere jugar 4 años.»), capa sobre el menú: los escenarios ficticios de un año de gobierno, cada uno con su
## situación de partida, sus objetivos y tu mejor resultado, y el botón para jugarlo. Datos en data/leyes.json › modo_historia.

signal jugar(partido: Dictionary, semilla: int)

var datos: Dictionary = {}
var hay_guardado: bool = false

const NOMBRES_IND := {"aprobacion": "Aprobación", "capital": "Capital", "cohesion": "Cohesión", "fiscal": "Caja fiscal", "riesgo_ejecucion": "Riesgo"}


func _ready() -> void:
	set_meta("atras", queue_free)  # botón Atrás de Android y Esc
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var fondo := ColorRect.new()
	fondo.color = Tema.OCEANO
	fondo.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(fondo)
	Tapa.cubrir(self, false)
	var mc := MarginContainer.new()
	mc.set_anchors_preset(Control.PRESET_FULL_RECT)
	for lado in ["left", "right"]:
		mc.add_theme_constant_override("margin_" + lado, roundi(Disposicion.lado(20.0, 760.0)))
	mc.add_theme_constant_override("margin_top", roundi(maxf(40.0, Tema.margen_superior() + 8.0)))
	mc.add_theme_constant_override("margin_bottom", 24)
	add_child(mc)
	var col := FilasUI.col(10)
	mc.add_child(col)
	col.add_child(Tema.etiqueta(Idioma.t("MODO HISTORIA"), 11, Tema.ORO, true))
	col.add_child(Tema.etiqueta(Idioma.t("Un año en La Moneda"), FilasUI.TAM_TITULO_PANTALLA, Tema.TEXTO, true))
	col.add_child(Tema.etiqueta(Idioma.t("Escenarios cortos: gobiernas un año desde la primera semana, con un punto de partida y objetivos fijos. Cada objetivo cumplido suma hacia tres estrellas."), 12, Tema.TEXTO_SUAVE))
	var lista := FilasUI.col(12)
	col.add_child(FilasUI.scroll(lista))
	if hay_guardado:
		lista.add_child(Tema.etiqueta(Idioma.t("Jugar un escenario reemplaza la partida guardada en esta ranura."), 12, Tema.CREMA))
	for esc in ModoHistoria.escenarios(datos["leyes"]):
		lista.add_child(tarjeta(esc))
	lista.add_child(FilasUI.nota(Idioma.t("Escenarios ficticios: los gobiernos, los partidos y las cifras son inventados. Tus mejores resultados se guardan solo en este dispositivo.")))
	var cerrar := Tema.boton_secundario(Idioma.t("Cerrar"), Tema.CREMA, 48.0)
	if Disposicion.activa():
		cerrar.custom_minimum_size.x = 360.0
		cerrar.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	cerrar.pressed.connect(queue_free)
	col.add_child(cerrar)
	Movimiento.escalonar(lista, 0.0, 0.04)


func tarjeta(esc: Dictionary) -> Control:
	## Un escenario: nombre y tu mejor resultado, la situación, el punto de partida, los objetivos y «Jugar este año».
	var v := FilasUI.col(6)
	var cab := HBoxContainer.new()
	cab.add_theme_constant_override("separation", 8)
	var nom := Tema.etiqueta(Idioma.t(String(esc["nombre"])), 17, Tema.ORO, true)
	nom.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	cab.add_child(nom)
	var mejor := RegistroHistoria.mejor(String(esc["id"]))
	var est := ObjetivosHistoria.estrellas(int(mejor.get("estrellas", 0)), 3, 16.0)
	est.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	est.modulate.a = 1.0 if not mejor.is_empty() else 0.45
	cab.add_child(est)
	v.add_child(cab)
	v.add_child(Tema.etiqueta(Idioma.t(String(esc["resumen"])), 13, Tema.TEXTO))
	var partes: Array[String] = []
	for k in NOMBRES_IND:
		if (esc.get("indicadores", {}) as Dictionary).has(k):
			var x := float(esc["indicadores"][k])
			partes.append("%s %s" % [Idioma.t(String(NOMBRES_IND[k])), (Tema.dec(x, 0) + " %") if k == "aprobacion" else Tema.dec(x, 0)])
	var pt: Dictionary = esc["partido"]
	v.add_child(Tema.etiqueta(Idioma.t("Partida: %s (%s) · %s") % [String(pt["nombre"]), String(pt["sigla"]), " · ".join(partes)], 11, Tema.TEXTO_SUAVE))
	v.add_child(Tema.etiqueta(Idioma.t("OBJETIVOS"), 10, Tema.ORO, true))
	for o in esc["objetivos"]:
		var fila := HBoxContainer.new()
		fila.add_theme_constant_override("separation", 6)
		var ic := Icono.crear("dot", Tema.CREMA, 12.0)
		ic.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
		fila.add_child(ic)
		var t := Tema.etiqueta(Idioma.t(String(o["texto"])), 12, Tema.TEXTO)
		t.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		fila.add_child(t)
		v.add_child(fila)
	if not mejor.is_empty():
		v.add_child(Tema.etiqueta(Idioma.t("Tu mejor resultado: %d de %d objetivos (%s)") % [int(mejor.get("cumplidos", 0)), int(mejor.get("total", 0)), String(mejor.get("fecha", ""))], 11, Tema.CREMA))
	var b := Tema.boton(Idioma.t("Jugar este año"), Tema.ORO, Tema.TINTA, 14, 48)
	b.name = "Jugar_" + String(esc["id"])
	b.pressed.connect(func() -> void: jugar.emit(ModoHistoria.partido(esc, datos), int(esc["semilla"])))
	v.add_child(b)
	v.add_child(FilasUI.nota(Idioma.t(String(esc["contexto"]))))
	return FilasUI.tarjeta(v, Tema.PANEL, Color(Tema.ORO, 0.35))
