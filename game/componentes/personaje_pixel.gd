class_name PersonajePixel
extends Control
## Busto de pixel art de un personaje ficticio (asesores, ministros, asistente): cabeza grande y cuadrada, ojos de dos
## pixeles, mejillas rosadas y camisa simple, al estilo de un blog de desarrollo de RPG (pedido del dueño del 9-dic-2026:
## «que los consejeros tengan forma física» y «los personajes deben tener forma física y esta debe interactuar con el
## jugador»). Se dibuja en `_draw` con cuadrados de `escala` px sobre una cuadrícula de COLUMNAS × FILAS.
## El aspecto sale del nombre (mismo nombre, mismo personaje: semilla por hash) y el rol suma un accesorio. Vive: se mece 1 o 2 px, parpadea
## cada 3 a 5 s y mueve la boca mientras `hablando` es true. Sin animaciones (Movimiento falso, ahorro de batería o Reducir movimiento) queda
## quieto; oculto no procesa (#228). Solo presentación. Los colores salen de mezclas de la paleta congelada (tests/test_paleta.gd).

const COLUMNAS := 20
const FILAS := 24
const ROLES: Array[String] = ["asistente", "jefe_gabinete", "hacienda", "vocera", "redes", "empresas", "congreso", "mundo",
	"ministro", "presidente", "oposicion"]
const PEINADOS: Array[String] = ["corto", "largo", "mono", "rizado", "calvo_barba"]
## Códigos de color de la cuadrícula (ACC_A/B/C: colores del accesorio; CONTORNO: borde oscuro de la silueta).
enum { VACIO, PIEL, PIEL_SOMBRA, PELO, PELO_SOMBRA, OJO, MEJILLA, BOCA, LENGUA, CAMISA, CAMISA_SOMBRA, CUELLO, ACC_A, ACC_B, ACC_C,
	BRILLO, CONTORNO }
const BOCA_CADA := 0.12  # segundos entre abrir y cerrar la boca al hablar
const VAIVEN_HZ := 0.55  # ciclos por segundo del vaivén

## Nombre del personaje: es la semilla de su aspecto.
var nombre: String = "":
	set(v):
		nombre = v
		_rehacer()
## Rol (ver ROLES): agrega un accesorio. Un rol desconocido no agrega nada.
var rol: String = "":
	set(v):
		rol = v
		_rehacer()
## Tamaño de cada pixel de la cuadrícula, en px de pantalla.
var escala: int = 5:
	set(v):
		escala = maxi(1, v)
		custom_minimum_size = Vector2(COLUMNAS * escala, FILAS * escala)
		queue_redraw()
## Peinado forzado (índice de PEINADOS); -1 lo elige la semilla.
var peinado: int = -1:
	set(v):
		peinado = v
		_rehacer()
## Mientras es true la boca se abre y se cierra (texto que se escribe).
var hablando: bool = false:
	set(v):
		hablando = v
		if not v:
			_boca_abierta = false
		_rehacer()

var _emocion := "neutral"
var _rejilla: Array[PackedInt32Array] = []
var _colores: Array[Color] = []
var _tiempo := 0.0
var _proximo_parpadeo := 3.5
var _parpado := 0.0  # > 0 mientras el ojo está cerrado
var _boca_abierta := false
var _reloj_boca := 0.0
var _bob := 0.0


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	custom_minimum_size = Vector2(COLUMNAS * escala, FILAS * escala)
	_rehacer()
	ProcesoVisible.atar(self, null, _reposo)


func _reposo() -> bool:
	if _bob != 0.0 or _parpado > 0.0:
		_bob = 0.0
		_parpado = 0.0
		_rehacer()
	return true


## Cambia la cara: "neutral", "feliz" o "preocupado" (boca y cejas).
func emocion(e: String) -> void:
	_emocion = e if e in ["neutral", "feliz", "preocupado"] else "neutral"
	_rehacer()


## Emoción vigente.
func emocion_actual() -> String:
	return _emocion


## Cuadrícula actual (FILAS filas de COLUMNAS códigos de color). Sirve a las pruebas: mismo nombre, misma cuadrícula.
func cuadricula() -> Array:
	var copia: Array = []
	for f in _rejilla:
		copia.append(Array(f))
	return copia


## Colores del personaje según la semilla (índice = código de la cuadrícula).
func colores() -> Array[Color]:
	return _colores.duplicate()


## Peinado que sale de la semilla (o el forzado).
func peinado_actual() -> String:
	return PEINADOS[_indice_peinado()]


func _semilla() -> int:
	return absi(("%s|pixel" % nombre).hash())


func _indice_peinado() -> int:
	if peinado >= 0:
		return peinado % PEINADOS.size()
	var n := _semilla() % PEINADOS.size()
	var primero := nombre.strip_edges().get_slice(" ", 0).to_lower()
	if n == 4 and primero.ends_with("a"):  # la barba no va con un nombre que termina en «a»: otro peinado
		n = (_semilla() / 7) % 4
	return n


func _process(delta: float) -> void:
	if not is_visible_in_tree() or not Movimiento.activo() or Ajustes.reducir:
		_reposo()
		return
	_tiempo += delta
	var cambio := false
	_proximo_parpadeo -= delta
	if _parpado > 0.0:
		_parpado -= delta
		if _parpado <= 0.0:
			cambio = true
	elif _proximo_parpadeo <= 0.0:
		_parpado = 0.13
		_proximo_parpadeo = 3.0 + fmod(float(_semilla() % 97) * 0.37 + _tiempo, 2.0)
		cambio = true
	if hablando:
		_reloj_boca += delta
		if _reloj_boca >= BOCA_CADA:
			_reloj_boca = 0.0
			_boca_abierta = not _boca_abierta
			cambio = true
	var bob := roundf(sin(_tiempo * TAU * VAIVEN_HZ) * 1.5)
	if bob != _bob:
		_bob = bob
		queue_redraw()
	if cambio:
		_rehacer()
	elif Movimiento.toca_redibujar(self, delta, 30.0):
		queue_redraw()


func _draw() -> void:
	var lado := float(escala)
	var y0 := _bob
	for f in range(_rejilla.size()):
		var fila: PackedInt32Array = _rejilla[f]
		var c := 0
		while c < fila.size():  # une los pixeles iguales seguidos en un solo rectángulo (menos llamadas de dibujo)
			var cod := fila[c]
			var fin := c + 1
			while fin < fila.size() and fila[fin] == cod:
				fin += 1
			if cod != VACIO:
				draw_rect(Rect2(c * lado, y0 + f * lado, (fin - c) * lado, lado), _colores[cod])
			c = fin


# --- construcción de la cuadrícula ---------------------------------------------------------------------------------

func _rehacer() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = _semilla()
	_colores = _paleta(rng)
	_rejilla.clear()
	for f in range(FILAS):
		var fila := PackedInt32Array()
		fila.resize(COLUMNAS)
		fila.fill(VACIO)
		_rejilla.append(fila)
	_cuerpo()
	_cabeza()
	_pelo(PEINADOS[_indice_peinado()], rng)
	_cara()
	_accesorio()
	_contorno()
	queue_redraw()


func _paleta(rng: RandomNumberGenerator) -> Array[Color]:
	var negro := Color.BLACK
	var pieles: Array[Color] = [Tema.CREMA.lerp(Tema.BAJA, 0.2), Tema.CREMA.lerp(Tema.BAJA, 0.34), Tema.CREMA.lerp(Tema.BAJA, 0.5),
		Tema.ORO.lerp(Tema.BAJA, 0.55).lerp(negro, 0.2), Tema.BAJA.lerp(negro, 0.45)]
	var pelos: Array[Color] = [Tema.BAJA.lerp(negro, 0.55), negro.lerp(Tema.OCEANO, 0.45), Tema.ROJO.lerp(negro, 0.2),
		Tema.ORO.lerp(Tema.BAJA, 0.25), Tema.CREMA.lerp(Tema.OCEANO, 0.3), Tema.BAJA.lerp(negro, 0.35)]
	var camisas: Array[Color] = [Tema.PANEL.lightened(0.22), Tema.ROJO, Tema.SUBE.lerp(Tema.OCEANO, 0.3), Tema.ORO.lerp(Tema.BAJA, 0.2),
		Tema.CREMA.lerp(Tema.OCEANO, 0.1), Tema.PANEL.lerp(Tema.SUBE, 0.45), Tema.ROJO.lerp(Tema.OCEANO, 0.35), Tema.ESCALA_APROBACION[2]]
	var piel: Color = pieles[rng.randi() % pieles.size()]
	var pelo: Color = pelos[rng.randi() % pelos.size()]
	var camisa: Color = camisas[rng.randi() % camisas.size()]
	var acc := _colores_accesorio()
	var cols: Array[Color] = []
	cols.resize(CONTORNO + 1)
	cols[VACIO] = Color(Tema.OCEANO, 0.0)
	cols[PIEL] = piel
	cols[PIEL_SOMBRA] = piel.lerp(Tema.BAJA.lerp(negro, 0.4), 0.28)
	cols[PELO] = pelo
	cols[PELO_SOMBRA] = pelo.lerp(negro, 0.3)
	cols[OJO] = Tema.OCEANO.lerp(negro, 0.65)
	cols[MEJILLA] = Tema.BAJA.lerp(Tema.CREMA, 0.32)
	cols[BOCA] = Tema.ROJO.lerp(negro, 0.55)
	cols[LENGUA] = Tema.BAJA.lerp(Tema.ROJO, 0.4)
	cols[CAMISA] = camisa
	cols[CAMISA_SOMBRA] = camisa.lerp(negro, 0.25)
	cols[CUELLO] = Tema.CREMA
	cols[ACC_A] = acc[0]
	cols[ACC_B] = acc[1]
	cols[ACC_C] = acc[2]
	cols[BRILLO] = Color.WHITE
	cols[CONTORNO] = Tema.OCEANO.lerp(negro, 0.5)
	return cols


func _colores_accesorio() -> Array[Color]:
	var negro := Color.BLACK
	match rol:
		"hacienda":
			return [Tema.ORO.lerp(negro, 0.15), Tema.ROJO.lerp(negro, 0.15), Tema.CREMA]
		"vocera":
			return [Tema.OCEANO.lerp(negro, 0.3), Tema.PANEL.lightened(0.25), Tema.ROJO]
		"redes":
			return [Tema.OCEANO.lerp(negro, 0.5), Tema.SUBE.lerp(Tema.CREMA, 0.35), Tema.CREMA]
		"empresas":
			return [Tema.ORO, Tema.ORO.lerp(Tema.BAJA, 0.45), Tema.CREMA]
		"asistente":
			return [Tema.BAJA.lerp(negro, 0.42), Tema.CREMA, Tema.PANEL]
		"presidente":
			return [Tema.PANEL.lerp(Tema.CELESTE, 0.25), Tema.CREMA, Tema.ROJO]
		"oposicion":
			return [Tema.ESCALA_APROBACION[1], Tema.ESCALA_APROBACION[1].lerp(negro, 0.25), Tema.CREMA]
		"congreso", "mundo":
			return [Tema.ORO, Tema.OCEANO.lerp(negro, 0.3), Tema.ROJO.lerp(negro, 0.1)]
	return [Tema.OCEANO.lerp(Tema.ROJO, 0.45), Tema.OCEANO.lerp(negro, 0.3), Tema.CREMA]


func _pon(f: int, c: int, cod: int) -> void:
	if f >= 0 and f < FILAS and c >= 0 and c < COLUMNAS:
		_rejilla[f][c] = cod


func _caja(f0: int, c0: int, f1: int, c1: int, cod: int) -> void:
	for f in range(f0, f1 + 1):
		for c in range(c0, c1 + 1):
			_pon(f, c, cod)


func _cuerpo() -> void:
	_caja(15, 8, 16, 11, PIEL_SOMBRA)  # cuello
	_caja(17, 2, 23, 17, CAMISA)  # hombros y torso
	for c in [2, 16]:
		_pon(17, c + int(c == 16), VACIO)
		_caja(18, c, 23, c + 1, CAMISA_SOMBRA)
	_caja(17, 7, 17, 12, CUELLO)  # cuello de la camisa
	_caja(18, 8, 18, 8, CUELLO)
	_caja(18, 11, 18, 11, CUELLO)
	_caja(17, 9, 18, 10, PIEL_SOMBRA)


func _cabeza() -> void:
	_caja(3, 4, 14, 15, PIEL)
	for esquina in [Vector2i(3, 4), Vector2i(3, 15), Vector2i(14, 4), Vector2i(14, 15)]:
		_pon(esquina.x, esquina.y, VACIO)
	_caja(14, 5, 14, 14, PIEL_SOMBRA)  # mentón
	for c in [3, 16]:  # orejas
		_caja(8, c, 10, c, PIEL)
		_pon(9, c, PIEL_SOMBRA)


func _pelo(estilo: String, rng: RandomNumberGenerator) -> void:
	match estilo:
		"corto":
			_caja(2, 5, 2, 14, PELO)
			_caja(3, 4, 4, 15, PELO)
			_caja(5, 4, 6, 4, PELO)
			_caja(5, 15, 6, 15, PELO)
			_caja(5, 5, 5, 8 + rng.randi() % 3, PELO)  # chasquilla hacia un lado
			_caja(2, 11, 2, 13, PELO_SOMBRA)
		"largo":
			_caja(1, 6, 1, 13, PELO)
			_caja(2, 4, 4, 15, PELO)
			_caja(2, 3, 16, 3, PELO)
			_caja(2, 16, 16, 16, PELO)
			_caja(5, 4, 12, 4, PELO)
			_caja(5, 15, 12, 15, PELO)
			_caja(5, 5, 5, 14, PELO)
			_caja(11, 3, 17, 3, PELO_SOMBRA)
			_caja(11, 16, 17, 16, PELO_SOMBRA)
			_pon(5, 9, PIEL)  # partidura
			_pon(5, 10, PIEL)
		"mono":
			_caja(0, 9, 0, 10, PELO_SOMBRA)
			_caja(1, 8, 1, 11, PELO)
			_caja(2, 5, 2, 14, PELO)
			_caja(3, 4, 4, 15, PELO)
			_caja(5, 4, 7, 4, PELO)
			_caja(5, 15, 7, 15, PELO)
			_caja(4, 6, 4, 13, PELO_SOMBRA)
		"rizado":
			for c in range(3, 17):
				_caja(1 + (c % 2), c, 5, c, PELO)
			_caja(6, 3, 10, 4, PELO)
			_caja(6, 15, 10, 16, PELO)
			for c in range(4, 16, 3):
				_pon(5, c, PELO_SOMBRA)
			_caja(5, 6, 5, 13, PELO)
		"calvo_barba":
			_caja(6, 4, 8, 4, PELO)
			_caja(6, 15, 8, 15, PELO)
			_caja(3, 6, 3, 7, PIEL_SOMBRA)  # brillo de la calva
			_caja(10, 4, 14, 4, PELO)
			_caja(10, 15, 14, 15, PELO)
			_caja(12, 5, 15, 14, PELO)
			for c in [5, 14]:
				_pon(15, c, VACIO)
			_caja(11, 7, 11, 12, PELO)  # bigote
			_caja(13, 9, 13, 10, PELO_SOMBRA)


func _cara() -> void:
	var cerrado := _parpado > 0.0
	for c in [6, 12]:
		if cerrado:
			_caja(9, c, 9, c + 1, OJO)
		else:
			_caja(8, c, 9, c + 1, OJO)
			_pon(8, c, BRILLO)  # brillo del ojo
	for c in [5, 13]:
		_caja(11, c, 11, c + 1, MEJILLA)
	var barba := peinado_actual() == "calvo_barba"
	var fondo_boca := PELO if barba else PIEL
	_caja(12, 8, 13, 11, fondo_boca)
	var dy := -1 if rol == "hacienda" else 0  # con anteojos las cejas suben una fila
	for c in [6, 12]:  # cejas: rectas, alzadas (feliz) o caídas hacia afuera (preocupado)
		var afuera: int = c if c == 6 else c + 1
		var adentro: int = c + 1 if c == 6 else c
		match _emocion:
			"feliz":
				_caja(6 + dy, c, 6 + dy, c + 1, PELO_SOMBRA)
			"preocupado":
				_pon(7 + dy, afuera, PELO_SOMBRA)
				_pon(6 + dy, adentro, PELO_SOMBRA)
			_:
				_caja(7 + dy, c, 7 + dy, c + 1, PELO_SOMBRA)
	var comisuras := 12 if _emocion == "feliz" else 13  # fila de las comisuras: arriba sonríe, abajo se preocupa
	if _boca_abierta:
		_caja(12, 9, 12, 10, BOCA)
		_caja(13, 9, 13, 10, LENGUA)
	elif _emocion == "feliz":
		_caja(13, 9, 13, 10, BOCA)
	else:
		_caja(12, 9, 12, 10, BOCA)
	if _emocion != "neutral" and not (_boca_abierta and _emocion == "preocupado"):
		for c in [8, 11]:
			_pon(comisuras, c, BOCA)


func _corbata() -> void:
	_caja(17, 9, 17, 10, ACC_A)
	_caja(18, 9, 21, 10, ACC_A)
	_pon(22, 9, ACC_A)
	_pon(19, 10, ACC_B)


func _accesorio() -> void:
	match rol:
		"hacienda":
			for c in [5, 11]:  # anteojos de marco dorado
				_caja(7, c, 7, c + 3, ACC_A)
				_caja(10, c + 1, 10, c + 2, ACC_A)
				_caja(8, c, 9, c, ACC_A)
				_caja(8, c + 3, 9, c + 3, ACC_A)
			_caja(7, 9, 7, 10, ACC_A)
			_caja(8, 4, 8, 4, ACC_A)
			_caja(8, 15, 8, 15, ACC_A)
			_corbata()
		"vocera":
			_caja(1, 5, 1, 14, ACC_A)  # cintillo
			_caja(2, 3, 2, 4, ACC_A)
			_caja(2, 15, 2, 16, ACC_A)
			_caja(7, 2, 11, 3, ACC_A)  # audífono
			_caja(8, 2, 10, 2, ACC_B)
			_caja(12, 4, 12, 6, ACC_A)  # brazo del micrófono
			_pon(11, 3, ACC_A)
			_caja(12, 7, 13, 7, ACC_C)
		"jefe_gabinete", "ministro":
			_corbata()
			_caja(17, 6, 22, 6, CAMISA_SOMBRA)  # solapas
			_caja(17, 13, 22, 13, CAMISA_SOMBRA)
		"redes":
			_caja(15, 14, 21, 17, ACC_A)  # teléfono en la mano
			_caja(16, 15, 19, 16, ACC_B)
			_pon(20, 15, ACC_C)
			_caja(20, 13, 22, 14, PIEL)
			_caja(18, 17, 21, 18, PIEL)
		"empresas":
			_caja(0, 6, 0, 13, ACC_A)  # casco de obra
			_caja(1, 4, 3, 15, ACC_A)
			_caja(4, 2, 4, 17, ACC_B)
			_caja(1, 9, 3, 10, ACC_C)
		"asistente":
			_caja(16, 12, 23, 18, ACC_A)  # portapapeles
			_caja(17, 13, 23, 17, ACC_B)
			_caja(15, 14, 16, 16, ACC_C)
			for f in [19, 21]:
				_caja(f, 14, f, 16, ACC_C)
			_caja(20, 11, 22, 12, PIEL)
		"presidente":
			for f in range(17, 24):  # banda presidencial en diagonal: azul, blanco y rojo
				var c := 3 + (f - 17) * 2
				_caja(f, c, f, c + 1, ACC_A)
				_caja(f, c + 2, f, c + 3, ACC_B)
				_caja(f, c + 4, f, c + 5, ACC_C)
		"oposicion":
			_caja(15, 6, 17, 13, ACC_A)  # bufanda
			_caja(16, 6, 16, 13, ACC_B)
			_caja(18, 11, 22, 12, ACC_A)
			_pon(23, 11, ACC_B)
			_pon(23, 12, ACC_B)
		"congreso":
			_corbata()
			_caja(19, 5, 20, 6, ACC_A)  # piocha en la solapa
		"mundo":
			_caja(17, 7, 18, 8, ACC_C)  # corbata de humita
			_caja(17, 11, 18, 12, ACC_C)
			_caja(17, 9, 18, 10, ACC_B)
			_pon(20, 5, ACC_A)


func _contorno() -> void:
	var marcas: Array[Vector2i] = []
	for f in range(FILAS):
		for c in range(COLUMNAS):
			if _rejilla[f][c] != VACIO:
				continue
			for d in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
				var ff: int = f + d.x
				var cc: int = c + d.y
				if ff >= 0 and ff < FILAS and cc >= 0 and cc < COLUMNAS and _rejilla[ff][cc] not in [VACIO, CONTORNO]:
					marcas.append(Vector2i(f, c))
					break
	for m in marcas:
		_rejilla[m.x][m.y] = CONTORNO
