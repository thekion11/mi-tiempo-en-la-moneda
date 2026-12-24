class_name CurriculumCargo
extends RefCounted
## Currículums de los candidatos a un cargo del partido, lado a lado (docs/DECISIONES.md §R12-estructura; sim/partido_personal.gd): tarjetas angostas
## en una fila que se desliza (dos se ven a la vez en el teléfono, cinco en el escritorio) con cara, edad y papel, cuánto rinde en ese
## cargo, pretensión en capital, riesgo de escándalo, estudios, trayectoria, fortalezas y riesgos. «Contratar» pasa por
## motor.mod.partido.actuar("cargo", puesto, figura). Solo presentación.

const ANCHO := 170.0  # dos tarjetas enteras lado a lado en los 358 px útiles del teléfono
const RIESGO_COLOR := {"bajo": Tema.SUBE, "medio": Tema.ORO, "alto": FilasUI.ROJO_TEXTO}
const RIESGO_TEXTO := {"bajo": "Riesgo de escándalo: bajo", "medio": "Riesgo de escándalo: medio", "alto": "Riesgo de escándalo: alto"}


static func crear(motor: MotorTurno, puesto: String, al_cambiar: Callable) -> Control:
	var po := motor.mod.partido
	var pe := motor.mod.personal
	var p: Dictionary = po.cfg()["cargos"]["puestos"][puesto]
	var ids := pe.candidatos(puesto)
	var col := FilasUI.col(6)
	col.name = "Curriculums_" + puesto
	var cab := Tema.etiqueta(Idioma.t("Candidatos a %s (%d): compara y desliza para ver más.") % [Idioma.t(String(p["nombre"])).to_lower(), ids.size()], 11, Tema.TEXTO_SUAVE)
	col.add_child(cab)
	var fila := HBoxContainer.new()
	fila.add_theme_constant_override("separation", 8)
	for id in ids:
		fila.add_child(_tarjeta(motor, puesto, id, al_cambiar))
	var sc := ScrollContainer.new()
	sc.name = "Comparar"
	sc.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
	sc.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sc.add_child(fila)
	col.add_child(sc)
	return col


static func _tarjeta(motor: MotorTurno, puesto: String, id: String, al_cambiar: Callable) -> Control:
	var po := motor.mod.partido
	var pe := motor.mod.personal
	var f: Dictionary = po.figuras_partido()[id]
	var puestos: Dictionary = po.cfg()["cargos"]["puestos"]
	var k := pe.rinde(puesto, id)
	var c := FilasUI.col(4)
	c.name = "CV_" + id
	var ficha: Dictionary = FichasPersonajes.entorno().get("partido:" + id, {})
	var cara := FichaPersonaje.cara("partido:" + id, String(f["nombre"]), "partido", 2, "cara", {"retrato": ficha.get("retrato", {})})
	cara.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	c.add_child(cara)
	c.add_child(Tema.etiqueta(String(f["nombre"]), 13, Tema.TEXTO, true))
	c.add_child(Tema.etiqueta(Idioma.t("%d años · %s") % [int(f.get("edad", 0)), Idioma.t(String(f["papel"]))], 11, Tema.TEXTO_SUAVE))
	var rinde := Tema.etiqueta(Idioma.t("Rinde x%s en este cargo") % Tema.dec(k, 1), 12, Tema.ORO if k > 1.0 else Tema.TEXTO, false, 700)
	rinde.name = "Rinde"
	c.add_child(rinde)
	c.add_child(Tema.etiqueta(Idioma.t("Pretensión: %s de capital") % Tema.dec(pe.pretension(id), 1), 11, Tema.TEXTO))
	var nr := pe.nivel_riesgo(id)
	c.add_child(Tema.etiqueta(Idioma.t(String(RIESGO_TEXTO[nr])), 11, RIESGO_COLOR[nr], false, 600))
	_campo(c, Idioma.t("Estudios"), Idioma.t(String(f.get("estudios", ""))))
	_campo(c, Idioma.t("Trayectoria"), Idioma.t(String(f.get("trayectoria", ""))))
	var fuertes: Array[String] = [Idioma.t(String(puestos.get(String(f.get("oficio", "")), {}).get("nombre", "")))]
	for x in f.get("fortalezas", []):
		fuertes.append(Idioma.t(String(puestos.get(String(x), {}).get("nombre", x))))
	_campo(c, Idioma.t("Fortalezas"), ", ".join(fuertes))
	_campo(c, Idioma.t("Riesgos"), Idioma.t(String(f.get("riesgo_texto", ""))))
	var hueco := Control.new()
	hueco.size_flags_vertical = Control.SIZE_EXPAND_FILL
	c.add_child(hueco)
	var b := Tema.boton(Idioma.t("Contratar"), Tema.ORO if k > 1.0 else FilasUI.HONDO, Tema.TINTA if k > 1.0 else Tema.TEXTO, 13, 44)
	b.name = "Cargo_%s_%s" % [puesto, id]  # mismo nombre que la asignación de §ER
	b.pressed.connect(func() -> void:
		var r := po.actuar("cargo", puesto, id)
		Feedback.sonar("decision")
		if al_cambiar.is_valid():
			al_cambiar.call((Idioma.t("%s asume la %s.") % [String(f["nombre"]), Idioma.t(String(puestos[puesto]["nombre"])).to_lower()]) if bool(r.get("ok", false)) else Razones.texto(r)))
	c.add_child(b)
	var t := FilasUI.tarjeta(c, Tema.PANEL, Tema.ORO if k > 1.0 else Color(0, 0, 0, 0))
	t.custom_minimum_size.x = ANCHO
	t.size_flags_vertical = Control.SIZE_FILL
	return t


static func _campo(c: VBoxContainer, titulo: String, texto: String) -> void:
	if texto.strip_edges() == "":
		return
	c.add_child(Tema.etiqueta(titulo.to_upper(), 10, Tema.ORO, true))
	c.add_child(Tema.etiqueta(texto, 11, Tema.TEXTO_SUAVE))
