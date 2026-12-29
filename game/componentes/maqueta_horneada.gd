class_name MaquetaHorneada
extends RefCounted
## Las cajas quietas de una maqueta (MaquetaObra) horneadas en una sola malla con su color por vértice: se ven igual que en la
## MultiMesh (mismo material: albedo del color, rugosidad 0,85, sin metal) y cuestan mucho menos, porque una instancia por caja es
## cara en los teléfonos sin GPU fuerte. La obra en curso también va aquí: cada vértice sabe cuándo empieza su caja (`inicio`),
## cuánto toma (`peso`) y hacia dónde se encoge, y el sombreador la levanta desde su base con un solo número (`hecho`), como hacía
## MaquetaObra caja por caja. Las más altas van primero y el suelo al final: lo que tapa se dibuja antes. Solo presentación.

const CODIGO := """shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_back, diffuse_burley, specular_schlick_ggx;
uniform float hecho = 1e30;
void vertex() {
	float f = clamp((hecho - CUSTOM0.w) / UV.x, 0.0, 1.0);
	VERTEX = f > 0.0 ? VERTEX + CUSTOM0.xyz * (1.0 - f) : vec3(0.0);
}
void fragment() {
	vec3 n = normalize(cross(dFdx(VERTEX), dFdy(VERTEX)));  // la cara es plana: su normal sale de la propia posición
	NORMAL = UV.y > 0.5 ? normalize(NORMAL) : (dot(n, VERTEX) > 0.0 ? -n : n);  // UV.y: caja torcida, con su normal de siempre
	ALBEDO = COLOR.rgb;
	METALLIC = 0.0;
	SPECULAR = 0.5;
	ROUGHNESS = 0.85;
}
"""
## Las seis caras de una caja por sus esquinas (bit 0: x, bit 1: y, bit 2: z), cada una dando la vuelta.
const CARAS := [[1, 3, 7, 5], [0, 4, 6, 2], [2, 6, 7, 3], [0, 1, 5, 4], [4, 5, 7, 6], [0, 2, 3, 1]]
const SIEMPRE := -1e30  # `inicio` de lo que ya existía: se ve entero con cualquier `hecho`

static var _sombreador: Shader
# Lo que se va armando (MaquetaHorneada.new() es solo el armador de la malla).
var _v := PackedVector3Array()
var _nor := PackedVector3Array()
var _col := PackedColorArray()
var _uv := PackedVector2Array()
var _cus := PackedFloat32Array()
var _idx := PackedInt32Array()


static func poner(vp: Node, p: MaquetaPiezas, cajas: Array[int], inicio: PackedFloat32Array, peso: PackedFloat32Array, obra: PackedInt32Array) -> ShaderMaterial:
	## Agrega a `vp` la malla de `cajas` (índices en p.cajas; `obra[i]` >= 0 si la caja se levanta) y devuelve su material, que
	## recibe `hecho` (la parte del total ya construida, como en MaquetaObra._levantar).
	if _sombreador == null:
		_sombreador = Shader.new()
		_sombreador.code = CODIGO
	var mat := ShaderMaterial.new()
	mat.shader = _sombreador
	if cajas.is_empty():
		return mat
	var tope := func(i: int) -> float:
		var tr: Transform3D = p.cajas[i][0]
		return tr.origin.y + 0.5 * tr.basis.get_scale().y
	var orden := cajas.duplicate()
	orden.sort_custom(func(a: int, b: int) -> bool: return tope.call(a) > tope.call(b) or (tope.call(a) == tope.call(b) and a < b))
	var h := MaquetaHorneada.new()
	for i: int in orden:
		var tr: Transform3D = p.cajas[i][0]
		var c: Color = p.cajas[i][1]
		var se_levanta := obra[i] >= 0
		var medio := Vector3(0.0, 0.5 * maxf(tr.basis.get_scale().y, 0.001), 0.0)
		var x := tr.basis.x.normalized()
		var y := tr.basis.y.normalized()
		var z := tr.basis.z.normalized()
		if absf(x.dot(y)) + absf(x.dot(z)) + absf(y.dot(z)) > 0.0001:  # torcida (girada y estirada): 4 esquinas por cara con su normal
			h._caras(tr, c, Vector2(peso[i] if se_levanta else 1.0, 1.0), inicio[i] if se_levanta else SIEMPRE, medio)
			continue
		var k := h._v.size()
		for e in 8:  # las 8 esquinas, compartidas por sus tres caras (la normal la pone el sombreador)
			h._esquina(tr, _local(e), c, Vector2(peso[i] if se_levanta else 1.0, 0.0), inicio[i] if se_levanta else SIEMPRE, medio, Vector3.UP)
		for cara: Array in CARAS:
			h._cara(tr, [k + int(cara[0]), k + int(cara[1]), k + int(cara[2]), k + int(cara[3])])
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = h._v
	arr[Mesh.ARRAY_NORMAL] = h._nor
	arr[Mesh.ARRAY_COLOR] = h._col
	arr[Mesh.ARRAY_TEX_UV] = h._uv
	arr[Mesh.ARRAY_CUSTOM0] = h._cus
	arr[Mesh.ARRAY_INDEX] = h._idx
	var am := ArrayMesh.new()
	am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr, [], {}, Mesh.ARRAY_CUSTOM_RGBA_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT)
	var mi := MeshInstance3D.new()
	mi.mesh = am
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	vp.add_child(mi)
	return mat


func _esquina(tr: Transform3D, l: Vector3, c: Color, uv: Vector2, inicio: float, medio: Vector3, n: Vector3) -> void:
	## Un vértice en la esquina local `l` (de -0,5 a 0,5) de la caja `tr`, con lo que el sombreador necesita para levantarla.
	_v.append(tr * l)
	_nor.append(n)
	_col.append(c)
	_uv.append(uv)
	var d := -(tr.basis.y * l.y) - medio  # hacia dónde se encoge la esquina mientras la caja no está hecha
	_cus.append_array(PackedFloat32Array([d.x, d.y, d.z, inicio]))


func _cara(tr: Transform3D, q: Array) -> void:
	## Los dos triángulos de la cara de esquinas `q` (índices en `_v`, dando la vuelta), de frente hacia afuera de la caja.
	var afuera := _v[q[0]] + _v[q[2]] - 2.0 * tr.origin  # del centro de la caja hacia la cara
	var horario := (_v[q[1]] - _v[q[0]]).cross(_v[q[2]] - _v[q[0]]).dot(afuera) < 0.0  # Godot dibuja de frente en sentido horario
	_idx.append_array(PackedInt32Array([q[0], q[1], q[2], q[0], q[2], q[3]] if horario else [q[0], q[2], q[1], q[0], q[3], q[2]]))


func _caras(tr: Transform3D, c: Color, uv: Vector2, inicio: float, medio: Vector3) -> void:
	## Caja torcida: cuatro vértices propios por cara, con la normal que le daba la MultiMesh (la base aplicada a la de la cara).
	for cara: Array in CARAS:
		var k := _v.size()
		var centro := Vector3.ZERO
		for e: int in cara:
			centro += _local(e) * 0.5
		var n := (tr.basis * centro).normalized()
		for e: int in cara:
			_esquina(tr, _local(e), c, uv, inicio, medio, n)
		_cara(tr, [k, k + 1, k + 2, k + 3])


static func _local(e: int) -> Vector3:
	## Esquina `e` de la caja unitaria (bit 0: x, bit 1: y, bit 2: z).
	return Vector3(0.5 if e & 1 else -0.5, 0.5 if e & 2 else -0.5, 0.5 if e & 4 else -0.5)
