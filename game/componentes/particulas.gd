class_name Particulas
extends Control
## Partículas de ambiente (dirección visual v4): «motas» doradas y crema que suben lento en el fondo del menú,
## y «confeti» oro, rojo y crema al ganar la elección. Solo presentación: su azar no toca la semilla de la partida.
## §DT-7 (8-dic-2026, dueño: «ambos pero difrentes estilos»): el confeti tiene estilos. «eleccion» (papelitos que caen), «metas»
## (chispas doradas que saltan desde abajo, al cumplir una meta de «Buscar metas») y «legado» (serpentinas largas que bajan lento,
## al cumplir una meta de legado de la campaña). «ceniza»: motas grises escasas y lentas en un final malo (ActosFin).
## Con Ajustes › Animaciones apagado o en modo headless no se dibuja ni procesa nada.

const SUELTO := "confeti_suelto"  # grupo de lo que se lanza sobre toda la pantalla con `lanzar`

var modo: String = "motas"  # "motas" | "confeti"
var cantidad: int = 22
var duracion: float = 3.2  # confeti: segundos emitiendo; luego se apaga solo
var estilo: String = "eleccion"  # confeti: "eleccion" | "metas" | "legado" | "tricolor" | "ceniza"
## «tricolor» (ítem 55, ganar la elección): azul, blanco y rojo de la bandera con los tonos de la paleta congelada (PANEL, CREMA,
## ROJO, como la banda de CambioMando); el azul lleva filo crema para verse sobre el océano y una de cada ocho piezas es la estrella.

var _p: Array[Dictionary] = []
var _rng := RandomNumberGenerator.new()
var _t: float = 0.0


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	if not Movimiento.intenso():
		visible = false
		set_process(false)
		return
	_rng.randomize()
	for i in range(cantidad):
		_p.append(_nueva(true))


func _nueva(inicial: bool) -> Dictionary:
	var w := maxf(size.x, Tema.ANCHO)
	var h := maxf(size.y, Tema.ALTO)
	if modo == "confeti" and estilo == "metas":  # chispas: saltan desde el borde inferior y caen por gravedad
		return {"pos": Vector2(w * 0.5 + _rng.randf_range(-w * 0.25, w * 0.25), h + 8.0), "vel": Vector2(_rng.randf_range(-120.0, 120.0), -_rng.randf_range(420.0, 620.0)),
			"giro": 0.0, "ang": 0.0, "tam": Vector2.ONE * _rng.randf_range(2.5, 4.5), "color": Tema.ORO if _rng.randf() < 0.7 else Tema.CREMA, "grav": 520.0}
	if modo == "confeti" and estilo == "legado":  # serpentinas: tiras largas que bajan lento y se mecen
		return {"pos": Vector2(_rng.randf_range(0.0, w), _rng.randf_range(-h * 0.4, -20.0) if inicial else -40.0), "vel": Vector2(_rng.randf_range(-12.0, 12.0), _rng.randf_range(70.0, 120.0)),
			"giro": _rng.randf_range(-1.5, 1.5), "ang": _rng.randf_range(-0.4, 0.4), "tam": Vector2(3.0, _rng.randf_range(22.0, 34.0)), "color": [Tema.ORO, Tema.CREMA][_rng.randi_range(0, 1)]}
	if modo == "confeti" and estilo == "ceniza":  # repartida por la pantalla desde el comienzo: cae muy lento
		return {"pos": Vector2(_rng.randf_range(0.0, w), _rng.randf_range(-20.0, h * 0.7) if inicial else -8.0), "vel": Vector2(_rng.randf_range(-8.0, 8.0), _rng.randf_range(26.0, 48.0)),
			"giro": _rng.randf_range(-1.2, 1.2), "ang": _rng.randf_range(0.0, TAU), "tam": Vector2.ONE * _rng.randf_range(2.5, 4.5), "color": Tema.TEXTO_SUAVE}
	if modo == "confeti":
		var col: Color = ([Tema.PANEL, Tema.CREMA, Tema.ROJO] if estilo == "tricolor" else [Tema.ORO, Tema.ROJO, Tema.CREMA])[_rng.randi_range(0, 2)]
		return {"pos": Vector2(_rng.randf_range(0.0, w), _rng.randf_range(-h * 0.3, -10.0) if inicial else -14.0),
			"vel": Vector2(_rng.randf_range(-30.0, 30.0), _rng.randf_range(160.0, 260.0)), "giro": _rng.randf_range(-6.0, 6.0),
			"ang": _rng.randf_range(0.0, TAU), "tam": Vector2(_rng.randf_range(5.0, 8.0), _rng.randf_range(9.0, 13.0)), "color": col, "estrella": estilo == "tricolor" and _rng.randi_range(0, 7) == 0}
	var c: Color = Tema.ORO if _rng.randf() < 0.6 else Tema.CREMA
	return {"pos": Vector2(_rng.randf_range(0.0, w), _rng.randf_range(h * 0.35, h) if inicial else h + 6.0),
		"vel": Vector2(_rng.randf_range(-6.0, 6.0), -_rng.randf_range(14.0, 34.0)), "fase": _rng.randf_range(0.0, TAU),
		"tam": _rng.randf_range(1.2, 2.6), "color": c}


func _process(delta: float) -> void:
	if modo == "motas" and not is_visible_in_tree():  # ambiente sin fin: escondido no gasta (el confeti sí corre, para terminar)
		return
	_t += delta
	var h := maxf(size.y, Tema.ALTO)
	var vivas: Array[Dictionary] = []
	for p in _p:
		p["pos"] += p["vel"] * delta
		if modo == "confeti":
			p["ang"] = float(p["ang"]) + float(p["giro"]) * delta
			p["vel"].x += sin(_t * 3.0 + float(p["ang"])) * 20.0 * delta
			p["vel"].y += float(p.get("grav", 0.0)) * delta
			if p["pos"].y < h + 20.0:
				vivas.append(p)
			elif _t < duracion:
				vivas.append(_nueva(false))
		else:
			p["fase"] = float(p["fase"]) + delta
			vivas.append(p if p["pos"].y > h * 0.2 else _nueva(false))
	_p = vivas
	if _p.is_empty() or (estilo == "ceniza" and _t > duracion + 2.0):  # la ceniza se desvanece: no espera a llegar abajo
		queue_free()
		return
	if (modo == "confeti" and estilo != "ceniza") or Movimiento.toca_redibujar(self, delta):  # el confeti cae rápido: cada cuadro; las motas, a 30 Hz
		queue_redraw()


func _draw() -> void:
	var h := maxf(size.y, Tema.ALTO)
	for p in _p:
		if modo == "confeti":
			draw_set_transform(p["pos"], float(p["ang"]), Vector2.ONE)
			var t: Vector2 = p["tam"]
			if estilo == "metas":
				draw_circle(Vector2.ZERO, t.x * 2.0, Color(p["color"], 0.25))
				draw_circle(Vector2.ZERO, t.x, p["color"])
			elif estilo == "ceniza":
				draw_rect(Rect2(-t * 0.5, t), Color(p["color"], 0.5 * clampf(_t, 0.0, 1.0) * clampf((duracion + 2.0 - _t) / 2.0, 0.0, 1.0)))
			elif estilo == "tricolor":
				_pieza_tricolor(t, p["color"], bool(p["estrella"]))
			else:
				draw_rect(Rect2(-t * 0.5, t), p["color"])
		else:
			var y: float = p["pos"].y
			var vida := clampf((y - h * 0.2) / (h * 0.25), 0.0, 1.0) * clampf((h - y) / 60.0, 0.0, 1.0)
			var a := vida * (0.45 + 0.35 * sin(float(p["fase"]) * 2.2))
			var col: Color = p["color"]
			draw_circle(p["pos"], float(p["tam"]) * 2.2, Color(col, a * 0.18))
			draw_circle(p["pos"], float(p["tam"]), Color(col, a))
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


func _pieza_tricolor(t: Vector2, col: Color, estrella: bool) -> void:
	## Papelito de la bandera (ítem 55). La estrella es la de cinco puntas de la bandera, en crema.
	if estrella:
		var pts := PackedVector2Array()
		for k in range(10):
			var ang := -PI * 0.5 + PI * float(k) / 5.0
			pts.append(Vector2(cos(ang), sin(ang)) * (t.y * 0.6 if k % 2 == 0 else t.y * 0.24))
		draw_colored_polygon(pts, Tema.CREMA)
		return
	var r := Rect2(-t * 0.5, t)
	draw_rect(r, col)
	if col == Tema.PANEL:
		draw_rect(r, Color(Tema.CREMA, 0.7), false, 1.0)


static func lanzar(arbol: SceneTree, p_estilo: String, p_cantidad: int, p_duracion: float) -> void:
	## Confeti de un estilo sobre toda la pantalla (se apaga solo y respeta «Reducir movimiento»).
	if arbol == null or not Movimiento.intenso():  # sin animar, la capa nunca se liberaría de la raíz
		return
	var conf := Particulas.new()
	conf.modo = "confeti"
	conf.estilo = p_estilo
	conf.cantidad = p_cantidad
	conf.duracion = p_duracion
	conf.add_to_group(SUELTO)
	arbol.root.add_child(conf)


static func apagar(arbol: SceneTree) -> void:
	## El confeti suelto que siga cayendo se desvanece: el jugador ya pasó a otra cosa.
	for c in arbol.get_nodes_in_group(SUELTO):
		c.remove_from_group(SUELTO)
		var tw := (c as Node).create_tween()
		tw.tween_property(c, "modulate:a", 0.0, 0.35)
		tw.tween_callback((c as Node).queue_free)


static func revisar_legado(arbol: SceneTree, estado: EstadoSimulacion) -> bool:
	## Tras cada acción del día: si subieron las metas de legado cumplidas, serpentinas («legado»). Lleva la cuenta en un metadato del
	## estado (no entra en la huella). La primera vez solo anota. Devuelve true si celebró.
	var n := 0
	for pr in estado.promesas_campana:
		n += 1 if bool(pr["cumplida"]) else 0
	var antes := int(estado.get_meta("_legado_cumplidas", -1))
	estado.set_meta("_legado_cumplidas", n)
	if antes < 0 or n <= antes or estado.etapa != "gobierno":
		return false
	lanzar(arbol, "legado", 26, 1.8)
	return true
