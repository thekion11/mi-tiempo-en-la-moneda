class_name PanelBancoCentral
extends Control
## Banco Central (ronda 16, 22-dic-2026; dueño: «tambien profunidzar en mecanicas»). Hoja sobre la pantalla del día: la tasa y cuándo se
## decide de nuevo, las expectativas de inflación (lo que tu gasto mueve), la credibilidad, el Consejo de cinco con su perfil, el cupo que
## vence (eliges a quién proponer y el Senado vota) y tus decisiones: reunión reservada, presión pública o ancla fiscal. Se abre desde el
## Despacho (Hacienda y Banco Central). Solo presentación: todo lo decide BancoCentral.

const PERFIL := {"halcon": "Halcón", "tecnico": "Técnico", "paloma": "Paloma"}
const PERFIL_TXT := {"halcon": "Prioriza la inflación: sube antes y baja tarde.", "tecnico": "Sigue los datos: ni más ni menos.", "paloma": "Cuida el empleo: baja antes, pero el mercado le cree menos."}
const ACCION := {"reunion": "Reunión reservada", "presion": "Pedir en público que baje la tasa", "ancla": "Anunciar un ancla fiscal"}

var motor: MotorTurno
var al_cambio := Callable()
var _col: VBoxContainer
var _pie: VBoxContainer


static func crear(p_motor: MotorTurno, p_al_cambio: Callable) -> PanelBancoCentral:
	var p := PanelBancoCentral.new()
	p.name = "PanelBancoCentral"
	p.motor = p_motor
	p.al_cambio = p_al_cambio
	p.set_meta("atras", p.queue_free)  # botón Atrás de Android
	return p


static func tramo_expectativas(x: float) -> String:
	return "ancladas" if x < 0.5 else ("se mueven" if x < 1.5 else "desancladas")


static func estado_corto(m: MotorTurno) -> String:
	## «Tasa 4,50 %. Decide en 5 semanas. Expectativas ancladas.»
	var bc := m.mod.bc
	var st := bc.estado()
	var t := Idioma.t("Tasa %s %%: el Consejo decide de nuevo en %s.") % [Tema.dec(m.economia.valor("tasa"), 2), Tema.cuantos(bc.semanas_para_reunion(), "semana", "semanas")]
	if not st.is_empty():
		t += " " + Idioma.t("Expectativas de inflación %s.") % Idioma.t(tramo_expectativas(float(st["exp"])))
		if not (st["vac"] as Dictionary).is_empty():
			t += " " + Idioma.t("Hay un cupo del Consejo por proponer.")
	return t


static func paso_texto(p: float) -> String:
	if is_zero_approx(p):
		return Idioma.t("mantener la tasa")
	return (Idioma.t("subir la tasa %s puntos") if p > 0.0 else Idioma.t("bajar la tasa %s puntos")) % Tema.dec(absf(p), 2)


static func comunicado(m: MotorTurno) -> String:
	## Frase del Consejo sobre su última decisión (data/lineas_personajes.json › banco_central › comunicado).
	var rpm: Array = m.mod.bc.estado().get("rpm", [])
	if rpm.is_empty():
		return ""
	var u: Dictionary = rpm[-1]
	var p := float(u["paso"])
	var clave := "mantiene" if is_zero_approx(p) else ("sube" if p > 0.0 else "baja")
	var lista: Array = FichasPersonajes.lineas().get("banco_central", {}).get("comunicado", {}).get(clave, [])
	if lista.is_empty():
		return ""
	return Idioma.t(String(lista[int(u["sem"]) % lista.size()])).replace("{paso}", Tema.dec(absf(p), 2))


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	var velo := ColorRect.new()
	velo.color = Color(0.02, 0.07, 0.12, 0.78)
	velo.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	velo.gui_input.connect(func(ev: InputEvent) -> void:
		if ev is InputEventMouseButton and ev.pressed:
			queue_free())
	add_child(velo)
	_col = FilasUI.col(8)
	_col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_pie = FilasUI.col(6)
	var sc := ScrollContainer.new()
	sc.name = "Scroll"
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	sc.size_flags_vertical = Control.SIZE_EXPAND_FILL
	sc.add_child(_col)
	var marco := FilasUI.col(8)
	marco.add_child(sc)
	marco.add_child(_pie)
	var tarjeta := FilasUI.tarjeta(marco)
	tarjeta.name = "Tarjeta"
	HojaCentrada.ubicar(tarjeta)
	add_child(tarjeta)
	_armar()


func _armar() -> void:
	for h in _col.get_children() + _pie.get_children():
		h.get_parent().remove_child(h)
		h.queue_free()
	var bc := motor.mod.bc
	var st := bc.estado()
	_col.add_child(Tema.etiqueta(Idioma.t("BANCO CENTRAL"), 10, Tema.ORO, true))
	_col.add_child(Tema.etiqueta(Idioma.t("Tasa de política monetaria: %s %%") % Tema.dec(motor.economia.valor("tasa"), 2), 18, Tema.TEXTO, true))
	if not bc.activo() or st.is_empty():
		_col.add_child(Tema.etiqueta(Idioma.t("El Banco Central es autónomo. Podrás tratar con su Consejo desde la segunda semana de gobierno."), 12, Tema.TEXTO_SUAVE))
		_pie.add_child(_cerrar())
		return
	_col.add_child(Tema.etiqueta(Idioma.t("Es autónomo: tú no fijas la tasa. Lo que gastas mueve las expectativas de inflación, y el Consejo decide cada trimestre mirando la inflación, esas expectativas y su propio sesgo. Una tasa alta frena el crédito y resta aprobación y caja."), 12, Tema.TEXTO_SUAVE))
	_col.add_child(_situacion(st))
	if not (st["vac"] as Dictionary).is_empty():
		_col.add_child(_vacante(st["vac"]))
	_col.add_child(_consejo(st))
	_col.add_child(Tema.etiqueta(Idioma.t("Tus decisiones"), 13, Tema.TEXTO, true))
	for acc in ["reunion", "ancla", "presion"]:
		_col.add_child(_accion(String(acc)))
	var rpm: Array = st["rpm"]
	if not rpm.is_empty():
		var h := FilasUI.col(2)
		h.add_child(Tema.etiqueta(Idioma.t("Últimas decisiones"), 12, Tema.TEXTO, true))
		for k in range(rpm.size() - 1, maxi(-1, rpm.size() - 5), -1):
			var u: Dictionary = rpm[k]
			var hace := motor.eventos.semana_abs() - int(u["sem"])
			h.add_child(Tema.etiqueta(Idioma.t("%s: %s → %s %%") % [Idioma.t("esta semana") if hace == 0 else Idioma.t("hace %s") % Tema.cuantos(hace, "semana", "semanas"), paso_texto(float(u["paso"])), Tema.dec(float(u["tasa"]), 2)], 11, Tema.TEXTO_SUAVE))
		_col.add_child(FilasUI.tarjeta(h, FilasUI.HONDO))
	_col.add_child(FilasUI.nota("Consejo real en su forma (Ley 18.840: cinco consejeros con acuerdo del Senado, uno cada dos años); personas y cifras ficticias e ilustrativas."))
	_pie.add_child(_cerrar())


func _situacion(st: Dictionary) -> Control:
	var bc := motor.mod.bc
	var c := FilasUI.col(3)
	c.add_child(Tema.etiqueta(Idioma.t("Próxima decisión en %s.") % Tema.cuantos(bc.semanas_para_reunion(), "semana", "semanas"), 13, Tema.ORO, true))
	var senal: Dictionary = st["senal"]
	if not senal.is_empty():
		c.add_child(Tema.etiqueta(Idioma.t("En la reunión te adelantaron que hoy el Consejo votaría %s.") % paso_texto(float(senal["paso"])), 12, Tema.CREMA))
	var x := float(st["exp"])
	var ex := Tema.etiqueta(Idioma.t("Expectativas de inflación: %s (%s puntos sobre la meta)") % [Idioma.t(tramo_expectativas(x)), Tema.dec(x, 1)], 12, Tema.bien() if x < 0.5 else (Tema.ORO if x < 1.5 else Tema.mal()))
	ex.name = "Expectativas"
	c.add_child(ex)
	c.add_child(TarjetaRival.barra(100.0 * x / float(bc.cfg()["expectativas"]["max"]), [100.0 * 0.5 / float(bc.cfg()["expectativas"]["max"]), 100.0 * 1.5 / float(bc.cfg()["expectativas"]["max"])]))
	c.add_child(Tema.etiqueta(Idioma.t("Inflación %s %% (meta %s %%) · crecimiento %s %%") % [Tema.dec(motor.economia.valor("inflacion")), Tema.dec(float(bc.cfg()["meta"]), 0), Tema.dec(motor.economia.valor("crecimiento"))], 12, Tema.TEXTO))
	c.add_child(Tema.etiqueta(Idioma.t("Credibilidad del gobierno ante el Banco: %s de 100") % Tema.dec(float(st["cred"]), 0), 12, Tema.TEXTO))
	var an: Dictionary = st["ancla"]
	if not an.is_empty():
		c.add_child(Tema.etiqueta(Idioma.t("Ancla fiscal vigente: no gastes más de %s de caja por semana en cartas durante %s.") % [Tema.dec(float(an["tope"])), Tema.cuantos(maxi(0, int(an["hasta"]) - motor.eventos.semana_abs()), "semana", "semanas")], 12, Tema.ORO))
	if int(st["pres"]) > motor.eventos.semana_abs():
		c.add_child(Tema.etiqueta(Idioma.t("Tu presión pública sigue en el aire: un Consejo de palomas cedería; uno técnico o halcón subirá para mostrar independencia."), 12, Tema.mal()))
	var com := comunicado(motor)
	if com != "":
		c.add_child(Tema.etiqueta("«%s»" % com, 12, Tema.TEXTO_SUAVE))
	return FilasUI.tarjeta(c, FilasUI.HONDO)


func _consejo(st: Dictionary) -> Control:
	var c := FilasUI.col(3)
	var s := motor.mod.bc.sesgo()
	c.add_child(Tema.etiqueta(Idioma.t("El Consejo: %s") % Idioma.t("más bien halcón" if s > 0.15 else ("más bien paloma" if s < -0.15 else "equilibrado")), 13, Tema.TEXTO, true))
	for k in st["cons"]:
		var p := String(k["p"])
		var fila := HBoxContainer.new()
		fila.add_theme_constant_override("separation", 6)
		var chip := Tema.etiqueta(Idioma.t(String(PERFIL[p])), 11, Tema.TINTA, true)
		var pc := PanelContainer.new()
		pc.add_theme_stylebox_override("panel", Tema.caja(Tema.mal() if p == "halcon" else (Tema.bien() if p == "paloma" else Tema.ORO), 6))
		pc.add_child(chip)
		pc.custom_minimum_size.x = 70
		pc.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		fila.add_child(pc)
		var quedan := maxi(0, int(k["fin"]) - motor.eventos.semana_abs())
		var n := FilasUI.col(0)
		n.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		n.add_child(Tema.etiqueta(String(k["n"]), 12, Tema.TEXTO))
		n.add_child(Tema.etiqueta(Idioma.t("le quedan %s") % (Tema.cuantos(quedan / 52, "año", "años") if quedan >= 52 else Tema.cuantos(quedan, "semana", "semanas")), 10, Tema.TEXTO_SUAVE))
		fila.add_child(n)
		c.add_child(fila)
	return FilasUI.tarjeta(c, FilasUI.HONDO)


func _vacante(vac: Dictionary) -> Control:
	var bc := motor.mod.bc
	var c := FilasUI.col(4)
	c.add_child(Tema.etiqueta(Idioma.t("Cupo del Consejo por llenar"), 14, Tema.ORO, true))
	c.add_child(Tema.etiqueta(Idioma.t("Termina el periodo de %s. Propón a alguien y el Senado vota (probabilidad hoy %s). Si no propones en %s, lo ocupa un técnico de carrera.") % [String(vac["sale"]), Tema.pct_frac(bc.prob_senado()), Tema.cuantos(maxi(0, int(vac["hasta"]) - motor.eventos.semana_abs()), "semana", "semanas")], 12, Tema.TEXTO))
	for p in BancoCentral.PERFILES:
		var perfil := String(p)
		var v := bc.verificar("nombrar", perfil)
		var b := Tema.boton_secundario("%s · %s" % [String(vac["cands"][perfil]), Idioma.t(String(PERFIL[perfil]))], Tema.CREMA, 44)
		b.name = "Nombrar_" + perfil
		b.disabled = not bool(v["ok"])
		b.tooltip_text = Idioma.t(String(PERFIL_TXT[perfil])) if bool(v["ok"]) else Razones.texto(v)
		b.clip_text = true
		b.pressed.connect(func() -> void:
			var r := bc.decidir("nombrar", perfil)
			Feedback.sonar("decision")
			_avisar(Razones.texto(r) if not bool(r.get("ok", false)) else (Idioma.t("El Senado aprobó a %s.") % String(vac["cands"][perfil]) if bool(r["aprobado"]) else Idioma.t("El Senado rechazó a %s: pierdes capital. Propón a otra persona.") % String(vac["cands"][perfil])))
			_armar())
		c.add_child(b)
		c.add_child(Tema.etiqueta(Idioma.t(String(PERFIL_TXT[perfil])), 11, Tema.TEXTO_SUAVE))
	return FilasUI.tarjeta(c, FilasUI.HONDO, Tema.ORO)


func _accion(acc: String) -> Control:
	var bc := motor.mod.bc
	var a: Dictionary = bc.cfg()["acciones"][acc]
	var c := FilasUI.col(3)
	var det := ""
	match acc:
		"reunion":
			det = Idioma.t("1 movimiento. Mejora la confianza y te adelantan qué votaría hoy el Consejo. Una por trimestre.")
		"ancla":
			det = Idioma.t("Capital %s. Baja las expectativas ya; por %s no podrás gastar más de %s de caja por semana en cartas. Si lo rompes: aprobación %s y las expectativas se disparan.") % [Tema.dec_signo(-float(a["capital"])), Tema.cuantos(int(a["semanas"]), "semana", "semanas"), Tema.dec(float(a["tope_gasto"])), Tema.dec_signo(float(a["romper"]["aprobacion"]))]
		"presion":
			det = Idioma.t("Aprobación %s hoy entre los tuyos. Sube el dólar y las expectativas y baja tu credibilidad; un Consejo halcón subirá igual.") % Tema.dec_signo(float(a["aprobacion"]))
	var v := bc.verificar(acc)
	var b := Tema.boton(Idioma.t(String(ACCION[acc])), Tema.ORO, Tema.TINTA, 13, 44) if acc == "reunion" else Tema.boton_secundario(Idioma.t(String(ACCION[acc])), Tema.CREMA, 44)
	b.name = "Bc_" + acc
	b.disabled = not bool(v["ok"])
	b.pressed.connect(func() -> void:
		var r := bc.decidir(acc)
		Feedback.sonar("decision")
		_avisar(Razones.texto(r) if not bool(r.get("ok", false)) else _reaccion(acc))
		_armar())
	c.add_child(b)
	c.add_child(Tema.etiqueta(det if bool(v["ok"]) else Razones.texto(v), 11, Tema.TEXTO_SUAVE))
	return c


func _reaccion(acc: String) -> String:
	var lista: Array = FichasPersonajes.lineas().get("banco_central", {}).get("reaccion", {}).get(acc, [])
	return Idioma.t(String(lista[motor.eventos.semana_abs() % lista.size()])) if not lista.is_empty() else ""


func _cerrar() -> Button:
	var b := Tema.boton(Idioma.t("Cerrar"), Tema.PANEL, Tema.TEXTO, 13, 48)
	b.name = "Cerrar"
	b.pressed.connect(queue_free)
	return b


func _avisar(t: String) -> void:
	if al_cambio.is_valid():
		al_cambio.call(t)
