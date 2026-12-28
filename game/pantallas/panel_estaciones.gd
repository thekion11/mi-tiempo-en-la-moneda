class_name PanelEstaciones
extends ColorRect
## «Estaciones» de una línea tuya (dueño, 26-dic-2026: «Prepara las cinco», idea 2): eliges una estación en el recorrido, pruebas gratis
## cómo se vería con otro mural, comercio o acceso, y lo pones en ella o en todas las que faltan. Solo presentación: todo lo decide
## EstacionesIdentidad.

const PARTES := ["m", "c", "a"]
const VACIO := {"m": "Todavía sin mural. Los seis cuestan y gustan lo mismo: elige el que quieras.", "c": "Todavía sin comercio.", "a": "Con el ascensor que trae la obra.", "a_calle": "Con la rampa que trae la obra."}

var motor: MotorTurno
var ln := {}
var avisar := Callable()
var al_cambiar := Callable()
var _calle := false  # paradas en la vereda (tranvía y buses)
var _i := 0
var _prueba := {}  # parte -> opción que se está probando en esta estación
var _escena: EscenaEstacion
var _recorrido: Control
var _titulo: Label
var _sub: Label
var _secciones: VBoxContainer


static func crear(p_motor: MotorTurno, p_ln: Dictionary, p_avisar: Callable, p_al_cambiar: Callable = Callable()) -> Control:
	var p := PanelEstaciones.new()
	p.name = "PanelEstaciones"
	p.motor = p_motor
	p.ln = p_ln
	p.avisar = p_avisar
	p.al_cambiar = p_al_cambiar
	p.color = Tema.FONDO_CLARO
	p.set_anchors_preset(Control.PRESET_FULL_RECT)
	p.mouse_filter = Control.MOUSE_FILTER_STOP
	p._armar()
	return Tapa.cubrir(p)


static func resumen(m: MotorTurno, p_ln: Dictionary) -> String:
	## «3 de 5 estaciones con identidad»; "" si ninguna.
	var n := m.mod.estaciones.de_linea(String(p_ln["id"])).filter(func(e: Dictionary) -> bool: return String(e["mural"]) + String(e["comercio"]) + String(e["acceso"]) != "").size()
	return "" if n == 0 else Idioma.t("%d de %d estaciones con identidad") % [n, (p_ln["estaciones"] as Array).size()]


func _armar() -> void:
	var col := VBoxContainer.new()
	col.set_anchors_preset(Control.PRESET_FULL_RECT)
	col.offset_left = 16.0
	col.offset_right = -16.0
	col.offset_top = Tema.margen_superior() + 8.0
	col.offset_bottom = -12.0 - Tema.margen_inferior()
	col.add_theme_constant_override("separation", 10)
	add_child(col)
	var cab := HBoxContainer.new()
	var tit := VBoxContainer.new()
	tit.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tit.add_theme_constant_override("separation", -2)
	tit.add_child(Tema.etiqueta_corta(Idioma.t("LÍNEA %s · ESTACIONES") % ln["id"], 10, Tema.GRIS_CLARO, false, 700))
	tit.add_child(Tema.etiqueta(RedCrecimiento.nombre(ln), 20, Tema.TINTA, true))
	cab.add_child(tit)
	var volver := PantallaRed.boton_borde("Volver")
	volver.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	volver.pressed.connect(queue_free)
	cab.add_child(volver)
	col.add_child(cab)
	var cuerpo: BoxContainer = HBoxContainer.new() if Disposicion.activa() else VBoxContainer.new()
	cuerpo.size_flags_vertical = Control.SIZE_EXPAND_FILL
	cuerpo.add_theme_constant_override("separation", 16 if Disposicion.activa() else 10)
	col.add_child(cuerpo)
	var vista := FilasUI.col(8)
	vista.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	vista.size_flags_stretch_ratio = 1.2
	_recorrido = Control.new()
	_recorrido.name = "Recorrido"
	_recorrido.custom_minimum_size = Vector2(0, 48)
	_recorrido.draw.connect(_dibujar_recorrido)
	for i in range(_n()):
		var b := Button.new()
		b.name = "Estacion%d" % i
		b.flat = true
		b.tooltip_text = String((ln["nombres_estaciones"] as Array)[i])
		b.accessibility_name = b.tooltip_text
		b.add_theme_stylebox_override("focus", Tema.foco())
		b.anchor_left = float(i) / float(_n())
		b.anchor_right = float(i + 1) / float(_n())
		b.anchor_bottom = 1.0
		b.pressed.connect(_ir.bind(i))
		_recorrido.add_child(b)
	vista.add_child(_recorrido)
	_titulo = Tema.etiqueta("", 16, Tema.TINTA, true)
	_sub = Tema.etiqueta("", 11, Tema.GRIS_CLARO)
	var nombre := FilasUI.col(-1)
	nombre.add_child(_titulo)
	nombre.add_child(_sub)
	vista.add_child(nombre)
	var vehiculo := String(motor.mod.metro.de_linea(String(ln["id"])).get("vehiculo", "tren"))
	_calle = vehiculo != "tren"
	_escena = EscenaEstacion.crear({}, vehiculo, RedVista.color_de(ln))
	if Disposicion.activa():
		_escena.custom_minimum_size.y = 260.0
	elif Disposicion.lienzo().y < 700.0:
		_escena.custom_minimum_size.y = 128.0
	vista.add_child(_escena)
	cuerpo.add_child(vista)
	_secciones = FilasUI.col(12)
	_secciones.name = "Secciones"
	_secciones.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var aire := MarginContainer.new()
	aire.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	aire.add_theme_constant_override("margin_right", 12)
	aire.add_child(_secciones)
	var sc := FilasUI.scroll(aire)
	sc.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sc.size_flags_vertical = Control.SIZE_EXPAND_FILL
	cuerpo.add_child(sc)
	_ir(0)


func _dice(parte: String, id: String, que: String) -> String:
	## Nombre o detalle de una opción, con el de la calle si es una parada.
	var op := motor.mod.estaciones.opcion(parte, id)
	return Idioma.t(String(op.get(que + "_calle", op[que]) if _calle else op[que]))


func _n() -> int:
	return (ln["estaciones"] as Array).size()


func _ir(i: int) -> void:
	_i = i
	_prueba = {}
	_refrescar(true)


func _refrescar(entra: bool = false) -> void:
	var e := motor.mod.estaciones.de_estacion(String(ln["id"]), _i)
	_titulo.text = String(e["nombre"])
	_sub.text = (Idioma.t("Ya funciona.") if bool(e["abierta"]) else Idioma.t("En obras: lo que elijas estará listo el día que abra.")) \
			+ (" " + Idioma.t(String(e["marca_texto"])) + "." if String(e["marca_texto"]) != "" else "")
	e["mural"] = String(_prueba.get("m", e["mural"]))
	e["comercio"] = String(_prueba.get("c", e["comercio"]))
	e["acceso"] = String(_prueba.get("a", e["acceso"]))
	if entra:
		_escena.poner(e)
	else:
		_escena.estacion = e
		_escena.queue_redraw()
	_recorrido.queue_redraw()
	for h in _secciones.get_children():
		_secciones.remove_child(h)
		h.queue_free()
	if motor.estado.etapa != "gobierno":
		_secciones.add_child(Tema.etiqueta("Ya no gobiernas: tus estaciones quedan como las dejaste.", 12, Tema.GRIS_CLARO))
		return
	for parte: String in PARTES:
		_seccion(parte)
	_secciones.add_child(Tema.etiqueta("Probar es gratis. Cada estación trae una rampa o un ascensor desde la obra; los precios y efectos son ilustrativos.", 10, Tema.GRIS_CLARO))


func _seccion(parte: String) -> void:
	var cfg: Dictionary = motor.mod.estaciones.cfg()["partes"][parte]
	var puesto := String(motor.mod.estaciones.elegido(String(ln["id"]), _i).get(parte, ""))
	var mira := String(_prueba.get(parte, puesto))
	var p := PanelContainer.new()
	p.name = "Parte_" + parte
	p.add_theme_stylebox_override("panel", Tema.caja(Color.WHITE, 16, Tema.BORDE_CLARO, 1))
	var v := FilasUI.col(8)
	v.add_child(Tema.etiqueta(Idioma.t(String(cfg["nombre"])), 14, Tema.TINTA, true))
	var fila := HFlowContainer.new()
	fila.add_theme_constant_override("h_separation", 6)
	fila.add_theme_constant_override("v_separation", 8)
	for id: String in cfg["opciones"]:
		fila.add_child(_opcion(parte, id, mira == id, puesto == id))
	v.add_child(fila)
	if mira == "":
		v.add_child(Tema.etiqueta(String(VACIO["a_calle" if parte == "a" and _calle else parte]), 11, Tema.GRIS_CLARO))
	else:
		v.add_child(Tema.etiqueta(_dice(parte, mira, "detalle"), 12, Tema.TINTA))
		if mira == puesto:
			v.add_child(Tema.etiqueta("Ya está en esta estación.", 11, Tema.GRIS_CLARO, false, 600))
		else:
			_poner(v, parte, mira)
		if not motor.mod.estaciones.faltan(String(ln["id"]), parte).is_empty():
			_poner(v, parte, mira, true)
	p.add_child(v)
	_secciones.add_child(p)


func _opcion(parte: String, id: String, activa: bool, puesta: bool) -> Button:
	## Una opción para probar: el mural en chico o el nombre; borde dorado la que se mira.
	var b := Button.new()
	b.name = "Op_%s_%s" % [parte, id]
	var nombre := _dice(parte, id, "nombre")
	b.accessibility_name = nombre
	b.custom_minimum_size = Vector2(90, 70) if parte == "m" else Vector2(0, 44)
	var borde := Tema.ORO if activa else Tema.BORDE_CLARO
	for est in ["normal", "hover", "pressed"]:
		b.add_theme_stylebox_override(est, Tema.caja(Tema.CREMA if activa else Color.WHITE, 10, borde, 3 if activa else 1))
	b.add_theme_stylebox_override("focus", Tema.foco())
	if parte == "m":
		b.draw.connect(func() -> void:
			EscenaEstacion.mural(b, Rect2(7, 7, b.size.x - 14.0, 37), id)
			b.draw_string(Tema.fuente_texto(600), Vector2(4, 60), nombre, HORIZONTAL_ALIGNMENT_CENTER, b.size.x - 8.0, 11, Tema.TINTA))
	else:
		b.text = nombre
		b.add_theme_font_override("font", Tema.fuente_texto(600))
		b.add_theme_font_size_override("font_size", 13)
		for est in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
			b.add_theme_color_override(est, Tema.TINTA)
	if puesta:
		b.tooltip_text = Idioma.t("Ya está en esta estación.")
	b.pressed.connect(func() -> void:
		_prueba[parte] = id
		_refrescar())
	return b


func _poner(v: VBoxContainer, parte: String, id: String, todas: bool = false) -> void:
	## Botón que lo pone de verdad, con lo que cuesta y lo que mueve.
	var lin := String(ln["id"])
	var donde := lin if todas else "%s:%d" % [lin, _i]
	var p := motor.mod.estaciones.prever(donde, "%s:%s" % [parte, id])
	var n := (p["estaciones"] as Array).size()
	if n == 0 or (todas and n == 1 and int(p["estaciones"][0]) == _i):
		return
	var costo := Tema.dec(-float(p["caja"]), 2)
	var b := Tema.boton(((Idioma.t("En las %d que faltan · %s de caja") % [n, costo]) if n > 1 else Idioma.t("En la que falta · %s de caja") % costo) if todas else (Idioma.t("Ponerlo aquí · %s de caja") % costo), Tema.OCEANO if todas else Tema.ORO, Tema.TEXTO if todas else Tema.TINTA, 13, 44)
	b.name = "Poner_%s_%s" % [parte, "todas" if todas else "aqui"]
	b.disabled = not bool(p["puede"])
	b.pressed.connect(func() -> void:
		var r := motor.mod.estaciones.decidir(donde, "%s:%s" % [parte, id])
		if bool(r["ok"]):
			Feedback.sonar("decision")
			_prueba.erase(parte)
			if al_cambiar.is_valid():
				al_cambiar.call()
		avisar.call(_hecho(parte, id, n) if bool(r["ok"]) else Razones.texto(r))
		_refrescar())
	v.add_child(b)
	var nota: Array[String] = []
	if not bool(p["puede"]):
		nota.append(Razones.texto({"razon": p["razon"]}))
	var barrio := ImprevistosObra.region_barrio(motor, String(ln["prop"]))
	if float(p["ap"]) >= 0.005:
		nota.append((Idioma.t("Aprobación (%s):") % Idioma.t(NombreRegion.largo(Bancadas.nombre_region(motor, barrio)))) + " " + _cuando(p, n))
	if todas and int(p["abiertas"]) > 0 and int(p["abiertas"]) < n:
		nota.append(Idioma.t("%d ya funcionan y cuestan más.") % int(p["abiertas"]) if int(p["abiertas"]) > 1 else Idioma.t("Una ya funciona y cuesta más."))
	if todas:
		if not nota.is_empty():
			v.add_child(Tema.etiqueta(" ".join(nota), 11, Tema.GRIS_CLARO))
		return
	var op := motor.mod.estaciones.opcion(parte, id)
	if float(p["pierde"]) >= 0.005:
		nota.append(Idioma.t("Gusta menos que lo que tenías: %s el día que abra.") % Tema.dec_signo(-float(p["pierde"]), 2))
	elif motor.mod.estaciones.elegido(lin, _i).has(parte) and float(p["ap"]) < 0.005:
		nota.append(Idioma.t("Reemplaza lo que ya está, así que no se celebra de nuevo."))
	if int(p["abiertas"]) > 0:
		nota.append(Idioma.t("Cuesta más porque la estación ya funciona."))
	var suya := RedMetro.region(motor, String(ln["prop"]))
	var donde_suya := "" if suya == barrio else " (%s)" % Idioma.t(NombreRegion.largo(Bancadas.nombre_region(motor, suya)))
	var menos := motor.mod.estaciones.pierde_al_anio(lin, _i, parte, id)
	var va: Array[String] = []
	if float(menos["ap"]) >= 0.01:
		va.append(Idioma.t("%s de aprobación") % Tema.dec(float(menos["ap"]), 2) + donde_suya)
	if float(menos["caja"]) >= 0.01:
		va.append(Idioma.t("%s de caja") % Tema.dec(float(menos["caja"]), 2))
	if float(menos["atrae"]) >= 0.0005:
		va.append(Idioma.t("un %s %% de sus viajes") % Tema.dec(float(menos["atrae"]) * 100.0, 1))
	if not va.is_empty():
		var completa := motor.mod.metro.funciona(lin) and motor.mod.metro.estaciones_abiertas(lin) >= _n()
		nota.append((Idioma.t("Con el cambio, la línea pierde al año cerca de: %s.") if completa else Idioma.t("Con el cambio, cuando la línea esté completa perderá al año cerca de: %s.")) % ", ".join(va))
	var anio := motor.mod.estaciones.al_anio(lin, parte, id)
	var deja: Array[String] = []
	if float(anio["ap"]) >= 0.05:
		deja.append(Idioma.t("%s de aprobación al año") % Tema.dec_signo(float(anio["ap"]), 1) + donde_suya)
	if float(op.get("ingreso", 0.0)) > 0.0:
		deja.append(Idioma.t("%s de caja al año") % (Tema.dec(float(anio["caja"]), 1) if float(anio["caja"]) >= 0.05 else Idioma.t("menos de 0,1")))
	if float(op.get("atrae", 0.0)) > 0.0:
		deja.append(Idioma.t("%s más de viajes") % Tema.pct_frac(float(op["atrae"])))
	if not deja.is_empty():
		nota.append(Idioma.t("Si toda la línea lo tiene y ya funciona: cerca de %s.") % ", ".join(deja))
	v.add_child(Tema.etiqueta(" ".join(nota), 11, Tema.GRIS_CLARO))


static func _cuando(p: Dictionary, n: int) -> String:
	## Cuándo llega la aprobación: hoy, el día que abra, o una parte ahora y el resto después.
	var total := Tema.dec_signo(float(p["ap"]), 2)
	if int(p["abiertas"]) == n:
		return Idioma.t("%s ahora.") % total
	if int(p["abiertas"]) > 0 and float(p["ahora"]) >= 0.005:
		return Idioma.t("%s ahora y %s a medida que abran las demás.") % [Tema.dec_signo(float(p["ahora"]), 2), Tema.dec_signo(float(p["ap"]) - float(p["ahora"]), 2)]
	return (Idioma.t("%s en total, a medida que abran.") if n > 1 else Idioma.t("%s el día que abra.")) % total


func _hecho(parte: String, id: String, n: int) -> String:
	var que := _dice(parte, id, "nombre")
	return Idioma.t("%s: listo en %s.") % [que, String((ln["nombres_estaciones"] as Array)[_i])] if n == 1 else Idioma.t("%s: listo en %d estaciones.") % [que, n]


func _dibujar_recorrido() -> void:
	## La línea con sus estaciones: llena la que miras; debajo, un punto por cada cosa elegida (mural, comercio, acceso).
	var c := RedVista.color_de(ln)
	var w := _recorrido.size.x / float(_n())
	var y := 17.0
	_recorrido.draw_line(Vector2(w * 0.5, y), Vector2(_recorrido.size.x - w * 0.5, y), c, 6.0, true)
	var abiertas := motor.mod.metro.estaciones_abiertas(String(ln["id"])) if motor.mod.metro.funciona(String(ln["id"])) else 0
	for i in range(_n()):
		var p := Vector2(w * (float(i) + 0.5), y)
		_recorrido.draw_circle(p, 13.0 if i == _i else 9.0, c)
		_recorrido.draw_circle(p, 9.0 if i == _i else 5.0, Tema.ORO if i == _i else (Color.WHITE if i < abiertas else Tema.FONDO_CLARO))
		var x := motor.mod.estaciones.elegido(String(ln["id"]), i)
		for k in range(3):
			var q := p + Vector2(-9.0 + 9.0 * float(k), 22)
			if x.has(PARTES[k]):
				_recorrido.draw_circle(q, 3.2, Tema.TINTA)
			else:
				_recorrido.draw_arc(q, 2.8, 0.0, TAU, 10, Tema.GRIS_CLARO, 1.0, true)
