class_name PistasEscritorio
extends RefCounted
## Windows: cursor de mano y pista (tooltip) al pasar el ratón por cualquier botón (dueño, 8-dic-2026, §EF punto 8: «8 a»).
## Si el botón no trae su propia pista, al entrar el ratón se usa su texto (o su meta «ayuda» si es solo un ícono). En Android no hace nada.


static func enganchar(b: BaseButton) -> void:
	if not Disposicion.escritorio:
		return
	b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	if not b.mouse_entered.is_connected(completar.bind(b)):  # un botón que cambia de lugar vuelve a entrar al árbol
		b.mouse_entered.connect(completar.bind(b))


## Rellena la pista vacía del botón con su texto (el texto puede cambiar después de crearlo, por eso se lee al entrar el ratón).
static func completar(b: BaseButton) -> void:
	if not is_instance_valid(b) or b.tooltip_text != "":
		return
	b.tooltip_text = pista(b)


static func pista(b: BaseButton) -> String:
	if b.has_meta("ayuda"):
		return String(b.get_meta("ayuda"))
	if b is Button:
		return (b as Button).text.strip_edges().replace("\n", " ")
	return ""
