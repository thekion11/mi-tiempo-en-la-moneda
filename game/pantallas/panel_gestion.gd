class_name PanelGestion
extends VBoxContainer
## Panel "Gestión" de la barra inferior: pestañas Gabinete, Equipo (asesores), Coalición e Internos (movimientos internos) y Ciencia (investigación de tecnologías, V3-25).
## Arriba, la fila de HojasGestion abre Hacienda (antes la pestaña «Fondos»), Mundo y Partido en menús propios.
## Solo llama al facade MotorTurno; cada acción queda en el guardado por eventos.

const TABS := [["gabinete", "Gabinete"], ["equipo", "Equipo"], ["coalicion", "Coalición"], ["internos", "Internos"], ["encargos", "Encargos"], ["ciencia", "Ciencia"], ["ruta", "Hoja de ruta"], ["nombramientos", "Nombramientos"], ["remocion", "Remover"], ["cambio", "Cambio"]]
static var pestana: String = "gabinete"

var motor: MotorTurno
var avisar: Callable
var cambio: Callable  # tras una acción: guardar y refrescar la pantalla de día
var por_partes := false  # en la pantalla del día: lo oculto del tablero entra en el cuadro siguiente (FPS 29-dic-2026)
var _zona: Control


static func crear(p_motor: MotorTurno, p_avisar: Callable, p_cambio: Callable, p_por_partes: bool = false) -> PanelGestion:
	var g := PanelGestion.new()
	g.motor = p_motor
	g.avisar = p_avisar
	g.cambio = p_cambio
	g.por_partes = p_por_partes
	g.add_theme_constant_override("separation", 8)
	g.construir()
	return g


func construir() -> void:
	var fila := HBoxContainer.new()  # §FB: pestañas como botones chicos en una sola fila que se desliza (antes una grilla de tres filas)
	fila.add_theme_constant_override("separation", 6)
	var tabs: Array = TABS
	if motor.estado.etapa == "oposicion":  # sin gabinete ni movimientos internos: solo alianzas
		tabs = [["coalicion", tr("Coalición")]]
		pestana = "coalicion"
	elif motor.estado.etapa != "gobierno":  # la investigación y los nombramientos solo existen gobernando
		tabs = TABS.filter(func(t: Array) -> bool: return not ["ciencia", "ruta", "nombramientos", "remocion", "internos", "cambio", "encargos"].has(t[0]))  # §EP: los internos solo gobernando
		if ["ciencia", "ruta", "nombramientos", "remocion", "internos", "cambio", "encargos"].has(pestana):
			pestana = "gabinete"
	if not motor.catalogo_leyes.has("tecnologias"):
		tabs = tabs.filter(func(t: Array) -> bool: return t[0] != "ciencia")
		if pestana == "ciencia":
			pestana = "gabinete"
	if not motor.mod.ruta.hay():  # §HR: sin datos o en una época histórica no hay hoja de ruta
		tabs = tabs.filter(func(t: Array) -> bool: return t[0] != "ruta")
	if not motor.catalogo_leyes.has("adp"):
		tabs = tabs.filter(func(t: Array) -> bool: return t[0] != "nombramientos")
	if not motor.catalogo_leyes.has("remocion"):  # §EG
		tabs = tabs.filter(func(t: Array) -> bool: return t[0] != "remocion")
	if not motor.mod.encargos.activo():  # encargos propios de los ministros (26-dic-2026)
		tabs = tabs.filter(func(t: Array) -> bool: return t[0] != "encargos")
	if not motor.catalogo_leyes.has("crisis_gabinete"):  # cambio de gabinete con entrevistas (14-dic-2026)
		tabs = tabs.filter(func(t: Array) -> bool: return t[0] != "cambio")
	var ocultas: Array = tabs.filter(func(t: Array) -> bool: return not Desbloqueos.visible(motor, t[0]))  # §DV: entrada gradual
	tabs = tabs.filter(func(t: Array) -> bool: return not ocultas.has(t))
	if not tabs.any(func(t: Array) -> bool: return t[0] == pestana):  # p. ej. la vieja «fondos», hoy en Hacienda
		pestana = String(tabs[0][0])
	var migas := Migas.crear([["gestion", tr("Coalición") if motor.estado.etapa == "oposicion" else tr("Gestión")]])  # #17: el mismo nombre que su botón de la barra
	for t in tabs:
		if t[0] == pestana:
			migas.despues_de("gestion", [[t[0], t[1]]])
	set_meta("migas", migas)
	add_child(migas)
	for t in tabs:
		var b := Tema.boton(t[1], Tema.ORO if pestana == t[0] else Tema.PANEL, Tema.TINTA if pestana == t[0] else Tema.TEXTO, 12, 44)
		b.custom_minimum_size.x = maxf(Tema.TACTIL, Tema.fuente_titulo().get_string_size(Idioma.t(String(t[1])), HORIZONTAL_ALIGNMENT_LEFT, -1, b.get_theme_font_size("font_size")).x + 28.0)  # con el tamaño real: medido a 12 px, la letra grande cortaba «Gabinet»
		if pestana == t[0]:
			b.name = "PestanaActiva"
		b.pressed.connect(func() -> void:
			var ids := tabs.map(func(x: Array) -> String: return x[0])
			var hacia := signf(float(ids.find(t[0]) - ids.find(pestana)))
			pestana = t[0]
			UltimoPanel.anotar_pestana(pestana)  # #20
			reconstruir()
			if hacia != 0.0: TransicionVista.entrar(_zona, Vector2(TransicionVista.PASO_LATERAL * hacia, 0.0)))  # entra desde el lado al que se navega
		fila.add_child(b)
	add_child(HojasGestion.fila(motor, avisar, cambio))  # Hacienda, Mundo y Partido: menús propios
	var desliz := ScrollContainer.new()
	desliz.name = "PestanasGestion"
	desliz.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	desliz.custom_minimum_size.y = 48.0
	desliz.add_child(fila)
	add_child(desliz)
	desliz.sort_children.connect(func() -> void: desliz.ensure_control_visible(fila.get_node("PestanaActiva") as Control), CONNECT_ONE_SHOT | CONNECT_DEFERRED)  # al rehacer el panel la fila volvía al principio y la pestaña abierta quedaba fuera de la vista
	if Desbloqueos.quedan_ocultas(motor):  # §DW: el dueño quiere sacar el tutorial progresivo con un botón
		var todo := Tema.boton("Mostrar todo", Tema.PANEL, Tema.TEXTO, 12, 44)
		todo.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		todo.tooltip_text = "Apaga la entrada gradual: todas las pestañas a la vista. Se puede volver a activar en Opciones."
		todo.pressed.connect(func() -> void:
			Desbloqueos.apagar()
			avisar.call(tr("Listo: ya ves todas las pestañas. En Opciones puedes volver a la entrada gradual."))
			cambio.call()
			reconstruir())
		add_child(todo)
	_zona = Control.new()
	_zona.size_flags_vertical = Control.SIZE_EXPAND_FILL
	add_child(_zona)
	_pintar()


func reconstruir() -> void:
	for h in get_children():
		h.queue_free()
	construir()
	CachePanel.remarcar(self)  # guardado en la pantalla del día: su huella es la de la pestaña que muestra ahora (FPS 29-dic-2026)


func _accion() -> void:
	cambio.call()
	reconstruir()


func _pintar() -> void:
	var c: Control
	match pestana:
		"equipo":
			c = PanelEquipo.crear(motor, avisar, _accion)
		"coalicion":
			c = PanelCoalicion.crear(motor, avisar, _accion)
		"internos":
			c = PanelInternos.crear(motor, avisar, _accion)
		"nombramientos":
			c = PanelNombramientos.crear(motor, avisar, _accion)
		"remocion":
			c = PanelRemocion.crear(motor, avisar, _accion)
		"cambio":
			c = PanelCambioGabinete.crear(motor, avisar, _accion)
		"encargos":
			c = PanelEncargos.crear(motor, avisar, _accion)
		"ciencia":
			c = FilasUI.scroll(SeccionCiencia.crear(motor, avisar, _accion))
		"ruta":
			c = FilasUI.scroll(SeccionRuta.crear(motor, avisar, _accion))  # §HR
		_:
			c = _gabinete()
	c.set_anchors_preset(Control.PRESET_FULL_RECT)
	_zona.add_child(c)
	PrimeraVez.panel(self, pestana)  # #81: la primera vez en cada pestaña, su personaje dice para qué sirve


func _gabinete() -> Control:
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 8)
	if motor.estado.etapa == "gobierno" and not motor.mod.crisis_gab.crisis().is_empty():  # crisis de gabinete: un toque lleva a la pestaña «Cambio»
		var b := Tema.boton("Crisis de gabinete: haz el cambio", Tema.ROJO, Tema.TEXTO, 13, 44)
		b.name = "IrCambioGabinete"
		b.pressed.connect(func() -> void:
			pestana = "cambio"
			reconstruir())
		col.add_child(b)
	var sel := PanelGabinete.crear(motor, tr("Confirmar gabinete"), func() -> void:
		avisar.call(tr("Gabinete actualizado: tu mano se ajustó a las nuevas áreas."))
		_accion(), avisar, true, por_partes)
	sel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	col.add_child(sel)
	var rel := texto_relaciones(motor)
	if rel != "":
		var l := Tema.etiqueta(rel, 11, Tema.TEXTO_SUAVE)
		l.name = "RelacionesActores"
		col.add_child(l)
	return col


const MAX_RELACIONES := 5  # cuántos actores caben en el pie del gabinete (los más tensos primero)


static func texto_relaciones(p_motor: MotorTurno) -> String:
	## PR-24: tu relación (0 a 100) con los actores con quienes ya decidiste algo, visible durante la partida y no solo al final.
	## Avisa del ministro que renunciará con un desaire más y del que ya rinde más (umbrales de leyes.json › gabinete › identidad).
	var actores := p_motor.eventos.relaciones_actores()
	if actores.is_empty():
		return ""
	actores.reverse()  # vienen de mejor a peor: primero lo que pide atención
	var ident: Dictionary = p_motor.catalogo_leyes["gabinete"]["identidad"]
	var paso := float(p_motor.catalogo_leyes["actores"]["paso"])
	var partes: Array[String] = []
	for a in actores.slice(0, MAX_RELACIONES):
		var r := float(a["relacion"])
		var t := "%s %d" % [Idioma.t(String(a["nombre"]).replace("Ministerio: ", "")), roundi(r)]
		if p_motor.gabinete.de_ministerio(String(a["id"])) != "":
			if r - paso <= float(ident["renuncia_bajo"]):
				t += Idioma.t(" (otro desaire y renuncia)")
			elif r >= float(ident["estrella_sobre"]):
				t += Idioma.t(" (rinde más)")
		else:  # PR-24: instituciones aliadas u hostiles ayudan o estorban cada semana
			var est := p_motor.mod.actores.estado_de(String(a["id"]))
			if est != "neutral":
				t += " (%s)" % est
		partes.append(t)
	var resto := actores.size() - partes.size()
	return Idioma.t("Tu relación con los actores (0 a 100): %s%s.") % [" · ".join(partes), (Idioma.t(" y %d más") % resto) if resto > 0 else ""]
