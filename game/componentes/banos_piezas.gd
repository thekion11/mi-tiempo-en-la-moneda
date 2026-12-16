class_name BanosPiezas
extends RefCounted
## Piezas de la maqueta 3D de los baños del Metro (evento «Baños públicos en estaciones de Metro», dueño, 15-dic-2026,
## docs/DECISIONES.md § Baños del Metro). Dos modelos (universal y tradicional) en cuatro versiones (bien hecho, recorte,
## sobreprecio y abandono). Todo en metros, todo cajas: una MultiMesh con color por instancia (una llamada de dibujo).
## Las medidas salen del visualizador web original (recursos/modelos_3d/). Solo presentación: no toca la simulación.

const H := 2.6  # alto de piso a cielo
const W := 7.6  # largo del núcleo
const D := 6.4  # fondo del núcleo
const ZF := 4.0  # frente de las cabinas del modelo universal
const ZB := 6.1  # muro técnico del modelo universal
const ZT := 4.6  # frente de las cabinas del modelo tradicional
const BAJO := 0.9  # alto del muro delantero e izquierdo cortados (maqueta abierta para mirar adentro)

static var PISO := Tema.CREMA.darkened(0.12)
static var MURO := Tema.CREMA
static var OCRE := Tema.ORO.darkened(0.15)
static var PUERTA := Tema.ORO.darkened(0.32)
static var GRIS := Tema.PANEL.lightened(0.55)
static var CUBIERTA := Tema.OCEANO.lightened(0.18)
static var ACERO := Tema.PANEL.lightened(0.7)
static var AZUL := Tema.PANEL.lightened(0.3)
static var TERCIADO := Tema.ORO.lerp(Tema.ROJO, 0.3).darkened(0.35)
static var ROSADO := Tema.ROJO.lerp(Color.WHITE, 0.55)
static var MORADO := Tema.PANEL.lerp(Tema.ROJO, 0.4)
static var VERDE := Tema.SUBE
static var APAGADO := Tema.OCEANO.lightened(0.1)

var cajas: Array = []  # [Transform3D, Color]
var textos: Array = []  # [texto, Vector3, giro_y, tamaño, Color]


static func construir(clave: String) -> BanosPiezas:
	## clave = "<modelo>-<version>": universal|tradicional y bien|recorte|sobreprecio|abandono.
	var p := BanosPiezas.new()
	var partes := clave.split("-")
	var version := partes[1] if partes.size() > 1 else "bien"
	if partes[0] == "tradicional":
		p._tradicional(version)
	else:
		p._universal(version)
	return p


func caja(x0: float, x1: float, y0: float, y1: float, z0: float, z1: float, c: Color) -> void:
	var t := Transform3D(Basis.from_scale(Vector3(maxf(x1 - x0, 0.01), maxf(y1 - y0, 0.01), maxf(z1 - z0, 0.01))), Vector3((x0 + x1) / 2.0, (y0 + y1) / 2.0, (z0 + z1) / 2.0))
	cajas.append([t, c])


func caja_girada(centro: Vector3, tam: Vector3, giro: Vector3, c: Color) -> void:
	cajas.append([Transform3D(Basis.from_euler(giro) * Basis.from_scale(tam), centro), c])


func texto(t: String, pos: Vector3, giro_y: float, tam: int = 48, c: Color = Color.WHITE) -> void:
	textos.append([t, pos, giro_y, tam, c])


func _puerta(bisagra: Vector3, ancho: float, y0: float, y1: float, abierta: bool, c: Color) -> void:
	## Puerta batiente hacia el interior (+z); abierta = girada 1,35 rad sobre la bisagra.
	var ang := -1.35 if abierta else 0.0
	var b := Basis(Vector3.UP, ang)
	var centro := bisagra + b * Vector3(ancho / 2.0, (y0 + y1) / 2.0, 0.0)
	cajas.append([Transform3D(b * Basis.from_scale(Vector3(ancho, y1 - y0, 0.04)), centro), c])


func _inodoro(x: float, zw: float, c: Color = Color.WHITE) -> void:
	caja(x - 0.18, x + 0.18, 0.2, 0.42, zw - 0.58, zw - 0.02, c)
	caja(x - 0.2, x + 0.2, 0.42, 0.85, zw - 0.18, zw - 0.02, c)


func _lavamanos(x: float, y: float, grifo: Color, roto: bool = false) -> void:
	if roto:
		caja_girada(Vector3(x - 0.1, y + 0.05, 0.28), Vector3(0.16, 0.05, 0.25), Vector3(0, 0, 0.5), Color.WHITE)
	else:
		caja(x - 0.2, x + 0.2, y, y + 0.1, 0.1, 0.5, Color.WHITE)
	caja(x - 0.025, x + 0.025, y, y + 0.22, 0.05, 0.1, grifo)
	caja(x - 0.022, x + 0.022, y + 0.18, y + 0.215, 0.05, 0.24, grifo)


func _cinta(x: float, y: float, z: float, ancho: float) -> void:
	## Cinta de «fuera de servicio» en X.
	for s in [1.0, -1.0]:
		caja_girada(Vector3(x, y, z), Vector3(ancho, 0.06, 0.01), Vector3(0, 0, 0.6 * s), Tema.ORO)
	texto("FUERA DE SERVICIO", Vector3(x, y - 0.25, z - 0.02), PI, 20, Tema.ORO)


func _persona(x: float, z: float, c: Color) -> void:
	caja(x - 0.18, x + 0.18, 0.0, 1.25, z - 0.14, z + 0.14, c)
	caja(x - 0.11, x + 0.11, 1.3, 1.55, z - 0.11, z + 0.11, Tema.ORO.lerp(Tema.ROJO, 0.25).lerp(Color.WHITE, 0.45))


func _placa(lineas: String, x: float, z: float, fondo: Color, frente: bool) -> void:
	## Letrero de obra o placa de costos sobre un poste, mirando a la vereda.
	caja(x - 0.04, x + 0.04, 0.0, 1.3, z - 0.04, z + 0.04, ACERO)
	if frente:
		caja(x - 0.65, x + 0.65, 1.2, 2.1, z - 0.08, z - 0.04, fondo)
		texto(lineas, Vector3(x, 1.65, z - 0.09), PI, 26, Color.WHITE if fondo != Tema.ORO else Tema.TINTA)
	else:
		caja(x - 0.08, x - 0.04, 1.2, 2.1, z - 0.65, z + 0.65, fondo)
		texto(lineas, Vector3(x - 0.09, 1.65, z), -PI / 2.0, 26, Color.WHITE if fondo != Tema.ORO else Tema.TINTA)


func _busto(x: float, z: float) -> void:
	caja(x - 0.25, x + 0.25, 0.0, 1.15, z - 0.25, z + 0.25, Tema.CREMA.darkened(0.45))
	caja(x - 0.2, x + 0.2, 1.15, 1.32, z - 0.2, z + 0.2, Tema.ORO)
	caja(x - 0.15, x + 0.15, 1.32, 1.65, z - 0.15, z + 0.15, Tema.ORO)


func _suelo(con_guia: bool, guia_rota: bool) -> void:
	caja(-3.5, W + 1.0, -0.05, -0.01, -3.5, D + 1.0, Tema.CREMA.darkened(0.2))
	caja(0.0, W, -0.01, 0.0, 0.0, D, PISO)
	if con_guia:
		var k := 0
		var x := -3.1
		while x < W - 0.5:
			k += 1
			if not (guia_rota and k % 3 == 0):
				caja(x, x + 0.2, 0.0, 0.012, 3.02, 3.18, Tema.ORO)
			x += 0.3


func _universal(v: String) -> void:
	var recorte := v == "recorte"
	var oro := v == "sobreprecio"
	var ruina := v == "abandono"
	_suelo(not recorte, ruina)
	caja(-0.15, W + 0.15, 0.0, BAJO, -0.15, 0.0, MURO)  # frente cortado
	caja(-0.15, W + 0.15, 0.0, H, D, D + 0.15, MURO)
	caja(W, W + 0.15, 0.0, H, 0.0, D, MURO)
	caja(-0.15, 0.0, 0.0, BAJO, 0.0, 2.2, MURO)  # entrada sin puerta entre z 2,2 y 4,0
	caja(-0.15, 0.0, 0.0, BAJO, 4.0, D, MURO)
	texto("BAÑOS · TODAS LAS PERSONAS", Vector3(-0.16, 0.6, 1.1), -PI / 2.0, 30)
	# lavamanos
	var grifo := Tema.ORO if oro else ACERO
	var cub := Tema.CREMA.lightened(0.4) if oro else CUBIERTA
	var fin := 2.55 if recorte else 4.35
	caja(0.75, fin, 0.8, 0.85, 0.0, 0.55, cub)
	var xs: Array = [1.2, 2.1] if recorte else [1.2, 2.1, 3.0, 3.9]
	for i in xs.size():
		_lavamanos(xs[i], 0.85, grifo, ruina and i == 1)
	if not recorte:  # el muro de los espejos va cortado en la maqueta: los espejos no se dibujan
		caja(4.85, 5.95, 0.77, 0.8, 0.0, 0.55, cub)  # estación accesible, sin mueble abajo
		_lavamanos(5.4, 0.8, grifo)
		caja(4.95, 5.85, 0.0, 0.006, 0.55, 1.75, AZUL)
	if not recorte:
		caja(W - 0.12, W, 1.0, 1.45, 0.72, 1.18, MORADO)
		texto("SIN STOCK" if ruina else "GRATIS", Vector3(W - 0.13, 1.3, 0.95), -PI / 2.0, 20)
	# cabinas
	var n := 3 if recorte else 5
	var y0 := 0.15 if recorte else 0.0
	var y1 := 1.95 if recorte else H
	for x in ([1.05, 2.1, 3.15] if recorte else [1.05, 2.1, 3.15, 4.2]):
		caja(x - 0.02, x + 0.02, y0, y1, ZF, ZB, OCRE)
	caja(6.48, 6.52, 0.0, H, ZF, ZB, OCRE)
	caja(0.0, 3.15 if recorte else 6.5, 0.0, H, ZB, ZB + 0.04, MURO.darkened(0.05))
	var ocupadas: Array = {"bien": [0, 2], "recorte": [0], "sobreprecio": [0, 4], "abandono": [1, 4]}[v]
	for i in mini(n, 4):
		var x0 := float(i) * 1.05
		var hx := x0 + 0.175
		caja(maxf(x0 + 0.02, 0.0), hx, y0, minf(y1, 2.2), ZF - 0.02, ZF + 0.02, OCRE)
		caja(hx + 0.7, x0 + 1.03, y0, minf(y1, 2.2), ZF - 0.02, ZF + 0.02, OCRE)
		if not recorte:
			caja(x0 + 0.02, x0 + 1.03, 2.2, H, ZF - 0.02, ZF + 0.02, OCRE)
		if ruina and i == 3:
			caja_girada(Vector3(6.2, 1.05, 3.0), Vector3(0.7, 2.2, 0.04), Vector3(0.05, PI / 2.0, 0.32), PUERTA)  # puerta arrancada
		else:
			_puerta(Vector3(hx, 0.0, ZF), 0.7, y0, minf(y1, 2.2), not ocupadas.has(i), PUERTA)
		_inodoro(x0 + 0.525, ZB, Tema.ORO if oro else Color.WHITE)
		if not recorte:
			var led := APAGADO if ruina and i != 1 else (Tema.ROJO if ocupadas.has(i) else VERDE)
			caja(hx + 0.24, hx + 0.46, 2.35, 2.42, ZF - 0.05, ZF - 0.02, led)
		if ruina and i == 1:
			_cinta(hx + 0.35, 1.25, ZF - 0.04, 0.6)
	if recorte:
		caja(3.17, 6.48, 0.0, H, ZF - 0.02, ZF + 0.02, TERCIADO)
		texto("ETAPA 2\nsin financiamiento", Vector3(4.85, 1.6, ZF - 0.03), PI, 40, Tema.ORO)
		_placa("OBRA PÚBLICA\nEtapa 1\nEtapa 2: sin fecha", -1.6, 1.3, Tema.ORO, false)
	else:
		caja(4.22, 4.62, 0.0, 2.2, ZF - 0.02, ZF + 0.02, OCRE)  # cabina 5, familiar y accesible
		caja(5.57, 6.48, 0.0, 2.2, ZF - 0.02, ZF + 0.02, OCRE)
		caja(4.22, 6.48, 2.2, H, ZF - 0.02, ZF + 0.02, OCRE)
		var cerrada := oro or ruina
		var xs5 := 4.62 if cerrada else 5.55
		caja(xs5, xs5 + 0.95, 0.0, 2.19, ZF - 0.065, ZF - 0.025, Tema.ORO if oro else PUERTA)
		caja(5.0, 5.2, 2.35, 2.42, ZF - 0.05, ZF - 0.02, Tema.ROJO if cerrada else VERDE)
		_inodoro(4.72, ZB, Tema.ORO if oro else Color.WHITE)
		if oro:
			caja(4.25, 6.45, 0.0, 0.006, 4.05, 6.05, Tema.ROJO)
			caja(5.3, 6.1, 0.0, 0.95, 4.5, 5.3, Tema.ROJO)
			texto("VIP · USO EXCLUSIVO\nAUTORIDADES", Vector3(5.1, 1.55, ZF - 0.07), PI, 26, Tema.ORO)
		else:
			caja(5.98, 6.47, 0.82, 0.9, 4.75, 5.6, Color.WHITE)  # mudador abatible
			caja(4.25, 4.29, 0.72, 0.78, 5.3, 6.06, ACERO)
			caja(5.11, 5.15, 0.72, 0.78, 5.35, 6.06, ACERO)
			caja(4.95, 5.85, 0.0, 0.006, 4.4, 5.3, AZUL)  # giro de 1,5 m
		if ruina:
			_cinta(5.095, 1.25, ZF - 0.08, 0.8)
		# bodega de aseo
		caja(6.52, W, 0.0, H, ZF - 0.02, ZF + 0.02, GRIS)
		texto("Bodega de aseo", Vector3(7.06, 1.55, ZF - 0.03), PI, 22)
	if oro:
		_placa("NÚCLEO DE BAÑOS\nPresupuesto: $480 millones\nCosto final: $2.400 millones\ncifras ficticias", -1.6, 1.3, Tema.OCEANO, false)
		caja(-0.08, -0.04, 0.95, 1.08, 2.2, 4.0, Tema.ROJO)  # cinta de inauguración
		_busto(-1.6, 4.9)
	if ruina:
		texto("¿Y LA MANTENCIÓN?", Vector3(W - 0.01, 1.6, 3.1), -PI / 2.0, 64, Tema.ROJO)
		caja(2.4, 3.6, 0.0, 0.004, 3.1, 3.7, Tema.CELESTE.darkened(0.3))  # charco


func _tradicional(v: String) -> void:
	var recorte := v == "recorte"
	var oro := v == "sobreprecio"
	var ruina := v == "abandono"
	var g0 := 0.15 if recorte else 0.1
	var g1 := 1.95 if recorte else 2.25
	var grifo := Tema.ORO if oro else ACERO
	var cub := Tema.CREMA.lightened(0.4) if oro else CUBIERTA
	_suelo(false, false)
	for par in [[-0.15, 1.2], [2.1, 5.1], [5.95, 6.5], [7.3, W + 0.15]]:  # frente cortado con tres entradas
		caja(float(par[0]), float(par[1]), 0.0, BAJO, -0.15, 0.0, MURO)
	caja(-0.15, 0.0, 0.0, BAJO, 0.0, D, MURO)
	caja(-0.15, W + 0.15, 0.0, H, D, D + 0.15, MURO)
	caja(W, W + 0.15, 0.0, H, 0.0, D, MURO)
	caja(3.78, 3.82, 0.0, H, 0.0, D, MURO)  # mujeres | hombres
	caja(6.08, 6.12, 0.0, H, 0.0, D, MURO)  # hombres | sala familiar
	var letreros := [["MUJERES", 1.65, ROSADO if recorte else Tema.OCEANO], ["HOMBRES", 5.52, Tema.CELESTE if recorte else Tema.OCEANO], ["FAMILIAR", 6.9, AZUL]]
	for l in letreros:
		caja(float(l[1]) - 0.4, float(l[1]) + 0.4, BAJO, BAJO + 0.25, -0.17, -0.15, l[2])
		texto(String(l[0]), Vector3(float(l[1]), BAJO + 0.125, -0.18), PI, 24, Tema.TINTA if recorte and String(l[0]) != "FAMILIAR" else Color.WHITE)
	if recorte:
		_puerta(Vector3(1.2, 0.0, 0.0), 0.85, 0.0, 2.2, false, ROSADO)
		_puerta(Vector3(5.1, 0.0, 0.0), 0.85, 0.0, 2.2, false, Tema.CELESTE)
	else:  # entradas en laberinto, sin puerta
		caja(0.9, 2.3, 0.0, 2.1, 0.85, 0.95, MURO)
		caja(4.75, 6.08, 0.0, 2.1, 0.85, 0.95, MURO)
	# lado de mujeres
	caja(2.3, 3.7, 0.8, 0.85, 0.0, 0.55, cub)
	_lavamanos(2.65, 0.85, grifo, ruina)
	_lavamanos(3.35, 0.85, grifo)
	caja(0.0, 0.45, 0.82, 0.86, 2.4, 3.2, Color.WHITE)  # mudador
	caja(0.0, 0.12, 1.0, 1.45, 0.78, 1.22, Tema.ORO if oro else MORADO)
	texto("$500" if recorte else ("SIN STOCK" if ruina else "GRATIS"), Vector3(0.13, 1.3, 1.0), PI / 2.0, 20)
	for x in [0.95, 1.9, 2.85]:
		caja(x - 0.015, x + 0.015, g0, g1, ZT, D, GRIS)
	caja(0.0, 3.78, g0, g1, ZT - 0.02, ZT + 0.02, GRIS)
	for i in 4:
		var x0 := float(i) * 0.95
		_puerta(Vector3(x0 + 0.15, 0.0, ZT - 0.03), 0.64, g0, g1, i == 3 and not recorte, Tema.ORO if oro else GRIS.darkened(0.2))
		_inodoro(x0 + 0.475, D, Tema.ORO if oro else Color.WHITE)
		if ruina and (i == 1 or i == 2):
			_cinta(x0 + 0.47, 1.3, ZT - 0.05, 0.55)
	# lado de hombres
	caja(3.95, 4.95, 0.8, 0.85, 0.0, 0.55, cub)
	_lavamanos(4.2, 0.85, grifo)
	_lavamanos(4.75, 0.85, grifo)
	for k in 3:
		var z := 1.6 + 0.7 * float(k)
		caja(5.73, 6.08, 0.45, 1.05, z - 0.2, z + 0.2, Color.WHITE)
		if ruina and k == 0:
			_cinta(5.7, 0.85, z, 0.4)
	if not recorte:
		for z in [1.25, 1.95, 2.65, 3.35]:
			caja(5.6, 6.08, 0.4, 1.6, z - 0.015, z + 0.015, GRIS)  # divisiones entre urinarios
		caja(3.82, 4.27, 0.82, 0.86, 2.4, 3.2, Color.WHITE)  # mudador también en el de hombres
	caja(4.94, 4.96, g0, g1, ZT, D, GRIS)
	caja(3.82, 6.08, g0, g1, ZT - 0.02, ZT + 0.02, GRIS)
	_puerta(Vector3(3.97, 0.0, ZT - 0.03), 0.7, g0, g1, true, Tema.ORO if oro else GRIS.darkened(0.2))
	if not ruina:
		_puerta(Vector3(5.1, 0.0, ZT - 0.03), 0.7, g0, g1, true, Tema.ORO if oro else GRIS.darkened(0.2))
	_inodoro(4.38, D, Tema.ORO if oro else Color.WHITE)
	_inodoro(5.52, D, Tema.ORO if oro else Color.WHITE)
	# sala familiar y accesible
	if recorte:
		caja(6.5, 7.3, 0.0, 2.2, -0.08, -0.04, TERCIADO)
		texto("ETAPA 2\nsin financiamiento", Vector3(6.9, 1.5, -0.09), PI, 30, Tema.ORO)
		_placa("OBRA PÚBLICA\nEtapa 1\nEtapa 2: sin fecha", 6.0, -2.2, Tema.ORO, true)
	else:
		_puerta(Vector3(6.5, 0.0, 0.0), 0.8, 0.0, 2.2, not (oro or ruina), Tema.ORO if oro else AZUL)
		_inodoro(6.55, D, Tema.ORO if oro else Color.WHITE)
		if oro:
			caja(6.13, W, 0.0, 0.006, 0.2, D, Tema.ROJO)
			texto("VIP · AUTORIDADES", Vector3(6.9, 1.5, -0.06), PI, 26, Tema.ORO)
		else:
			caja(7.1, W, 0.82, 0.86, 2.6, 3.4, Color.WHITE)
			caja(6.15, 6.19, 0.72, 0.78, 5.4, 6.35, ACERO)
			caja(6.47, 7.23, 0.0, 0.006, 3.9, 4.7, AZUL)
		if ruina:
			_cinta(6.9, 1.3, -0.05, 0.6)
	if oro:
		_placa("BAÑOS PÚBLICOS\nPresupuesto: $300 millones\nCosto final: $1.500 millones\ncifras ficticias", 6.0, -2.2, Tema.OCEANO, true)
		for par in [[1.2, 2.1], [5.1, 5.95], [6.5, 7.3]]:
			caja(float(par[0]), float(par[1]), 0.95, 1.08, -0.1, -0.06, Tema.ROJO)
		_busto(2.9, -1.6)
	if ruina:
		texto("¿Y LA MANTENCIÓN?", Vector3(3.6, 0.55, -0.16), PI, 40, Tema.ROJO)
		caja(1.1, 2.1, 0.0, 0.004, 3.1, 3.7, Tema.CELESTE.darkened(0.3))
	var fila: Array = [[1.65, -0.7], [1.65, -1.3], [1.55, -1.9], [1.35, -2.45], [1.0, -2.9], [0.55, -3.2]]
	var cuantas := 6 if recorte or ruina else 3
	for i in cuantas:
		_persona(float(fila[i][0]), float(fila[i][1]), Tema.PANEL.lerp(Tema.ROJO, float(i) / 6.0).lightened(0.2))
	if recorte:
		_persona(5.5, -0.7, Tema.PANEL.lightened(0.25))
