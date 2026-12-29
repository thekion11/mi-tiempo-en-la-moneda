class_name RecorridoGrosor
extends RefCounted
## Grosor de las líneas de la inauguración (RecorridoObra3D) que cambia con la cámara: de cerca, las líneas, estaciones y aros
## miden lo que miden (una estación no tapa dos cuadras); en la vista de la ciudad y en la final se ensanchan para leerse de
## lejos. Un sombreador escala el ancho de cada tramo (eje x de su malla) o el radio de cada disco (x y z) sin tocar las
## posiciones, así cambiar el grosor en cada cuadro cuesta un parámetro por material. Solo presentación.

const _CODIGO := """
shader_type spatial;
render_mode diffuse_burley, specular_disabled;
uniform vec4 color : source_color = vec4(1.0);
uniform bool usa_color = false;
uniform bool disco = false;
uniform float grosor = 1.0;
uniform float emision = 0.0;
uniform float realce = 1.0;
uniform float apagado = 0.0;
uniform vec3 fondo = vec3(1.0);
void vertex() {
	VERTEX.x *= grosor * realce;
	if (disco) {
		VERTEX.z *= grosor * realce;
	}
}
void fragment() {
	vec3 c = color.rgb;
	if (usa_color) {
		c *= COLOR.rgb;
	}
	c = mix(c, fondo, apagado);
	ALBEDO = c;
	ROUGHNESS = 0.95;
	EMISSION = c * emision;
}
"""

static var _sombreador: Shader

var _materiales: Array[ShaderMaterial] = []
var _apagables: Array[ShaderMaterial] = []  # las líneas que ya existían: en la vista final se aclaran para que resalte la nueva
var _realzables: Array[ShaderMaterial] = []  # la línea nueva: en la vista final, más ancha que las demás
var actual := 1.0


func material(color: Color, disco: bool, emision := 0.0, por_instancia := false, papel := "") -> ShaderMaterial:
	## Material de una línea (disco = false: tramos) o de discos y aros (disco = true) que sigue al grosor actual.
	if _sombreador == null:
		_sombreador = Shader.new()
		_sombreador.code = _CODIGO
	var m := ShaderMaterial.new()
	m.shader = _sombreador
	m.set_shader_parameter("color", color)
	m.set_shader_parameter("disco", disco)
	m.set_shader_parameter("emision", emision)
	m.set_shader_parameter("usa_color", por_instancia)
	m.set_shader_parameter("grosor", actual)
	m.set_shader_parameter("fondo", Tema.CREMA)
	_materiales.append(m)
	if papel == "previa":
		_apagables.append(m)
	elif papel == "nueva":
		_realzables.append(m)
	return m


func resaltar(cuanto: float, apagar: float, realzar: float, afinar: float) -> void:
	## Vista final: las líneas que ya existían se acercan al fondo y se afinan, y la nueva se ensancha (cuanto = 0, todo normal).
	for m in _apagables:
		m.set_shader_parameter("apagado", apagar * cuanto)
		m.set_shader_parameter("realce", lerpf(1.0, afinar, cuanto))
	for m in _realzables:
		m.set_shader_parameter("realce", lerpf(1.0, realzar, cuanto))


func poner(g: float) -> void:
	## Cambia el grosor de todas las líneas, estaciones y aros a la vez (1 = su medida real).
	if is_equal_approx(g, actual):
		return
	actual = g
	for m in _materiales:
		m.set_shader_parameter("grosor", g)


func olvidar() -> void:
	## Al rearmar la escena: los materiales viejos ya no se actualizan.
	_materiales.clear()
	_apagables.clear()
	_realzables.clear()
	actual = 1.0
