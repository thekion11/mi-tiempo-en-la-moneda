class_name PremiosVisuales
extends RefCounted
## Premios visuales por logros (registro de pendientes n.º 54; dueño, 29-dic-2026: «esas 68 tambien agregalas»): el marco dorado, la banda
## con borde celeste y el fondo estrellado estaban escritos y nadie podía verlos. Se ganan con los logros de la colección (Coleccion) y se
## ven en tu retrato: la ficha del personaje y la hoja «Finales y logros», donde cada uno se puede quitar o volver a poner.
## Solo presentación: no entra al guardado ni a la huella. Umbrales en data/premios_visuales.json.

const RUTA := "res://data/premios_visuales.json"
const ESTRELLAS := [Vector2i(2, 3), Vector2i(6, 1), Vector2i(27, 2), Vector2i(29, 7), Vector2i(3, 10), Vector2i(1, 17), Vector2i(30, 14), Vector2i(26, 11), Vector2i(4, 23), Vector2i(29, 21), Vector2i(12, 2), Vector2i(21, 1)]
const BANDA_DESDE := 29  # primera fila de la banda en la cuadrícula (RostroAccesorios, «banda»)
const BANDA_COLUMNA := 5
const ANCHO := 92.0  # de cada carta, con letra normal

static var _puestos: Variant = null  # {id: true} de los ganados y no quitados; null = hay que leerlos


static func catalogo() -> Array:
	var d: Variant = Datos.leer_json(RUTA)
	return d["premios"] if d is Dictionary else []


static func lista() -> Array[Dictionary]:
	## [{id, nombre, texto, logros, llevas, ganado, puesto}], en el orden en que se ganan.
	var c := Coleccion.cargar()
	var n: int = (c["logros"] as Dictionary).size()
	var res: Array[Dictionary] = []
	for p: Dictionary in catalogo():
		var ok := n >= int(p["logros"])
		res.append(p.merged({"llevas": mini(n, int(p["logros"])), "ganado": ok, "puesto": ok and not (c["quitados"] as Dictionary).has(String(p["id"]))}))
	return res


static func recien(antes: int, ahora: int) -> Array[String]:
	## Nombres de los que se ganan al pasar de `antes` a `ahora` logros: van en «Nuevo en tu colección».
	var r: Array[String] = []
	for p: Dictionary in catalogo():
		if antes < int(p["logros"]) and ahora >= int(p["logros"]):
			r.append(Idioma.t(String(p["nombre"])))
	return r


static func puestos() -> Dictionary:
	## Los que hoy se ven en tu retrato: {id: true}.
	if _puestos == null:
		_puestos = {}
		for p in lista():
			if bool(p["puesto"]):
				_puestos[String(p["id"])] = true
	return _puestos


static func olvidar() -> void:
	## La colección cambió: se vuelve a leer la próxima vez.
	_puestos = null


static func poner(id: String, si: bool) -> void:
	## Quita un premio ganado de tu retrato, o lo vuelve a poner.
	Coleccion.quitar_premio(id, not si)


static func bajo(lienzo: CanvasItem, area: Rect2, lado: float, p: Dictionary) -> void:
	## Lo que va detrás del retrato: el cielo con estrellas.
	if not p.has("fondo_estrellado"):
		return
	lienzo.draw_rect(area, Tema.OCEANO)
	for i in ESTRELLAS.size():
		var pos := area.position + Vector2(ESTRELLAS[i]) * lado
		if area.has_point(pos + Vector2(lado, lado)):
			lienzo.draw_rect(Rect2(pos, Vector2(lado, lado)), Tema.CREMA if i % 3 != 0 else Tema.CELESTE)


static func sobre(lienzo: CanvasItem, area: Rect2, lado: float, p: Dictionary) -> void:
	## Lo que va encima: el marco dorado, con las esquinas marcadas.
	if not p.has("marco_dorado"):
		return
	var g := maxf(2.0, lado * 0.75)
	lienzo.draw_rect(area.grow(-g * 0.5), Tema.ORO, false, g)
	for e: Vector2 in [Vector2.ZERO, Vector2(1, 0), Vector2(0, 1), Vector2.ONE]:
		lienzo.draw_rect(Rect2(area.position + (area.size - Vector2.ONE * g * 2.5) * e, Vector2.ONE * g * 2.5), Tema.ORO)


static func ribete(lienzo: CanvasItem, rejilla: Array[PackedInt32Array], recorte: Rect2i, origen: Vector2, lado: float) -> void:
	## El borde celeste de la banda presidencial: una celda a cada lado, solo sobre la ropa.
	for f in range(BANDA_DESDE, mini(rejilla.size(), recorte.end.y)):
		var c := BANDA_COLUMNA + (f - BANDA_DESDE) * 2
		for col: int in [c, c + 5]:
			if col >= recorte.position.x and col < recorte.end.x and rejilla[f][col] != 0:
				lienzo.draw_rect(Rect2(origen + Vector2(col - recorte.position.x, f - recorte.position.y) * lado, Vector2(lado, lado)), Tema.CELESTE)


static func seccion(al_cambiar: Callable) -> Control:
	## «Premios para tu retrato»: tres cartas con tu cara y el premio puesto; las ganadas se tocan para usarlas o quitarlas.
	var col := FilasUI.col(6)
	col.name = "PremiosVisuales"
	var l := lista()
	col.add_child(FilasUI.titulo(Idioma.t("Premios para tu retrato: %d de %d") % [l.filter(func(p: Dictionary) -> bool: return p["ganado"]).size(), l.size()]))
	var fila := HFlowContainer.new()  # con letra grande bajan a otra fila en vez de cortar palabras
	fila.add_theme_constant_override("h_separation", 6)
	fila.add_theme_constant_override("v_separation", 6)
	for p in l:
		fila.add_child(_carta(p, al_cambiar))
	col.add_child(fila)
	return col


static func _carta(p: Dictionary, al_cambiar: Callable) -> Control:
	var ok := bool(p["ganado"])
	var v := FilasUI.col(4)
	var cara := PersonajePixel.new()
	cara.id = "jugador"
	cara.rol = "presidente"
	cara.escala = 2
	cara.animado = false
	cara.premios = {String(p["id"]): true}
	cara.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	cara.modulate = Color.WHITE if ok else Color(1, 1, 1, 0.45)
	v.add_child(cara)
	var nom := Tema.etiqueta(Idioma.t(String(p["nombre"])), 12, Tema.ORO if ok else Tema.TEXTO_SUAVE, true)
	nom.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(nom)
	var que := Tema.etiqueta(Idioma.t(String(p["texto"])), 11, Tema.TEXTO_SUAVE)
	que.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	que.size_flags_vertical = Control.SIZE_EXPAND_FILL  # los botones de las tres quedan a la misma altura
	v.add_child(que)
	if ok:
		var b := Tema.boton_secundario("Quitar" if bool(p["puesto"]) else "Usar", Tema.ORO, Tema.TACTIL)
		b.name = "Premio_" + String(p["id"])
		b.pressed.connect(func() -> void:
			poner(String(p["id"]), not bool(p["puesto"]))
			al_cambiar.call())
		v.add_child(b)
	else:
		var falta := Tema.etiqueta(Idioma.t("%d de %d logros") % [int(p["llevas"]), int(p["logros"])], 11, Tema.TEXTO_SUAVE)
		falta.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		v.add_child(falta)
	var t := FilasUI.tarjeta(v, FilasUI.HONDO if ok else Tema.OCEANO, Tema.ORO if bool(p["puesto"]) else Color(0, 0, 0, 0))
	t.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	t.custom_minimum_size.x = ANCHO * Ajustes.escala_texto()
	return t
