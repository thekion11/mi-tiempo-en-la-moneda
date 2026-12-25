class_name MaquetaTransporte2
extends RefCounted
## Segunda parte de las maquetas del transporte público (ver MaquetaTransporte): flota de buses eléctricos, teleférico, ascensor
## urbano, terminal de buses, barcaza y ciclovía. Mismas reglas: cajas, recorridos por `t` y una cámara por toma. Solo presentación.


static func armar(p: MaquetaPiezas, fid: String) -> bool:
	match fid:
		"buses_electricos":
			_buses_electricos(p)
		"teleferico":
			_teleferico(p)
		"ascensor":
			_ascensor(p)
		"terminal_buses":
			_terminal(p)
		"barcaza":
			_barcaza(p)
		"ciclovia":
			_ciclovia(p)
		_:
			return false
	return true


static func _buses_electricos(p: MaquetaPiezas) -> void:
	## Electroterminal de noche con sus cargadores encendidos; al amanecer los buses salen en fila hacia el paradero.
	p.cielo = Tema.OCEANO.lightened(0.04)
	p.cielo_fin = Tema.ORO.lerp(Tema.CREMA, 0.35).lerp(Tema.ROJO, 0.15)
	p.t_cielo = Vector2(0.3, 0.62)
	p.suelo(120.0, 50.0, MaquetaPiezas.ASFALTO.lightened(0.1))
	p.calle(-50.0, 60.0, 9.0, 4.0)
	p.caja(Vector3(0.0, 4.2, -2.0), Vector3(22.0, 0.3, 12.0), MaquetaPiezas.HORMIGON.darkened(0.15))  # techo del electroterminal
	for x in [-10.5, -3.5, 3.5, 10.5]:
		for z in [-7.6, 3.6]:
			p.caja(Vector3(x, 2.05, z), Vector3(0.35, 4.1, 0.35), MaquetaPiezas.ACERO)
	for k in range(8):  # los ocho cargadores, con su luz verde
		var x := -9.6 + 2.75 * float(k)
		p.caja(Vector3(x, 0.8, -6.8), Vector3(0.6, 1.6, 0.5), MaquetaPiezas.MURO)
		p.caja(Vector3(x, 1.3, -6.52), Vector3(0.3, 0.3, 0.06), Tema.SUBE.lightened(0.25))
	p.ciudad(-14.0, -50.0, 50.0, 9, 5)
	p.caja(Vector3(24.0, 1.3, 12.2), Vector3(4.0, 0.1, 1.6), MaquetaPiezas.VIDRIO)  # paradero
	p.caja(Vector3(22.2, 0.65, 12.6), Vector3(0.12, 1.3, 0.12), MaquetaPiezas.ACERO)
	p.persona(Vector3(24.0, 0.1, 12.0), Tema.ROJO.darkened(0.1))
	p.persona(Vector3(25.2, 0.1, 12.3), Tema.ORO.darkened(0.25))
	for k in range(6):
		var px := -8.0 + 3.2 * float(k)
		var t0 := 0.3 + 0.035 * float(k)
		p.empezar_movil([[t0, t0 + 0.08, Vector3(px, 0.0, -2.5), Vector3(px, 0.0, 8.6), 90.0],
				[t0 + 0.08, 0.9, Vector3(px, 0.0, 8.6), Vector3(22.0 - 7.0 * float(k), 0.0, 9.6), 0.0]])
		p.bus(Vector3.ZERO, Tema.SUBE.darkened(0.1), 5.6)
		p.terminar_movil()
	p.camara("electroterminal", Vector3(-15.0, 3.2, 12.0), Vector3(0.0, 1.2, -3.0), Vector3(-7.0, 2.6, 10.0), Vector3(2.0, 1.2, -3.0))
	p.camara("salida", Vector3(4.0, 2.2, 17.0), Vector3(-2.0, 1.0, 5.0), Vector3(14.0, 3.0, 17.0), Vector3(8.0, 1.0, 8.0))
	p.camara("paradero", Vector3(29.0, 2.0, 4.0), Vector3(21.0, 1.0, 10.4), Vector3(28.0, 2.0, 4.6), Vector3(22.0, 1.0, 10.4))
	p.centro = Vector3(0.0, 1.5, -1.0)
	p.radio = 24.0
	p.alzada = 0.16  # bajo el techo del electroterminal
	p.t_ceremonia = 0.2


static func _teleferico(p: MaquetaPiezas) -> void:
	## Estación base, tres torres y la estación alta en el cerro con casas; ocho cabinas de colores, unas suben y otras bajan.
	var base := Vector3(-22.0, 1.6, 0.0)
	var alta := Vector3(20.0, 15.6, 0.0)
	p.suelo(110.0, 60.0, MaquetaPiezas.PASTO.lerp(Tema.ORO, 0.25))
	p.cerro(Vector3(24.0, 0.0, -2.0), 36.0, 14.4)
	p.ciudad(26.0, -50.0, -2.0, 11, 4)
	p.caja(base + Vector3(0.0, 0.0, 0.0), Vector3(6.0, 3.2, 4.0), MaquetaPiezas.MURO)
	p.caja(base + Vector3(0.0, 1.8, 0.0), Vector3(7.0, 0.3, 5.0), p.color_linea)
	p.caja(alta, Vector3(6.0, 3.2, 4.0), MaquetaPiezas.MURO)
	p.caja(alta + Vector3(0.0, 1.8, 0.0), Vector3(7.0, 0.3, 5.0), p.color_linea)
	for f: float in [0.25, 0.5, 0.75]:  # torres
		var q := base.lerp(alta, f)
		var piso := 0.0 if f < 0.5 else 14.4 * (f - 0.45)
		p.caja(Vector3(q.x, (q.y + 1.4 + piso) * 0.5, q.z), Vector3(0.6, q.y + 1.4 - piso, 0.6), MaquetaPiezas.ACERO)
		p.caja(Vector3(q.x, q.y + 1.4, q.z), Vector3(0.4, 0.3, 2.4), MaquetaPiezas.ACERO)
	var largo := base.distance_to(alta)
	var ang := rad_to_deg(atan2(alta.y - base.y, alta.x - base.x))
	for z in [-0.9, 0.9]:  # cables
		p.caja((base + alta) * 0.5 + Vector3(0.0, 1.5, z), Vector3(largo, 0.06, 0.06), Tema.TINTA, Vector3(0.0, 0.0, ang))
	var casas := [Tema.ROJO.lightened(0.1), Tema.ORO, Tema.CELESTE.lerp(Tema.CREMA, 0.3), Tema.SUBE.lightened(0.2), Tema.CREMA]
	for k in range(14):  # casas en la ladera
		var cx := 8.0 + 2.6 * float(k % 7)
		var cz := -8.0 + 7.0 * floorf(float(k) / 7.0)
		p.caja(Vector3(cx, 1.4 + 1.6 * float(k % 7), cz + 5.0), Vector3(1.8, 1.4, 1.6), casas[k % casas.size()])
	for k in range(8):
		var sube := k % 2 == 0
		var u := float(k) / 8.0
		var z := 0.9 if sube else -0.9
		var a := base.lerp(alta, u) + Vector3(0.0, 0.5, z)
		var b := base.lerp(alta, minf(u + 0.3, 1.0) if sube else maxf(u - 0.3, 0.0)) + Vector3(0.0, 0.5, z)
		p.empezar_movil([[0.0, 1.0, a, b]])
		p.caja(Vector3(0.0, 0.0, 0.0), Vector3(1.4, 1.3, 1.2), casas[k % casas.size()])
		p.caja(Vector3(0.0, 0.15, 0.0), Vector3(1.42, 0.5, 1.22), MaquetaPiezas.VENTANA)
		p.caja(Vector3(0.0, 0.9, 0.0), Vector3(0.08, 0.6, 0.08), MaquetaPiezas.ACERO)
		p.terminar_movil()
	p.camara("base", Vector3(-30.0, 3.2, 9.0), Vector3(-20.0, 2.8, 0.0), Vector3(-25.0, 4.4, 7.0), Vector3(-14.0, 4.6, 0.0))
	p.camara("cabina", Vector3(0.0, 0.25, 0.0), Vector3(-22.0, -9.0, 24.0), Vector3(0.0, 0.25, 0.0), Vector3(-18.0, -11.0, 26.0), 2)
	p.camara("aerea", Vector3(-4.0, 30.0, 42.0), Vector3(0.0, 7.0, 0.0), Vector3(8.0, 36.0, 46.0), Vector3(0.0, 7.0, 0.0))
	p.centro = Vector3(0.0, 7.0, 0.0)
	p.radio = 40.0
	p.t_ceremonia = 0.3


static func _ascensor(p: MaquetaPiezas) -> void:
	## Dos carros sobre rieles inclinados, la estación baja y el mirador, entre casas de colores en la ladera.
	p.suelo(90.0, 60.0, MaquetaPiezas.VEREDA.darkened(0.1))
	p.ciudad(22.0, -40.0, 30.0, 12, 4)
	for k in range(8):  # la ladera, escalonada, detrás de los rieles
		p.caja(Vector3(2.0 + 1.5 * float(k), 0.75 + 1.5 * float(k), -8.5), Vector3(30.0 - 3.0 * float(k), 1.5, 13.0), MaquetaPiezas.CERRO.lightened(0.03 * float(k)))
	p.caja(Vector3(0.2, 5.0, 0.0), Vector3(17.6, 0.5, 3.4), MaquetaPiezas.HORMIGON, Vector3(0.0, 0.0, 45.0))  # el plano inclinado
	for z in [-0.9, 0.9]:
		p.caja(Vector3(0.2, 5.45, z), Vector3(17.6, 0.12, 0.12), MaquetaPiezas.ACERO, Vector3(0.0, 0.0, 45.0))
	p.caja(Vector3(-7.0, 1.2, 0.0), Vector3(3.4, 2.4, 3.6), MaquetaPiezas.MURO)  # estación baja
	p.caja(Vector3(-7.0, 2.5, 0.0), Vector3(3.8, 0.2, 4.0), Tema.ROJO.darkened(0.2))
	p.caja(Vector3(7.6, 12.3, 0.0), Vector3(4.4, 0.3, 5.0), MaquetaPiezas.HORMIGON)  # mirador
	p.caja(Vector3(7.6, 12.9, 2.45), Vector3(4.4, 0.6, 0.08), MaquetaPiezas.ACERO)
	var colores := [Tema.ROJO.lightened(0.1), Tema.ORO, Tema.CELESTE.lerp(Tema.CREMA, 0.3), Tema.SUBE.lightened(0.2), Tema.CREMA, Tema.BAJA]
	for k in range(16):  # casas de colores sobre los escalones de la ladera
		var cx := -11.0 + 3.4 * float(k % 8)
		var alto := 1.5 * clampf(floorf((cx + 13.0) / 3.0) + 1.0, 0.0, 8.0)
		p.caja(Vector3(cx, alto + 0.8, -4.0 - 4.5 * floorf(float(k) / 8.0)), Vector3(1.8, 1.6, 1.6), colores[k % colores.size()])
	var abajo := Vector3(-5.2, 0.0, 0.0)
	var arriba := Vector3(5.6, 10.8, 0.0)
	for par in [[abajo, arriba, 0.9, Tema.ROJO], [arriba, abajo, -0.9, Tema.ORO.darkened(0.15)]]:
		var dz := Vector3(0.0, 0.0, float(par[2]))
		p.empezar_movil([[0.04, 0.5, (par[0] as Vector3) + dz, (par[1] as Vector3) + dz]])
		p.caja(Vector3(0.0, 0.9, 0.0), Vector3(2.0, 1.6, 1.2), par[3])
		p.caja(Vector3(0.0, 1.15, 0.0), Vector3(2.02, 0.5, 1.22), MaquetaPiezas.VENTANA)
		p.terminar_movil()
	p.camara("carros", Vector3(-3.0, 4.0, 15.0), Vector3(0.0, 5.0, 0.0), Vector3(2.0, 7.4, 13.0), Vector3(0.0, 7.0, 0.0))
	p.camara("mirador", Vector3(7.0, 14.0, 1.0), Vector3(-14.0, 0.0, 22.0), Vector3(8.4, 14.4, 3.0), Vector3(-20.0, 0.0, 26.0))
	p.centro = Vector3(0.0, 6.0, 0.0)
	p.radio = 24.0
	p.t_ceremonia = 0.25


static func _terminal(p: MaquetaPiezas) -> void:
	## Losa techada con seis andenes, tres buses estacionados, sala de espera de vidrio y el tablero de salidas que cambia.
	p.suelo(100.0, 50.0, MaquetaPiezas.ASFALTO.lightened(0.1))
	p.calle(-50.0, 60.0, 11.0, 4.0)
	p.caja(Vector3(0.0, 4.6, 0.0), Vector3(22.0, 0.3, 10.0), MaquetaPiezas.HORMIGON)
	for x in [-10.5, -3.5, 3.5, 10.5]:
		p.caja(Vector3(x, 2.25, 4.6), Vector3(0.35, 4.5, 0.35), MaquetaPiezas.ACERO)
	for k in range(6):  # andenes
		p.caja(Vector3(-9.0 + 3.6 * float(k), 0.15, -1.0), Vector3(0.9, 0.3, 7.0), MaquetaPiezas.HORMIGON.lightened(0.05))
	p.caja(Vector3(0.0, 1.8, -6.6), Vector3(22.0, 3.6, 3.0), MaquetaPiezas.VIDRIO)  # sala de espera
	p.caja(Vector3(0.0, 2.9, -5.05), Vector3(5.0, 1.6, 0.08), Tema.TINTA)  # tablero de salidas
	for fila in range(4):
		p.luz(Vector3(0.0, 3.4 - 0.36 * float(fila), -4.98), Vector3(4.4, 0.2, 0.04), 0.08 + 0.12 * float(fila), Tema.ORO)
	for k in range(5):
		p.persona(Vector3(-4.0 + 2.0 * float(k), 0.0, -4.6), [Tema.ROJO, Tema.PANEL.lightened(0.35), Tema.ORO.darkened(0.25)][k % 3])
	p.ciudad(-12.0, -40.0, 40.0, 13, 3)
	for k in range(3):
		var px := -7.2 + 7.2 * float(k)
		var t0 := 0.52 + 0.12 * float(k)
		p.empezar_movil([[t0, t0 + 0.1, Vector3(px, 0.0, 0.0), Vector3(px, 0.0, 10.4), 90.0], [t0 + 0.1, t0 + 0.34, Vector3(px, 0.0, 10.4), Vector3(px + 60.0, 0.0, 10.4), 0.0]])
		p.bus(Vector3.ZERO, [Tema.ROJO, Tema.PANEL.lightened(0.2), Tema.ORO.darkened(0.2)][k], 6.0)
		p.terminar_movil()
	p.camara("tablero", Vector3(1.5, 2.0, 4.0), Vector3(0.0, 2.6, -5.0), Vector3(0.5, 2.1, 2.6), Vector3(0.0, 2.7, -5.0))
	p.camara("salidas", Vector3(-18.0, 6.0, 20.0), Vector3(0.0, 0.5, 4.0), Vector3(-10.0, 7.0, 22.0), Vector3(12.0, 0.5, 8.0))
	p.centro = Vector3(0.0, 2.0, 0.0)
	p.radio = 26.0
	p.alzada = 0.2
	p.t_ceremonia = 0.2


static func _barcaza(p: MaquetaPiezas) -> void:
	## Rampa de hormigón en la orilla, la barcaza con dos autos y un camión, y el lago entre cerros con niebla baja.
	p.cielo = Tema.TEXTO_SUAVE.lerp(Tema.CREMA, 0.3)
	p.caja(Vector3(0.0, -0.1, 0.0), Vector3(140.0, 0.2, 80.0), MaquetaPiezas.AGUA)
	p.caja(Vector3(-40.0, 0.25, 0.0), Vector3(40.0, 0.7, 80.0), MaquetaPiezas.PASTO)  # orilla de este lado
	p.caja(Vector3(60.0, 0.25, 0.0), Vector3(40.0, 0.7, 80.0), MaquetaPiezas.PASTO)  # la otra orilla, lejos
	p.caja(Vector3(-17.0, 0.1, 0.0), Vector3(8.0, 0.4, 4.0), MaquetaPiezas.HORMIGON, Vector3(0.0, 0.0, -4.0))  # rampa
	p.cerro(Vector3(-36.0, 0.0, -22.0), 30.0, 16.0)
	p.cerro(Vector3(10.0, 0.0, -34.0), 50.0, 22.0)
	p.cerro(Vector3(58.0, 0.0, -14.0), 30.0, 14.0)
	for k in range(5):  # niebla baja
		p.caja(Vector3(-20.0 + 18.0 * float(k), 2.0 + 0.6 * float(k % 2), -16.0 + 3.0 * float(k % 3)), Vector3(22.0, 1.2, 8.0), Tema.CREMA.darkened(0.05))
	p.ciudad(-14.0, -58.0, -26.0, 14, 2)
	p.empezar_movil([[0.5, 1.0, Vector3(-8.0, 0.0, 0.0), Vector3(30.0, 0.0, 0.0)]])
	p.caja(Vector3(0.0, 0.25, 0.0), Vector3(12.0, 0.7, 5.0), Tema.ROJO.darkened(0.25))  # casco
	p.caja(Vector3(0.0, 0.65, 0.0), Vector3(11.6, 0.1, 4.6), MaquetaPiezas.HORMIGON)  # cubierta
	p.caja(Vector3(4.8, 1.8, 2.0), Vector3(1.6, 2.2, 1.0), MaquetaPiezas.MURO)  # puente de mando
	p.auto(Vector3(-1.0, 0.7, 1.2), Tema.TEXTO_SUAVE)
	p.auto(Vector3(2.0, 0.7, 1.2), Tema.ORO.darkened(0.2))
	p.terminar_movil()
	p.empezar_movil([[0.05, 0.42, Vector3(-26.0, 0.6, -1.2), Vector3(-9.0, 0.7, -1.2)], [0.5, 1.0, Vector3(-9.0, 0.7, -1.2), Vector3(29.0, 0.7, -1.2)]])
	p.caja(Vector3(0.6, 1.0, 0.0), Vector3(3.2, 1.6, 1.3), Tema.CREMA)  # carga
	p.caja(Vector3(-1.6, 0.8, 0.0), Vector3(1.2, 1.2, 1.3), Tema.PANEL.lightened(0.3))  # cabina
	p.terminar_movil()
	p.camara("rampa", Vector3(-30.0, 3.0, 9.0), Vector3(-14.0, 0.8, 0.0), Vector3(-21.0, 3.2, 8.0), Vector3(-8.0, 0.8, 0.0))
	p.camara("niebla", Vector3(-16.0, 5.0, 15.0), Vector3(4.0, 0.0, 0.0), Vector3(-14.0, 6.0, 17.0), Vector3(24.0, 0.0, 0.0))
	p.centro = Vector3(-10.0, 1.0, 0.0)
	p.radio = 22.0
	p.t_ceremonia = 0.42


static func _ciclovia(p: MaquetaPiezas) -> void:
	## Pista verde con separadores, bicicletas en ambos sentidos, árboles y estacionamiento de bicis.
	p.suelo(120.0, 40.0, MaquetaPiezas.VEREDA.darkened(0.08))
	p.calle(-60.0, 60.0, 5.2, 4.0)
	p.caja(Vector3(0.0, 0.05, 0.0), Vector3(120.0, 0.08, 2.4), Tema.SUBE.darkened(0.15))
	p.caja(Vector3(0.0, 0.1, 0.0), Vector3(120.0, 0.02, 0.08), Tema.CREMA)
	var x := -58.0
	while x < 58.0:
		p.caja(Vector3(x, 0.18, 1.35), Vector3(0.5, 0.25, 0.2), Tema.CREMA)
		x += 2.5
	x = -54.0
	while x < 54.0:
		p.arbol(Vector3(x, 0.0, -2.6), 2.2)
		x += 7.0
	for k in range(6):  # estacionamiento de bicis
		p.caja(Vector3(8.0 + 0.6 * float(k), 0.4, -4.2), Vector3(0.08, 0.7, 1.2), Tema.TINTA.lightened(0.2))
	p.ciudad(-8.0, -50.0, 50.0, 15, 4)
	var colores := [Tema.ROJO, Tema.ORO.darkened(0.2), Tema.PANEL.lightened(0.35)]
	for k in range(6):
		var ida := k % 2 == 0
		var z := 0.55 if ida else -0.55
		var x0 := -32.0 - 4.0 * float(k) if ida else 30.0 + 4.0 * float(k)
		var x1 := x0 + 56.0 if ida else x0 - 56.0
		p.empezar_movil([[0.0, 1.0, Vector3(x0, 0.0, z), Vector3(x1, 0.0, z), 0.0 if ida else 180.0]])
		for dx in [-0.5, 0.5]:
			p.caja(Vector3(dx, 0.35, 0.0), Vector3(0.6, 0.6, 0.06), Tema.TINTA)
		p.caja(Vector3(0.0, 0.6, 0.0), Vector3(1.0, 0.08, 0.08), colores[k % 3])
		p.caja(Vector3(-0.1, 1.05, 0.0), Vector3(0.3, 0.6, 0.26), colores[(k + 1) % 3])
		p.caja(Vector3(-0.05, 1.5, 0.0), Vector3(0.22, 0.22, 0.22), Tema.CREMA.darkened(0.3))
		p.terminar_movil()
	p.camara("manubrio", Vector3(-4.5, 2.1, 1.3), Vector3(10.0, 0.6, 0.0), Vector3(-4.0, 2.0, 1.2), Vector3(10.0, 0.6, -0.3), 0)
	p.camara("aerea", Vector3(0.0, 20.0, 18.0), Vector3(0.0, 0.0, 0.0), Vector3(0.0, 30.0, 24.0), Vector3(6.0, 0.0, 0.0))
	p.centro = Vector3(0.0, 1.0, 0.0)
	p.radio = 16.0
	p.t_ceremonia = 0.5
