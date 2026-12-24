class_name TrazoTendencia
extends MeshInstance2D
## Contornos de las regiones que suben o que bajan, latiendo sobre el mapa (~2.700 segmentos). Con draw_multiline el latido
## rehacía y volvía a subir todos los vértices en cada cuadro. Aquí la malla se arma una vez por cambio y el latido solo mueve
## dos valores: el grosor (sombreador) y la opacidad. Las llamadas de dibujo son las mismas (una por color).
## El trazo es el mismo: un cuadrilátero por segmento, sin suavizado, en el mismo orden.

const SOMBREADOR := """
shader_type canvas_item;
uniform float medio = 1.0;
void vertex() {
	VERTEX += UV * medio;
}
"""

static var _shader: Shader


static func crear(padre: Control) -> TrazoTendencia:
	if _shader == null:
		_shader = Shader.new()
		_shader.code = SOMBREADOR
	var t := TrazoTendencia.new()
	t.show_behind_parent = true  # bajo el bastión, las obras y las propuestas, como cuando se dibujaba primero
	var mat := ShaderMaterial.new()
	mat.shader = _shader
	t.material = mat
	padre.add_child(t)
	return t


func poner(segs: PackedVector2Array) -> void:
	## Pares de puntos (como draw_multiline). La normal de cada segmento viaja en UV y el sombreador la multiplica por medio grosor.
	visible = not segs.is_empty()
	if segs.is_empty():
		mesh = null
		return
	var n := segs.size() / 2
	var v := PackedVector2Array()
	var uv := PackedVector2Array()
	var idx := PackedInt32Array()
	v.resize(n * 4)
	uv.resize(n * 4)
	idx.resize(n * 6)
	for i in range(n):
		var a := segs[i * 2]
		var b := segs[i * 2 + 1]
		var t := (a - b).orthogonal().normalized()
		var k := i * 4
		var j := i * 6
		v[k] = a
		v[k + 1] = a
		v[k + 2] = b
		v[k + 3] = b
		uv[k] = t
		uv[k + 1] = -t
		uv[k + 2] = -t
		uv[k + 3] = t
		idx[j] = k
		idx[j + 1] = k + 1
		idx[j + 2] = k + 2
		idx[j + 3] = k
		idx[j + 4] = k + 2
		idx[j + 5] = k + 3
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = v
	arr[Mesh.ARRAY_TEX_UV] = uv
	arr[Mesh.ARRAY_INDEX] = idx
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	mesh = m


func latir(cam: Transform2D, color: Color, grosor: float) -> void:
	transform = cam
	self_modulate = color
	(material as ShaderMaterial).set_shader_parameter("medio", grosor * 0.5)
