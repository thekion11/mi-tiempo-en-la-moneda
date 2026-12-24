class_name CarreraLinea
extends Control
## Línea de tu vida, de los 18 años en adelante: el camino recorrido en oro, los hitos con su ícono y las edades redondas. El eje se estira por
## tramos (40, 60 y 80 años) para que los primeros años no queden apretados. Al pasar un semestre avanza desde donde estaba. Solo presentación.

## Tipo de hecho -> [ícono, peso]: si dos hitos se enciman queda el de más peso (a igual peso, el más nuevo).
const HITOS := {"matricula": ["estudios", 0], "trabajo": ["trabajo", 0], "afiliacion": ["partido", 1], "pierde": ["no", 1], "titulo": ["estudios", 2],
	"interna_gana": ["partido", 2], "ley_propia": ["ley", 2], "ley_ministerio": ["ley", 2], "obra": ["obra", 2], "partido_inscrito": ["partido", 3],
	"concurso_gana": ["gestion", 3], "nombramiento": ["gobierno", 3], "gana": ["candidaturas", 4], "presidencia": ["reputacion", 5], "retiro": ["retiro", 5]}
const TRAMOS := [40, 60, 80]
const RADIO := 9.0

var edad := 18.0
var tope := 40
var hitos: Array = []  # [{edad, icono, peso, nuevo}]
var _vista := 18.0  # hasta dónde llega el oro ahora mismo


func _init() -> void:
	custom_minimum_size = Vector2(0, 48)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	resized.connect(queue_redraw)


static func es_hito(h: Dictionary) -> bool:
	return HITOS.has(String(h["k"])) and int(HITOS[String(h["k"])][1]) >= 2 and not (String(h["k"]) == "afiliacion" and String(h["a"]) == "")


func poner(v: CarreraVida) -> void:
	var por_anio := float(v.cat["semestres_por_anio"])
	edad = 18.0 + float(v.st["t"]) / por_anio
	for t in TRAMOS:
		tope = int(t)
		if edad <= float(t):
			break
	hitos = []
	var leido: PackedStringArray = []
	for h in v.st["historia"]:
		var k := String(h["k"])
		if not HITOS.has(k) or (k == "afiliacion" and String(h["a"]) == ""):
			continue
		hitos.append({"edad": 18.0 + float(h["t"]) / por_anio, "icono": String(HITOS[k][0]), "peso": int(HITOS[k][1]), "malo": k == "pierde"})
		if int(HITOS[k][1]) >= 2:
			leido.append(CarreraTextos.tr_f("%d años", [floori(18.0 + float(h["t"]) / por_anio)]))
	accessibility_name = CarreraTextos.tr_f("Tu vida: %d años, %d hitos.", [v.edad(), leido.size()])
	accessibility_description = ", ".join(leido)
	var previo := CifraViva.recordar(v, "linea_vida", edad)
	_vista = edad
	if Movimiento.activo() and previo < edad and previo >= 18.0:
		_vista = previo
		CarreraAnimar.al_ver(self, func() -> void:
			create_tween().tween_method(func(x: float) -> void:
				_vista = x
				queue_redraw(), previo, edad, 0.6).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT))


func x_de(e: float) -> float:
	return lerpf(RADIO + 3.0, size.x - RADIO - 5.0, clampf((e - 18.0) / float(tope - 18), 0.0, 1.0))


func visibles() -> Array:
	## Hitos que caben sin encimarse, del más importante al menos importante.
	var orden := range(hitos.size())
	orden.sort_custom(func(a: int, b: int) -> bool: return hitos[a]["peso"] > hitos[b]["peso"] or (hitos[a]["peso"] == hitos[b]["peso"] and a > b))
	var out: Array = []
	for i in orden:
		var x := x_de(float(hitos[i]["edad"]))
		if out.all(func(o: Dictionary) -> bool: return absf(x_de(float(o["edad"])) - x) >= RADIO * 2.0 + 2.0):
			out.append(hitos[i])
	return out


func _draw() -> void:
	var y := 15.0
	var a := x_de(18.0)
	var z := x_de(float(tope))
	var ahora := x_de(_vista)
	draw_line(Vector2(a, y), Vector2(z, y), Color(Tema.TEXTO_SUAVE, 0.3), 3.0, true)
	draw_line(Vector2(a, y), Vector2(ahora, y), Tema.ORO, 3.0, true)
	var f := Tema.fuente_texto(600)
	var tam := Tema.tam_corta(11)
	for e in [18] + range(20 if tope == 40 else 30, tope + 1, 5 if tope == 40 else 10):
		if tope == 40 and e == 20:
			continue
		var x := x_de(float(e))
		var pasada := float(e) <= _vista
		draw_circle(Vector2(x, y), 2.5, Tema.ORO if pasada else Color(Tema.TEXTO_SUAVE, 0.6))
		var t := str(e)
		var w := f.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, tam).x
		draw_string(f, Vector2(clampf(x - w * 0.5, 0.0, size.x - w), 42.0), t, HORIZONTAL_ALIGNMENT_LEFT, -1, tam, Tema.CREMA if pasada else Tema.TEXTO_SUAVE)
	for h in visibles():
		if float(h["edad"]) > _vista + 0.01:
			continue
		var c := Vector2(x_de(float(h["edad"])), y)
		var fuerte := int(h["peso"]) >= 3
		var col := Tema.mal() if bool(h["malo"]) else (Tema.ORO if fuerte else Tema.CREMA)
		draw_circle(c, RADIO + 1.5, Tema.OCEANO, true, -1.0, true)
		draw_circle(c, RADIO, col if fuerte else Tema.PANEL, true, -1.0, true)
		if not fuerte:
			draw_arc(c, RADIO, 0.0, TAU, 24, col, 1.2, true)
		draw_texture_rect(CarreraIcono.textura(String(h["icono"]), Tema.TINTA if fuerte else col, 12.0), Rect2(c - Vector2(6, 6), Vector2(12, 12)), false)
	for h in visibles():
		if absf(x_de(float(h["edad"])) - ahora) < RADIO + 6.0 and float(h["edad"]) <= _vista + 0.01:  # un hito recién cumplido: el «hoy» lo rodea en vez de taparlo
			draw_arc(Vector2(x_de(float(h["edad"])), y), RADIO + 3.0, 0.0, TAU, 28, Tema.CREMA, 2.0, true)
			return
	draw_circle(Vector2(ahora, y), 6.5, Tema.OCEANO, true, -1.0, true)
	draw_circle(Vector2(ahora, y), 5.0, Tema.CREMA, true, -1.0, true)
	draw_arc(Vector2(ahora, y), 7.5, 0.0, TAU, 24, Tema.ORO, 1.5, true)
