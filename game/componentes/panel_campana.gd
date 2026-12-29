class_name PanelCampana
extends RefCounted
## Campaña activa (docs/DECISIONES.md §CV): el presupuesto de campaña, el armador del spot de la franja (apertura + mensaje + cierre, con la
## coherencia de tono a la vista, y desde §R11 el público al que le hablas) y el trabajo en terreno por región. Vive en el panel «Nación» durante la campaña. Solo presentación: todo
## lo decide MotorCampana.

const TONOS := {"cercania": "Cercanía", "esperanza": "Esperanza", "cambio": "Cambio", "orden": "Orden"}
const PARTES := [["aperturas", "a", "1. Apertura"], ["mensajes", "b", "2. Mensaje"], ["cierres", "c", "3. Cierre"]]


static func texto_spot(motor: MotorTurno, sel: Dictionary) -> String:
	## Lo que rendiría el spot elegido: «2 de 3 partes con el mismo tono · rinde ×1,1 · Aprobación +1,3».
	var cfg: Dictionary = motor.catalogo_leyes["campana_activa"]["spot"]
	if String(sel["a"]) == "" or String(sel["b"]) == "" or String(sel["c"]) == "":
		return Idioma.t("Elige una apertura, un mensaje y un cierre. Si comparten tono, el mensaje rinde más.")
	var coh := motor.mod.campana.coherencia(String(sel["a"]), String(sel["b"]), String(sel["c"]))
	var pub := "" if String(sel.get("p", "general")) == "general" else String(sel.get("p", ""))
	var c := motor.mod.campana.multiplicador_spot(String(sel["a"]), String(sel["b"]), String(sel["c"]), pub)  # C9 y §R11: momento, público y semana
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
	var pu := Datos.por_id(cfg.get("publicos", []), pub)
	for ef in pu.get("efectos_extra", []):
		efectos.append({"ind": ef["ind"], "delta": float(ef["delta"])})
	var base := Idioma.t("%s · rinde ×%s · %s") % [Idioma.t("Las 3 partes comparten tono") if iguales == 3 else (Idioma.t("2 de 3 partes comparten tono") if iguales == 2 else Idioma.t("Cada parte va por su lado")), Tema.dec(c), PanelRedes.texto_efectos(efectos)]
	if not pu.is_empty():
		base = "%s\n%s: %s" % [base, Idioma.t(String(pu["nombre"])), Idioma.t(String(pu["descripcion"]))]
	return base if riesgo <= 0.0 else Idioma.t("%s · %d %% de riesgo de que el ataque se devuelva") % [base, roundi(100.0 * riesgo)]


static func _prefiere(publico: Dictionary) -> String:
	## §R11: segunda línea del botón de público antes de armar el spot: los tonos que más le llegan.
	var t: Dictionary = publico.get("tonos", {})
	var ks: Array = t.keys().filter(func(k: Variant) -> bool: return float(t[k]) > 1.0)
	ks.sort_custom(func(x: Variant, y: Variant) -> bool: return float(t[x]) > float(t[y]))
	if not ks.is_empty():
		return Idioma.t("Prefiere: %s") % ", ".join(ks.map(func(k: Variant) -> String: return Idioma.t(String(TONOS.get(k, k)))))
	return Idioma.t("Ordena tu partido") if publico.has("efectos_extra") else Idioma.t("Sin foco")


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


static func _queda(r: Dictionary) -> String:
	## §R9: lo que la acción deja para el día de la elección (la huella), además del efecto de la semana.
	var h: Dictionary = r.get("huella", {})
	var v := float(h.get("nac", 0.0)) + float(h.get("reg", 0.0))
	if absf(v) < 0.05:
		return ""
	return " " + (Idioma.t("Deja %s para el día de la elección en la región.") if absf(float(h.get("reg", 0.0))) > absf(float(h.get("nac", 0.0))) else Idioma.t("Deja %s para el día de la elección.")) % Tema.dec_signo(v)


static func texto_resultado(r: Dictionary) -> String:
	if not bool(r.get("ok", false)):
		return Razones.texto(r)
	if r.has("salio_mal"):
		var para := String(r.get("publico", ""))
		var cab := Idioma.t("El spot salió mal:") if bool(r["salio_mal"]) else (Idioma.t("Spot al aire:") if para == "" else Idioma.t("Spot al aire para %s:") % Idioma.t(String(r.get("publico_nombre", para))))
		return "%s %s.%s" % [cab, PanelRedes.texto_efectos(r["efectos"]), _queda(r)]
	if bool(r.get("salio_mal_terreno", false)):
		return Idioma.t("Salió mal: llegó poca gente o hubo incidentes.") + _queda(r)
	return Idioma.t("Hecho: %s.") % PanelRedes.texto_efectos(r["efectos"]) + _queda(r)


static func texto_huella(motor: MotorTurno) -> String:
	## §R9: cabecera del panel: el rival de esta campaña y lo que tu campaña ya dejó para el día de la elección.
	var cd := motor.mod.campana_dec
	var riv := cd.rival()
	var total := cd.nacional() + cd.equivalente_nacional()
	var pts := Idioma.t("%s puntos") % Tema.dec_signo(total)
	var t := Idioma.t("Tu campaña ya dejó %s para el día de la elección: lo de cada semana sube y baja, esto se queda.") % pts
	if absf(total) < 0.05:  # §R13: sin «+0,0» en la primera semana
		t = Idioma.t("Tu campaña aún no deja nada fijo para el día de la elección: lo que hagas cada semana se irá sumando aquí.")
	if not cd.regional().is_empty():  # §R13: el riel de regiones muestra la huella de cada una
		t += " " + Idioma.t("La cifra dorada junto a cada región, a la derecha del mapa, es lo que ya dejaste ahí.")
	if not riv.is_empty():
		t = Idioma.t("Rival: %s. %s") % [String(riv["nombre"]), Idioma.t(String(riv["perfil"]))] + "\n" + t
	return t


static func texto_terreno(motor: MotorTurno, a: Dictionary, region: String) -> String:
	## §R9: lo que dejaría la acción en la región elegida, su riesgo y si ya fuiste.
	var pv := motor.mod.campana_dec.previa_terreno(a, region if bool(a["regional"]) else "")
	if pv.is_empty():
		return ""
	var partes: Array[String] = [Idioma.t("deja %s para la elección") % Tema.dec_signo(float(pv["huella"]))]
	if float(pv["riesgo"]) > 0.0:
		partes.append(Idioma.t("%d %% de riesgo") % roundi(100.0 * float(pv["riesgo"])))
	if int(pv["visitas"]) > 0:
		partes.append(Idioma.t("ya fuiste: rinde menos"))
	if bool(pv["lista"]):
		partes.append(Idioma.t("tu lista ayuda"))
	return " · ".join(partes)


static func crear(motor: MotorTurno, regiones: Array, al_cambiar: Callable) -> Control:
	var col := FilasUI.col(10)
	col.name = "PanelCampana"
	col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var sc := FilasUI.scroll(col)
	sc.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_armar(col, motor, regiones, al_cambiar, {"a": "", "b": "", "c": "", "p": "general", "region": String(motor.estado.partido.get("region_bastion", regiones[0]["id"]))})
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
	var fondo := Tema.etiqueta(Idioma.t("Presupuesto de campaña: %s de %s") % [Tema.num(float(v["fondo"])), Tema.num(float(cfg["fondo_inicial"]) * motor.mod.campana_dec.fondo_factor())], 13, Tema.ORO, false, 600)
	fondo.name = "Fondo"
	col.add_child(fondo)
	if motor.mod.campana_dec.activo():
		var hu := Tema.etiqueta(texto_huella(motor), 12, Tema.TEXTO)
		hu.name = "HuellaCampana"
		col.add_child(hu)
	if not AmbicionPromesas.cfg(motor).is_empty():  # §R13: ambición de las promesas, con su premio y su costo a la vista
		col.add_child(seccion_promesas(motor, rearmar))
	# --- Spot de la franja ---
	col.add_child(FilasUI.titulo("Spot para la franja de TV"))
	var puede_spot := int(v["spots_restantes"]) > 0 and not bool(v["spot_esta_semana"])
	col.add_child(Tema.etiqueta(Idioma.t("Te %s. Cuesta %s del presupuesto.") % [Idioma.t("queda 1 spot") if int(v["spots_restantes"]) == 1 else Idioma.t("quedan %d spots") % int(v["spots_restantes"]), Tema.num(float(cfg["spot"]["costo_fondo"]))] if puede_spot else (Idioma.t("Ya grabaste un spot esta semana: vuelve la próxima.") if int(v["spots_restantes"]) > 0 else Idioma.t("Ya grabaste todos los spots de esta campaña.")), 12, Tema.TEXTO_SUAVE))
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
				var b := Tema.boton("%s\n%s" % [Idioma.t(String(op["nombre"])), Idioma.t(String(TONOS[op["tono"]]))], Tema.ORO if elegido else FilasUI.HONDO, Tema.TINTA if elegido else Tema.TEXTO, 12, 52)
				b.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
				b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
				b.set_meta("parte", "%s:%s" % [parte[1], op["id"]])
				b.pressed.connect(func() -> void:
					sel[parte[1]] = String(op["id"])
					rearmar.call())
				grilla.add_child(b)
			cuerpo.add_child(grilla)
			col.add_child(FilasUI.tarjeta(cuerpo))
		if cfg["spot"].has("publicos"):  # §R11: a quién le hablas
			var cuerpo_p := FilasUI.col(6)
			cuerpo_p.add_child(Tema.etiqueta_corta(Idioma.t("4. Público"), 12, Tema.TEXTO, false, 600))
			var grilla_p := GridContainer.new()
			grilla_p.columns = 2
			grilla_p.add_theme_constant_override("h_separation", 6)
			grilla_p.add_theme_constant_override("v_separation", 6)
			for op in cfg["spot"]["publicos"]:
				var elegido := String(sel.get("p", "general")) == String(op["id"])
				var tono := String(Datos.por_id(cfg["spot"]["mensajes"], String(sel["b"])).get("tono", ""))
				var f := motor.mod.campana.factor_publico(String(sel["a"]), String(sel["b"]), String(sel["c"]), String(op["id"])) if tono != "" and String(sel["a"]) != "" and String(sel["c"]) != "" else 1.0
				var bp := Tema.boton("%s\n%s" % [Idioma.t(String(op["nombre"])), Idioma.t("rinde ×%s") % Tema.dec(f, 2) if tono != "" and String(sel["a"]) != "" and String(sel["c"]) != "" else _prefiere(op)], Tema.ORO if elegido else FilasUI.HONDO, Tema.TINTA if elegido else Tema.TEXTO, 12, 52)
				bp.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
				bp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
				bp.accessibility_name = Idioma.t(String(op["nombre"]))
				bp.accessibility_description = Idioma.t(String(op["descripcion"]))
				bp.tooltip_text = Idioma.t(String(op["descripcion"]))
				bp.set_meta("parte", "p:%s" % op["id"])
				bp.pressed.connect(func() -> void:
					sel["p"] = String(op["id"])
					rearmar.call())
				grilla_p.add_child(bp)
			cuerpo_p.add_child(grilla_p)
			col.add_child(FilasUI.tarjeta(cuerpo_p))
		var previa := Tema.etiqueta(texto_spot(motor, sel), 12, Tema.TEXTO)
		previa.name = "PreviaSpot"
		col.add_child(previa)
		var est := motor.mod.campana.estimar_spot(String(sel["a"]), String(sel["b"]), String(sel["c"]), "" if String(sel.get("p", "general")) == "general" else String(sel.get("p", "")))
		if not est.is_empty():  # §R13: cuánto dejaría el spot antes de grabarlo
			var t_est := Idioma.t("Si sale bien: %s puntos de voto estimados el día de la elección.") % Tema.dec_signo(float(est["votos"]))
			if float(est["riesgo"]) > 0.0:
				t_est += " " + Idioma.t("Riesgo de que salga mal: %s (%s puntos).") % [Tema.pct(float(est["riesgo"]) * 100.0), Tema.dec_signo(float(est["votos_mal"]))]
			var l_est := Tema.etiqueta(t_est, 12, Tema.ORO, true, 600)
			l_est.name = "EstimacionSpot"
			col.add_child(l_est)
		var grabar := Tema.boton("Grabar y emitir el spot", Tema.ORO, Tema.TINTA, 14, 48)
		grabar.name = "GrabarSpot"
		var pub_sel := "" if String(sel.get("p", "general")) == "general" else String(sel.get("p", ""))  # «Todo el país» es el spot de siempre
		grabar.disabled = not bool(motor.mod.campana.verificar_spot(String(sel["a"]), String(sel["b"]), String(sel["c"]), pub_sel)["ok"])
		grabar.pressed.connect(func() -> void:
			var r := motor.mod.campana.grabar_spot(String(sel["a"]), String(sel["b"]), String(sel["c"]), pub_sel)
			Feedback.sonar("camara")  # §R11: el spot se graba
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
			elegir.add_item("%s · %d %%" % [Idioma.t(NombreRegion.largo(String(regiones[i]["nombre"]))), roundi(float(motor.estado.aprobacion_regional.get(regiones[i]["id"], 0.0)))], i)
			if String(regiones[i]["id"]) == String(sel["region"]):
				elegir.select(i)
		elegir.item_selected.connect(func(i: int) -> void: sel["region"] = String(regiones[i]["id"]); rearmar.call())  # §R9: cada acción muestra lo que deja en esa región
		col.add_child(elegir)
		for a in cfg["terreno"]:
			var ok := bool(motor.mod.campana.verificar_terreno(String(a["id"]), String(sel["region"]))["ok"])
			var b := Tema.boton(Idioma.t("%s · cuesta %s\n%s %s (%s)") % [Idioma.t(String(a["nombre"])), Tema.num(float(a["costo_fondo"])), Idioma.t(String(a["descripcion"])), PanelRedes.texto_efectos(a["efectos"]), Idioma.t("en la región elegida") if bool(a["regional"]) else Idioma.t("en todo el país")] + ("\n" + texto_terreno(motor, a, String(sel["region"])) if motor.mod.campana_dec.activo() else ""), FilasUI.HONDO, Tema.TEXTO, 12, 56)
			b.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			b.set_meta("terreno", String(a["id"]))
			b.disabled = not ok
			b.pressed.connect(func() -> void: Feedback.sonar("multitud"); avisar.call(motor.mod.campana.terreno(String(a["id"]), String(sel["region"]))))  # ítem 69: multitud lejana en la gira
			col.add_child(b)
	col.add_child(FilasUI.nota("Presupuesto y efectos ilustrativos: no son el gasto electoral real."))


static func texto_promesas(motor: MotorTurno) -> String:
	## Cuántas promesas llevas y cuánto te costarían si no cumples ninguna (con la ambición de cada una y los topes del legado).
	var lg: Dictionary = motor.catalogo_leyes["legado"]
	var gr: Dictionary = lg.get("gradual", {})
	var n := motor.estado.promesas_campana.size()
	var peso := AmbicionPromesas.peso_pendientes(motor)
	var cap := minf(float(lg["penal_capital"]) * peso, float(gr.get("tope_capital", INF)))
	var apr := minf(float(lg["penal_aprobacion"]) * peso, float(gr.get("tope_aprobacion", INF)))
	if n == 0:
		return Idioma.t("Aún no prometes nada: cada carta que juegas en la campaña es una promesa.")
	return Idioma.t("Llevas %s. Si no cumples ninguna, en cada evaluación del legado te costarían %s de capital y %s de aprobación.") % [
		Tema.cuantos(n, "promesa", "promesas"), Tema.num(cap), Tema.num(apr)]


static func seccion_promesas(motor: MotorTurno, rearmar: Callable) -> Control:
	var c := AmbicionPromesas.cfg(motor)
	var cuerpo := FilasUI.col(6)
	cuerpo.name = "AmbicionPromesas"
	cuerpo.add_child(Tema.etiqueta_corta(Idioma.t("Tus promesas"), 12, Tema.TEXTO, false, 600))
	var fila := HBoxContainer.new()
	fila.add_theme_constant_override("separation", 6)
	var actual := AmbicionPromesas.nivel(motor)
	for k in c["niveles"]:
		var nv: Dictionary = c["niveles"][k]
		var elegido := String(k) == actual
		var b := Tema.boton("%s\n%s" % [Idioma.t(String(nv["nombre"])), Idioma.t("votos ×%s · costo ×%s") % [Tema.dec(float(nv["aprobacion"])), Tema.dec(float(nv["costo"]))]],
				Tema.ORO if elegido else FilasUI.HONDO, Tema.TINTA if elegido else Tema.TEXTO, 11, 52)
		b.name = "Ambicion_%s" % k
		b.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART  # en inglés o a 360 px la cifra baja de línea en vez de sacar la fila de la pantalla
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.pressed.connect(func() -> void:
			motor.mod.campana_dec.ambicion(String(k))
			rearmar.call())
		fila.add_child(b)
	cuerpo.add_child(fila)
	cuerpo.add_child(Tema.etiqueta(Idioma.t(String(c["niveles"].get(actual, {}).get("descripcion", ""))), 12, Tema.TEXTO_SUAVE))
	cuerpo.add_child(Tema.etiqueta(texto_promesas(motor), 12, Tema.TEXTO))
	return FilasUI.tarjeta(cuerpo)
