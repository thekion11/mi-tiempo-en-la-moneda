class_name RecorridoPilares
extends RefCounted
## Pilares y huella en el suelo de los tramos en alto (viaducto o puente) de la línea nueva de RecorridoObra3D. Con niveles por
## tramo (RecorridoFicha), solo donde la línea va en alto; sin niveles, en toda una línea elevada. Solo presentación.


static func armar(o: Node, traz: Array, niveles: Array) -> void:
	var pil: Array[Transform3D] = []
	var largos: Array[float] = o.get("_largos")
	var lod: float = o.get("_lod")
	var centro: Vector2 = o.get("_centro")
	var d := 0.0
	while d < largos[-1]:
		var p: Vector3 = o.call("_en", d / largos[-1])
		var suelo: float = o.call("_alto", centro.x + p.x * o.M_POR_U / o.REAL_W_M, centro.y + p.z * o.M_POR_U / o.REAL_H_M)
		var h := p.y - suelo
		if h > o.ALTO_VIADUCTO * 0.5:  # bajo eso, la línea va en superficie o bajo tierra: sin pilar
			pil.append(Transform3D(Basis().scaled(Vector3(0.4 * lod, h, 0.4 * lod)), Vector3(p.x, suelo + h * 0.5, p.z)))
		d += 4.0 * lod
	var grosor: RecorridoGrosor = o.get("grosor")
	var nodo: Node3D = o.get("_trazado_nodo")
	nodo.add_child(o.call("_multi", pil, grosor.material(Tema.GRIS_CLARO, true)))
	var sombra: Array[Transform3D] = []  # la huella del viaducto en el suelo
	for k in range(traz.size() - 1):
		if niveles.is_empty() or RecorridoFicha.elevado_en(niveles, k):
			sombra.append(o.call("_tramo", o.call("_pos", traz[k], 0.1), o.call("_pos", traz[k + 1], 0.1), o.ANCHO_NUEVA * lod, 0.02))
	nodo.add_child(o.call("_multi", sombra, grosor.material(Tema.BORDE_CLARO.darkened(0.25), false), Array([], TYPE_COLOR, "", null), true))
