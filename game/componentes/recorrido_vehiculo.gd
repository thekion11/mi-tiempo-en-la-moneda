class_name RecorridoVehiculo
extends RefCounted
## El vehículo que recorre la línea en la inauguración, según la obra: Metro, tren de cercanías, tranvía o bus articulado. Cada
## coche es una sola malla con colores por vértice (un dibujo por coche): caja, techo con equipos, banda de ventanas, puertas,
## franja del color de la línea, bajos y bogies; el primero y el último llevan frente con parabrisas y luces, y entre coches va
## el fuelle. Con `detalle` falso (calidad liviana) cada coche lleva solo caja, ventanas, franja y frente.
## Aspecto: Línea 7 real (Alstom Metropolis AS-22-UTO: cinco coches, 102 m, acero inoxidable, frente negro, cuatro puertas por
## lado; Alstom, ene-2026). Lo demás es inventado y verosímil; ver recursos/modelos_3d/vehiculos/material-rodante.md. Solo presentación.

const FORMAS := {
	# largo y ancho en unidades del mapa antes de escalar; coches cortos: un coche largo se salía de una curva cerrada
	"metro": {"coches": 6, "ancho": 0.9, "alto": 0.7, "largo": 1.2, "hueco": 0.1, "puertas": 4, "caja": Color(0.80, 0.82, 0.84),
		"frente": Color(0.09, 0.09, 0.10), "bajo": Color(0.22, 0.23, 0.25), "puerta": Color(0.62, 0.64, 0.67), "techo": Color(0.70, 0.72, 0.74)},
	"tren": {"coches": 8, "ancho": 1.0, "alto": 0.85, "largo": 1.45, "hueco": 0.12, "puertas": 2, "caja": Color(0.93, 0.93, 0.92),
		"frente": Color(0.93, 0.93, 0.92), "bajo": Color(0.20, 0.21, 0.23), "puerta": Color(0.30, 0.31, 0.34), "techo": Color(0.62, 0.63, 0.65),
		"pantografo": true, "faldon": true},
	"tranvia": {"coches": 4, "ancho": 0.8, "alto": 0.7, "largo": 0.95, "hueco": 0.06, "puertas": 2, "caja": Color(0.95, 0.95, 0.94),
		"frente": "linea", "bajo": Color(0.26, 0.27, 0.29), "puerta": Color(0.35, 0.36, 0.38), "techo": Color(0.85, 0.85, 0.84),
		"pantografo": true, "ventanas": 0.5},
	"bus": {"coches": 3, "ancho": 0.6, "alto": 0.62, "largo": 0.62, "hueco": 0.03, "puertas": 2, "caja": Color(0.95, 0.95, 0.95),
		"frente": Color(0.95, 0.95, 0.95), "bajo": Color(0.18, 0.18, 0.19), "puerta": Color(0.25, 0.26, 0.28), "techo": Color(0.88, 0.88, 0.88),
		"ruedas": true},
}
const MODELOS := "res://game/modelos/vehiculos.glb"  # hecho en Blender: recursos/modelos_3d/vehiculos (script y .blend)
const ANCHO_MODELO := 0.42 * 0.85  # el modelo mide 1 de ancho y FORMAS.largo / esto de largo (sin el fuelle)
static var usar_modelo := true  # falso: los coches armados a mano (para comparar cuadros por segundo; tools/fps_recorrido.gd a_mano)
const VIDRIO := Color(0.13, 0.17, 0.21)
const FUELLE := Color(0.12, 0.12, 0.13)
const LUZ := Color(1.0, 0.98, 0.86)
const COLA := Tema.ROJO


static func tipo_de(prop_id: String, variante_nombre := "") -> String:
	## El tipo de obra de una propuesta del Comité por su id (prop_metro_*, prop_tren_*, prop_tranvia_*, prop_buses_*) y su variante
	## (el tren a Valparaíso tiene una variante de bus rápido).
	if variante_nombre.to_lower().begins_with("bus"):
		return "bus"
	for t in ["tranvia", "tren", "buses"]:
		if prop_id.contains(t):
			return "bus" if t == "buses" else t
	return "metro"


static func largo_coche(tipo: String) -> float:
	## Largo de un coche del vehículo de ese tipo, más el hueco hasta el siguiente (en unidades del mapa, antes de escalar).
	var f: Dictionary = FORMAS.get(tipo, FORMAS["metro"])
	return float(f["largo"]) + float(f["hueco"])


static func armar(padre: Node3D, tipo: String, color: Color, escala: float, _mat: Callable, ancho := 0.0, detalle := true, coches := 0) -> Array[MeshInstance3D]:
	## `escala` agranda el largo; `ancho` (si no es 0) fija el ancho y el alto, para que el vehículo vaya en proporción con la
	## línea aunque se alargue para verse en la vista final. Devuelve los coches, ocultos (el primero va adelante, hacia -Z).
	var f: Dictionary = FORMAS.get(tipo, FORMAS["metro"])
	var res: Array[MeshInstance3D] = []
	var w := ancho if ancho > 0.0 else float(f["ancho"]) * escala
	var h := w * float(f["alto"]) / float(f["ancho"]) * 0.45  # algo bajo: con la cámara inclinada un coche alto parecía salirse de la línea
	var l := float(f["largo"]) * escala
	var hueco := float(f["hueco"]) * escala
	var n := coches if coches > 0 else int(f["coches"])  # la ficha de la línea puede traer cuántos coches tiene
	var modelo := _mallas(tipo, detalle)
	if not modelo.is_empty():  # el modelo de Blender: cada coche es un nodo vacío con la malla dentro, a su medida
		var linea := StandardMaterial3D.new()
		linea.albedo_color = color
		linea.roughness = 0.5
		for k in range(n):
			var mi := MeshInstance3D.new()
			var dentro := MeshInstance3D.new()
			var punta := k == 0 or (k == n - 1 and tipo != "bus")  # el último coche es el de cabeza dado vuelta (el bus termina en un cuerpo)
			dentro.mesh = modelo["cabeza" if punta else ("cola" if k == n - 1 and modelo.has("cola") else "medio")]
			dentro.scale = Vector3(w, w, l * ANCHO_MODELO / float(f["largo"]))
			dentro.position.y = -w * 0.35  # el modelo nace del suelo (ruedas en 0): sobre la línea, sin la holgura del coche armado a mano (de lejos se corría de lado)
			if k == n - 1 and punta and n > 1:
				dentro.rotation.y = PI
			for i in range(dentro.mesh.get_surface_count()):
				if String(dentro.mesh.surface_get_material(i).resource_name) == "linea":
					dentro.set_surface_override_material(i, linea)
			mi.add_child(dentro)
			if k < n - 1:  # fuelle hasta el coche siguiente (+Z): un bus o un tranvía articulado se lee como un solo vehículo
				mi.add_child(_fuelle(w, l, hueco))
			mi.visible = false
			padre.add_child(mi)
			res.append(mi)
		return res
	var m := StandardMaterial3D.new()
	m.vertex_color_use_as_albedo = true
	m.roughness = 0.55
	m.cull_mode = BaseMaterial3D.CULL_DISABLED  # las cajas se arman sin cuidar el sentido de sus caras
	for k in range(n):
		var mi := MeshInstance3D.new()
		mi.mesh = coche(tipo, color, Vector3(w, h, l), hueco if k < n - 1 else 0.0, k == 0, k == n - 1, detalle)
		mi.material_override = m
		mi.visible = false
		padre.add_child(mi)
		res.append(mi)
	return res


static func _fuelle(w: float, l: float, hueco: float) -> MeshInstance3D:
	## Fuelle oscuro entre dos coches del modelo de Blender: tapa el hueco y las puntas redondeadas (antes el bus parecía tres buses).
	var caja := BoxMesh.new()
	caja.size = Vector3(w * 0.82, w * 0.5, hueco + l * 0.14)
	var m := StandardMaterial3D.new()
	m.albedo_color = FUELLE
	m.roughness = 0.8
	caja.material = m
	var fu := MeshInstance3D.new()
	fu.mesh = caja
	fu.position = Vector3(0.0, -w * 0.35 + w * 0.3, l * 0.5 + hueco * 0.5)
	return fu


static func _mallas(tipo: String, detalle: bool) -> Dictionary:
	## {cabeza, medio}: las mallas del modelo de Blender para ese tipo, cercanas o livianas; vacío si el modelo no carga.
	var escena: PackedScene = load(MODELOS) if usar_modelo and ResourceLoader.exists(MODELOS) else null
	if escena == null:
		return {}
	var raiz := escena.instantiate()
	var res := {}
	for parte in ["cabeza", "medio", "cola"]:  # «cola» solo la tiene el bus
		var nodo := raiz.find_child("%s_%s%s" % [tipo, parte, "" if detalle else "_liviana"], true, false)
		if nodo is MeshInstance3D:
			res[parte] = (nodo as MeshInstance3D).mesh
	raiz.free()
	return res if res.has("cabeza") and res.has("medio") else {}


static func coche(tipo: String, linea: Color, t: Vector3, hueco: float, frente: bool, cola: bool, detalle: bool) -> ArrayMesh:
	## La malla de un coche de tamaño t (ancho, alto, largo), centrada; `hueco` > 0 agrega el fuelle hasta el coche siguiente (+Z).
	var f: Dictionary = FORMAS.get(tipo, FORMAS["metro"])
	var cara: Color = linea if f["frente"] is String else f["frente"]
	var w := t.x
	var h := t.y
	var l := t.z
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var corte_f := 0.06 * l if frente else 0.0  # el frente y la cola tienen su propia pieza
	var corte_c := 0.06 * l if cola else 0.0
	var cuerpo := l - corte_f - corte_c
	var z0 := (corte_f - corte_c) * 0.5
	_caja(st, Vector3(0, 0, z0), Vector3(w * 0.96, h, cuerpo), f["caja"])
	var alto_v := float(f.get("ventanas", 0.32))
	_caja(st, Vector3(0, h * (0.2 - alto_v * 0.1), z0), Vector3(w * 0.975, h * alto_v, cuerpo * 0.94), VIDRIO)  # banda de ventanas
	_caja(st, Vector3(0, -h * 0.16, z0), Vector3(w * 0.978, h * 0.09, cuerpo * 0.98), linea)  # franja del color de la línea
	if bool(f.get("faldon", false)):
		_caja(st, Vector3(0, -h * 0.38, z0), Vector3(w * 0.978, h * 0.2, cuerpo * 0.98), linea.darkened(0.15))
	_caja(st, Vector3(0, h * 0.56, z0), Vector3(w * 0.78, h * 0.12, cuerpo * 0.97), f["techo"])  # techo curvo, en dos escalones
	if detalle:
		_detalles(st, f, tipo, w, h, l, cuerpo, z0, frente)
	var puntas: Array[float] = []
	if frente:
		puntas.append(-1.0)
	if cola:
		puntas.append(1.0)
	for punta in puntas:  # frente y cola: parabrisas, luces y letrero
		var zf := punta * (l * 0.5 - l * 0.03)
		_caja(st, Vector3(0, -h * 0.03, zf), Vector3(w * 0.9, h * 0.98, l * 0.06), cara)
		_caja(st, Vector3(0, h * 0.18, zf + punta * l * 0.031), Vector3(w * 0.7, h * 0.36, l * 0.004), VIDRIO)
		_caja(st, Vector3(0, h * 0.43, zf + punta * l * 0.031), Vector3(w * 0.5, h * 0.08, l * 0.004), linea)  # letrero con el color
		for lado in [-1.0, 1.0]:
			_caja(st, Vector3(lado * w * 0.3, -h * 0.26, zf + punta * l * 0.031), Vector3(w * 0.14, h * 0.08, l * 0.004),
					LUZ if punta < 0.0 else COLA)
	if hueco > 0.0:  # fuelle hasta el coche siguiente
		_caja(st, Vector3(0, 0, l * 0.5 + hueco * 0.5), Vector3(w * 0.78, h * 0.86, hueco * 1.2), FUELLE)
	return st.commit()


static func _detalles(st: SurfaceTool, f: Dictionary, tipo: String, w: float, h: float, l: float, cuerpo: float, z0: float, frente: bool) -> void:
	## Puertas, equipos del techo, bajos, bogies o ruedas y pantógrafo: lo que la calidad liviana omite.
	var puertas := int(f["puertas"])
	for i in range(puertas):  # puertas a ambos lados, repartidas, con su ventana
		var zp := z0 - cuerpo * 0.5 + cuerpo * (float(i) + 0.5) / float(puertas)
		_caja(st, Vector3(0, -h * 0.04, zp), Vector3(w * 0.99, h * 0.78, minf(cuerpo * 0.09, l * 0.1)), f["puerta"])
		_caja(st, Vector3(0, h * 0.14, zp), Vector3(w * 0.995, h * 0.3, minf(cuerpo * 0.05, l * 0.06)), VIDRIO)
	for zc in [-0.25, 0.25]:  # equipos de aire acondicionado en el techo
		_caja(st, Vector3(0, h * 0.68, z0 + cuerpo * zc), Vector3(w * 0.42, h * 0.1, cuerpo * 0.16), (f["techo"] as Color).darkened(0.12))
	_caja(st, Vector3(0, -h * 0.58, z0), Vector3(w * 0.82, h * 0.16, cuerpo * 0.9), f["bajo"])  # bajos
	var negro := Color(0.08, 0.08, 0.09)
	for zr in [-0.33, 0.33]:  # ruedas del bus, a los lados; bogies del tren, bajo la caja
		if bool(f.get("ruedas", false)):
			_caja(st, Vector3(0, -h * 0.55, z0 + cuerpo * zr), Vector3(w * 1.0, h * 0.24, cuerpo * 0.14), negro)
		else:
			_caja(st, Vector3(0, -h * 0.6, z0 + cuerpo * zr), Vector3(w * 0.9, h * 0.22, cuerpo * 0.18), negro)
	if bool(f.get("pantografo", false)) and (frente or tipo == "tranvia"):
		var zp := z0 + cuerpo * 0.12
		_caja(st, Vector3(0, h * 0.95, zp), Vector3(w * 0.55, h * 0.035, l * 0.025), FUELLE)  # mesilla de contacto
		_caja(st, Vector3(0, h * 0.8, zp + l * 0.035), Vector3(w * 0.05, h * 0.3, l * 0.012), FUELLE, Basis(Vector3.RIGHT, 0.5))


static func _caja(st: SurfaceTool, c: Vector3, t: Vector3, col: Color, giro := Basis.IDENTITY) -> void:
	## Seis caras de una caja de centro c y tamaño t (con un giro opcional), del color col.
	var e := t * 0.5
	var v: Array[Vector3] = []
	for i in range(8):
		v.append(c + giro * Vector3(e.x * (1.0 if i & 1 else -1.0), e.y * (1.0 if i & 2 else -1.0), e.z * (1.0 if i & 4 else -1.0)))
	var normales := [Vector3.BACK * -1.0, Vector3.BACK, Vector3.DOWN, Vector3.UP, Vector3.LEFT, Vector3.RIGHT]
	var caras := [[0, 2, 3, 1], [4, 5, 7, 6], [0, 1, 5, 4], [2, 6, 7, 3], [0, 4, 6, 2], [1, 3, 7, 5]]
	for k in range(6):
		st.set_color(col)
		st.set_normal(giro * (normales[k] as Vector3))
		for i in [0, 1, 2, 0, 2, 3]:
			st.add_vertex(v[caras[k][i]])
