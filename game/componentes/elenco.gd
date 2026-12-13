class_name Elenco
extends RefCounted
## Elenco por omisión de los personajes que hablan con el jugador (asistente de la semana, jefatura de gabinete, Hacienda,
## vocería, redes, empresas del Estado, enlace con el Congreso y Cancillería). Todos son personajes ficticios con nombres
## inventados (CLAUDE.md §2: «personajes de pantalla ficticios»); cualquier parecido con una persona real es casual.
## Cada ficha trae el nombre, el rol de PersonajePixel (su accesorio) y el cargo legible. Cuando la partida tiene un
## ministro real para ese cargo, `con_nombre` usa su nombre y un cargo sin género (no se adivina por el nombre).
## Solo presentación.

const FICHAS := {
	"asistente": {"nombre": "Catalina Fuenzalida", "rol": "asistente", "cargo": "Asistente de agenda presidencial", "neutro": "Agenda presidencial"},
	"jefe_gabinete": {"nombre": "Joaquín Bustos Araya", "rol": "jefe_gabinete", "cargo": "Jefe de Gabinete", "neutro": "Jefatura de Gabinete"},
	"hacienda": {"nombre": "Macarena Lillo Contreras", "rol": "hacienda", "cargo": "Ministra de Hacienda", "neutro": "Ministerio de Hacienda"},
	"vocera": {"nombre": "Daniela Pino Saavedra", "rol": "vocera", "cargo": "Ministra Vocera de Gobierno", "neutro": "Vocería de Gobierno"},
	"redes": {"nombre": "Benjamín Tapia", "rol": "redes", "cargo": "Encargado de redes sociales", "neutro": "Equipo de redes sociales"},
	"empresas": {"nombre": "Héctor Gallardo Rojas", "rol": "empresas", "cargo": "Presidente del Sistema de Empresas Públicas", "neutro": "Sistema de Empresas Públicas"},
	"congreso": {"nombre": "Rosa Vergara Molina", "rol": "congreso", "cargo": "Jefa de bancada y enlace legislativo", "neutro": "Enlace legislativo"},
	"mundo": {"nombre": "Ignacio Cifuentes Lagos", "rol": "mundo", "cargo": "Canciller", "neutro": "Cancillería"},
	"oposicion": {"nombre": "Gonzalo Pereira Muñoz", "rol": "oposicion", "cargo": "Jefe de la oposición", "neutro": "Oposición"},
}


## Roles con ficha.
static func roles() -> Array:
	return FICHAS.keys()


## Ficha por omisión de un rol: {"nombre", "rol", "cargo"}. Un rol desconocido devuelve un asesor genérico.
static func de(rol: String) -> Dictionary:
	if not FICHAS.has(rol):
		return {"nombre": "Asesor de La Moneda", "rol": "ministro", "cargo": "Asesoría presidencial"}
	var f: Dictionary = FICHAS[rol]
	return {"nombre": f["nombre"], "rol": f["rol"], "cargo": f["cargo"]}


## Ficha con el nombre del personaje de la partida (p. ej. el ministro de Hacienda nombrado). Si el nombre viene vacío,
## devuelve la ficha por omisión. El cargo queda sin género porque el nombre no dice cómo se identifica la persona.
static func con_nombre(rol: String, nombre_real: String) -> Dictionary:
	var f := de(rol)
	var limpio := nombre_real.strip_edges()
	if limpio.is_empty():
		return f
	f["nombre"] = limpio
	f["cargo"] = String(FICHAS[rol]["neutro"]) if FICHAS.has(rol) else String(f["cargo"])
	return f


## Cargo legible de un rol (para las líneas de diálogo que no traen «cargo»).
static func cargo(rol: String) -> String:
	return String(de(rol)["cargo"])


## Línea de diálogo lista para DialogoPersonaje.decir: el personaje por omisión del rol dice `texto`.
static func linea(rol: String, texto: String, nombre_real: String = "") -> Dictionary:
	var f := con_nombre(rol, nombre_real)
	return {"quien": f["nombre"], "rol": f["rol"], "cargo": f["cargo"], "texto": texto}
