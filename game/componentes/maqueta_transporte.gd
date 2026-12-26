class_name MaquetaTransporte
extends RefCounted
## Maquetas del transporte público para la ceremonia y la cinemática de inauguración (docs/DECISIONES.md § Inauguraciones con
## detalle): Metro subterráneo y en viaducto, tren rápido, tren, tranvía y corredor de buses aquí; buses eléctricos, teleférico,
## ascensor, terminal, barcaza y ciclovía en MaquetaTransporte2. Cada una deja sus piezas, los recorridos de sus trenes y buses por
## el avance `t` y una cámara por toma (las claves «camara» de data/inauguraciones.json). Solo presentación.

static var VIDRIO_TECHO := Tema.CELESTE.lerp(Tema.CREMA, 0.5)


static func armar(p: MaquetaPiezas, fid: String) -> bool:
	## Arma la maqueta de transporte `fid`; false si la familia no es de transporte.
	match fid:
		"metro_subterraneo":
			_metro_subterraneo(p)
		"metro_viaducto":
			_metro_viaducto(p)
		"tren_rapido":
			_tren_rapido(p)
		"tren":
			_tren(p)
		"tranvia":
			_tranvia(p)
		"corredor_buses":
			_corredor(p)
		_:
			return MaquetaTransporte2.armar(p, fid)
	return true


static func _metro_subterraneo(p: MaquetaPiezas) -> void:
	## Corte del terreno: la calle arriba y, a la vista por el frente abierto, la escalera, el andén y el túnel con su tren.
	var y_anden := -6.6
	var y_techo := -4.4
	p.cielo = Tema.PANEL.darkened(0.35)  # bajo tierra lo que no es maqueta se lee como oscuridad
	p.caja(Vector3(0.0, -9.6, 16.0), Vector3(140.0, 1.6, 28.0), MaquetaPiezas.TIERRA.darkened(0.25))  # el suelo delante del corte
	p.caja(Vector3(0.0, -0.2, -3.85), Vector3(100.0, 0.4, 8.3), MaquetaPiezas.HORMIGON)  # losa de la calle (con el hueco de la escalera al frente)
	p.caja(Vector3(-29.5, -0.2, 1.25), Vector3(41.0, 0.4, 1.9), MaquetaPiezas.HORMIGON)
	p.caja(Vector3(24.0, -0.2, 1.25), Vector3(52.0, 0.4, 1.9), MaquetaPiezas.HORMIGON)
	p.calle(-50.0, 50.0, -3.6, 3.6)
	p.ciudad(-7.4, -40.0, 40.0, 3)
	for x in [-30.0, -18.0, -12.0, 9.0, 16.0, 28.0]:
		p.arbol(Vector3(x, 0.0, -1.0))
	p.caja(Vector3(0.0, -4.5, -5.1), Vector3(100.0, 8.2, 5.8), MaquetaPiezas.TIERRA)  # tierra detrás del andén
	p.caja(Vector3(0.0, -8.4, 0.0), Vector3(140.0, 1.6, 4.4), MaquetaPiezas.TIERRA)  # tierra bajo las vías
	p.caja(Vector3(-29.5, -2.4, 0.0), Vector3(41.0, 4.0, 4.4), MaquetaPiezas.TIERRA)  # tierra entre la calle y el túnel (con el hueco de la escalera)
	p.caja(Vector3(24.0, -2.4, 0.0), Vector3(52.0, 4.0, 4.4), MaquetaPiezas.TIERRA)
	p.caja(Vector3(-5.5, -2.4, -1.4), Vector3(7.0, 4.0, 1.6), MaquetaPiezas.TIERRA)  # detrás de la escalera
	p.caja(Vector3(-5.6, 0.9, 1.0), Vector3(3.6, 0.12, 2.0), p.color_linea)  # techo de la boca de acceso, del color de la línea
	for k in [-7.3, -3.9]:
		p.caja(Vector3(k, 0.45, 1.0), Vector3(0.12, 0.9, 0.12), MaquetaPiezas.ACERO)
	for i in range(14):  # escalera mecánica: de la vereda al andén
		p.caja(Vector3(-8.8 + 0.5 * float(i), -0.45 - 0.44 * float(i), 1.0), Vector3(0.52, 0.12, 1.1), MaquetaPiezas.ACERO)
	p.caja(Vector3(-5.6, -3.4, 1.6), Vector3(9.8, 0.1, 0.1), MaquetaPiezas.ACERO, Vector3(0.0, 0.0, -41.0))  # pasamanos
	p.caja(Vector3(-5.7, -3.5, 1.0), Vector3(8.7, 0.3, 1.1), MaquetaPiezas.HORMIGON.darkened(0.1), Vector3(0.0, 0.0, -41.3))  # losa bajo los peldaños
	p.caja(Vector3(0.0, y_anden - 0.5, -1.2), Vector3(18.0, 1.0, 2.0), MaquetaPiezas.HORMIGON)  # andén
	p.caja(Vector3(0.0, y_anden + 0.01, -0.28), Vector3(18.0, 0.02, 0.14), MaquetaPiezas.ORO)  # línea amarilla
	p.caja(Vector3(0.0, y_techo - 0.1, -1.0), Vector3(18.0, 0.2, 2.4), MaquetaPiezas.HORMIGON.darkened(0.1))  # cielo del andén
	for x in [-6.0, -2.0, 2.0, 6.0]:
		p.caja(Vector3(x, (y_anden + y_techo) * 0.5, -1.8), Vector3(0.35, y_techo - y_anden, 0.35), MaquetaPiezas.MURO)
	for x in [-4.0, 0.0, 4.0]:
		p.caja(Vector3(x, y_anden + 0.25, -1.6), Vector3(1.4, 0.12, 0.4), MaquetaPiezas.TRONCO)  # bancas
	p.caja(Vector3(0.0, y_anden + 1.3, -2.15), Vector3(4.0, 1.2, 0.06), Tema.CREMA)  # mapa de la línea en el muro
	p.caja(Vector3(0.0, y_anden + 1.3, -2.1), Vector3(3.4, 0.12, 0.04), p.color_linea)
	for k in range(5):
		p.caja(Vector3(-1.6 + 0.8 * float(k), y_anden + 1.3, -2.08), Vector3(0.18, 0.18, 0.04), Tema.TINTA)
	for k in range(8):  # luces del andén: se encienden una por una
		p.luz(Vector3(-7.0 + 2.0 * float(k), y_techo - 0.24, -1.0), Vector3(1.2, 0.08, 0.5), 0.2 + 0.02 * float(k))
	p.caja(Vector3(0.0, y_anden - 0.9, 0.3), Vector3(100.0, 0.12, 0.1), MaquetaPiezas.ACERO)  # rieles
	p.caja(Vector3(0.0, y_anden - 0.9, 1.0), Vector3(100.0, 0.12, 0.1), MaquetaPiezas.ACERO)
	var x := -48.0
	while x < 48.0:  # anillos del túnel y sus luces fuera de la estación
		if absf(x) > 9.5:
			p.caja(Vector3(x, y_techo - 0.15, 0.8), Vector3(0.3, 0.3, 3.0), MaquetaPiezas.HORMIGON)
			p.caja(Vector3(x, (y_anden + y_techo) * 0.5 - 0.5, -0.65), Vector3(0.3, 3.2, 0.3), MaquetaPiezas.HORMIGON)
			p.caja(Vector3(x - 0.2, -5.4, -0.45), Vector3(0.3, 0.12, 0.08), MaquetaPiezas.LUZ)
		x += 2.6
	p.caja(Vector3(-29.5, -6.0, -1.5), Vector3(41.0, 3.2, 1.4), MaquetaPiezas.TIERRA.lightened(0.06))  # muro del túnel
	p.caja(Vector3(29.5, -6.0, -1.5), Vector3(41.0, 3.2, 1.4), MaquetaPiezas.TIERRA.lightened(0.06))
	p.caja(Vector3(36.0, y_anden - 0.5, -1.2), Vector3(8.0, 1.0, 1.0), MaquetaPiezas.HORMIGON)  # la estación siguiente
	for k in range(3):
		p.caja(Vector3(33.5 + 2.5 * float(k), y_techo - 0.3, -0.9), Vector3(1.0, 0.08, 0.4), MaquetaPiezas.LUZ)
	for k in range(6):
		p.persona(Vector3(-5.5 + 2.1 * float(k), y_anden, -1.5 + 0.3 * float(k % 2)), [Tema.ROJO, Tema.PANEL.lightened(0.3), Tema.ORO.darkened(0.2)][k % 3])
	var tren := p.empezar_movil([[0.4, 0.58, Vector3(-62.0, y_anden - 1.0, 0.65), Vector3(0.0, y_anden - 1.0, 0.65)],
			[0.64, 0.86, Vector3(0.0, y_anden - 1.0, 0.65), Vector3(64.0, y_anden - 1.0, 0.65)]])
	p.tren(5, 3.6, p.color_linea, 1.45)
	p.terminar_movil()
	p.camara("escalera", Vector3(-12.0, 3.2, 9.0), Vector3(-6.0, -1.0, 0.8), Vector3(-3.6, -4.6, 6.5), Vector3(0.0, -6.2, -0.8))
	p.camara("anden_luces", Vector3(-9.0, -5.2, 7.0), Vector3(2.0, -5.6, -1.4), Vector3(-5.0, -5.5, 6.0), Vector3(4.0, -5.8, -1.4))
	p.camara("tren_entra", Vector3(8.0, -5.5, 4.6), Vector3(-12.0, -6.4, 0.8), Vector3(6.5, -5.6, 4.2), Vector3(-6.0, -6.4, 0.8))
	p.camara("tunel", Vector3(-7.0, 1.6, 5.2), Vector3(4.0, 0.5, 0.0), Vector3(-5.0, 1.4, 4.2), Vector3(5.0, 0.5, 0.0), tren)
	p.camara("mapa", Vector3(0.0, -3.0, 9.0), Vector3(0.0, -5.0, 0.0), Vector3(0.0, 30.0, 26.0), Vector3(0.0, -1.0, -3.0))
	p.centro = Vector3(0.0, -3.4, -1.0)
	p.radio = 24.0
	p.t_ceremonia = 0.62


static func _metro_viaducto(p: MaquetaPiezas) -> void:
	## La línea elevada: pilares, viga con baranda, estación con techo curvo y escalera, la calle con autos debajo.
	p.suelo(120.0, 40.0, MaquetaPiezas.PASTO.lightened(0.1))
	p.calle(-60.0, 60.0, 1.0, 5.0)
	p.ciudad(-8.5, -50.0, 50.0, 1, 7)
	p.ciudad(9.0, -50.0, 50.0, 4, 4)
	p.fila_autos(2.0, -40.0, 40.0, 7.0)
	var x := -54.0
	while x <= 54.0:
		p.caja(Vector3(x, 2.8, 1.0), Vector3(0.8, 5.6, 0.8), MaquetaPiezas.HORMIGON)
		x += 6.0
	p.caja(Vector3(0.0, 5.9, 1.0), Vector3(116.0, 0.6, 2.6), MaquetaPiezas.HORMIGON.lightened(0.05))  # viga
	p.caja(Vector3(0.0, 6.55, 2.25), Vector3(116.0, 0.5, 0.08), MaquetaPiezas.ACERO)  # baranda
	p.caja(Vector3(0.0, 6.55, -0.25), Vector3(116.0, 0.5, 0.08), MaquetaPiezas.ACERO)
	p.caja(Vector3(0.0, 5.95, -1.2), Vector3(14.0, 0.5, 2.2), MaquetaPiezas.HORMIGON)  # andén elevado
	p.caja(Vector3(0.0, 6.21, -0.2), Vector3(14.0, 0.02, 0.14), MaquetaPiezas.ORO)
	for k in range(5):  # techo curvo, en tramos
		p.caja(Vector3(0.0, 9.0 + 0.25 * sin(float(k) * 0.8), -1.8 + 1.0 * float(k)), Vector3(15.0, 0.12, 1.05), VIDRIO_TECHO, Vector3(-22.0 + 11.0 * float(k), 0.0, 0.0))
	for xx in [-6.5, 6.5]:
		p.caja(Vector3(xx, 7.6, -2.1), Vector3(0.25, 2.8, 0.25), MaquetaPiezas.ACERO)
	p.caja(Vector3(-11.0, 3.0, -2.6), Vector3(8.6, 0.25, 1.1), MaquetaPiezas.ACERO, Vector3(0.0, 0.0, 41.0))  # escalera mecánica
	for k in range(6):
		p.persona(Vector3(-5.0 + 2.0 * float(k), 6.2, -1.4 - 0.4 * float(k % 2)), [Tema.ROJO, Tema.PANEL.lightened(0.35), Tema.ORO.darkened(0.25)][k % 3])
	var tren := p.empezar_movil([[0.12, 0.3, Vector3(-74.0, 6.2, 1.0), Vector3(0.0, 6.2, 1.0)], [0.4, 0.86, Vector3(0.0, 6.2, 1.0), Vector3(64.0, 6.2, 1.0)]])
	p.tren(5, 3.6, p.color_linea, 1.45)
	p.terminar_movil()
	p.camara("pilar", Vector3(5.0, 0.8, 6.0), Vector3(3.0, 6.0, 1.0), Vector3(7.0, 8.0, 10.0), Vector3(0.0, 6.2, 0.0))
	p.camara("anden_elevado", Vector3(-4.0, 7.4, -7.0), Vector3(3.0, 6.6, 1.0), Vector3(2.0, 7.2, -7.0), Vector3(-4.0, 6.6, 1.0))
	p.camara("costado_tren", Vector3(-3.0, 1.0, 10.0), Vector3(6.0, -1.6, 0.0), Vector3(3.0, 1.6, 10.0), Vector3(8.0, -2.4, 0.0), tren)
	p.camara("ventana", Vector3(0.0, 1.35, 0.0), Vector3(3.0, -3.6, 9.0), Vector3(0.0, 1.35, 0.0), Vector3(-3.0, -3.8, 9.0), tren)
	p.camara("aerea", Vector3(0.0, 22.0, 30.0), Vector3(0.0, 4.0, 0.0), Vector3(0.0, 40.0, 42.0), Vector3(0.0, 0.0, 0.0))
	p.centro = Vector3(0.0, 5.0, 0.0)
	p.radio = 26.0
	p.t_ceremonia = 0.3


static func _tren_rapido(p: MaquetaPiezas) -> void:
	## De la estación del reloj al mar: vía con catenaria por el valle de parrones, un túnel bajo el cerro y la llegada junto al mar.
	p.suelo(200.0, 60.0, MaquetaPiezas.PASTO.lerp(Tema.ORO, 0.2))
	p.caja(Vector3(100.0, 0.0, 0.0), Vector3(60.0, 0.3, 80.0), MaquetaPiezas.AGUA)  # el mar
	p.caja(Vector3(-7.5, 0.05, 0.0), Vector3(135.0, 0.1, 2.0), MaquetaPiezas.HORMIGON.darkened(0.2))  # balasto
	var x := -70.0
	while x <= 56.0:  # postes de la catenaria
		p.caja(Vector3(x, 2.4, -1.3), Vector3(0.15, 4.8, 0.15), MaquetaPiezas.ACERO)
		p.caja(Vector3(x, 4.7, -0.5), Vector3(0.1, 0.1, 1.6), MaquetaPiezas.ACERO)
		x += 9.0
	p.caja(Vector3(-7.0, 4.6, 0.3), Vector3(126.0, 0.05, 0.05), MaquetaPiezas.ACERO)
	for fila in range(5):  # parrones
		for k in range(5):
			p.caja(Vector3(-36.0 + 8.0 * float(k), 0.5, 6.0 + 2.0 * float(fila)), Vector3(6.0, 0.9, 0.5), MaquetaPiezas.COPA.lightened(0.1))
			p.caja(Vector3(-30.0 + 8.0 * float(k), 0.5, -6.0 - 2.0 * float(fila)), Vector3(6.0, 0.9, 0.5), MaquetaPiezas.COPA)
	p.cerro(Vector3(-20.0, 0.0, -24.0), 40.0, 14.0)
	p.cerro(Vector3(27.0, 0.0, 0.0), 22.0, 12.0)  # el cerro del túnel
	p.caja(Vector3(16.2, 1.6, 0.0), Vector3(0.6, 3.2, 3.2), MaquetaPiezas.HORMIGON)  # bocas del túnel
	p.caja(Vector3(37.8, 1.6, 0.0), Vector3(0.6, 3.2, 3.2), MaquetaPiezas.HORMIGON)
	p.caja(Vector3(16.0, 1.4, 0.0), Vector3(0.6, 2.6, 1.9), Tema.TINTA)
	p.caja(Vector3(38.0, 1.4, 0.0), Vector3(0.6, 2.6, 1.9), Tema.TINTA)
	for xs in [-60.0, 56.0]:  # estaciones de salida y de llegada
		p.caja(Vector3(xs, 0.5, -2.4), Vector3(22.0, 1.0, 2.6), MaquetaPiezas.HORMIGON)
		p.caja(Vector3(xs, 4.2, -2.6), Vector3(22.0, 0.2, 3.4), MaquetaPiezas.MURO)
		for k in range(4):
			p.caja(Vector3(xs - 9.0 + 6.0 * float(k), 2.6, -3.6), Vector3(0.3, 3.2, 0.3), MaquetaPiezas.ACERO)
	p.caja(Vector3(-60.0, 5.6, -3.9), Vector3(3.0, 3.0, 0.3), Tema.CREMA)  # el reloj grande
	p.caja(Vector3(-60.0, 6.1, -3.7), Vector3(0.12, 1.1, 0.06), Tema.TINTA)
	p.caja(Vector3(-59.6, 5.6, -3.7), Vector3(0.8, 0.12, 0.06), Tema.ROJO)
	for k in range(8):
		p.persona(Vector3(-67.0 + 2.0 * float(k), 1.0, -2.6 - 0.3 * float(k % 2)), [Tema.ROJO, Tema.PANEL.lightened(0.35), Tema.ORO.darkened(0.25), Tema.CREMA.darkened(0.2)][k % 4])
		p.persona(Vector3(50.0 + 2.0 * float(k), 1.0, -2.6 - 0.3 * float(k % 2)), [Tema.PANEL.lightened(0.35), Tema.ORO.darkened(0.25), Tema.ROJO][k % 3])
	var tren := p.empezar_movil([[0.14, 0.72, Vector3(-58.0, 0.1, 0.0), Vector3(54.0, 0.1, 0.0)]])
	p.tren(6, 3.4, Tema.ROJO, 1.5, true)
	p.terminar_movil()
	p.camara("reloj", Vector3(-63.0, 4.0, 8.0), Vector3(-60.0, 4.6, -3.6), Vector3(-56.0, 3.0, 10.0), Vector3(-60.0, 1.4, 0.0))
	p.camara("valle", Vector3(4.0, 1.8, 9.0), Vector3(-3.0, 0.6, 0.0), Vector3(-4.0, 2.2, 9.0), Vector3(3.0, 0.6, 0.0), tren)
	p.camara("tunel_mar", Vector3(8.0, 30.0, 36.0), Vector3(28.0, 0.0, 0.0), Vector3(40.0, 26.0, 32.0), Vector3(62.0, 0.0, -2.0))
	p.camara("llegada", Vector3(64.0, 3.2, 9.0), Vector3(54.0, 1.2, -1.0), Vector3(62.0, 2.6, 7.0), Vector3(54.0, 1.2, -1.5))
	p.centro = Vector3(-58.0, 1.5, 0.0)
	p.radio = 22.0
	p.t_ceremonia = 0.0


static func _tren(p: MaquetaPiezas) -> void:
	## Estación con andén techado y paso bajo nivel, vía doble con catenaria, casas y un cerro al fondo.
	p.suelo(160.0, 50.0, MaquetaPiezas.PASTO)
	for z in [0.6, 2.4]:
		p.caja(Vector3(10.0, 0.05, z), Vector3(150.0, 0.1, 1.5), MaquetaPiezas.HORMIGON.darkened(0.25))
	var x := -60.0
	while x <= 80.0:
		p.caja(Vector3(x, 2.3, -0.4), Vector3(0.15, 4.6, 0.15), MaquetaPiezas.ACERO)
		p.caja(Vector3(x, 4.5, 0.9), Vector3(0.1, 0.1, 2.8), MaquetaPiezas.ACERO)
		x += 10.0
	p.caja(Vector3(0.0, 0.5, -1.6), Vector3(20.0, 1.0, 2.6), MaquetaPiezas.HORMIGON)  # andén
	p.caja(Vector3(0.0, 1.01, -0.4), Vector3(20.0, 0.02, 0.14), MaquetaPiezas.ORO)
	p.caja(Vector3(0.0, 4.0, -1.8), Vector3(20.0, 0.2, 3.2), Tema.ROJO.darkened(0.25))  # techo del andén
	for k in range(5):
		p.caja(Vector3(-8.0 + 4.0 * float(k), 2.5, -2.9), Vector3(0.25, 3.0, 0.25), MaquetaPiezas.ACERO)
	p.caja(Vector3(9.0, 0.6, 5.0), Vector3(2.0, 1.2, 2.0), MaquetaPiezas.MURO)  # salida del paso bajo nivel
	p.caja(Vector3(9.0, 1.3, 5.0), Vector3(2.4, 0.15, 2.4), Tema.ROJO.darkened(0.25))
	p.ciudad(-9.0, -50.0, 60.0, 2, 3)
	p.ciudad(10.0, 14.0, 60.0, 5, 2)
	p.cerro(Vector3(10.0, 0.0, -24.0), 46.0, 16.0)
	for k in range(8):
		p.persona(Vector3(-7.0 + 2.0 * float(k), 1.0, -1.8 - 0.3 * float(k % 2)), [Tema.ROJO, Tema.PANEL.lightened(0.35), Tema.ORO.darkened(0.25)][k % 3])
	var tren := p.empezar_movil([[0.0, 0.22, Vector3(-60.0, 0.1, 0.6), Vector3(0.0, 0.1, 0.6)], [0.3, 0.96, Vector3(0.0, 0.1, 0.6), Vector3(90.0, 0.1, 0.6)]])
	p.tren(3, 4.2, Tema.ROJO, 1.5)
	p.terminar_movil()
	p.camara("anden", Vector3(9.0, 2.2, 6.0), Vector3(-8.0, 1.0, 0.6), Vector3(7.0, 2.0, 5.0), Vector3(-2.0, 1.0, 0.6))
	p.camara("casas", Vector3(-5.0, 2.4, 9.0), Vector3(3.0, 0.8, 0.0), Vector3(5.0, 2.8, 9.0), Vector3(-2.0, 0.8, 0.0), tren)
	p.camara("aleja", Vector3(0.0, 18.0, 24.0), Vector3(22.0, 0.0, 0.0), Vector3(-12.0, 26.0, 30.0), Vector3(44.0, 0.0, 0.0))
	p.centro = Vector3(0.0, 1.5, 0.0)
	p.radio = 22.0
	p.t_ceremonia = 0.24


static func _tranvia(p: MaquetaPiezas) -> void:
	## Rieles en el pasto con adoquín, paradero bajo con techo de vidrio, árboles y bicicletas, y el cruce con semáforo con prioridad.
	p.suelo(140.0, 50.0, MaquetaPiezas.VEREDA.darkened(0.1))
	p.calle(-60.0, 60.0, 4.6, 3.6)
	p.calle(-60.0, 60.0, -4.6, 3.6, false)
	p.caja(Vector3(0.0, 0.05, 0.0), Vector3(120.0, 0.1, 3.0), MaquetaPiezas.PASTO.lightened(0.15))  # faja de pasto
	for z in [-1.4, 1.4]:
		p.caja(Vector3(0.0, 0.08, z), Vector3(120.0, 0.1, 0.25), MaquetaPiezas.HORMIGON)  # adoquín
	for z in [-0.4, 0.4]:
		p.caja(Vector3(0.0, 0.14, z), Vector3(120.0, 0.06, 0.08), MaquetaPiezas.ACERO)
	p.caja(Vector3(24.0, 0.03, 0.0), Vector3(9.0, 0.06, 50.0), MaquetaPiezas.ASFALTO)  # la avenida que cruza
	for z in [-9.0, -12.5, 9.0, 12.5]:
		p.auto(Vector3(24.0 + (1.2 if z > 0.0 else -1.2), 0.0, z), Tema.TEXTO_SUAVE.darkened(0.1), 90.0)
	p.caja(Vector3(0.0, 0.25, -2.0), Vector3(8.0, 0.3, 1.0), MaquetaPiezas.HORMIGON.lightened(0.05))  # paradero a ras
	p.caja(Vector3(0.0, 2.5, -2.2), Vector3(8.0, 0.08, 1.6), VIDRIO_TECHO)
	for xx in [-3.6, 3.6]:
		p.caja(Vector3(xx, 1.35, -2.6), Vector3(0.12, 2.3, 0.12), MaquetaPiezas.ACERO)
	p.persona(Vector3(-1.0, 0.4, -2.0), Tema.ROJO.darkened(0.1))
	p.caja(Vector3(-0.2, 0.75, -1.9), Vector3(0.6, 0.45, 0.4), Tema.PANEL.lightened(0.2))  # coche de guagua
	p.persona(Vector3(1.5, 0.4, -2.1), Tema.ORO.darkened(0.25))
	var x := -54.0
	while x < 54.0:
		p.arbol(Vector3(x, 0.0, 7.4), 2.0)
		p.arbol(Vector3(x + 4.0, 0.0, -7.4), 2.0)
		x += 9.0
	for k in range(4):  # bicicletas estacionadas
		p.caja(Vector3(-10.0 + 0.7 * float(k), 0.45, -6.7), Vector3(0.08, 0.7, 1.3), Tema.TINTA.lightened(0.2))
	p.caja(Vector3(20.0, 1.6, -1.8), Vector3(0.15, 3.2, 0.15), Tema.TINTA.lightened(0.2))  # semáforo
	p.caja(Vector3(20.0, 3.3, -1.8), Vector3(0.4, 0.9, 0.3), Tema.TINTA.lightened(0.1))
	p.luz(Vector3(20.0, 3.1, -1.62), Vector3(0.24, 0.24, 0.06), 0.76, Tema.SUBE.lightened(0.2))
	p.ciudad(-11.0, -50.0, 50.0, 6, 4)
	var tranvia := p.empezar_movil([[0.0, 0.22, Vector3(-46.0, 0.12, 0.0), Vector3(0.0, 0.12, 0.0)], [0.45, 1.0, Vector3(0.0, 0.12, 0.0), Vector3(36.0, 0.12, 0.0)]])
	p.tren(3, 3.4, p.color_linea, 1.25, true)
	p.terminar_movil()
	p.camara("riel", Vector3(-8.0, 0.45, 0.9), Vector3(-30.0, 0.3, 0.0), Vector3(-6.0, 0.7, 1.4), Vector3(-14.0, 0.7, 0.0))
	p.camara("puerta", Vector3(3.5, 1.3, -5.4), Vector3(-0.5, 0.8, -0.8), Vector3(2.5, 1.4, -5.6), Vector3(-1.5, 0.8, -0.8))
	p.camara("arboles", Vector3(-6.0, 3.2, 8.0), Vector3(3.0, 0.8, 0.0), Vector3(4.0, 3.0, 8.0), Vector3(-2.0, 0.8, 0.0), tranvia)
	p.camara("cruce", Vector3(36.0, 15.0, 17.0), Vector3(23.0, 0.0, 0.0), Vector3(34.0, 13.0, 15.0), Vector3(26.0, 0.0, 0.0))
	p.centro = Vector3(0.0, 1.0, 0.0)
	p.radio = 20.0
	p.t_ceremonia = 0.25


static func _corredor(p: MaquetaPiezas) -> void:
	## Pista central roja con separadores, paradero largo con pago antes de subir, dos buses articulados y el taco a los lados.
	p.suelo(140.0, 50.0, MaquetaPiezas.VEREDA.darkened(0.1))
	p.caja(Vector3(0.0, 0.03, 0.0), Vector3(130.0, 0.06, 15.0), MaquetaPiezas.ASFALTO)
	p.caja(Vector3(0.0, 0.07, 0.0), Vector3(130.0, 0.04, 3.4), Tema.ROJO.darkened(0.3))  # pista solo bus
	var x := -62.0
	while x < 62.0:
		for z in [-1.8, 1.8]:
			p.caja(Vector3(x, 0.15, z), Vector3(0.9, 0.18, 0.25), Tema.CREMA)
		x += 3.0
	p.fila_autos(3.6, -60.0, 60.0, 3.1)
	p.fila_autos(-3.6, -58.0, 60.0, 3.3)
	p.caja(Vector3(0.0, 0.3, -2.6), Vector3(18.0, 0.4, 1.2), MaquetaPiezas.HORMIGON)  # paradero largo
	p.caja(Vector3(0.0, 2.6, -2.7), Vector3(18.0, 0.1, 1.6), VIDRIO_TECHO)
	for k in range(4):
		p.caja(Vector3(-8.0 + 5.3 * float(k), 1.5, -3.2), Vector3(0.15, 2.2, 0.15), MaquetaPiezas.ACERO)
	p.caja(Vector3(-9.6, 1.0, -2.6), Vector3(0.8, 1.2, 1.0), MaquetaPiezas.ACERO)  # torniquete de pago
	for k in range(3):  # las tres puertas, que se abren juntas
		p.luz(Vector3(-3.0 + 3.0 * float(k), 1.25, -1.98), Vector3(1.0, 1.6, 0.06), 0.3, MaquetaPiezas.LUZ)
	for k in range(7):
		p.persona(Vector3(-6.0 + 2.0 * float(k), 0.5, -2.8), [Tema.ROJO, Tema.PANEL.lightened(0.35), Tema.ORO.darkened(0.25)][k % 3])
	p.ciudad(-11.0, -50.0, 50.0, 7, 6)
	p.ciudad(11.0, -50.0, 50.0, 8, 5)
	var a := p.empezar_movil([[0.0, 0.24, Vector3(-52.0, 0.0, -0.8), Vector3(0.0, 0.0, -0.8)], [0.5, 0.84, Vector3(0.0, 0.0, -0.8), Vector3(60.0, 0.0, -0.8)]])
	p.bus(Vector3(2.4, 0.0, 0.0), Tema.SUBE.darkened(0.1), 4.6)
	p.bus(Vector3(-2.5, 0.0, 0.0), Tema.SUBE.darkened(0.1), 4.6)
	p.terminar_movil()
	p.empezar_movil([[0.0, 1.0, Vector3(56.0, 0.0, 0.8), Vector3(-56.0, 0.0, 0.8), 180.0]])
	p.bus(Vector3(2.4, 0.0, 0.0), Tema.SUBE.darkened(0.1), 4.6)
	p.bus(Vector3(-2.5, 0.0, 0.0), Tema.SUBE.darkened(0.1), 4.6)
	p.terminar_movil()
	p.camara("taco", Vector3(-24.0, 2.6, 6.4), Vector3(-10.0, 0.8, -0.4), Vector3(-16.0, 2.6, 6.4), Vector3(0.0, 0.8, -0.4))
	p.camara("paradero", Vector3(7.0, 3.0, -8.6), Vector3(0.0, 1.0, -0.8), Vector3(5.0, 2.8, -8.4), Vector3(-1.0, 1.0, -0.8))
	p.camara("sigue_bus", Vector3(-8.0, 3.6, 7.0), Vector3(4.0, 0.8, 0.0), Vector3(6.0, 3.6, 7.0), Vector3(-3.0, 0.8, 0.0), a)
	p.camara("aerea", Vector3(0.0, 30.0, 26.0), Vector3(0.0, 0.0, 0.0), Vector3(0.0, 44.0, 34.0), Vector3(10.0, 0.0, 0.0))
	p.centro = Vector3(0.0, 1.0, 0.0)
	p.radio = 20.0
	p.t_ceremonia = 0.3
