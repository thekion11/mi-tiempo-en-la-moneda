extends SceneTree
## Comité más rápido sin cambiar el dibujo (plan de rendimiento del 29-dic-2026, arreglos 5 y 6): el terreno 3D va con
## índice y da exactamente los mismos vértices, colores y normales que la malla de antes; las lecturas de elevación y de
## edificios dan lo mismo que antes; y dos mapas del Comité con la misma capa base la pintan una sola vez.

var _fallos := 0


func _check(c: bool, m: String) -> void:
	if not c:
		_fallos += 1
		print("FALLO COMITE 3D RAPIDO: ", m)


func _init() -> void:
	_correr.call_deferred()


static func _elev_antes(px: float, py: float) -> float:
	## Copia de la versión anterior de UrbanoBase.elevacion_m (con su función anónima).
	var el := FileAccess.get_file_as_bytes("res://data/geo/elevacion_santiago.bin")
	var w := (el[0] << 8) | el[1]
	var h := (el[2] << 8) | el[3]
	var fx := clampf(px, 0.0, 1.0) * float(w - 1)
	var fy := clampf(py, 0.0, 1.0) * float(h - 1)
	var x0 := int(fx)
	var y0 := int(fy)
	var x1 := mini(x0 + 1, w - 1)
	var y1 := mini(y0 + 1, h - 1)
	var g := func(x: int, y: int) -> float:
		var o := 4 + 2 * (y * w + x)
		return float((el[o] << 8) | el[o + 1])
	var tx := fx - float(x0)
	var ty := fy - float(y0)
	return lerpf(lerpf(g.call(x0, y0), g.call(x1, y0), tx), lerpf(g.call(x0, y1), g.call(x1, y1), tx), ty)


static func _edificios_antes(ventana: Rect2, maximo: int) -> Array:
	## Copia de la versión anterior de UrbanoBase.edificios_en (dos pasadas completas).
	var ed := FileAccess.get_file_as_bytes("res://data/geo/edificios_santiago.bin")
	var n := ed.decode_u32(0)
	var res: Array = []
	var paso := 1
	var cuenta := 0
	for i in range(n):
		var o := 4 + 8 * i
		if ventana.has_point(Vector2(float(ed.decode_u16(o)) / 65535.0, float(ed.decode_u16(o + 2)) / 65535.0)):
			cuenta += 1
	if cuenta > maximo:
		paso = int(ceil(float(cuenta) / float(maximo)))
	var k := 0
	for i in range(n):
		var o := 4 + 8 * i
		var x := float(ed.decode_u16(o)) / 65535.0
		var y := float(ed.decode_u16(o + 2)) / 65535.0
		if not ventana.has_point(Vector2(x, y)):
			continue
		k += 1
		var pisos := ed.decode_u8(o + 7)
		if paso > 1 and k % paso != 0 and pisos < 8:
			continue
		res.append({"x": x, "y": y, "w": ed.decode_u8(o + 4), "d": ed.decode_u8(o + 5), "ang": ed.decode_u8(o + 6), "pisos": pisos})
	return res


static func _terreno_antes(ventana: Rect2, centro: Vector2, base_m: float) -> Array:
	## La malla de antes: sin índice, seis vértices por celda, normales de SurfaceTool.
	var nx := 72
	var nz := 58
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var verts: Array[Vector3] = []
	var cols: Array[Color] = []
	for j in range(nz + 1):
		for i in range(nx + 1):
			var px := ventana.position.x + ventana.size.x * float(i) / nx
			var py := ventana.position.y + ventana.size.y * float(j) / nz
			var q := Vector2((px - centro.x) * ComiteMapa3D.REAL_W_M / ComiteMapa3D.M_POR_U, (py - centro.y) * ComiteMapa3D.REAL_H_M / ComiteMapa3D.M_POR_U)
			var e := _elev_antes(px, py)
			verts.append(Vector3(q.x, (e - base_m) / ComiteMapa3D.M_POR_U * ComiteMapa3D.EXAG_RELIEVE - 0.03, q.y))
			cols.append(Color("#DCD3B8").lerp(Color("#B9A98A"), clampf((e - 600.0) / 500.0, 0.0, 1.0)))
	for j in range(nz):
		for i in range(nx):
			var a := j * (nx + 1) + i
			for t in [a, a + 1, a + nx + 1, a + 1, a + nx + 2, a + nx + 1]:
				st.set_color(cols[t])
				st.add_vertex(verts[t])
	st.generate_normals()
	return st.commit().surface_get_arrays(0)  # por la misma malla, con la misma compresión de normales y colores


func _correr() -> void:
	# Elevación: mismo valor, bit a bit, en una grilla que cubre bordes y esquinas.
	var dif_el := 0
	for i in range(41):
		for j in range(37):
			var px := -0.05 + 1.1 * float(i) / 40.0
			var py := -0.05 + 1.1 * float(j) / 36.0
			if UrbanoBase.elevacion_m(px, py) != _elev_antes(px, py):
				dif_el += 1
	_check(dif_el == 0, "elevacion_m cambió en %d puntos" % dif_el)
	# Edificios: misma lista, en el mismo orden, con y sin submuestreo.
	for par in [[Rect2(0.2, 0.2, 0.6, 0.6), 4500], [Rect2(0.4, 0.35, 0.2, 0.25), 4500], [Rect2(0, 0, 1, 1), 4500], [Rect2(0.45, 0.45, 0.1, 0.1), 100000]]:
		var ahora := UrbanoBase.edificios_en(par[0], par[1])
		var antes := _edificios_antes(par[0], par[1])
		_check(ahora.size() > 0 and ahora == antes, "edificios_en distinto en %s: %d contra %d" % [par[0], ahora.size(), antes.size()])
	# Terreno: con índice (4.307 vértices, no 25.056) y, triángulo por triángulo, lo mismo que antes.
	var ven := Rect2(0.25, 0.3, 0.5, 0.45)
	var centro := ven.get_center()
	var base := UrbanoBase.elevacion_m(centro.x, centro.y)
	var malla := ComiteTerreno3D.malla(ven, centro, base)
	var a := malla.surface_get_arrays(0)
	var idx: PackedInt32Array = a[Mesh.ARRAY_INDEX]
	var pv: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
	_check(pv.size() == 73 * 59, "el terreno tiene %d vértices; con índice deben ser %d" % [pv.size(), 73 * 59])
	_check(idx.size() == 72 * 58 * 6, "el terreno tiene %d índices" % idx.size())
	var b := _terreno_antes(ven, centro, base)
	var bv: PackedVector3Array = b[Mesh.ARRAY_VERTEX]
	var bn: PackedVector3Array = b[Mesh.ARRAY_NORMAL]
	var bc: PackedColorArray = b[Mesh.ARRAY_COLOR]
	var pn: PackedVector3Array = a[Mesh.ARRAY_NORMAL]
	var pc: PackedColorArray = a[Mesh.ARRAY_COLOR]
	var dif_t := 0
	if idx.size() == bv.size():
		for t in range(idx.size()):
			if pv[idx[t]] != bv[t] or pn[idx[t]] != bn[t] or pc[idx[t]] != bc[t]:
				dif_t += 1
	else:
		dif_t = -1
	_check(dif_t == 0, "el terreno no coincide con el de antes en %d vértices" % dif_t)
	# Dos mapas del Comité que piden la misma capa base en el mismo cuadro: la pinta uno y el otro muestra esa textura.
	var c1 := UrbanoCache.new()
	var c2 := UrbanoCache.new()
	for c in [c1, c2]:
		c.guardar_copia = true
		c.pintar = func(_ci: CanvasItem) -> void: pass
		root.add_child(c)
	c1.preparar(Vector2(300, 200), 1.0, "prueba-comite-3d")
	c2.preparar(Vector2(300, 200), 1.0, "prueba-comite-3d")
	await process_frame
	_check(c1.render_target_update_mode == SubViewport.UPDATE_ONCE, "el primer mapa no pinta su capa base")
	_check(c2.render_target_update_mode == SubViewport.UPDATE_DISABLED, "el segundo mapa vuelve a pintar la misma capa base")
	_check(c2.textura() == c1.get_texture(), "el segundo mapa no muestra la textura del primero")
	c1.queue_free()
	c2.queue_free()
	await process_frame
	print("test_comite_3d_rapido: ", "OK" if _fallos == 0 else "%d fallos" % _fallos)
	quit(1 if _fallos > 0 else 0)
