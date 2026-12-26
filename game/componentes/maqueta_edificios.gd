class_name MaquetaEdificios
extends RefCounted
## Maquetas de las obras que no son transporte público (hospital, escuela, puente, embalse, tarjeta de pago…): una escena quieta de
## cajas para la ceremonia, que «Ver a detalle» gira y acerca. Sin cinemática. La familia «generica» queda vacía: la ceremonia usa la
## maqueta de obra que el juego ya tenía (Obra3D). Solo presentación.


static func armar(p: MaquetaPiezas, fid: String) -> void:
	match fid:
		"gestion":
			_gestion(p)
		"estudio":
			_estudio(p)
		"cementerio":
			_cementerio(p)
		"carcel":
			_carcel(p)
		"deporte":
			_deporte(p)
		"cultura":
			_cultura(p)
		"hospital":
			_hospital(p)
		"escuela":
			_escuela(p)
		"aeropuerto":
			_aeropuerto(p)
		"puerto":
			_puerto(p)
		"tunel":
			_tunel(p)
		"puente":
			_puente(p)
		"agua":
			_agua(p)
		"energia":
			_energia(p)
		"parque":
			_parque(p)
		"vivienda":
			_vivienda(p)
		"seguridad":
			_seguridad(p)
		"ruta":
			_ruta(p)
		"edificio":
			_edificio(p)


static func _gente(p: MaquetaPiezas, desde: Vector3, n: int, paso: Vector3) -> void:
	var tonos := [Tema.ROJO, Tema.PANEL.lightened(0.35), Tema.ORO.darkened(0.25), Tema.CREMA.darkened(0.2)]
	for k in range(n):
		p.persona(desde + paso * float(k), tonos[k % tonos.size()])


static func _gestion(p: MaquetaPiezas) -> void:
	## Mesón con pantalla, un validador con luz verde y tres personas en fila: un servicio que empieza a funcionar.
	p.suelo(14.0, 10.0, MaquetaPiezas.VEREDA)
	p.caja(Vector3(0.0, 0.5, -1.5), Vector3(5.0, 1.0, 1.2), MaquetaPiezas.MURO)
	p.caja(Vector3(-1.0, 1.5, -1.7), Vector3(1.6, 1.0, 0.1), Tema.TINTA)
	p.caja(Vector3(-1.0, 1.5, -1.64), Vector3(1.4, 0.8, 0.04), Tema.CELESTE.lerp(Tema.PANEL, 0.4))
	p.caja(Vector3(2.4, 0.7, 0.8), Vector3(0.3, 1.4, 0.3), MaquetaPiezas.ACERO)  # validador
	p.caja(Vector3(2.4, 1.5, 0.8), Vector3(0.6, 0.4, 0.3), Tema.TINTA.lightened(0.15))
	p.caja(Vector3(2.4, 1.5, 0.97), Vector3(0.3, 0.2, 0.04), Tema.SUBE.lightened(0.25))
	_gente(p, Vector3(0.6, 0.0, 1.6), 3, Vector3(-1.1, 0.0, 0.5))
	p.caja(Vector3(0.0, 2.8, -2.4), Vector3(7.0, 0.8, 0.1), Tema.ORO)  # letrero
	p.centro = Vector3(0.0, 1.0, 0.0)
	p.radio = 9.0


static func _estudio(p: MaquetaPiezas) -> void:
	## Mesa con carpetas y una maqueta chica, tres personas alrededor.
	p.suelo(12.0, 10.0, MaquetaPiezas.VEREDA.lightened(0.1))
	p.caja(Vector3(0.0, 0.8, 0.0), Vector3(4.0, 0.12, 2.2), MaquetaPiezas.TRONCO.lightened(0.2))
	for v in [Vector3(-1.8, 0.4, -0.9), Vector3(1.8, 0.4, -0.9), Vector3(-1.8, 0.4, 0.9), Vector3(1.8, 0.4, 0.9)]:
		p.caja(v, Vector3(0.12, 0.8, 0.12), MaquetaPiezas.TRONCO)
	for k in range(4):
		p.caja(Vector3(-1.4 + 0.2 * float(k), 0.9 + 0.06 * float(k), 0.5), Vector3(0.8, 0.06, 1.0), [Tema.ROJO, Tema.ORO, Tema.CREMA, Tema.PANEL.lightened(0.3)][k])
	p.caja(Vector3(0.8, 0.9, 0.0), Vector3(1.6, 0.06, 1.2), Tema.SUBE.darkened(0.2))  # la maqueta chica
	p.caja(Vector3(0.6, 1.05, -0.2), Vector3(0.4, 0.3, 0.3), Tema.CREMA)
	p.caja(Vector3(1.1, 1.0, 0.2), Vector3(0.3, 0.2, 0.3), Tema.CREMA)
	_gente(p, Vector3(-1.0, 0.0, 1.8), 3, Vector3(1.2, 0.0, 0.0))
	p.centro = Vector3(0.0, 0.8, 0.0)
	p.radio = 8.0


static func _cementerio(p: MaquetaPiezas) -> void:
	## Portón de fierro, una senda con árboles y un muro bajo. Sobria.
	p.suelo(22.0, 20.0, MaquetaPiezas.PASTO)
	p.caja(Vector3(0.0, 0.02, -2.0), Vector3(2.0, 0.06, 16.0), MaquetaPiezas.VEREDA)
	for x in [-6.0, 6.0]:
		p.caja(Vector3(x, 0.5, 6.0), Vector3(10.0, 1.0, 0.4), MaquetaPiezas.MURO.darkened(0.1))
	for x in [-1.2, 1.2]:
		p.caja(Vector3(x, 1.2, 6.0), Vector3(0.4, 2.4, 0.4), MaquetaPiezas.MURO.darkened(0.15))
	for k in range(7):
		p.caja(Vector3(-0.9 + 0.3 * float(k), 1.0, 6.0), Vector3(0.05, 2.0, 0.05), Tema.TINTA)
	for z in [-8.0, -4.0, 0.0, 3.0]:
		p.arbol(Vector3(-2.0, 0.0, z), 3.0)
		p.arbol(Vector3(2.0, 0.0, z), 3.0)
	for k in range(10):
		p.caja(Vector3(-6.0 + float(k % 5) * 1.0, 0.3, -6.0 + 2.0 * floorf(float(k) / 5.0)), Vector3(0.5, 0.6, 0.15), MaquetaPiezas.HORMIGON)
	p.centro = Vector3(0.0, 1.0, 0.0)
	p.radio = 18.0


static func _carcel(p: MaquetaPiezas) -> void:
	## Muro perimetral, cuatro torres y módulos en estrella.
	p.suelo(30.0, 30.0, MaquetaPiezas.VEREDA.darkened(0.2))
	for lado in [[0.0, -10.0, 20.0, 0.4], [0.0, 10.0, 20.0, 0.4], [-10.0, 0.0, 0.4, 20.0], [10.0, 0.0, 0.4, 20.0]]:
		p.caja(Vector3(float(lado[0]), 1.5, float(lado[1])), Vector3(float(lado[2]), 3.0, float(lado[3])), MaquetaPiezas.HORMIGON)
	for x in [-10.0, 10.0]:
		for z in [-10.0, 10.0]:
			p.caja(Vector3(x, 2.5, z), Vector3(1.2, 5.0, 1.2), MaquetaPiezas.HORMIGON.darkened(0.1))
			p.caja(Vector3(x, 5.3, z), Vector3(1.6, 0.6, 1.6), MaquetaPiezas.VENTANA)
	for k in range(4):
		p.caja(Vector3(0.0, 1.5, 0.0), Vector3(14.0, 3.0, 2.0), MaquetaPiezas.MURO.darkened(0.08), Vector3(0.0, 45.0 * float(k), 0.0))
	p.caja(Vector3(0.0, 2.0, 0.0), Vector3(3.0, 4.0, 3.0), MaquetaPiezas.MURO)
	p.centro = Vector3(0.0, 1.5, 0.0)
	p.radio = 28.0


static func _deporte(p: MaquetaPiezas) -> void:
	## Graderías, cancha con líneas y torres de luz.
	p.suelo(40.0, 30.0, MaquetaPiezas.VEREDA.darkened(0.1))
	p.caja(Vector3(0.0, 0.05, 0.0), Vector3(20.0, 0.1, 12.0), MaquetaPiezas.PASTO.lightened(0.1))
	for v in [[0.0, -5.9, 20.0, 0.12], [0.0, 5.9, 20.0, 0.12], [-9.9, 0.0, 0.12, 12.0], [9.9, 0.0, 0.12, 12.0], [0.0, 0.0, 0.12, 12.0]]:
		p.caja(Vector3(float(v[0]), 0.12, float(v[1])), Vector3(float(v[2]), 0.04, float(v[3])), Tema.CREMA)
	for k in range(4):
		p.caja(Vector3(0.0, 0.4 + 0.8 * float(k), -8.0 - 1.0 * float(k)), Vector3(22.0, 0.8, 1.0), [Tema.ROJO, Tema.CREMA, Tema.PANEL.lightened(0.2), Tema.ROJO][k])
	for x in [-12.0, 12.0]:
		for z in [-7.0, 7.0]:
			p.caja(Vector3(x, 4.0, z), Vector3(0.3, 8.0, 0.3), MaquetaPiezas.ACERO)
			p.caja(Vector3(x, 8.2, z), Vector3(1.6, 0.8, 0.3), MaquetaPiezas.LUZ)
	_gente(p, Vector3(-4.0, 0.1, 0.0), 6, Vector3(1.6, 0.0, 0.3))
	p.centro = Vector3(0.0, 1.5, 0.0)
	p.radio = 28.0


static func _cultura(p: MaquetaPiezas) -> void:
	## Fachada con columnas, una sala con butacas a la vista y un afiche grande.
	p.suelo(24.0, 20.0, MaquetaPiezas.VEREDA)
	p.caja(Vector3(0.0, 3.0, -3.0), Vector3(14.0, 6.0, 6.0), MaquetaPiezas.MURO)
	p.caja(Vector3(0.0, 6.4, -0.4), Vector3(14.6, 0.8, 1.4), MaquetaPiezas.HORMIGON)
	for k in range(6):
		p.caja(Vector3(-5.5 + 2.2 * float(k), 3.0, 0.2), Vector3(0.6, 6.0, 0.6), Tema.CREMA)
	for k in range(4):
		p.caja(Vector3(0.0, 0.15 + 0.3 * float(k), 1.4 + 0.5 * float(k)), Vector3(10.0, 0.3, 0.5), MaquetaPiezas.HORMIGON.darkened(0.05))
	p.caja(Vector3(5.0, 1.8, 4.0), Vector3(2.4, 3.2, 0.12), Tema.ROJO)  # afiche
	p.caja(Vector3(5.0, 2.2, 4.07), Vector3(1.8, 0.8, 0.02), Tema.ORO)
	for k in range(12):  # butacas de la sala (por el costado abierto)
		p.caja(Vector3(-6.4 + 0.8 * float(k % 4), 0.4, -5.0 + 1.0 * floorf(float(k) / 4.0)), Vector3(0.6, 0.8, 0.6), Tema.ROJO.darkened(0.3))
	_gente(p, Vector3(-3.0, 0.0, 4.0), 4, Vector3(1.5, 0.0, 0.2))
	p.centro = Vector3(0.0, 3.0, 0.0)
	p.radio = 22.0


static func _hospital(p: MaquetaPiezas) -> void:
	## Torre de cinco pisos con ventanas, acceso de urgencia con ambulancia, helipuerto y la cruz en la fachada.
	p.suelo(30.0, 24.0, MaquetaPiezas.VEREDA)
	p.edificio(Vector3(0.0, 0.0, -2.0), 12.0, 6.0, 5, MaquetaPiezas.MURO)
	p.edificio(Vector3(-8.0, 0.0, 0.0), 5.0, 6.0, 2, MaquetaPiezas.MURO.darkened(0.05))
	p.caja(Vector3(0.0, 5.8, -2.0), Vector3(5.0, 0.2, 5.0), MaquetaPiezas.HORMIGON)  # helipuerto
	p.caja(Vector3(0.0, 5.92, -2.0), Vector3(2.4, 0.04, 0.4), Tema.CREMA)
	p.caja(Vector3(-1.0, 5.92, -2.0), Vector3(0.4, 0.04, 2.4), Tema.CREMA)
	p.caja(Vector3(1.0, 5.92, -2.0), Vector3(0.4, 0.04, 2.4), Tema.CREMA)
	p.caja(Vector3(4.0, 4.4, 1.05), Vector3(1.6, 0.5, 0.1), Tema.ROJO)  # cruz
	p.caja(Vector3(4.0, 4.4, 1.05), Vector3(0.5, 1.6, 0.1), Tema.ROJO)
	p.caja(Vector3(-8.0, 2.6, 4.0), Vector3(5.0, 0.2, 2.6), Tema.ROJO.darkened(0.2))  # alero de urgencia
	p.caja(Vector3(-7.0, 0.8, 5.6), Vector3(3.0, 1.4, 1.5), Tema.CREMA)  # ambulancia
	p.caja(Vector3(-7.0, 0.9, 6.36), Vector3(3.0, 0.2, 0.02), Tema.ROJO)
	p.caja(Vector3(-7.8, 1.6, 5.6), Vector3(0.4, 0.15, 0.4), Tema.CELESTE)
	p.arbol(Vector3(8.0, 0.0, 5.0), 2.4)
	p.arbol(Vector3(11.0, 0.0, 3.0), 2.4)
	_gente(p, Vector3(1.0, 0.0, 3.6), 4, Vector3(1.2, 0.0, 0.3))
	p.centro = Vector3(-1.0, 2.5, 0.0)
	p.radio = 24.0


static func _escuela(p: MaquetaPiezas) -> void:
	## Dos pisos en U, el patio con multicancha, la campana y la bandera.
	p.suelo(30.0, 26.0, MaquetaPiezas.VEREDA)
	var tono := Tema.ORO.lerp(Tema.CREMA, 0.55)
	p.edificio(Vector3(0.0, 0.0, -7.0), 16.0, 3.0, 2, tono)
	p.edificio(Vector3(-7.0, 0.0, -1.0), 3.0, 9.0, 2, tono)
	p.edificio(Vector3(7.0, 0.0, -1.0), 3.0, 9.0, 2, tono)
	p.caja(Vector3(0.0, 0.03, 0.0), Vector3(9.0, 0.06, 7.0), Tema.PANEL.lightened(0.25))  # multicancha
	p.caja(Vector3(0.0, 0.08, 0.0), Vector3(0.1, 0.02, 7.0), Tema.CREMA)
	for x in [-4.2, 4.2]:
		p.caja(Vector3(x, 1.4, 0.0), Vector3(0.1, 2.8, 0.1), MaquetaPiezas.ACERO)
	p.caja(Vector3(-3.0, 2.6, -5.3), Vector3(0.1, 1.4, 0.1), MaquetaPiezas.ACERO)  # campana
	p.caja(Vector3(-3.0, 3.1, -5.3), Vector3(0.5, 0.5, 0.5), MaquetaPiezas.ORO)
	p.caja(Vector3(3.0, 3.5, 4.5), Vector3(0.1, 7.0, 0.1), MaquetaPiezas.ACERO)  # bandera
	p.caja(Vector3(3.55, 6.6, 4.5), Vector3(0.36, 0.35, 0.04), Tema.PANEL.lightened(0.12))
	p.caja(Vector3(4.0, 6.6, 4.5), Vector3(0.6, 0.35, 0.04), Tema.CREMA)
	p.caja(Vector3(3.85, 6.25, 4.5), Vector3(0.96, 0.35, 0.04), Tema.ROJO)
	_gente(p, Vector3(-3.0, 0.0, 2.0), 7, Vector3(1.0, 0.0, -0.4))
	p.centro = Vector3(0.0, 2.0, -1.0)
	p.radio = 24.0


static func _aeropuerto(p: MaquetaPiezas) -> void:
	## Pista con marcas, terminal de vidrio, torre de control y un avión que aterriza.
	p.suelo(80.0, 40.0, MaquetaPiezas.PASTO.lerp(Tema.ORO, 0.3))
	p.caja(Vector3(0.0, 0.03, 6.0), Vector3(70.0, 0.06, 5.0), MaquetaPiezas.ASFALTO)
	var x := -32.0
	while x < 32.0:
		p.caja(Vector3(x, 0.07, 6.0), Vector3(3.0, 0.02, 0.3), Tema.CREMA)
		x += 6.0
	p.caja(Vector3(0.0, 2.0, -6.0), Vector3(22.0, 4.0, 5.0), MaquetaPiezas.VIDRIO)
	p.caja(Vector3(0.0, 4.2, -6.0), Vector3(23.0, 0.4, 6.0), MaquetaPiezas.MURO)
	p.caja(Vector3(15.0, 5.0, -6.0), Vector3(1.6, 10.0, 1.6), MaquetaPiezas.MURO)
	p.caja(Vector3(15.0, 10.6, -6.0), Vector3(3.0, 1.4, 3.0), MaquetaPiezas.VIDRIO)
	var avion := Vector3(-18.0, 4.0, 6.0)
	p.caja(avion, Vector3(9.0, 1.1, 1.1), Tema.CREMA, Vector3(0.0, 0.0, -6.0))
	p.caja(avion + Vector3(0.6, -0.1, 0.0), Vector3(2.0, 0.15, 9.0), Tema.CREMA, Vector3(0.0, 0.0, -6.0))
	p.caja(avion + Vector3(-4.0, 1.0, 0.0), Vector3(1.2, 1.8, 0.15), Tema.ROJO, Vector3(0.0, 0.0, -6.0))
	p.centro = Vector3(0.0, 2.0, 0.0)
	p.radio = 40.0


static func _puerto(p: MaquetaPiezas) -> void:
	## Muelle, dos grúas, botes de colores y el mar.
	p.caja(Vector3(0.0, -0.1, 10.0), Vector3(70.0, 0.2, 30.0), MaquetaPiezas.AGUA)
	p.caja(Vector3(0.0, 0.0, -8.0), Vector3(70.0, 0.6, 14.0), MaquetaPiezas.VEREDA.darkened(0.15))
	p.caja(Vector3(0.0, 0.3, 4.0), Vector3(30.0, 0.8, 6.0), MaquetaPiezas.HORMIGON)  # muelle
	for x in [-6.0, 6.0]:
		p.caja(Vector3(x, 5.0, 3.0), Vector3(0.8, 10.0, 0.8), Tema.ORO.darkened(0.1))
		p.caja(Vector3(x, 10.0, 5.0), Vector3(1.0, 0.8, 8.0), Tema.ORO.darkened(0.1))
	var botes := [Tema.ROJO, Tema.ORO, Tema.CELESTE.lerp(Tema.CREMA, 0.2), Tema.SUBE, Tema.CREMA]
	for k in range(5):
		p.caja(Vector3(-12.0 + 6.0 * float(k), 0.25, 10.0 + 2.0 * float(k % 2)), Vector3(3.2, 0.7, 1.2), botes[k])
		p.caja(Vector3(-12.0 + 6.0 * float(k), 0.8, 10.0 + 2.0 * float(k % 2)), Vector3(1.0, 0.6, 0.9), Tema.CREMA)
	for k in range(6):
		p.caja(Vector3(-20.0 + 2.6 * float(k), 0.9, -6.0), Vector3(2.4, 1.2, 1.2), [Tema.ROJO, Tema.PANEL.lightened(0.3), Tema.SUBE.darkened(0.1)][k % 3])
	p.centro = Vector3(0.0, 2.0, 3.0)
	p.radio = 30.0


static func _tunel(p: MaquetaPiezas) -> void:
	## Cerro con la boca del túnel, sus luces y dos pistas.
	p.suelo(60.0, 40.0, MaquetaPiezas.PASTO.lerp(Tema.ORO, 0.2))
	p.cerro(Vector3(0.0, 0.0, -12.0), 40.0, 18.0)
	p.caja(Vector3(0.0, 0.03, 4.0), Vector3(8.0, 0.06, 30.0), MaquetaPiezas.ASFALTO)
	p.caja(Vector3(0.0, 0.07, 4.0), Vector3(0.12, 0.02, 30.0), Tema.CREMA)
	p.caja(Vector3(0.0, 3.0, -6.0), Vector3(10.0, 6.0, 1.0), MaquetaPiezas.HORMIGON)
	p.caja(Vector3(0.0, 2.4, -5.9), Vector3(7.6, 4.6, 1.2), Tema.TINTA)
	for k in range(4):
		p.caja(Vector3(-3.2 + 2.1 * float(k), 4.4, -5.2), Vector3(0.6, 0.15, 0.1), MaquetaPiezas.LUZ)
	p.auto(Vector3(1.8, 0.0, 6.0), Tema.ROJO, 90.0)
	p.auto(Vector3(-1.8, 0.0, 10.0), Tema.TEXTO_SUAVE, 90.0)
	p.centro = Vector3(0.0, 3.0, -2.0)
	p.radio = 26.0


static func _puente(p: MaquetaPiezas) -> void:
	## Dos torres con cables, la calzada, el río y unos botes.
	p.suelo(70.0, 40.0, MaquetaPiezas.PASTO)
	p.caja(Vector3(0.0, 0.0, 0.0), Vector3(70.0, 0.4, 14.0), MaquetaPiezas.AGUA)
	p.caja(Vector3(0.0, 2.6, 0.0), Vector3(5.0, 0.5, 40.0), MaquetaPiezas.HORMIGON)
	p.caja(Vector3(0.0, 2.88, 0.0), Vector3(0.1, 0.02, 40.0), Tema.CREMA)
	for z in [-7.0, 7.0]:
		for x in [-2.8, 2.8]:
			p.caja(Vector3(x, 5.0, z), Vector3(0.6, 10.0, 0.6), MaquetaPiezas.HORMIGON.lightened(0.05))
		p.caja(Vector3(0.0, 9.8, z), Vector3(6.2, 0.6, 0.6), MaquetaPiezas.HORMIGON.lightened(0.05))
	for x in [-2.8, 2.8]:
		for k in range(4):
			var dz := 3.0 + 3.5 * float(k)
			var ang := rad_to_deg(atan2(7.0, dz))
			p.caja(Vector3(x, 6.3, -7.0 + dz * 0.5), Vector3(0.06, 0.06, sqrt(dz * dz + 49.0)), MaquetaPiezas.ACERO, Vector3(ang, 0.0, 0.0))
			p.caja(Vector3(x, 6.3, 7.0 - dz * 0.5), Vector3(0.06, 0.06, sqrt(dz * dz + 49.0)), MaquetaPiezas.ACERO, Vector3(-ang, 0.0, 0.0))
	p.caja(Vector3(-12.0, 0.4, 2.0), Vector3(3.0, 0.6, 1.2), Tema.ROJO)
	p.caja(Vector3(14.0, 0.4, -3.0), Vector3(3.0, 0.6, 1.2), Tema.ORO)
	p.auto(Vector3(-1.2, 2.85, 4.0), Tema.TEXTO_SUAVE, 90.0)
	p.centro = Vector3(0.0, 4.0, 0.0)
	p.radio = 30.0


static func _agua(p: MaquetaPiezas) -> void:
	## Muro de embalse, un estanque, el canal con su compuerta, cerros secos y el potrero verde que riega.
	p.suelo(60.0, 40.0, Tema.ORO.lerp(Tema.ROJO, 0.2).darkened(0.35))
	p.cerro(Vector3(-18.0, 0.0, -14.0), 22.0, 12.0, MaquetaPiezas.CERRO.lerp(Tema.ORO, 0.3))
	p.cerro(Vector3(16.0, 0.0, -16.0), 26.0, 14.0, MaquetaPiezas.CERRO.lerp(Tema.ORO, 0.3))
	p.caja(Vector3(0.0, 2.6, -8.0), Vector3(24.0, 0.4, 12.0), MaquetaPiezas.AGUA)  # el embalse
	p.caja(Vector3(0.0, 2.0, -1.8), Vector3(24.0, 4.0, 1.2), MaquetaPiezas.HORMIGON)  # muro
	p.caja(Vector3(0.0, 0.08, 6.0), Vector3(1.6, 0.16, 12.0), MaquetaPiezas.AGUA)  # canal
	p.caja(Vector3(0.0, 0.8, 2.0), Vector3(2.0, 1.2, 0.3), MaquetaPiezas.ACERO)  # compuerta
	p.caja(Vector3(9.0, 0.05, 8.0), Vector3(14.0, 0.1, 10.0), Tema.SUBE.darkened(0.15))  # potrero
	p.caja(Vector3(-10.0, 1.0, 7.0), Vector3(3.0, 2.0, 3.0), MaquetaPiezas.MURO)  # estanque
	p.caja(Vector3(-10.0, 2.1, 7.0), Vector3(3.2, 0.2, 3.2), Tema.CELESTE.lerp(Tema.PANEL, 0.3))
	p.centro = Vector3(0.0, 2.0, 0.0)
	p.radio = 30.0


static func _energia(p: MaquetaPiezas) -> void:
	## Filas de paneles solares, tres aerogeneradores y torres de alta tensión.
	p.suelo(70.0, 40.0, Tema.ORO.lerp(Tema.ROJO, 0.15).darkened(0.3))
	for fila in range(6):
		for k in range(5):
			p.caja(Vector3(-20.0 + 4.0 * float(k), 0.8, 2.0 + 2.2 * float(fila)), Vector3(3.6, 0.08, 1.4), Tema.PANEL.lightened(0.15), Vector3(-25.0, 0.0, 0.0))
	for k in range(3):
		var b := Vector3(6.0 + 7.0 * float(k), 0.0, -6.0)
		p.caja(b + Vector3(0.0, 6.0, 0.0), Vector3(0.5, 12.0, 0.5), Tema.CREMA)
		for a in [0.0, 120.0, 240.0]:
			p.caja(b + Vector3(0.0, 12.0, 0.4) + Vector3(sin(deg_to_rad(a)), cos(deg_to_rad(a)), 0.0) * 2.6, Vector3(0.3, 5.2, 0.1), Tema.CREMA, Vector3(0.0, 0.0, -a))
	for k in range(3):
		var x := -24.0 + 12.0 * float(k)
		p.caja(Vector3(x, 4.0, -10.0), Vector3(0.6, 8.0, 0.6), MaquetaPiezas.ACERO)
		p.caja(Vector3(x, 7.6, -10.0), Vector3(0.2, 0.2, 4.0), MaquetaPiezas.ACERO)
	p.caja(Vector3(-12.0, 7.4, -11.6), Vector3(24.0, 0.04, 0.04), Tema.TINTA)
	p.caja(Vector3(-12.0, 7.4, -8.4), Vector3(24.0, 0.04, 0.04), Tema.TINTA)
	p.centro = Vector3(0.0, 4.0, 0.0)
	p.radio = 36.0


static func _parque(p: MaquetaPiezas) -> void:
	## Senderos, árboles, juegos, bancas y un farol.
	p.suelo(30.0, 24.0, MaquetaPiezas.PASTO.lightened(0.1))
	p.caja(Vector3(0.0, 0.03, 0.0), Vector3(28.0, 0.06, 1.6), MaquetaPiezas.VEREDA)
	p.caja(Vector3(0.0, 0.03, 0.0), Vector3(1.6, 0.06, 22.0), MaquetaPiezas.VEREDA)
	for v in [Vector3(-8, 0, -6), Vector3(-4, 0, -8), Vector3(6, 0, -6), Vector3(10, 0, -3), Vector3(-10, 0, 5), Vector3(7, 0, 6), Vector3(-5, 0, 8)]:
		p.arbol(v, 2.6)
	p.caja(Vector3(5.0, 1.2, 3.0), Vector3(0.12, 2.4, 0.12), Tema.ROJO)  # columpio
	p.caja(Vector3(7.0, 1.2, 3.0), Vector3(0.12, 2.4, 0.12), Tema.ROJO)
	p.caja(Vector3(6.0, 2.4, 3.0), Vector3(2.2, 0.12, 0.12), Tema.ROJO)
	p.caja(Vector3(6.0, 0.6, 3.0), Vector3(0.6, 0.08, 0.4), Tema.ORO)
	p.caja(Vector3(4.0, 0.6, 5.5), Vector3(3.0, 0.1, 0.8), Tema.CELESTE.lerp(Tema.CREMA, 0.2), Vector3(0.0, 0.0, -20.0))  # resbalín
	for x in [-6.0, -3.0]:
		p.caja(Vector3(x, 0.45, 1.6), Vector3(1.6, 0.1, 0.5), MaquetaPiezas.TRONCO)
	p.caja(Vector3(2.0, 1.8, -1.4), Vector3(0.12, 3.6, 0.12), Tema.TINTA.lightened(0.15))  # farol
	p.caja(Vector3(2.0, 3.6, -1.4), Vector3(0.4, 0.3, 0.4), MaquetaPiezas.LUZ)
	_gente(p, Vector3(-2.0, 0.0, -0.2), 3, Vector3(-1.4, 0.0, 0.0))
	p.centro = Vector3(0.0, 1.2, 0.0)
	p.radio = 22.0


static func _vivienda(p: MaquetaPiezas) -> void:
	## Cuatro edificios bajos con balcones, una plaza al centro y el camión de mudanza.
	p.suelo(32.0, 28.0, MaquetaPiezas.VEREDA)
	var tonos := [Tema.ORO.lerp(Tema.CREMA, 0.5), Tema.ROJO.lerp(Tema.CREMA, 0.6), Tema.CREMA, Tema.SUBE.lerp(Tema.CREMA, 0.6)]
	var lugares := [Vector3(-7, 0, -6), Vector3(7, 0, -6), Vector3(-7, 0, 6), Vector3(7, 0, 6)]
	for k in range(4):
		p.edificio(lugares[k], 8.0, 5.0, 4, tonos[k])
		for piso in range(1, 4):
			p.caja(lugares[k] + Vector3(0.0, 1.1 * float(piso), 2.8), Vector3(6.0, 0.1, 0.6), MaquetaPiezas.HORMIGON)
	p.caja(Vector3(0.0, 0.03, 0.0), Vector3(6.0, 0.06, 4.0), MaquetaPiezas.PASTO)
	p.arbol(Vector3(0.0, 0.0, 0.0), 2.4)
	p.caja(Vector3(-2.0, 1.0, 11.0), Vector3(4.0, 2.0, 1.8), Tema.CREMA)  # camión de mudanza
	p.caja(Vector3(0.6, 0.8, 11.0), Vector3(1.4, 1.6, 1.8), Tema.ROJO)
	p.caja(Vector3(-4.6, 0.4, 11.0), Vector3(0.8, 0.8, 0.8), MaquetaPiezas.TRONCO.lightened(0.3))
	_gente(p, Vector3(-6.0, 0.0, 10.0), 3, Vector3(0.0, 0.0, -1.0))
	p.centro = Vector3(0.0, 2.0, 0.0)
	p.radio = 28.0


static func _seguridad(p: MaquetaPiezas) -> void:
	## Edificio de dos pisos con portón, una torre de antena y dos vehículos.
	p.suelo(26.0, 20.0, MaquetaPiezas.VEREDA)
	p.edificio(Vector3(-2.0, 0.0, -3.0), 12.0, 5.0, 2, MaquetaPiezas.MURO)
	p.caja(Vector3(5.5, 1.3, -0.4), Vector3(3.6, 2.6, 0.2), Tema.TINTA.lightened(0.2))  # portón
	p.caja(Vector3(-2.0, 2.6, -0.45), Vector3(12.0, 0.25, 0.1), Tema.SUBE.darkened(0.3))
	p.caja(Vector3(8.0, 6.0, -5.0), Vector3(0.4, 12.0, 0.4), MaquetaPiezas.ACERO)
	p.caja(Vector3(8.0, 11.6, -5.0), Vector3(1.4, 0.2, 0.2), MaquetaPiezas.ROJO)
	p.auto(Vector3(-3.0, 0.0, 3.0), Tema.CREMA)
	p.auto(Vector3(1.0, 0.0, 3.4), Tema.SUBE.darkened(0.3))
	p.caja(Vector3(-3.0, 0.98, 3.0), Vector3(0.5, 0.12, 0.3), Tema.ROJO)
	p.centro = Vector3(0.0, 2.0, 0.0)
	p.radio = 20.0


static func _ruta(p: MaquetaPiezas) -> void:
	## Dos calzadas con barrera, un enlace en trébol, camión y autos, cerros al fondo.
	p.suelo(80.0, 50.0, MaquetaPiezas.PASTO.lerp(Tema.ORO, 0.25))
	p.cerro(Vector3(-20.0, 0.0, -20.0), 30.0, 12.0)
	p.cerro(Vector3(18.0, 0.0, -22.0), 34.0, 14.0)
	for z in [-2.6, 2.6]:
		p.caja(Vector3(0.0, 0.03, z), Vector3(76.0, 0.06, 4.4), MaquetaPiezas.ASFALTO)
	p.caja(Vector3(0.0, 0.3, 0.0), Vector3(76.0, 0.5, 0.3), MaquetaPiezas.ACERO)  # barrera central
	for k in range(8):  # el trébol: un anillo de tramos
		var a := TAU * float(k) / 8.0
		p.caja(Vector3(18.0 + cos(a) * 6.0, 0.04, 9.0 + sin(a) * 6.0), Vector3(4.8, 0.06, 2.4), MaquetaPiezas.ASFALTO, Vector3(0.0, -rad_to_deg(a) + 90.0, 0.0))
	p.caja(Vector3(18.0, 0.04, 16.0), Vector3(3.0, 0.06, 14.0), MaquetaPiezas.ASFALTO)
	p.caja(Vector3(-6.0, 1.0, 2.6), Vector3(5.0, 1.8, 1.6), Tema.CREMA)  # camión
	p.caja(Vector3(-2.8, 0.9, 2.6), Vector3(1.4, 1.6, 1.6), Tema.ROJO)
	p.auto(Vector3(6.0, 0.0, -2.6), Tema.TEXTO_SUAVE)
	p.auto(Vector3(14.0, 0.0, 2.6), Tema.ORO.darkened(0.2))
	p.auto(Vector3(-16.0, 0.0, -2.6), Tema.PANEL.lightened(0.3))
	p.centro = Vector3(4.0, 1.0, 2.0)
	p.radio = 34.0


static func _edificio(p: MaquetaPiezas) -> void:
	## Fachada de cuatro pisos, la escalinata y la bandera.
	p.suelo(26.0, 20.0, MaquetaPiezas.VEREDA)
	p.edificio(Vector3(0.0, 0.0, -3.0), 14.0, 6.0, 4, MaquetaPiezas.MURO)
	for k in range(4):
		p.caja(Vector3(0.0, 0.1 + 0.2 * float(k), 1.4 - 0.5 * float(k)), Vector3(6.0 - 0.4 * float(k), 0.2, 0.5), MaquetaPiezas.HORMIGON)
	p.caja(Vector3(0.0, 1.6, 0.05), Vector3(2.4, 2.4, 0.12), MaquetaPiezas.TRONCO)
	p.caja(Vector3(6.0, 3.5, 2.0), Vector3(0.1, 7.0, 0.1), MaquetaPiezas.ACERO)
	p.caja(Vector3(6.55, 6.6, 2.0), Vector3(0.36, 0.35, 0.04), Tema.PANEL.lightened(0.12))
	p.caja(Vector3(7.0, 6.6, 2.0), Vector3(0.6, 0.35, 0.04), Tema.CREMA)
	p.caja(Vector3(6.85, 6.25, 2.0), Vector3(0.96, 0.35, 0.04), Tema.ROJO)
	_gente(p, Vector3(-5.0, 0.0, 3.0), 6, Vector3(1.0, 0.0, 0.0))
	p.centro = Vector3(0.0, 2.5, 0.0)
	p.radio = 22.0
