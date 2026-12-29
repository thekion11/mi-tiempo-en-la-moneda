class_name UrbanoRotulos
extends RefCounted
## Rótulos del mapa urbano en coordenadas de pantalla (tamaño fijo con cualquier zoom): nombres de estaciones y lugares,
## fichas numeradas en los terminales de Metro y flechas donde una línea continúa fuera del mapa.


const CELDA := 4.0  # lado (px) de la grilla de ocupación de las líneas y estaciones de Metro
const DESPLAZAMIENTOS := [Vector2(7, 0), Vector2(-7, 0), Vector2(0, -13), Vector2(0, 13), Vector2(7, -11), Vector2(7, 11), Vector2(-7, -11), Vector2(-7, 11)]


static var _grilla_clave := ""
static var _grilla: Dictionary = {}


static func grilla_metro(c: Dictionary, tam: Vector2, zoom: float, pan: Vector2) -> Dictionary:
	## Celdas de pantalla que tocan una línea visible de Metro (con un margen de una celda) o una estación dibujada.
	## Las etiquetas no se ponen encima: en el teléfono sin zoom los nombres tapaban las líneas, las estaciones y las fichas.
	## Se guarda la última (misma vista, mismas líneas): redibujar sin moverse no la recalcula.
	var clave := "%s|%.4f|%.1f,%.1f|%s|%d|%s" % [tam, zoom, pan.x, pan.y, str(UrbanoBase.ocultas.keys()), hash(UrbanoBase.propias), c["_tam"]]
	if clave == _grilla_clave:
		return _grilla
	var w := ceili(tam.x / CELDA) + 1
	var h := ceili(tam.y / CELDA) + 1
	var b: Array[int] = []  # Array (por referencia): _marcar escribe en el mismo arreglo
	b.resize(w * h)
	b.fill(0)
	var g := {"w": w, "h": h, "b": b}
	var trazos: Array = []
	for l in c["metro"]:
		if not UrbanoBase.ocultas.has(l["id"]):
			trazos.append_array(l["vias"])
	for pl in UrbanoBase._propias_px(c):
		trazos.append(pl["pts"])
	for via in trazos:  # una muestra cada CELDA px a lo largo del trazado (los arcos redondeados tienen tramos de 1-2 px)
		var pts: PackedVector2Array = via
		if pts.is_empty():
			continue
		var ult := pts[0] * zoom + pan
		_marcar(g, ult, 1)
		for k in range(1, pts.size()):
			var q := pts[k] * zoom + pan
			var largo := ult.distance_to(q)
			if largo < CELDA:
				continue
			var n := ceili(largo / CELDA)
			for t in range(1, n + 1):
				_marcar(g, ult.lerp(q, float(t) / float(n)), 1)
			ult = q
		_marcar(g, pts[pts.size() - 1] * zoom + pan, 1)
	var intermedias := UrbanoBase.intermedias_visibles(c["_tam"], c["_margen"], zoom)
	for i in range(c["estaciones"].size()):
		var lineas: Array = c["est_lineas"][i]
		if lineas.size() > 1 or intermedias:
			_marcar(g, (c["estaciones"][i] as Vector2) * zoom + pan, 2 if lineas.size() > 1 else 1)
	_grilla_clave = clave
	_grilla = g
	return g


static func _marcar(g: Dictionary, p: Vector2, radio: int) -> void:
	## Marca con 2 el núcleo (la línea o el punto, radio-1 celdas) y con 1 el margen alrededor (radio celdas).
	var w: int = g["w"]
	var h: int = g["h"]
	var cx := floori(p.x / CELDA)
	var cy := floori(p.y / CELDA)
	if cx < -radio or cy < -radio or cx > w + radio or cy > h + radio:
		return
	var b: Array[int] = g["b"]
	for y in range(maxi(0, cy - radio), mini(h, cy + radio + 1)):
		for x in range(maxi(0, cx - radio), mini(w, cx + radio + 1)):
			var nucleo := absi(x - cx) < radio and absi(y - cy) < radio
			b[y * w + x] = 2 if nucleo else maxi(b[y * w + x], 1)


static func libre(g: Dictionary, caja: Rect2, tope: int = 1) -> bool:
	## true si ninguna celda de la caja llega a `tope`: con 1 la caja no toca líneas, estaciones ni su margen (lugares);
	## con 2 puede rozar el margen pero no la línea ni el punto (nombres de estaciones, que van pegados a su punto).
	var w: int = g["w"]
	var h: int = g["h"]
	var b: Array[int] = g["b"]
	for y in range(maxi(0, floori(caja.position.y / CELDA)), mini(h, floori(caja.end.y / CELDA) + 1)):
		for x in range(maxi(0, floori(caja.position.x / CELDA)), mini(w, floori(caja.end.x / CELDA) + 1)):
			if b[y * w + x] >= tope:
				return false
	return true


static func etiquetas(ci: CanvasItem, tam: Vector2, margen: Vector2, zoom: float, pan: Vector2, reservados: Array[Rect2] = []) -> Array[Rect2]:
	## Nombres en coordenadas de pantalla (tamaño fijo con cualquier zoom), sin pisarse, sin salir del mapa y sin tapar
	## líneas, estaciones, fichas ni controles (ver grilla_metro). Prioridad: combinaciones de Metro (desde zoom 1,5),
	## lugares conocidos y, con mucho zoom, todas las estaciones. Un nombre que no cabe en ninguna de sus ocho posiciones
	## no se dibuja (tampoco su punto). Devuelve las cajas de los nombres dibujados (las pruebas revisan que no se pisen).
	var c := UrbanoBase.preparar(tam, margen)
	var f := Tema.fuente_texto(700)
	var ocupados: Array[Rect2] = reservados.duplicate()
	var dibujadas: Array[Rect2] = []
	var g := grilla_metro(c, tam, zoom, pan)
	var cand: Array = []  # [prioridad, posición local, texto, es_lugar]
	for i in range(c["estaciones"].size()):
		var lineas: Array = c["est_lineas"][i]
		var visibles := 0
		for lid in lineas:
			if not UrbanoBase.ocultas.has(lid):
				visibles += 1
		if visibles == 0:
			continue
		if lineas.size() > 1 and zoom >= 1.5:
			cand.append([0, c["estaciones"][i], c["est_nombres"][i], false])
		elif zoom >= 3.0:
			cand.append([2, c["estaciones"][i], c["est_nombres"][i], false])
	if zoom >= 2.0:  # estaciones de las líneas del jugador, con los nombres que eligió
		for pl in UrbanoBase._propias_px(c):
			for i in range(pl["est"].size()):
				if i < pl["nombres"].size():
					cand.append([1, pl["est"][i], String(pl["nombres"][i]), false])
	var nombres_est := {}
	for i in range(c["estaciones"].size()):
		nombres_est[String(c["est_nombres"][i])] = true
	for l in UrbanoBase.datos().get("lugares", []):
		if nombres_est.has(String(l["n"])) and zoom >= 1.5:
			continue  # ya se rotula como estación
		cand.append([1, UrbanoBase.a_px(l["p"], tam, margen), String(l["n"]).replace("Parque Metropolitano de Santiago", "Parque Metropolitano"), true])
	cand.sort_custom(func(a: Array, b: Array) -> bool: return int(a[0]) < int(b[0]))
	for k in cand:
		var p: Vector2 = k[1] * zoom + pan
		if p.x < 0.0 or p.y < 0.0 or p.x > tam.x or p.y > tam.y:
			continue
		if bool(k[3]) and not libre(g, Rect2(p - Vector2(3, 3), Vector2(6, 6)), 2):
			continue  # el punto rojo de un lugar quedaría sobre una línea o una estación: se confundiría con ellas
		var txt: String = Idioma.t(k[2])
		var ancho := f.get_string_size(txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 10).x
		for d0 in DESPLAZAMIENTOS:
			var desp: Vector2 = d0 * (1.0 if bool(k[3]) else 1.4)  # el nombre de una estación se aparta de su punto (más grande)
			if desp.x < 0.0:
				desp.x -= ancho
			elif is_zero_approx(desp.x):
				desp.x = -ancho * 0.5
			var caja := Rect2(p.x + desp.x - 2.0, p.y + desp.y - 8.0, ancho + 4.0, 14.0)
			if caja.position.x < 2.0 or caja.end.x > tam.x - 2.0 or caja.position.y < 2.0 or caja.end.y > tam.y - 2.0:
				continue
			if not libre(g, caja, 1 if bool(k[3]) else 2):
				continue
			var choca := false
			for r in ocupados:
				if r.intersects(caja):
					choca = true
					break
			if choca:
				continue
			ocupados.append(caja)
			dibujadas.append(caja)
			if bool(k[3]):
				ci.draw_circle(p, 3.0, Tema.ROJO)
			var o := Vector2(p.x + desp.x, p.y + desp.y + 3.5)
			ci.draw_string_outline(f, o, txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 10, 4, Color(0.94, 0.92, 0.87, 0.95))
			ci.draw_string(f, o, txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 10, Tema.TINTA)
			break
	return dibujadas


static func fichas(ci: CanvasItem, tam: Vector2, margen: Vector2, zoom: float, pan: Vector2, evitar: Array[Rect2] = []) -> Array[Rect2]:
	## Fichas numeradas en los terminales y flechas donde la línea continúa fuera del mapa, en coordenadas de pantalla
	## (tamaño fijo con cualquier zoom). Devuelve los rectángulos ocupados para que las etiquetas no los pisen.
	var usados: Array[Rect2] = []
	var c := UrbanoBase.preparar(tam, margen)
	var f := Tema.fuente_titulo()
	for l in c["metro"]:
		if UrbanoBase.ocultas.has(l["id"]):
			continue
		var tinta: Color = UrbanoBase.tinta_sobre(String(l["id"]))
		for cb in l["cabos"]:
			var p: Vector2 = Vector2(cb["p"]) * zoom + pan
			if p.x < -12.0 or p.y < -12.0 or p.x > tam.x + 12.0 or p.y > tam.y + 12.0:
				continue
			if cb["sigue"]:  # la línea continúa fuera de la ventana del mapa: flecha en el borde
				var d: Vector2 = cb["d"]
				var n := Vector2(-d.y, d.x)
				var pt := p + d * 16.0
				ci.draw_colored_polygon(PackedVector2Array([pt + d * 8.0, pt + n * 6.0, pt - n * 6.0]), Color(1, 1, 1, 0.9))
				ci.draw_colored_polygon(PackedVector2Array([pt + d * 6.0, pt + n * 4.2, pt - n * 4.2]), l["color"])
			else:  # terminal dentro del mapa: ficha con el número de la línea
				var q := _sin_choque(p, cb["d"], tam, usados + evitar)
				if q.distance_to(p) > 1.0:  # corrida para no tapar otra ficha: un trazo corto la une a su terminal
					ci.draw_line(p, q, l["color"], 2.0, true)
				ci.draw_circle(q, 10.0, Color.WHITE)
				ci.draw_circle(q, 8.4, l["color"])
				ci.draw_string(f, q + Vector2(-8, 4.2), Idioma.t(UrbanoBase.nombre_corto(l["id"])), HORIZONTAL_ALIGNMENT_CENTER, 16.0, 10, tinta)
				usados.append(Rect2(q - Vector2(11, 11), Vector2(22, 22)))
	for pl in UrbanoBase._propias_px(c):
		var pts2: PackedVector2Array = pl["pts"]
		for q in ([pts2[0], pts2[pts2.size() - 1]] if pts2.size() >= 2 else []):
			var p2: Vector2 = q * zoom + pan
			if p2.x < -12.0 or p2.y < -12.0 or p2.x > tam.x + 12.0 or p2.y > tam.y + 12.0:
				continue
			var q2 := _sin_choque(p2, Vector2.ZERO, tam, usados + evitar)
			ci.draw_circle(q2, 10.0, Color.WHITE)
			ci.draw_circle(q2, 8.4, UrbanoBase.color_propia(pl))
			ci.draw_string(f, q2 + Vector2(-8, 4.2), Idioma.t(String(pl["id"])), HORIZONTAL_ALIGNMENT_CENTER, 16.0, 10, UrbanoBase.tinta_sobre(String(pl["id"])))
			usados.append(Rect2(q2 - Vector2(11, 11), Vector2(22, 22)))
	return usados


static func _sin_choque(p: Vector2, hacia: Vector2, tam: Vector2, usados: Array[Rect2]) -> Vector2:
	## Posición de una ficha de 22 px: dentro del mapa y, si pisa otra ficha o un control, corrida en pasos de 12 px: primero
	## hacia afuera de la línea, luego a un lado y al otro, y por último hacia adentro. En el teléfono las fichas de 4A y 5,
	## o de 4, 6 y 8, quedaban una sobre otra.
	var dir := hacia.normalized() if hacia.length() > 0.01 else Vector2(0, 1)
	var lado := Vector2(-dir.y, dir.x)
	var pasos: Array[Vector2] = [Vector2.ZERO, dir, dir * 2.0, dir * 3.0]
	for k in range(1, 5):
		pasos.append_array([lado * float(k), -lado * float(k), (dir + lado) * float(k), (dir - lado) * float(k)])
	pasos.append_array([-dir, -dir * 2.0, -dir * 3.0])
	var primera := Vector2.INF
	for paso in pasos:
		var cand := p + paso * 12.0
		cand = Vector2(clampf(cand.x, 12.0, tam.x - 12.0), clampf(cand.y, 12.0, tam.y - 12.0))
		if primera == Vector2.INF:
			primera = cand
		var caja := Rect2(cand - Vector2(11, 11), Vector2(22, 22))
		var choca := false
		for r in usados:
			if r.intersects(caja):
				choca = true
				break
		if not choca:
			return cand
	return primera
