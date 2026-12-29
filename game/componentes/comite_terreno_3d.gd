class_name ComiteTerreno3D
extends RefCounted
## Piezas del Comité 3D que se arman rápido y sin cambiar el dibujo (plan de rendimiento, 29-dic-2026): la malla del
## terreno con índice y la caja de cada calle para saltar las que no tocan la ventana.

const NX := 72
const NZ := 58

static var _indices := PackedInt32Array()
static var _cajas_de: Array = []  # [calles de UrbanoBase.datos(), su caja por calle]


static func malla(ventana: Rect2, centro: Vector2, base_m: float) -> ArrayMesh:
	## Malla indexada: cada punto de la grilla se guarda y se procesa una vez (antes, una copia por cada triángulo que lo
	## toca: 25.056 vértices en vez de 4.307). Mismas posiciones, colores y normales suavizadas (las calcula SurfaceTool
	## sobre los mismos triángulos y en el mismo orden): el dibujo no cambia y la GPU trabaja menos.
	var verts := PackedVector3Array()
	var cols := PackedColorArray()
	var bajo := Color("#DCD3B8")
	var alto := Color("#B9A98A")
	for j in range(NZ + 1):
		for i in range(NX + 1):
			var px := ventana.position.x + ventana.size.x * float(i) / NX
			var py := ventana.position.y + ventana.size.y * float(j) / NZ
			var e := UrbanoBase.elevacion_m(px, py)
			var q := Vector2((px - centro.x) * ComiteMapa3D.REAL_W_M / ComiteMapa3D.M_POR_U, (py - centro.y) * ComiteMapa3D.REAL_H_M / ComiteMapa3D.M_POR_U)
			verts.append(Vector3(q.x, (e - base_m) / ComiteMapa3D.M_POR_U * ComiteMapa3D.EXAG_RELIEVE - 0.03, q.y))
			cols.append(bajo.lerp(alto, clampf((e - 600.0) / 500.0, 0.0, 1.0)))
	if _indices.is_empty():
		for j in range(NZ):
			for i in range(NX):
				var a := j * (NX + 1) + i
				_indices.append_array([a, a + 1, a + NX + 1, a + 1, a + NX + 2, a + NX + 1])
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = verts
	arr[Mesh.ARRAY_COLOR] = cols
	arr[Mesh.ARRAY_INDEX] = _indices
	var st := SurfaceTool.new()
	st.create_from_arrays(arr)
	st.generate_normals()
	return st.commit()


static func cajas(lista: Array) -> PackedFloat32Array:
	## Caja (mín x, mín y, máx x, máx y) de cada calle, con los mismos Vector2 que usa ComiteMapa3D._en_ventana. Se arma
	## una vez por sesión: con ella se saltan sin mirarlas punto a punto las calles que no tocan la ventana (casi todas).
	if not _cajas_de.is_empty() and is_same(_cajas_de[0], lista):
		return _cajas_de[1]
	var c := PackedFloat32Array()
	c.resize(lista.size() * 4)
	for n in range(lista.size()):
		var mn := Vector2(INF, INF)
		var mx := Vector2(-INF, -INF)
		for q in lista[n]["p"]:
			var v := Vector2(float(q[0]), float(q[1]))
			mn = mn.min(v)
			mx = mx.max(v)
		c[4 * n] = mn.x
		c[4 * n + 1] = mn.y
		c[4 * n + 2] = mx.x
		c[4 * n + 3] = mx.y
	_cajas_de = [lista, c]
	return c
