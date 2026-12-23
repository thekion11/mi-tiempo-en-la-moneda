class_name TecladoFoco
extends Node
## §R11 (accesibilidad): con teclado, Tab o una flecha sin nada enfocado llevan el foco al primer control usable de la pantalla, o del
## aviso abierto encima del día (evento, votación, hoja). En el día sin nada encima no hace nada: ahí mandan los atajos (AtajosDia).
## Lo crea main.gd (Accesible.iniciar); lee la pantalla actual de main (`_pantalla`).


func _unhandled_input(ev: InputEvent) -> void:
	var main := get_parent()
	var raiz: Node = main.get("_pantalla") if main != null else null
	if raiz is PantallaDia:
		var dia := raiz as PantallaDia
		var encima := dia._capa.get_children().filter(func(h: Node) -> bool: return h != dia._toast and not h.is_queued_for_deletion()) if dia._capa != null else []
		raiz = encima.back() if not encima.is_empty() else null
	if Accesible.foco_con_teclado(ev, raiz):
		get_viewport().set_input_as_handled()
