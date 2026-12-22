class_name PanelCampana
extends RefCounted
## Campaña activa (docs/DECISIONES.md §CV): el presupuesto de campaña, el armador del spot de la franja (apertura + mensaje + cierre, con la
## coherencia de tono a la vista) y el trabajo en terreno por región. Vive en el panel «Nación» durante la campaña. Solo presentación: todo
## lo decide MotorCampana.

const TONOS := {"cercania": "Cercanía", "esperanza": "Esperanza", "cambio": "Cambio", "orden": "Orden"}
const PARTES := [["aperturas", "a", "1. Apertura"], ["mensajes", "b", "2. Mensaje"], ["cierres", "c", "3. Cierre"]]


static func texto_spot(motor: MotorTurno, sel: Dictionary) -> String:
	## Lo que rendiría el spot elegido: «2 de 3 partes con el mismo tono · rinde ×1,1 · Aprobación +1,3».
	var cfg: Dictionary = motor.catalogo_leyes["campana_activa"]["spot"]
	if String(sel["a"]) == "" or String(sel["b"]) == "" or String(sel["c"]) == "":
		return Idioma.t("Elige una apertura, un mensaje y un cierre. Si comparten tono, el mensaje rinde más.")
	var coh := motor.mod.campana.coherencia(String(sel["a"]), String(sel["b"]), String(sel["c"]))
	var c := coh * motor.mod.campana.factor_momento(String(sel["b"]))  # C9: el momento de la campaña
	var iguales := 1
	for k in cfg["coherencia"].keys():
		if is_equal_approx(float(cfg["coherencia"][k]), coh):
			iguales = int(k)
	var efectos: Array = []
	var riesgo := 0.0
	for x in cfg["mensajes"]:
		if String(x["id"]) == String(sel["b"]):
			for ef in x["efectos"]:
				efectos.append({"ind": ef["ind"], "delta": float(ef["delta"]) * c})
	for x in cfg["cierres"]:
		if String(x["id"]) == String(sel["c"]):
			riesgo = float(x.get("riesgo", 0.0))
	var base := Idioma.t("%s · rinde ×%s · %s") % [Idioma.t("Las 3 partes comparten tono") if iguales == 3 else (Idioma.t("2 de 3 partes comparten tono") if iguales == 2 else Idioma.t("Cada parte va por su lado")), Tema.dec(c), PanelRedes.texto_efectos(efectos)]
	return base if riesgo <= 0.0 else Idioma.t("%s · %d %% de riesgo de que el ataque se devuelva") % [base, roundi(100.0 * riesgo)]


static func texto_momento(motor: MotorTurno) -> String:
	## C9: «Vas detrás en la encuesta: los mensajes de Cambio rinden ×1,5 y los de Esperanza ×0,7.»
	var mo := motor.mod.campana.momento()
	var partes: Array[String] = []
	var tonos: Array = (mo["mult"] as Dictionary).keys()
	tonos.sort()
	for t in tonos:
		partes.append(Idioma.t("los de %s rinden ×%s") % [Idioma.t(String(TONOS.get(t, t))), Tema.dec(float(mo["mult"][t]))])
	var donde := Idioma.t("Vas detrás en la encuesta") if String(mo["situacion"]) == "detras" else Idioma.t("Vas adelante en la encuesta")
	if bool(mo["cohesion_baja"]):
		donde += Idioma.t(" y tu coalición está desordenada")
	return Idioma.t("%s: %s.") % [donde, ", ".join(partes)]


static func texto_resultado(r: Dictionary) -> String:
	if not bool(r.get("ok", false)):
		return Razones.texto(r)
	if r.has("salio_mal"):
		return "%s %s." % [Idioma.t("El spot salió mal:") if bool(r["salio_mal"]) else Idioma.t("Spot al aire:"), PanelRedes.texto_efectos(r["efectos"])]
	return Idioma.t("Hecho: %s.") % PanelRedes.texto_efectos(r["efectos"])


static func crear(motor: MotorTurno, regiones: Array, al_cambiar: Callable) -> Control:
	var col := FilasUI.col(10)
	col.name = "PanelCampana"
	col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var sc := FilasUI.scroll(col)
	sc.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_armar(col, motor, regiones, al_cambiar, {"a": "", "b": "", "c": "", "region": String(motor.estado.partido.get("region_bastion", regiones[0]["id"]))})
	return sc


static func _armar(col: VBoxContainer, motor: MotorTurno, regiones: Array, al_cambiar: Callable, sel: Dictionary) -> void:
	for h in col.get_children():
		col.remove_child(h)
		h.queue_free()
	var cfg: Dictionary = motor.catalogo_leyes["campana_activa"]
	var v := motor.mod.campana.vista()
	var rearmar := func() -> void: _armar(col, motor, regiones, al_cambiar, sel)
	var avisar := func(r: Dictionary) -> void:
		Feedback.sonar("decision")
		if al_cambiar.is_valid():
			al_cambiar.call(texto_resultado(r))
		rearmar.call()
	var fondo := Tema.etiqueta(Idioma.t("Presupuesto de campaña: %s de %s") % [Tema.dec(float(v["fondo"])), Tema.dec(float(cfg["fondo_inicial"]))], 13, Tema.ORO, false, 600)
	fondo.name = "Fondo"
	col.add_child(fondo)
	# --- Spot de la franja ---
	col.add_child(FilasUI.titulo("Spot para la franja de TV"))
	var puede_spot := int(v["spots_restantes"]) > 0 and not bool(v["spot_esta_semana"])
	col.add_child(Tema.etiqueta(Idioma.t("Te %s. Cuesta %s del presupuesto.") % [Idioma.t("queda 1 spot") if int(v["spots_restantes"]) == 1 else Idioma.t("quedan %d spots") % int(v["spots_restantes"]), Tema.dec(float(cfg["spot"]["costo_fondo"]))] if puede_spot else (Idioma.t("Ya grabaste un spot esta semana: vuelve la próxima.") if int(v["spots_restantes"]) > 0 else Idioma.t("Ya grabaste todos los spots de esta campaña.")), 12, Tema.TEXTO_SUAVE))
	if puede_spot:
		col.add_child(Tema.etiqueta(texto_momento(motor), 12, Tema.ORO))
		for parte in PARTES:
			var cuerpo := FilasUI.col(6)
			cuerpo.add_child(Tema.etiqueta_corta(String(parte[2]), 12, Tema.TEXTO, false, 600))
			var grilla := GridContainer.new()
			grilla.columns = 2
			grilla.add_theme_constant_override("h_separation", 6)
			grilla.add_theme_constant_override("v_separation", 6)
			for op in cfg["spot"][parte[0]]:
				var elegido := String(sel[parte[1]]) == String(op["id"])
				var b := Tema.boton("%s\n%s" % [String(op["nombre"]), Idioma.t(String(TONOS[op["tono"]]))], Tema.ORO if elegido else FilasUI.HONDO, Tema.TINTA if elegido else Tema.TEXTO, 12, 52)
				b.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
				b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
				b.set_meta("parte", "%s:%s" % [parte[1], op["id"]])
				b.pressed.connect(func() -> void:
					sel[parte[1]] = String(op["id"])
					rearmar.call())
				grilla.add_child(b)
			cuerpo.add_child(grilla)
			col.add_child(FilasUI.tarjeta(cuerpo))
		var previa := Tema.etiqueta(texto_spot(motor, sel), 12, Tema.TEXTO)
		previa.name = "PreviaSpot"
		col.add_child(previa)
		var grabar := Tema.boton("Grabar y emitir el spot", Tema.ORO, Tema.TINTA, 14, 48)
		grabar.name = "GrabarSpot"
		grabar.disabled = not bool(motor.mod.campana.verificar_spot(String(sel["a"]), String(sel["b"]), String(sel["c"]))["ok"])
		grabar.pressed.connect(func() -> void:
			var r := motor.mod.campana.grabar_spot(String(sel["a"]), String(sel["b"]), String(sel["c"]))
			if bool(r["ok"]):
				sel["a"] = ""; sel["b"] = ""; sel["c"] = ""
			avisar.call(r))
		col.add_child(grabar)
	# --- Trabajo en terreno ---
	col.add_child(FilasUI.titulo("Trabajo en terreno"))
	if bool(v["terreno_esta_semana"]):
		col.add_child(Tema.etiqueta("Ya saliste a terreno esta semana: vuelve la próxima.", 12, Tema.TEXTO_SUAVE))
	else:
		var elegir := OptionButton.new()
		elegir.name = "RegionTerreno"
		elegir.custom_minimum_size = Vector2(0, 44)
		elegir.add_theme_font_size_override("font_size", 13)
		for i in range(regiones.size()):
			elegir.add_item("%s · %d %%" % [NombreRegion.largo(String(regiones[i]["nombre"])), roundi(float(motor.estado.aprobacion_regional.get(regiones[i]["id"], 0.0)))], i)
			if String(regiones[i]["id"]) == String(sel["region"]):
				elegir.select(i)
		elegir.item_selected.connect(func(i: int) -> void: sel["region"] = String(regiones[i]["id"]))
		col.add_child(elegir)
		for a in cfg["terreno"]:
			var ok := bool(motor.mod.campana.verificar_terreno(String(a["id"]), String(sel["region"]))["ok"])
			var b := Tema.boton(Idioma.t("%s · cuesta %s\n%s %s (%s)") % [String(a["nombre"]), Tema.dec(float(a["costo_fondo"])), String(a["descripcion"]), PanelRedes.texto_efectos(a["efectos"]), Idioma.t("en la región elegida") if bool(a["regional"]) else Idioma.t("en todo el país")], FilasUI.HONDO, Tema.TEXTO, 12, 56)
			b.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			b.set_meta("terreno", String(a["id"]))
			b.disabled = not ok
			b.pressed.connect(func() -> void: Feedback.sonar("multitud"); avisar.call(motor.mod.campana.terreno(String(a["id"]), String(sel["region"]))))  # ítem 69: multitud lejana en la gira
			col.add_child(b)
	col.add_child(FilasUI.nota("Presupuesto y efectos ilustrativos: no son el gasto electoral real."))
