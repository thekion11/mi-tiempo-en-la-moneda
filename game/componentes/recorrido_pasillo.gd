class_name RecorridoPasillo
## La combinación de una estación nueva con una existente cercana, como en los planos del metro: una píldora blanca con borde
## oscuro que une los dos andenes. Ocupa solo el ancho de un andén, así que no tapa las líneas que pasan al lado.


static func armar(mapa: RecorridoObra3D, a: Vector3, b: Vector3, radio: float, borde: float, alto: float) -> Node3D:
	## Píldora de a a b (en planta, a la altura de a): dos andenes redondos y la barra entre ellos, blancos con borde oscuro,
	## hechos con las mismas piezas que el resto del mapa (discos y tramos). Devuelve el nodo, oculto.
	var nodo := Node3D.new()
	var b2 := Vector3(b.x, a.y, b.z)
	var pts: Array[Vector3] = [a, b2]
	for capa in [[radio + borde, alto - 0.04, Tema.TINTA], [radio, alto, Tema.CREMA]]:  # primero el borde, más bajo; encima el relleno
		var r: float = capa[0]
		var h: float = capa[1]
		nodo.add_child(mapa._discos(pts, r, h, mapa.grosor.material(capa[2], true)))
		nodo.add_child(ComiteMapa3D._multi([mapa._tramo(a, b2, 2.0 * r, h)] as Array[Transform3D], mapa.grosor.material(capa[2], false)))
	nodo.visible = false
	mapa._trazado_nodo.add_child(nodo)
	return nodo


static func sin_repetir(combina: Array) -> Array:
	## Las insignias de combinación sin repetir la misma línea (dos estaciones cercanas de la L2 dan una sola «2»).
	var vistos := {}
	var unicas: Array = []
	for c in combina:
		if not vistos.has(c["texto"]):
			vistos[c["texto"]] = true
			unicas.append(c)
	return unicas


static func combinaciones(estaciones: Array, previas: Array) -> Array:
	## [estación nueva, la otra más cercana] de cada estación nueva que tiene otra (del Metro o de una línea del jugador) a menos de
	## NombresEstacion.COMBINA_M.
	var otras: Array = []
	for e in UrbanoBase.datos().get("estaciones", []):
		otras.append(e["p"])
	for pv in previas:
		otras.append_array(pv["linea"].get("estaciones", []))
	var res: Array = []
	for p in estaciones:
		var mejor: Array = []
		for o in otras:
			if NombresEstacion.metros(p, o) < NombresEstacion.COMBINA_M and (mejor.is_empty() or NombresEstacion.metros(p, o) < NombresEstacion.metros(p, mejor)):
				mejor = o
		if not mejor.is_empty():
			res.append([p, mejor])
	return res
