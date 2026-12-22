class_name Nativo
extends RefCounted
## Extensión nativa OPCIONAL de la simulación (GDExtension en C++, carpeta nativo/; docs/NATIVO.md). Dueño, 15-dic-2026: «Reescribir
## en C++» (para bajar la semana de 2 ms a menos de 1 ms). Algunos cálculos semanales caros tienen una ruta nativa que da exactamente el
## mismo resultado que su ruta GDScript; la ruta GDScript sigue siendo la referencia y la única en web y donde no hay binario.
## Se decide una vez por proceso: la clase nativa existe (Godot cargó la biblioteca de esta plataforma), su versión es la que este
## código espera (un binario viejo se ignora) y no se pidió la ruta GDScript (variable de entorno SIM_SIN_NATIVO=1, o
## `Nativo.forzar_gdscript = true` en las pruebas que comparan las dos rutas).

const VERSIONES := {"NucleoPrensa": 2, "NucleoTendencia": 1, "NucleoMazo": 3, "NucleoRegiones": 1, "NucleoEventos": 1, "NucleoPersonajes": 2, "NucleoVoz": 1, "NucleoEconomia": 1, "NucleoExterior": 1}  ## versión de cada clase nativa que este código sabe llamar (la misma que su VERSION_* en C++)

static var forzar_gdscript := false  ## pruebas: true = usar siempre la ruta GDScript (se lee al crear cada motor)
static var _hay := {}


static func disponible(clase: String) -> bool:
	## ¿Hay ruta nativa para `clase` en esta plataforma y con la versión esperada? (falso con forzar_gdscript o SIM_SIN_NATIVO=1).
	if forzar_gdscript:
		return false
	if not _hay.has(clase):
		var ok := OS.get_environment("SIM_SIN_NATIVO") == "" and VERSIONES.has(clase) and ClassDB.class_exists(clase)
		if ok:
			var o: Object = ClassDB.instantiate(clase)
			ok = o != null and o.has_method("version") and int(o.call("version")) == int(VERSIONES[clase])
		_hay[clase] = ok
	return bool(_hay[clase])


static func crear(clase: String) -> Object:
	## Instancia de la clase nativa, o null si no hay ruta nativa (ver disponible()).
	return ClassDB.instantiate(clase) if disponible(clase) else null
