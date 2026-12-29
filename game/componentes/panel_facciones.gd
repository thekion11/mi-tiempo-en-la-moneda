class_name PanelFacciones
extends Control
## Facciones de tu partido (ronda 16, 22-dic-2026; dueño: «tambien profunidzar en mecanicas»). Hoja sobre la pantalla del día: cada ala
## de tu bancada con su líder (cara), sus escaños, su lealtad, lo que le gusta, lo que pide y cuántos díscolos te deja hoy en el Congreso,
## con sus decisiones (escuchar, un cargo, disciplinar, reconciliar). Se abre desde el Despacho y desde Congreso › Tu partido. Solo
## presentación: todo lo decide FaccionesPartido.

const ACCIONES := {"escuchar": "Escuchar", "cargo": "Un cargo para su líder", "disciplinar": "Disciplinar", "reconciliar": "Reconciliar"}
const DEMANDAS := {"carta": "Juega una carta de %s", "ley": "Consigue que se apruebe una ley", "region": "Sal de gira o inaugura una obra"}

var motor: MotorTurno
var al_cambio := Callable()
var _col: VBoxContainer
var _pie: VBoxContainer


static func crear(p_motor: MotorTurno, p_al_cambio: Callable) -> PanelFacciones:
	var p := PanelFacciones.new()
	p.name = "PanelFacciones"
	p.motor = p_motor
	p.al_cambio = p_al_cambio
	p.set_meta("atras", p.queue_free)  # botón Atrás de Android
	return p


static func estado_corto(m: MotorTurno) -> String:
	## Una frase: cuántos de tu bancada no votarían contigo hoy, o que vota unida; y la demanda más próxima.
	var d := m.mod.facc.total_discolos()
	var txt := Idioma.t("Tu bancada vota unida.") if d[0] + d[1] == 0 else Idioma.t("Hoy no votarían contigo %s y %s de tu bancada.") % [Tema.cuantos(d[0], "diputado", "diputados"), Tema.cuantos(d[1], "senador", "senadores")]
	for f in m.mod.facc.lista():
		if int(f["quiebre"]) > 0:
			return txt + " " + Idioma.t("%s rompió contigo.") % Idioma.t(m.mod.facc.nombre(FaccionesPartido.IDS.find(String(f["id"]))))
	return txt


static func texto_demanda(m: MotorTurno, dem: Dictionary) -> String:
	## «Pide: juega una carta de Salud · quedan 3 semanas».
	if dem.is_empty():
		return ""
	var que := Idioma.t(String(DEMANDAS[String(dem["t"])]))
	if String(dem["t"]) == "carta":
		que = que % BloqueoCarta.nombre_cat(String(dem["cat"]))
	var faltan := maxi(0, int(dem["hasta"]) - m.eventos.semana_abs())
	return Idioma.t("Pide: %s · %s") % [que.to_lower(), Idioma.t("vence esta semana") if faltan == 0 else Idioma.t("quedan %s") % Tema.cuantos(faltan, "semana", "semanas")]


static func dicho(m: MotorTurno, f: Dictionary) -> String:
	## Lo que dice hoy su líder, según su lealtad (texto de data/lineas_personajes.json › facciones › dichos).
	var tramo := "rota" if int(f["quiebre"]) > 0 else ("alta" if float(f["l"]) >= 60.0 else ("media" if float(f["l"]) >= 45.0 else "baja"))
	var lista: Array = FichasPersonajes.lineas().get("facciones", {}).get("dichos", {}).get(tramo, [])
	if lista.is_empty():
		return ""
	return Idioma.t(String(lista[Huella.fnv32("%s:%d" % [String(f["id"]), m.eventos.semana_abs()]) % lista.size()]))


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
	var fc := motor.mod.facc
	_col.add_child(Tema.etiqueta(Idioma.t("TU PARTIDO POR DENTRO"), 10, Tema.ORO, true))
	_col.add_child(Tema.etiqueta(Idioma.t("Facciones de tu bancada"), 18, Tema.TEXTO, true))
	if not fc.activo() or fc.estado().is_empty():
		_col.add_child(Tema.etiqueta(Idioma.t("Las facciones de tu partido aparecen cuando gobiernas con diputados o senadores propios."), 12, Tema.TEXTO_SUAVE))
		_pie.add_child(_cerrar())
		return
	_col.add_child(Tema.etiqueta(Idioma.t("Tus parlamentarios no votan en bloque: cada ala te acompaña según lo que haces. Bajo 45 de lealtad, algunos se vuelven díscolos y votan como cualquier otro parlamentario."), 12, Tema.TEXTO_SUAVE))
	var d := fc.total_discolos()
	_col.add_child(Tema.etiqueta(estado_corto(motor), 13, Tema.bien() if d[0] + d[1] == 0 else Tema.mal(), true))
	for f in fc.lista():
		_col.add_child(_tarjeta_faccion(f))
	_col.add_child(FilasUI.nota("Facciones y líderes ficticios; cifras ilustrativas."))
	_pie.add_child(_cerrar())


static func vestir_cara(cara: PersonajePixel, lider: Dictionary) -> void:
	## La cara de un líder ficticio, con el peinado que corresponde a su género.
	cara.nombre = String(lider["nombre"])
	cara.rol = "dirigente"
	cara.pistas = {"fem": String(lider["genero"]) == "f"}


func _tarjeta_faccion(f: Dictionary) -> Control:
	var fc := motor.mod.facc
	var i := FaccionesPartido.IDS.find(String(f["id"]))
	var lider := fc.lider(i)
	var caja := FilasUI.col(4)
	var cab := HBoxContainer.new()
	cab.add_theme_constant_override("separation", 8)
	var cara := PersonajePixel.new()
	vestir_cara(cara, lider)
	cara.escala = 2
	cara.encuadre = "cara"
	cara.animado = false
	cara.emocion("contento" if float(f["l"]) >= 60.0 else ("molesto" if float(f["l"]) < 45.0 or int(f["quiebre"]) > 0 else "neutral"))
	cara.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	cara.mouse_filter = Control.MOUSE_FILTER_IGNORE
	cara.visible = String(lider["nombre"]) != ""  # en una época anterior a 1990 el ala no tiene líder con nombre ni cara (FaccionesPartido.lider)
	cab.add_child(cara)
	var tit := FilasUI.col(0)
	tit.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tit.add_child(Tema.etiqueta(Idioma.t(fc.nombre(i)), 14, Tema.TEXTO, true))
	var esc: PackedInt32Array = f["escanos"]
	var asientos := Idioma.t("%d dip. y %d sen.") % [esc[0], esc[1]]
	tit.add_child(Tema.etiqueta("%s · %s" % [String(lider["nombre"]), asientos] if String(lider["nombre"]) != "" else asientos, 11, Tema.TEXTO_SUAVE))
	cab.add_child(tit)
	var lv := Tema.etiqueta(Tema.dec(float(f["l"]), 0), 18, color_lealtad(float(f["l"])), true)
	lv.name = "Lealtad_" + String(f["id"])
	lv.autowrap_mode = TextServer.AUTOWRAP_OFF
	lv.custom_minimum_size.x = 30.0
	lv.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	cab.add_child(lv)
	caja.add_child(cab)
	caja.add_child(barra_lealtad(float(f["l"]), float(fc.cfg()["umbral_discolos"])))
	caja.add_child(Tema.etiqueta("«%s»" % dicho(motor, f), 12, Tema.CREMA))
	caja.add_child(Tema.etiqueta(Idioma.t(String(FichasPersonajes.lineas().get("facciones", {}).get("quiere", {}).get(String(f["id"]), ""))), 11, Tema.TEXTO_SUAVE))
	var gusta: Array = f["gusta"]
	if not gusta.is_empty():
		caja.add_child(Tema.etiqueta(Idioma.t("Le gustan tus cartas de %s.") % ", ".join(gusta.map(func(c: String) -> String: return BloqueoCarta.nombre_cat(c))), 11, Tema.TEXTO))
	var dg: Array = f["disgusta"]
	if not dg.is_empty():
		caja.add_child(Tema.etiqueta(Idioma.t("Le molestan las de %s.") % ", ".join(dg.map(func(c: String) -> String: return BloqueoCarta.nombre_cat(c))), 11, Tema.TEXTO))
	var dem := texto_demanda(motor, f["dem"])
	if dem != "":
		caja.add_child(Tema.etiqueta(dem, 12, Tema.ORO, true))
	var dis: PackedInt32Array = f["discolos"]
	if int(f["quiebre"]) > 0:
		caja.add_child(Tema.etiqueta(Idioma.t("Rompió contigo: sus %d diputados y %d senadores votan libres por %s.") % [dis[0], dis[1], Tema.cuantos(int(f["quiebre"]), "semana más", "semanas más")], 12, Tema.mal(), true))
	elif dis[0] + dis[1] > 0:
		caja.add_child(Tema.etiqueta(Idioma.t("Díscolos hoy: %s y %s.") % [Tema.cuantos(dis[0], "diputado", "diputados"), Tema.cuantos(dis[1], "senador", "senadores")], 12, Tema.mal()))
	if int(f["temor"]) > 0:
		caja.add_child(Tema.etiqueta(Idioma.t("Disciplinada: la mitad de sus díscolos se alinea por %s.") % Tema.cuantos(int(f["temor"]), "semana", "semanas"), 11, Tema.TEXTO_SUAVE))
	caja.add_child(_botones(f))
	return FilasUI.tarjeta(caja, FilasUI.HONDO, Tema.mal() if int(f["quiebre"]) > 0 else Color(0, 0, 0, 0))


static func color_lealtad(l: float) -> Color:
	## Verde si te sigue, oro si duda, rojo bajo el umbral de los díscolos.
	return Tema.bien() if l >= 60.0 else (Tema.ORO if l >= 45.0 else Tema.mal())


static func barra_lealtad(l: float, umbral: float) -> Control:
	## Barra de lealtad 0 a 100 con la marca del umbral de los díscolos.
	var c := Control.new()
	c.name = "BarraLealtad"
	c.custom_minimum_size = Vector2(0, 14)
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	c.draw.connect(func() -> void:
		var w := c.size.x
		c.draw_rect(Rect2(0, 3, w, 8), Color(Tema.TEXTO, 0.15))
		c.draw_rect(Rect2(0, 3, w * clampf(l / 100.0, 0.0, 1.0), 8), color_lealtad(l))
		c.draw_rect(Rect2(w * umbral / 100.0 - 0.5, 0, 2, 14), Color(Tema.CREMA, 0.7)))
	return c


func _botones(f: Dictionary) -> Control:
	var grilla := GridContainer.new()
	grilla.columns = 1
	grilla.add_theme_constant_override("h_separation", 6)
	grilla.add_theme_constant_override("v_separation", 6)
	var a_cfg: Dictionary = motor.mod.facc.cfg()["acciones"]
	var lista := ["reconciliar"] if int(f["quiebre"]) > 0 else ["escuchar", "cargo", "disciplinar"]
	for acc in lista:
		var accion := String(acc)
		var costo := _costo(a_cfg[accion])
		var principal := accion == "escuchar" or accion == "reconciliar"
		var b := Tema.boton("%s%s" % [Idioma.t(String(ACCIONES[accion])), costo], Tema.ORO, Tema.TINTA, 12, 44) if principal else Tema.boton_secundario("%s%s" % [Idioma.t(String(ACCIONES[accion])), costo], Tema.CREMA, 44)
		b.name = "%s_%s" % [accion.capitalize(), String(f["id"])]
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.clip_text = true
		b.custom_minimum_size.x = 0.0
		var razon := String(f["puede"][accion])
		b.disabled = razon != ""
		if razon != "":
			b.tooltip_text = Razones.texto({"razon": razon})
		var fid := String(f["id"])
		b.pressed.connect(func() -> void:
			var r := motor.mod.facc.decidir(fid, accion)
			Feedback.sonar("decision")
			_avisar(_resultado(fid, accion, r))
			_armar())
		grilla.add_child(b)
	return grilla


static func _costo(a: Dictionary) -> String:
	if a.has("movimientos"):
		return " (%s)" % Tema.cuantos(int(a["movimientos"]), "mov.", "mov.")
	if a.has("capital"):
		return Idioma.t(" (capital %s)") % Tema.dec(float(a["capital"]))
	if a.has("cohesion"):
		return Idioma.t(" (cohesión %s)") % Tema.dec_signo(float(a["cohesion"]))
	return ""


func _resultado(fid: String, accion: String, r: Dictionary) -> String:
	if not bool(r.get("ok", false)):
		return Razones.texto(r)
	var nom := Idioma.t(motor.mod.facc.nombre(FaccionesPartido.IDS.find(fid)))
	return Idioma.t("%s: lealtad %s.") % [nom, Tema.dec(float(r["lealtad"]), 0)] if accion != "reconciliar" else Idioma.t("%s vuelve a la bancada.") % nom


func _cerrar() -> Button:
	var b := Tema.boton_secundario(Idioma.t("Cerrar"), Tema.TEXTO, 48.0)
	b.name = "Cerrar"
	b.pressed.connect(queue_free)
	return b


func _avisar(t: String) -> void:
	if al_cambio.is_valid():
		al_cambio.call(t)
