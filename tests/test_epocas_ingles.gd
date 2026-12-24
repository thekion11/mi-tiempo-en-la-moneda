extends SceneTree
## Épocas en inglés (23-dic-2026): cada ruta estable de data/i18n/en/epocas_*.json («gobiernos.@gob_x.eventos.@ev_y…», ver
## tools/i18n_epocas.py) se resuelve en GDScript igual que en Python y registra su texto; los avisos del medidor que sim/ llena con
## «$valor» y «$rotulo», las fuentes de los eventos de época («{institucion}: {titulo}») y el dato real de una carta propia salen en
## inglés; y en español todo vuelve a quedar como estaba.

var _fallos: int = 0


func _check(cond: bool, msg: String) -> void:
	if not cond:
		_fallos += 1
		print("FALLO EPOCAS_INGLES: ", msg)


func _init() -> void:
	_correr.call_deferred()


func _correr() -> void:
	Tutorial.ruta = "user://preferencias_epocas_ingles.json"
	var datos := Datos.cargar_todo()
	IdiomaDatos.al_cargar_datos(datos)
	_rutas()
	Idioma.aplicar("en")
	_medidor()
	_fuentes_y_datos()
	Idioma.aplicar("es")
	_check(Idioma.t("Polarización") == "Polarización", "de vuelta en español, el medidor queda en español")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(Tutorial.ruta))
	if _fallos == 0:
		print("EPOCAS_INGLES OK")
	quit(1 if _fallos > 0 else 0)


func _rutas() -> void:
	## Cada texto de la capa encuentra su original: ninguna ruta estable queda colgando (si una carta o un gobierno cambia de id,
	## esto falla y tools/i18n_epocas.py lo lista como faltante).
	var total := 0
	for nombre in DirAccess.get_files_at("res://data/i18n/en"):
		if not nombre.begins_with("epocas_"):
			continue
		var capa: Dictionary = Datos.leer_json("res://data/i18n/en/" + nombre)
		var tr := Translation.new()
		var n := IdiomaDatos.registrar(tr, capa)
		var esperados := (capa["textos"] as Dictionary).size()
		_check(n >= esperados - 1, "%s: %d de %d rutas resueltas" % [nombre, n, esperados])  # «escenario.titulo» del índice es solo marcas
		total += n
	_check(total > 7000, "las capas de épocas registran más de 7.000 textos (%d)" % total)
	var lista := [{"id": "a"}, {"carta": {"id": "b"}}, {"medidor": {"id": "c"}, "gobiernos": ["g1"]}, {"medidor": {"id": "c"}, "gobiernos": ["g2"]}, "x"]
	var claves := IdiomaDatos.claves_lista(lista)
	_check(claves == {"a": 0, "b": 1, "c+g1": 2, "c+g2": 3}, "claves estables como en Python: %s" % str(claves))


func _medidor() -> void:
	## sim/escenario_medidor.gd llena «$valor», «$rotulo» y «$estado» antes de mostrar el aviso: la plantilla traduce igual.
	var aviso := Idioma.t("La polarización llega a 72 de 100. Gremios y sindicatos paran y ocupan; la producción se resiente y los precios suben más rápido.")
	_check(aviso == "Polarization reaches 72 out of 100. Guilds and unions strike and occupy; production suffers and prices rise faster.", "aviso del medidor: %s" % aviso)
	var lectura := Idioma.t("Polarización: 55 de 100. La tensión se mantiene contenida.")
	_check(lectura == "Polarization: 55 out of 100. The tension remains contained.", "lectura del medidor: %s" % lectura)
	var censura := Idioma.t("La Cámara censura a Ramón Barros Luco")
	_check(censura == "The Chamber censures Ramón Barros Luco", "censura con nombre propio: %s" % censura)


func _fuentes_y_datos() -> void:
	var f := TextosEpoca.fuente("Memoria Chilena (Biblioteca Nacional): Gobernadores de Chile (1540-1810)")
	_check(f == "Memoria Chilena (National Library of Chile): Gobernadores de Chile (1540-1810)", "fuente de un evento de época: %s" % f)
	_check(TextosEpoca.fuente("Sin dos puntos") == "Sin dos puntos", "una fuente sin institución queda igual")
	var carta := {"id": EscenarioCartasPropias.PREFIJO + "rm_codelco", "fuente": "BCN Ley Chile: Decreto Ley 1.350 (1976), Corporación Nacional del Cobre de Chile",
		"dato_real": "El Decreto Ley 1.350 de 1976 creó la Corporación Nacional del Cobre de Chile (Codelco)."}
	var dato := FichaCarta.dato_real(carta)
	_check(dato.contains("Decree-Law 1,350 of 1976 created the National Copper Corporation of Chile (Codelco)"), "dato real en inglés: %s" % dato)
	_check(dato.contains("Library of the National Congress"), "fuente de la carta en inglés: %s" % dato)
	var hito := Idioma.t("Golpe de Estado del 11 de septiembre de 1973")
	_check(hito == "Coup d'état of 11 September 1973", "final histórico: %s" % hito)
	var presion := Idioma.t("La Vicaría de la Solidaridad documenta y denuncia")
	_check(presion.begins_with("The Vicaría de la Solidaridad (Vicariate of Solidarity)"), "presión de legitimidad: %s" % presion)
	_check(Idioma.t("Ministerio de Guerra y Marina") == "Ministry of War and Navy", "cartera de época")
