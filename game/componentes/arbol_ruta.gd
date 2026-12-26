class_name ArbolRuta
extends VBoxContainer
## Árbol vertical de un camino o una rama de la hoja de ruta (§HR): un nivel por fila; en el nivel con dos pasos que se excluyen, los dos
## lado a lado con una «o» entre ellos. Las uniones entre niveles se dibujan detrás (doradas por donde ya pasaste). Solo presentación.

const SEP := 14

var _filas: Array[HBoxContainer] = []
var _hecho: Dictionary = {}  # id -> true si el paso está hecho (las uniones que salen de él van doradas)


static func crear(motor: MotorTurno, camino: String, al_tocar: Callable) -> ArbolRuta:
	var a := ArbolRuta.new()
	a.name = "Arbol_" + camino
	a.add_theme_constant_override("separation", SEP)
	var hr := motor.mod.ruta
	var por_nivel := {}
	for id in hr.pasos_de(camino):
		(por_nivel.get_or_add(int(hr.paso(String(id))["nivel"]), []) as Array).append(String(id))
	var niveles := por_nivel.keys()
	niveles.sort()
	for nv in niveles:
		var fila := HBoxContainer.new()
		fila.add_theme_constant_override("separation", 6)
		fila.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var ids: Array = por_nivel[nv]
		for i in ids.size():
			if i > 0:
				fila.add_child(_o())
			var n := NodoRuta.crear(motor, String(ids[i]), al_tocar)
			a._hecho[String(ids[i])] = n.estado == "hecho"
			fila.add_child(n)
		a.add_child(fila)
		a._filas.append(fila)
	a.sort_children.connect(a.queue_redraw)
	return a


static func _o() -> Control:
	## La «o» entre los dos pasos que se excluyen.
	var l := Tema.etiqueta_corta(Idioma.t("o"), 12, Tema.ORO, true)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	l.custom_minimum_size = Vector2(22, 22)
	l.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	l.add_theme_stylebox_override("normal", Tema.caja(Color(Tema.OCEANO, 0.9), 11, Tema.ORO, 1))
	return l


func _draw() -> void:
	for i in range(_filas.size() - 1):
		var arriba := _nodos(_filas[i])
		var abajo := _nodos(_filas[i + 1])
		for na in arriba:
			for nb in abajo:
				var desde := _filas[i].position + na.position + Vector2(na.size.x * 0.5, na.size.y)
				var hasta := _filas[i + 1].position + nb.position + Vector2(nb.size.x * 0.5, 0.0)
				var medio := (desde.y + hasta.y) * 0.5
				var oro := bool(_hecho.get(na.paso_id, false)) and nb.estado != "cerrado" and na.estado != "cerrado"
				var col := Color(Tema.ORO, 0.85) if oro else Color("#4A6A86")
				draw_polyline(PackedVector2Array([desde, Vector2(desde.x, medio), Vector2(hasta.x, medio), hasta]), col, 2.0, true)


func _nodos(fila: HBoxContainer) -> Array[NodoRuta]:
	var res: Array[NodoRuta] = []
	for h in fila.get_children():
		if h is NodoRuta:
			res.append(h)
	return res
