class_name GuiaLinea
extends Control
## Tutorial para trazar la primera línea: se aprende haciéndola, no leyendo. Un personaje dice una sola cosa a la vez y la guía avanza cuando el
## jugador la hace: elige un tipo, pone tres estaciones donde late el mapa, corrige una, juega un consejo y presenta el proyecto. No obliga: si
## pone la estación en otra parte, sigue igual. Se salta cuando quiera, se repite con «?» y sale una sola vez (Tutorial.CLAVE).

const CLAVE := "guia_lineas"
const PASOS := {"tipo": 1, "punto_0": 2, "punto_1": 2, "punto_2": 2, "corrige": 3, "mejora": 4, "presenta": 5, "decide": 6}
const TOTAL := 6
const ANCHO := 420.0
const CERCA := 900.0  # metros: ahí ya hay una línea tuya

signal cerrada

var p: PantallaLinea
var paso := ""
var _puntos := PackedVector2Array()
var _corrigio := false
var _mejoro := false
var _arrastra := false
var _fila: HBoxContainer
var _cuenta: Label
var _texto: Label
var _sigue: Button
var _busto: PersonajePixel


static func toca() -> bool:
	## ¿Sale sola? Solo la primera vez que se traza una línea.
	return Tutorial.debe_mostrar(CLAVE)


static func crear(pantalla: PantallaLinea) -> GuiaLinea:
	var g := GuiaLinea.new()
	g.name = "GuiaLinea"
	g.p = pantalla
	g._puntos = _lugar(pantalla.l)
	g.mouse_filter = Control.MOUSE_FILTER_IGNORE
	g.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	if pantalla._ancha:
		g.offset_right = -MesaObra.ANCHO
	g._armar()
	return g


static func _lugar(l: LineasLibres) -> PackedVector2Array:
	## Las tres estaciones que se proponen: el primer lugar donde el jugador todavía no tiene una línea.
	var res := PackedVector2Array()
	for lugar in l.cfg()["guia"]["lugares"]:
		res = AnalisisLinea.puntos_de(lugar)
		var libre := true
		for ln in l.propias():
			for q in AnalisisLinea.puntos_de(ln["estaciones"]):
				libre = libre and l.mapa().metros(q, res[0]) > CERCA and l.mapa().metros(q, res[1]) > CERCA
		if libre:
			break
	return res


static func alternar(pantalla: PantallaLinea) -> void:
	## Abre el tutorial o, si ya estaba, lo cierra: la primera vez sale solo y después con «?».
	if pantalla.guia != null:
		pantalla.guia.cerrar()
		return
	if pantalla.linea != "":  # ampliar es otra cosa: enseña con una línea nueva
		pantalla._elegir_linea("")
		pantalla._ir_a("tipo" if pantalla.mapa.est.is_empty() else "traza")
	var g := crear(pantalla)
	pantalla.guia = g
	g.cerrada.connect(func() -> void:
		pantalla.guia = null
		pantalla._tapar()
		pantalla._pintar())
	pantalla.add_child(g)
	pantalla._tapar()
	pantalla._pintar()


func _armar() -> void:
	_fila = HBoxContainer.new()
	_fila.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_fila.add_theme_constant_override("separation", 6)
	_fila.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_LEFT)
	_fila.grow_vertical = Control.GROW_DIRECTION_BEGIN
	add_child(_fila)
	var linea := Elenco.linea("jefe_gabinete", "")
	var soporte := Control.new()
	soporte.mouse_filter = Control.MOUSE_FILTER_IGNORE
	soporte.custom_minimum_size = Vector2(PersonajePixel.COLUMNAS, PersonajePixel.FILAS) * 2.0
	soporte.size_flags_vertical = Control.SIZE_SHRINK_END
	_busto = PersonajePixel.new()
	_busto.escala = 2
	_busto.nombre = String(linea["quien"])
	_busto.rol = String(linea["rol"])
	soporte.add_child(_busto)
	_fila.add_child(soporte)
	var burbuja := PanelContainer.new()
	burbuja.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var sb := Tema.caja(Tema.CREMA, 14, Tema.ORO, 2)
	sb.content_margin_left = 12.0
	sb.content_margin_right = 6.0
	sb.content_margin_top = 4.0
	sb.content_margin_bottom = 6.0
	sb.shadow_color = Color(Color.BLACK, 0.3)
	sb.shadow_size = 6
	burbuja.add_theme_stylebox_override("panel", sb)
	_fila.add_child(burbuja)
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 6)
	burbuja.add_child(h)
	var v := VBoxContainer.new()
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	v.add_theme_constant_override("separation", 1)
	h.add_child(v)
	_cuenta = Tema.etiqueta_corta("", 10, Tema.ROJO.lerp(Color.BLACK, 0.25), true)
	_texto = Tema.etiqueta("", 13, Tema.TINTA, false, 600)
	_texto.name = "TextoGuia"
	v.add_child(_cuenta)
	v.add_child(_texto)
	var lado := VBoxContainer.new()
	lado.alignment = BoxContainer.ALIGNMENT_CENTER
	lado.add_theme_constant_override("separation", 2)
	h.add_child(lado)
	var saltar := Tema.boton(tr("Saltar"), Color(Tema.CREMA, 0.0), Tema.TINTA, 12, 44)
	saltar.name = "SaltarGuia"
	saltar.focus_mode = Control.FOCUS_NONE
	saltar.pressed.connect(cerrar.bind(true))
	_sigue = Tema.boton(tr("Sigue"), Tema.ORO, Tema.TINTA, 12, 44)
	_sigue.name = "SigueGuia"
	_sigue.focus_mode = Control.FOCUS_NONE
	_sigue.pressed.connect(seguir)
	lado.add_child(saltar)
	lado.add_child(_sigue)


func _ready() -> void:
	p.mapa.arrastrando.connect(func() -> void: _arrastra = true)
	p.mapa.cambiado.connect(func() -> void:
		_corrigio = _corrigio or _arrastra
		_arrastra = false)
	_fila.resized.connect(p._tapar)
	revisar()


func alto() -> float:
	## Lo que ocupa sobre la mesa: el mapa lo descuenta de lo que deja libre.
	return _fila.size.y + 14.0 if _fila != null else 0.0


func seguir() -> void:
	## «Sigue»: pasa sin hacer lo que se propone (mover una estación o jugar un consejo).
	if paso == "corrige":
		_corrigio = true
	elif paso == "mejora":
		_mejoro = true
	revisar()


func cerrar(vista: bool = true) -> void:
	## Terminó o la saltaron: no vuelve a salir sola. Con `vista` en false (se fue a ampliar otra línea), queda para la próxima.
	if vista:
		Tutorial.marcar_visto(CLAVE)
	hide()
	queue_free()
	cerrada.emit()


func jugo_consejo() -> void:
	## La pantalla avisa que se jugó un consejo.
	_mejoro = true


func cual() -> String:
	## El paso que toca según lo que ya está hecho en pantalla. Deshacer también retrocede la guía; «» cuando ya no hay más que enseñar.
	match p.fase:
		"tipo":
			return "tipo"
		"traza" when p.linea == "":
			if p.mapa.est.size() < _puntos.size():
				return "punto_%d" % p.mapa.est.size()
			if not _corrigio:
				return "corrige"
			return "mejora" if not _mejoro and not p.consejos.is_empty() else "presenta"
		"decide":
			return "decide"
	return ""


func destino() -> Vector2:
	## Dónde late el mapa: la estación que se propone poner. INF si el paso no apunta a un lugar.
	if not paso.begins_with("punto_"):
		return Vector2.INF
	return p.mapa.ajustada(_puntos[int(paso.right(1))], EditorLinea.RADIO_TOQUE)


func revisar() -> void:
	var toca_ := cual()
	if toca_ == "":
		cerrar(p.fase == "carta")
		return
	if toca_ == paso or (toca_ == "presenta" and not _mejoro and p.is_processing()):
		return  # todavía busca consejos: mejor esperar que saltarse ese paso
	paso = toca_
	queue_redraw()
	var q := destino()
	if paso == "punto_0" or (q != Vector2.INF and not p.mapa._libre().grow(-20.0).has_point(p.mapa._px(q))):
		p.mapa.encuadrar(_puntos)
	_cuenta.text = tr("PASO %d DE %d") % [int(PASOS[paso]), TOTAL]
	_texto.text = _dice()
	_sigue.visible = paso in ["corrige", "mejora"]
	_fila.accessibility_name = "%s. %s" % [_cuenta.text, _texto.text]
	_busto.emocion("contento" if paso in ["mejora", "presenta"] else "")
	_acomodar()


func _dice() -> String:
	match paso:
		"tipo":
			return tr("Elige una carta: dice cuánto cuesta y cuánta gente lleva.")
		"punto_0":
			return tr("Toca donde late. Ahí vive mucha gente sin Metro cerca.")
		"punto_1":
			return tr("Ahora aquí. La línea busca sola las calles.")
		"punto_2":
			var n := p.mapa.nombre_en(destino())
			return tr("Llega hasta %s: ahí la gente se cambia de línea.") % n if n != "" else tr("Una más: con tres ya la puedes presentar.")
		"corrige":
			return tr("Arrastra una estación y mira cómo cambia la nota. Si solo la tocas, la puedes quitar.")
		"mejora":
			return tr("El número es la nota, de 1 a 7. Toca una carta de consejo y juégala para subirla.")
		"presenta":
			return tr("Cuando te guste, preséntala. Hasta ahora no has gastado nada.") if p.mesa.boton.disabled == false else tr("Todavía no se puede presentar: abajo dice por qué. Mueve o agrega una estación.")
	return tr("Unas decisiones se pagan hoy y otras más adelante. Al final, da vuelta la carta: dice de dónde sale la nota.")


func _acomodar() -> void:
	var ancho := minf(ANCHO, size.x - 16.0)
	_fila.offset_left = 8.0
	_fila.offset_right = 8.0 + ancho
	_fila.offset_bottom = -8.0 - (0.0 if p._ancha else p.mesa.size.y)
	_fila.offset_top = _fila.offset_bottom


func _process(_delta: float) -> void:
	revisar()
	if is_queued_for_deletion():
		return
	_acomodar()
	if paso == "presenta":  # el botón puede apagarse al corregir
		_texto.text = _dice()
	if paso.begins_with("punto_") or paso == "corrige":
		queue_redraw()


func _draw() -> void:
	var late := 0.5 + 0.5 * sin(float(Time.get_ticks_msec()) / 230.0) if Movimiento.activo() else 0.5
	var q := destino()
	if q != Vector2.INF:
		var c := p.mapa._px(q)
		draw_circle(c, 15.0 + 7.0 * late, Color(Tema.ORO, 0.35), true, -1.0, true)
		draw_arc(c, 13.0, 0.0, TAU, 40, Tema.TINTA, 6.0, true)
		draw_arc(c, 13.0, 0.0, TAU, 40, Tema.ORO, 3.0, true)
		var y := c.y - 24.0 - 6.0 * late  # una flecha que baja sobre el lugar
		var flecha := PackedVector2Array([Vector2(c.x - 9.0, y - 12.0), Vector2(c.x + 9.0, y - 12.0), Vector2(c.x, y)])
		draw_colored_polygon(flecha, Tema.ORO)
		draw_polyline(flecha + PackedVector2Array([flecha[0]]), Tema.TINTA, 2.0, true)
	elif paso == "corrige" and p.mapa._arrastre < 0 and p.mapa.est.size() > 1:
		var c := p.mapa._px(p.mapa.est[1])
		for u in [Vector2.UP, Vector2.DOWN, Vector2.LEFT, Vector2.RIGHT]:  # las cuatro flechas de «se puede mover»
			var base: Vector2 = c + u * (17.0 + 4.0 * late)
			var n: Vector2 = u.orthogonal() * 6.0
			var punta := PackedVector2Array([base + n, base - n, base + u * 9.0])
			draw_colored_polygon(punta, Tema.ORO)
			draw_polyline(punta + PackedVector2Array([punta[0]]), Tema.TINTA, 1.6, true)
