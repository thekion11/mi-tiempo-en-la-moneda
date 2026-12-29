class_name RecorridoAndenes
extends RefCounted
## Andenes de las estaciones de la línea nueva de RecorridoObra3D (cuarto repaso del 29-dic: de cerca, el tren entraba en el aro de
## la estación y parecía atravesarla). De cerca, cada estación es un par de andenes a los lados de la vía, del largo del tren, y el
## aro se encoge hasta desaparecer; de lejos (vista de la ciudad y final) vuelve el aro y los andenes no se ven. Solo presentación.

const LARGO := 2.6  # unidades (el tren de seis coches mide ~2,9): el tren se detiene entre los dos andenes
const ANCHO := 0.16
const ALTO := 0.05


static func armar(o: Node, estaciones: Array) -> MultiMesh:
	## Un MultiMesh con dos andenes por estación (en el orden de `estaciones`, instancias 2k y 2k + 1), ocultos hasta que llega la línea.
	var lod: float = o.get("_lod")
	var tr: Array[Transform3D] = []
	for e in estaciones:
		var s := float(e["s"])
		var a: Vector3 = o.call("_en", maxf(s - 0.004, 0.0))
		var b: Vector3 = o.call("_en", minf(s + 0.004, 1.0))
		var p: Vector3 = o.call("_en", s)
		var dir := (b - a) * Vector3(1, 0, 1)
		dir = dir.normalized() if dir.length() > 0.0001 else Vector3.FORWARD
		var lado := dir.cross(Vector3.UP).normalized() * (float(o.get("ANCHO_NUEVA")) * lod * 0.5 + ANCHO * 0.5 + 0.03)
		var base := Basis.looking_at(dir, Vector3.UP)
		for k in [-1.0, 1.0]:
			tr.append(Transform3D(base.scaled_local(Vector3(ANCHO, ALTO, LARGO) * lod), p + lado * k + Vector3(0, ALTO * 0.5, 0)))
	var grosor: RecorridoGrosor = o.get("grosor")
	var nodo: MultiMeshInstance3D = o.call("_multi", tr, grosor.material(Tema.CREMA.darkened(0.06), false), Array([], TYPE_COLOR, "", null), false)
	(o.get("_trazado_nodo") as Node).add_child(nodo)
	var mm := nodo.multimesh
	for i in mm.instance_count:
		mm.set_instance_transform(i, Transform3D(Basis.from_scale(Vector3.ONE * 0.0001), tr[i].origin))
	mm.set_meta("andenes", tr)
	return mm


static func poner(mm: MultiMesh, k: int, visible: bool) -> void:
	## Muestra u oculta los dos andenes de la estación k.
	var tr: Array = (mm.get_meta("andenes") if mm.has_meta("andenes") else [])
	for j in [2 * k, 2 * k + 1]:
		if j < mm.instance_count and j < tr.size():
			mm.set_instance_transform(j, tr[j] if visible else Transform3D(Basis.from_scale(Vector3.ONE * 0.0001), (tr[j] as Transform3D).origin))
