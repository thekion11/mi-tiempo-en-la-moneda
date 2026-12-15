extends SceneTree
## §DX: imágenes propias del dueño en carpetas fijas. Con imagen se usa; sin imagen queda el diseño actual.
## Usa las muestras de 8×8 px de tests/arte_prueba/ (no se exportan: tests/* está excluido del APK).

var _fallos := 0


func _check(c: bool, msg: String) -> void:
	if not c:
		print("FALLO: ", msg)
		_fallos += 1


func _init() -> void:
	_correr.call_deferred()


func _correr() -> void:
	# Carpeta real sin imágenes propias: todo vacío y el diseño de siempre
	ArtePropio.olvidar()
	_check(ArtePropio.carta({"id": "viv_acelerar"}) == "", "sin imagen propia, la carta usa su arte por categoría")
	_check(ArtePropio.evento({"id": "x", "familia": "sin_familia"}) == "", "sin imagen propia, el evento queda igual")
	_check(ArtePropio.pantalla("sin_pantalla", "res://game/arte/marca/portada.jpg") == "res://game/arte/marca/portada.jpg", "pantalla sin imagen: usa la de siempre")
	# Ilustraciones vectoriales de Claude (14-dic-2026): un fondo por cada familia de data/eventos.json y las 3 pantallas
	for fam in ["politica", "ministerio", "institucion", "externo", "economia", "cadena", "naturaleza", "vecino", "medios", "comision", "oposicion", "memoria", "partido"]:
		_check(ArtePropio.evento({"id": "x", "familia": fam}) == "res://game/arte/eventos/%s.jpg" % fam, "fondo de la familia %s" % fam)
	for p in ["cambio_mando", "fin_mandato", "derrota"]:
		_check(ArtePropio.pantalla(p, "z") == "res://game/arte/pantallas/%s.jpg" % p, "fondo de la pantalla %s" % p)
	# Eventos insignia (14-dic-2026): comparten una ilustración por tema, antes que la de su familia
	for par in [["evt_acusacion_interior", "acusacion"], ["evt_interpelacion_salud", "interpelacion"], ["evt_ext_terremoto", "terremoto"],
			["evt_cri_incendio", "incendio"], ["evt_cuenta_publica_a3", "cuenta_publica"], ["evt_elecciones_a4", "eleccion"]]:
		_check(ArtePropio.evento({"id": par[0], "familia": "politica"}) == "res://game/arte/eventos/%s.jpg" % par[1], "evento insignia %s" % par[0])
	_check(ArtePropio.evento({"id": "evt_vecino_per_elecciones", "familia": "vecino"}) == "res://game/arte/eventos/vecino.jpg", "elecciones de un vecino: fondo de su familia")
	for id in ["plan_refinacion_cobre", "plan_litio_baterias", "plan_hidrogeno_enap", "plan_desaladoras", "plan_carretera_hidrica",
			"plan_exportar_agua", "plan_empresa_ia", "plan_fondo_soberano"]:  # cartas del plan del dueño con ilustración propia (ronda 4)
		_check(ArtePropio.carta({"id": id}) == "res://game/arte/cartas_id/%s.jpg" % id, "carta con ilustración propia: %s" % id)
	# Formato horizontal: la franja baja se recorta alrededor del sujeto (FOCO), no por el centro
	var reg := ArtePropio.region_foco(Vector2(1080, 1440), Vector2(1080, 450), 0.36)
	_check(is_equal_approx(reg.size.y, 450.0) and is_equal_approx(reg.position.y, 1440 * 0.36 - 225.0), "recorte de escritorio centrado en el foco")
	_check(ArtePropio.region_foco(Vector2(1080, 1440), Vector2(300, 844), 0.36) == Rect2(0, 0, 1080, 1440), "área más alta que la imagen: se usa entera (el recorte lateral lo hace el estiramiento)")
	_check(ArtePropio.region_foco(Vector2(1080, 1440), Vector2(1080, 100), 0.0).position.y == 0.0, "el recorte no sale de la imagen")
	_check(ArtePropio.foco_de("res://game/arte/eventos/politica.jpg") > 0.0 and ArtePropio.foco_de("res://game/arte/cartas/salud.jpg") < 0.0, "foco solo en las ilustraciones con sujeto arriba")
	_check(ArtePropio.pantalla("menu") == "res://game/arte/pantallas/menu.jpg", "portada del menú del 8-dic (elección del dueño, §EQ)")
	_check(ResourceLoader.exists("res://game/arte/marca/emblema.png"), "emblema decorativo (§EQ)")
	# §EQ: los eventos sociales rotan entre eventos/social y las ilustraciones sociales de siempre, fijo por id
	var vistas := {}
	var datos_ev: Dictionary = Datos.cargar_todo()
	for ev in datos_ev["eventos"]:
		if String(ev.get("familia", "")) == "social":
			var a := ArtePropio.evento(ev)
			_check(a != "" and a == ArtePropio.evento(ev), "evento social con fondo estable: %s" % ev["id"])
			vistas[a] = true
	_check(vistas.has("res://game/arte/eventos/social.jpg") and vistas.size() >= 3, "los eventos sociales varían de ilustración (%d distintas)" % vistas.size())
	_check(TableroGabinete.Retrato.new("min_prueba", "tecnico", "La Prueba").propio == null, "retrato sin imagen: dibujado por código")
	# Muestras
	ArtePropio.base = "res://tests/arte_prueba/"
	ArtePropio.olvidar()
	_check(ArtePropio.carta({"id": "viv_acelerar"}).ends_with("cartas_id/viv_acelerar.png"), "carta con imagen propia")
	_check(ArtePropio.carta({"id": "otra"}) == "", "otra carta sin imagen")
	_check(ArtePropio.evento({"id": "evt_x", "familia": "politica"}).ends_with("eventos/politica.png"), "evento: cae a la imagen de su familia")
	_check(ArtePropio.retrato("min_prueba").ends_with("retratos/min_prueba.png"), "retrato propio")
	_check(ArtePropio.pantalla("menu", "z") .ends_with("pantallas/menu.png"), "pantalla propia")
	_check(ArtePropio.textura(ArtePropio.carta({"id": "viv_acelerar"})) != null, "la textura se carga")
	var r := TableroGabinete.Retrato.new("min_prueba", "tecnico", "La Prueba")
	_check(r.propio != null, "el retrato usa la imagen propia")
	r.free()
	var datos := Datos.cargar_todo()
	var carta: Dictionary = {}
	for c in datos["cartas"]:
		if String(c["id"]) == "viv_acelerar":
			carta = c
	var ui := CartaUI.new()
	ui.configurar(carta, 1)
	var arte := ui.find_children("*", "TextureRect", true, false)
	_check(not arte.is_empty() and (arte[0] as TextureRect).texture.get_width() == 8, "la carta en la mano muestra la imagen propia")
	ui.free()
	var capa := OverlaysDia.evento({"id": "evt_x", "familia": "politica", "titulo": "Prueba", "descripcion": "d", "hora": "16:00", "hora_etiqueta": "16:00", "efectos_base": []}, func() -> void: pass, {})
	var hay := false
	for t in capa.find_children("*", "TextureRect", true, false):
		if (t as TextureRect).texture != null and (t as TextureRect).texture.get_width() == 8:
			hay = true
	_check(hay, "el evento muestra su fondo propio")
	capa.free()
	ArtePropio.base = "res://game/arte/"
	ArtePropio.olvidar()
	print("test_arte_propio: %s" % ("OK" if _fallos == 0 else "%d fallos" % _fallos))
	quit(1 if _fallos > 0 else 0)
