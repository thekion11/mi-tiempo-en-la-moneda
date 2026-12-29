class_name RecorridoCapa
extends Control
## Letreros de la inauguración de una línea, en 2D sobre RecorridoObra3D: nombre de cada estación cuando la línea llega (con sus
## combinaciones y el dibujo de sus baños), número de las líneas de Metro, nombre de las líneas del jugador ya abiertas, comunas,
## y arriba el título y abajo la ficha, sobre un fondo para que se lean encima de las líneas. Nunca se salen de la pantalla.

const MARGEN := 10.0
const TAM_ESTACION := 12
const TAM_COMBINA := 11
const TAM_COMUNA := 12
const TAM_CALLE := 10
const TAM_TITULO := 19
const TAM_SUBTITULO := 13
const TAM_FICHA := 12
const MARGEN_OBS := 7.0  # píxeles libres entre un nombre de calle y una línea o estación
const DIRECCIONES := 16  # lados que prueba una etiqueta alrededor de su estación (con 24 elegía lugares lejanos con conectores largos)
const CELDA_OBS := 48.0
const ESCALA_HORIZONTAL := 1.35  # en horizontal la pantalla lógica es de 1280 de ancho: letreros más grandes para que se lean
const TITULO_MIN := 14  # el título largo se achica hasta este tamaño y, si aún no cabe, va en dos líneas

var mapa: RecorridoObra3D
var _ocupado: Array[Rect2] = []
var colocados: Array[Dictionary] = []  # letreros dibujados en el último cuadro: {r: Rect2, tipo, texto} (tests/test_choques_recorrido.gd)
var aros: Array[Dictionary] = []  # aros de estaciones nuevas en pantalla: {c: Vector2, r: float}
var _nombres := RecorridoNombreLinea.new()  # nombres de líneas: sobre su línea, sin saltar
var velo := 1.0  # opacidad de todas las etiquetas de estación y de línea (0 mientras la cámara se aleja)
var guias: Array = []  # conectores [a, b] de las etiquetas de estación en el último cuadro: un nombre de línea no los cruza
var _antes := {}  # nombre de estación -> dónde quedó su etiqueta (respecto de la estación) en el cuadro anterior: no salta de lugar
var _obs := {}  # obstáculos en pantalla por celda de CELDA_OBS px: cada letrero mira solo las celdas que cubre
var _cubos := RecorridoCubos.new()  # proyecta solo los puntos de líneas que caen en la vista
var _holgura := 2.0  # píxeles que un letrero guarda de un punto de línea
var _dos_filas := {}  # nombre de estación -> si sus combinaciones iban en dos filas en el cuadro anterior
var _k := 1.0  # escala de los letreros
var _sz := Vector2.ZERO  # tamaño de la capa en las unidades de los letreros


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func _process(_d: float) -> void:
	queue_redraw()


func _local(p: Vector3) -> Vector2:
	var g := mapa.pantalla(p)
	return Vector2.INF if g == Vector2.INF else get_global_transform().affine_inverse() * g / _k


func _libre(r: Rect2) -> bool:
	for o in _ocupado:
		if o.intersects(r):
			return false
	return true


func _caja(r: Rect2, fondo: Color, borde: Color = Color.TRANSPARENT, radio := 5) -> void:
	var sb := StyleBoxFlat.new()
	sb.bg_color = fondo
	sb.set_corner_radius_all(radio)
	if borde.a > 0.0:
		sb.border_color = borde
		sb.border_width_left = 4
	draw_style_box(sb, r)


func _persona(pie: Vector2, falda: bool, c: Color) -> void:
	## Pictograma de baño: cabeza y cuerpo (con falda o sin ella), de 12 px de alto.
	draw_circle(pie + Vector2(0, -10.5), 2.1, c)
	if falda:
		draw_colored_polygon(PackedVector2Array([pie + Vector2(0, -8.0), pie + Vector2(-3.4, -2.0), pie + Vector2(3.4, -2.0)]), c)
		draw_rect(Rect2(pie + Vector2(-1.8, -2.0), Vector2(3.6, 2.0)), c)
	else:
		draw_rect(Rect2(pie + Vector2(-2.0, -8.0), Vector2(4.0, 8.0)), c)


func _icono_banos(r: Rect2, tipo: int) -> float:
	## 0, universales: mujer y hombre en un mismo recuadro (un baño para todos). 1, tradicionales: un recuadro para cada uno.
	## 2, postergados: nada. Devuelve el ancho usado.
	if tipo == 0:
		var rc := Rect2(r.position, Vector2(22.0, 16.0))
		_caja(rc, Tema.TINTA, Color.TRANSPARENT, 3)
		_persona(rc.position + Vector2(7.0, 14.5), true, Tema.CREMA)
		_persona(rc.position + Vector2(15.0, 14.5), false, Tema.CREMA)
		return rc.size.x
	var a := Rect2(r.position, Vector2(13.0, 16.0))
	var b := Rect2(r.position + Vector2(15.0, 0), Vector2(13.0, 16.0))
	_caja(a, Tema.TINTA, Color.TRANSPARENT, 3)
	_caja(b, Tema.TINTA, Color.TRANSPARENT, 3)
	_persona(a.position + Vector2(6.5, 14.5), true, Tema.CREMA)
	_persona(b.position + Vector2(6.5, 14.5), false, Tema.CREMA)
	return 28.0


func _draw() -> void:
	if mapa == null:
		return
	_ocupado.clear()
	colocados.clear()
	guias.clear()
	_nombres._nuevo_cuadro(self)  # cuánto avanzó la animación desde el cuadro anterior
	aros.clear()
	_k = ESCALA_HORIZONTAL if size.x > size.y else 1.0
	_sz = size / _k
	draw_set_transform(Vector2.ZERO, 0.0, Vector2(_k, _k))
	var f := get_theme_default_font()
	var alto_titulo := _titulo(f)
	var alto_ficha := _ficha(f) if mapa.mostrar_ficha else 0.0
	if mapa.mostrar_ficha:
		_norte(f, Vector2(_sz.x - MARGEN - 16.0, alto_titulo + 22.0))
	var zona := Rect2(MARGEN, alto_titulo + 4.0, _sz.x - 2.0 * MARGEN, _sz.y - alto_titulo - alto_ficha - 8.0)
	_obs.clear()  # líneas y estaciones en pantalla: un nombre de calle no se pone encima
	var cerca := _cubos.en_vista(mapa)
	_holgura = 1.0 + 2.0 * float(_cubos.paso)  # con puntos más ralos, cada letrero guarda más distancia de ellos
	for q: Vector3 in Array(cerca) + Array(mapa.get("_tren")).filter(func(v: Node3D) -> bool: return v.visible).map(func(v: Node3D) -> Vector3: return v.global_position):
		var o := _local(q)  # también los coches: el número de una línea no se pone encima del tren (noveno repaso)
		if o != Vector2.INF and zona.has_point(o):
			var c := Vector2i((o / CELDA_OBS).floor())
			if not _obs.has(c):
				_obs[c] = []  # Array y no PackedVector2Array: un arreglo empacado dentro de un diccionario se copiaría al agregar
			(_obs[c] as Array).append(o)
	for r in mapa.rotulos:  # primero todos los aros nuevos en pantalla: ninguna etiqueta se pone sobre el aro de otra estación
		var pr := _local(r["p"]) if r["visible"] and r["tipo"] == "estacion" else Vector2.INF
		if pr != Vector2.INF and zona.has_point(pr):
			aros.append({"c": pr, "r": _radio_en_pantalla(r, pr)})
	velo = RecorridoNombreLinea.velo(mapa)
	if velo <= 0.0:  # mientras la cámara se aleja, sin etiquetas: al volver buscan su lugar en la vista final, ya quieta
		_antes.clear()
		_nombres.estaciones.clear()
	for r in mapa.rotulos:
		if r["visible"] and r["tipo"] == "estacion" and velo > 0.0:
			_estacion(f, r, zona)
	for r in _nombres.orden(self, mapa.rotulos.filter(func(x: Dictionary) -> bool: return x["visible"] and x["tipo"] in ["linea", "previa"]), zona):
		_nombres.poner(self, f, r, zona, guias)
	if mapa.detalle_cercano:
		var nuevas := {}
		for r in mapa.rotulos:
			if r["tipo"] == "estacion" and r["visible"]:
				nuevas[r["texto"]] = true  # una combinación ya lleva el nombre de la estación existente (cuando la línea llega)
		for r in mapa.rotulos:
			if r["visible"] and r["tipo"] in ["existente", "lugar"] and not nuevas.has(r["texto"]):
				_detalle(f, r, zona)
	for r in mapa.rotulos:  # en la toma de la ciudad, sin calles: de tan lejos el nombre quedaba donde ya no se dibuja la calle
		if r["visible"] and r["tipo"] == "calle" and mapa.detalle_cercano:  # en la vista final sobran (salían repetidas)
			_calle(f, r, zona)
	for r in mapa.rotulos:
		if r["visible"] and r["tipo"] == "comuna":
			var p := _local(r["p"])
			var w := f.get_string_size(r["texto"], HORIZONTAL_ALIGNMENT_LEFT, -1, TAM_COMUNA).x
			var rc := Rect2(p - Vector2(w * 0.5, TAM_COMUNA), Vector2(w, TAM_COMUNA + 3))
			if p != Vector2.INF and zona.encloses(rc) and _libre(rc) and not _tapa(p - Vector2(0, TAM_COMUNA * 0.35), Vector2.RIGHT, w):
				draw_string(f, rc.position + Vector2(0, TAM_COMUNA), r["texto"], HORIZONTAL_ALIGNMENT_LEFT, -1, TAM_COMUNA, Color(Tema.GRIS_CLARO, 0.85))
				_ocupado.append(rc)


func _insignia(f: Font, pos: Vector2, texto: String, color: Color, alfa := 1.0) -> float:
	## Círculo (o píldora) del color de una línea con su número; devuelve el ancho usado.
	var w := maxf(f.get_string_size(texto, HORIZONTAL_ALIGNMENT_LEFT, -1, TAM_COMBINA).x, 9.0)
	var rc := Rect2(pos, Vector2(w + 9.0, 17.0))
	_caja(rc, Color(color, color.a * alfa), Color.TRANSPARENT, 9)
	var claro := color.get_luminance() > 0.55
	draw_string(f, pos + Vector2(4.5 + (w - f.get_string_size(texto, HORIZONTAL_ALIGNMENT_LEFT, -1, TAM_COMBINA).x) * 0.5, 13.0), texto,
			HORIZONTAL_ALIGNMENT_LEFT, -1, TAM_COMBINA, Color(Tema.TINTA if claro else Tema.TEXTO, alfa))
	return rc.size.x


func _buscar(p: Vector2, tam: Vector2, sep: float, rad: float, zona: Rect2, antes: Variant = null) -> Array:
	## El lugar de menos choques para una caja de tamaño tam junto a la estación en p: [rectángulo, puntos], INF si no hay ninguno.
	var mejor := INF
	var rc := Rect2(p, tam)
	if antes != null:  # si donde estaba sigue libre, se queda ahí sin buscar (y sin costo en ese cuadro)
		var c0 := Rect2(p + Vector2(antes), tam)
		c0.position = c0.position.clamp(zona.position, zona.end - c0.size)
		if not _toca_circulo(c0, p, rad) and _libre(c0) and (mapa.vista_quieta or _sobre_linea(c0) == 0 and (c0.get_center() - p).length() < rad + tam.x * 0.5 + 40.0) \
				and not aros.any(func(a: Dictionary) -> bool: return Vector2(a["c"]) != p and _toca_circulo(c0, a["c"], a["r"])):  # en la pausa final se queda aunque roce una línea
			return [c0, (c0.get_center() - p).length() * 0.05]
	for dist in [sep, sep + 16.0, sep + 36.0, sep + 64.0, sep + 100.0, sep + 150.0, sep + 210.0]:  # cerca primero; lejos, con conector
		for k in range(DIRECCIONES):
			var dir := Vector2.from_angle(TAU * float(k) / DIRECCIONES)
			var c := Rect2(p + dir * dist - Vector2(tam.x * (0.5 - 0.5 * signf(dir.x) * minf(1.0, absf(dir.x) * 2.0)),
					tam.y * (0.5 - 0.5 * signf(dir.y) * minf(1.0, absf(dir.y) * 2.0))), tam)
			c.position = c.position.clamp(zona.position, zona.end - c.size)
			if _toca_circulo(c, p, rad):  # al acercarse a un borde la caja se corre: nunca encima de su propia estación
				continue
			var otro_aro := aros.any(func(a: Dictionary) -> bool: return Vector2(a["c"]) != p and _toca_circulo(c, a["c"], a["r"]))
			var puntos: float = float(_sobre_linea(c)) * 20.0 + (400.0 if not _libre(c) or otro_aro else 0.0) + dist * 0.05  # otra etiqueta o aro, lo peor
			if antes != null:  # moverse de donde estaba cuesta: la etiqueta cambia de lado solo si gana algo claro
				puntos += 30.0 * minf(1.0, (c.position - p - Vector2(antes)).length() / 40.0)  # más que rozar una línea: no salta al alejarse
			if puntos < mejor:
				mejor = puntos
				rc = c
		if mejor < 20.0 and antes == null:  # sin pisar nada: no busca más lejos (con lugar anterior, sigue: puede volver a él)
			break
	return [rc, mejor]


func _filas(f: Font, combina: Array, ancho_max: float) -> Array:
	## Las insignias de combinación repartidas en filas de a lo más ancho_max píxeles.
	var filas: Array = []
	var fila: Array = []
	var ancho := 0.0
	for c in combina:
		var w := _ancho_insignia(f, String(c["texto"]))
		if not fila.is_empty() and ancho + w > ancho_max:
			filas.append(fila)
			fila = []
			ancho = 0.0
		fila.append(c)
		ancho += w
	if not fila.is_empty():
		filas.append(fila)
	return filas


func _ancho_filas(f: Font, filas: Array) -> float:
	## El ancho de la fila de insignias más ancha.
	var w := 0.0
	for fila in filas:
		var a := 0.0
		for c in fila:
			a += _ancho_insignia(f, String(c["texto"]))
		w = maxf(w, a)
	if not filas.is_empty():  # el rótulo COMBINACIÓN sobre las insignias, como en el video
		w = maxf(w, f.get_string_size(Idioma.t("COMBINACIÓN"), HORIZONTAL_ALIGNMENT_LEFT, -1, TAM_COMBINA - 2).x)
	return w


func _ancho_insignia(f: Font, texto: String) -> float:
	## Lo que ocupa una insignia de combinación con su espacio.
	return maxf(f.get_string_size(texto, HORIZONTAL_ALIGNMENT_LEFT, -1, TAM_COMBINA).x, 9.0) + 12.0


func _alto(filas: Array) -> float:
	## El alto de la caja de estación con el nombre y sus filas de insignias.
	return TAM_ESTACION + 9.0 + 20.0 * filas.size() + (13.0 if not filas.is_empty() else 0.0)  # + el rótulo COMBINACIÓN


func _estacion(f: Font, r: Dictionary, zona: Rect2) -> void:
	var p := _local(r["p"])
	if p == Vector2.INF or not zona.grow(30.0).has_point(p):  # una estación en el borde, a medio entrar, conserva su nombre
		return
	var texto: String = r["texto"]
	var vista_final := mapa.mostrar_ficha  # en la vista entera, solo el nombre: los aros ya dicen dónde combina y la ficha, los baños
	var combina: Array = [] if vista_final else r.get("combina", [])
	var con_banos := int(r.get("banos", -1)) in [0, 1] and not vista_final
	var ancho_nombre := f.get_string_size(texto, HORIZONTAL_ALIGNMENT_LEFT, -1, TAM_ESTACION).x
	var extra_banos := 34.0 if con_banos else 0.0
	var rad := _radio_en_pantalla(r, p)
	var sep := rad + 4.0
	var dos := bool(_dos_filas.get(texto, false)) and combina.size() > 1  # se queda con las filas que tenía, para no saltar
	var filas := _filas(f, combina, maxf(ancho_nombre, 60.0) if dos else INF)
	var h := _alto(filas)
	var rc := Rect2(p + Vector2(sep, -h * 0.5), Vector2(maxf(ancho_nombre, _ancho_filas(f, filas)) + 16.0 + extra_banos, h))
	rc.position = rc.position.clamp(zona.position, zona.end - rc.size)
	var hallado := _buscar(p, rc.size, sep, rad, zona, _antes.get(texto))
	if float(hallado[1]) >= 20.0 and combina.size() > 1:  # sin lugar libre: prueba la otra forma (una fila o dos, más angosta)
		var angostas := _filas(f, combina, INF if dos else maxf(ancho_nombre, 60.0))
		var h2 := _alto(angostas)
		var t2 := Vector2(maxf(ancho_nombre, _ancho_filas(f, angostas)) + 16.0 + extra_banos, h2)
		var otro := _buscar(p, t2, sep, rad, zona, _antes.get(texto))
		if float(otro[1]) < float(hallado[1]):
			hallado = otro
			filas = angostas
			h = h2
			dos = not dos
	if float(hallado[1]) >= 20.0 and (not filas.is_empty() or con_banos):  # tampoco cabe: solo el nombre, sin insignias ni baños
		var solo := _buscar(p, Vector2(ancho_nombre + 16.0, _alto([])), sep, rad, zona, _antes.get(texto))
		if float(solo[1]) < float(hallado[1]):
			hallado = solo
			filas = []
			h = _alto([])
			con_banos = false
	var mejor: float = hallado[1]
	if not zona.has_point(p) and mejor >= 20.0:  # a medio entrar, solo si cabe limpio
		return
	if mejor < INF:
		rc = hallado[0]
	else:  # el aro llena casi la pantalla (muy de cerca): al lado de él con más espacio, aunque quede en parte fuera
		rc.position = p + (Vector2(sep, -h * 0.5) if p.x < zona.get_center().x else Vector2(-sep - rc.size.x, -h * 0.5))
		rc.position.y = clampf(rc.position.y, zona.position.y, zona.end.y - h)
	var a := _nombres.alfa_estacion(texto, rc.position - p, _antes) * velo
	if a <= 0.0:
		_ocupado.append(Rect2(p - Vector2(rad, rad), Vector2(rad, rad) * 2.0))
		return
	var ancla := rc.position + Vector2(0 if rc.position.x > p.x else rc.size.x, h * 0.5)
	if p.distance_to(ancla) > rad + 6.0:  # el conector parte en el borde del círculo, no en su centro
		draw_line(p + (ancla - p).normalized() * rad, ancla, Color(Tema.TINTA, 0.5 * a), 1.0)
		guias.append([p + (ancla - p).normalized() * rad, ancla])
	_ocupado.append(Rect2(p - Vector2(rad, rad), Vector2(rad, rad) * 2.0))  # ni una calle ni otra estación encima del aro nuevo
	colocados.append({"r": rc, "tipo": "estacion", "texto": texto, "c": p, "rad": rad})
	_antes[texto] = rc.position - p
	_dos_filas[texto] = dos
	_caja(rc, Color(Tema.CREMA, 0.95 * a), Color(r["color"], a))
	draw_string(f, rc.position + Vector2(9, TAM_ESTACION + 3), texto, HORIZONTAL_ALIGNMENT_LEFT, -1, TAM_ESTACION, Color(Tema.TINTA, a))
	if not filas.is_empty():
		draw_string(f, rc.position + Vector2(9, TAM_ESTACION + 17), Idioma.t("COMBINACIÓN"), HORIZONTAL_ALIGNMENT_LEFT, -1, TAM_COMBINA - 2, Color(Tema.GRIS_CLARO, a))
	for i in range(filas.size()):
		var x := rc.position.x + 9.0
		for c in filas[i]:
			x += _insignia(f, Vector2(x, rc.position.y + TAM_ESTACION + 20.0 + 20.0 * i), String(c["texto"]), c["color"], a) + 3.0
	if con_banos:
		_icono_banos(Rect2(rc.end.x - 32.0, rc.position.y + 3.0, 28.0, 16.0), int(r["banos"]))
	_ocupado.append(rc)


func _calle(f: Font, r: Dictionary, zona: Rect2) -> void:
	## Nombre de una avenida escrito a lo largo de ella, siempre legible (nunca cabeza abajo), donde no tape otro letrero, una línea
	## ni una estación: prueba en su punto y corriéndolo a lo largo de la calle; si no cabe en ninguno, no se escribe.
	var p0 := _local(r["p"])
	var q := _local(r["q"])
	if p0 == Vector2.INF or q == Vector2.INF:
		return
	var ang := (q - p0).angle()
	if ang > PI * 0.5:
		ang -= PI
	elif ang < -PI * 0.5:
		ang += PI
	var texto: String = r["texto"]
	var w := f.get_string_size(texto, HORIZONTAL_ALIGNMENT_LEFT, -1, TAM_CALLE).x
	var eje := Vector2.from_angle(ang)
	for corrido in [0.0, 0.7, -0.7, 1.4, -1.4]:
		var p: Vector2 = p0 + eje * w * corrido
		var caja := Rect2(p, Vector2.ZERO).expand(p + eje * w * 0.5 + Vector2(0, TAM_CALLE)).expand(p - eje * w * 0.5 - Vector2(0, TAM_CALLE))
		if not zona.encloses(caja) or not _libre(caja) or _tapa(p, eje, w):
			continue
		draw_set_transform(p * _k, ang, Vector2(_k, _k))
		draw_string_outline(f, Vector2(-w * 0.5, TAM_CALLE * 0.35), texto, HORIZONTAL_ALIGNMENT_LEFT, -1, TAM_CALLE, 4, Color(Tema.CREMA, 0.9))
		draw_string(f, Vector2(-w * 0.5, TAM_CALLE * 0.35), texto, HORIZONTAL_ALIGNMENT_LEFT, -1, TAM_CALLE, Tema.GRIS_CLARO)
		draw_set_transform(Vector2.ZERO, 0.0, Vector2(_k, _k))
		_ocupado.append(caja)
		colocados.append({"r": caja, "tipo": "calle", "texto": texto, "p": p, "eje": eje, "w": w})
		return


func _detalle(f: Font, r: Dictionary, zona: Rect2) -> void:
	## Nombre de una estación existente (al lado de su punto) o de un lugar (centrado), chico y gris, si cabe sin tapar nada.
	var p := _local(r["p"])
	if p == Vector2.INF:
		return
	var texto := String(r["texto"])
	var es_lugar: bool = r["tipo"] == "lugar"
	var tam := TAM_CALLE if es_lugar else TAM_CALLE + 1
	var w := f.get_string_size(texto, HORIZONTAL_ALIGNMENT_LEFT, -1, tam).x
	var rc := Rect2(p + (Vector2(-w * 0.5, -tam * 0.5) if es_lugar else Vector2(8, -tam * 0.5)), Vector2(w, tam + 2))
	if not zona.encloses(rc) or not _libre(rc) or _tapa(rc.get_center(), Vector2.RIGHT, w):  # tampoco el nombre de una estación existente sobre una línea
		return
	var color := Color(Tema.GRIS_CLARO, 0.9) if es_lugar else Tema.TINTA
	draw_string_outline(f, rc.position + Vector2(0, tam), texto, HORIZONTAL_ALIGNMENT_LEFT, -1, tam, 4, Color(Tema.CREMA, 0.9))
	draw_string(f, rc.position + Vector2(0, tam), texto, HORIZONTAL_ALIGNMENT_LEFT, -1, tam, color)
	_ocupado.append(rc)
	colocados.append({"r": rc, "tipo": String(r["tipo"]), "texto": texto})


func _sobre_linea(r: Rect2) -> int:
	## Cuántos puntos de líneas o estaciones en pantalla tapa la caja (la línea nueva va cada ~50 m: pesa más que las demás).
	var n := 0
	var c0 := Vector2i((r.position / CELDA_OBS).floor())
	var c1 := Vector2i((r.end / CELDA_OBS).floor())
	for cx in range(c0.x, c1.x + 1):
		for cy in range(c0.y, c1.y + 1):
			for o in _obs.get(Vector2i(cx, cy), []):
				if r.grow(_holgura).has_point(o):
					n += 1
	return n


func _radio_en_pantalla(r: Dictionary, p: Vector2) -> float:
	## Radio en píxeles del aro de la estación: de cerca mide decenas de píxeles y la etiqueta debe quedar fuera de él.
	var rad := 6.0
	var m := float(r.get("radio", 0.0)) * mapa.grosor.actual  # el aro se ensancha de lejos con las líneas
	for off in [Vector3(m, 0, 0), Vector3(-m, 0, 0), Vector3(0, 0, m), Vector3(0, 0, -m)]:
		var q := _local(Vector3(r["p"]) + off)
		if q != Vector2.INF:
			rad = maxf(rad, q.distance_to(p))
	return rad


static func _toca_circulo(c: Rect2, centro: Vector2, radio: float) -> bool:
	var cerca := centro.clamp(c.position, c.end)
	return cerca.distance_to(centro) < radio + 2.0


func _tapa(p: Vector2, eje: Vector2, w: float) -> bool:
	## ¿El letrero girado (centro p, largo w a lo largo de eje) cae sobre una línea o una estación?
	var normal := Vector2(-eje.y, eje.x)
	var medio := w * 0.5 + MARGEN_OBS + _holgura - 2.0
	var grueso := TAM_CALLE * 0.7 + MARGEN_OBS + _holgura - 2.0
	var r := medio + grueso  # radio que cubre el letrero girado
	var c0 := Vector2i(((p - Vector2(r, r)) / CELDA_OBS).floor())
	var c1 := Vector2i(((p + Vector2(r, r)) / CELDA_OBS).floor())
	for cx in range(c0.x, c1.x + 1):
		for cy in range(c0.y, c1.y + 1):
			for o in _obs.get(Vector2i(cx, cy), []):
				var d: Vector2 = o - p
				if absf(d.dot(eje)) < medio and absf(d.dot(normal)) < grueso:
					return true
	return false


func _titulo(f: Font) -> float:
	var ancho := _sz.x - 2.0 * MARGEN - 20.0
	var tam := TAM_TITULO
	while tam > TITULO_MIN and f.get_string_size(mapa.titulo, HORIZONTAL_ALIGNMENT_LEFT, -1, tam).x > ancho:
		tam -= 1
	var lineas := 1 if f.get_string_size(mapa.titulo, HORIZONTAL_ALIGNMENT_LEFT, -1, tam).x <= ancho else 2
	var alto_t := tam * lineas + 3.0 * (lineas - 1)
	var h := 16.0 + alto_t + (TAM_SUBTITULO + 6.0 if mapa.subtitulo != "" else 0.0)
	var rc := Rect2(MARGEN, MARGEN, _sz.x - 2.0 * MARGEN, h)
	_caja(rc, Color(Tema.CREMA, 0.94), mapa.color_linea)
	draw_multiline_string(f, rc.position + Vector2(12, 8 + tam), mapa.titulo, HORIZONTAL_ALIGNMENT_LEFT, ancho, tam, 2, Tema.TINTA)
	if mapa.subtitulo != "":
		draw_string(f, rc.position + Vector2(12, 12 + alto_t + TAM_SUBTITULO), mapa.subtitulo, HORIZONTAL_ALIGNMENT_LEFT, ancho, TAM_SUBTITULO, Tema.GRIS_CLARO)
	_ocupado.append(rc)
	return rc.end.y


func _ficha(f: Font) -> float:
	if mapa.ficha.is_empty():
		return 0.0
	var h := 14.0 + mapa.ficha.size() * (TAM_FICHA + 6.0)
	var rc := Rect2(MARGEN, _sz.y - MARGEN - h, _sz.x - 2.0 * MARGEN, h)
	var sube := smoothstep(0.0, 1.0, (float(mapa.get("_t")) - RecorridoObra3D.T_SALIDA - 0.04) / 0.035)  # entra desde abajo, no de golpe
	var alto_final := _sz.y - rc.position.y + MARGEN
	rc.position.y += (1.0 - sube) * (h + MARGEN + 4.0)
	_caja(rc, Color(Tema.CREMA, 0.94), mapa.color_linea)  # como el título: se lee encima de las líneas (quinto repaso)
	for i in range(mapa.ficha.size()):
		var y := rc.position.y + 8.0 + TAM_FICHA + i * (TAM_FICHA + 6.0)
		var x := rc.position.x + 12.0
		if i == mapa.ficha.size() - 1 and mapa.banos in [0, 1]:
			x += _icono_banos(Rect2(x, y - TAM_FICHA - 1.0, 28.0, 16.0), mapa.banos) + 6.0
		draw_string(f, Vector2(x, y), mapa.ficha[i], HORIZONTAL_ALIGNMENT_LEFT, rc.end.x - x - 8.0, TAM_FICHA, Tema.TINTA)
	_ocupado.append(rc)
	return alto_final


func _norte(f: Font, c: Vector2) -> void:
	## Flecha del norte en la vista final, que puede ir girada (RecorridoCamara.encuadre_eje, sexto repaso).
	var m: Vector3 = mapa.get("_vista_final_mira")
	var a := _local(m)
	var b := _local(m + Vector3(0, 0, -5.0))  # el norte del mapa es -z
	if a == Vector2.INF or b == Vector2.INF or a.distance_to(b) < 0.01:
		return
	var d := (b - a).normalized()
	draw_circle(c, 13.0, Color(Tema.CREMA, 0.94))
	draw_colored_polygon(PackedVector2Array([c + d * 10.0, c - d * 6.0 + d.orthogonal() * 5.0, c - d * 3.0, c - d * 6.0 - d.orthogonal() * 5.0]), Tema.TINTA)
	draw_string(f, c + d * 21.0 + Vector2(-4.0, 4.0), "N", HORIZONTAL_ALIGNMENT_LEFT, -1, 11, Tema.TINTA)
