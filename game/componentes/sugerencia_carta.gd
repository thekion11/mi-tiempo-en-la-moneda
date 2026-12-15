class_name SugerenciaCarta
extends RefCounted
## Primera semana guiada (mejora #79 de docs/MEJORAS_PRUEBA_03DIC.md): en la primera semana de la campaña y en las primeras
## semanas del primer gobierno, la asistente sugiere una carta para jugar (AsistenteSemana.lineas) y la mano la marca con un
## contorno verde que late suave (quieto con «Reducir movimiento» o sin animaciones). La sugerencia se apaga en cuanto juegas
## una carta esa semana, y con Ajustes › «Asistente de la semana» apagado.
## Heurística simple, solo presentación (no toca el motor): entre las cartas que alcanzas a pagar (y que la caja paga entera),
## primero la que cumple una promesa de campaña; si no, la que más aprobación da por movimiento; si ninguna da aprobación,
## la más barata. A igualdad, la que llegó primero a la mano.

const SEMANAS_GOBIERNO := 2  # semanas guiadas al empezar el primer gobierno (solo interfaz, no es balance)
const SEMANAS_CAMPANA := 1  # semanas guiadas al empezar la campaña


## ¿Toca sugerir esta semana? Primer ciclo de la carrera, semanas guiadas y sin cartas jugadas aún esta semana.
static func activa(motor: MotorTurno) -> bool:
	if motor == null or not Ajustes.asistente:
		return false
	var e := motor.estado
	if e.ciclo != 1:
		return false
	var guiada := (e.etapa == "campana" and e.turno_actual <= SEMANAS_CAMPANA) or (e.etapa == "gobierno" and e.turno_actual <= SEMANAS_GOBIERNO)
	return guiada and not jugo_esta_semana(motor)


## ¿Ya jugaste (o delegaste) una carta esta semana?
static func jugo_esta_semana(motor: MotorTurno) -> bool:
	var e := motor.estado
	for i in range(e.registro_acciones.size() - 1, -1, -1):
		var a: Dictionary = e.registro_acciones[i]
		if int(a["turno"]) != e.turno_actual or String(a.get("etapa", e.etapa)) != e.etapa:
			break
		if String(a["tipo"]) == "carta":
			return true
	return false


## Aprobación que suma la carta (sus efectos sobre «aprobacion»).
static func aprobacion(carta: Dictionary) -> float:
	var t := 0.0
	for ef in carta.get("efectos", []):
		if String((ef as Dictionary).get("ind", "")) == "aprobacion":
			t += float((ef as Dictionary).get("delta", 0.0))
	return t


## Índice en la mano de la mejor carta según la heurística, sin mirar la semana (-1 si no alcanza para ninguna).
static func mejor(motor: MotorTurno) -> int:
	var e := motor.estado
	var prom := ManoUI.promesas_pendientes(motor)
	var elegido := -1
	var mejor_puntaje := -INF
	var barata := -1
	var costo_barata := 1 << 30
	for i in range(e.mano.size()):
		var c: Dictionary = e.mano[i]
		var v := motor.vista_carta(i)
		if not bool(v["alcanza"]) or not bool(v.get("fiscal_ok", true)):
			continue
		var costo := maxi(1, int(v["costo"]))
		if costo < costo_barata:
			costo_barata = costo
			barata = i
		var ap := aprobacion(c)
		var es_promesa := prom.has(String(c.get("id", "")))
		if ap <= 0.0 and not es_promesa:
			continue
		var puntaje := ap / float(costo) + (1000.0 if es_promesa else 0.0)
		if puntaje > mejor_puntaje:
			mejor_puntaje = puntaje
			elegido = i
	return elegido if elegido >= 0 else barata


## Índice de la carta sugerida hoy (-1 si no toca sugerir o no hay).
static func sugerida(motor: MotorTurno) -> int:
	return mejor(motor) if activa(motor) else -1


## Frase de la asistente sobre la carta sugerida ("" si no hay).
static func texto(motor: MotorTurno) -> String:
	var i := sugerida(motor)
	if i < 0:
		return ""
	var c: Dictionary = motor.estado.mano[i]
	var costo := int(motor.vista_carta(i)["costo"])
	var titulo := String(c.get("titulo", ""))
	var por_que := ""
	if ManoUI.promesas_pendientes(motor).has(String(c.get("id", ""))):
		por_que = Idioma.t("cumple una promesa de campaña")
	elif aprobacion(c) > 0.0:
		por_que = Idioma.t("sube la aprobación (%s) y cuesta %s") % [Tema.signo(aprobacion(c)), Tema.cuantos(costo, "movimiento", "movimientos")]
	else:
		por_que = Idioma.t("es la más barata (%s) y te deja movimientos para otra") % Tema.cuantos(costo, "movimiento", "movimientos")
	return Idioma.t("Para partir, te sugiero «%s»: %s. La marqué en verde en tu mano.") % [titulo, por_que]


## Contorno verde que late sobre la carta sugerida (encima de la carta, sin tapar los toques). Late con self_modulate, no con
## modulate: el pulso es a propósito y no cuenta como animación a medias (tests/test_animaciones_completas.gd).
static func marcar(c: Control) -> Panel:
	var h := Panel.new()
	h.name = "MarcoSugerida"
	h.mouse_filter = Control.MOUSE_FILTER_IGNORE
	h.set_anchors_preset(Control.PRESET_FULL_RECT)
	for lado in ["offset_left", "offset_top"]:
		h.set(lado, -4.0)
	for lado in ["offset_right", "offset_bottom"]:
		h.set(lado, 4.0)
	var sb := StyleBoxFlat.new()
	sb.draw_center = false
	sb.bg_color = Color(Tema.SUBE, 0.0)
	sb.set_corner_radius_all(16)
	sb.border_color = Tema.SUBE
	sb.set_border_width_all(3)
	sb.shadow_color = Color(Tema.SUBE, 0.45)
	sb.shadow_size = 8
	h.add_theme_stylebox_override("panel", sb)
	c.add_child(h)
	if Movimiento.activo() and not Ajustes.reducir:
		h.self_modulate.a = 0.45
		var tw := h.create_tween().set_loops()
		tw.tween_property(h, "self_modulate:a", 1.0, 0.8).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
		tw.tween_property(h, "self_modulate:a", 0.45, 0.8).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	return h
