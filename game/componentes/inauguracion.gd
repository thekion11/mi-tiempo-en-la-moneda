class_name Inauguracion
extends Control
## Inauguración de obra (ronda 12, dueño 16-dic-2026: «generalmente se ve poco los avances de la infrscatutura»). Tras el telón de la
## semana en que se terminó una obra, la ceremonia: la maqueta terminada gira, una cinta roja la cruza y el jugador la corta (cae en
## dos mitades, suena la fanfarria y cae confeti tricolor); debajo, la región, cuánto duró, los retrasos y lo que deja (aprobación,
## promesa cumplida, línea de Metro operativa). Varias en la misma semana: una tras otra (hasta 3; el resto se nombra en la última).
## Sin animaciones, la cinta se corta sin movimiento ni confeti. Solo presentación: el motor ya terminó la obra y aplicó sus efectos.
## Inauguraciones con detalle (dueño, 23-dic-2026: «debemos ir a romper el liston o ver en una cinematica el proyecto a detalle,
## sobretodo el trasnporte publico»): cada obra muestra la maqueta de su familia (FamiliaObra, MaquetaObra), el botón que le toca
## («Tocar la campana», «Dar el primer viaje»…) y su texto corto. En el transporte público, tras la cinta parte la cinemática
## (CinematicaObra; una sola por semana, la de la obra más larga); en las demás, «Ver a detalle» gira y acerca la maqueta. Tono
## sobrio (sin fanfarria ni confeti) en crisis, dictadura o familia sobria.

const MAX_CEREMONIAS := 3

var motor: MotorTurno
var obra: Dictionary = {}
var indice: int = 0  # 0, 1, 2: cuál de las de la semana
var total: int = 1
var otras: Array[String] = []  # nombres de las que no tienen ceremonia propia (más de 3 en la semana)
var al_seguir: Callable
var cortada: bool = false
var _corte: float = 0.0  # 0 = cinta entera, 1 = mitades caídas
## Sonido de llegada por familia (ítem 50, 29-dic): sin uno propio, teleférico, ascensor, barcaza y ciclovía siguen solo con la fanfarria.
const LLEGADA := {"metro_viaducto": "tren", "metro_subterraneo": "tren", "tranvia": "tren", "tren_rapido": "tren", "tren": "tren",
	"terminal_buses": "bus", "corredor_buses": "bus", "buses_electricos": "bus"}
var con_cinematica: bool = false  # esta es la obra de la semana que lleva cinemática
var fid: String = "generica"
var sobria: bool = false
var _cinta: Control
var _boton: Button
var _maqueta: MaquetaObra
var _seguido := false


static func mostrar(capa: Control, p_motor: MotorTurno, fin: Callable) -> void:
	## Abre las ceremonias de las obras terminadas al cerrar la semana (ObrasVista.inauguradas); sin ninguna, `fin` corre al instante.
	## En pruebas sin pantalla (headless) no se abre: las pruebas usan `crear`.
	var lista := ObrasVista.inauguradas(p_motor)
	if lista.is_empty() or DisplayServer.get_name() == "headless":
		fin.call()
		return
	_siguiente(capa, p_motor, lista, 0, fin)


static func _siguiente(capa: Control, p_motor: MotorTurno, lista: Array[Dictionary], i: int, fin: Callable) -> void:
	var n := mini(lista.size(), MAX_CEREMONIAS)
	var cine := FamiliaObra.elegir_cinematica(lista.slice(0, n), p_motor)  # una sola cinemática por semana
	if i >= n:
		fin.call()
		return
	var resto: Array[String] = []
	if i == n - 1:
		for o in lista.slice(n):
			resto.append(NombreCompuesto.de_obra(o, p_motor.estado.lineas_jugador))
	capa.add_child(crear(p_motor, lista[i], i, n, resto, func() -> void: _siguiente(capa, p_motor, lista, i + 1, fin), i == cine))


static func crear(p_motor: MotorTurno, p_obra: Dictionary, p_indice: int = 0, p_total: int = 1, p_otras: Array[String] = [], p_seguir: Callable = Callable(),
		p_cinematica: bool = false) -> Inauguracion:
	var c := Inauguracion.new()
	c.fid = FamiliaObra.para_mostrar(p_obra, p_motor)
	c.sobria = FamiliaObra.sobria(p_motor, c.fid)
	c.con_cinematica = p_cinematica and FamiliaObra.cinematica(c.fid)
	c.name = "Inauguracion"
	c.motor = p_motor
	c.obra = p_obra
	c.indice = p_indice
	c.total = p_total
	c.otras = p_otras
	c.al_seguir = p_seguir
	c.set_meta("atras", c.seguir)  # botón Atrás de Android: como «Seguir»
	return c


static func detalles(p_motor: MotorTurno, o: Dictionary) -> Array[String]:
	## Lo que deja la obra, en frases cortas: aprobación, promesa de campaña cumplida y línea de Metro que abre.
	var res: Array[String] = []
	var parte := float(o.get("tramo_fraccion", 0.0))  # con primer tramo, cada ceremonia celebra solo lo que llegó ese día
	parte = parte if bool(o.get("primer_tramo", false)) else 1.0 - parte
	var ap := 0.0
	var regional := false
	for ef in o.get("efectos_final", []):
		if String(ef.get("ind", "")) == "aprobacion":
			ap += float(ef["delta"]) * parte
			regional = regional or String(ef.get("alcance", "")) == "regional"
	if not is_zero_approx(ap) and String(o["region"]) == "" and regional:  # 27-dic: sin región, un efecto regional cae en una región que elige la simulación al inaugurar, no en todo el país
		res.append(Idioma.t("Aprobación %s") % Tema.dec_signo(ap))
	elif not is_zero_approx(ap):
		res.append(Idioma.t("Aprobación %s en %s") % [Tema.dec_signo(ap), NombreRegion.de_id(p_motor.regiones.catalogo, String(o["region"]), true)])
	var cid := String(o.get("carta_id", ""))
	for pr in p_motor.estado.promesas_campana:
		if cid != "" and String(pr.get("carta_id", "")) == cid:
			res.append(Idioma.t("Cumple tu promesa de campaña"))
	for ln in p_motor.estado.lineas_jugador:
		if String(o.get("linea", "")) != "" and String(ln["id"]) == String(o["linea"]):
			res.append(Idioma.t("La ampliación de %s ya lleva pasajeros" if o.has("ampliacion") else "La línea %s ya lleva pasajeros") % String(ln["id"]))
	return res


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	var fondo := ColorRect.new()
	fondo.color = Tema.OCEANO
	fondo.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	fondo.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(fondo)
	var col := VBoxContainer.new()
	col.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	col.offset_left = Disposicion.lado(20.0, 900.0)
	col.offset_right = -Disposicion.lado(20.0, 900.0)
	col.offset_top = Tema.margen_superior() + 12.0
	col.offset_bottom = -24.0
	col.add_theme_constant_override("separation", 10)
	col.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(col)
	var cab := (Idioma.t("INAUGURACIÓN · %s") % Hitos.fecha_corta(Hitos.inicio_semana(motor))).to_upper() if Hitos.inicio_semana(motor) != "" else Idioma.t("INAUGURACIÓN")
	if total > 1:
		cab += "  ·  %d / %d" % [indice + 1, total]
	col.add_child(Tema.etiqueta(cab, 11, Tema.ORO, true))
	var bautizo := TextosCiudadanos.nombre_de_obra(motor, obra)  # el nombre que tú o los vecinos le pusieron al lugar
	var tit := Tema.etiqueta("«%s»" % bautizo if bautizo != "" else NombreCompuesto.de_obra(obra, motor.estado.lineas_jugador), 24, Tema.TEXTO, true)
	tit.name = "TituloInauguracion"
	col.add_child(tit)
	if bautizo != "":
		col.add_child(Tema.etiqueta(NombreCompuesto.de_obra(obra, motor.estado.lineas_jugador), 14, Tema.CREMA))
	var semanas := ObrasVista.semanas_de_obra(motor, obra)
	var ret := int(obra.get("retrasos", 0))
	var sin_region := String(obra.get("region", "")) == ""  # repaso 29-dic: sin región no se nombra un lugar (un efecto regional cae en una sola región)
	var donde := NombreRegion.de_id(motor.regiones.catalogo, String(obra.get("region", "")), false)
	var dur := Idioma.t("%s de obra") % Tema.cuantos(semanas, "semana", "semanas")
	var sub := ""
	if bool(obra.get("sin_duracion", false)):
		sub = "" if sin_region else donde
	else:
		sub = dur.left(1).to_upper() + dur.substr(1) if sin_region else Idioma.t("%s · %s de obra") % [donde, Tema.cuantos(semanas, "semana", "semanas")]
	if ret > 0:
		sub += Idioma.t(" (%s)") % Tema.cuantos(ret, "semana de retraso", "semanas de retraso")
	if sub != "":
		col.add_child(Tema.etiqueta(sub, 13, Tema.TEXTO_SUAVE))
	var corto := Tema.etiqueta(FamiliaObra.corto(fid, FamiliaObra.valores(obra, motor)), 14, Tema.CREMA)
	corto.name = "TextoCorto"
	corto.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	col.add_child(corto)
	var tarjeta := PanelContainer.new()
	tarjeta.add_theme_stylebox_override("panel", Tema.caja(Color("#D6E6EF"), 18, Tema.ORO, 2))
	tarjeta.custom_minimum_size = Vector2(0, 300 if Disposicion.activa() else 260)
	tarjeta.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_maqueta = MaquetaObra.crear(fid, UrbanoBase.COLOR_PROPIA)
	if _maqueta != null:
		_maqueta.girar_solo = true
		tarjeta.add_child(_maqueta)
	else:  # genérica: la maqueta de obra que el juego ya tenía
		var iso := Obra3D.new()
		iso.fase = 5.0
		tarjeta.add_child(iso)
	_cinta = Control.new()
	_cinta.name = "Cinta"
	_cinta.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_cinta.draw.connect(_dibujar_cinta)
	tarjeta.add_child(_cinta)
	col.add_child(tarjeta)
	for d in detalles(motor, obra):
		var h := HBoxContainer.new()
		h.add_theme_constant_override("separation", 8)
		h.add_child(Icono.crear("star", Tema.ORO, 16.0, true))
		h.add_child(Tema.etiqueta_corta(d, 13, Tema.TEXTO, false, 600))
		col.add_child(h)
	if not otras.is_empty():
		col.add_child(Tema.etiqueta(Idioma.t("Esta semana también se inauguró: %s.") % ", ".join(otras), 12, Tema.TEXTO_SUAVE))
	col.add_child(FilasUI.nota("Ceremonia ilustrativa"))
	if _maqueta != null and not FamiliaObra.cinematica(fid):
		var ver := Tema.boton_secundario(Idioma.t("Ver a detalle"), Tema.CREMA, 44.0)
		ver.name = "VerDetalle"
		ver.pressed.connect(func() -> void:
			if is_instance_valid(_maqueta):
				_maqueta.detalle())
		col.add_child(ver)
	_boton = Barras.boton_jugar()
	_boton.name = "BotonCinta"
	_boton.text = FamiliaObra.boton(fid)
	_boton.pressed.connect(_pulsar)
	col.add_child(_boton)
	TapaOpaca.cubrir(self)  # fondo opaco: entera, la semana de abajo no se dibuja (arreglo 3 del plan de rendimiento)
	if Movimiento.activo():
		modulate.a = 0.0
		create_tween().tween_property(self, "modulate:a", 1.0, 0.3)
		Movimiento.escalonar(col, 0.1, 0.06)


func _pulsar() -> void:
	if cortada:
		seguir()
	else:
		cortar()


func cortar() -> void:
	## La cinta se corta: mitades que caen, fanfarria y confeti; el botón pasa a «Seguir».
	if cortada:
		return
	cortada = true
	Feedback.sonar("pagina" if sobria else ("campanilla" if fid == "escuela" else "fanfarria"))  # la escuela toca su campana
	Feedback.vibrar(40)
	_boton.text = Idioma.t("Siguiente inauguración") if indice < total - 1 else Idioma.t("Seguir")
	if not Movimiento.activo():
		if not sobria and LLEGADA.has(fid):
			Feedback.sonar(String(LLEGADA[fid]))
		_corte = 1.0
		_cinta.queue_redraw()
		return
	var tw := create_tween()
	tw.tween_method(func(t: float) -> void:
		_corte = t
		_cinta.queue_redraw(), 0.0, 1.0, 0.9).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	if not sobria and LLEGADA.has(fid):  # el tren o el bus llega cuando cae la cinta
		tw.tween_callback(Feedback.sonar.bind(String(LLEGADA[fid])))
	if con_cinematica:  # la cinemática se lleva la maqueta (un solo SubViewport vivo) y al terminar sigue la semana
		tw.tween_callback(func() -> void:
			var m := _maqueta
			_maqueta = null
			CinematicaObra.mostrar(get_parent() if get_parent() != null else self, motor, obra, seguir, m))
	if sobria:
		return
	var conf := Particulas.new()
	conf.modo = "confeti"
	conf.estilo = "tricolor"
	conf.cantidad = 60
	add_child(conf)


func seguir() -> void:
	if _seguido:  # el toque, el botón Atrás y el fin de la cinemática pueden llegar juntos: una sola vez
		return
	_seguido = true
	queue_free()
	if al_seguir.is_valid():
		al_seguir.call()


func _dibujar_cinta() -> void:
	## Cinta roja con moño dorado al centro de la maqueta; al cortarla, cada mitad gira hacia abajo desde su borde y se desvanece.
	var w := _cinta.size.x
	var y := _cinta.size.y * 0.62
	var a := 1.0 - _corte
	if a <= 0.01:
		return
	var caida := _corte * 90.0
	var giro := _corte * 0.9
	for lado in [-1.0, 1.0]:
		var base := Vector2(0.0 if lado < 0.0 else w, y)
		var punta := Vector2(w * 0.5 - lado * 2.0, y)
		var dir := (punta - base).rotated(lado * giro)
		var fin := base + dir + Vector2(0.0, caida)
		_cinta.draw_line(base, fin, Color(Tema.ROJO, a), 9.0, true)
		_cinta.draw_line(base + Vector2(0.0, -3.0), fin + Vector2(0.0, -3.0), Color(Tema.CREMA, 0.35 * a), 1.5, true)
	if _corte < 0.05:
		var c := Vector2(w * 0.5, y)
		_cinta.draw_colored_polygon(PackedVector2Array([c, c + Vector2(-22, -14), c + Vector2(-22, 14)]), Tema.ROJO)
		_cinta.draw_colored_polygon(PackedVector2Array([c, c + Vector2(22, -14), c + Vector2(22, 14)]), Tema.ROJO)
		_cinta.draw_circle(c, 8.0, Tema.ORO)
