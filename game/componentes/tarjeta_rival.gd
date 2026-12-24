class_name TarjetaRival
extends RefCounted
## Rival de oposición con nombre (dueño, 16-dic-2026, «Súmalas todas»: «un líder que reacciona a tus decisiones y crece si te equivocas»).
## Tarjeta con su cara, su barra de fuerza, su última declaración, qué lo movió y qué pesará en la próxima elección (arriba de la pestaña
## Prensa y, en la campaña que sigue a tu gobierno, del muro) y su publicación fijada en el muro. Solo presentación: todo lo decide
## RivalNemesis. Textos en data/lineas_personajes.json › nemesis (elección determinista por número de reacción).

const NIVELES := {"debil": "Débil", "en_pie": "En pie", "fuerte": "Fuerte", "amenaza": "Amenaza"}
const CAUSAS := {"escandalo": "escándalo", "ley_rechazada": "ley rechazada", "crisis_mal": "crisis mal manejada", "choque": "choque en el gabinete",
	"renuncia": "renuncia", "ruptura": "ruptura de la coalición", "gira": "semana de gira", "debate_perdido": "debate perdido",
	"promesas_atrasadas": "promesas atrasadas", "ley_aprobada": "ley aprobada", "obra": "obra inaugurada", "crisis_bien": "crisis bien manejada",
	"promesa_cumplida": "promesa cumplida", "debate_ganado": "debate ganado"}
const _NADA := {}


static func _lineas() -> Dictionary:
	return FichasPersonajes.lineas().get("nemesis", _NADA)


static func _texto(bloque: String, reac: Dictionary) -> String:
	## Línea de la reacción («prensa» o «muro») con sus marcadores llenos; "" si no hay texto para ese hecho.
	var lista: Variant = (_lineas().get(bloque, _NADA) as Dictionary).get(String(reac.get("clave", "")))
	if not lista is Array or (lista as Array).is_empty():
		return ""
	var t := String(lista[int(reac.get("n", 0)) % (lista as Array).size()])
	var r := Idioma.ref(String(reac.get("ref", "")))  # la «ref» del estado va en español (no cambia con el idioma): se traduce al mostrarla
	return t.replace("{ref}", r).replace("{n}", r)


static func declaracion(reac: Dictionary) -> String:
	## Lo que dijo a la prensa en su última reacción.
	return _texto("prensa", reac)


static func publicacion(reac: Dictionary) -> String:
	## Lo que publicó en el muro en su última reacción.
	return _texto("muro", reac)


static func color_fuerza(f: float) -> Color:
	## Verde si está débil, oro en el medio, rojo si es una amenaza (para ti).
	return Tema.bien().lerp(Tema.ORO, clampf(f / 50.0, 0.0, 1.0)) if f < 50.0 else Tema.ORO.lerp(Tema.mal(), clampf((f - 50.0) / 30.0, 0.0, 1.0))


static func _cara(motor: MotorTurno, escala: int, emocion: String) -> PersonajePixel:
	var cara := PersonajePixel.new()
	cara.id = motor.mod.nemesis.id()
	cara.nombre = String(motor.mod.nemesis.ficha()["nombre"])
	cara.escala = escala
	cara.encuadre = "cara"
	cara.animado = false
	cara.emocion(emocion)
	cara.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	cara.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return cara


static func _emocion(f: float) -> String:
	return "contento" if f >= 60.0 else ("preocupado" if f < 25.0 else "neutral")


static func barra(f: float, umbrales: Array = []) -> Control:
	## Barra de fuerza 0 a 100 con sus tramos y la marca de hoy.
	var c := Control.new()
	c.name = "BarraFuerza"
	c.custom_minimum_size = Vector2(0, 14)
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	c.draw.connect(func() -> void:
		var w := c.size.x
		c.draw_rect(Rect2(0, 3, w, 8), Color(Tema.TEXTO, 0.15))
		c.draw_rect(Rect2(0, 3, w * clampf(f / 100.0, 0.0, 1.0), 8), color_fuerza(f))
		for u in umbrales:
			if float(u) <= 0.0:
				continue
			c.draw_rect(Rect2(w * float(u) / 100.0 - 0.5, 1, 1, 12), Color(Tema.TEXTO, 0.35))
		var x := clampf(w * f / 100.0, 2.0, w - 2.0)
		c.draw_rect(Rect2(x - 2.0, 0, 4, 14), Tema.CREMA))
	return c


static func tendencia(serie: Array) -> float:
	## Cuánto cambió la fuerza en las últimas 4 semanas (0 si no hay historia).
	if serie.size() < 2:
		return 0.0
	return float(serie[-1]) - float(serie[maxi(0, serie.size() - 5)])


static func linea_eleccion(motor: MotorTurno) -> String:
	## Qué pesará el rival en la elección: la que viene (gobierno) o la que corre (campaña).
	var nm := motor.mod.nemesis
	var el: Dictionary = nm.cfg()["eleccion"]
	var ef := clampf(-float(el["por_punto"]) * (nm.fuerza() - float(el["neutra"])), -float(el["tope"]), float(el["tope"]))
	var cuanto := Idioma.t("te restaría %s puntos de voto") % Tema.dec(absf(ef)) if ef < 0.0 else Idioma.t("te sumaría %s puntos de voto") % Tema.dec(ef)
	if nm.rival_eleccion() != "":
		return Idioma.t("Es tu rival en esta elección presidencial: hoy %s.") % cuanto
	return Idioma.t("Será tu rival en la próxima elección presidencial: con esta fuerza %s.") % cuanto


static func crear(motor: MotorTurno) -> PanelContainer:
	## Tarjeta completa del rival.
	var nm := motor.mod.nemesis
	var f := nm.fuerza()
	var col := FilasUI.col(6)
	col.name = "TarjetaRival"
	var cab := HBoxContainer.new()
	cab.add_theme_constant_override("separation", 10)
	cab.add_child(_cara(motor, 3, _emocion(f)))
	var quien := FilasUI.col(2)
	quien.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	quien.add_child(Tema.etiqueta(Idioma.t("TU RIVAL"), 10, Tema.ORO, true))
	quien.add_child(Tema.etiqueta(String(nm.ficha()["nombre"]), 15, Tema.TEXTO, true))
	quien.add_child(Tema.etiqueta(Idioma.t(String(nm.ficha()["rol"])), 11, Tema.TEXTO_SUAVE))
	cab.add_child(quien)
	col.add_child(cab)
	var t := tendencia(nm.serie())
	var fila := HBoxContainer.new()
	fila.add_theme_constant_override("separation", 8)
	var fuerza := Tema.etiqueta(Idioma.t("Fuerza %d de 100 · %s") % [roundi(f), Idioma.t(String(NIVELES.get(nm.nivel(), "")))], 13, color_fuerza(f), false, 600)
	fuerza.name = "Fuerza"
	fuerza.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	fila.add_child(fuerza)
	if absf(t) >= 0.5:
		var tend := Tema.etiqueta_corta(Idioma.t("%s en 4 semanas") % Tema.dec_signo(t, 0 if absf(t) >= 10.0 else 1), 11, Tema.mal() if t > 0.0 else Tema.bien())
		tend.name = "Tendencia"
		tend.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		fila.add_child(tend)
	col.add_child(fila)
	col.add_child(barra(f, nm.cfg()["niveles"]))
	var reac := nm.reaccion()
	if not reac.is_empty() and declaracion(reac) != "":
		col.add_child(Tema.etiqueta(Idioma.t("%s · semana %d") % [Idioma.t(String(_lineas().get("medio", "Declaración"))), int(reac["sem"])], 10, Tema.TEXTO_SUAVE))
		var dice := Tema.etiqueta("«%s»" % declaracion(reac), 13, Tema.TEXTO)
		dice.name = "Declaracion"
		col.add_child(dice)
	var causas := nm.causas()
	if not causas.is_empty():
		col.add_child(Tema.etiqueta(Idioma.t("Qué lo movió"), 11, Tema.TEXTO_SUAVE, false, 600))
		for i in range(causas.size() - 1, maxi(-1, causas.size() - 4), -1):
			var cz: Dictionary = causas[i]
			var d := float(cz["delta"])
			var txt := "%s %s%s" % [Tema.dec_signo(d), Idioma.t(String(CAUSAS.get(String(cz["clave"]), cz["clave"]))),
				(": " + Idioma.ref(String(cz["ref"]))) if String(cz["ref"]) != "" and String(cz["clave"]) != "promesas_atrasadas" else ""]
			col.add_child(Tema.etiqueta(txt, 11, Tema.mal() if d > 0.0 else Tema.bien()))
	else:
		col.add_child(Tema.etiqueta(Idioma.t("Tus errores lo hacen crecer y tus aciertos lo achican: escándalos, leyes rechazadas y crisis mal manejadas lo fortalecen; leyes aprobadas, obras y promesas cumplidas lo debilitan."), 11, Tema.TEXTO_SUAVE))
	var el := Tema.etiqueta(linea_eleccion(motor), 12, Tema.ORO)
	el.name = "Eleccion"
	col.add_child(el)
	col.add_child(FilasUI.nota("Personaje ficticio; cifras ilustrativas."))
	var tj := FilasUI.tarjeta(col, Tema.PANEL, color_fuerza(f))
	tj.name = "Rival"
	return tj


static func publicacion_muro(motor: MotorTurno) -> Control:
	## Su última publicación, fijada arriba del muro; null si todavía no reaccionó a nada.
	var nm := motor.mod.nemesis
	var reac := nm.reaccion()
	if reac.is_empty() or publicacion(reac) == "":
		return null
	var cuerpo := FilasUI.col(6)
	var cab := HBoxContainer.new()
	cab.add_theme_constant_override("separation", 8)
	cab.add_child(_cara(motor, 2, _emocion(nm.fuerza())))
	var quien := FilasUI.col(0)
	quien.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	quien.add_child(Tema.etiqueta_corta(String(nm.ficha()["nombre"]), 13, Tema.TEXTO, false, 600))
	quien.add_child(Tema.etiqueta_corta("%s · %s" % [String(_lineas().get("usuario", "")), Idioma.t("fijada")], 11, Tema.TEXTO_SUAVE))
	cab.add_child(quien)
	var chip := Tema.etiqueta_corta(Idioma.t("Tu rival"), 11, Tema.TINTA, false, 600)
	var caja := PanelContainer.new()
	caja.add_theme_stylebox_override("panel", Tema.caja(color_fuerza(nm.fuerza()), 10))
	caja.add_child(chip)
	caja.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	cab.add_child(caja)
	cuerpo.add_child(cab)
	cuerpo.add_child(Tema.etiqueta(publicacion(reac), 13, Tema.TEXTO))
	var tj := FilasUI.tarjeta(cuerpo, FilasUI.HONDO, color_fuerza(nm.fuerza()))
	tj.name = "PublicacionRival"
	return tj
