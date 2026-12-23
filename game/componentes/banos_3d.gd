class_name Banos3D
extends SubViewportContainer
## Maqueta 3D de los baños del Metro (dueño, 15-dic-2026: «Apruebo el plan», docs/DECISIONES.md § Baños del Metro).
## La abre el botón «Ver en 3D» de los eventos que traen `modelo_3d`. Se gira arrastrando y se acerca con pellizco o rueda.
## Una MultiMesh de cajas con color por instancia y unos pocos Label3D: presupuesto móvil, sin sombras. Solo presentación.

const MODELOS := {"universal": "Universal", "tradicional": "Tradicional separado"}
const VERSIONES := {"bien": "Bien hecho", "recorte": "Recorte de presupuesto", "sobreprecio": "Sobreprecio", "abandono": "Abandono"}
const LEYENDAS := {
	"universal-bien": "Cabinas cerradas de piso a techo para todas las personas, luz de libre u ocupado y sala familiar. Cuesta más y no todos están cómodos compartiendo.",
	"universal-recorte": "Con la mitad del presupuesto: 3 de 5 cabinas, tabiques con rendijas, grifos manuales y la cabina accesible tapiada.",
	"universal-sobreprecio": "El mismo baño con grifería dorada, mármol y un busto. La cabina accesible pasó a ser de autoridades. Cifras ficticias.",
	"universal-abandono": "Sin contrato de mantención: luces apagadas, cabinas clausuradas, una puerta arrancada y un charco en el pasillo.",
	"tradicional-bien": "Mujeres, hombres y sala familiar aparte, entradas sin puerta, urinarios con divisiones y mudador en ambos lados. La fila de mujeres sigue.",
	"tradicional-recorte": "Puertas pintadas rosado y celeste, tabiques con rendijas, urinarios sin divisiones y la sala familiar tapiada.",
	"tradicional-sobreprecio": "El mismo baño con terminaciones de lujo, cintas de inauguración y la sala familiar convertida en VIP. Cifras ficticias.",
	"tradicional-abandono": "Cabinas de mujeres clausuradas, un urinario roto, sin stock en el dispensador y la fila que crece.",
}

var _vp: SubViewport
var _raiz: Node3D
var _cam: Camera3D
var _giro := -2.35
var _alzada := 0.72
var _dist := 19.0
var _centro := Vector3(BanosPiezas.W / 2.0, 0.4, BanosPiezas.D / 2.0 - 0.8)
var _arrastre := false


func _init() -> void:
	ProcesoVisible.atar(self)
	stretch = true
	mouse_filter = Control.MOUSE_FILTER_STOP
	_vp = SubViewport.new()
	_vp.msaa_3d = Viewport.MSAA_2X
	_vp.own_world_3d = true
	add_child(_vp)
	ComiteMapa3D._poner_luz(_vp)
	_raiz = Node3D.new()
	_vp.add_child(_raiz)
	_cam = Camera3D.new()
	_cam.fov = 42.0
	_cam.near = 0.1
	_cam.far = 120.0
	_vp.add_child(_cam)
	_poner_camara()


func mostrar(clave: String) -> void:
	## Reemplaza la maqueta por la de `clave` («universal-bien», «tradicional-abandono»…).
	for h in _raiz.get_children():
		h.queue_free()
	var p := BanosPiezas.construir(clave)
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.mesh = BoxMesh.new()
	mm.instance_count = p.cajas.size()
	for i in p.cajas.size():
		mm.set_instance_transform(i, p.cajas[i][0])
		mm.set_instance_color(i, p.cajas[i][1])
	var mat := StandardMaterial3D.new()
	mat.vertex_color_use_as_albedo = true
	mat.roughness = 0.8
	var mi := MultiMeshInstance3D.new()
	mi.multimesh = mm
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_raiz.add_child(mi)
	for t in p.textos:
		var et := Label3D.new()
		et.text = Idioma.t(String(t[0]))
		et.font_size = int(t[3])
		et.pixel_size = 0.004
		et.modulate = t[4]
		et.outline_size = 6
		et.outline_modulate = Color(0, 0, 0, 0.6)
		et.position = t[1]
		et.rotation.y = float(t[2])
		_raiz.add_child(et)


func _poner_camara() -> void:
	var dir := Vector3(sin(_giro) * cos(_alzada), sin(_alzada), cos(_giro) * cos(_alzada))
	_cam.look_at_from_position(_centro + dir * _dist, _centro, Vector3.UP)


func _gui_input(ev: InputEvent) -> void:
	if ev is InputEventMouseButton:
		var mb := ev as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_LEFT:
			_arrastre = mb.pressed
		elif mb.pressed and mb.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN]:
			_acercar(0.9 if mb.button_index == MOUSE_BUTTON_WHEEL_UP else 1.1)
		accept_event()
	elif ev is InputEventMouseMotion and _arrastre:
		_girar((ev as InputEventMouseMotion).relative)
		accept_event()
	elif ev is InputEventScreenDrag and (ev as InputEventScreenDrag).index == 0:
		_girar((ev as InputEventScreenDrag).relative)
		accept_event()
	elif ev is InputEventMagnifyGesture:
		_acercar(1.0 / maxf((ev as InputEventMagnifyGesture).factor, 0.01))
		accept_event()


func _girar(rel: Vector2) -> void:
	_giro -= rel.x * 0.008
	_alzada = clampf(_alzada + rel.y * 0.006, 0.12, 1.45)
	_poner_camara()


func _acercar(f: float) -> void:
	_dist = clampf(_dist * f, 5.0, 26.0)
	_poner_camara()


static func abrir(claves: Array, titulo: String) -> Control:
	## Hoja de pantalla completa con la maqueta; con varias claves, un botón por versión para compararlas.
	var capa := Control.new()
	capa.name = "Banos3D"
	capa.set_anchors_preset(Control.PRESET_FULL_RECT)
	var fondo := ColorRect.new()
	fondo.color = Tema.OCEANO
	fondo.set_anchors_preset(Control.PRESET_FULL_RECT)
	capa.add_child(fondo)
	var col := VBoxContainer.new()
	col.set_anchors_preset(Control.PRESET_FULL_RECT)
	col.offset_left = Disposicion.lado(16.0, 900.0)
	col.offset_right = -Disposicion.lado(16.0, 900.0)
	col.offset_top = Tema.margen_superior() + 12.0
	col.offset_bottom = -16.0
	col.add_theme_constant_override("separation", 10)
	capa.add_child(col)
	col.add_child(Tema.etiqueta(Idioma.t("MAQUETA 3D"), 11, Tema.ORO, true))
	col.add_child(Tema.etiqueta(Idioma.t(titulo), 20, Tema.TEXTO, true))
	var vista := Banos3D.new()
	vista.size_flags_vertical = Control.SIZE_EXPAND_FILL
	vista.custom_minimum_size = Vector2(0, 280)
	var nombre := Tema.etiqueta("", 14, Tema.ORO, true)
	var leyenda := Tema.etiqueta("", 12, Tema.TEXTO_SUAVE)
	leyenda.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	var elegir := func(clave: String) -> void:
		vista.mostrar(clave)
		var p := clave.split("-")
		nombre.text = Idioma.t(String(MODELOS.get(p[0], p[0]))) + " · " + Idioma.t(String(VERSIONES.get(p[1] if p.size() > 1 else "bien", "")))
		leyenda.text = Idioma.t(String(LEYENDAS.get(clave, "")))
	if claves.size() > 1:
		var fila := HBoxContainer.new()
		fila.add_theme_constant_override("separation", 8)
		for c in claves:
			var b := Tema.boton(Idioma.t(String(MODELOS.get(String(c).split("-")[0], c))), Tema.PANEL, Tema.TEXTO, 13, 44)
			b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			b.pressed.connect(func() -> void: elegir.call(String(c)))
			fila.add_child(b)
		col.add_child(fila)
	col.add_child(vista)
	col.add_child(nombre)
	col.add_child(leyenda)
	col.add_child(Tema.etiqueta(Idioma.t("Arrastra para girar · pellizca para acercar"), 11, Tema.TEXTO_SUAVE))
	var cerrar := Tema.boton("Volver al evento", Tema.CREMA, Tema.TINTA, 15, 52)
	cerrar.name = "Cerrar3D"
	cerrar.pressed.connect(capa.queue_free)
	col.add_child(cerrar)
	elegir.call(String(claves[0]) if not claves.is_empty() else "universal-bien")
	return capa


static func boton(claves: Array, titulo: String, padre: Control) -> Button:
	## «Ver en 3D» para un evento: abre la maqueta encima del evento (sin cerrarlo ni decidir nada).
	var b := Tema.boton_secundario("Ver en 3D", Tema.CREMA, 44.0)
	b.name = "Ver3D"
	Ajustes.fijar_ancho(b, 180.0)  # R2-interfaz: crece con la letra grande
	b.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	b.pressed.connect(func() -> void:
		if is_instance_valid(padre):
			padre.add_child(abrir(claves, titulo)))
	return b
