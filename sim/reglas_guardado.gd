class_name ReglasGuardado
extends RefCounted
## Con qué reglas sigue una partida. Una empezada antes de un cambio de reglas termina con las de antes, y así su historial se rehace sin perder
## decisiones: al cargarla queda en el partido `reglas` = la versión del guardado en que partió (Partida._crear_para_reproducir). Una partida
## nueva no lleva la marca y juega con las de hoy. Para sumar un cambio: subir ValidarGuardado.VERSION y preguntar aquí por esa versión.

const MARCA := "reglas"
const TRIBUNAL := 22  # 29-dic-2026: el Tribunal Ambiental revisa líneas y dicta su fallo (InstitucionesNuevas)
const DESDE := 22  # la primera versión que guarda la marca: lo anterior se marca al cargar


static func rige(e: EstadoSimulacion, version: int) -> bool:
	## ¿Vale en esta partida lo que cambió en esa versión?
	return not e.partido.has(MARCA) or int(e.partido[MARCA]) >= version


static func marcar(partido: Dictionary, version: int) -> Dictionary:
	## El partido de un guardado, con la marca si viene de antes (una copia; el mismo si no hace falta).
	return partido.merged({MARCA: version}) if version < DESDE and not partido.has(MARCA) else partido
