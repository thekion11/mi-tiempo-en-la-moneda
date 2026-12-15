class_name Creditos
extends RefCounted
## Créditos del juego (ronda 9, Fondo Audiovisual, punto 13): equipo con su rol, igual que las cartas de compromiso
## (/mnt/project-files/fondo-audiovisual/05-equipo-curriculo-y-cartas.md), aviso de ficción y recursos de terceros resumidos
## (el inventario completo está en docs/DERECHOS_DE_AUTOR.md). Se abre desde el menú (hoja inferior, PantallaMenu) y desde
## Ajustes (hoja a pantalla completa). Solo presentación: no toca el motor, el guardado ni la huella.

## Aviso completo. Empieza igual que antes («Aviso: obra de ficción satírica»): lo busca tests/test_avisos_legales.gd.
const AVISO := "Aviso: obra de ficción satírica. Los políticos reales aparecen solo con nombres parodiados y retratos recreados (caricaturas, nunca fotos): esos personajes no representan dichos ni hechos reales. Ministros, asesores, partidos y demás personajes de pantalla son ficticios. Las cifras son ilustrativas salvo que citen su fuente (Servel, Constitución, SECTRA)."
## Integrantes y roles de las cartas de compromiso. «(por definir)» solo en los cargos que aún no tienen persona.
const POR_DEFINIR := "(por definir)"
const EQUIPO := [
	["Mario Vargas Duranti", "Responsable del proyecto, dirección del juego y diseño"],
	[POR_DEFINIR, "Dirección de arte"],
	[POR_DEFINIR, "Programación en Godot"],
	[POR_DEFINIR, "Música y sonido"],
	[POR_DEFINIR, "Voces"],
	[POR_DEFINIR, "QA y localización"],
]
## Recursos de terceros, resumidos (detalle y licencias: docs/DERECHOS_DE_AUTOR.md).
const TERCEROS := [
	"Motor: Godot Engine (licencia MIT).",
	"Tipografías: Space Grotesk, Inter y Atkinson Hyperlegible (SIL Open Font License 1.1).",
	"Calles, Metro, río, parques y edificios de Gran Santiago: © colaboradores de OpenStreetMap (ODbL), extracto de BBBike. Relieve: teselas públicas de elevación (Terrarium).",
	"Líneas 7, 8 y 9 del Metro: trazado de OpenStreetMap; colores de es.wikipedia y Wikidata (sin confirmar por Metro S.A.). Estaciones en operación cotejadas con el GTFS de la Red Metropolitana (DTPM).",
	"Mapa de regiones: GeoJSON público simplificado. Mapa de Sudamérica: Natural Earth (dominio público), mapa ilustrativo que no define límites ni reclamos.",
	"Datos públicos de Servel, BCN, Dipres, MOP, SECTRA, EFE, INE y otros organismos del Estado, cada uno con su fuente y fecha de corte.",
	"Ilustraciones de cartas y portada: generadas con herramientas de IA (Gemini, Canva y Figma) para este proyecto. Fondos de eventos y pantallas: vector propio.",
	"Música y efectos de sonido: sintetizados por código para este proyecto, sin muestras de terceros.",
	"Voces de los personajes: voces sintéticas generadas con un servicio de texto a voz.",
]


## La hoja de créditos (sin posición: la pone quien la abre). `cerrar` va en el botón «Cerrar» y en el botón Atrás de Android;
## sin `cerrar`, la hoja se quita sola.
static func crear(cerrar: Callable = Callable()) -> PanelContainer:
	var hoja := PanelContainer.new()
	var fin: Callable = cerrar if cerrar.is_valid() else hoja.queue_free
	hoja.name = "Creditos"
	var sb := Tema.caja(Tema.PANEL, 20, Color("#2A6290"), 1)
	sb.shadow_color = Color(0, 0, 0, 0.5)
	sb.shadow_size = 18
	for lado in ["left", "right"]:
		sb.set("content_margin_" + lado, 18)
	sb.content_margin_top = 16
	sb.content_margin_bottom = 16
	hoja.add_theme_stylebox_override("panel", sb)
	hoja.set_meta("atras", fin)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 8)
	hoja.add_child(v)
	v.add_child(Tema.etiqueta("Créditos y atribuciones", 18, Tema.ORO, true))
	var sc := ScrollContainer.new()
	sc.size_flags_vertical = Control.SIZE_EXPAND_FILL
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	v.add_child(sc)
	var col := VBoxContainer.new()
	col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	col.add_theme_constant_override("separation", 6)
	sc.add_child(col)
	col.add_child(Tema.etiqueta(AVISO, 12, Tema.TEXTO))
	col.add_child(_titulo("Equipo"))
	for fila in EQUIPO:
		col.add_child(_integrante(String(fila[0]), String(fila[1])))
	col.add_child(_titulo("Recursos de terceros"))
	for t in TERCEROS:
		col.add_child(Tema.etiqueta(t, 12, Tema.TEXTO))
	col.add_child(_titulo("Licencia del motor"))
	col.add_child(_sin_traducir(Engine.get_license_text()))  # texto MIT de Godot, tal cual (en inglés)
	var partes: PackedStringArray = []
	for c in Engine.get_copyright_info():
		partes.append(String(c["name"]))
	col.add_child(Tema.etiqueta("Componentes de terceros incluidos en Godot:", 11, Tema.TEXTO_SUAVE))
	col.add_child(_sin_traducir(", ".join(partes) + "."))
	var b := Tema.boton("Cerrar", Tema.ROJO, Tema.TEXTO, 14, 48)
	b.pressed.connect(fin)
	v.add_child(b)
	return hoja


## Abre los créditos a pantalla completa sobre `padre` (Ajustes). Devuelve la hoja.
static func abrir(padre: Control) -> PanelContainer:
	var hoja := crear()
	hoja.set_anchors_preset(Control.PRESET_FULL_RECT)
	var lado := Disposicion.lado(12.0, 900.0)
	hoja.offset_left = lado
	hoja.offset_right = -lado
	hoja.offset_top = maxf(24.0, Tema.margen_superior() + 8.0)
	hoja.offset_bottom = -16.0
	padre.add_child(hoja)
	return hoja


static func _sin_traducir(texto: String) -> Label:
	var l := Tema.etiqueta(texto, 10, Tema.TEXTO_SUAVE)
	l.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	return l


static func _titulo(texto: String) -> Label:
	var l := Tema.etiqueta(texto, 14, Tema.ORO, true)
	l.custom_minimum_size.y = 28
	l.vertical_alignment = VERTICAL_ALIGNMENT_BOTTOM
	return l


static func _integrante(nombre: String, rol: String) -> Control:
	var f := VBoxContainer.new()
	f.add_theme_constant_override("separation", 0)
	f.add_child(Tema.etiqueta(rol, 11, Tema.TEXTO_SUAVE))
	f.add_child(Tema.etiqueta(nombre, 13, Tema.CREMA if nombre != POR_DEFINIR else Tema.TEXTO_SUAVE, false, 600))
	return f
