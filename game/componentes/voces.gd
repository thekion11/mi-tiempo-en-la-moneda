class_name Voces
extends RefCounted
## Voces cortas de los personajes (dueño, 14-dic-2026: «Voces: líneas habladas cortas para los ministros principales, hechas con
## ElevenLabs»; 15-dic-2026: una voz distinta por personaje). Cuando una línea de diálogo (DialogoPersonaje) o un aviso
## (AvisoPersonaje) de uno de los 9 roles del Elenco o de una figura del elenco ampliado con voz propia (PERSONAJES) aparece,
## suena una frase de 1 a 3 s que calza con su ánimo («Tenemos un problema.», «¡Buenas noticias!»…). No suena en cada línea:
## hay una pausa global y otra por personaje, y la frase sale de un hash del texto (la misma línea, la misma frase).
## Los clips son OGG Vorbis mono en game/audio/voces/<rol o id>/<categoria>_<n>.ogg (guion y voces en
## tools/audio/voces_guion.json, conversión con tools/audio/importar_voces.py). Sin clips, no suena nada. Respeta Ajustes › Sonido
## y Ajustes › Voces, tiene volumen propio (AjustesEscritorio.voces, bus «Voces») y baja la música AGACHE_DB mientras habla.
## Solo presentación.

const BUS := "Voces"
const RUTA := "res://game/audio/voces/%s/%s_%d.ogg"
const ROLES := ["asistente", "jefe_gabinete", "hacienda", "vocera", "redes", "empresas", "congreso", "mundo", "oposicion"]
## Figuras del elenco ampliado (data/elenco_ampliado.json) con voz propia, por su id: las líneas que traen ese «id» o «voz»
## suenan con su voz y no con la del rol de su grupo (un periodista no habla con la voz de la vocera).
const PERSONAJES := ["irarrazabal", "fuentealba", "echeverria", "garrido", "riesco", "baeza", "benavente", "riquelme", "correa", "toledo"]
const CATEGORIAS := ["saludo", "acuerdo", "contento", "preocupado", "molesto"]
const POR_ANIMO := {"neutral": ["saludo", "acuerdo"], "contento": ["contento"], "preocupado": ["preocupado"], "molesto": ["molesto"]}
const MAX_TOMAS := 3  # se buscan <categoria>_1 a _3
const PAUSA_MS := 8000  # entre dos voces cualesquiera: una charla de varias líneas suena solo al empezar
const PAUSA_ROL_MS := 30000  # el mismo personaje no repite antes de esto
const VOLUMEN_DB := -2.0  # sobre los efectos (-6 dB) y la música (-17 dB)
const AGACHE_DB := -6.0  # la música baja esto mientras suena una voz

static var _jugador: AudioStreamPlayer
static var _catalogo: Dictionary = {}  # rol o id -> categoria -> Array[String] de rutas que existen (caché)
static var _forzado := false  # las pruebas ponen un catálogo a mano
static var _ultimo_ms: int = -1000000
static var _ultimo_rol: Dictionary = {}  # rol -> ms
static var agachada := false  # la música está bajada por una voz (AjustesEscritorio.aplicar_volumenes lo suma)
static var ultima: String = ""  # ruta de la última voz pedida (pruebas)


## Crea el bus y el reproductor (en headless no: la lógica de elección sigue funcionando y no suena nada).
static func iniciar(raiz: Node) -> void:
	asegurar_bus()
	if DisplayServer.get_name() == "headless" or (_jugador != null and is_instance_valid(_jugador)):
		return
	_jugador = AudioStreamPlayer.new()
	_jugador.name = "Voces"
	_jugador.bus = BUS
	_jugador.volume_db = VOLUMEN_DB
	_jugador.finished.connect(func() -> void: agachar(false))
	raiz.add_child(_jugador)


## Crea el bus de las voces si no existe.
static func asegurar_bus() -> void:
	if AudioServer.get_bus_index(BUS) < 0:
		AudioServer.add_bus()
		AudioServer.set_bus_name(AudioServer.bus_count - 1, BUS)
		AudioServer.set_bus_send(AudioServer.bus_count - 1, Idioma.t("Master"))
		AjustesEscritorio.aplicar_volumenes()


## ¿Pueden sonar voces? Sonido encendido, Voces encendidas y volumen de voces mayor que cero.
static func activas() -> bool:
	return Ajustes.sonido and Ajustes.leer("voces") and AjustesEscritorio.voces > 0.001  # §R9: en inglés, apagadas hasta que las enciendas


## ¿Tiene voz propia esta clave (rol del Elenco o id del elenco ampliado)?
static func tiene(clave_voz: String) -> bool:
	return ROLES.has(clave_voz) or PERSONAJES.has(clave_voz)


## Clave de voz de una línea de DialogoPersonaje o AvisoPersonaje: su «voz» si la trae (aunque esté vacía: entonces calla), su
## «id» si es una figura con voz propia, y si no, su «rol».
static func clave(l: Dictionary) -> String:
	if l.has("voz"):
		return String(l["voz"])
	var id := String(l.get("id", ""))
	return id if PERSONAJES.has(id) else String(l.get("rol", ""))


## Categorías de frase para un ánimo (neutral, contento, preocupado, molesto; cualquier otro cuenta como neutral).
static func categorias(animo: String) -> Array:
	return POR_ANIMO.get(RostroPixel.expresion(animo), POR_ANIMO["neutral"])


## Rutas de los clips que existen para un rol y una categoría.
static func clips(rol: String, categoria: String) -> Array:
	if not _forzado and not _catalogo.has(rol):
		var por_cat := {}
		if tiene(rol):
			for c in CATEGORIAS:
				var hay: Array = []
				for n in range(1, MAX_TOMAS + 1):
					var r := RUTA % [rol, c, n]
					if ResourceLoader.exists(r):
						hay.append(r)
				por_cat[c] = hay
		_catalogo[rol] = por_cat
	return (_catalogo.get(rol, {}) as Dictionary).get(categoria, [])


## Clip para un rol, un ánimo y el texto de la línea: siempre el mismo para la misma línea ("" si el rol no tiene voz para ese ánimo).
static func elegir(rol: String, animo: String, texto: String) -> String:
	var pozo: Array = []
	for c in categorias(animo):
		pozo.append_array(clips(rol, String(c)))
	if pozo.is_empty():
		return ""
	return String(pozo[posmod(("%s|%s" % [rol, texto]).hash(), pozo.size())])


## ¿Ya pasó la pausa global y la del rol?
static func libre(rol: String, ahora_ms: int) -> bool:
	return ahora_ms - _ultimo_ms >= PAUSA_MS and ahora_ms - int(_ultimo_rol.get(rol, -1000000)) >= PAUSA_ROL_MS


## Una línea de `rol` (o de la clave de voz de un personaje, ver clave()) con ánimo `animo` aparece en pantalla: suena su
## frase si toca. Devuelve la ruta elegida o "" si calla.
## `ahora_ms` negativo usa el reloj del motor (las pruebas pasan el suyo).
static func hablar(rol: String, animo: String, texto: String, ahora_ms: int = -1) -> String:
	if not activas() or not tiene(rol):
		return ""
	var ahora := Time.get_ticks_msec() if ahora_ms < 0 else ahora_ms
	if not libre(rol, ahora):
		return ""
	var ruta := elegir(rol, animo, texto)
	if ruta == "":
		return ""
	_ultimo_ms = ahora
	_ultimo_rol[rol] = ahora
	ultima = ruta
	_reproducir(ruta)
	return ruta


static func _reproducir(ruta: String) -> void:
	if _jugador == null or not is_instance_valid(_jugador) or not ResourceLoader.exists(ruta):
		return
	var s: Variant = load(ruta)
	if not s is AudioStream:
		return
	_jugador.stream = s
	_jugador.play()
	agachar(true)


## Baja (o devuelve) la música mientras suena una voz.
static func agachar(on: bool) -> void:
	agachada = on
	AjustesEscritorio.aplicar_volumenes()


## Corta la voz en curso (al cambiar Ajustes o al pasar a segundo plano).
static func callar() -> void:
	if _jugador != null and is_instance_valid(_jugador) and _jugador.playing:
		_jugador.stop()
	if agachada:
		agachar(false)


## Solo pruebas: catálogo a mano ({rol: {categoria: [rutas]}}) o, con {}, vuelve a buscar los archivos; reinicia las pausas.
static func reiniciar(catalogo: Dictionary = {}) -> void:
	_forzado = not catalogo.is_empty()
	_catalogo = catalogo.duplicate(true)
	_ultimo_ms = -1000000
	_ultimo_rol.clear()
	ultima = ""
