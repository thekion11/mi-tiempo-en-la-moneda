class_name CarreraIcono
extends RefCounted
## Íconos de línea del modo «Carrera desde cero» (24×24, trazo de 2 como los de Icono, con un relleno tenue del mismo color). Se pintan una vez
## por tipo, color y tamaño en una textura con mipmaps: en pantalla cada ícono es un solo rectángulo. Sin emojis. Solo presentación.

const MUESTRAS := 3.0  # píxeles pintados por unidad lógica (pantallas densas)
## tipo -> [trazos, forma rellena]: contenido SVG; el color y el grosor los pone `textura`.
const FORMAS := {
	"reputacion": ["M12 3.5l2.6 5.3 5.9.9-4.3 4.1 1 5.8-5.2-2.8-5.2 2.8 1-5.8-4.3-4.1 5.9-.9z", "M12 3.5l2.6 5.3 5.9.9-4.3 4.1 1 5.8-5.2-2.8-5.2 2.8 1-5.8-4.3-4.1 5.9-.9z"],
	"red": ["M12 9.5V7M10 13.6l-3.4 2.7M14 13.6l3.4 2.7M12 9a3 3 0 1 0 .01 0zM12 2.5a2 2 0 1 0 .01 0zM5 16a2.2 2.2 0 1 0 .01 0zM19 16a2.2 2.2 0 1 0 .01 0z", "M12 9a3 3 0 1 0 .01 0z"],
	"bienestar": ["M12 20C6 16 3.5 12.6 3.5 9A4.4 4.4 0 0 1 12 7a4.4 4.4 0 0 1 8.5 2c0 3.6-2.5 7-8.5 11z", "M12 20C6 16 3.5 12.6 3.5 9A4.4 4.4 0 0 1 12 7a4.4 4.4 0 0 1 8.5 2c0 3.6-2.5 7-8.5 11z"],
	"partido": ["M5.5 21V3.5M5.5 4.5c4-2 7 2 13 0v9c-6 2-9-2-13 0", "M5.5 4.5c4-2 7 2 13 0v9c-6 2-9-2-13 0z"],
	"gestion": ["M8 5H5.5v16h13V5H16M8.5 3h7v4h-7zM8.7 14l2.3 2.4 4.3-4.8", "M5.5 5h13v16h-13z"],
	"dinero": ["M12 3.5a8.5 8.5 0 1 0 .01 0zM14.8 9c-.6-1-1.6-1.4-2.8-1.4-1.6 0-2.7.8-2.7 2.1 0 3 5.6 1.5 5.6 4.5 0 1.3-1.2 2.2-2.9 2.2-1.4 0-2.5-.5-3-1.6M12 6v12", "M12 3.5a8.5 8.5 0 1 0 .01 0z"],
	"estudios": ["M2.5 9.5L12 5l9.5 4.5L12 14zM6.5 11.7V16c2.8 2.5 8.2 2.5 11 0v-4.3M21.5 9.5V16", "M2.5 9.5L12 5l9.5 4.5L12 14z"],
	"trabajo": ["M3.5 8h17v11.5h-17zM8.5 8V4.5h7V8M3.5 13h17M12 11.8v2.6", "M3.5 8h17v11.5h-17z"],
	"region": ["M12 21.5C7.5 16.5 5.5 13 5.5 9.7a6.5 6.5 0 0 1 13 0c0 3.3-2 6.8-6.5 11.8zM12 7.5a2.3 2.3 0 1 0 .01 0z", "M12 21.5C7.5 16.5 5.5 13 5.5 9.7a6.5 6.5 0 0 1 13 0c0 3.3-2 6.8-6.5 11.8z"],
	"gobierno": ["M3 9.5L12 4l9 5.5zM5.5 12v5.5M9.8 12v5.5M14.2 12v5.5M18.5 12v5.5M3 20.5h18", "M3 9.5L12 4l9 5.5z"],
	"candidaturas": ["M3.5 12.5h17V21h-17zM8 12.5V3.5h8v9M10.3 7.7l1.3 1.3 2.3-2.6M8.5 16.5h7", "M3.5 12.5h17V21h-17z"],
	"retiro": ["M3 18.5h18M6 21.5h12M6.5 15.5a5.5 5.5 0 0 1 11 0M12 7V4M5.6 9.3L3.7 7.4M18.4 9.3l1.9-1.9", "M6.5 15.5a5.5 5.5 0 0 1 11 0z"],
	"voz": ["M4 10v4.5h3.5L17 19V5.5L7.5 10zM8.5 15l1 5h3l-1-3.8M20 10v4.5", "M7.5 10L17 5.5V19l-9.5-4.5H4V10z"],
	"mano": ["M12 11.5C9.5 9.8 8.3 8.3 8.3 6.7A2 2 0 0 1 12 5.8a2 2 0 0 1 3.7.9c0 1.6-1.2 3.1-3.7 4.8zM3 14.5h3.5l3 1.5H13c1.6 0 1.6 2.2 0 2.2H9.5M14 17.5l5-2.7c1.6-.7 2.6.9 1.3 1.9L14 21H8l-2-1.3H3", "M12 11.5C9.5 9.8 8.3 8.3 8.3 6.7A2 2 0 0 1 12 5.8a2 2 0 0 1 3.7.9c0 1.6-1.2 3.1-3.7 4.8z"],
	"telefono": ["M7 2.5h10v19H7zM10.5 18.7h3M10 7h4M10 10.5h4", "M7 2.5h10v19H7z"],
	"luna": ["M19.5 14.5A8 8 0 0 1 9.5 4.5a8 8 0 1 0 10 10zM15.5 4h4l-4 4.5h4", "M19.5 14.5A8 8 0 0 1 9.5 4.5a8 8 0 1 0 10 10z"],
	"libro": ["M12 6.5C9.5 4.7 6.5 4.5 3 5v13.5c3.5-.5 6.5-.3 9 1.5 2.5-1.8 5.5-2 9-1.5V5c-3.5-.5-6.5-.3-9 1.5zM12 6.5V20", "M12 6.5C9.5 4.7 6.5 4.5 3 5v13.5c3.5-.5 6.5-.3 9 1.5z"],
	"puerta": ["M3 21h18M6 21V3.5h12V21M14.5 12v1.5", "M6 21V3.5h12V21z"],
	"microfono": ["M12 3a3 3 0 0 0-3 3v5a3 3 0 0 0 6 0V6a3 3 0 0 0-3-3zM5.5 11a6.5 6.5 0 0 0 13 0M12 17.5V21M8.5 21h7", "M12 3a3 3 0 0 0-3 3v5a3 3 0 0 0 6 0V6a3 3 0 0 0-3-3z"],
	"afiche": ["M4 3.5h16V16H4zM8 16l-2 5M16 16l2 5M8 7.5h8M8 11.5h5", "M4 3.5h16V16H4z"],
	"alianza": ["M2.5 7.5l4-2 5 2 2-1.5 4 .5 4 2v7l-3 1-5.5 4.5-7-5.5-3.5-.5zM11.5 7.5L9 10.5c1.2 1.4 2.8 1.2 4-.3l5.5 5.3", "M2.5 7.5l4-2 5 2 2-1.5 4 .5 4 2v7l-3 1-5.5 4.5-7-5.5-3.5-.5z"],
	"lupa": ["M10.5 4a6.5 6.5 0 1 0 .01 0zM15.5 15.5L21 21", "M10.5 4a6.5 6.5 0 1 0 .01 0z"],
	"ley": ["M6 3.5h9l4 4V21H6zM14.5 3.5V8H19M9 12h7M9 15.5h7M9 8.5h2.5", "M6 3.5h9l4 4V21H6z"],
	"obra": ["M4 21h16M6 21V9.5l6-5 6 5V21M10 21v-5h4v5M9.5 11.5h5", "M6 21V9.5l6-5 6 5V21z"],
	"escudo": ["M12 3l7.5 2.5v6c0 4.5-3 7.8-7.5 9.5-4.5-1.7-7.5-5-7.5-9.5v-6zM8.8 12l2.3 2.3 4.2-4.6", "M12 3l7.5 2.5v6c0 4.5-3 7.8-7.5 9.5-4.5-1.7-7.5-5-7.5-9.5v-6z"],
	"personas": ["M9 4.5a3.3 3.3 0 1 0 .01 0zM2.5 20c.4-4 3-6 6.5-6s6.1 2 6.5 6M16 5a3.2 3.2 0 0 1 0 6M17.5 14.3c2.3.7 3.7 2.7 4 5.7", "M2.5 20c.4-4 3-6 6.5-6s6.1 2 6.5 6z"],
	"si": ["M4.5 12.5l5 5 10-11", ""],
	"no": ["M6 6l12 12M18 6L6 18", ""],
	"neutro": ["M5 12h14", ""],
	"candado": ["M6 11h12v9.5H6zM8.5 11V7.5a3.5 3.5 0 0 1 7 0V11", "M6 11h12v9.5H6z"],
	"sube": ["M12 19V6M6 11.5L12 5.5l6 6", ""],
	"baja": ["M12 5v13M6 12.5l6 6 6-6", ""],
	"mirar": ["M9 5l7 7-7 7", ""],
	"abre": ["M5 9l7 7 7-7", ""],
	"hogar": ["M3 11.5L12 4l9 7.5M5.5 10v10.5h13V10M10 20.5v-6h4v6", "M5.5 10L12 4.5 18.5 10v10.5h-13z"],
	"calendario": ["M4 5.5h16V20H4zM4 10h16M8.5 3v4M15.5 3v4", "M4 5.5h16V10H4z"],
	"pregunta": ["M8.5 9a3.5 3.5 0 1 1 5.2 3c-1.2.7-1.7 1.3-1.7 2.7M12 18.5v.3", ""],
	"estrella": ["M12 3.5l2.6 5.3 5.9.9-4.3 4.1 1 5.8-5.2-2.8-5.2 2.8 1-5.8-4.3-4.1 5.9-.9z", "M12 3.5l2.6 5.3 5.9.9-4.3 4.1 1 5.8-5.2-2.8-5.2 2.8 1-5.8-4.3-4.1 5.9-.9z"],
}
## Ícono de cada foco, acción de campaña y cargo (los que no están llevan la estrella).
const DE := {"estudiar": "libro", "militar": "voz", "contactos": "red", "voluntariado": "mano", "redes": "telefono", "ahorrar": "dinero",
	"descansar": "luna", "firmas": "ley", "fiscalizar": "lupa", "ordenanzas": "ley", "terreno": "region", "obras": "obra", "seguridad": "escudo",
	"servicios": "bienestar", "cuentas": "dinero", "fndr": "dinero", "comision": "personas", "proyecto": "obra", "consejo": "alianza", "inversion": "dinero",
	"legislar": "ley", "territorio": "region", "bancada": "personas", "agenda": "ley", "gestion": "gestion", "vocero": "microfono", "congreso": "gobierno",
	"coordinacion": "alianza", "convenio": "gestion", "modernizar": "telefono", "equipo": "personas", "atencion": "mano", "puerta": "puerta",
	"debate": "microfono", "propaganda": "afiche", "alianza": "alianza", "concejal": "personas", "alcalde": "hogar", "core": "region", "gobernador": "region",
	"diputado": "gobierno", "senador": "gobierno", "ministro": "gobierno", "subsecretario": "gobierno", "jefe_servicio": "gestion", "presidente": "reputacion",
	"a_favor": "si", "en_contra": "no", "abstencion": "neutro"}

static var _cache: Dictionary = {}  # clave (tipo, color, lado) -> ImageTexture


static func textura(tipo: String, color: Color, lado: float) -> Texture2D:
	var clave := "%s|%s|%d" % [tipo, color.to_html(), roundi(lado)]
	if _cache.has(clave):
		return _cache[clave]
	var f: Array = FORMAS.get(tipo, FORMAS["estrella"])
	var hex := "#" + color.to_html(false)
	var svg := "<svg xmlns=\"http://www.w3.org/2000/svg\" width=\"24\" height=\"24\" viewBox=\"0 0 24 24\">"
	if String(f[1]) != "":
		svg += "<path d=\"%s\" fill=\"%s\" fill-opacity=\"0.24\"/>" % [f[1], hex]
	svg += "<path d=\"%s\" fill=\"none\" stroke=\"%s\" stroke-width=\"1.9\" stroke-linecap=\"round\" stroke-linejoin=\"round\"/></svg>" % [f[0], hex]
	var img := Image.new()
	if img.load_svg_from_string(svg, lado * MUESTRAS / 24.0) != OK or img.is_empty():
		img = Image.create(1, 1, false, Image.FORMAT_RGBA8)  # sin el módulo SVG el ícono falta, pero el texto que acompaña sigue ahí
	img.generate_mipmaps()
	_cache[clave] = ImageTexture.create_from_image(img)
	return _cache[clave]


static func crear(tipo: String, color: Color, lado: float = 20.0) -> TextureRect:
	var t := TextureRect.new()
	t.texture = textura(tipo, color, lado)
	t.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	t.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	t.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	t.custom_minimum_size = Vector2(lado, lado)
	t.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	t.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	t.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return t


static func medallon(tipo: String, color: Color, lado: float = 36.0, lleno: bool = false) -> PanelContainer:
	## Ícono dentro de un círculo: tenue con filo, o lleno del color con el ícono en tinta.
	var p := PanelContainer.new()
	p.name = "Medallon"
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	p.custom_minimum_size = Vector2(lado, lado)
	p.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	p.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	var sb := Tema.caja(color if lleno else FilasUI.HONDO.lerp(color, 0.14), ceili(lado * 0.5), FilasUI.HONDO.lerp(color, 0.55), 0 if lleno else 1)  # opaco: con transparencia se marcaban las costuras de las esquinas
	sb.set_content_margin_all(0)
	p.add_theme_stylebox_override("panel", sb)
	p.add_child(crear(tipo, Tema.TINTA if lleno else color, roundf(lado * 0.58)))
	return p
