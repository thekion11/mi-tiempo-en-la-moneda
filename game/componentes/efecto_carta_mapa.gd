class_name EfectoCartaMapa
extends Control
## Efecto visible de una carta sobre el país (§FB, dueño 12-dic-2026: «mas efectos en el pais por las cartas»). Cuando la carta llega al mapa,
## de la región salen íconos de su tema (obras: edificios; vivienda: casas; transportes: trenes; energía: rayos; social y salud: personas…)
## que suben y se desvanecen, con un anillo que se expande en el color del resultado (verde si salió bien, coral si salió mal). Las cartas
## de alcance nacional encienden además varias regiones del mapa. Solo presentación; se apaga con «Reducir movimiento» y sin animaciones.

const ICONOS := {"obras": "building", "vivienda": "home", "transportes": "train", "energia": "bolt", "social": "people", "salud": "people",
	"educacion": "card", "economia": "bars", "hacienda": "capital", "politica": "star", "descentralizacion": "map", "medioambiente": "dot",
	"seguridad": "person", "estado": "building", "comite": "grid", "oposicion": "star"}
const DURACION := 1.1
const CANTIDAD := 6

var _t: float = 0.0
var _color: Color = Tema.ORO
var _icono: String = "star"
var _rumbos: Array[Vector2] = []
var _iconos: Array[Icono] = []


static func lanzar(capa: Control, mapa: MapaChile, region: String, carta: Dictionary, color: Color) -> void:
	## Efecto sobre la región de la carta (o sobre varias si la carta es nacional).
	if capa == null or mapa == null or not Movimiento.activo() or Ajustes.reducir:
		return
	var cat := String(carta.get("categoria", ""))
	var inv := capa.get_global_transform().affine_inverse()
	var nacional := region == "" or _es_nacional(carta)
	var puntos: Array[Vector2] = [inv * mapa.posicion_global(region)]
	if nacional:
		var ids: Array = mapa.ids_regiones()
		for k in range(mini(ids.size(), 5)):
			puntos.append(inv * mapa.posicion_global(String(ids[(k * 3 + cat.length()) % ids.size()])))
	for k in range(puntos.size()):
		var e := EfectoCartaMapa.new()
		e._color = color
		e._icono = String(ICONOS.get(cat, "star"))
		e.position = puntos[k]
		e.mouse_filter = Control.MOUSE_FILTER_IGNORE
		e._t = -0.12 * float(k)  # las regiones se encienden una tras otra
		capa.add_child(e)


static func _es_nacional(carta: Dictionary) -> bool:
	for ef in carta.get("efectos", []):
		if String(ef.get("ind", "")) == "aprobacion" and String(ef.get("alcance", "")) == "nacional":
			return true
	return false


func _ready() -> void:
	z_index = 5
	for k in range(CANTIDAD):
		var ang := -PI * 0.5 + (float(k) - float(CANTIDAD - 1) * 0.5) * 0.42
		_rumbos.append(Vector2(cos(ang), sin(ang)) * (46.0 + 10.0 * float(k % 2)))
		var tinte := _color.lerp(Tema.CREMA, 0.35)
		var ic := Icono.crear(_icono, tinte, 16.0)
		ic.mouse_filter = Control.MOUSE_FILTER_IGNORE
		ic.modulate.a = 0.0
		add_child(ic)
		_iconos.append(ic)


func _process(delta: float) -> void:
	_t += delta
	var f := clampf(_t / DURACION, 0.0, 1.0)
	for k in range(_iconos.size()):
		var ic := _iconos[k]
		var g := clampf(f * 1.15 - float(k) * 0.03, 0.0, 1.0)
		var sube := 1.0 - pow(1.0 - g, 3.0)
		ic.position = _rumbos[k] * sube - Vector2(8, 8)
		ic.modulate.a = (0.0 if _t < 0.0 else sin(g * PI)) * 0.95
		ic.scale = Vector2.ONE * (0.7 + 0.5 * sube)
	queue_redraw()
	if _t >= DURACION:
		queue_free()


func _draw() -> void:
	if _t < 0.0:
		return
	var f := clampf(_t / DURACION, 0.0, 1.0)
	var r := 6.0 + 40.0 * (1.0 - pow(1.0 - f, 2.0))
	draw_arc(Vector2.ZERO, r, 0.0, TAU, 40, Color(_color, 0.85 * (1.0 - f)), 3.0, true)
	draw_circle(Vector2.ZERO, 5.0 * (1.0 - f) + 1.0, Color(_color.lerp(Tema.CREMA, 0.4), 0.9 * (1.0 - f)))
