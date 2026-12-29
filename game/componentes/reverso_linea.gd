class_name ReversoLinea
extends RefCounted
## El reverso de la carta de una línea propia: por qué tiene esa nota, de lo que más la baja a lo que menos, qué la subiría y cuatro cifras. El
## análisis completo, con sus fuentes, queda detrás de otro toque.

const PARTES := {
	"costo": "Cuesta mucho para los viajes que hace", "repetida": "Corre pegada a otra línea", "vecinos": "Pide botar casas", "vuelta": "Se devuelve sobre sí misma",
	"distancia": "Hay estaciones mal separadas", "combina": "Le faltan combinaciones", "curvas": "Tiene curvas muy cerradas", "poca_nueva": "Casi todos ya tenían Metro cerca",
	"cerro": "Sube el cerro",
}
const MAX := 4


static func crear(p: PantallaLinea, ver_todo: Callable) -> PanelContainer:
	var a := p.estudio
	var c := CartaProyecto.marco_carta()
	c.name = "ReversoLinea"
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 10)
	c.add_child(CartaProyecto._margen(v))
	v.add_child(_nota(float(a["nota"])))
	var partes: Array = a["partes"]
	if partes.is_empty():
		v.add_child(Tema.etiqueta(Idioma.t("Nada le baja la nota."), 14, Tema.TEXTO, false, 600))
	var tope := 0.1
	for x in partes:
		tope = maxf(tope, float(x["baja"]))
	for x in partes.slice(0, MAX):
		v.add_child(_parte(Idioma.t(String(PARTES[x["clave"]])), float(x["baja"]), tope))
	if p.pendiente != "":
		v.add_child(_pista(p.pendiente))
	v.add_child(_cifras(p, a))
	var todo := Tema.boton_secundario(Idioma.t("Todo el análisis y sus fuentes"))
	todo.name = "TodoElAnalisis"
	todo.pressed.connect(ver_todo)
	v.add_child(todo)
	return c


static func _nota(nota: float) -> Control:
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 12)
	var g := Control.new()
	g.custom_minimum_size = Vector2(58, 58)
	g.draw.connect(func() -> void: CartaLinea.medalla(g, g.size * 0.5, 25.0, Tema.dec(nota, 1), CartasDeLinea.tono(nota)))
	h.add_child(g)
	var t := Tema.etiqueta(Idioma.t("Por qué tiene un %s") % Tema.dec(nota, 1), 20, Tema.TEXTO, true)
	t.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	t.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	h.add_child(t)
	return h


static func _parte(texto: String, baja: float, tope: float) -> Control:
	## Una razón, con lo que baja la nota en cifra y en barra.
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 3)
	var h := HBoxContainer.new()
	var t := Tema.etiqueta(texto, 13, Tema.TEXTO, false, 600)
	t.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	h.add_child(t)
	h.add_child(Tema.etiqueta_corta(Tema.dec_signo(-baja, 1), 15, Tema.BAJA_TEXTO, true))
	v.add_child(h)
	var b := Control.new()
	b.custom_minimum_size = Vector2(0, 7)
	b.draw.connect(func() -> void:
		b.draw_style_box(CajasCompartidas.caja(Color("#0A2339"), 3), Rect2(Vector2.ZERO, b.size))
		b.draw_style_box(CajasCompartidas.caja(Tema.BAJA_TEXTO, 3), Rect2(0, 0, maxf(7.0, b.size.x * baja / tope), b.size.y)))
	v.add_child(b)
	return v


static func _pista(texto: String) -> Control:
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", Tema.caja(Color("#1F7A4D"), 12))
	var l := Tema.etiqueta(Idioma.t("Lo que más la subiría: %s.") % texto, 13, Tema.TEXTO, false, 700)
	p.add_child(l)
	return p


static func _cifras(p: PantallaLinea, a: Dictionary) -> Control:
	var r := p.l.mapa().referencia(String(a["modo"]))
	var km := float(a["costo"]) / maxf(0.1, float(a["km"]))
	var real := float(r["musd"]) / float(r["km"])
	var g := GridContainer.new()
	g.columns = 2
	g.add_theme_constant_override("h_separation", 6)
	g.add_theme_constant_override("v_separation", 6)
	for x in [[Idioma.t("VIAJES AL DÍA"), Tema.miles(roundi(float(a["viajes"]) / 100.0) * 100), Idioma.t("va al %d %% en la hora punta") % roundi(minf(1.0, float(a["lleno"])) * 100.0)],
			[Idioma.t("CASAS QUE PIDE"), str(int(a["expropiaciones"])), TextosLinea.rechazo(String(a["rechazo"]))],
			[Idioma.t("CADA KILÓMETRO"), Idioma.t("US$ %s M") % Tema.dec(km, 0 if km >= 20.0 else 1), "%s: %s" % [Idioma.t(String(r["nombre"])), Idioma.t("US$ %s M") % Tema.dec(real, 0 if real >= 20.0 else 1)]],
			[Idioma.t("AL ABRIR"), Idioma.t("%s aprob.") % Tema.dec_signo(float(a["sube_pais"]), 1), Idioma.t("%s en Santiago") % Tema.dec_signo(float(a["sube_region"]), 1)]]:
		g.add_child(CartaProyecto.ficha_cifra(x[0], x[1], x[2]))
	return g
