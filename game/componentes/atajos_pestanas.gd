class_name AtajosPestanas
extends RefCounted
## Mejora #28 (dueño, 9-dic-2026): atajos de teclado para las pestañas en Windows. Las teclas 1 a 5 ya eligen carta
## (AtajosDia), así que las pestañas usan F1 a F6 o Ctrl+1 a Ctrl+6. La decisión es una función pura (se prueba sin ventana).

const PESTANAS := ["mapa", "comite", "congreso", "gabinete", "nacion", "transporte"]


## Pestaña de un evento de teclado («mapa», «comite», …, «transporte») o "" si no es un atajo de pestaña.
static func accion(ev: InputEvent) -> String:
	var k := ev as InputEventKey
	if k == null or not k.pressed or k.echo or k.alt_pressed or k.meta_pressed:
		return ""
	var i := -1
	if k.keycode >= KEY_F1 and k.keycode <= KEY_F6 and not k.ctrl_pressed:
		i = k.keycode - KEY_F1
	elif k.ctrl_pressed and k.keycode >= KEY_1 and k.keycode <= KEY_6:
		i = k.keycode - KEY_1
	return PESTANAS[i] if i >= 0 else ""


## Texto del atajo de una pestaña, para su pista al pasar el ratón (#29): «F2 o Ctrl+2».
static func atajo(pestana: String) -> String:
	var i := PESTANAS.find(pestana)
	return "" if i < 0 else Idioma.t("F%d o Ctrl+%d") % [i + 1, i + 1]


## Ejecuta el atajo en la pantalla del día. Devuelve true si lo era.
static func ejecutar(dia: PantallaDia, ev: InputEvent) -> bool:
	var p := accion(ev)
	if p == "":
		return false
	dia.get_viewport().set_input_as_handled()
	if p == "transporte":
		dia._abrir_urbano()
	else:
		dia._abrir_panel(p)
	return true


## #29: pista con el atajo en cada botón de la barra inferior (solo Windows; en el teléfono no hay pistas).
static func pistas(nav: Control) -> void:
	if not Disposicion.escritorio:
		return
	for p in PESTANAS:
		var b := nav.find_child("Nav_" + String(p), true, false) as Control
		if b == null:
			continue
		var etq := b.find_children("*", "Label", true, false)
		var nombre := String((etq[0] as Label).text) if not etq.is_empty() else String(p).capitalize()
		b.tooltip_text = "%s (%s)" % [nombre, atajo(p)]
