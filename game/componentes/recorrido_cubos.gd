class_name RecorridoCubos
extends RefCounted
## Los puntos de líneas (obstáculos para los letreros) ordenados en cubos del mundo, para proyectar en cada cuadro solo los que
## caen en la vista de la cámara. Proyectar los ~13.000 puntos del piloto costaba ~13 ms por cuadro.

const CUBO := 4.0

var paso := 1  # de a cuántos puntos se toma uno: en una vista amplia van más ralos
var _cubos := {}
var _cubos_de := -1  # cuántos obstáculos tenía el mapa cuando se armaron los cubos


func en_vista(mapa: RecorridoObra3D) -> PackedVector3Array:
	## Los puntos de líneas que caen en la vista de la cámara (la huella en el suelo de sus cuatro esquinas), de a uno cada
	## pocos cuando la vista es amplia. Proyectar los ~13.000 puntos en cada cuadro costaba ~13 ms.
	paso = 1
	if _cubos_de != mapa.obstaculos.size():
		_cubos.clear()
		for q in mapa.obstaculos:
			var c := Vector2i(floori(q.x / CUBO), floori(q.z / CUBO))
			if not _cubos.has(c):
				_cubos[c] = []
			(_cubos[c] as Array).append(q)
		_cubos_de = mapa.obstaculos.size()
	var cam: Camera3D = mapa.get("_cam")
	var vp: SubViewport = mapa.get("_vp")
	if cam == null or vp == null or not cam.is_inside_tree():
		return mapa.obstaculos
	var lo := Vector2(INF, INF)
	var hi := -lo
	for esq in [Vector2.ZERO, Vector2(vp.size.x, 0), Vector2(vp.size), Vector2(0, vp.size.y)]:
		var o := cam.project_ray_origin(esq)
		var d := cam.project_ray_normal(esq)
		if d.y > -0.02:  # una esquina mira al horizonte: sin huella acotada, todos
			return mapa.obstaculos
		var g := o + d * ((1.0 - o.y) / d.y)
		lo = lo.min(Vector2(g.x, g.z))
		hi = hi.max(Vector2(g.x, g.z))
	lo -= Vector2(3, 3)  # las líneas van a distinto alto según el terreno
	hi += Vector2(3, 3)
	paso = 1 if mapa.detalle_cercano else clampi(int((hi.x - lo.x) / 40.0), 1, 3)  # de cerca, todos: con la cámara inclinada la huella engaña
	var res := PackedVector3Array()
	for cx in range(floori(lo.x / CUBO), floori(hi.x / CUBO) + 1):
		for cz in range(floori(lo.y / CUBO), floori(hi.y / CUBO) + 1):
			var lista: Array = _cubos.get(Vector2i(cx, cz), [])
			for k in range(0, lista.size(), paso):
				res.append(lista[k])
	return res

