class_name ZonaFicha
extends ScrollContainer
## La página abierta de la enciclopedia. Toma el foco para poder leerla con el teclado: flechas, Re Pág, Av Pág, Inicio y Fin la desplazan;
## al llegar a un borde, la flecha pasa al control vecino.

const PASO := 60


func _init() -> void:
	name = "ZonaFicha"
	horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	follow_focus = true
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	size_flags_vertical = Control.SIZE_EXPAND_FILL
	focus_mode = Control.FOCUS_ALL
	draw_focus_border = true
	add_theme_stylebox_override("focus", Tema.foco())


func _gui_input(ev: InputEvent) -> void:
	if not has_focus() or not ev is InputEventKey:
		return
	var paso := 0
	for par in [["ui_down", PASO], ["ui_up", -PASO], ["ui_page_down", roundi(size.y * 0.85)], ["ui_page_up", -roundi(size.y * 0.85)], ["ui_home", -1000000], ["ui_end", 1000000]]:
		if ev.is_action_pressed(par[0], true):
			paso = par[1]
	var antes := scroll_vertical
	if paso != 0:
		scroll_vertical = antes + paso
		if scroll_vertical != antes:
			accept_event()
