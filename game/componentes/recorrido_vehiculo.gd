class_name RecorridoVehiculo
extends RefCounted
## El vehículo que recorre la línea al final de la inauguración, según la obra: Metro (seis coches), tren (ocho coches con
## la mitad baja del color de la línea), tranvía (cuatro coches cortos con pantógrafo) o bus articulado (cuatro tramos oscuros con la franja del color de
## la línea). Carrocería oscura con franja del color de la línea y ventanas claras. `escala` lo agranda en la vista final para que se
## vea (en el video de referencia el tren también va exagerado). Solo presentación.

const FORMAS := {
	# coches cortos y más: un coche largo y recto se salía de una curva cerrada (la flecha crece con el cuadrado del largo)
	"metro": {"coches": 6, "ancho": 0.9, "alto": 0.7, "largo": 1.2, "hueco": 0.1},
	"tren": {"coches": 8, "ancho": 1.0, "alto": 0.85, "largo": 1.45, "hueco": 0.12},
	"tranvia": {"coches": 4, "ancho": 0.8, "alto": 0.7, "largo": 0.95, "hueco": 0.06},
	"bus": {"coches": 4, "ancho": 0.6, "alto": 0.62, "largo": 0.62, "hueco": 0.03},
}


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


static func armar(padre: Node3D, tipo: String, color: Color, escala: float, mat: Callable, ancho := 0.0) -> Array[MeshInstance3D]:
	## mat: Callable(color: Color) -> Material. `escala` agranda el largo; `ancho` (si no es 0) fija el ancho y el alto, para que
	## el vehículo vaya en proporción con la línea aunque se alargue para verse en la vista final. Devuelve los coches, ocultos.
	var f: Dictionary = FORMAS.get(tipo, FORMAS["metro"])
	var res: Array[MeshInstance3D] = []
	var w := ancho if ancho > 0.0 else float(f["ancho"]) * escala
	var h := w * float(f["alto"]) / float(f["ancho"]) * 0.25  # bajo: con la cámara inclinada un coche alto parecía salirse de la línea
	var l := float(f["largo"]) * escala
	for k in range(int(f["coches"])):
		var coche := _caja(Vector3(w, h, l), mat.call(Tema.TINTA))  # techo oscuro: un tren macizo sobre su línea, que asoma a los lados
		if tipo in ["tren", "bus"]:
			coche.add_child(_caja(Vector3(w * 1.04, h * 0.42, l * 0.98), mat.call(color), Vector3(0, -h * 0.29, 0)))
		else:
			coche.add_child(_caja(Vector3(w * 1.04, h * 0.23, l * 0.96), mat.call(color), Vector3(0, -h * 0.17, 0)))
		coche.add_child(_caja(Vector3(w * 1.04, h * 0.26, l * 0.84), mat.call(Tema.CREMA), Vector3(0, h * 0.2, 0)))  # ventanas
		coche.add_child(_caja(Vector3(w * 0.34, h * 0.1, l * 0.86), mat.call(Tema.CREMA), Vector3(0, h * 0.52, 0)))  # franja clara en el techo
		if k == 0:  # el frente del primer coche, claro y ancho: se lee hacia dónde va
			coche.add_child(_caja(Vector3(w * 0.8, h * 0.12, l * 0.1), mat.call(Tema.CREMA), Vector3(0, h * 0.53, -l * 0.44)))
		if tipo == "tranvia":
			coche.add_child(_caja(Vector3(w * 0.1, h * 0.35, l * 0.3), mat.call(Tema.TINTA), Vector3(0, h * 0.65, 0)))
		coche.visible = false
		padre.add_child(coche)
		res.append(coche)
	return res


static func _caja(tam: Vector3, m: Material, pos := Vector3.ZERO) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var b := BoxMesh.new()
	b.size = tam
	mi.mesh = b
	mi.material_override = m
	mi.position = pos
	return mi
