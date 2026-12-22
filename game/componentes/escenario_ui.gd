class_name EscenarioUI
extends RefCounted
## §FD, Fase 3: lo que un escenario cambia a la vista en la partida. El color propio de cada partido (una franja junto a su nombre
## en el panel de coalición; una partida sin escenario no trae colores y se ve igual que antes) y el jefe de bancada que el
## escenario nombra, que no es el presidente del partido (ese sale de data/figuras_entorno.json).


static func titulo_partido(p: Dictionary, texto: String, color_texto: Color) -> Control:
	var et := Tema.etiqueta(texto, 13, color_texto, true)
	var c := str(p.get("color", ""))
	if not (c.begins_with("#") and c.length() == 7 and Color.html_is_valid(c)):
		return et
	var fila := HBoxContainer.new()
	fila.add_theme_constant_override("separation", 8)
	var franja := ColorRect.new()
	franja.name = "ColorPartido"
	franja.color = Color(c)
	franja.custom_minimum_size = Vector2(6, 18)
	franja.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	fila.add_child(franja)
	et.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	fila.add_child(et)
	return fila


static func jefe_bancada(cab: Control, p: Dictionary, partido: Dictionary) -> void:
	## Una línea «Jefe de bancada» solo cuando el escenario lo nombra o el partido es nuevo del escenario.
	var esc: Variant = partido.get("escenario")
	if not Escenario.hay(esc):
		return
	var cambiar: Dictionary = (esc as Dictionary).get("partidos", {}).get("cambiar", {}) if (esc as Dictionary).get("partidos") is Dictionary else {}
	var nombrado: bool = p.has("basado_en") or (cambiar.get(String(p["id"])) is Dictionary and (cambiar[String(p["id"])] as Dictionary).has("lider_nombre"))
	var nombre := str((p.get("lider", {}) as Dictionary).get("nombre", ""))
	if nombrado and nombre != "":
		cab.add_child(Tema.etiqueta(Idioma.t("Jefe de bancada: %s") % nombre, 11, Tema.TEXTO_SUAVE))
