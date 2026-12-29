class_name VozRegionUI
extends RefCounted
## Sección «Regiones» de la ficha de una región (voces regionales, 14-dic-2026; escala de Chile, 15-dic-2026): cómo se organiza la región
## (capital, provincias, comunas y municipios, datos reales), el delegado presidencial que nombras (con su ficha y el botón para cambiarlo),
## el gobernador regional y los alcaldes de sus comunas principales con su cara de pixel art, su ficha y su ánimo, la relación con el
## gobierno, la obra que piden, si su relación acelera o frena las obras y sus declaraciones recientes. Lee MotorTurno.mod.voz.vista y
## mod.delegados.vista; nombrar delegado llama a mod.delegados.nombrar. Todos los personajes son ficticios.

const ESCALA := 2  # px por pixel de la cara (encuadre «medio»: 52 × 56 px)
const ANIMOS := {"contento": "Contento con el gobierno", "molesto": "Molesto con el gobierno", "preocupado": "Preocupado por su región",
	"neutral": "Atento, sin compromisos"}
const PERFILES := {"tecnico": "Perfil técnico", "politico": "Perfil político", "territorial": "Perfil territorial"}
const RASGOS := {"leal": "leal", "ambicioso": "ambicioso", "tecnico": "técnico", "polemico": "polémico", "conciliador": "conciliador", "filtrador": "filtrador"}


static func crear(motor: MotorTurno, region: String) -> Control:
	## Columna con las autoridades de la región; un nodo vacío si la región no tiene voces (datos o módulo apagados).
	var col := FilasUI.col(6)
	col.name = "VozRegion"
	_armar(col, motor, region, {"cambiar": false, "aviso": ""})
	return col


static func _armar(col: VBoxContainer, motor: MotorTurno, region: String, sel: Dictionary) -> void:
	for h in col.get_children():
		col.remove_child(h)
		h.queue_free()
	var v := motor.mod.voz.vista(region)
	if v.is_empty():
		return
	col.add_child(Tema.etiqueta("REGIONES · GOBERNACIÓN Y ALCALDÍAS", 10, Tema.ORO, true))
	var est := estructura(motor, region)
	if est != "":
		var le := Tema.etiqueta(est, 11, Tema.TEXTO_SUAVE)
		le.name = "Estructura"
		le.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		col.add_child(le)
	var ident := String((motor.mod.voz.datos.get("regiones", {}) as Dictionary).get(region, {}).get("identidad", ""))  # §R10: perfil escrito de la región
	if ident != "":
		col.add_child(Tema.etiqueta(Idioma.t(ident), 11, Tema.TEXTO, false, 600))
	var tx: Dictionary = motor.mod.voz.datos.get("textos", {})
	var hoy := CargoRegional.fecha(motor)
	var con_gob := CargoRegional.gobernador_electo(tx, hoy)  # repaso 28-dic-2026: en una partida de época, sin las autoridades de hoy
	var con_gente := CargoRegional.personas_de_hoy(tx, hoy)
	if con_gente:
		_delegado(col, motor, region, sel)
	if con_gob:
		col.add_child(_fila(motor, v["gobernador"], "ministro"))
	else:
		var ep := Tema.etiqueta(Idioma.t("Encabeza la región: %s (cargo de la época)") % String(v["gobernador"]["rol"]), 12, Tema.TEXTO, true)
		ep.name = "CargoEpoca"
		ep.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		col.add_child(ep)
	if con_gente:
		for a in v["alcaldes"]:
			col.add_child(_fila(motor, a, "congreso"))
	var coop := float(v["cooperacion"])
	if absf(coop) >= 0.01 and con_gente:  # antes de 1990 no hay gobernación ni delegación de hoy
		var txt := Idioma.t("Gobernación y delegación %s tus obras aquí: %s %d %% de avance por semana") % [Idioma.t("aceleran") if coop > 0.0 else Idioma.t("frenan"), "+" if coop > 0.0 else "−", absi(roundi(coop * 100.0))]
		col.add_child(Tema.etiqueta(txt, 11, Tema.bien() if coop > 0.0 else Tema.mal()))
	var decl: Array = []
	if con_gente:  # 1990-2021: sin las declaraciones del gobernador de hoy; sin ninguna, tampoco el título
		decl = v["declaraciones"] if con_gob else (v["declaraciones"] as Array).filter(func(d: Dictionary) -> bool: return not String(d.get("id", "")).begins_with("g"))
	if not decl.is_empty():
		col.add_child(Tema.etiqueta("Declaraciones recientes", 12, Tema.TEXTO, true))
		for d in decl.slice(0, 3):
			if String(d["texto"]) == "":
				continue
			var hace := maxi(0, int(v["semana"]) - int(d["semana"]))
			var cuando := Idioma.t("esta semana") if hace == 0 else Idioma.t("hace %s") % Tema.cuantos(hace, "semana", "semanas")
			var l := Tema.etiqueta("«%s» — %s, %s" % [Idioma.t(String(d["texto"])), String(d["quien"]), cuando], 11,
				Tema.bien() if String(d["situacion"]) == "apoyo" else (Tema.mal() if String(d["situacion"]) in ["critica", "amenaza"] else Tema.TEXTO_SUAVE))
			l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			col.add_child(l)
	if not con_gente or not con_gob:
		col.add_child(FilasUI.nota(Idioma.t("Partida de época: la ficha no muestra a las autoridades de hoy; el cargo sigue la fecha de la partida")))
	if con_gente:
		col.add_child(FilasUI.nota(Idioma.t("Delegados, gobernadores, alcaldes y obras pedidas: personajes y cifras ficticios; capital, provincias y comunas: BCN")))
	else:  # antes de 1990 no aparecen esos personajes; queda la fuente de la estructura
		col.add_child(FilasUI.nota(Idioma.t("Capital, provincias y comunas: BCN")))


static func estructura(motor: MotorTurno, region: String) -> String:
	## «Capital: Temuco · 2 provincias · 32 comunas · 32 municipios · 1 delegación provincial» (datos reales de data/regiones_voz.json y
	## de leyes.json › intermedias › alcaldias); "" si la región no trae estos datos.
	var r: Dictionary = motor.mod.voz.datos.get("regiones", {}).get(region, {})
	if not r.has("capital"):
		return ""
	var prov := int(r["provincias"])
	var mun := int(motor.catalogo_leyes.get("intermedias", {}).get("alcaldias", {}).get(region, r["comunas"]))
	var t := Idioma.t("Capital: %s · %s · %s · %s") % [String(r["capital"]), Tema.cuantos(prov, "provincia", "provincias"), Tema.cuantos(int(r["comunas"]), "comuna", "comunas"),
		Tema.cuantos(mun, "municipio", "municipios")]
	if prov > 1:  # en la provincia de la capital ejerce el delegado regional (art. 116 CPR)
		t += " · " + Tema.cuantos(prov - 1, "delegación provincial", "delegaciones provinciales")
	return t


static func _delegado(col: VBoxContainer, motor: MotorTurno, region: String, sel: Dictionary) -> void:
	var dv := motor.mod.delegados.vista(region)
	if dv.is_empty():
		return
	var d: Dictionary = dv["delegado"]
	var f := _fila(motor, {"id": d["id"], "nombre": d["nombre"], "rol": d["rol"], "retrato": d["retrato"], "animo": d["animo"],
		"relacion": d["relacion"], "temperamento": "", "perfil": Idioma.t(String(PERFILES.get(d["perfil_cargo"], ""))), "pide": ""}, "asistente")
	f.name = "Delegado_" + String(d["id"])
	col.add_child(f)
	var q := float(d["calidad"])
	col.add_child(Tema.etiqueta(Idioma.t("Su gestión %s la aprobación y las obras de la región") % (Idioma.t("ayuda a") if q > 0.05 else (Idioma.t("resta a") if q < -0.05 else Idioma.t("no mueve"))), 11,
		Tema.bien() if q > 0.05 else (Tema.mal() if q < -0.05 else Tema.TEXTO_SUAVE)))
	if String(sel["aviso"]) != "":
		var la := Tema.etiqueta(String(sel["aviso"]), 11, Tema.ORO)
		la.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		col.add_child(la)
	if not bool(dv["puede"]):
		return
	var esp := int(dv["espera"])
	var b := Tema.boton(Idioma.t("Cambiar delegado") if esp == 0 else Idioma.t("Cambio posible en %s") % Tema.cuantos(esp, "semana", "semanas"), FilasUI.HONDO, Tema.TEXTO, 12, 44)
	b.name = "CambiarDelegado"
	b.disabled = esp > 0
	b.pressed.connect(func() -> void:
		sel["cambiar"] = not bool(sel["cambiar"])
		_armar(col, motor, region, sel))
	col.add_child(b)
	if not bool(sel["cambiar"]) or esp > 0:
		return
	col.add_child(Tema.etiqueta(Idioma.t("Nombrar cuesta %s de capital político. Quien sale lo recuerda.") % Tema.dec(float(dv["costo"])), 11, Tema.TEXTO_SUAVE))
	for c in dv["candidatos"]:
		var t := Idioma.t("Nombrar a %s\n%s · competencia %d · lealtad %d") % [String(c["nombre"]), Idioma.t(String(PERFILES.get(c["perfil_cargo"], ""))), roundi(float(c["competencia"])), roundi(float(c["lealtad"]))]
		var bc := Tema.boton(t, Tema.PANEL, Tema.TEXTO, 12, 52)
		bc.name = "Nombrar_" + String(c["id"])
		bc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		bc.pressed.connect(func() -> void:
			var r := motor.mod.delegados.nombrar(region, String(c["id"]))
			Feedback.sonar("decision")
			sel["cambiar"] = false
			sel["aviso"] = (Idioma.t("%s asume la delegación.") % String(c["nombre"])) if bool(r["ok"]) else Razones.texto(r)
			_armar(col, motor, region, sel))
		col.add_child(bc)


static func _fila(motor: MotorTurno, a: Dictionary, rol: String) -> Control:
	var h := HBoxContainer.new()
	h.name = "Autoridad_" + String(a["id"])
	h.add_theme_constant_override("separation", 10)
	var cara := PersonajePixel.new()
	cara.id = String(a["id"])
	cara.nombre = String(a["nombre"])
	cara.rol = rol
	cara.pistas = {"alias": String(a["nombre"]), "retrato": a.get("retrato", {})}
	cara.encuadre = "medio"
	cara.escala = ESCALA
	cara.animado = false
	cara.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	cara.emocion(String(a["animo"]))
	h.add_child(cara)
	var t := FilasUI.col(1)
	t.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	t.add_child(Tema.etiqueta(Idioma.t(String(a["nombre"])), 12, Tema.TEXTO, true))
	var cargo := String(a["rol"])
	if String(a.get("sigla", "")) != "":
		cargo += " · " + String(a["sigla"])
	var lc := Tema.etiqueta(cargo, 11, Tema.TEXTO_SUAVE)
	lc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	t.add_child(lc)
	var rel := roundi(float(a["relacion"]))
	var animo := String(a["animo"])
	var col_animo := Tema.bien() if animo == "contento" else (Tema.mal() if animo in ["molesto", "preocupado"] else Tema.TEXTO_SUAVE)
	t.add_child(Tema.etiqueta(Idioma.t("%s · relación %d de 100") % [Idioma.t(String(ANIMOS.get(animo, animo))), rel], 11, col_animo))
	var fi := FichasPersonajes.base(motor, String(a["id"]))
	var partes := PackedStringArray()
	if String(a.get("temperamento", "")) != "":
		partes.append(Idioma.t("Temperamento ") + Idioma.t(String(a["temperamento"])).to_lower())
	if String(a.get("perfil", "")) != "":
		partes.append(String(a["perfil"]))
	if not fi.is_empty():
		partes.append(Idioma.t("competencia %d · lealtad %d · %s") % [roundi(float(fi["competencia"])), roundi(float(fi["lealtad"])), Idioma.t(String(RASGOS.get(fi["rasgo"], fi["rasgo"])))])
	if not partes.is_empty():
		var lx := Tema.etiqueta(" · ".join(partes), 11, Tema.TEXTO_SUAVE)
		lx.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		t.add_child(lx)
	if String(a.get("pide", "")) != "":
		var lp := Tema.etiqueta(Idioma.t("Pide: ") + String(a["pide"]), 11, Tema.ORO)
		lp.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		t.add_child(lp)
	h.add_child(t)
	return h
