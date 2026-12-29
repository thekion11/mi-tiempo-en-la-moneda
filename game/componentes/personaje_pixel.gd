class_name PersonajePixel
extends Control
## Busto de pixel art de un personaje (asesores, ministros, asistente, figuras de la oposición): caricatura con cara propia y
## reconocible, al estilo de un blog de desarrollo de RPG (pedidos del dueño del 9-dic-2026, «los personajes deben tener forma
## física», y del 14-dic-2026, «que cada personaje, sobre todo los ministros, tenga su propia cara, con expresiones»).
## La cara sale de RostroRasgos (determinista: misma clave, misma cara; ningún personaje del catálogo repite cara) y se dibuja con
## RostroPixel en una cuadrícula de COLUMNAS × FILAS cuadrados de `escala` px (escalado entero, sin suavizado). Cuatro expresiones
## (neutral, contento, molesto, preocupado) que salen de la línea de diálogo o del ánimo de la partida (Animo). Vive: se mece 1 px,
## parpadea cada 3 a 5 s y mueve la boca mientras `hablando` es true. Sin animaciones (Movimiento falso, ahorro de batería o
## Reducir movimiento) o con `animado` en false queda quieto; oculto no procesa (#228). `encuadre` recorta: «busto» (todo),
## «medio» (cabeza y hombros, listas), «cara» (solo la cabeza, botones redondos) o «torso» (la ropa). Solo presentación.

const COLUMNAS := RostroPixel.COLUMNAS
const FILAS := RostroPixel.FILAS
const ROLES: Array[String] = ["asistente", "jefe_gabinete", "hacienda", "vocera", "redes", "empresas", "congreso", "mundo",
	"ministro", "presidente", "oposicion"]
const PEINADOS: Array[String] = ["corto", "raya", "atras", "copete", "rapado", "entradas", "coronilla", "calvo", "rizado", "despeinado",
	"melena", "largo", "tomate", "cola", "ondulado", "pixie", "flequillo", "rizado_largo"]
## Recortes de la cuadrícula: x = columna, y = fila, tamaño en celdas.
const ENCUADRES := {"busto": Rect2i(0, 0, 32, 36), "medio": Rect2i(3, 4, 26, 28), "cara": Rect2i(4, 2, 24, 24), "torso": Rect2i(4, 14, 24, 22)}
const BOCA_CADA := 0.12  # segundos entre abrir y cerrar la boca al hablar
const VAIVEN_HZ := 0.55  # ciclos por segundo del vaivén

## Nombre del personaje: busca su cara en el catálogo (alias o nombre) o es la semilla de su aspecto.
var nombre: String = "":
	set(v):
		nombre = v
		_cambio(true)
## Rol (ver ROLES): agrega el accesorio del Elenco a los personajes que no son del catálogo de datos.
var rol: String = "":
	set(v):
		rol = v
		_cambio(true)
## Id de datos (data/ministros.json, asesores.json, elenco_ampliado.json): manda sobre el nombre para elegir la cara.
var id: String = "":
	set(v):
		id = v
		_cambio(true)
## Pistas para un personaje fuera del catálogo: {"alias", "estilo", "retrato": {pelo, piel, lentes, barba, edad, canas}} y, para quien
## juega, "cara": lo que lleva puesto mientras la elige (sin ella, la guardada: CaraJugador).
var pistas: Dictionary = {}:
	set(v):
		pistas = v
		_cambio(true)
## Premios visuales de tu retrato (PremiosVisuales): {id: true}. El marco y el fondo solo donde se pide; el ribete, en toda banda tuya.
var premios: Dictionary = {}:
	set(v):
		premios = v
		queue_redraw()
## Tamaño de cada pixel de la cuadrícula, en px de pantalla.
var escala: int = 5:
	set(v):
		escala = maxi(1, v)
		_medida()
		queue_redraw()
## Recorte (ver ENCUADRES).
var encuadre: String = "busto":
	set(v):
		encuadre = v if ENCUADRES.has(v) else "busto"
		_medida()
		queue_redraw()
## Peinado forzado (índice de PEINADOS); -1 lo elige la cara.
var peinado: int = -1:
	set(v):
		peinado = v
		_cambio(true)
## Mientras es true la boca se abre y se cierra (texto que se escribe).
var hablando: bool = false:
	set(v):
		hablando = v
		if not v:
			_boca_abierta = false
		_cambio(false)
## false: retrato quieto (listas largas); no procesa nunca.
var animado: bool = true:
	set(v):
		animado = v
		if is_inside_tree():
			set_process(v and is_visible_in_tree())

var _emocion := "neutral"
var _rasgos: Dictionary = {}
var _clave := ""
var _rejilla: Array[PackedInt32Array] = []
var _colores: Array[Color] = []
var _sucio_rasgos := true
var _sucio := true
var _tiempo := 0.0
var _proximo_parpadeo := 3.5
var _parpado := 0.0  # > 0 mientras el ojo está cerrado
var _boca_abierta := false
var _reloj_boca := 0.0
var _bob := 0.0
var _tex: ImageTexture
var _tex_encuadre := ""  # recorte con que se armó _tex ("" = hay que rehacerla)
static var _texturas: Dictionary = {}  # firma -> ImageTexture: la misma cara con el mismo gesto se arma una sola vez
const MAX_TEXTURAS := 256  # de 4,5 KB cada una como máximo


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_medida()
	ProcesoVisible.atar(self, null, _reposo)


func _medida() -> void:
	var rc: Rect2i = ENCUADRES[encuadre]
	custom_minimum_size = Vector2(rc.size.x * escala, rc.size.y * escala)


func _reposo() -> bool:
	if _bob != 0.0 or _parpado > 0.0:
		_bob = 0.0
		_parpado = 0.0
		_cambio(false)
	return animado


func _cambio(rasgos_tambien: bool) -> void:
	_sucio = true
	if rasgos_tambien:
		_sucio_rasgos = true
	queue_redraw()


## Cambia la cara: "neutral", "contento", "molesto" o "preocupado" (también acepta «feliz», «enojado», «triste»).
func emocion(e: String) -> void:
	var nueva := RostroPixel.expresion(e)
	if nueva != _emocion:
		_emocion = nueva
		_cambio(false)


## Pone la expresión que dice la partida para este personaje (Animo; «neutral» si no hay dato) y la devuelve.
func emocion_de_estado() -> String:
	_asegurar_rasgos()
	emocion(Animo.de([id, _clave, nombre, rol]))
	return _emocion


## Emoción vigente.
func emocion_actual() -> String:
	return _emocion


## Rasgos de la cara (RostroRasgos), para pruebas y para quien quiera describirla.
func rasgos() -> Dictionary:
	_asegurar_rasgos()
	return _rasgos.duplicate(true)


## Clave del catálogo de esta cara ("" si sale del nombre).
func clave() -> String:
	_asegurar_rasgos()
	return _clave


## Cuadrícula actual (FILAS filas de COLUMNAS códigos de color). Sirve a las pruebas: mismo personaje, misma cuadrícula.
func cuadricula() -> Array:
	_asegurar()
	var copia: Array = []
	for f in _rejilla:
		copia.append(Array(f))
	return copia


## Colores del personaje (índice = código de la cuadrícula).
func colores() -> Array[Color]:
	_asegurar()
	return _colores.duplicate()


## Peinado de la cara (o el forzado).
func peinado_actual() -> String:
	_asegurar_rasgos()
	return String(_rasgos.get("pelo", "corto"))


func _semilla() -> int:
	return absi(("%s|%s|pixel" % [id, nombre]).hash())


func _rol_efectivo() -> String:
	## Los personajes de datos (ministros, asesores) llevan sus propios accesorios; el rol solo viste al Elenco y a los demás.
	return rol if _clave == "" or _clave.begins_with("elenco:") else ""


func _asegurar_rasgos() -> void:
	if not _sucio_rasgos:
		return
	_sucio_rasgos = false
	var yo := id in ["jugador", "tv_jugador"]
	_clave = "" if yo else RostroRasgos.clave_de(id, nombre, rol)  # quien juega puede llamarse como alguien del catálogo
	if _clave != "":
		_rasgos = RostroRasgos.de(_clave)
	else:
		var p := {"nombre": nombre, "rol": rol}
		p.merge(pistas, true)
		var semilla := id if id != "" else nombre
		if nombre.begins_with(CaraJugador.PREFIJO):
			semilla = CaraJugador.semilla(nombre.trim_prefix(CaraJugador.PREFIJO))
		if yo:  # el jugador: su cara sale de su nombre, igual en la ficha y en la televisión
			semilla = CaraJugador.semilla(Animo.nombre_jugador())
		if semilla.begins_with(CaraJugador.PREFIJO):
			p["nombre"] = semilla.trim_prefix(CaraJugador.PREFIJO)  # el mismo en la ficha, la televisión («Tú») y la carrera
		_rasgos = RostroRasgos.calcular(semilla, p, 0)
		if semilla.begins_with(CaraJugador.PREFIJO):
			var elegida: Dictionary = CaraJugador.de_la_partida() if yo else CaraJugador.de(semilla.trim_prefix(CaraJugador.PREFIJO))
			_rasgos = CaraJugador.vestir(_rasgos, pistas.get("cara", elegida), (p.get("retrato", {}) as Dictionary).has("edad"))
	if peinado >= 0:
		_rasgos["pelo"] = PEINADOS[peinado % PEINADOS.size()]
	_colores = RostroPixel.colores(_rasgos, _rol_efectivo())


func _asegurar() -> void:
	_asegurar_rasgos()
	if not _sucio:
		return
	_sucio = false
	_tex_encuadre = ""
	_rejilla = RostroPixel.cuadricula(_rasgos, _rol_efectivo(), _emocion, _parpado > 0.0, _boca_abierta)


func _process(delta: float) -> void:
	if not is_visible_in_tree() or not animado or not Movimiento.activo() or Ajustes.reducir:
		_reposo()
		return
	_tiempo += delta
	_proximo_parpadeo -= delta
	if _parpado > 0.0:
		_parpado -= delta
		if _parpado <= 0.0:
			_cambio(false)
	elif _proximo_parpadeo <= 0.0:
		_parpado = 0.13
		_proximo_parpadeo = 3.0 + fmod(float(_semilla() % 97) * 0.37 + _tiempo, 2.0)
		_cambio(false)
	if hablando:
		_reloj_boca += delta
		if _reloj_boca >= BOCA_CADA:
			_reloj_boca = 0.0
			_boca_abierta = not _boca_abierta
			_cambio(false)
	var bob := roundf(sin(_tiempo * TAU * VAIVEN_HZ) * 1.0) if encuadre == "busto" else 0.0
	if bob != _bob:
		_bob = bob
		queue_redraw()


func _draw() -> void:
	## Una sola textura de una celda por pixel, ampliada `escala` veces sin suavizado (texture_filter NEAREST): nítida y barata.
	_asegurar()
	var rc: Rect2i = ENCUADRES[encuadre]
	if _tex_encuadre != encuadre:  # el vaivén solo mueve la textura: no hay nada que rehacer
		_tex_encuadre = encuadre
		_tex = _textura(rc)
	var lado := float(escala)
	var area := Rect2(0.0, 0.0, rc.size.x * lado, rc.size.y * lado)
	var origen := Vector2(0.0, roundf(_bob * lado * 0.5))
	PremiosVisuales.bajo(self, area, lado, premios)
	draw_texture_rect(_tex, Rect2(origen, area.size), false)
	if id == "jugador" and _rol_efectivo() == "presidente" and (premios if not premios.is_empty() else PremiosVisuales.puestos()).has("banda_celeste"):
		PremiosVisuales.ribete(self, _rejilla, rc, origen, lado)
	PremiosVisuales.sobre(self, area, lado, premios)


func _textura(rc: Rect2i) -> ImageTexture:
	var firma := "%d|%d|%s" % [_rejilla.hash(), _colores.hash(), encuadre]
	if _texturas.has(firma):
		return _texturas[firma]
	var paleta := PackedInt32Array()
	for col in _colores:
		paleta.append(col.to_abgr32())  # en memoria: R, G, B, A
	var celdas := PackedInt32Array()
	for f in range(rc.position.y, rc.end.y):
		var fila: PackedInt32Array = _rejilla[f]
		for c in range(rc.position.x, rc.end.x):
			celdas.append(paleta[fila[c]])
	if _texturas.size() >= MAX_TEXTURAS:
		_texturas.clear()  # quien aún use una la conserva
	var t := ImageTexture.create_from_image(Image.create_from_data(rc.size.x, rc.size.y, false, Image.FORMAT_RGBA8, celdas.to_byte_array()))
	_texturas[firma] = t
	return t
