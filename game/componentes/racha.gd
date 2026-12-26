class_name Racha
extends RefCounted
## Mejora #62 (dueño, 9-dic-2026): indicador de racha en la cabecera del día: cuántas semanas seguidas subió tu aprobación
## nacional. Lee el registro del motor (`cierre_turno` guarda la aprobación de cada semana, el mismo que usa GraficoMandato);
## solo presentación, no toca el estado. Se ve desde 2 semanas seguidas al alza.

const MINIMO := 2


## Semanas seguidas, contando hacia atrás desde la última cerrada, en que la aprobación subió respecto de la anterior
## (redondeada a la décima, para que un cambio invisible no cuente). Se corta en el inicio de cada periodo.
static func semanas(registro: Array) -> int:
	var serie: Array[float] = []
	for a in registro:
		var t := String(a.get("tipo", ""))
		if t == "periodo_nuevo":
			serie.clear()
		elif t == "cierre_turno":
			serie.append(snappedf(float(a.get("detalle", {}).get("aprobacion", 0.0)), 0.1))
	var n := 0
	for i in range(serie.size() - 1, 0, -1):
		if serie[i] > serie[i - 1]:
			n += 1
		else:
			break
	return n


const ANCHO_JUNTAS := 600.0  # ancho desde el que la racha y la luna de miel comparten la línea de la fecha


static func texto(n: int) -> String:
	return Idioma.t("Racha %d sem") % n  # corto: comparte la línea de la fecha con la luna de miel y el evento


## Crea (la primera vez) y pinta la píldora junto a la fecha. `refs["luna"]` está en la misma línea de la cabecera.
static func pintar(refs: Dictionary, motor: MotorTurno) -> void:
	var lbl := refs.get("racha", null) as Label
	if lbl == null:
		var linea := (refs["luna"] as Control).get_parent()
		lbl = Tema.etiqueta_corta("", 10, Tema.TINTA, true)
		lbl.name = "Racha"
		var caja := Tema.caja(Tema.bien(), 8, Color(0, 0, 0, 0), 0)
		caja.content_margin_left = 6.0
		caja.content_margin_right = 6.0
		lbl.add_theme_stylebox_override("normal", caja)
		lbl.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		lbl.tooltip_text = "Semanas seguidas en que subió tu aprobación nacional"
		linea.add_child(lbl)
		linea.move_child(lbl, (refs["luna"] as Control).get_index() + 1)
		refs["racha"] = lbl
	var n := semanas(motor.estado.registro_acciones)
	# En vertical (menos de 600 px) la luna de miel, la racha y el rayo con «10 · tope» no caben en una línea con letra ×1,5: la cabecera
	# medía 418 px a 390 y sacaba el día de la pantalla. Mientras se ve la luna de miel manda ella; la racha vuelve cuando se apaga.
	var angosto := lbl.is_inside_tree() and lbl.get_viewport_rect().size.x < ANCHO_JUNTAS
	lbl.visible = n >= MINIMO and not (angosto and bool((refs["luna"] as Control).visible))
	lbl.text = texto(n)
