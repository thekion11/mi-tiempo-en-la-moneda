class_name SeccionDesenlace
extends RefCounted
## Pantalla de fin (14-dic-2026, «más finales distintos según tu legado, y logros para rejugar»): el resto del epílogo del final
## (Desenlaces: párrafos 2 en adelante; el primero va bajo el título), «Qué fue de ellos» con la cara de cada personaje y su destino, y
## los logros para rejugar que cumpliste en este periodo (los nuevos en oro). Solo presentación.

const EMOCION := {"traicion": "molesto", "leal": "contento", "hacienda_bien": "contento", "hacienda_mal": "preocupado",
	"opositor_gana": "contento", "opositor_crisis": "contento", "opositor_pierde": "preocupado", "opositor_renida": "preocupado"}


static func epilogo(fin: Dictionary) -> Control:
	## Párrafos del relato después del primero y los destinos de los personajes. null si el final no trae relato (catálogo clásico).
	var parrafos: Array = fin.get("parrafos", [])
	var destinos: Array = fin.get("destinos", [])
	if parrafos.size() < 2 and destinos.is_empty():
		return null
	var v := FilasUI.col(8)
	v.name = "Epilogo"
	v.add_child(FilasUI.titulo("Epílogo"))
	for p in parrafos.slice(1):
		var l := Tema.etiqueta(String(p), 13, Tema.TEXTO)
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		v.add_child(l)
	if not destinos.is_empty():
		v.add_child(FilasUI.titulo("Qué fue de ellos"))
		for d in destinos:
			v.add_child(_destino(d))
		v.add_child(FilasUI.nota("Personajes ficticios."))
	return v


static func _destino(d: Dictionary) -> Control:
	var h := HBoxContainer.new()
	h.name = "Destino_" + String(d["id"])
	h.add_theme_constant_override("separation", 10)
	var cara := PersonajePixel.new()
	cara.id = String(d["id"])
	cara.nombre = String(d["nombre"])
	cara.encuadre = "cara"
	cara.escala = 2
	cara.animado = false
	cara.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	cara.emocion(String(EMOCION.get(String(d.get("clave", "")), "neutral")))
	h.add_child(cara)
	var t := FilasUI.col(1)
	t.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	t.add_child(Tema.etiqueta(Idioma.t(String(d["nombre"])), 13, Tema.ORO, true, 600))
	if String(d["cargo"]) != "":
		var c := Tema.etiqueta(String(d["cargo"]), 10, Tema.TEXTO_SUAVE)
		c.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		t.add_child(c)
	var x := Tema.etiqueta(Idioma.t(String(d["texto"])), 12, Tema.TEXTO)
	x.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	t.add_child(x)
	h.add_child(t)
	return FilasUI.tarjeta(h, Tema.PANEL)


static func logros(motor: MotorTurno, nuevos: Dictionary) -> Control:
	## «Logros de esta partida»: los logros para rejugar que cumple el periodo (nuevos en oro, con la marca «Nuevo») y cuántos logros del
	## gobierno tienes. Con trucos, solo el aviso de que la partida no suma.
	var v := FilasUI.col(6)
	v.name = "LogrosPartida"
	v.add_child(FilasUI.titulo("Logros de esta partida"))
	if motor.mod.trucos.con_trucos():
		v.add_child(Tema.etiqueta("Partida con trucos: no suma logros a tu colección.", 12, Tema.TEXTO_SUAVE))
		return v
	var cumplidos: Array = nuevos.get("carrera", [])
	var recien: Array = nuevos.get("logros", [])
	var flujo := HFlowContainer.new()
	flujo.add_theme_constant_override("h_separation", 6)
	flujo.add_theme_constant_override("v_separation", 6)
	for l in LogrosCarrera.catalogo(motor.catalogo_leyes):
		if cumplidos.has(String(l["id"])):
			flujo.add_child(_chip(String(LogrosCarrera.texto(l)["nombre"]), recien.has(String(l["id"]))))
	if flujo.get_child_count() > 0:
		v.add_child(flujo)
	else:
		var n := Tema.etiqueta("Esta vez no cumpliste logros para rejugar. En «Finales y logros» del menú ves cuáles te faltan.", 12, Tema.TEXTO_SUAVE)
		n.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		v.add_child(n)
		flujo.queue_free()
	var lg := motor.mod.logros.catalogo()
	if not lg.is_empty():
		var hechos := lg.filter(func(x: Dictionary) -> bool: return bool(x["logrado"])).size()
		v.add_child(Tema.etiqueta(Idioma.t("Logros del gobierno: %d de %d") % [hechos, lg.size()], 12, Tema.TEXTO_SUAVE))
	return v


static func _chip(nombre: String, nuevo: bool) -> Control:
	var p := PanelContainer.new()
	p.name = "Logro"
	p.add_theme_stylebox_override("panel", Tema.caja(Color("#0F3150") if nuevo else Tema.PANEL, 12, Tema.ORO if nuevo else Color(0, 0, 0, 0), 1))
	var l := Tema.etiqueta_corta((Idioma.t("Nuevo · ") if nuevo else "") + nombre, 12, Tema.ORO if nuevo else Tema.TEXTO, nuevo)
	p.add_child(l)
	return p
