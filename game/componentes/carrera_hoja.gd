class_name CarreraHoja
extends RefCounted
## Hoja a pantalla completa de la carrera (estudios, pagos, trabajo, partido, candidaturas…): título con su medallón, lista y «Volver».
## Separada de PantallaCarrera por el tope de 450 líneas; las filas son de CarreraHojas*.


static func crear(p: PantallaCarrera, tipo: String, a: String, b: String) -> Control:
	var hoja := FilasUI.capa_opaca()
	hoja.name = "HojaCarrera"
	hoja.set_meta("atras", p.cerrar_hoja)
	var mc := MarginContainer.new()
	mc.set_anchors_preset(Control.PRESET_FULL_RECT)
	PantallaCarrera._margenes(mc, 24)
	hoja.add_child(mc)
	var col := FilasUI.col(10)
	mc.add_child(col)
	var titulos := {"estudios": "Estudios", "pagos": "Financiamiento", "trabajo": "Empleo", "partido": "Partido", "candidaturas": "Candidaturas",
		"red": "Tu red", "region": "Región", "comision": "Comisiones", "proyecto": "Proyecto regional", "gobierno": "Gobierno", "fundar": "Tu propio partido",
		"retiro": "Retiro", "distritos": "Distrito"}
	var iconos := {"pagos": "dinero", "comision": "personas", "proyecto": "obra", "fundar": "partido", "distritos": "region"}
	var cab := HBoxContainer.new()
	cab.add_theme_constant_override("separation", 12)
	cab.add_child(CarreraIcono.medallon(String(iconos.get(tipo, tipo)), Tema.ORO, 38.0, true))
	var tit := Tema.etiqueta(Idioma.t(String(titulos[tipo])), FilasUI.TAM_TITULO_PANTALLA, Tema.TEXTO, true)
	tit.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tit.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	cab.add_child(tit)
	col.add_child(cab)
	var lista := FilasUI.col(8)
	lista.name = "ListaHoja"
	col.add_child(PantallaCarrera._lista(lista))
	var filas: Array[Control] = []
	match tipo:
		"estudios":
			filas = CarreraHojas.estudios(p.vida, func(c: String, i: String) -> void: p.abrir_hoja("pagos", c, i))
		"pagos":
			filas = CarreraHojas.pagos(p.vida, a, b, p.hacer)
		"trabajo":
			filas = CarreraHojasVida.empresa(p.vida, p.hacer)
			filas.append_array(CarreraHojas.trabajos(p.vida, p.hacer))
		"partido":
			filas = CarreraHojasVida.partido(p.vida, p.hacer, p.abrir_hoja)
			filas.append_array(CarreraHojas.partidos(p.vida, p.datos, p.hacer))
		"candidaturas":
			filas = CarreraHojasCargo.candidaturas(p.vida, p.hacer)
		"red":
			filas = CarreraHojasCargo.red(p.vida, p.datos)
		"region":
			filas = CarreraHojasCargo.region(p.vida, p.datos, p.hacer, p.abrir_hoja)
		"distritos":
			filas = CarreraHojasVida.distritos(p.vida, p.datos, a, p.hacer)
		"gobierno":
			filas = CarreraHojasVida.gobierno(p.vida, p.datos, p.hacer)
		"fundar":
			filas = CarreraHojasVida.fundar(p.vida, p.hacer)
		"retiro":
			filas = CarreraHojasVida.retiro(p.vida, p.datos, p.hacer)
		"comision":
			filas = CarreraHojasCargo.comisiones(p.vida, p.hacer)
		"proyecto":
			filas = CarreraHojasCargo.proyectos(p.vida, p.hacer)
	for f in filas:
		lista.add_child(f)
	var volver := Tema.boton(Idioma.t("Volver"), Tema.OCEANO.lightened(0.14), Tema.TEXTO, 14, 48)
	volver.name = "VolverHoja"
	volver.pressed.connect(p.cerrar_hoja)
	col.add_child(PantallaCarrera._con_canal(volver))
	return hoja


static func entrar(hoja: Control) -> void:
	var mc := hoja.get_child(-1) as Control
	var col := mc.get_child(0)
	Movimiento.deslizar(mc, Vector2(0, 22))
	Movimiento.escalonar(hoja.find_child("ListaHoja", true, false), 0.04, 0.03, 9)
	CarreraAnimar.golpe(col.get_child(0).get_child(0) as Control, 0.05)
