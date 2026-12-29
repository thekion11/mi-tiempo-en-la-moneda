class_name PanelNacion
extends Control
## "Chile por regiones": mapa con aprobación por región y lista con líneas guía, como en la maqueta.

const PASO_DOS_LINEAS := 26.0  # con menos alto por región, el nombre y su aprobación no caben en dos líneas

var _mapa: MapaChile
var _lista: Control
var _filas: Array[Dictionary] = []


func configurar(geo: Dictionary, regiones: Array, aprobacion: Dictionary, obras: Dictionary, avance_obras: Dictionary = {}) -> void:
	_mapa = MapaChile.new()
	_mapa.obra_avance = avance_obras  # anillo de avance en el marcador de obra (ObrasVista, ronda 12)
	_mapa.leyenda = false
	_mapa.ciudades_visibles = false
	_mapa.estirar_x = 1.8
	_mapa.x_centro_rel = 0.22 if Disposicion.activa() else 0.27
	for r in regiones:  # al acercar el mapa se rotulan las regiones
		_mapa.nombres[String(r["id"])] = NombreRegion.corto(String(r["nombre"]))  # rótulos del mapa: chips (#252)
	_mapa.set_anchors_preset(Control.PRESET_FULL_RECT)
	_mapa.cargar_geo(geo)
	_mapa.actualizar(aprobacion, obras)
	add_child(_mapa)
	_lista = Control.new()
	_lista.set_anchors_preset(Control.PRESET_FULL_RECT)
	_lista.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_lista.draw.connect(_dibujar)
	add_child(_lista)
	_filas.clear()
	for r in regiones:
		_filas.append({"id": r["id"], "nombre": NombreRegion.largo(String(r["nombre"])).replace(" y la Antártica Chilena", ""), "valor": float(aprobacion.get(r["id"], 0.0))})
	resized.connect(_lista.queue_redraw)
	_lista.queue_redraw()


func _dibujar() -> void:
	if _mapa == null:
		return
	var n := _filas.size()
	var size := _lista.size
	var y0 := 14.0
	var cols := 2 if Disposicion.activa() and size.x >= 760.0 else 1  # E2: en horizontal la lista va en dos columnas y el mapa gana ancho
	var por_col := ceili(float(n) / float(cols))
	var paso := (size.y - 28.0) / float(por_col)
	var x0 := size.x * (0.46 if cols == 2 else 0.56)
	var ancho_col := (size.x - x0) / float(cols)
	var x_lista := x0
	var fuente := Tema.fuente_texto(600)
	var chico := Tema.fuente_texto(400)
	for i in range(n):
		var f: Dictionary = _filas[i]
		x_lista = x0 + ancho_col * float(i / por_col)
		var y := y0 + paso * (float(i % por_col) + 0.5)
		var c := _mapa.centro(String(f["id"]))
		var col := Tema.color_aprobacion(float(f["valor"]))
		_lista.draw_polyline(PackedVector2Array([c, Vector2(x_lista - 16.0, y)]), Color(1, 1, 1, 0.35), 1.0, true)
		_lista.draw_circle(c, 2.4, Tema.CREMA)
		_lista.draw_rect(Rect2(x_lista - 12.0, y - 9.0, 10.0, 18.0), col)
		var pct := Tema.pct(float(f["valor"]))
		if paso < PASO_DOS_LINEAS:  # teléfono bajo: nombre y cifra en la misma línea, para que no se pisen
			_lista.draw_string(fuente, Vector2(x_lista + 6.0, y + 4.0), tr(String(f["nombre"])), HORIZONTAL_ALIGNMENT_LEFT, ancho_col - 38.0, 11, Tema.TEXTO)
			_lista.draw_string(chico, Vector2(x_lista + ancho_col - 36.0, y + 4.0), pct, HORIZONTAL_ALIGNMENT_RIGHT, 28.0, 11, Tema.TEXTO_SUAVE)
			continue
		_lista.draw_string(fuente, Vector2(x_lista + 6.0, y - 1.0), tr(String(f["nombre"])), HORIZONTAL_ALIGNMENT_LEFT, ancho_col - 8.0, 12, Tema.TEXTO)
		_lista.draw_string(chico, Vector2(x_lista + 6.0, y + 11.0), tr("Aprobación ") + pct, HORIZONTAL_ALIGNMENT_LEFT, -1, 10, Tema.TEXTO_SUAVE)
	var nota := tr("Límites: datos abiertos (ilustrativo)")  # como la maqueta: el mapa no define límites oficiales
	var ancho_nota := chico.get_string_size(nota, HORIZONTAL_ALIGNMENT_LEFT, -1, 10).x
	_lista.draw_string(chico, Vector2(size.x - 8.0 - ancho_nota, size.y - 1.0), nota, HORIZONTAL_ALIGNMENT_LEFT, -1, 10, Tema.TEXTO_SUAVE)
