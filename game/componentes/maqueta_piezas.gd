class_name MaquetaPiezas
extends RefCounted
## Piezas de la maqueta de una obra que se inaugura (docs/DECISIONES.md § Inauguraciones con detalle): todo cajas con color, para
## dibujarlas en una MultiMesh (una llamada de dibujo) como Banos3D. Las piezas fijas van en `cajas`; las que se mueven con la
## cinemática (trenes, buses, cabinas) en `moviles`, cada uno con sus tramos de recorrido según el avance `t` (0 a 1), nunca con
## simulación de agentes; las luces que se encienden con `t` en `luces`. Cada familia arma lo suyo en MaquetaEdificios o
## MaquetaTransporte. Tope: MAX_CAJAS por maqueta. Solo presentación.

const MAX_CAJAS := 600

static var ASFALTO := Tema.PANEL.darkened(0.45)
static var VEREDA := Tema.CREMA.darkened(0.25)
static var PASTO := Tema.SUBE.darkened(0.35)
static var TIERRA := Tema.ORO.lerp(Tema.ROJO, 0.45).darkened(0.55)
static var HORMIGON := Tema.CREMA.darkened(0.18)
static var MURO := Tema.CREMA.darkened(0.05)
static var VIDRIO := Tema.PANEL.lightened(0.35)
static var VENTANA := Tema.OCEANO.lightened(0.12)
static var LUZ := Tema.ORO.lightened(0.25)
static var APAGADA := Tema.OCEANO.lightened(0.05)
static var COPA := Tema.SUBE.darkened(0.2)
static var TRONCO := Tema.ORO.lerp(Tema.ROJO, 0.5).darkened(0.5)
static var AGUA := Tema.PANEL.lightened(0.18)
static var CERRO := Tema.ORO.lerp(Tema.SUBE, 0.35).darkened(0.45)
static var ACERO := Tema.TEXTO_SUAVE.darkened(0.1)
static var CARRO := Tema.CREMA
static var ROJO := Tema.ROJO
static var ORO := Tema.ORO

var cajas: Array = []  # [Transform3D, Color]
var luces: Array = []  # [índice en cajas, t desde el que se enciende, color encendido]
var moviles: Array = []  # {cajas: [[Transform3D local, Color]], tramos: [[t0, t1, Vector3 desde, Vector3 hasta, giro_y]]}
var camaras: Dictionary = {}  # clave de toma -> {de: [pos, mira], a: [pos, mira], sigue: índice de móvil o -1}
var centro := Vector3.ZERO  # lo que mira la cámara de la ceremonia y de «Ver a detalle»
var radio := 18.0  # distancia de esa cámara
var alzada := 0.5  # ángulo (radianes) desde el que la mira
var cielo := Tema.CELESTE.lerp(Tema.CREMA, 0.45)
var cielo_fin := Color(0, 0, 0, 0)  # con alfa: el cielo pasa a este color entre t_cielo.x y t_cielo.y (la noche que amanece)
var t_cielo := Vector2(0.3, 0.6)
var t_ceremonia := 1.0  # el avance en que se muestra la maqueta quieta de la ceremonia
var color_linea := UrbanoBase.COLOR_PROPIA
var _movil: int = -1  # móvil que se está armando (las cajas de `caja` van a él)
var contexto := PackedByteArray()  # por caja: 1 si es lo que ya existía (suelo, calles, ciudad, árboles, gente, autos, cerros), 0 si es la obra
var _ctx := 0  # > 0 mientras una ayuda de contexto arma sus cajas


static func construir(fid: String, p_color: Color = UrbanoBase.COLOR_PROPIA) -> MaquetaPiezas:
	## La maqueta de la familia `fid` (vacía para «generica»: la ceremonia usa la maqueta de obra que ya tenía el juego).
	var p := MaquetaPiezas.new()
	p.color_linea = p_color
	if not MaquetaTransporte.armar(p, fid):
		MaquetaEdificios.armar(p, fid)
	return p


func total() -> int:
	var n := cajas.size()
	for m in moviles:
		n += (m["cajas"] as Array).size()
	return n


func vacia() -> bool:
	return total() == 0


func caja(pos: Vector3, tam: Vector3, color: Color, giro := Vector3.ZERO) -> int:
	## Una caja centrada en `pos` de tamaño `tam`, girada en grados (x, y, z); devuelve su índice (o -1 en un móvil o sobre el tope).
	if total() >= MAX_CAJAS:
		return -1
	var b := Basis.from_euler(Vector3(deg_to_rad(giro.x), deg_to_rad(giro.y), deg_to_rad(giro.z))).scaled(tam)
	var tr := Transform3D(b, pos)
	if _movil >= 0:
		(moviles[_movil]["cajas"] as Array).append([tr, color])
		return -1
	cajas.append([tr, color])
	contexto.append(1 if _ctx > 0 else 0)
	return cajas.size() - 1


func luz(pos: Vector3, tam: Vector3, t_on: float, encendida: Color = LUZ) -> void:
	## Caja apagada que se enciende cuando la cinemática llega a `t_on`.
	var i := caja(pos, tam, APAGADA)
	if i >= 0:
		luces.append([i, t_on, encendida])


func empezar_movil(tramos: Array) -> int:
	## Las cajas que siguen (hasta terminar_movil) forman un móvil que recorre `tramos`: [[t0, t1, desde, hasta, giro_y], …].
	moviles.append({"cajas": [], "tramos": tramos})
	_movil = moviles.size() - 1
	return _movil


func terminar_movil() -> void:
	_movil = -1


func camara(clave: String, de_pos: Vector3, de_mira: Vector3, a_pos: Vector3, a_mira: Vector3, sigue: int = -1) -> void:
	camaras[clave] = {"de": [de_pos, de_mira], "a": [a_pos, a_mira], "sigue": sigue}


static func pose(m: Dictionary, t: float) -> Transform3D:
	## Dónde está un móvil en el avance `t`: interpola el tramo que corresponde (suave al partir y al llegar); fuera de todo tramo, el
	## final del último que ya pasó (o el inicio del primero).
	var tramos: Array = m["tramos"]
	if tramos.is_empty():
		return Transform3D.IDENTITY
	var tr: Array = tramos[0]
	for x in tramos:
		if t >= float(x[0]):
			tr = x
	var f := clampf((t - float(tr[0])) / maxf(0.0001, float(tr[1]) - float(tr[0])), 0.0, 1.0)
	f = f * f * (3.0 - 2.0 * f)
	var pos := (tr[2] as Vector3).lerp(tr[3] as Vector3, f)
	return Transform3D(Basis.from_euler(Vector3(0.0, deg_to_rad(float(tr[4]) if tr.size() > 4 else 0.0), 0.0)), pos)


# --- Ayudas de construcción (todas en metros de maqueta) ---


func suelo(ancho: float, fondo: float, color: Color, y := 0.0) -> void:
	_ctx += 1
	caja(Vector3(0.0, y - 0.15, 0.0), Vector3(ancho, 0.3, fondo), color)
	_ctx -= 1


func calle(x0: float, x1: float, z: float, ancho: float, con_lineas := true) -> void:
	## Calzada a lo largo de x con veredas y línea central discontinua.
	_ctx += 1
	var largo := x1 - x0
	var cx := (x0 + x1) * 0.5
	caja(Vector3(cx, 0.02, z), Vector3(largo, 0.06, ancho), ASFALTO)
	caja(Vector3(cx, 0.06, z - ancho * 0.5 - 0.6), Vector3(largo, 0.14, 1.2), VEREDA)
	caja(Vector3(cx, 0.06, z + ancho * 0.5 + 0.6), Vector3(largo, 0.14, 1.2), VEREDA)
	if con_lineas:
		var x := x0 + 1.0
		while x < x1 - 1.0:
			caja(Vector3(x, 0.06, z), Vector3(1.2, 0.02, 0.12), Tema.CREMA)
			x += 3.0
	_ctx -= 1


func edificio(pos: Vector3, ancho: float, fondo: float, pisos: int, color: Color, ventanas := true) -> void:
	## Bloque de `pisos` pisos con una franja de ventanas por piso en la cara que mira a +z.
	var alto := 1.1 * float(pisos)
	caja(pos + Vector3(0.0, alto * 0.5, 0.0), Vector3(ancho, alto, fondo), color)
	if ventanas:
		for k in range(pisos):
			caja(pos + Vector3(0.0, 0.55 + 1.1 * float(k), fondo * 0.5 + 0.02), Vector3(ancho * 0.8, 0.45, 0.04), VENTANA)


func arbol(pos: Vector3, alto := 1.6) -> void:
	_ctx += 1
	caja(pos + Vector3(0.0, alto * 0.3, 0.0), Vector3(0.18, alto * 0.6, 0.18), TRONCO)
	caja(pos + Vector3(0.0, alto * 0.75, 0.0), Vector3(alto * 0.55, alto * 0.55, alto * 0.55), COPA, Vector3(0.0, 45.0, 0.0))
	_ctx -= 1


func persona(pos: Vector3, color: Color) -> void:
	_ctx += 1
	caja(pos + Vector3(0.0, 0.45, 0.0), Vector3(0.32, 0.7, 0.24), color)
	caja(pos + Vector3(0.0, 0.92, 0.0), Vector3(0.22, 0.22, 0.22), Tema.CREMA.darkened(0.3))
	_ctx -= 1


func auto(pos: Vector3, color: Color, giro := 0.0) -> void:
	_ctx += 1
	caja(pos + Vector3(0.0, 0.3, 0.0), Vector3(1.8, 0.45, 0.9), color, Vector3(0.0, giro, 0.0))
	caja(pos + Vector3(0.0, 0.7, 0.0), Vector3(1.0, 0.35, 0.82), VIDRIO, Vector3(0.0, giro, 0.0))
	_ctx -= 1


func bus(pos: Vector3, color: Color, largo := 5.0, giro := 0.0) -> void:
	## Bus con franja de color, ventanas y techo; en un móvil `pos` es relativo al móvil.
	var g := Vector3(0.0, giro, 0.0)
	caja(pos + Vector3(0.0, 0.8, 0.0), Vector3(largo, 1.3, 1.1), CARRO, g)
	caja(pos + Vector3(0.0, 1.05, 0.0), Vector3(largo * 0.96, 0.4, 1.12), VENTANA, g)
	caja(pos + Vector3(0.0, 0.35, 0.0), Vector3(largo * 1.002, 0.22, 1.12), color, g)
	caja(pos + Vector3(0.0, 1.52, 0.0), Vector3(largo * 0.5, 0.14, 0.8), ACERO, g)


func tren(coches: int, largo_coche: float, color: Color, alto := 1.4, nariz := false) -> void:
	## Tren de `coches` coches a lo largo de x, centrado en el origen del móvil (el primer coche hacia +x).
	var paso := largo_coche + 0.25
	var x0 := -paso * float(coches - 1) * 0.5
	for i in range(coches):
		var x := x0 + paso * float(i)
		caja(Vector3(x, alto * 0.5 + 0.2, 0.0), Vector3(largo_coche, alto, 1.3), CARRO)
		caja(Vector3(x, alto * 0.68 + 0.2, 0.0), Vector3(largo_coche * 0.9, alto * 0.28, 1.32), VENTANA)
		caja(Vector3(x, alto * 0.18 + 0.2, 0.0), Vector3(largo_coche * 1.001, alto * 0.16, 1.32), color)
	if nariz:
		caja(Vector3(x0 + paso * float(coches - 1) + largo_coche * 0.5 + 0.6, alto * 0.4 + 0.2, 0.0), Vector3(1.4, alto * 0.7, 1.2), CARRO, Vector3(0.0, 0.0, -18.0))
		caja(Vector3(x0 - largo_coche * 0.5 - 0.6, alto * 0.4 + 0.2, 0.0), Vector3(1.4, alto * 0.7, 1.2), CARRO, Vector3(0.0, 0.0, 18.0))


func cerro(pos: Vector3, ancho: float, alto: float, color: Color = CERRO) -> void:
	## Cerro escalonado: tres capas que se angostan.
	_ctx += 1
	for k in range(3):
		var f := 1.0 - 0.3 * float(k)
		caja(pos + Vector3(0.0, alto * (0.165 + 0.33 * float(k)), 0.0), Vector3(ancho * f, alto * 0.34, ancho * 0.6 * f), color.lightened(0.04 * float(k)), Vector3(0.0, 12.0 * float(k), 0.0))
	_ctx -= 1


func ciudad(z: float, x0: float, x1: float, semilla: int, alto_max := 6) -> void:
	## Fila de edificios de fondo con alturas variadas (deterministas por `semilla`).
	_ctx += 1
	var x := x0
	var i := semilla
	var tonos := [MURO, HORMIGON, Tema.CREMA.lerp(Tema.ORO, 0.25), Tema.TEXTO_SUAVE.lightened(0.2)]
	while x < x1:
		var w := 2.2 + float((i * 7) % 3)
		edificio(Vector3(x + w * 0.5, 0.0, z), w, 2.4, 2 + (i * 5) % alto_max, tonos[i % tonos.size()])
		x += w + 0.6
		i += 1
	_ctx -= 1


func fila_autos(z: float, x0: float, x1: float, paso := 3.2) -> void:
	## Autos detenidos (el taco).
	_ctx += 1
	var tonos := [ROJO.darkened(0.1), Tema.TEXTO_SUAVE, ORO.darkened(0.2), Tema.PANEL.lightened(0.4), Tema.CREMA.darkened(0.1)]
	var x := x0
	var i := 0
	while x < x1:
		auto(Vector3(x, 0.0, z), tonos[i % tonos.size()])
		x += paso
		i += 1
	_ctx -= 1
