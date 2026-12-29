class_name FichaReto
extends PanelContainer
## La carta del reto semanal de transporte en «Desafío de la semana»: qué comunas unir, con cuánto y tu marca. Abre PantallaReto y al volver
## se pinta de nuevo.

static var _hechos := {}  # semana -> reto ya calculado (cuesta unas décimas en un teléfono)
var _datos: Dictionary = {}
var _clave := ""
var _motor: MotorTurno
var _arma: RetoLinea


static func crear(datos: Dictionary, clave: String) -> FichaReto:
	var f := FichaReto.new()
	f.name = "FichaReto"
	f._datos = datos
	f._clave = clave
	f.add_theme_stylebox_override("panel", Tema.caja(Tema.PANEL, 14, Tema.ORO, 1))
	return f


func _ready() -> void:
	set_process(false)
	_pintar({})
	await get_tree().process_frame  # la pantalla aparece primero: el reto se calcula después
	if not is_inside_tree():
		return
	if not _hechos.has(_clave):
		_motor = PantallaReto.ciudad(_datos)
		_arma = RetoLinea.new(_clave, _motor.mod.lineas)
		set_process(true)
	else:
		_pintar(_hechos[_clave])


func _process(_d: float) -> void:
	## Arma el reto de a poco: unos milisegundos por cuadro.
	var fin := Time.get_ticks_msec() + 8
	while Time.get_ticks_msec() < fin:
		if _arma.avanzar():
			_hechos[_clave] = _arma.reto
			set_process(false)
			_soltar()
			_pintar(_hechos[_clave])
			return


func _soltar() -> void:
	_arma = null
	if _motor != null:
		LiberarMotor.liberar(_motor)
		_motor = null


func _exit_tree() -> void:
	set_process(false)
	_soltar()


static func de(clave: String) -> Dictionary:
	## El reto de esa semana si ya se armó; {} si no.
	return _hechos.get(clave, {})


func _pintar(r: Dictionary) -> void:
	for h in get_children():
		remove_child(h)
		h.queue_free()
	var fila := HBoxContainer.new()
	fila.add_theme_constant_override("separation", 12)
	add_child(fila)
	var v := FilasUI.col(6)
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	v.add_child(Tema.etiqueta(Idioma.t("RETO DE TRANSPORTE"), 10, Tema.ORO, true))
	if r.is_empty():
		v.add_child(Tema.etiqueta(Idioma.t("Preparando el mapa…"), 12, Tema.TEXTO_SUAVE))
		fila.add_child(v)
		return
	var arte := TextureRect.new()
	arte.texture = Tema.textura_arte(CartasDeLinea.ARTE % ("modo_" + String(r["regla"]["modos"][0])))
	arte.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	arte.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	arte.custom_minimum_size = Vector2(84, 112)
	arte.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	arte.mouse_filter = Control.MOUSE_FILTER_IGNORE
	fila.add_child(arte)
	fila.add_child(v)
	v.add_child(Tema.etiqueta(Idioma.t("De %s a %s") % [r["a"]["n"], r["b"]["n"]], 18, Tema.TEXTO, true))
	v.add_child(Tema.etiqueta(Idioma.t("Mueve la mayor cantidad de viajes al día con US$ %s M. %s.") % [Tema.miles(roundi(float(r["tope"]))), Idioma.t(String(r["regla"]["nombre"]))], 13, Tema.TEXTO))
	var mia := RegistroReto.de(_clave)
	if mia.has("viajes"):
		var marca := HBoxContainer.new()
		marca.add_theme_constant_override("separation", 8)
		var est := Control.new()
		est.custom_minimum_size = Vector2(66, 22)
		est.accessibility_name = Idioma.t("%d de 3 estrellas") % int(mia["estrellas"])
		est.draw.connect(func() -> void:
			for k in range(3):
				est.draw_colored_polygon(HojaReto._estrella(Vector2(11.0 + 22.0 * k, 11.0), 10.0), Tema.ORO if k < int(mia["estrellas"]) else Tema.OCEANO))
		marca.add_child(est)
		var t := Tema.etiqueta(Idioma.t("Tu marca: %s.") % (Idioma.t("%s viajes al día") % Tema.miles(PantallaReto._redondo(mia["viajes"]))), 12, Tema.ORO, false, 600)
		t.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		marca.add_child(t)
		v.add_child(marca)
	var b := Tema.boton_secundario(Idioma.t("Mejorar mi línea") if mia.has("viajes") else Idioma.t("Trazar mi línea"), Tema.ORO, 48.0)
	b.name = "JugarReto"
	b.pressed.connect(_abrir)
	v.add_child(b)


func _abrir() -> void:
	var p := PantallaReto.crear_reto(_datos, _clave)
	p.cerrada.connect(func() -> void: _pintar(_hechos[_clave]))
	var capa: Node = self
	while capa != null and not capa is PantallaDesafio:
		capa = capa.get_parent()
	(capa if capa != null else get_parent()).add_child(p)
