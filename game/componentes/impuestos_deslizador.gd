class_name ImpuestosDeslizador
extends RefCounted
## R2-interfaz (23-dic-2026, evaluación de la interfaz: «Hacienda» 58): los impuestos como un deslizador de −N a +N (leyes.json ›
## ajustes_rapidos › impuestos › nivel_max). Mover la perilla no cambia nada: muestra el efecto del cambio («Si confirmas: …») y
## el costo; «Confirmar» lo hace con la misma acción de antes (MotorAjustes.mover_impuestos, un paso por vez). Solo presentación.


static func crear(motor: MotorTurno, avisar: Callable, al_cambiar: Callable) -> Control:
	var aj: MotorAjustes = motor.mod.ajustes
	var cfg: Dictionary = motor.catalogo_leyes["ajustes_rapidos"]["impuestos"]
	var tope := int(cfg["nivel_max"])
	var actual := aj.nivel_impuestos()
	var caja := VBoxContainer.new()
	caja.name = "DeslizadorImpuestos"
	caja.add_theme_constant_override("separation", 4)
	var marcas := HBoxContainer.new()
	for k in range(-tope, tope + 1):
		var l := Tema.etiqueta_corta(("%+d" % k) if k != 0 else "0", roundi(11.0 * Ajustes.escala_boton()), Tema.ORO if k == actual else Tema.TEXTO_SUAVE, k == actual)
		l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		marcas.add_child(l)
	caja.add_child(marcas)
	var s := HSlider.new()
	s.name = "NivelImpuestos"
	s.min_value = -tope
	s.max_value = tope
	s.step = 1
	s.value = actual
	s.tick_count = tope * 2 + 1
	s.ticks_on_borders = true
	s.custom_minimum_size = Vector2(0, Tema.TACTIL)
	s.accessibility_name = Idioma.t("Nivel de impuestos")
	caja.add_child(s)
	var efecto := Tema.etiqueta("", 12, Tema.TEXTO, false, 600)
	efecto.name = "EfectoImpuestos"
	efecto.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	caja.add_child(efecto)
	var confirmar := Tema.boton(Idioma.t("Confirmar el nivel"), Tema.ORO, Tema.TINTA, 14, 48)
	confirmar.name = "ConfirmarImpuestos"
	caja.add_child(confirmar)
	var pintar := func(v: float) -> void:
		var dir := signi(roundi(v) - actual)
		efecto.text = texto_efecto(motor, dir)
		confirmar.disabled = dir == 0 or not bool(aj.verificar_impuestos(dir)["ok"])
		if roundi(v) - actual > 1 or roundi(v) - actual < -1:
			efecto.text += " " + Idioma.t("Se cambia un nivel por vez.")
	s.value_changed.connect(pintar)
	pintar.call(float(actual))
	confirmar.pressed.connect(func() -> void:
		var dir := signi(roundi(s.value) - actual)
		if dir == 0:
			return
		var r := aj.mover_impuestos(dir)
		avisar.call((Idioma.t("Impuestos: nivel %+d.") % int(r["nivel"])) if bool(r["ok"]) else Razones.texto(r))
		al_cambiar.call())
	return caja


static func texto_efecto(motor: MotorTurno, dir: int) -> String:
	## «Mueve la perilla…» sin cambio; si no, el efecto de bajar o subir un nivel y por qué no se puede, si es el caso.
	if dir == 0:
		return Idioma.t("Mueve la perilla para ver el efecto antes de confirmar.")
	var cfg: Dictionary = motor.catalogo_leyes["ajustes_rapidos"]["impuestos"]
	var nombres := {"fiscal": Idioma.t("caja fiscal"), "aprobacion": Idioma.t("aprobación"), "capital": Idioma.t("capital")}
	var txt: Array[String] = []
	for ef in cfg["subir" if dir > 0 else "bajar"]:
		txt.append("%s %s" % [nombres.get(String(ef["ind"]), String(ef["ind"])), Tema.signo(float(ef["delta"]))])
	var r: Dictionary = motor.mod.ajustes.verificar_impuestos(dir)
	var base := Idioma.t("Si confirmas: %s.") % ", ".join(txt)
	return base if bool(r["ok"]) else base + " " + Razones.texto(r)
