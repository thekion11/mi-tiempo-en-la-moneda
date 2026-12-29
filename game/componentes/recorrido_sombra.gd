class_name RecorridoSombra
extends RefCounted
## Sombra suave de la línea nueva de RecorridoObra3D, como en el video de referencia: una cinta beige oscura en el suelo, corrida
## hacia donde no da el sol, que crece con la línea (mismo orden de tramos, así comparte visible_instance_count). Los tramos en alto
## ya tienen su huella (RecorridoPilares). Solo presentación.

const CORRE := Vector3(0.09, 0.0, 0.11)  # hacia dónde cae la sombra (sol fijo del noroeste), en unidades de 1 de grosor


static func armar(o: Node, camino: Array[Vector3], ancho: float) -> MultiMesh:
	var lod: float = o.get("_lod")
	var centro: Vector2 = o.get("_centro")
	var tramos: Array[Transform3D] = []
	var suelos: Array[float] = []
	for p in camino:
		suelos.append(o.call("_alto", centro.x + p.x * o.M_POR_U / o.REAL_W_M, centro.y + p.z * o.M_POR_U / o.REAL_H_M))
	for k in range(camino.size() - 1):
		var a := camino[k]
		var b := camino[k + 1]
		var en_alto: bool = a.y - suelos[k] > o.ALTO_VIADUCTO * 0.5
		var ya: float = a.y - 0.03 if not en_alto else suelos[k] + 0.08  # en alto, la huella va sobre el suelo y algo más corrida
		var yb: float = b.y - 0.03 if not en_alto else suelos[k + 1] + 0.08
		var corre: Vector3 = CORRE * lod * (3.0 if en_alto else 1.0)
		tramos.append(o.call("_tramo", Vector3(a.x, ya, a.z) + corre, Vector3(b.x, yb, b.z) + corre, ancho * 1.12, 0.01))
	var grosor: RecorridoGrosor = o.get("grosor")
	var nodo: MultiMeshInstance3D = o.call("_multi", tramos, grosor.material(Tema.BORDE_CLARO.darkened(0.18), false), Array([], TYPE_COLOR, "", null), true)
	(o.get("_trazado_nodo") as Node).add_child(nodo)
	nodo.multimesh.visible_instance_count = 0
	return nodo.multimesh
