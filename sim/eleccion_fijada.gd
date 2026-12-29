class_name EleccionFijada
extends RefCounted
## §R9b (29-dic-2026): resultado de una elección presidencial que un guardado migrado de otra versión de los datos conserva. La
## elección se vota igual (mismo azar, mismo Congreso); si el guardado viejo ganó, pasó a segunda vuelta o perdió, ese resultado
## se impone aunque con los datos nuevos hubiera salido otro. La entrada «eleccion» guarda «fijar» para reproducirse igual después
## y la acción del registro lleva «fijada», que los hitos anotan (NOTA). Sin `fijar` (toda partida normal) no cambia nada.

const RESULTADOS := ["electo", "balotaje", "derrota"]
const NOTA := "(resultado conservado de tu versión anterior)"


static func resolver(fijar: String, ronda: int, electo: bool, balotaje: bool) -> Array:
	## [electo, balotaje, fijada]: lo votado o, con `fijar` («electo», «balotaje» solo en 1ª vuelta, «derrota»), ese resultado.
	## `fijada` es true solo si el resultado impuesto difiere del votado. Un `fijar` desconocido (o «balotaje» en 2ª vuelta) se ignora.
	if not fijar in RESULTADOS or (fijar == "balotaje" and ronda != 1):
		return [electo, balotaje, false]
	var e := fijar == "electo"
	var b := fijar == "balotaje"
	return [e, b, e != electo or b != balotaje]


static func registrar(estado: EstadoSimulacion, fijar: String, fijada: bool, accion: Dictionary) -> void:
	## Anota la acción «eleccion_presidencial» (con «fijada» solo si se impuso un resultado) y la entrada «eleccion» del guardado.
	if fijada:
		accion["fijada"] = true
	estado.registrar_accion("eleccion_presidencial", accion)
	estado.registrar_entrada("eleccion", {"fijar": fijar} if fijada else {})


static func nota(detalle: Dictionary) -> String:
	## Anotación del hito de una elección cuyo resultado se conservó de la versión anterior ("" si no).
	return NOTA if bool(detalle.get("fijada", false)) else ""
