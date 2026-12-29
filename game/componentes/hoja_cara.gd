class_name HojaCara
extends Control
## Elegir la cara de tu personaje: tu busto grande arriba y, abajo, cartas chicas con tu misma cara llevando cada opción; tocas una y se la
## pone. Cinco manos: pelo, cara, mirada, detalles y ropa. Solo presentación (CaraJugador guarda lo elegido).

const MANOS := [
	["Pelo", [["pelo", "Peinado"], ["color_pelo", "Color"]]], ["Cara", [["piel", "Piel"], ["forma", "Forma"], ["nariz", "Nariz"]]],
	["Mirada", [["ojos", "Ojos"], ["cejas", "Cejas"], ["boca", "Boca"]]], ["Detalles", [["lentes", "Lentes"], ["barba", "Barba"], ["extras", "Otros"]]],
	["Ropa", [["ropa", "Prenda"], ["color_ropa", "Color"]]]]
## Cómo se llama cada opción (lector de pantalla y ayuda al pasar el ratón).
const NOMBRES := {
	"pelo": ["Corto", "Con raya", "Hacia atrás", "Con copete", "Rapado", "Con entradas", "Calva en la coronilla", "Sin pelo", "Rizado", "Despeinado", "Melena", "Largo", "Tomate", "Cola", "Ondulado", "Muy corto con volumen", "Con flequillo", "Rizado largo"],
	"color_pelo": ["Negro", "Castaño oscuro", "Castaño", "Castaño claro", "Rubio", "Colorín", "Gris", "Blanco"],
	"piel": ["Tono 1, el más claro", "Tono 2", "Tono 3", "Tono 4", "Tono 5", "Tono 6, el más oscuro"], "forma": ["Ovalada", "Redonda", "Cuadrada", "Alargada", "Corazón", "Con mofletes"],
	"ojos": ["De punto", "Almendrados", "Grandes", "Chicos", "Cansados"], "cejas": ["Rectas", "Gruesas", "Finas", "Arqueadas", "Pobladas"],
	"nariz": ["De botón", "Recta", "Ancha", "Aguileña", "Larga"], "boca": ["Mediana", "Ancha", "Fina", "Gruesa"],
	"lentes": ["Sin lentes", "Redondos", "Rectos", "Gruesos", "De medialuna"], "barba": ["Sin barba", "Bigote", "Barba completa", "Candado", "De unos días", "Bigote grande", "Patillas"],
	"ropa": ["Traje", "Blusa", "Suéter", "Camiseta", "Chaleco", "Bata"], "color_ropa": ["Azul", "Rojo oscuro", "Verde agua", "Celeste", "Ocre", "Verde", "Crema", "Gris azulado"],
	"extras": ["Aros", "Collar", "Pecas", "Lunar"]}
const CHICAS: Array[String] = ["pelo", "color_pelo"]  # se distinguen de lejos; el resto, más grande

var nombre := ""
var edad := 0  # la de la carrera; 0: sin dato
var cara := {}  # lo elegido hasta ahora ({}: la que sale del nombre)
var al_listo := Callable()  # (cara: Dictionary)
var _busto: PersonajePixel
var _cuerpo: VBoxContainer
var _mano := 0
var _pestanas: Array[Button] = []
var _hoja: ScrollContainer


static func crear(p_nombre: String, p_cara: Dictionary, p_al_listo: Callable) -> HojaCara:
	var h := HojaCara.new()
	h.name = "HojaCara"
	h.nombre = p_nombre
	h.cara = p_cara.duplicate(true)
	h.al_listo = p_al_listo
	h.set_meta("atras", h.queue_free)  # Atrás: sin guardar
	return h


static func abrir(desde: Control, p_nombre: String, p_cara: Dictionary, p_al_listo: Callable, p_edad: int = 0) -> void:
	## Sobre toda la pantalla; se va con quien la abrió. Mientras está, el teclado se queda en ella y al cerrar vuelve al botón.
	var raiz := desde.get_tree().root
	if raiz.get_children().any(func(n: Node) -> bool: return n is HojaCara and not n.is_queued_for_deletion()):
		return
	var h := crear(p_nombre, p_cara, p_al_listo)
	h.edad = p_edad
	var atras: Array[Control] = []
	for n in raiz.find_children("*", "Control", true, false):
		var c := n as Control
		if not c.get_parent() is Control and c.focus_behavior_recursive == Control.FOCUS_BEHAVIOR_INHERITED:
			c.focus_behavior_recursive = Control.FOCUS_BEHAVIOR_DISABLED
			atras.append(c)
	raiz.add_child(h)
	h._pestanas[0].grab_focus(true)
	var quien := desde.get_instance_id()
	desde.tree_exiting.connect(h.queue_free)
	h.tree_exited.connect(func() -> void: _soltar(atras, quien))


static func _soltar(atras: Array[Control], quien: int) -> void:
	for c in atras:
		if is_instance_valid(c):
			c.focus_behavior_recursive = Control.FOCUS_BEHAVIOR_INHERITED
	var b := instance_from_id(quien) as Control if is_instance_id_valid(quien) else null
	if b != null and b.is_inside_tree() and b.is_visible_in_tree() and b.focus_mode != Control.FOCUS_NONE:
		b.grab_focus.call_deferred(true)


static func retrato(p_nombre: String, p_cara: Dictionary, escala: int, encuadre: String, rol: String = "", p_edad: int = 0) -> PersonajePixel:
	## La cara de quien juega con lo elegido, aunque todavía no se guarde.
	var p := PersonajePixel.new()
	p.nombre = CaraJugador.PREFIJO + p_nombre.strip_edges()
	p.pistas = {"cara": p_cara} if p_edad <= 3 else {"cara": p_cara, "retrato": {"edad": p_edad}}
	p.rol = rol
	p.escala = escala
	p.encuadre = encuadre
	p.animado = false
	return p


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	var velo := ColorRect.new()
	velo.color = Color(0.02, 0.07, 0.12, 0.86)
	velo.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(velo)
	var col := FilasUI.col(8)
	col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	col.size_flags_vertical = Control.SIZE_EXPAND_FILL
	var arriba := HBoxContainer.new()
	arriba.add_theme_constant_override("separation", 12)
	_busto = retrato(nombre, cara, 3 if Tema.pantalla_baja() else 4, "busto", "" if edad > 3 else "presidente", edad)
	_busto.name = "Busto"
	_busto.animado = true
	arriba.add_child(CarreraCabecera.marco(_busto, true))
	var lado := FilasUI.col(6)
	lado.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	lado.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	lado.add_child(Tema.etiqueta("Tu cara", 20, Tema.TEXTO, true))
	var azar := Tema.boton("Al azar", Tema.OCEANO, Tema.TEXTO, 13, 44)
	azar.name = "AlAzar"
	azar.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	azar.pressed.connect(func() -> void: _poner(CaraJugador.al_azar()))
	lado.add_child(azar)
	var inicial := Tema.boton("La de tu nombre", Tema.OCEANO, Tema.TEXTO, 13, 44)
	inicial.name = "Inicial"
	inicial.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	inicial.pressed.connect(func() -> void: _poner({}))
	lado.add_child(inicial)
	arriba.add_child(lado)
	col.add_child(arriba)
	var pes := HBoxContainer.new()
	pes.add_theme_constant_override("separation", 4)
	for i in range(MANOS.size()):
		var b := Tema.boton(String(MANOS[i][0]), Tema.OCEANO, Tema.TEXTO, 11, 44)
		b.name = "Mano%d" % i
		b.add_theme_font_size_override("font_size", Tema.tam_corta(11, 1.1))
		for e in ["normal", "hover", "pressed"]:  # cinco en fila: sin aire de más a los lados
			var sb := b.get_theme_stylebox(e).duplicate() as StyleBox
			sb.set_content_margin(SIDE_LEFT, 3.0)
			sb.set_content_margin(SIDE_RIGHT, 3.0)
			b.add_theme_stylebox_override(e, sb)
		b.custom_minimum_size.x = Tema.TACTIL
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.pressed.connect(func() -> void:
			_mano = i
			_armar()
			_hoja.scroll_vertical = 0)
		_pestanas.append(b)
		pes.add_child(b)
	col.add_child(pes)
	_cuerpo = FilasUI.col(6)
	_cuerpo.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_hoja = FilasUI.scroll(_cuerpo)
	_hoja.size_flags_vertical = Control.SIZE_EXPAND_FILL
	col.add_child(_hoja)
	var pie := HBoxContainer.new()
	pie.add_theme_constant_override("separation", 8)
	var volver := Tema.boton("Volver", Tema.OCEANO, Tema.TEXTO, 13, 48)
	volver.name = "Volver"
	volver.pressed.connect(queue_free)
	pie.add_child(volver)
	var listo := Tema.boton("Quedarme con esta cara", Tema.ORO, Tema.TINTA, 14, 48)
	listo.name = "Listo"
	listo.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	listo.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	listo.pressed.connect(func() -> void:
		Feedback.sonar("decision")
		al_listo.call(cara)
		queue_free())
	pie.add_child(listo)
	col.add_child(pie)
	var tarjeta := FilasUI.tarjeta(col)
	tarjeta.name = "Tarjeta"
	HojaCentrada.ubicar(tarjeta)
	add_child(tarjeta)
	_armar()


func _poner(nueva: Dictionary) -> void:
	cara = CaraJugador.limpiar(nueva)
	_busto.pistas = _busto.pistas.merged({"cara": cara}, true)
	_busto.emocion("contento")
	_armar()


func elegir(rasgo: String, valor: Variant) -> void:
	## Lo de siempre se reemplaza; los detalles («extras») se ponen y se sacan.
	var nueva := CaraJugador.completa(_rasgos())
	if rasgo == "extras":
		var ex: Array = (_rasgos()["extras"] as Array).duplicate()
		if ex.has(valor):
			ex.erase(valor)
		else:
			ex.append(valor)
		nueva["extras"] = ex
	else:
		nueva[rasgo] = valor
	_poner(nueva)


func _rasgos() -> Dictionary:
	return _busto.rasgos()


func _armar() -> void:
	for h in _cuerpo.get_children():
		_cuerpo.remove_child(h)
		h.queue_free()
	for i in range(_pestanas.size()):
		_pestanas[i].modulate = Color.WHITE if i == _mano else Color(1, 1, 1, 0.62)
		_pestanas[i].accessibility_name = Idioma.t(String(MANOS[i][0])) + (". " + Idioma.t("Elegida") if i == _mano else "")
	var hoy := _rasgos()
	for grupo: Array in MANOS[_mano][1]:
		var rasgo := String(grupo[0])
		if rasgo == "color_ropa" and String(hoy["ropa"]) == "bata":
			continue  # siempre es clara
		_cuerpo.add_child(Tema.etiqueta(String(grupo[1]), 12, Tema.ORO, true))
		var fila := HFlowContainer.new()
		fila.name = "Fila_" + rasgo
		fila.add_theme_constant_override("h_separation", 5)
		fila.add_theme_constant_override("v_separation", 5)
		var valores: Array = CaraJugador.EXTRAS if rasgo == "extras" else CaraJugador.OPCIONES[rasgo]
		for k in range(valores.size()):
			var v: Variant = valores[k]
			var puesta: bool = (hoy["extras"] as Array).has(v) if rasgo == "extras" else hoy.get(rasgo) == v
			fila.add_child(_opcion(rasgo, v, Idioma.t(String(NOMBRES[rasgo][k])), puesta, k))
		_cuerpo.add_child(fila)


func _opcion(rasgo: String, valor: Variant, que: String, puesta: bool, k: int) -> Button:
	## Tu cara con esa opción puesta, en una carta chica; dorada si es la que llevas.
	var con := CaraJugador.completa(_rasgos())
	con[rasgo] = [valor] if rasgo == "extras" else valor
	var b := Button.new()
	b.name = "Op_%s_%d" % [rasgo, k]
	var r := retrato(nombre, con, 2 if CHICAS.has(rasgo) else 3, "torso" if rasgo in ["ropa", "color_ropa"] else "cara", "", edad)
	var mide := r.custom_minimum_size
	b.custom_minimum_size = Vector2.ONE * (58.0 if CHICAS.has(rasgo) else 78.0)
	r.position = ((b.custom_minimum_size - mide) * 0.5).round()
	b.accessibility_name = "%s. %s" % [que, Idioma.t("Elegida")] if puesta else que
	b.tooltip_text = que
	b.mouse_filter = Control.MOUSE_FILTER_PASS  # deslizar el dedo sobre las cartas mueve la hoja
	for e in ["normal", "hover", "pressed"]:
		b.add_theme_stylebox_override(e, Tema.caja(Color("#12395C") if e == "normal" else Tema.OCEANO, 11, Tema.ORO if puesta else Color("#5D6E80"), 3 if puesta else 1))
	b.add_theme_stylebox_override("focus", Tema.foco())
	b.clip_contents = true
	b.add_child(r)
	b.pressed.connect(func() -> void:
		var teclado := b.has_focus()
		elegir(rasgo, valor)
		if teclado:
			(_cuerpo.find_child("Op_%s_%d" % [rasgo, k], true, false) as Button).grab_focus())
	return b
